import 'package:flutter/foundation.dart';
import 'package:hive_ce/hive.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:money_diary/shared/models/asset_account.dart';
import 'package:money_diary/shared/models/asset_category.dart';
import 'package:money_diary/shared/models/ledger_book.dart';
import 'package:money_diary/shared/models/ledger_boxes.dart';
import 'package:money_diary/shared/models/ledger_category.dart';
import 'package:money_diary/shared/models/ledger_entry.dart';
import 'package:money_diary/shared/models/ledger_write.dart';
import 'package:money_diary/shared/models/project.dart';

/// 가계부 저장소 Provider. 쓰기는 [ledgerWriteListenerProvider] 로도 알립니다.
final ledgerRepositoryProvider = Provider<LedgerRepository>(
  (ref) => LedgerRepository(
    onWrite: (write) => ref.read(ledgerWriteListenerProvider)?.call(write),
  ),
);

/// 가계부에 쓴 내용을 받아 갈 곳. 구글로 로그인하면 백업이 이 자리를 채웁니다.
final ledgerWriteListenerProvider = Provider<void Function(LedgerWrite)?>(
  (ref) => null,
);

/// 가계부를 기기의 로컬 DB(Hive)에 읽고 씁니다.
///
/// 거래·자산·프로젝트를 상자 하나씩에 id를 키로 저장합니다. 여러 상자에 걸친 쓰기는
/// [_commit]으로 기록을 먼저 남겨, 도중에 앱이 죽어도 상자끼리 어긋나지 않게 합니다.
class LedgerRepository {
  LedgerRepository({this.onWrite, this.now = DateTime.now});

  /// 쓰기를 마친 뒤 쓴 내용을 받습니다. 백업이 바뀐 칸만 서버로 옮길 때 씁니다.
  final void Function(LedgerWrite write)? onWrite;

  /// 고치거나 지운 때로 남길 지금 시각
  final DateTime Function() now;

  static const String _entries = LedgerBoxes.entries;
  static const String _assets = LedgerBoxes.assets;
  static const String _projects = LedgerBoxes.projects;
  static const String _categories = LedgerBoxes.categories;
  static const String _assetCategories = LedgerBoxes.assetCategories;
  static const String _settings = LedgerBoxes.settings;
  static const String _monthlyBudget = LedgerSettings.monthlyBudget;
  static const String _initialized = LedgerSettings.initialized;
  static const String _assetOrder = LedgerSettings.assetOrder;
  static const String _skippedOccurrences = LedgerSettings.skippedOccurrences;
  static const _journal = 'ledger_journal';
  static const _pending = 'pending';

  Future<Box<Map<dynamic, dynamic>>> _box(String name) => Hive.openBox(name);

  /// 가계부가 한 번이라도 저장된 적이 있는지 여부. 설정 상자만 비거나 깨져도 거래·자산
  /// 같은 데이터가 남아 있으면 저장된 것으로 봅니다.
  Future<bool> isInitialized() async {
    await _recover();
    final settings = await Hive.openBox<Object>(_settings);
    return settings.get(_initialized) == true || await _hasData();
  }

  Future<bool> _hasData() async {
    for (final name in LedgerBoxes.rows) {
      if ((await _box(name)).isNotEmpty) {
        return true;
      }
    }
    return false;
  }

  /// 저장된 가계부 전체를 읽습니다.
  Future<LedgerBook> load() async {
    await _recover();
    final settings = await Hive.openBox<Object>(_settings);
    List<Map<String, dynamic>> rows(Box<Map<dynamic, dynamic>> box) => [
      for (final row in box.values) Map<String, dynamic>.from(row),
    ];
    final order = [...?(settings.get(_assetOrder) as List<dynamic>?)];
    // 순서를 정한 적 없는 자산은 맨 뒤로 보냅니다.
    int position(AssetAccount asset) {
      final index = order.indexOf(asset.id);
      return index < 0 ? order.length : index;
    }

    return LedgerBook(
      entries: rows(await _box(_entries)).map(LedgerEntry.fromJson).toList(),
      // 상자는 id 순으로 돌려주므로, 사용자가 정한 순서대로 놓고 나머지는 종류별로 모아
      // 이름순으로 보여 줍니다.
      assets: rows(await _box(_assets)).map(AssetAccount.fromJson).toList()
        ..sort(
          (a, b) => position(a) != position(b)
              ? position(a).compareTo(position(b))
              : a.kind == b.kind
              ? a.name.compareTo(b.name)
              : a.kind.index.compareTo(b.kind.index),
        ),
      projects: rows(await _box(_projects)).map(Project.fromJson).toList(),
      categories: rows(
        await _box(_categories),
      ).map(LedgerCategory.fromJson).toList(),
      assetCategories: rows(
        await _box(_assetCategories),
      ).map(AssetCategory.fromJson).toList(),
      monthlyBudget: settings.get(_monthlyBudget) as int? ?? 0,
      skippedOccurrences: {
        ...?(settings.get(_skippedOccurrences) as List<dynamic>?)
            ?.cast<String>(),
      },
    );
  }

  /// 비어 있는 가계부에 처음 내용을 씁니다.
  ///
  /// 거래·자산 같은 데이터가 하나라도 남아 있으면 아무것도 지우거나 덮어쓰지 않고, 저장된
  /// 적이 있다고만 표시합니다.
  Future<void> seed(LedgerBook book) async {
    await _recover();
    if (await _hasData()) {
      await (await Hive.openBox<Object>(_settings)).put(_initialized, true);
      return;
    }
    await _commit(
      put: {
        _categories: {for (final c in book.categories) c.id: c.toJson()},
        _assetCategories: {
          for (final c in book.assetCategories) c.id: c.toJson(),
        },
        _projects: {for (final p in book.projects) p.id: p.toJson()},
        _entries: {for (final e in book.entries) e.id: e.toJson()},
        _assets: {for (final a in book.assets) a.id: a.toJson()},
        _settings: {
          _monthlyBudget: book.monthlyBudget,
          _initialized: true,
        },
      },
      unstamped: LedgerBoxes.backedUp,
    );
  }

  /// 거래 한 건과, 그 거래로 잔액이 바뀐 자산을 함께 저장합니다.
  Future<void> saveEntry(LedgerEntry entry, List<AssetAccount> assets) =>
      saveEntries([entry], assets);

  /// 거래 여러 건과, 그 거래들로 잔액이 바뀐 자산을 함께 저장합니다.
  ///
  /// 반복으로 앱이 스스로 만든 거래면 [isAutomatic]을 켭니다. 고친 때를 남기지 않아, 합칠 때
  /// 사용자가 고치거나 지운 쪽을 이기지 않습니다.
  Future<void> saveEntries(
    List<LedgerEntry> entries,
    List<AssetAccount> assets, {
    bool isAutomatic = false,
  }) => _commit(
    put: {
      _entries: {for (final entry in entries) entry.id: entry.toJson()},
      _assets: {for (final asset in assets) asset.id: asset.toJson()},
    },
    unstamped: [_assets, if (isAutomatic) _entries],
  );

  /// 거래들을 지우고, 잔액을 되돌린 자산을 함께 저장합니다.
  ///
  /// 반복 회차를 지울 때는 차례를 넘겨받거나 반복을 멈춘 거래([changed])와 다시 만들지 않을
  /// 회차 id 전체([skippedOccurrences])도 함께 저장합니다.
  Future<void> deleteEntries(
    List<String> ids,
    List<AssetAccount> assets, {
    List<LedgerEntry> changed = const [],
    Set<String>? skippedOccurrences,
  }) => _commit(
    delete: {
      _entries: ids,
    },
    put: {
      _entries: {for (final entry in changed) entry.id: entry.toJson()},
      _assets: {for (final asset in assets) asset.id: asset.toJson()},
      if (skippedOccurrences != null)
        _settings: {_skippedOccurrences: skippedOccurrences.toList()},
    },
    unstamped: const [_assets],
  );

  /// 자산 하나를 더하거나 고쳐 저장합니다.
  Future<void> saveAsset(AssetAccount asset) => _commit(
    put: {
      _assets: {asset.id: asset.toJson()},
    },
  );

  /// 자산을 보여 주는 순서를 자산 id 목록으로 저장합니다.
  Future<void> saveAssetOrder(List<String> ids) => _commit(
    put: {
      _settings: {_assetOrder: ids},
    },
  );

  /// 자산 하나를 지웁니다.
  Future<void> deleteAsset(String id) => _commit(
    delete: {
      _assets: [id],
    },
  );

  /// 프로젝트 하나를 더하거나 고쳐 저장합니다.
  Future<void> saveProject(Project project) => _commit(
    put: {
      _projects: {project.id: project.toJson()},
    },
  );

  /// 프로젝트 하나를 지우고, 태그를 뗀 거래들을 함께 저장합니다.
  Future<void> deleteProject(String id, List<LedgerEntry> untagged) => _commit(
    put: {
      _entries: {for (final entry in untagged) entry.id: entry.toJson()},
    },
    delete: {
      _projects: [id],
    },
  );

  /// 사용자가 더한 카테고리 하나를 저장합니다.
  Future<void> saveCategory(LedgerCategory category) => _commit(
    put: {
      _categories: {category.id: category.toJson()},
    },
  );

  /// 사용자가 더한 카테고리 하나를 지웁니다.
  Future<void> deleteCategory(String id) => _commit(
    delete: {
      _categories: [id],
    },
  );

  /// 사용자가 더한 자산 카테고리 하나를 저장합니다.
  Future<void> saveAssetCategory(AssetCategory category) => _commit(
    put: {
      _assetCategories: {category.id: category.toJson()},
    },
  );

  /// 사용자가 더한 자산 카테고리 하나를 지웁니다.
  Future<void> deleteAssetCategory(String id) => _commit(
    delete: {
      _assetCategories: [id],
    },
  );

  /// 한 달 지출 예산과, 자산별 예산이 바뀐 자산을 함께 저장합니다.
  Future<void> saveBudgets(int monthlyBudget, List<AssetAccount> assets) =>
      _commit(
        put: {
          _settings: {_monthlyBudget: monthlyBudget},
          _assets: {for (final asset in assets) asset.id: asset.toJson()},
        },
      );

  /// 여러 상자에 걸친 쓰기를 한꺼번에 반영합니다.
  ///
  /// Hive 는 상자 여러 개를 한 트랜잭션으로 쓰지 못합니다. 그래서 쓸 내용 전체를 먼저 기록
  /// 상자의 키 하나에 남기고(키 하나는 다 써지거나 아예 안 써집니다) 각 상자에 반영한 뒤
  /// 기록을 지웁니다. 반영 도중 앱이 죽으면 다음에 읽을 때 남은 기록을 처음부터 다시
  /// 반영합니다. 같은 값을 다시 쓰는 것이라 몇 번 반영해도 결과가 같습니다.
  ///
  /// 반영을 마치면 [onWrite] 로 쓴 내용을 알립니다. 복원처럼 서버에서 받은 것을 쓸 때는
  /// [notify] 를 꺼 같은 내용을 다시 올리지 않습니다.
  ///
  /// 사용자가 고치거나 지운 때도 함께 남깁니다. [unstamped]에 든 상자는 남기지 않습니다 —
  /// 거래를 따라 바뀐 자산 잔액처럼 사용자가 직접 고친 것이 아닐 때 씁니다.
  Future<void> _commit({
    Map<String, Map<String, Object?>> put = const {},
    Map<String, List<String>> delete = const {},
    bool notify = true,
    List<String> unstamped = const [],
  }) async {
    await _recover();
    final stamps = await _stamps(put, delete, unstamped);
    final puts = {
      ...put,
      if (stamps.isNotEmpty) LedgerBoxes.changes: stamps,
    };
    final journal = await Hive.openBox<Object>(_journal);
    final write = <String, Object>{'put': puts, 'delete': delete};
    await journal.put(_pending, write);
    await applyWrite(write);
    await journal.delete(_pending);
    if (notify) {
      onWrite?.call(LedgerWrite(put: puts, delete: delete));
    }
  }

  /// 이번 쓰기로 바뀌는 줄들의 변경 기록([LedgerBoxes.changes])을 만듭니다.
  Future<Map<String, Map<String, Object>>> _stamps(
    Map<String, Map<String, Object?>> put,
    Map<String, List<String>> delete,
    List<String> unstamped,
  ) async {
    final at = now().millisecondsSinceEpoch;
    final stamps = <String, Map<String, Object>>{};
    for (final MapEntry(key: name, value: ids) in delete.entries) {
      if (!unstamped.contains(name)) {
        for (final id in ids) {
          stamps[LedgerBoxes.changeKey(name, id)] = {'at': at, 'deleted': true};
        }
      }
    }
    for (final MapEntry(key: name, value: rows) in put.entries) {
      if (unstamped.contains(name)) {
        continue;
      }
      final box = name == _settings ? null : await _box(name);
      for (final MapEntry(key: id, value: row) in rows.entries) {
        if (box == null || _isEdited(box.get(id), row! as Map)) {
          stamps[LedgerBoxes.changeKey(name, id)] = {
            'at': at,
            'deleted': false,
          };
        }
      }
    }
    return stamps;
  }

  /// 사용자가 볼 수 있는 내용이 달라졌는지 여부. 반복이 다음 차례를 넘긴 표시는 세지 않습니다.
  static bool _isEdited(
    Map<dynamic, dynamic>? before,
    Map<dynamic, dynamic> after,
  ) =>
      before == null ||
      !mapEquals(
        {...before}..remove('recurrenceHandled'),
        {...after}..remove('recurrenceHandled'),
      );

  /// 백업할 상자 전체를 상자 이름 → (키 → 값) 으로 읽습니다. 처음 백업할 때 씁니다.
  Future<Map<String, Map<String, Object?>>> snapshot() async {
    await _recover();
    return {
      for (final name in LedgerBoxes.backedUp)
        name: {
          for (final MapEntry(:key, :value)
              in (name == _settings
                      ? (await Hive.openBox<Object>(_settings)).toMap()
                      : (await _box(name)).toMap())
                  .entries)
            '$key': _plain(value),
        },
    };
  }

  /// 백업에서 받은 상자들로 이 폰의 가계부를 통째로 바꿉니다. 바꾼 내용은 알리지 않습니다.
  Future<void> replaceAll(Map<String, Map<String, Object?>> boxes) async {
    await _recover();
    await _commit(
      delete: {
        for (final name in LedgerBoxes.backedUp)
          name: [
            for (final key
                in name == _settings
                    ? (await Hive.openBox<Object>(_settings)).keys
                    : (await _box(name)).keys)
              '$key',
          ],
      },
      put: {
        for (final name in LedgerBoxes.backedUp) name: {...?boxes[name]},
        _settings: {...?boxes[_settings], _initialized: true},
      },
      notify: false,
      unstamped: LedgerBoxes.backedUp,
    );
  }

  /// Hive 가 돌려준 값을 서버에 올릴 수 있는 문자열 키의 맵·목록으로 바꿉니다.
  static Object? _plain(Object? value) => switch (value) {
    final Map<dynamic, dynamic> map => {
      for (final MapEntry(:key, :value) in map.entries) '$key': _plain(value),
    },
    final List<dynamic> list => [for (final item in list) _plain(item)],
    _ => value,
  };

  /// 반영하다 멈춘 기록이 남아 있으면 마저 반영합니다.
  Future<void> _recover() async {
    final journal = await Hive.openBox<Object>(_journal);
    final pending = journal.get(_pending);
    if (pending is Map) {
      await applyWrite(pending);
      await journal.delete(_pending);
    }
  }

  /// [_commit]이 남긴 기록 하나를 각 상자에 씁니다. 지울 것을 먼저 지우고 쓸 것을 씁니다.
  ///
  /// 테스트에서 반영 도중 앱이 죽은 상황을 흉내 낼 때 바꿔 끼웁니다.
  @protected
  @visibleForTesting
  Future<void> applyWrite(Map<dynamic, dynamic> write) async {
    final deletes = write['delete'] as Map<dynamic, dynamic>? ?? const {};
    for (final MapEntry(:key, :value) in deletes.entries) {
      final keys = value as List<dynamic>;
      if (key == _settings) {
        await (await Hive.openBox<Object>(_settings)).deleteAll(keys);
      } else {
        await (await _box(key as String)).deleteAll(keys);
      }
    }
    final puts = write['put'] as Map<dynamic, dynamic>? ?? const {};
    for (final MapEntry(:key, :value) in puts.entries) {
      final rows = value as Map<dynamic, dynamic>;
      if (key == _settings) {
        await (await Hive.openBox<Object>(_settings)).putAll({
          for (final row in rows.entries) row.key: row.value as Object,
        });
      } else {
        await (await _box(key as String)).putAll({
          for (final row in rows.entries)
            row.key: row.value as Map<dynamic, dynamic>,
        });
      }
    }
  }
}

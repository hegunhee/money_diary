import 'package:hive_ce/hive.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:money_diary/shared/models/asset_account.dart';
import 'package:money_diary/shared/models/asset_category.dart';
import 'package:money_diary/shared/models/ledger_book.dart';
import 'package:money_diary/shared/models/ledger_category.dart';
import 'package:money_diary/shared/models/ledger_entry.dart';
import 'package:money_diary/shared/models/project.dart';

/// 가계부 저장소 Provider
final ledgerRepositoryProvider = Provider<LedgerRepository>(
  (ref) => LedgerRepository(),
);

/// 가계부를 기기의 로컬 DB(Hive)에 읽고 씁니다.
///
/// 거래·자산·프로젝트를 상자 하나씩에 id를 키로 저장합니다.
class LedgerRepository {
  static const _entries = 'ledger_entries';
  static const _assets = 'ledger_assets';
  static const _projects = 'ledger_projects';
  static const _categories = 'ledger_categories';
  static const _assetCategories = 'ledger_asset_categories';
  static const _settings = 'ledger_settings';
  static const _monthlyBudget = 'monthlyBudget';
  static const _initialized = 'initialized';
  static const _assetOrder = 'assetOrder';

  Future<Box<Map<dynamic, dynamic>>> _box(String name) => Hive.openBox(name);

  /// 가계부가 한 번이라도 저장된 적이 있는지 여부. 설정 상자만 비거나 깨져도 거래·자산
  /// 같은 데이터가 남아 있으면 저장된 것으로 봅니다.
  Future<bool> isInitialized() async {
    final settings = await Hive.openBox<Object>(_settings);
    return settings.get(_initialized) == true || await _hasData();
  }

  Future<bool> _hasData() async {
    for (final name in [
      _entries,
      _assets,
      _projects,
      _categories,
      _assetCategories,
    ]) {
      if ((await _box(name)).isNotEmpty) {
        return true;
      }
    }
    return false;
  }

  /// 저장된 가계부 전체를 읽습니다.
  Future<LedgerBook> load() async {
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
    );
  }

  /// 비어 있는 가계부에 처음 내용을 씁니다.
  ///
  /// 거래·자산 같은 데이터가 하나라도 남아 있으면 아무것도 지우거나 덮어쓰지 않고, 저장된
  /// 적이 있다고만 표시합니다.
  Future<void> seed(LedgerBook book) async {
    final settings = await Hive.openBox<Object>(_settings);
    if (!await _hasData()) {
      await (await _box(_categories)).putAll({
        for (final c in book.categories) c.id: c.toJson(),
      });
      await (await _box(_assetCategories)).putAll({
        for (final c in book.assetCategories) c.id: c.toJson(),
      });
      await (await _box(_projects)).putAll({
        for (final p in book.projects) p.id: p.toJson(),
      });
      await (await _box(_entries)).putAll({
        for (final e in book.entries) e.id: e.toJson(),
      });
      await (await _box(_assets)).putAll({
        for (final a in book.assets) a.id: a.toJson(),
      });
      await settings.put(_monthlyBudget, book.monthlyBudget);
    }
    await settings.put(_initialized, true);
  }

  /// 거래 한 건과, 그 거래로 잔액이 바뀐 자산을 함께 저장합니다.
  Future<void> saveEntry(LedgerEntry entry, List<AssetAccount> assets) async {
    await (await _box(_entries)).put(entry.id, entry.toJson());
    await (await _box(_assets)).putAll({
      for (final asset in assets) asset.id: asset.toJson(),
    });
  }

  /// 거래 여러 건과, 그 거래들로 잔액이 바뀐 자산을 함께 저장합니다.
  Future<void> saveEntries(
    List<LedgerEntry> entries,
    List<AssetAccount> assets,
  ) async {
    await (await _box(_entries)).putAll({
      for (final entry in entries) entry.id: entry.toJson(),
    });
    await (await _box(_assets)).putAll({
      for (final asset in assets) asset.id: asset.toJson(),
    });
  }

  /// 거래 한 건을 지우고, 잔액을 되돌린 자산을 함께 저장합니다.
  Future<void> deleteEntry(String id, List<AssetAccount> assets) async {
    await (await _box(_entries)).delete(id);
    await (await _box(_assets)).putAll({
      for (final asset in assets) asset.id: asset.toJson(),
    });
  }

  /// 자산 하나를 더하거나 고쳐 저장합니다.
  Future<void> saveAsset(AssetAccount asset) async {
    await (await _box(_assets)).put(asset.id, asset.toJson());
  }

  /// 자산을 보여 주는 순서를 자산 id 목록으로 저장합니다.
  Future<void> saveAssetOrder(List<String> ids) async {
    await (await Hive.openBox<Object>(_settings)).put(_assetOrder, ids);
  }

  /// 자산 하나를 지웁니다.
  Future<void> deleteAsset(String id) async {
    await (await _box(_assets)).delete(id);
  }

  /// 프로젝트 하나를 더하거나 고쳐 저장합니다.
  Future<void> saveProject(Project project) async {
    await (await _box(_projects)).put(project.id, project.toJson());
  }

  /// 프로젝트 하나를 지우고, 태그를 뗀 거래들을 함께 저장합니다.
  Future<void> deleteProject(String id, List<LedgerEntry> untagged) async {
    await (await _box(_entries)).putAll({
      for (final entry in untagged) entry.id: entry.toJson(),
    });
    await (await _box(_projects)).delete(id);
  }

  /// 사용자가 더한 카테고리 하나를 저장합니다.
  Future<void> saveCategory(LedgerCategory category) async {
    await (await _box(_categories)).put(category.id, category.toJson());
  }

  /// 사용자가 더한 카테고리 하나를 지웁니다.
  Future<void> deleteCategory(String id) async {
    await (await _box(_categories)).delete(id);
  }

  /// 사용자가 더한 자산 카테고리 하나를 저장합니다.
  Future<void> saveAssetCategory(AssetCategory category) async {
    await (await _box(_assetCategories)).put(category.id, category.toJson());
  }

  /// 사용자가 더한 자산 카테고리 하나를 지웁니다.
  Future<void> deleteAssetCategory(String id) async {
    await (await _box(_assetCategories)).delete(id);
  }

  /// 한 달 지출 예산과, 자산별 예산이 바뀐 자산을 함께 저장합니다.
  Future<void> saveBudgets(int monthlyBudget, List<AssetAccount> assets) async {
    await (await Hive.openBox<Object>(
      _settings,
    )).put(_monthlyBudget, monthlyBudget);
    await (await _box(_assets)).putAll({
      for (final asset in assets) asset.id: asset.toJson(),
    });
  }
}

import 'package:easy_localization/easy_localization.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:money_diary/shared/controllers/today_controller.dart';
import 'package:money_diary/shared/models/asset_account.dart';
import 'package:money_diary/shared/models/asset_category.dart';
import 'package:money_diary/shared/models/entry_delete_choice.dart';
import 'package:money_diary/shared/models/ledger_book.dart';
import 'package:money_diary/shared/models/ledger_category.dart';
import 'package:money_diary/shared/models/ledger_entry.dart';
import 'package:money_diary/shared/models/project.dart';
import 'package:money_diary/shared/repositories/analytics_repository.dart';
import 'package:money_diary/shared/repositories/ledger_repository.dart';
import 'package:money_diary/shared/util/ledger_calculator.dart';
import 'package:money_diary/shared/util/ledger_labels.dart';
import 'package:money_diary/shared/util/new_id.dart';

/// 가계부 Provider
final ledgerProvider = AsyncNotifierProvider<LedgerController, LedgerBook>(
  LedgerController.new,
);

/// 로컬 DB의 가계부를 읽고 거래를 더하는 컨트롤러
class LedgerController extends AsyncNotifier<LedgerBook> {
  @override
  Future<LedgerBook> build() async {
    final repository = ref.read(ledgerRepositoryProvider);
    // 처음 실행하면 거래를 바로 적을 수 있게 잔액 0원인 현금 자산 하나만 둡니다.
    if (!await repository.isInitialized()) {
      await repository.seed(
        LedgerBook(
          assets: [
            AssetAccount(
              id: 'cash',
              name: 'asset.kind.cash'.tr(),
              kind: AssetKind.cash,
              balance: 0,
            ),
          ],
        ),
      );
    }
    return _withDueRecurring(await repository.load());
  }

  /// 매일·매주·매달 반복으로 지금까지 등록됐어야 할 거래를 만들어 저장합니다.
  Future<LedgerBook> _withDueRecurring(LedgerBook book) async {
    final changed = dueRecurringEntries(
      book.entries,
      ref.read(todayProvider),
      skipped: book.skippedOccurrences,
    );
    if (changed.isEmpty) {
      return book;
    }
    final byId = {for (final entry in book.entries) entry.id: entry};
    var assets = book.assets;
    var entries = book.entries;
    for (final entry in changed) {
      // 같은 id의 거래(표시만 바뀐 원래 거래, 날짜를 당겨 겹친 회차)는 되돌린 뒤 새 값으로
      // 반영해, 덮어써도 잔액이 거래와 어긋나지 않게 합니다.
      final old = byId[entry.id];
      if (old != null) {
        assets = revertEntry(assets, old);
      }
      assets = applyEntry(assets, entry);
      byId[entry.id] = entry;
      entries = _upsert(entries, entry, (e) => e.id);
    }
    await ref
        .read(ledgerRepositoryProvider)
        .saveEntries(changed, assets, isAutomatic: true);
    return book.copyWith(entries: entries, assets: assets);
  }

  /// 앱으로 돌아왔을 때처럼 날짜가 바뀌었을 수 있을 때, 밀린 반복 거래를 등록합니다.
  Future<void> registerDueRecurring() => _serialized(() async {
    final book = await future;
    state = AsyncData(await _withDueRecurring(book));
  });

  /// 거래를 더하고 자산 잔액에 반영합니다.
  Future<void> addEntry(LedgerEntry entry) => _serialized(() async {
    final book = await future;
    final assets = applyEntry(book.assets, entry);
    await ref.read(ledgerRepositoryProvider).saveEntries([entry], assets);
    // 지난 날짜로 적은 반복 거래는 밀린 달을 바로 이어서 등록합니다.
    state = AsyncData(
      await _withDueRecurring(
        book.copyWith(entries: [...book.entries, entry], assets: assets),
      ),
    );
    ref.read(analyticsRepositoryProvider).entrySaved(entry.type, isEdit: false);
  });

  /// 거래를 고칩니다. 예전 값으로 반영했던 잔액을 되돌린 뒤 새 값으로 다시 반영합니다.
  ///
  /// 반복 거래의 반복을 끄면, 어느 회차에서 껐든 같은 시리즈에서 다음 거래를 만들 차례인
  /// 회차의 반복도 함께 꺼 시리즈 전체를 멈춥니다. 반복이 끝나는 때를 바꾸면 시리즈의 모든
  /// 회차에 같은 때를 적습니다.
  Future<void> updateEntry(LedgerEntry entry) => _serialized(() async {
    final book = await future;
    final old = book.entries.firstWhere((other) => other.id == entry.id);
    final assets = applyEntry(revertEntry(book.assets, old), entry);
    final endChanged =
        old.recurrenceCount != entry.recurrenceCount ||
        old.recurrenceEndDate != entry.recurrenceEndDate;
    final siblings = [
      for (final other in seriesEntries(book.entries, entry))
        if (other.id != entry.id && other.isRecurring)
          if (entry.isRecurring && endChanged)
            other.withRecurrenceEndOf(entry)
          else if (old.isRecurring &&
              !entry.isRecurring &&
              !other.recurrenceHandled)
            other.withoutRecurrence(),
    ];
    await ref.read(ledgerRepositoryProvider).saveEntries([
      entry,
      ...siblings,
    ], assets);
    var entries = book.entries;
    for (final changed in [entry, ...siblings]) {
      entries = _upsert(entries, changed, (e) => e.id);
    }
    state = AsyncData(
      await _withDueRecurring(
        book.copyWith(entries: entries, assets: assets),
      ),
    );
    ref.read(analyticsRepositoryProvider).entrySaved(entry.type, isEdit: true);
  });

  /// 거래를 지우고, 지운 거래만큼 잔액을 되돌립니다. 반복 회차면 [choice]로 범위를 고릅니다.
  ///
  /// 이 회차만 지우면 다시 만들지 않게 남기고, 다음 거래를 만들 차례였으면 앞선 회차에
  /// 차례를 넘겨 반복을 이어 갑니다. 넘겨받을 회차가 없으면 반복도 끝납니다.
  Future<void> deleteEntry(
    LedgerEntry entry, {
    EntryDeleteChoice choice = EntryDeleteChoice.onlyThis,
  }) => _serialized(() async {
    final book = await future;
    // 화면을 연 뒤에 다음 회차가 등록됐을 수 있어, 지금 저장된 값으로 봅니다.
    final target = book.entries
        .where((other) => other.id == entry.id)
        .firstOrNull;
    if (target == null) {
      return;
    }
    final removed = entriesToDelete(book.entries, target, choice);
    final removedIds = {for (final other in removed) other.id};
    final assets = removed.fold(book.assets, revertEntry);
    final keepsRecurring =
        choice == EntryDeleteChoice.onlyThis &&
        keepsRecurringWithout(book.entries, target);
    final changed = {
      if (keepsRecurring && !target.recurrenceHandled)
        for (final previous in [previousOccurrence(book.entries, target)!])
          previous.id: previous.asRecurrencePending(),
      // 날짜를 앞으로 옮긴 회차가 남아 차례를 쥐고 있어도 반복이 끝나게 합니다.
      if (choice == EntryDeleteChoice.thisAndFollowing)
        for (final other in seriesEntries(book.entries, target))
          if (!removedIds.contains(other.id) &&
              other.isRecurring &&
              !other.recurrenceHandled)
            other.id: other.withoutRecurrence(),
    };
    final skipped = keepsRecurring
        ? {...book.skippedOccurrences, entry.id}
        : null;
    await ref
        .read(ledgerRepositoryProvider)
        .deleteEntries(
          [...removedIds],
          assets,
          changed: [...changed.values],
          skippedOccurrences: skipped,
        );
    state = AsyncData(
      book.copyWith(
        entries: [
          for (final other in book.entries)
            if (!removedIds.contains(other.id)) changed[other.id] ?? other,
        ],
        assets: assets,
        skippedOccurrences: skipped,
      ),
    );
  });

  /// 자산을 더하거나 고칩니다.
  ///
  /// 거래가 있는 자산은 잔액 방향이 반대인 종류로 바꿀 수 없어 [StateError]를 던집니다.
  Future<void> saveAsset(AssetAccount asset) => _serialized(() async {
    final book = await future;
    final old = book.assetById(asset.id);
    if (old != null && !canChangeKind(book.entries, old, asset.kind)) {
      throw StateError('거래가 있는 자산의 잔액 방향을 바꿀 수 없습니다.');
    }
    await ref.read(ledgerRepositoryProvider).saveAsset(asset);
    state = AsyncData(
      book.copyWith(assets: _upsert(book.assets, asset, (a) => a.id)),
    );
  });

  /// 자산을 보여 주는 순서를 바꿉니다. [assets]는 같은 자산을 새 순서로 늘어놓은 목록입니다.
  Future<void> reorderAssets(List<AssetAccount> assets) =>
      _serialized(() async {
        final book = await future;
        // 끌어다 놓은 줄이 저장을 기다리는 동안 제자리로 튀지 않게 먼저 반영합니다.
        state = AsyncData(book.copyWith(assets: assets));
        try {
          await ref.read(ledgerRepositoryProvider).saveAssetOrder([
            for (final asset in assets) asset.id,
          ]);
        } on Object {
          state = AsyncData(book);
          rethrow;
        }
      });

  /// 자산을 지웁니다. 그 자산을 쓴 거래가 있으면 거래가 자산 이름을 잃지 않도록 실제로
  /// 지우지 않고 숨깁니다.
  Future<void> deleteAsset(String id) => _serialized(() async {
    final book = await future;
    final inUse = assetInUse(book.entries, id);
    final asset = book.assetById(id);
    if (inUse && asset != null) {
      final hidden = asset.asHidden();
      await ref.read(ledgerRepositoryProvider).saveAsset(hidden);
      state = AsyncData(
        book.copyWith(assets: _upsert(book.assets, hidden, (a) => a.id)),
      );
      return;
    }
    await ref.read(ledgerRepositoryProvider).deleteAsset(id);
    state = AsyncData(
      book.copyWith(assets: [...book.assets.where((a) => a.id != id)]),
    );
  });

  /// 프로젝트를 더하거나 고칩니다.
  Future<void> saveProject(Project project) => _serialized(() async {
    final book = await future;
    await ref.read(ledgerRepositoryProvider).saveProject(project);
    state = AsyncData(
      book.copyWith(projects: _upsert(book.projects, project, (p) => p.id)),
    );
  });

  /// 프로젝트를 지웁니다. 묶여 있던 거래는 남기고 태그만 뗍니다.
  Future<void> deleteProject(String id) => _serialized(() async {
    final book = await future;
    final untagged = [
      for (final entry in book.entries)
        if (entry.projectId == id) entry.withoutProject(),
    ];
    await ref.read(ledgerRepositoryProvider).deleteProject(id, untagged);
    state = AsyncData(
      book.copyWith(
        entries: [
          for (final entry in book.entries)
            entry.projectId == id ? entry.withoutProject() : entry,
        ],
        projects: [...book.projects.where((p) => p.id != id)],
      ),
    );
  });

  /// 카테고리를 더합니다. 같은 종류에 같은 이름이 이미 있으면 더하지 않고 null을 돌려줍니다.
  Future<LedgerCategory?> addCategory(String name, EntryType type) =>
      _serialized(() async {
        final book = await future;
        final taken = book
            .categoriesOf(type)
            .any((category) => category.label == name);
        if (taken) {
          return null;
        }
        final category = LedgerCategory(
          id: newId('custom'),
          type: type,
          customName: name,
        );
        await ref.read(ledgerRepositoryProvider).saveCategory(category);
        state = AsyncData(
          book.copyWith(categories: [...book.categories, category]),
        );
        return category;
      });

  /// 사용자가 더한 카테고리를 지웁니다. 그 카테고리로 적은 거래는 그대로 남습니다.
  Future<void> deleteCategory(String id) => _serialized(() async {
    final book = await future;
    await ref.read(ledgerRepositoryProvider).deleteCategory(id);
    state = AsyncData(
      book.copyWith(
        categories: [...book.categories.where((c) => c.id != id)],
      ),
    );
  });

  /// 자산 카테고리를 더합니다. 같은 이름이 이미 있으면 더하지 않고 null을 돌려줍니다.
  Future<AssetCategory?> addAssetCategory(String name, AssetKind kind) =>
      _serialized(() async {
        final book = await future;
        final taken = book.allAssetCategories.any(
          (category) => category.label == name,
        );
        if (taken) {
          return null;
        }
        final category = AssetCategory(
          id: newId('custom'),
          kind: kind,
          customName: name,
        );
        await ref.read(ledgerRepositoryProvider).saveAssetCategory(category);
        state = AsyncData(
          book.copyWith(assetCategories: [...book.assetCategories, category]),
        );
        return category;
      });

  /// 사용자가 더한 자산 카테고리를 지웁니다. 그 카테고리에 보이는 자산이 있으면 지우지 않고
  /// false를 돌려줍니다.
  Future<bool> deleteAssetCategory(String id) => _serialized(() async {
    final book = await future;
    if (book.visibleAssets.any((asset) => asset.category.id == id)) {
      return false;
    }
    await ref.read(ledgerRepositoryProvider).deleteAssetCategory(id);
    state = AsyncData(
      book.copyWith(
        assetCategories: [...book.assetCategories.where((c) => c.id != id)],
      ),
    );
    return true;
  });

  /// 한 달 지출 예산과 자산별 예산을 바꿉니다. [assetBudgets]는 자산 id별 예산이고,
  /// 들어 있지 않은 자산의 예산은 그대로 둡니다.
  Future<void> saveBudgets(
    int monthlyBudget,
    Map<String, int> assetBudgets,
  ) => _serialized(() async {
    final book = await future;
    final assets = [
      for (final asset in book.assets)
        asset.withMonthlyBudget(
          assetBudgets[asset.id] ?? asset.monthlyBudget,
        ),
    ];
    await ref.read(ledgerRepositoryProvider).saveBudgets(monthlyBudget, [
      for (final asset in assets)
        if (asset.monthlyBudget != book.assetById(asset.id)!.monthlyBudget)
          asset,
    ]);
    state = AsyncData(
      book.copyWith(monthlyBudget: monthlyBudget, assets: assets),
    );
  });

  /// 앞서 부른 변경이 끝난 뒤에 [action]을 돌립니다.
  ///
  /// 변경마다 지금 가계부를 읽어 새 가계부로 덮어쓰므로, 겹쳐 돌면 먼저 끝난 변경이 나중에
  /// 끝난 쪽에 덮여 사라집니다. 앞의 변경이 실패해도 다음 변경은 돌립니다.
  Future<T> _serialized<T>(Future<T> Function() action) {
    final result = _pending.then((_) => action());
    _pending = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  Future<void> _pending = Future.value();

  /// 같은 id가 있으면 그 자리에서 바꾸고, 없으면 끝에 더합니다.
  static List<T> _upsert<T>(List<T> items, T item, String Function(T) idOf) {
    final exists = items.any((other) => idOf(other) == idOf(item));
    return [
      for (final other in items) idOf(other) == idOf(item) ? item : other,
      if (!exists) item,
    ];
  }
}

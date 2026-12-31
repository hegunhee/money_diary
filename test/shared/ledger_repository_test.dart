import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:money_diary/shared/models/asset_account.dart';
import 'package:money_diary/shared/models/asset_category.dart';
import 'package:money_diary/shared/models/ledger_book.dart';
import 'package:money_diary/shared/models/ledger_category.dart';
import 'package:money_diary/shared/models/ledger_entry.dart';
import 'package:money_diary/shared/models/ledger_write.dart';
import 'package:money_diary/shared/models/project.dart';
import 'package:money_diary/shared/repositories/ledger_repository.dart';
import 'package:money_diary/shared/util/ledger_calculator.dart';

import '../helpers/sample_ledger.dart';

/// 쓸 내용을 기록한 뒤 거래 상자만 쓰고 앱이 죽은 것처럼 멈추는 저장소
class _InterruptedRepository extends LedgerRepository {
  @override
  Future<void> applyWrite(Map<dynamic, dynamic> write) async {
    final puts = write['put'] as Map<dynamic, dynamic>;
    final entries = await Hive.openBox<Map<dynamic, dynamic>>(
      'ledger_entries',
    );
    await entries.putAll({
      for (final row in (puts['ledger_entries'] as Map).entries)
        row.key: row.value as Map<dynamic, dynamic>,
    });
    throw StateError('앱이 죽음');
  }
}

void main() {
  late Directory directory;

  setUp(() {
    directory = Directory.systemTemp.createTempSync('ledger_repository_test');
    Hive.init(directory.path);
  });

  tearDown(() async {
    await Hive.close();
    directory.deleteSync(recursive: true);
  });

  test('저장한 가계부와 새 거래가 다시 열어도 그대로 읽힌다', () async {
    final repository = LedgerRepository();
    final sample = buildSampleLedger(DateTime(2026, 3, 18));
    expect(await repository.isInitialized(), isFalse);

    await repository.seed(sample);
    final added = LedgerEntry(
      id: 'new',
      type: EntryType.expense,
      amount: 35000,
      title: '점심',
      occurredAt: DateTime(2026, 3, 18, 15, 30),
      assetId: 'kakao-bank',
      // 사용자가 더한 카테고리. 목록에서 지워져도 거래에는 이름이 남아야 합니다.
      category: const LedgerCategory(
        id: 'custom-pet',
        type: EntryType.expense,
        customName: '반려동물',
      ),
      projectId: 'japan-trip',
      memo: '친구들과 점심 식사',
    );
    await repository.saveEntries([added], applyEntry(sample.assets, added));
    await Hive.close();
    Hive.init(directory.path);

    final book = await LedgerRepository().load();
    final saved = book.entries.singleWhere((entry) => entry.id == 'new');
    expect(await LedgerRepository().isInitialized(), isTrue);
    expect(book.entries, hasLength(sample.entries.length + 1));
    expect(saved.toJson(), added.toJson());
    expect(saved.category?.customName, '반려동물');
    expect(book.categories, isEmpty);
    expect(book.assetById('kakao-bank')!.balance, 1500000 - 35000);
    expect(book.projects.single.budget, 1500000);
    expect(book.monthlyBudget, 4000000);
  });

  test('정한 자산 순서는 다시 열어도 남고 순서를 정하지 않은 자산은 뒤에 온다', () async {
    final repository = LedgerRepository();
    await repository.seed(buildSampleLedger(DateTime(2026, 3, 18)));
    await repository.saveAssetOrder(['cash', 'kakao-bank']);
    await Hive.close();
    Hive.init(directory.path);

    final assets = (await LedgerRepository().load()).assets;

    expect(
      [for (final asset in assets.take(3)) asset.id],
      [
        'cash',
        'kakao-bank',
        'shinhan-bank',
      ],
    );
  });

  test('자산별 예산이 없던 때 저장한 자산은 예산 0으로 읽히고, 정한 예산은 다시 열어도 남는다', () async {
    final repository = LedgerRepository();
    await repository.seed(buildSampleLedger(DateTime(2026, 3, 18)));
    final assets = await Hive.openBox<Map<dynamic, dynamic>>('ledger_assets');
    await assets.put('old', {
      'id': 'old',
      'name': '예전 통장',
      'kind': 'bank',
      'balance': 1000,
    });
    final cash = (await repository.load()).assetById('cash')!;
    await repository.saveBudgets(2000000, [cash.withMonthlyBudget(300000)]);
    await Hive.close();
    Hive.init(directory.path);

    final book = await LedgerRepository().load();
    expect(book.assetById('old')!.monthlyBudget, 0);
    expect(book.assetById('cash')!.monthlyBudget, 300000);
    expect(book.assetById('cash')!.balance, cash.balance);
    expect(book.monthlyBudget, 2000000);
  });

  test('자산에 붙인 자산 카테고리는 다시 열어도 남고, 카테고리를 지워도 자산은 이름으로 묶인다', () async {
    final repository = LedgerRepository();
    await repository.seed(buildSampleLedger(DateTime(2026, 3, 18)));
    const category = AssetCategory(
      id: 'custom-emergency',
      kind: AssetKind.bank,
      customName: '비상금',
    );
    await repository.saveAssetCategory(category);
    await repository.saveAsset(
      const AssetAccount(
        id: 'emergency',
        name: '비상금 통장',
        kind: AssetKind.bank,
        balance: 1000,
        customCategory: category,
      ),
    );
    await repository.deleteAssetCategory(category.id);
    await Hive.close();
    Hive.init(directory.path);

    final book = await LedgerRepository().load();
    expect(book.assetCategories, isEmpty);
    expect(book.assetById('emergency')!.category.customName, '비상금');
    expect(book.allAssetCategories.last, category);
  });

  test('지운 자산은 다시 열어도, 그 자산으로 적은 거래를 고쳐 잔액이 바뀌어도 숨겨진 채로 남는다', () async {
    final repository = LedgerRepository();
    final sample = buildSampleLedger(DateTime(2026, 3, 18));
    await repository.seed(sample);
    final hidden = sample.assetById('cash')!.asHidden();
    await repository.saveAsset(hidden);
    final lunch = LedgerEntry(
      id: 'lunch',
      type: EntryType.expense,
      amount: 9000,
      title: '점심',
      occurredAt: DateTime(2026, 3, 18, 12),
      assetId: 'cash',
    );
    await repository.saveEntries(
      [lunch],
      applyEntry([hidden], lunch),
    );
    await Hive.close();
    Hive.init(directory.path);

    final book = await LedgerRepository().load();
    expect(book.assetById('cash')!.isHidden, isTrue);
    expect(book.assetById('cash')!.balance, hidden.balance - 9000);
    expect(
      book.visibleAssets.map((asset) => asset.id),
      isNot(contains('cash')),
    );
  });

  test('설정 상자가 비어도 남아 있는 거래는 처음 실행처럼 지워지지 않는다', () async {
    final sample = buildSampleLedger(DateTime(2026, 3, 18));
    await LedgerRepository().seed(sample);
    await (await Hive.openBox<Object>('ledger_settings')).clear();
    await Hive.close();
    Hive.init(directory.path);

    final repository = LedgerRepository();
    expect(await repository.isInitialized(), isTrue);
    await repository.seed(const LedgerBook());

    final book = await repository.load();
    expect(book.entries, hasLength(sample.entries.length));
    expect(book.assets, hasLength(sample.assets.length));
  });

  test('거래만 쓰고 잔액을 쓰기 전에 멈춰도 다시 열면 거래와 잔액이 함께 반영된다', () async {
    final sample = buildSampleLedger(DateTime(2026, 3, 18));
    await LedgerRepository().seed(sample);
    final lunch = LedgerEntry(
      id: 'lunch',
      type: EntryType.expense,
      amount: 9000,
      title: '점심',
      occurredAt: DateTime(2026, 3, 18, 12),
      assetId: 'cash',
    );
    await expectLater(
      _InterruptedRepository().saveEntries(
        [lunch],
        applyEntry(sample.assets, lunch),
      ),
      throwsStateError,
    );
    await Hive.close();
    Hive.init(directory.path);

    final book = await LedgerRepository().load();
    expect(book.entries.where((entry) => entry.id == 'lunch'), hasLength(1));
    expect(
      book.assetById('cash')!.balance,
      sample.assetById('cash')!.balance - 9000,
    );
  });

  test('쓰기를 마치면 바뀐 칸만 알리고, 복원으로 통째로 바꿀 때는 알리지 않는다', () async {
    final writes = <LedgerWrite>[];
    final repository = LedgerRepository(onWrite: writes.add);
    final sample = buildSampleLedger(DateTime(2026, 3, 18));
    await repository.seed(sample);
    writes.clear();

    final entry = sample.entries.first;
    await repository.deleteEntries([entry.id], const []);
    expect(writes.single.delete, {
      'ledger_entries': [entry.id],
    });

    writes.clear();
    await repository.replaceAll(await repository.snapshot());
    expect(writes, isEmpty);
  });

  test('백업한 상자를 빈 폰에 통째로 옮기면 같은 가계부가 읽히고 원래 있던 것은 사라진다', () async {
    final source = LedgerRepository();
    await source.seed(buildSampleLedger(DateTime(2026, 3, 18)));
    final backup = await source.snapshot();
    final original = await source.load();

    await source.saveProject(
      Project(
        id: 'only-here',
        name: '이 폰에만',
        startDate: DateTime(2026, 3),
        endDate: DateTime(2026, 4),
        budget: 0,
      ),
    );
    await source.replaceAll(backup);
    final restored = await source.load();

    expect(restored.entries.length, original.entries.length);
    expect(netWorth(restored.assets), netWorth(original.assets));
    expect(
      restored.projects.map((project) => project.id),
      isNot(contains('only-here')),
    );
    expect(restored.monthlyBudget, original.monthlyBudget);
    expect(await source.isInitialized(), isTrue);
  });

  test('사용자가 고치고 지운 때만 남기고, 잔액 변화와 자동 등록은 남기지 않는다', () async {
    final repository = LedgerRepository(now: () => DateTime(2026, 3, 18));
    final sample = buildSampleLedger(DateTime(2026, 3, 18));
    await repository.seed(sample);
    Future<Set<String>> changed() async =>
        (await repository.snapshot())['ledger_changes']!.keys.toSet();
    expect(await changed(), isEmpty);

    final first = sample.entries.first;
    await repository.saveEntries(
      [first.asNextOccurrence(id: 'auto', occurredAt: first.occurredAt)],
      sample.assets,
      isAutomatic: true,
    );
    await repository.saveEntries([first.asRecurrenceHandled()], sample.assets);
    expect(await changed(), isEmpty);

    await repository.deleteEntries([first.id], sample.assets);
    await repository.saveProject(
      sample.projects.single.withArchived(isArchived: true),
    );
    expect(await changed(), {
      'ledger_entries:${first.id}',
      'ledger_projects:${sample.projects.single.id}',
    });
  });
}

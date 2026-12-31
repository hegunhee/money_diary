import 'package:flutter_test/flutter_test.dart';
import 'package:money_diary/shared/models/asset_account.dart';
import 'package:money_diary/shared/models/ledger_category.dart';
import 'package:money_diary/shared/models/ledger_entry.dart';
import 'package:money_diary/shared/models/project.dart';
import 'package:money_diary/shared/util/ledger_calculator.dart';

import '../helpers/sample_ledger.dart';

LedgerEntry _entry(EntryType type, int amount, {String to = 'bank'}) =>
    LedgerEntry(
      id: '$type-$amount',
      type: type,
      amount: amount,
      title: '거래',
      occurredAt: DateTime(2026, 3, 18, 12),
      assetId: type == EntryType.transfer ? 'toss' : to,
      toAssetId: type == EntryType.transfer ? to : null,
      category: type == EntryType.expense ? LedgerCategory.food : null,
    );

void main() {
  final book = buildSampleLedger(DateTime(2026, 3, 18));

  test('걸러 본 목록에서 자산을 옮겨도 가려진 자산은 제자리에 남는다', () {
    const assets = [
      AssetAccount(id: 'a', name: 'a', kind: AssetKind.bank, balance: 0),
      AssetAccount(id: 'x', name: 'x', kind: AssetKind.cash, balance: 0),
      AssetAccount(id: 'b', name: 'b', kind: AssetKind.bank, balance: 0),
      AssetAccount(id: 'c', name: 'c', kind: AssetKind.bank, balance: 0),
    ];

    final moved = moveAsset(assets, (a) => a.kind == AssetKind.bank, 0, 2);

    expect([for (final asset in moved) asset.id], ['b', 'x', 'c', 'a']);
  });
  final march = entriesInMonth(book.entries, DateTime(2026, 3));

  test('이체는 수입·지출 합계와 카테고리·결제 수단 통계에 들어가지 않는다', () {
    final totals = totalsOf(march);

    expect(totals.income, 4250000);
    expect(totals.expense, 2184500);
    expect(totals.net, 2065500);
    expect(totals.transfer, 700000);
    expect(totals.transferCount, 2);
    expect(
      categoryShares(march).fold(0, (sum, share) => sum + share.amount),
      totals.expense,
    );
    expect(
      assetShares(march, book.assets).fold(0, (sum, s) => sum + s.amount),
      totals.expense,
    );
  });

  test('카테고리 몫은 금액이 큰 순서이고 비율의 합이 1이다', () {
    final shares = categoryShares(march);

    expect(shares.first.category, LedgerCategory.food);
    expect(shares.first.amount, 820000);
    expect(shares.fold<double>(0, (sum, s) => sum + s.ratio), closeTo(1, 1e-9));
  });

  test('날짜별 묶음은 최근 날짜가 먼저이고 그날의 순지출에 이체를 빼고 센다', () {
    final days = groupByDay(march);

    expect(days.first.date, DateTime(2026, 3, 18));
    expect(days.first.totals.expense, 24700);
    expect(days.first.totals.income, 0);
    expect(days.first.totals.transferCount, 1);
    expect(days.first.entries.first.title, '스타벅스 리저브');
  });

  test('프로젝트 지출은 달을 넘겨서도 모두 세고 순자산에 카드를 더하지 않는다', () {
    expect(projectSpent(book.entries, 'japan-trip'), 680000);
    expect(netWorth(book.assets), 18450200);
  });

  test('자산별 지출에는 그 자산에서 나간 이체와 들어온 수입을 세지 않는다', () {
    final entries = [
      _entry(EntryType.expense, 1000, to: 'toss'),
      _entry(EntryType.transfer, 5000),
      _entry(EntryType.income, 7000, to: 'toss'),
    ];
    expect(assetSpent(entries, 'toss'), 1000);
  });

  test('수입이 없으면 저축률은 0이고 예산이 없으면 사용률은 0이다', () {
    expect(totalsOf([_entry(EntryType.expense, 1000)]).savingsRate, 0);
    expect(budgetUsage(1000, 0), 0);
  });

  group('매달 반복', () {
    final rent = LedgerEntry(
      id: 'rent',
      type: EntryType.expense,
      amount: 500000,
      title: '월세',
      occurredAt: DateTime(2026, 1, 31, 9),
      assetId: 'bank',
      isRecurring: true,
      recurringDay: 31,
    );

    test('한 달이 지나기 전에는 아무것도 만들지 않는다', () {
      expect(dueRecurringEntries([rent], DateTime(2026, 2, 27)), isEmpty);
    });

    test('건너뛴 달을 모두 만들고, 31일 반복은 2월 말일을 지나 다시 31일로 돌아온다', () {
      final changed = dueRecurringEntries([rent], DateTime(2026, 4));
      final byId = {for (final entry in changed) entry.id: entry};

      expect(byId.keys, {'rent', 'rent-r202602', 'rent-r202603'});
      expect(byId['rent-r202602']!.occurredAt, DateTime(2026, 2, 28, 9));
      expect(byId['rent-r202603']!.occurredAt, DateTime(2026, 3, 31, 9));
      expect(byId['rent']!.recurrenceHandled, isTrue);
      expect(byId['rent-r202602']!.recurrenceHandled, isTrue);
      expect(byId['rent-r202603']!.recurrenceHandled, isFalse);
      expect(byId['rent-r202603']!.amount, 500000);
    });

    test('이미 만든 달은 다시 만들지 않는다', () {
      final now = DateTime(2026, 4);
      final once = dueRecurringEntries([rent], now);

      expect(dueRecurringEntries(once, now), isEmpty);
    });

    test('주기 없이 저장된 예전 반복은 매달 반복으로 읽는다', () {
      final saved = rent.toJson()..remove('recurrenceInterval');
      final changed = dueRecurringEntries([
        LedgerEntry.fromJson(saved),
      ], DateTime(2026, 3));

      expect(changed.map((entry) => entry.id), ['rent', 'rent-r202602']);
    });
  });

  group('끝이 있는 반복', () {
    LedgerEntry saving({int? count, DateTime? endDate}) => LedgerEntry(
      id: 's',
      type: EntryType.transfer,
      amount: 100,
      title: '적금',
      occurredAt: DateTime(2026, 1, 10, 9),
      assetId: 'bank',
      toAssetId: 'saving',
      isRecurring: true,
      recurrenceCount: count,
      recurrenceEndDate: endDate,
    );
    // 매달 앱을 열며 [months]달을 보낸 뒤의 거래. 저장했다 다시 읽은 값으로 이어 갑니다.
    List<LedgerEntry> openedMonthly(
      LedgerEntry first,
      int months, {
      Set<String> skipped = const {},
    }) {
      final byId = {first.id: first};
      for (var month = 1; month <= months; month++) {
        for (final entry in dueRecurringEntries(
          byId.values.toList(),
          DateTime(2026, 1 + month, 20),
          skipped: skipped,
        )) {
          byId[entry.id] = LedgerEntry.fromJson(entry.toJson());
        }
      }
      return [...byId.values];
    }

    test('12회 적금은 매달 나눠 열어도 12번째에서 끝나고 예정에도 나오지 않는다', () {
      final entries = openedMonthly(saving(count: 12), 20);

      expect(entries, hasLength(12));
      expect(entries.last.occurredAt, DateTime(2026, 12, 10, 9));
      expect(upcomingRecurringEntries(entries, DateTime(2027)), isEmpty);
    });

    test('한 회차를 건너뛰어도 끝나는 달은 밀리지 않는다', () {
      final entries = openedMonthly(
        saving(count: 4),
        10,
        skipped: {'s-r202602'},
      );

      expect(entries.map((entry) => entry.id), [
        's',
        's-r202603',
        's-r202604',
      ]);
    });

    test('종료일 당일의 회차까지 등록하고 끝난다', () {
      final entries = openedMonthly(saving(endDate: DateTime(2026, 3, 10)), 10);

      expect(entries.last.occurredAt, DateTime(2026, 3, 10, 9));
    });

    test('끝을 정하기 전에 저장한 반복은 계속 등록된다', () {
      final saved = saving().toJson();
      expect(saved.keys, isNot(contains('recurrenceCount')));

      expect(openedMonthly(LedgerEntry.fromJson(saved), 20), hasLength(21));
    });
  });

  group('매주 반복', () {
    final lesson = LedgerEntry(
      id: 'lesson',
      type: EntryType.expense,
      amount: 40000,
      title: '수영 강습',
      occurredAt: DateTime(2026, 2, 23, 19),
      assetId: 'bank',
      isRecurring: true,
      recurrenceInterval: RecurrenceInterval.weekly,
    );

    test('달을 넘어 밀린 주를 모두 만들고, 다시 돌려도 같은 주를 두 번 만들지 않는다', () {
      final now = DateTime(2026, 3, 10, 20);
      final once = dueRecurringEntries([lesson], now);
      final created = once.where((entry) => !entry.recurrenceHandled);

      expect(once.map((entry) => entry.id), [
        'lesson',
        'lesson-r20260302',
        'lesson-r20260309',
      ]);
      expect(created.single.occurredAt, DateTime(2026, 3, 9, 19));

      final later = dueRecurringEntries(created, DateTime(2026, 3, 16, 20));
      expect(later.map((entry) => entry.id), [
        'lesson-r20260309',
        'lesson-r20260316',
      ]);
    });
  });

  group('이번 달 남은 정기 거래', () {
    LedgerEntry monthly(String id, DateTime at) => LedgerEntry(
      id: id,
      type: EntryType.expense,
      amount: 300000,
      title: '자동이체',
      occurredAt: at,
      assetId: 'bank',
      isRecurring: true,
    );

    // 10일 거래는 이번 달 것이 이미 등록됐고, 20일 거래는 지난달 것까지만 있습니다.
    final entries = [
      monthly('tenth', DateTime(2026, 2, 10, 9)).asRecurrenceHandled(),
      monthly('tenth-r202603', DateTime(2026, 3, 10, 9)),
      monthly('twentieth', DateTime(2026, 2, 20, 9)),
    ];

    test('날짜가 지난 반복은 빼고 아직 오지 않은 것만 낸다', () {
      final upcoming = upcomingRecurringEntries(entries, DateTime(2026, 3, 13));

      expect(upcoming.map((entry) => entry.id), ['twentieth']);
      expect(upcoming.single.occurredAt, DateTime(2026, 3, 20, 9));
    });

    test('매주 반복은 이번 달 남은 주마다 내고, 매일 반복은 내지 않는다', () {
      LedgerEntry every(String id, RecurrenceInterval interval) => LedgerEntry(
        id: id,
        type: EntryType.expense,
        amount: 5000,
        title: id,
        occurredAt: DateTime(2026, 3, 13, 8),
        assetId: 'bank',
        isRecurring: true,
        recurrenceInterval: interval,
      );

      final upcoming = upcomingRecurringEntries([
        every('weekly', RecurrenceInterval.weekly),
        every('daily', RecurrenceInterval.daily),
      ], DateTime(2026, 3, 13, 9));

      expect(upcoming.map((entry) => entry.occurredAt), [
        DateTime(2026, 3, 20, 8),
        DateTime(2026, 3, 27, 8),
      ]);
    });
  });

  group('applyEntry', () {
    const assets = [
      AssetAccount(id: 'bank', name: '통장', kind: AssetKind.bank, balance: 1000),
      AssetAccount(id: 'toss', name: '토스', kind: AssetKind.bank, balance: 500),
      AssetAccount(
        id: 'card',
        name: '카드',
        kind: AssetKind.creditCard,
        balance: 300,
      ),
    ];
    Map<String, int> balances(LedgerEntry entry) => {
      for (final asset in applyEntry(assets, entry)) asset.id: asset.balance,
    };

    test('지출은 통장에서 빠지고 카드에서는 결제 예정 금액이 늘어난다', () {
      expect(balances(_entry(EntryType.expense, 200))['bank'], 800);
      expect(balances(_entry(EntryType.expense, 200, to: 'card'))['card'], 500);
    });

    test('반영한 거래를 되돌리면 잔액이 처음으로 돌아온다', () {
      for (final entry in [
        _entry(EntryType.expense, 200),
        _entry(EntryType.expense, 200, to: 'card'),
        _entry(EntryType.income, 200),
        _entry(EntryType.transfer, 200, to: 'card'),
      ]) {
        final restored = revertEntry(applyEntry(assets, entry), entry);
        expect([for (final a in restored) a.balance], [1000, 500, 300]);
      }
    });

    test('이체는 순자산을 바꾸지 않고 카드로 보내면 결제 예정 금액이 줄어든다', () {
      final moved = applyEntry(assets, _entry(EntryType.transfer, 200));
      expect(netWorth(moved), netWorth(assets));
      expect(balances(_entry(EntryType.transfer, 200))['toss'], 300);
      expect(
        balances(_entry(EntryType.transfer, 200, to: 'card'))['card'],
        100,
      );
    });
  });

  test('일일 권장 금액은 남은 예산을 오늘과 마지막 날을 포함한 남은 날 수로 나눈다', () {
    final trip = Project(
      id: 'trip',
      name: '여행',
      startDate: DateTime(2026, 12, 2),
      endDate: DateTime(2026, 12, 11),
      budget: 1000000,
    );

    // 시작 전에는 열흘 전체로 나눕니다.
    expect(projectDailyAllowance(trip, 0, DateTime(2026, 11, 20)), 100000);
    // 9일째에는 10일·11일 이틀이 남습니다.
    expect(
      projectDailyAllowance(trip, 900000, DateTime(2026, 12, 10, 15)),
      50000,
    );
    expect(projectDailyAllowance(trip, 900000, DateTime(2026, 12, 11)), 100000);
    expect(projectDailyAllowance(trip, 900000, DateTime(2026, 12, 12)), 0);
    expect(projectDailyAllowance(trip, 1200000, DateTime(2026, 12, 6)), 0);
  });

  test('완전히 지운 자산의 지출은 결제 수단 몫의 비율 합계에서 빠진다', () {
    final shares = assetShares(
      [
        _entry(EntryType.expense, 3000),
        _entry(EntryType.expense, 1000, to: 'gone'),
      ],
      const [
        AssetAccount(id: 'bank', name: '통장', kind: AssetKind.bank, balance: 0),
      ],
    );

    expect(shares.single.ratio, 1);
  });
}

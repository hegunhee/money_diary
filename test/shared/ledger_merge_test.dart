import 'package:flutter_test/flutter_test.dart';
import 'package:money_diary/shared/models/asset_account.dart';
import 'package:money_diary/shared/models/ledger_boxes.dart';
import 'package:money_diary/shared/models/ledger_category.dart';
import 'package:money_diary/shared/models/ledger_entry.dart';
import 'package:money_diary/shared/models/merged_ledger.dart';
import 'package:money_diary/shared/util/ledger_calculator.dart';
import 'package:money_diary/shared/util/ledger_merge.dart';

LedgerEntry _spend(
  String id, {
  int amount = 100,
  String assetId = 'bank',
  String title = '점심',
  int day = 1,
}) => LedgerEntry(
  id: id,
  type: EntryType.expense,
  amount: amount,
  title: title,
  occurredAt: DateTime(2026, 3, day, 12),
  assetId: assetId,
);

LedgerEntry _rent(
  int month, {
  bool handled = true,
  bool isRecurring = true,
  int? count,
}) => LedgerEntry(
  id: month == 1 ? 'rent' : 'rent-r20260$month',
  type: EntryType.expense,
  amount: 100,
  title: '월세',
  occurredAt: DateTime(2026, month, 10),
  assetId: 'bank',
  isRecurring: isRecurring,
  recurrenceHandled: handled,
  recurrenceCount: count,
);

AssetAccount _bank({String id = 'bank', int opening = 1000}) => AssetAccount(
  id: id,
  name: '우리은행',
  kind: AssetKind.bank,
  balance: opening,
);

/// 시작 금액이 든 자산에 거래를 반영한 가계부 한쪽. [changed]·[deleted]는 거래 id → 때 입니다.
Map<String, Map<String, Object?>> _side(
  List<LedgerEntry> entries, {
  List<AssetAccount>? assets,
  Map<String, int> changed = const {},
  Map<String, int> deleted = const {},
  List<String> skipped = const [],
  List<LedgerCategory> categories = const [],
}) {
  var balances = assets ?? [_bank()];
  for (final entry in entries) {
    balances = applyEntry(balances, entry);
  }
  return {
    LedgerBoxes.entries: {for (final e in entries) e.id: e.toJson()},
    LedgerBoxes.assets: {for (final a in balances) a.id: a.toJson()},
    LedgerBoxes.categories: {for (final c in categories) c.id: c.toJson()},
    LedgerBoxes.settings: {'skippedOccurrences': skipped},
    LedgerBoxes.changes: {
      for (final MapEntry(:key, :value) in changed.entries)
        'ledger_entries:$key': {'at': value, 'deleted': false},
      for (final MapEntry(:key, :value) in deleted.entries)
        'ledger_entries:$key': {'at': value, 'deleted': true},
    },
  };
}

Map<String, LedgerEntry> _entries(MergedLedger merged) => {
  for (final MapEntry(:key, :value)
      in merged.boxes[LedgerBoxes.entries]!.entries)
    key: LedgerEntry.fromJson(value! as Map<String, dynamic>),
};

AssetAccount _asset(MergedLedger merged, String id) => AssetAccount.fromJson(
  merged.boxes[LedgerBoxes.assets]![id]! as Map<String, dynamic>,
);

void main() {
  test('양쪽에만 있는 거래를 모두 남기고 잔액을 합친 거래에 맞춘다', () {
    final merged = mergeLedgers(
      _side([_spend('a'), _spend('c', amount: 30)]),
      _side([_spend('a'), _spend('d', amount: 5)]),
    );

    expect(_entries(merged).keys, unorderedEquals(['a', 'c', 'd']));
    expect(_asset(merged, 'bank').balance, 1000 - 100 - 30 - 5);
    expect(merged.conflicts, 0);
  });

  test('한쪽에서 지운 거래는 되살아나지 않고, 지운 뒤 다른 쪽에서 고친 거래는 남는다', () {
    final merged = mergeLedgers(
      _side([], deleted: {'old': 10, 'edited': 10}),
      _side(
        [_spend('old'), _spend('edited', amount: 7)],
        changed: {'edited': 20},
      ),
    );

    expect(_entries(merged).keys, ['edited']);
    expect(_asset(merged, 'bank').balance, 993);
  });

  test('다르게 고친 거래는 나중에 고친 쪽을, 때를 모르면 고른 쪽을 남긴다', () {
    final phone = _side([_spend('a', amount: 1)], changed: {'a': 20});
    final server = _side([_spend('a', amount: 2)], changed: {'a': 10});
    final newer = mergeLedgers(phone, server);
    expect(_entries(newer)['a']!.amount, 1);
    expect(_asset(newer, 'bank').balance, 999);
    expect(newer.conflicts, 0);

    final unknown = mergeLedgers(
      _side([_spend('a', amount: 1)]),
      _side([_spend('a', amount: 2)]),
      preferServer: false,
    );
    expect(unknown.conflicts, 1);
    expect(_entries(unknown)['a']!.amount, 1);
  });

  test('서버가 빈 값을 빼고 돌려줘도 같은 거래를 다르다고 보지 않는다', () {
    final phone = _side([_spend('a')]);
    final server = _side([_spend('a')]);
    for (final box in server.values) {
      for (final row in box.values.whereType<Map<String, dynamic>>()) {
        row.removeWhere((_, value) => value == null);
      }
    }

    expect(mergeLedgers(phone, server).conflicts, 0);
  });

  test('이름이 같은 자산은 거래가 백업의 자산으로 옮겨 가고 자산은 하나만 남는다', () {
    final phone = _side(
      [_spend('a', assetId: 'mine')],
      assets: [_bank(id: 'mine')],
    );
    final server = _side([_spend('b', amount: 5)]);
    final merged = mergeLedgers(phone, server);
    expect(merged.boxes[LedgerBoxes.assets]!.keys, ['bank']);
    expect(_entries(merged)['a']!.assetId, 'bank');
    expect(_asset(merged, 'bank').balance, 895);
  });

  test('양쪽에 따로 적은 같은 거래는 고른 쪽 하나만 남고, 두 번 산 것은 건수만큼 남는다', () {
    final phone = _side([_spend('a'), _spend('b'), _spend('c', day: 2)]);
    final server = _side([_spend('x')]);
    final merged = mergeLedgers(phone, server);
    expect(merged.conflicts, 1);
    expect(_entries(merged).keys, unorderedEquals(['b', 'c', 'x']));
    expect(_asset(merged, 'bank').balance, 700);
    expect(
      _entries(mergeLedgers(phone, server, preferServer: false)).keys,
      unorderedEquals(['a', 'b', 'c']),
    );
    // 합친 결과를 예전 폰과 다시 합쳐도 지운 중복이 돌아오지 않습니다.
    expect(_entries(mergeLedgers(phone, merged.boxes)), hasLength(3));
  });

  test('이름이 같은 카테고리는 하나로 합치고 거래도 그 카테고리를 가리킨다', () {
    LedgerCategory pet(String id) =>
        LedgerCategory(id: id, type: EntryType.expense, customName: '반려동물');
    final entry = LedgerEntry(
      id: 'a',
      type: EntryType.expense,
      amount: 1,
      title: '사료',
      occurredAt: DateTime(2026, 3),
      assetId: 'bank',
      category: pet('mine'),
    );
    final merged = mergeLedgers(
      _side([entry], categories: [pet('mine')]),
      _side([], categories: [pet('theirs')]),
    );

    expect(merged.boxes[LedgerBoxes.categories]!.keys, ['theirs']);
    expect(_entries(merged)['a']!.category!.id, 'theirs');
  });

  test('한쪽에서 지운 자산을 다른 쪽 거래가 쓰면 숨긴 자산으로 되살린다', () {
    final phone = _side([], assets: []);
    phone[LedgerBoxes.changes]!['ledger_assets:bank'] = {
      'at': 10,
      'deleted': true,
    };
    final merged = mergeLedgers(phone, _side([_spend('a')]));

    expect(_asset(merged, 'bank').isHidden, isTrue);
    expect(_asset(merged, 'bank').balance, 900);
  });

  group('반복 거래', () {
    List<String> due(MergedLedger merged) => [
      for (final entry in dueRecurringEntries(
        _entries(merged).values,
        DateTime(2026, 3, 18),
        skipped: {
          ...(merged.boxes[LedgerBoxes.settings]!['skippedOccurrences']!
                  as List)
              .cast<String>(),
        },
      ))
        entry.id,
    ];

    test('한쪽에서만 이어졌으면 이미 만든 회차를 다시 만들지 않는다', () {
      final merged = mergeLedgers(
        _side([_rent(1), _rent(2), _rent(3, handled: false)]),
        _side([_rent(1), _rent(2, handled: false)]),
      );
      expect(due(merged), isEmpty);
      expect(merged.conflicts, 0);
    });

    test('한쪽에서 마지막 회차를 지워 멈춘 반복은 되살아나지 않는다', () {
      final merged = mergeLedgers(
        _side([_rent(1), _rent(2)], deleted: {'rent-r202603': 10}),
        _side([_rent(1), _rent(2, handled: false)]),
      );
      expect(due(merged), isEmpty);
    });

    test('한쪽에서 그 회차만 건너뛰었으면 반복은 다음 달로 이어진다', () {
      final merged = mergeLedgers(
        _side(
          [_rent(1), _rent(2, handled: false)],
          deleted: {'rent-r202603': 10},
          skipped: ['rent-r202603'],
        ),
        _side([_rent(1), _rent(2), _rent(3, handled: false)]),
      );
      expect(due(merged), isEmpty);
      expect(_entries(merged)['rent-r202602']!.recurrenceHandled, isFalse);
      expect(_entries(merged).keys, isNot(contains('rent-r202603')));
    });

    test('한쪽에서 끈 반복은 다른 쪽이 만들어 둔 다음 회차에서도 꺼진다', () {
      final merged = mergeLedgers(
        _side(
          [_rent(1), _rent(2, handled: false, isRecurring: false)],
          changed: {'rent-r202602': 10},
        ),
        _side([_rent(1), _rent(2), _rent(3, handled: false)]),
      );
      expect(_entries(merged)['rent-r202603']!.isRecurring, isFalse);
    });

    test('한쪽에서 전체를 지운 반복은 다른 쪽이 이어 등록한 회차까지 지워진다', () {
      final merged = mergeLedgers(
        _side([], deleted: {'rent': 10, 'rent-r202602': 10}),
        _side([_rent(1), _rent(2), _rent(3, handled: false)]),
      );
      expect(_entries(merged), isEmpty);
      expect(_asset(merged, 'bank').balance, 1000);
    });

    test('한쪽에서 끝낸 뒤 다른 쪽에서 고친 회차는 남기되 더 이어지지 않는다', () {
      final merged = mergeLedgers(
        _side([_rent(1)], deleted: {'rent-r202602': 10}),
        _side(
          [_rent(1), _rent(2), _rent(3, handled: false)],
          changed: {'rent-r202603': 20},
        ),
      );
      expect(_entries(merged).keys, ['rent', 'rent-r202603']);
      expect(_entries(merged)['rent-r202603']!.isRecurring, isFalse);
    });

    test('지난 회차를 지운 적이 있어도 이어지는 반복의 새 회차는 지우지 않는다', () {
      final merged = mergeLedgers(
        _side(
          [_rent(1), _rent(3, handled: false)],
          deleted: {
            'rent-r202602': 10,
          },
        ),
        _side([_rent(1), _rent(2), _rent(3), _rent(4, handled: false)]),
      );
      expect(_entries(merged).keys, ['rent', 'rent-r202603', 'rent-r202604']);
      expect(_entries(merged)['rent-r202604']!.isRecurring, isTrue);
    });

    test('한쪽에서 정한 횟수는 다른 쪽이 이어 등록한 회차에도 적용된다', () {
      final merged = mergeLedgers(
        _side(
          [_rent(1, count: 3), _rent(2, handled: false, count: 3)],
          changed: {'rent': 10, 'rent-r202602': 10},
        ),
        _side([_rent(1), _rent(2), _rent(3, handled: false)]),
      );
      expect(
        dueRecurringEntries(_entries(merged).values, DateTime(2026, 9)),
        isEmpty,
      );
    });
  });
}

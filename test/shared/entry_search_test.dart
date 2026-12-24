import 'package:flutter_test/flutter_test.dart';
import 'package:money_diary/shared/models/ledger_entry.dart';
import 'package:money_diary/shared/util/entry_search.dart';

LedgerEntry _entry(String id, String title, int amount, int day) => LedgerEntry(
  id: id,
  type: EntryType.expense,
  amount: amount,
  title: title,
  occurredAt: DateTime(2026, 3, day),
  assetId: 'bank',
);

void main() {
  final entries = [
    _entry('a', '스타벅스 라떼', 4500, 3),
    _entry('b', 'Netflix', 17000, 10),
    _entry('c', '스타벅스 케이크', 6800, 12),
  ];
  Iterable<String> titleOf(LedgerEntry entry) => [entry.title];

  test('낱말을 여럿 적으면 모두 들어 있는 거래만 최근 것부터 찾는다', () {
    final found = searchEntries(entries, ' 스타벅스  라떼 ', textsOf: titleOf);
    expect([for (final entry in found) entry.id], ['a']);

    final all = searchEntries(entries, '스타벅스', textsOf: titleOf);
    expect([for (final entry in all) entry.id], ['c', 'a']);
  });

  test('숫자는 쉼표가 있든 없든 금액으로도 찾고, 영문은 대소문자를 가리지 않는다', () {
    expect(searchEntries(entries, '4500', textsOf: titleOf).single.id, 'a');
    expect(searchEntries(entries, '17,000', textsOf: titleOf).single.id, 'b');
    expect(searchEntries(entries, 'netflix', textsOf: titleOf).single.id, 'b');
  });

  test('검색어가 비어 있으면 아무것도 찾지 않는다', () {
    expect(searchEntries(entries, '   ', textsOf: titleOf), isEmpty);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:money_diary/shared/models/asset_account.dart';
import 'package:money_diary/shared/models/entry_form_error.dart';
import 'package:money_diary/shared/models/ledger_book.dart';
import 'package:money_diary/shared/models/ledger_category.dart';
import 'package:money_diary/shared/models/ledger_entry.dart';
import 'package:money_diary/shared/util/entry_form.dart';
import 'package:money_diary/shared/util/ledger_calculator.dart';

void main() {
  const bank = AssetAccount(
    id: 'bank',
    name: '통장',
    kind: AssetKind.bank,
    balance: 0,
  );
  const cash = AssetAccount(
    id: 'cash',
    name: '현금',
    kind: AssetKind.cash,
    balance: 0,
  );

  test('이체는 받는 자산이 없거나 보내는 자산과 같으면 저장할 수 없다', () {
    Set<EntryFormError> check(String? to) => validateEntry(
      type: EntryType.transfer,
      amount: 1000,
      assetId: 'a',
      toAssetId: to,
    );

    expect(check(null), {EntryFormError.toAsset});
    expect(check('a'), {EntryFormError.sameAsset});
    expect(check('b'), isEmpty);
  });

  test('지출을 이체로 바꿔 저장하면 카테고리와 프로젝트가 남지 않고 이름은 자산으로 채운다', () {
    final entry = composeEntry(
      type: EntryType.transfer,
      amount: 1000,
      title: ' ',
      memo: '',
      occurredAt: DateTime(2026, 3, 18),
      asset: bank,
      toAsset: cash,
      category: LedgerCategory.food,
      categoryLabel: '식비',
      projectId: 'trip',
    );

    expect(entry.title, '통장 → 현금');
    expect(entry.toAssetId, 'cash');
    expect(entry.category, isNull);
    expect(entry.projectId, isNull);
  });

  test('31일에 건 반복은 말일로 당겨진 회차의 금액만 고쳐도 31일을 지킨다', () {
    final february = LedgerEntry(
      id: 'rent-r202602',
      type: EntryType.expense,
      amount: 100,
      title: '월세',
      occurredAt: DateTime(2026, 2, 28, 9),
      assetId: 'bank',
      isRecurring: true,
      recurringDay: 31,
      recurrenceHandled: true,
    );
    LedgerEntry edit(DateTime at) => composeEntry(
      type: february.type,
      amount: 200,
      title: february.title,
      memo: '',
      occurredAt: at,
      asset: bank,
      categoryLabel: '',
      interval: RecurrenceInterval.monthly,
      editing: february,
    );

    final kept = edit(DateTime(2026, 2, 28, 21));
    expect(kept.id, february.id);
    expect(kept.recurringDay, 31);
    expect(kept.recurrenceHandled, isTrue);
    expect(edit(DateTime(2026, 2, 20)).recurringDay, 20);
  });

  test('다음 거래를 이미 만든 회차에서 횟수를 바꾸면 차례인 회차부터 새 횟수로 마지막 날을 셈한다', () {
    final january = LedgerEntry(
      id: 'saving',
      type: EntryType.expense,
      amount: 100,
      title: '적금',
      occurredAt: DateTime(2026, 1, 10, 9),
      assetId: 'bank',
      isRecurring: true,
      recurringDay: 10,
      recurrenceHandled: true,
    );
    final february = january.asNextOccurrence(
      id: 'saving-r202602',
      occurredAt: DateTime(2026, 2, 10, 9),
    );
    LedgerEntry? preview(LedgerBook book) => recurrencePreview(
      book,
      occurredAt: january.occurredAt,
      interval: RecurrenceInterval.monthly,
      recurrenceCount: 4,
      editing: january,
    );

    final book = LedgerBook(entries: [january, february]);
    final pending = preview(book)!;
    expect(pending.id, february.id);
    expect(
      lastOccurrence(book.entries, pending)!.occurredAt,
      DateTime(2026, 4, 10, 9),
    );
    // 차례인 회차의 반복이 꺼져 있으면 멈춘 반복입니다.
    expect(
      preview(LedgerBook(entries: [january, february.withoutRecurrence()])),
      isNull,
    );
  });
}

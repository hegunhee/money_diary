import 'package:flutter_test/flutter_test.dart';
import 'package:money_diary/shared/models/asset_account.dart';
import 'package:money_diary/shared/models/ledger_category.dart';
import 'package:money_diary/shared/models/ledger_entry.dart';
import 'package:money_diary/shared/util/entry_form.dart';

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
}

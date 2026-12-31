import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:money_diary/shared/controllers/ledger_controller.dart';
import 'package:money_diary/shared/controllers/today_controller.dart';
import 'package:money_diary/shared/models/asset_account.dart';
import 'package:money_diary/shared/models/entry_delete_choice.dart';
import 'package:money_diary/shared/models/ledger_book.dart';
import 'package:money_diary/shared/models/ledger_entry.dart';
import 'package:money_diary/shared/repositories/ledger_repository.dart';
import 'package:money_diary/shared/util/ledger_calculator.dart';

import '../helpers/pump_app.dart';

LedgerEntry _rent(String id, DateTime at, int amount, {bool handled = true}) =>
    LedgerEntry(
      id: id,
      type: EntryType.expense,
      amount: amount,
      title: '월세',
      occurredAt: at,
      assetId: 'bank',
      isRecurring: true,
      recurrenceHandled: handled,
    );

/// 1~3월 매달 10일에 나간 월세 시리즈. 2월 회차만 금액을 150으로 고쳐 두었습니다.
LedgerBook _rentBook() => LedgerBook(
  assets: const [
    AssetAccount(id: 'bank', name: '통장', kind: AssetKind.bank, balance: -350),
  ],
  entries: [
    _rent('rent', DateTime(2026, 1, 10), 100),
    _rent('rent-r202602', DateTime(2026, 2, 10), 150),
    _rent('rent-r202603', DateTime(2026, 3, 10), 100, handled: false),
  ],
);

ProviderContainer _container(LedgerBook book) {
  final container = ProviderContainer(
    overrides: [
      ledgerRepositoryProvider.overrideWithValue(FakeLedgerRepository(book)),
      todayProvider.overrideWithValue(DateTime(2026, 3, 18)),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('반복 회차의 날짜를 당겨 지난 회차를 덮어써도 잔액은 남은 거래와 맞는다', () async {
    final container = _container(_rentBook());
    final book = await container.read(ledgerProvider.future);
    final last = book.entries.last;

    await container
        .read(ledgerProvider.notifier)
        .updateEntry(
          LedgerEntry(
            id: last.id,
            type: last.type,
            amount: last.amount,
            title: last.title,
            occurredAt: DateTime(2026, 1, 25),
            assetId: last.assetId,
            isRecurring: true,
          ),
        );

    final after = container.read(ledgerProvider).requireValue;
    final spent = after.entries.fold(0, (sum, entry) => sum + entry.amount);
    expect(after.assetById('bank')!.balance, -spent);
  });

  test('지난 회차에서 반복을 끄면 다음 거래를 만들 회차의 반복도 꺼진다', () async {
    final container = _container(_rentBook());
    final book = await container.read(ledgerProvider.future);
    final first = book.entries.first;

    await container
        .read(ledgerProvider.notifier)
        .updateEntry(first.withoutRecurrence());

    final after = container.read(ledgerProvider).requireValue;
    expect(
      after.entries.where(
        (entry) => entry.isRecurring && !entry.recurrenceHandled,
      ),
      isEmpty,
    );
  });

  test('거래를 동시에 두 건 더해도 둘 다 상태와 잔액에 남는다', () async {
    final container = _container(_rentBook());
    await container.read(ledgerProvider.future);
    final controller = container.read(ledgerProvider.notifier);
    LedgerEntry lunch(String id) => LedgerEntry(
      id: id,
      type: EntryType.expense,
      amount: 10,
      title: '점심',
      occurredAt: DateTime(2026, 3, 18, 12),
      assetId: 'bank',
    );

    await Future.wait([
      controller.addEntry(lunch('a')),
      controller.addEntry(lunch('b')),
    ]);

    final after = container.read(ledgerProvider).requireValue;
    expect(after.entries.map((entry) => entry.id), containsAll(['a', 'b']));
    expect(after.assetById('bank')!.balance, -370);
  });

  test('다음 차례인 반복 회차만 지우면 그 회차는 다시 생기지 않고 다음 달부터 이어 등록된다', () async {
    final container = _container(_rentBook());
    final book = await container.read(ledgerProvider.future);
    final controller = container.read(ledgerProvider.notifier);

    await controller.deleteEntry(book.entries.last);
    await controller.registerDueRecurring();

    final after = container.read(ledgerProvider).requireValue;
    expect(after.entries.map((entry) => entry.id), ['rent', 'rent-r202602']);
    expect(after.assetById('bank')!.balance, -250);
    expect(
      dueRecurringEntries(
        after.entries,
        DateTime(2026, 4, 12),
        skipped: after.skippedOccurrences,
      ).map((entry) => (entry.id, entry.recurrenceHandled)),
      [('rent-r202602', true), ('rent-r202604', false)],
    );
  });

  group('적금 이체 반복을 지울 때', () {
    // 1~3월 매달 10일에 통장에서 적금으로 100씩 옮긴 시리즈
    LedgerEntry saving(String id, int month, {bool handled = true}) =>
        LedgerEntry(
          id: id,
          type: EntryType.transfer,
          amount: 100,
          title: '적금',
          occurredAt: DateTime(2026, month, 10),
          assetId: 'bank',
          toAssetId: 'saving',
          isRecurring: true,
          recurrenceHandled: handled,
        );
    LedgerBook savingBook() => LedgerBook(
      assets: const [
        AssetAccount(
          id: 'bank',
          name: '통장',
          kind: AssetKind.bank,
          balance: 700,
        ),
        AssetAccount(
          id: 'saving',
          name: '적금',
          kind: AssetKind.bank,
          balance: 300,
        ),
      ],
      entries: [
        saving('s', 1),
        saving('s-r202602', 2),
        saving('s-r202603', 3, handled: false),
      ],
    );

    /// [ids]를 [choice]로 차례로 지운 뒤의 가계부
    Future<LedgerBook> deleted(
      List<String> ids,
      EntryDeleteChoice choice,
    ) async {
      final container = _container(savingBook());
      final book = await container.read(ledgerProvider.future);
      final controller = container.read(ledgerProvider.notifier);
      for (final id in ids) {
        await controller.deleteEntry(
          book.entries.firstWhere((entry) => entry.id == id),
          choice: choice,
        );
      }
      return container.read(ledgerProvider).requireValue;
    }

    List<int> balances(LedgerBook book) => [
      book.assetById('bank')!.balance,
      book.assetById('saving')!.balance,
    ];
    // 두 달 뒤에 앱을 열었을 때 새로 등록되는 회차
    List<String> addedByMay(LedgerBook book) => [
      for (final entry in dueRecurringEntries(
        book.entries,
        DateTime(2026, 5, 20),
        skipped: book.skippedOccurrences,
      ))
        if (!book.entries.any((other) => other.id == entry.id)) entry.id,
    ];

    test('이 회차만 지우면 한 건만 되돌리고 반복은 이어진다', () async {
      final after = await deleted(['s-r202602'], EntryDeleteChoice.onlyThis);

      expect(after.entries.map((entry) => entry.id), ['s', 's-r202603']);
      expect(balances(after), [800, 200]);
      expect(addedByMay(after), ['s-r202604', 's-r202605']);
    });

    test('지난 회차와 다음 차례 회차를 하나씩 지워도 지운 회차가 되살아나지 않는다', () async {
      final after = await deleted([
        's-r202602',
        's-r202603',
      ], EntryDeleteChoice.onlyThis);

      expect(balances(after), [900, 100]);
      expect(addedByMay(after), ['s-r202604', 's-r202605']);
    });

    test('이 회차부터 지우면 지난 회차는 남고 반복이 끝난다', () async {
      final after = await deleted([
        's-r202602',
      ], EntryDeleteChoice.thisAndFollowing);

      expect(after.entries.map((entry) => entry.id), ['s']);
      expect(balances(after), [900, 100]);
      expect(addedByMay(after), isEmpty);
    });

    test('전체를 지우면 지난 회차까지 모두 되돌리고 반복이 끝난다', () async {
      final after = await deleted(['s-r202603'], EntryDeleteChoice.wholeSeries);

      expect(after.entries, isEmpty);
      expect(balances(after), [1000, 0]);
      expect(addedByMay(after), isEmpty);
    });
  });

  test('지난 회차에서 반복 횟수를 정하면 다음 차례 회차도 그 횟수에서 끝난다', () async {
    final container = _container(_rentBook());
    final book = await container.read(ledgerProvider.future);
    final first = book.entries.first;

    await container
        .read(ledgerProvider.notifier)
        .updateEntry(
          LedgerEntry(
            id: first.id,
            type: first.type,
            amount: first.amount,
            title: first.title,
            occurredAt: first.occurredAt,
            assetId: first.assetId,
            isRecurring: true,
            recurrenceHandled: true,
            recurrenceCount: 4,
          ),
        );

    final after = container.read(ledgerProvider).requireValue;
    expect(
      dueRecurringEntries(
        after.entries,
        DateTime(2026, 12, 31),
      ).map((entry) => entry.id),
      ['rent-r202603', 'rent-r202604'],
    );
  });
}

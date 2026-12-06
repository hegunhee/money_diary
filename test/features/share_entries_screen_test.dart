import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_diary/features/report/screens/share_entries_screen.dart';
import 'package:money_diary/shared/models/ledger_entry.dart';

import '../helpers/pump_app.dart';
import '../helpers/sample_ledger.dart';

ShareEntriesScreen _expenses() => ShareEntriesScreen(
  titles: const ['총 지출'],
  matchers: [(entry) => entry.type == EntryType.expense],
);

void main() {
  testWidgets('거래를 꾹 누르면 지울지 묻고, 취소하면 남고 삭제하면 합계에서 빠진다', (tester) async {
    final repository = await pumpApp(tester, _expenses());

    await tester.scrollUntilVisible(
      find.text('삼진어묵'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.longPress(find.text('삼진어묵'));
    await tester.pumpAndSettle();
    expect(find.textContaining('-18,200원 내역을 지울까요?'), findsOneWidget);
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(repository.deleted, isEmpty);
    expect(find.text('삼진어묵'), findsOneWidget);

    await tester.longPress(find.text('삼진어묵'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('삭제'));
    await tester.pumpAndSettle();

    expect(repository.deleted, hasLength(1));
    expect(find.text('삼진어묵'), findsNothing);
    await tester.drag(find.byType(ListView), const Offset(0, 3000));
    await tester.pumpAndSettle();
    expect(find.text('-2,166,300원'), findsOneWidget);
  });

  testWidgets('큰 지출이 같은 날 여럿 있어도 날짜 머리줄과 거래 줄이 화면 밖으로 넘치지 않는다', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(393, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final sample = buildSampleLedger(designToday);
    LedgerEntry big(String id, int amount) => LedgerEntry(
      id: id,
      type: EntryType.expense,
      amount: amount,
      title: '회사 앞 수제버거집 팀 회식',
      occurredAt: designToday,
      assetId: 'hyundai-card',
      projectId: 'japan-trip',
    );
    await pumpApp(
      tester,
      _expenses(),
      book: sample.copyWith(
        entries: [
          ...sample.entries,
          big('big-1', 15800000),
          big('big-2', 12345000),
        ],
      ),
    );

    expect(tester.takeException(), isNull);
  });
}

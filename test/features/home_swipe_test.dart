import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_diary/features/home/screens/home_screen.dart';

import '../helpers/pump_app.dart';

void main() {
  testWidgets('홈의 거래 줄을 밀면 지울지 묻고, 취소하면 남고 삭제하면 목록에서 빠진다', (tester) async {
    tester.view.physicalSize = const Size(430, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = await pumpApp(tester, const HomeScreen());

    await tester.scrollUntilVisible(
      find.text('삼진어묵'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.drag(find.text('삼진어묵'), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(find.textContaining('-18,200원 내역을 지울까요?'), findsOneWidget);
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(repository.deleted, isEmpty);
    expect(find.text('삼진어묵'), findsOneWidget);

    await tester.drag(find.text('삼진어묵'), const Offset(-500, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('삭제').last);
    await tester.pumpAndSettle();

    expect(repository.deleted, hasLength(1));
    expect(find.text('삼진어묵'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

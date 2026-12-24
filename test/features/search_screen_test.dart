import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_diary/features/search/screens/search_screen.dart';

import '../helpers/pump_app.dart';

void main() {
  testWidgets('거래 이름에 없는 자산 이름·메모로도 거래를 찾는다', (tester) async {
    await pumpApp(tester, const SearchScreen());

    await tester.enterText(find.byType(TextField), '현금');
    await tester.pumpAndSettle();
    expect(find.text('경조사비'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '생활비');
    await tester.pumpAndSettle();
    expect(find.text('토스뱅크 → 카카오뱅크'), findsOneWidget);
    expect(find.text('경조사비'), findsNothing);

    await tester.enterText(find.byType(TextField), '없는 내역');
    await tester.pumpAndSettle();
    expect(find.text('맞는 내역이 없어요.'), findsOneWidget);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_diary/features/search/screens/search_screen.dart';

import '../helpers/pump_app.dart';

/// 검색어를 적고 입력이 멈춘 뒤까지 기다립니다.
Future<void> _search(WidgetTester tester, String query) async {
  await tester.enterText(find.byType(TextField), query);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('거래 이름에 없는 자산 이름·메모로도 거래를 찾는다', (tester) async {
    await pumpApp(tester, const SearchScreen());

    await _search(tester, '현금');
    expect(find.text('경조사비'), findsOneWidget);

    await _search(tester, '생활비');
    expect(find.text('토스뱅크 → 카카오뱅크'), findsOneWidget);
    expect(find.text('경조사비'), findsNothing);

    await _search(tester, '없는 내역');
    expect(find.text('맞는 내역이 없어요.'), findsOneWidget);
  });

  testWidgets('글자를 치는 동안에는 결과를 바꾸지 않고, 입력이 멈추면 찾는다', (tester) async {
    await pumpApp(tester, const SearchScreen());

    await tester.enterText(find.byType(TextField), '현');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(find.byType(TextField), '현금');
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('경조사비'), findsNothing);

    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('경조사비'), findsOneWidget);
  });
}

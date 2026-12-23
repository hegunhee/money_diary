import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:money_diary/features/assets/screens/assets_screen.dart';
import 'package:money_diary/shared/controllers/ledger_controller.dart';
import 'package:money_diary/shared/models/asset_account.dart';
import 'package:money_diary/shared/models/ledger_book.dart';
import 'package:money_diary/shared/util/ledger_calculator.dart';
import 'package:money_diary/shared/util/won_format.dart';
import 'package:money_diary/shared/widgets/app_filter_chip.dart';

import '../helpers/pump_app.dart';
import '../helpers/sample_ledger.dart';

void main() {
  testWidgets('자산을 더하면 순자산에 반영된다', (tester) async {
    tester.view.physicalSize = const Size(430, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpApp(tester, const AssetsScreen());
    expect(find.text('18,450,200'), findsOneWidget);

    await tester.tap(find.text('자산 추가'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();
    expect(find.text('이름을 입력해 주세요.'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, '비상금 통장');
    await tester.enterText(find.byType(TextField).last, '1000000');
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();
    expect(find.text('비상금 통장'), findsOneWidget);
    expect(find.text('19,450,200'), findsOneWidget);
  });

  testWidgets('거래에 쓰인 자산을 지우면 목록과 순자산에서 빠지고, 같은 이름으로 다시 만들면 되살릴 수 있다', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpApp(tester, const AssetsScreen());
    final container = ProviderScope.containerOf(
      tester.element(find.byType(AssetsScreen)),
    );
    LedgerBook book() => container.read(ledgerProvider).value!;
    final toss = book().assets.singleWhere((a) => a.name == '토스뱅크');
    expect(book().entries.any((e) => e.assetId == toss.id), isTrue);

    await tester.longPress(find.text('토스뱅크'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('이 자산 삭제'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('삭제'));
    await tester.pumpAndSettle();
    expect(find.text('토스뱅크'), findsNothing);
    expect(
      find.text(formatWon(netWorth(book().visibleAssets))),
      findsOneWidget,
    );
    expect(book().assetById(toss.id)!.isHidden, isTrue);

    await tester.tap(find.text('자산 추가'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '토스뱅크');
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('되살리기'));
    await tester.pumpAndSettle();

    expect(find.text('토스뱅크'), findsOneWidget);
    expect(book().assets.where((a) => a.name == '토스뱅크'), hasLength(1));
    expect(book().assetById(toss.id)!.isHidden, isFalse);
  });

  testWidgets('자산 종류 탭을 고르면 그 종류의 자산만 보인다', (tester) async {
    tester.view.physicalSize = const Size(430, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpApp(tester, const AssetsScreen());

    await tester.tap(find.widgetWithText(AppFilterChip, '투자·청약'));
    await tester.pumpAndSettle();
    expect(find.text('주택청약'), findsOneWidget);
    expect(find.text('증권 계좌'), findsOneWidget);
    expect(find.text('토스뱅크'), findsNothing);

    await tester.tap(find.text('전체'));
    await tester.pumpAndSettle();
    expect(find.text('토스뱅크'), findsOneWidget);
  });

  testWidgets(
    '더한 자산 카테고리에 넣은 자산은 그 카테고리로 묶여 순자산에 더해지고, 자산이 있는 카테고리는 지워지지 않는다',
    (
      tester,
    ) async {
      tester.view.physicalSize = const Size(430, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpApp(tester, const AssetsScreen());

      await tester.tap(find.text('자산 추가'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '비상금 통장');
      await tester.tap(find.widgetWithText(AppFilterChip, '카테고리 추가').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, '카테고리 이름'),
        '비상금',
      );
      await tester.tap(find.text('저장').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, '1000000');
      await tester.tap(find.text('저장'));
      await tester.pumpAndSettle();
      expect(find.text('비상금 1개'), findsOneWidget);
      expect(find.text('19,450,200'), findsOneWidget);

      final chip = find.widgetWithText(AppFilterChip, '비상금');
      await tester.ensureVisible(chip);
      await tester.pumpAndSettle();
      await tester.longPress(chip);
      await tester.pumpAndSettle();
      await tester.tap(find.text('삭제'));
      await tester.pumpAndSettle();
      expect(
        find.text('이 카테고리에 자산이 있어 지울 수 없어요. 자산을 다른 카테고리로 옮겨 주세요.'),
        findsOneWidget,
      );
    },
  );

  testWidgets('자산을 왼쪽으로 밀면 바로 지우지 않고 지울지 묻는다', (tester) async {
    tester.view.physicalSize = const Size(430, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = await pumpApp(tester, const AssetsScreen());

    await tester.drag(find.text('주택청약'), const Offset(-360, 0));
    await tester.pumpAndSettle();
    expect(
      find.text("'주택청약' 자산을 지울까요? 이 자산으로 적은 내역은 그대로 남아요."),
      findsOneWidget,
    );

    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(find.text('주택청약'), findsOneWidget);
    expect(repository.book.assets, hasLength(8));
  });

  testWidgets('자산별 예산을 정하면 이번 달 쓴 금액과 함께 보이고, 자산을 고쳐도 예산이 남는다', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = await pumpApp(tester, const AssetsScreen());

    await tester.tap(find.text('한 달 지출 예산'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, '현대카드 ZERO'),
      '1000000',
    );
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();
    final spent = assetSpent(
      entriesInMonth(repository.book.entries, designToday),
      'hyundai-card',
    );
    expect(find.text('₩ ${formatWon(spent)} / ₩ 1,000,000'), findsOneWidget);

    await tester.longPress(find.text('현대카드 ZERO').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('자산 수정'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();
    expect(find.text('₩ ${formatWon(spent)} / ₩ 1,000,000'), findsOneWidget);
  });

  testWidgets('잔액이 음수인 자산은 이름만 고쳐 저장해도 음수로 남는다', (tester) async {
    tester.view.physicalSize = const Size(430, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final sample = buildSampleLedger(designToday);
    await pumpApp(
      tester,
      const AssetsScreen(),
      book: sample.copyWith(
        assets: [
          for (final asset in sample.assets)
            asset.id == 'cash' ? asset.withBalance(-10000) : asset,
        ],
      ),
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(AssetsScreen)),
    );
    AssetAccount cash() =>
        container.read(ledgerProvider).value!.assetById('cash')!;

    await tester.longPress(find.text('현금').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('자산 수정'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '지갑');
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();

    expect(cash().name, '지갑');
    expect(cash().balance, -10000);
  });

  testWidgets('내역이 있는 계좌는 카드로 종류를 바꿀 수 없어 잔액이 어긋나지 않는다', (tester) async {
    tester.view.physicalSize = const Size(430, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpApp(tester, const AssetsScreen());
    final container = ProviderScope.containerOf(
      tester.element(find.byType(AssetsScreen)),
    );
    AssetAccount shinhan() =>
        container.read(ledgerProvider).value!.assetById('shinhan-bank')!;

    await tester.longPress(find.text('신한 주거래통장').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('자산 수정'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(AppFilterChip, '신용카드').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('내역이 있는 자산은 계좌·현금과 카드·간편결제 사이로'),
      findsOneWidget,
    );
    expect(shinhan().kind, AssetKind.bank);
  });
}

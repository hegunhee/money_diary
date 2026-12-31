import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:money_diary/core/themes/app_theme.dart';
import 'package:money_diary/features/account/models/account.dart';
import 'package:money_diary/features/account/repositories/account_repository.dart';
import 'package:money_diary/features/account/screens/account_gate.dart';
import 'package:money_diary/features/main/screens/main_screen.dart';
import 'package:money_diary/shared/controllers/today_controller.dart';
import 'package:money_diary/shared/repositories/ledger_repository.dart';

import '../helpers/pump_app.dart';

/// 게스트를 골랐는지만 메모리에 들고 있는 계정 저장소
class _FakeAccountRepository implements AccountRepository {
  AccountMode mode = AccountMode.undecided;

  @override
  Future<Account> current() async => Account(mode: mode);

  @override
  Future<Account> continueAsGuest() async {
    mode = AccountMode.guest;
    return const Account(mode: AccountMode.guest);
  }

  @override
  Future<Account?> signInWithGoogle() async => null;

  @override
  Future<bool> deleteAccount() async {
    await signOut();
    return true;
  }

  @override
  Future<Account> signOut() => continueAsGuest();
}

Future<_FakeAccountRepository> _pumpGate(
  WidgetTester tester, {
  AccountMode mode = AccountMode.undecided,
}) async {
  final accounts = _FakeAccountRepository()..mode = mode;
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        accountRepositoryProvider.overrideWithValue(accounts),
        ledgerRepositoryProvider.overrideWithValue(FakeLedgerRepository()),
        todayProvider.overrideWithValue(designToday),
      ],
      child: MaterialApp(theme: AppTheme.lightTheme, home: const AccountGate()),
    ),
  );
  await tester.pumpAndSettle();
  return accounts;
}

void main() {
  testWidgets('처음 켜면 백업 안내와 함께 시작 방법을 묻고, 게스트로 시작하면 가계부가 열린다', (
    tester,
  ) async {
    final accounts = await _pumpGate(tester);

    expect(find.byType(MainScreen), findsNothing);
    expect(find.textContaining('게스트는 이 폰에만 저장돼요'), findsOneWidget);

    await tester.tap(find.text('게스트로 시작하기'));
    await tester.pumpAndSettle();

    expect(accounts.mode, AccountMode.guest);
    expect(find.byType(MainScreen), findsOneWidget);
  });

  testWidgets('이미 게스트로 고른 적이 있으면 시작 화면 없이 가계부를 연다', (tester) async {
    await _pumpGate(tester, mode: AccountMode.guest);

    expect(find.byType(MainScreen), findsOneWidget);
  });
}

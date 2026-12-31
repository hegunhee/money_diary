import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:money_diary/features/account/controllers/account_controller.dart';
import 'package:money_diary/features/account/models/account.dart';
import 'package:money_diary/features/account/screens/welcome_screen.dart';
import 'package:money_diary/features/main/screens/main_screen.dart';

/// 처음 켰을 때는 시작 화면을, 게스트나 구글을 고른 뒤에는 가계부를 보여 줍니다.
///
/// 계정을 읽지 못해도 가계부는 이 폰에 있으므로 가계부를 보여 줍니다.
class AccountGate extends ConsumerWidget {
  const AccountGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      switch (ref.watch(accountProvider)) {
        AsyncData(value: Account(mode: AccountMode.undecided)) =>
          const WelcomeScreen(),
        AsyncLoading() => const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        ),
        _ => const MainScreen(),
      };
}

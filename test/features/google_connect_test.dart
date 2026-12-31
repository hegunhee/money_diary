import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:money_diary/core/themes/app_theme.dart';
import 'package:money_diary/features/account/models/account.dart';
import 'package:money_diary/features/account/repositories/account_repository.dart';
import 'package:money_diary/features/account/repositories/backup_repository.dart';
import 'package:money_diary/features/account/screens/account_gate.dart';
import 'package:money_diary/shared/controllers/today_controller.dart';
import 'package:money_diary/shared/models/ledger_entry.dart';
import 'package:money_diary/shared/models/ledger_write.dart';
import 'package:money_diary/shared/repositories/ledger_repository.dart';

import '../helpers/pump_app.dart';

typedef _Boxes = Map<String, Map<String, Object?>>;

class _Accounts implements AccountRepository {
  var account = const Account(mode: AccountMode.undecided);

  @override
  Future<Account> current() async => account;

  @override
  Future<Account> continueAsGuest() async =>
      account = const Account(mode: AccountMode.guest);

  @override
  Future<Account?> signInWithGoogle() async =>
      account = const Account(mode: AccountMode.google, uid: 'me');

  @override
  Future<bool> deleteAccount() async => true;

  @override
  Future<Account> signOut() => continueAsGuest();
}

class _Backups implements BackupRepository {
  _Backups(this.boxes);

  _Boxes boxes;

  @override
  void mirror(String uid, LedgerWrite write) {}

  @override
  Future<void> uploadAll(String uid, _Boxes boxes) async => this.boxes = boxes;

  @override
  Future<void> deleteAll(String uid) async {}

  @override
  Future<DateTime?> lastBackupAt(String uid) async {
    // 서버 응답을 기다리는 사이 시작 화면이 가계부로 바뀌는 실제 순서를 따릅니다.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    return DateTime(2026, 3, 17);
  }

  @override
  Future<_Boxes> download(String uid) async => boxes;
}

class _Phone extends FakeLedgerRepository {
  _Phone(this.boxes);

  _Boxes boxes;

  @override
  Future<_Boxes> snapshot() async => boxes;

  @override
  Future<void> replaceAll(_Boxes boxes) async => this.boxes = boxes;
}

_Boxes _spent(String id, int amount) => {
  'ledger_entries': {
    id: LedgerEntry(
      id: id,
      type: EntryType.expense,
      amount: amount,
      title: '점심',
      occurredAt: DateTime(2026, 3, 18),
      assetId: 'cash',
    ).toJson(),
  },
};

void main() {
  Future<(_Accounts, _Phone, _Backups)> start(
    WidgetTester tester, {
    required _Boxes phone,
    required _Boxes server,
  }) async {
    final fakes = (_Accounts(), _Phone(phone), _Backups(server));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          accountRepositoryProvider.overrideWithValue(fakes.$1),
          ledgerRepositoryProvider.overrideWithValue(fakes.$2),
          backupRepositoryProvider.overrideWithValue(fakes.$3),
          todayProvider.overrideWithValue(designToday),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const AccountGate(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Google로 시작하고 백업하기'));
    await tester.pumpAndSettle();
    return fakes;
  }

  testWidgets('시작 화면에서 로그인할 때 충돌이 없으면 묻지 않고 합쳐 폰과 서버에 모두 남긴다', (
    tester,
  ) async {
    final (accounts, phone, backups) = await start(
      tester,
      phone: _spent('a', 1),
      server: _spent('b', 2),
    );

    expect(find.byType(AlertDialog), findsNothing);
    expect(accounts.account.mode, AccountMode.google);
    expect(phone.boxes['ledger_entries']!.keys, unorderedEquals(['a', 'b']));
    expect(backups.boxes, phone.boxes);
  });

  testWidgets('충돌이 있으면 한 번 물어 고른 쪽을 남긴다', (tester) async {
    final (_, phone, backups) = await start(
      tester,
      phone: _spent('a', 1),
      server: _spent('a', 2),
    );
    expect(backups.boxes, _spent('a', 2));

    await tester.tap(find.text('이 폰 기록'));
    await tester.pumpAndSettle();

    expect((phone.boxes['ledger_entries']!['a']! as Map)['amount'], 1);
    expect(backups.boxes, phone.boxes);
  });

  testWidgets('고르지 않고 닫으면 양쪽을 그대로 두고 게스트로 남는다', (tester) async {
    final (accounts, phone, backups) = await start(
      tester,
      phone: _spent('a', 1),
      server: _spent('a', 2),
    );

    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    expect(accounts.account.mode, AccountMode.guest);
    expect(phone.boxes, _spent('a', 1));
    expect(backups.boxes, _spent('a', 2));
  });
}

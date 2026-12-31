import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:money_diary/features/account/models/account.dart';
import 'package:money_diary/features/account/models/connect_result.dart';
import 'package:money_diary/features/account/repositories/account_repository.dart';
import 'package:money_diary/features/account/repositories/backup_repository.dart';
import 'package:money_diary/shared/controllers/ledger_controller.dart';
import 'package:money_diary/shared/models/ledger_boxes.dart';
import 'package:money_diary/shared/models/ledger_write.dart';
import 'package:money_diary/shared/repositories/analytics_repository.dart';
import 'package:money_diary/shared/repositories/ledger_repository.dart';
import 'package:money_diary/shared/util/ledger_merge.dart';

/// 지금 계정(게스트·구글) Provider
final accountProvider = AsyncNotifierProvider<AccountController, Account>(
  AccountController.new,
);

/// 구글로 로그인해 있으면 가계부에 쓴 내용을 서버 백업에도 옮깁니다.
///
/// 앱의 `ProviderScope` 에서 [ledgerWriteListenerProvider] 를 이것으로 바꿔 끼웁니다.
/// 저장소가 컨트롤러를 모르게 하려고 이렇게 잇습니다.
void Function(LedgerWrite) backupOnWrite(Ref ref) => (write) {
  final account = ref.read(accountProvider).value;
  final uid = account?.uid;
  if (account != null && account.canBackup && uid != null) {
    ref.read(backupRepositoryProvider).mirror(uid, write);
  }
};

/// 게스트로 쓸지, 구글로 로그인해 백업할지를 다룹니다.
class AccountController extends AsyncNotifier<Account> {
  AccountRepository get _accounts => ref.read(accountRepositoryProvider);

  BackupRepository get _backups => ref.read(backupRepositoryProvider);

  LedgerRepository get _ledger => ref.read(ledgerRepositoryProvider);

  @override
  Future<Account> build() => _accounts.current();

  /// 게스트로 시작합니다.
  Future<void> continueAsGuest() async {
    state = AsyncData(await _accounts.continueAsGuest());
  }

  /// 구글로 로그인하고 백업을 맞춥니다.
  ///
  /// 서버에 백업이 없으면 이 폰의 가계부를 올리고, 있으면 둘을 합쳐 양쪽에 저장합니다.
  /// 충돌이 있을 때만 [askPreferServer]에 충돌 수를 넘겨 백업을 남길지(true) 이 폰을
  /// 남길지(false) 묻습니다. null이면 양쪽을 그대로 두고 게스트로 남습니다.
  ///
  /// 백업을 다 맞춘 뒤에 구글 계정으로 바꿉니다. 먼저 바꾸면 시작 화면이 가계부로 넘어가
  /// 충돌을 물을 수 없고, 합치기 전의 기록이 서버 백업을 덮습니다.
  Future<ConnectResult> connectGoogle({
    required Future<bool?> Function(int conflicts) askPreferServer,
  }) async {
    final Account? account;
    try {
      account = await _accounts.signInWithGoogle();
    } on Object {
      await signOut();
      return ConnectResult.signInFailed;
    }
    if (account == null) {
      return ConnectResult.canceled;
    }
    try {
      final uid = account.uid!;
      final hasBackup = await _backups.lastBackupAt(uid) != null;
      if (hasBackup && !await _mergeBackup(uid, askPreferServer)) {
        await signOut();
        return ConnectResult.canceled;
      }
      await _backups.uploadAll(uid, await _ledger.snapshot());
      ref.read(analyticsRepositoryProvider).googleConnected(merged: hasBackup);
      state = AsyncData(account);
      return ConnectResult.connected;
    } on Object {
      await signOut();
      return ConnectResult.backupFailed;
    }
  }

  /// 서버 백업을 이 폰의 가계부에 합칩니다. 충돌을 고르지 않고 그만두면 false 입니다.
  ///
  /// 서버보다 이 폰에 먼저 씁니다. 서버에 올리다 실패해도 합친 내용이 폰에 남아, 다시 합치면
  /// 됩니다.
  Future<bool> _mergeBackup(
    String uid,
    Future<bool?> Function(int conflicts) askPreferServer,
  ) async {
    final phone = await _ledger.snapshot();
    final server = await _backups.download(uid);
    var merged = mergeLedgers(phone, server);
    // 거래를 적은 적 없는 새 폰은 묻지 않고 백업을 따릅니다.
    final isNewPhone = phone[LedgerBoxes.entries]?.isEmpty ?? true;
    if (merged.conflicts > 0 && !isNewPhone) {
      final preferServer = await askPreferServer(merged.conflicts);
      if (preferServer == null) {
        return false;
      }
      if (!preferServer) {
        merged = mergeLedgers(phone, server, preferServer: false);
      }
    }
    await _ledger.replaceAll(merged.boxes);
    ref.invalidate(ledgerProvider);
    return true;
  }

  /// 서버 백업과 구글 연결 계정을 지우고 게스트로 돌아갑니다. 이 폰의 가계부는 그대로입니다.
  /// 사용자가 다시 로그인하기를 그만두면 false 입니다.
  ///
  /// 백업을 먼저 지웁니다. 계정을 먼저 지우면 보안 규칙 때문에 그 백업에 다시 닿을 수 없습니다.
  Future<bool> deleteAccount() async {
    final uid = (await future).uid;
    if (uid != null) {
      await _backups.deleteAll(uid);
    }
    if (!await _accounts.deleteAccount()) {
      return false;
    }
    ref.read(analyticsRepositoryProvider).accountDeleted();
    state = AsyncData(await _accounts.current());
    return true;
  }

  /// 구글에서 로그아웃하고 게스트로 돌아갑니다. 이 폰의 가계부는 그대로입니다.
  Future<void> signOut() async {
    state = AsyncData(await _accounts.signOut());
  }
}

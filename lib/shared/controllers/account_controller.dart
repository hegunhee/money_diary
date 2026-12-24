import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:money_diary/shared/controllers/ledger_controller.dart';
import 'package:money_diary/shared/models/account.dart';
import 'package:money_diary/shared/models/ledger_write.dart';
import 'package:money_diary/shared/repositories/account_repository.dart';
import 'package:money_diary/shared/repositories/backup_repository.dart';
import 'package:money_diary/shared/repositories/ledger_repository.dart';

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

  @override
  Future<Account> build() => _accounts.current();

  /// 게스트로 시작합니다.
  Future<void> continueAsGuest() async {
    state = AsyncData(await _accounts.continueAsGuest());
  }

  /// 구글로 로그인합니다. 사용자가 그만두면 false 입니다.
  ///
  /// 로그인만 하고 백업은 아직 하지 않습니다. 서버에 이미 백업이 있으면 불러올지 이 폰
  /// 기록으로 바꿀지 먼저 정해야 하기 때문입니다([restoreBackup] · [uploadThisPhone]).
  Future<bool> signInWithGoogle() async {
    final account = await _accounts.signInWithGoogle();
    if (account == null) {
      return false;
    }
    state = AsyncData(account);
    return true;
  }

  /// 서버에 백업이 있으면 마지막으로 백업한 때. 없으면 null 입니다.
  Future<DateTime?> lastBackupAt() async {
    final uid = (await future).uid;
    return uid == null ? null : _backups.lastBackupAt(uid);
  }

  /// 이 폰의 가계부 전체로 서버 백업을 바꿉니다.
  Future<void> uploadThisPhone() async {
    final uid = (await future).uid;
    if (uid == null) {
      return;
    }
    await _backups.uploadAll(
      uid,
      await ref.read(ledgerRepositoryProvider).snapshot(),
    );
  }

  /// 서버 백업으로 이 폰의 가계부를 바꾸고 다시 읽습니다.
  Future<void> restoreBackup() async {
    final uid = (await future).uid;
    if (uid == null) {
      return;
    }
    final boxes = await _backups.download(uid);
    await ref.read(ledgerRepositoryProvider).replaceAll(boxes);
    ref.invalidate(ledgerProvider);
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
    state = AsyncData(await _accounts.current());
    return true;
  }

  /// 구글에서 로그아웃하고 게스트로 돌아갑니다. 이 폰의 가계부는 그대로입니다.
  Future<void> signOut() async {
    state = AsyncData(await _accounts.signOut());
  }
}

import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:money_diary/shared/controllers/ledger_controller.dart';
import 'package:money_diary/shared/models/account.dart';
import 'package:money_diary/shared/models/ledger_boxes.dart';
import 'package:money_diary/shared/models/ledger_write.dart';
import 'package:money_diary/shared/models/merged_ledger.dart';
import 'package:money_diary/shared/repositories/account_repository.dart';
import 'package:money_diary/shared/repositories/backup_repository.dart';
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

  @override
  Future<Account> build() => _accounts.current();

  /// 게스트로 시작합니다.
  Future<void> continueAsGuest() async {
    state = AsyncData(await _accounts.continueAsGuest());
  }

  /// 로그인했지만 백업을 아직 맞추지 않은 계정
  Account? _connecting;

  Future<String?> _uid() async => (_connecting ?? await future).uid;

  /// 구글로 로그인합니다. 사용자가 그만두면 false 입니다.
  ///
  /// 백업을 맞추고 [finishConnecting]을 부를 때까지 앱은 예전 계정으로 남습니다. 먼저 바꾸면
  /// 시작 화면이 가계부로 넘어가 충돌을 물을 수 없고, 합치기 전의 기록이 서버 백업을 덮습니다.
  Future<bool> signInWithGoogle() async {
    _connecting = await _accounts.signInWithGoogle();
    return _connecting != null;
  }

  /// 백업을 다 맞춰 구글 계정으로 바꿉니다. 이때부터 저장할 때마다 백업합니다.
  void finishConnecting() {
    final account = _connecting;
    if (account != null) {
      _connecting = null;
      state = AsyncData(account);
    }
  }

  /// 서버에 백업이 있으면 마지막으로 백업한 때. 없으면 null 입니다.
  Future<DateTime?> lastBackupAt() async {
    final uid = await _uid();
    return uid == null ? null : _backups.lastBackupAt(uid);
  }

  /// 이 폰의 가계부 전체로 서버 백업을 바꿉니다.
  Future<void> uploadThisPhone() async {
    final uid = await _uid();
    if (uid == null) {
      return;
    }
    await _backups.uploadAll(
      uid,
      await ref.read(ledgerRepositoryProvider).snapshot(),
    );
  }

  /// 이 폰과 서버 백업의 가계부를 합쳐 봅니다. 아직 아무것도 저장하지 않습니다.
  ///
  /// 거래를 적은 적 없는 새 폰은 백업을 그대로 따르면 되므로 충돌로 세지 않습니다.
  Future<MergedLedger> mergeBackup({bool preferServer = true}) async {
    final phone = await ref.read(ledgerRepositoryProvider).snapshot();
    final server = await _backups.download((await _uid())!);
    final merged = mergeLedgers(phone, server, preferServer: preferServer);
    return phone[LedgerBoxes.entries]?.isEmpty ?? true
        ? MergedLedger(boxes: merged.boxes, conflicts: 0)
        : merged;
  }

  /// 합친 가계부로 이 폰과 서버 백업을 모두 바꿉니다.
  ///
  /// 이 폰에 먼저 씁니다. 서버에 올리다 실패해도 합친 내용이 폰에 남아, 다시 합치면 됩니다.
  Future<void> applyMerged(MergedLedger merged) async {
    await ref.read(ledgerRepositoryProvider).replaceAll(merged.boxes);
    ref.invalidate(ledgerProvider);
    await uploadThisPhone();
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
    _connecting = null;
    state = AsyncData(await _accounts.signOut());
  }
}

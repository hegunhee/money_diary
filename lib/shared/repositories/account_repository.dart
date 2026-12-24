import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:hive_ce/hive.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:money_diary/shared/models/account.dart';

/// 계정 저장소 Provider
final accountRepositoryProvider = Provider<AccountRepository>(
  (ref) => AccountRepository(),
);

/// 게스트로 쓸지 구글로 로그인할지를 다룹니다. Firebase Auth 와 구글 로그인을 아는 유일한 곳입니다.
///
/// 게스트를 골랐다는 것은 이 폰의 Hive 에 남깁니다. 구글 로그인 상태는 Firebase Auth 가
/// 기억합니다.
class AccountRepository {
  static const _box = 'account';
  static const _guest = 'guest';

  var _googleReady = false;

  /// 지금 계정
  Future<Account> current() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      return Account(
        mode: AccountMode.google,
        uid: user.uid,
        email: user.email,
      );
    }
    final box = await Hive.openBox<Object>(_box);
    return Account(
      mode: box.get(_guest) == true ? AccountMode.guest : AccountMode.undecided,
    );
  }

  /// 게스트로 씁니다. 이 폰에만 저장합니다.
  Future<Account> continueAsGuest() async {
    await (await Hive.openBox<Object>(_box)).put(_guest, true);
    return const Account(mode: AccountMode.guest);
  }

  /// 구글 계정으로 로그인합니다. 사용자가 계정 고르기를 닫으면 null 입니다.
  Future<Account?> signInWithGoogle() async {
    final google = GoogleSignIn.instance;
    if (!_googleReady) {
      await google.initialize();
      _googleReady = true;
    }
    final GoogleSignInAccount picked;
    try {
      picked = await google.authenticate();
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) {
        return null;
      }
      rethrow;
    }
    final result = await FirebaseAuth.instance.signInWithCredential(
      GoogleAuthProvider.credential(idToken: picked.authentication.idToken),
    );
    final user = result.user!;
    // 로그아웃한 뒤 게스트로 돌아갈 수 있게 게스트 표시도 남겨 둡니다.
    await (await Hive.openBox<Object>(_box)).put(_guest, true);
    return Account(mode: AccountMode.google, uid: user.uid, email: user.email);
  }

  /// 구글에서 로그아웃하고 게스트로 돌아갑니다. 이 폰의 가계부는 그대로 둡니다.
  Future<Account> signOut() async {
    await FirebaseAuth.instance.signOut();
    if (_googleReady) {
      await GoogleSignIn.instance.signOut();
    }
    return continueAsGuest();
  }
}

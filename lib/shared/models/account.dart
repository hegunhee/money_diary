/// 가계부를 어떻게 쓰는지
enum AccountMode {
  /// 아직 고르지 않음 — 처음 켠 화면에서 고릅니다.
  undecided,

  /// 게스트 — 이 폰에만 저장합니다.
  guest,

  /// 구글 로그인 — 이 폰에 저장하고 서버에도 백업합니다.
  google,
}

/// 지금 가계부를 쓰는 계정
class Account {
  const Account({required this.mode, this.uid, this.email});

  final AccountMode mode;

  /// 구글로 로그인했을 때의 Firebase 사용자 id. 백업 경로가 됩니다.
  final String? uid;

  /// 구글 계정 이메일
  final String? email;

  /// 서버에 백업할 수 있는지 여부
  bool get canBackup => mode == AccountMode.google && uid != null;
}

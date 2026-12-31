/// 구글로 로그인해 백업을 맞춘 결과
enum ConnectResult {
  /// 로그인하고 백업을 맞춤
  connected,

  /// 사용자가 로그인이나 충돌 고르기를 그만둠
  canceled,

  /// 로그인하지 못함
  signInFailed,

  /// 로그인했지만 백업을 맞추지 못해 게스트로 돌아감
  backupFailed,
}

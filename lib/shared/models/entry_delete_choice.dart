/// 거래를 지울 때 고른 방법
enum EntryDeleteChoice {
  /// 지웁니다. 다음 거래를 만들 차례인 반복 회차면 반복도 멈춥니다.
  delete,

  /// 이 반복 회차만 지우고 반복은 이어 갑니다.
  skipOccurrence,
}

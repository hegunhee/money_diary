/// 거래를 지울 때 고른 범위
enum EntryDeleteChoice {
  /// 이 거래만 지웁니다. 반복 회차면 앞뒤 회차와 반복은 그대로 둡니다.
  onlyThis,

  /// 이 회차와 뒤의 회차를 모두 지우고 반복을 끝냅니다. 지난 회차는 남습니다.
  thisAndFollowing,

  /// 지난 회차까지 시리즈 전체를 지우고 반복을 끝냅니다.
  wholeSeries,
}

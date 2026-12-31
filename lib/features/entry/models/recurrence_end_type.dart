/// 반복이 끝나는 때를 정하는 방법
enum RecurrenceEndType {
  /// 끝을 정하지 않고 계속
  never,

  /// 정한 횟수만큼
  count,

  /// 정한 날까지
  date,
}

/// 이 폰과 백업의 가계부를 합친 결과
class MergedLedger {
  const MergedLedger({required this.boxes, required this.conflicts});

  /// 상자 이름 → (키 → 값)
  final Map<String, Map<String, Object?>> boxes;

  /// 어느 쪽을 남길지 사용자가 골라야 하는 것의 수. 0이면 묻지 않고 합쳐도 됩니다.
  final int conflicts;
}

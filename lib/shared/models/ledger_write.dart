/// 가계부 저장소에 한 번에 반영한 쓰기. 백업이 바뀐 칸만 서버에 옮길 때 씁니다.
///
/// 상자 이름 → (키 → 저장한 값) 과 상자 이름 → 지운 키 목록으로 나타냅니다.
class LedgerWrite {
  const LedgerWrite({this.put = const {}, this.delete = const {}});

  final Map<String, Map<String, Object?>> put;

  final Map<String, List<String>> delete;
}

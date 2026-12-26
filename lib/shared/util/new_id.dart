/// 새 줄의 id를 만듭니다. 만든 때를 쓰므로 폰과 백업에 따로 적어도 겹치지 않습니다.
String newId([String? prefix]) {
  final at = DateTime.now().microsecondsSinceEpoch;
  return prefix == null ? '$at' : '$prefix-$at';
}

/// Hive 나 서버가 돌려준 값을 문자열 키의 맵·목록으로 바꿉니다. 폰과 백업이 같은 모양을 씁니다.
Object? plainValue(Object? value) => switch (value) {
  final Map<dynamic, dynamic> map => {
    for (final MapEntry(:key, :value) in map.entries) '$key': plainValue(value),
  },
  final List<dynamic> list => [for (final item in list) plainValue(item)],
  _ => value,
};

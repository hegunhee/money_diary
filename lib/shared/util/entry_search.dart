import 'package:money_diary/shared/models/ledger_entry.dart';

/// 검색어에 맞는 거래를 최근 것부터 돌려줍니다. 검색어가 비어 있으면 빈 목록입니다.
///
/// 검색어를 띄어쓰기로 나눠 낱말마다 [textsOf] 가 주는 글(거래 이름·메모·카테고리·자산
/// 이름 등) 중 하나에 들어 있어야 맞습니다. 대소문자는 가리지 않습니다. 숫자만 적은 낱말은
/// 금액으로도 찾아, `4500` 이 `4,500원` 거래에 맞습니다.
List<LedgerEntry> searchEntries(
  Iterable<LedgerEntry> entries,
  String query, {
  required Iterable<String> Function(LedgerEntry entry) textsOf,
}) {
  final terms = query
      .toLowerCase()
      .split(RegExp(r'\s+'))
      .where((term) => term.isNotEmpty)
      .toList();
  if (terms.isEmpty) {
    return const [];
  }
  bool matches(LedgerEntry entry) {
    final texts = [for (final text in textsOf(entry)) text.toLowerCase()];
    return terms.every((term) {
      final digits = term.replaceAll(',', '');
      if (RegExp(r'^\d+$').hasMatch(digits) &&
          '${entry.amount}'.contains(digits)) {
        return true;
      }
      return texts.any((text) => text.contains(term));
    });
  }

  return entries.where(matches).toList()
    ..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
}

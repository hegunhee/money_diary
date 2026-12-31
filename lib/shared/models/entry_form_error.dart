/// 거래 입력에서 저장을 막는 사유
enum EntryFormError {
  /// 금액이 0 이하
  amount,

  /// 자산을 고르지 않음
  asset,

  /// 이체에서 받는 자산을 고르지 않음
  toAsset,

  /// 이체에서 보내는 자산과 받는 자산이 같음
  sameAsset,

  /// 반복 횟수가 1보다 작음
  recurrenceCount,

  /// 반복 종료일이 거래 날짜보다 앞섬
  recurrenceEndDate,
}

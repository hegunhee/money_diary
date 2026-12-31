import 'package:money_diary/shared/models/ledger_category.dart';

/// 거래의 종류
enum EntryType {
  /// 지출
  expense,

  /// 수입
  income,

  /// 이체 — 자산 간 이동이라 수입·지출 통계에 넣지 않습니다.
  transfer,
}

/// 반복 거래의 주기
enum RecurrenceInterval {
  /// 매일
  daily,

  /// 매주 같은 요일
  weekly,

  /// 매달 같은 날
  monthly,
}

/// 가계부의 거래 한 건
class LedgerEntry {
  const LedgerEntry({
    required this.id,
    required this.type,
    required this.amount,
    required this.title,
    required this.occurredAt,
    required this.assetId,
    this.toAssetId,
    this.category,
    this.detail,
    this.projectId,
    this.memo,
    this.isRecurring = false,
    this.recurringDay,
    this.recurrenceInterval = RecurrenceInterval.monthly,
    this.recurrenceHandled = false,
    this.recurrenceCount,
    this.recurrenceEndDate,
  });

  factory LedgerEntry.fromJson(Map<String, dynamic> json) => LedgerEntry(
    id: json['id'] as String,
    type: EntryType.values.byName(json['type'] as String),
    amount: json['amount'] as int,
    title: json['title'] as String,
    occurredAt: DateTime.parse(json['occurredAt'] as String),
    assetId: json['assetId'] as String,
    toAssetId: json['toAssetId'] as String?,
    category: json['category'] == null
        ? null
        : LedgerCategory.restore(
            id: json['category'] as String,
            type: EntryType.values.byName(json['type'] as String),
            name: json['categoryName'] as String?,
          ),
    detail: json['detail'] as String?,
    projectId: json['projectId'] as String?,
    memo: json['memo'] as String?,
    isRecurring: json['isRecurring'] as bool? ?? false,
    recurringDay: json['recurringDay'] as int?,
    // 주기를 고르기 전에 저장한 반복은 모두 매달 반복입니다.
    recurrenceInterval:
        RecurrenceInterval.values.asNameMap()[json['recurrenceInterval']] ??
        RecurrenceInterval.monthly,
    recurrenceHandled: json['recurrenceHandled'] as bool? ?? false,
    // 끝을 정하기 전에 저장한 반복에는 두 값이 없고, 계속 이어집니다.
    recurrenceCount: json['recurrenceCount'] as int?,
    recurrenceEndDate: DateTime.tryParse(
      json['recurrenceEndDate'] as String? ?? '',
    ),
  );

  final String id;

  final EntryType type;

  /// 원 단위 금액. 부호 없이 항상 양수로 둡니다.
  final int amount;

  /// 거래 이름 (사용처)
  final String title;

  /// 거래 일시
  final DateTime occurredAt;

  /// 결제·입금 자산. 이체에서는 보내는 자산입니다.
  final String assetId;

  /// 이체에서 받는 자산
  final String? toAssetId;

  /// 카테고리. 이체에는 없습니다.
  final LedgerCategory? category;

  /// 카테고리 아래의 세부 분류 (예: 카페, 외식)
  final String? detail;

  /// 묶인 프로젝트. 카테고리와 별개로 붙입니다.
  final String? projectId;

  final String? memo;

  /// 반복되는 거래인지 여부. 주기는 [recurrenceInterval]입니다.
  final bool isRecurring;

  /// 반복을 처음 건 날의 일(日). 31일에 건 반복이 2월을 지나도 다시 31일로 돌아오게 합니다.
  final int? recurringDay;

  /// 반복 주기. [isRecurring]이 false면 쓰지 않습니다.
  final RecurrenceInterval recurrenceInterval;

  /// 이 거래의 다음 거래를 이미 만들었는지 여부. 같은 거래를 두 번 만들지 않게 합니다.
  final bool recurrenceHandled;

  /// 처음 거래를 포함해 모두 몇 번 등록하고 끝낼지. null이면 횟수로 끝나지 않습니다.
  ///
  /// 끝은 시리즈 전체의 것이라, 같은 시리즈의 회차는 모두 같은 값을 가집니다.
  final int? recurrenceCount;

  /// 이 날까지만 등록하고 끝냅니다(이 날 포함). null이면 날짜로 끝나지 않습니다.
  final DateTime? recurrenceEndDate;

  /// 프로젝트 태그를 뗀 거래
  LedgerEntry withoutProject() => _copy(keepProject: false);

  /// 반복을 끈 거래. 다음 거래를 더 만들지 않습니다.
  LedgerEntry withoutRecurrence() => _copy(isRecurring: false);

  /// 반복이 끝나는 때를 [other]와 같게 맞춘 거래
  LedgerEntry withRecurrenceEndOf(LedgerEntry other) => _copy(endOf: other);

  /// 다음 거래를 만들 차례로 되돌린 거래
  LedgerEntry asRecurrencePending() => _copy(recurrenceHandled: false);

  /// 다음 거래를 만들었다고 표시한 거래
  LedgerEntry asRecurrenceHandled() => _copy(recurrenceHandled: true);

  /// 반복으로 만들어지는 다음 거래. 내용은 같고 id와 일시만 다릅니다.
  LedgerEntry asNextOccurrence({
    required String id,
    required DateTime occurredAt,
  }) => _copy(id: id, occurredAt: occurredAt, recurrenceHandled: false);

  LedgerEntry _copy({
    String? id,
    DateTime? occurredAt,
    bool? recurrenceHandled,
    bool? isRecurring,
    bool keepProject = true,
    LedgerEntry? endOf,
  }) => LedgerEntry(
    id: id ?? this.id,
    type: type,
    amount: amount,
    title: title,
    occurredAt: occurredAt ?? this.occurredAt,
    assetId: assetId,
    toAssetId: toAssetId,
    category: category,
    detail: detail,
    projectId: keepProject ? projectId : null,
    memo: memo,
    isRecurring: isRecurring ?? this.isRecurring,
    recurringDay: recurringDay,
    recurrenceInterval: recurrenceInterval,
    recurrenceHandled: recurrenceHandled ?? this.recurrenceHandled,
    recurrenceCount: (endOf ?? this).recurrenceCount,
    recurrenceEndDate: (endOf ?? this).recurrenceEndDate,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type.name,
    'amount': amount,
    'title': title,
    'occurredAt': occurredAt.toIso8601String(),
    'assetId': assetId,
    'toAssetId': toAssetId,
    'category': category?.id,
    'categoryName': category?.customName,
    'detail': detail,
    'projectId': projectId,
    'memo': memo,
    'isRecurring': isRecurring,
    'recurringDay': recurringDay,
    'recurrenceInterval': recurrenceInterval.name,
    'recurrenceHandled': recurrenceHandled,
    // 없을 때는 칸을 만들지 않아, 예전에 저장한 줄이 고친 것으로 보이지 않게 합니다.
    'recurrenceCount': ?recurrenceCount,
    'recurrenceEndDate': ?recurrenceEndDate?.toIso8601String(),
  };
}

import 'package:flutter/material.dart' show DateUtils;
import 'package:money_diary/shared/models/asset_account.dart';
import 'package:money_diary/shared/models/entry_form_error.dart';
import 'package:money_diary/shared/models/ledger_book.dart';
import 'package:money_diary/shared/models/ledger_category.dart';
import 'package:money_diary/shared/models/ledger_entry.dart';
import 'package:money_diary/shared/models/project.dart';
import 'package:money_diary/shared/util/ledger_calculator.dart';
import 'package:money_diary/shared/util/new_id.dart';

/// 거래에서 고를 수 있는 자산. 지운 자산은 빼되, 이미 고른 [selected]는 지웠어도 남깁니다.
///
/// 이체에서 받는 자산을 고를 때는 보내는 자산의 id를 [exceptId]로 넘겨 뺍니다.
List<AssetAccount> pickableAssets(
  LedgerBook book, {
  AssetAccount? selected,
  String? exceptId,
}) => [
  for (final asset in [
    ...book.visibleAssets,
    if (selected != null && selected.isHidden) selected,
  ])
    if (asset.id != exceptId) asset,
];

/// [type]의 거래에서 고를 수 있는 카테고리. 고치는 거래의 카테고리([current])가 지워졌어도
/// 저장하면서 바뀌지 않게 남깁니다.
List<LedgerCategory> pickableCategories(
  LedgerBook book,
  EntryType type, {
  LedgerCategory? current,
}) {
  final categories = book.categoriesOf(type);
  return [
    ...categories,
    if (current != null &&
        current.type == type &&
        !categories.contains(current))
      current,
  ];
}

/// 거래에 붙일 수 있는 프로젝트. 보관한 프로젝트는 이미 붙어 있을 때([selectedId])만 남깁니다.
List<Project> taggableProjects(LedgerBook book, {String? selectedId}) => [
  for (final project in book.projects)
    if (!project.isArchived || project.id == selectedId) project,
];

/// 반복을 건 날의 일(日). 날짜를 그대로 두고 고칠 때는 처음 반복을 건 날을 지킵니다.
int recurringDayFor(DateTime occurredAt, {LedgerEntry? editing}) =>
    editing != null && DateUtils.isSameDay(editing.occurredAt, occurredAt)
    ? editing.recurringDay ?? occurredAt.day
    : occurredAt.day;

/// 지금 고른 반복에서 다음 거래를 만들 차례인 회차. 멈춘 반복이면 null입니다.
///
/// 다음·마지막 등록일을 미리 셈하는 데만 쓰고 저장하지 않습니다. 고치는 거래([editing])가 다음
/// 거래를 이미 만들었으면, 시리즈에서 차례인 회차에 지금 고른 끝나는 때를 적어 돌려줍니다.
LedgerEntry? recurrencePreview(
  LedgerBook book, {
  required DateTime occurredAt,
  required RecurrenceInterval interval,
  int? recurrenceCount,
  DateTime? recurrenceEndDate,
  LedgerEntry? editing,
}) {
  final preview = LedgerEntry(
    id: editing?.id ?? '',
    type: EntryType.expense,
    amount: 0,
    title: '',
    occurredAt: occurredAt,
    assetId: '',
    isRecurring: true,
    recurringDay: recurringDayFor(occurredAt, editing: editing),
    recurrenceInterval: interval,
    recurrenceCount: recurrenceCount,
    recurrenceEndDate: recurrenceEndDate,
  );
  return editing != null && editing.recurrenceHandled
      ? pendingOccurrence(book.entries, editing)?.withRecurrenceEndOf(preview)
      : preview;
}

/// 입력값에서 저장을 막는 사유를 모두 찾습니다. 비어 있으면 저장할 수 있습니다.
Set<EntryFormError> validateEntry({
  required EntryType type,
  required int amount,
  required String? assetId,
  required String? toAssetId,
  DateTime? occurredAt,
  int? recurrenceCount,
  DateTime? recurrenceEndDate,
}) => {
  if (amount <= 0) EntryFormError.amount,
  if (assetId == null) EntryFormError.asset,
  if (type == EntryType.transfer && toAssetId == null) EntryFormError.toAsset,
  if (type == EntryType.transfer && assetId != null && assetId == toAssetId)
    EntryFormError.sameAsset,
  if (recurrenceCount != null && recurrenceCount < 1)
    EntryFormError.recurrenceCount,
  if (occurredAt != null &&
      recurrenceEndDate != null &&
      recurrenceEndDate.isBefore(
        DateTime(occurredAt.year, occurredAt.month, occurredAt.day),
      ))
    EntryFormError.recurrenceEndDate,
};

/// 입력한 값으로 저장할 거래를 만듭니다. [editing]이 있으면 그 거래를 고친 것입니다.
///
/// 이름을 비우면 이체는 「보내는 자산 → 받는 자산」, 그 밖에는 [categoryLabel]을 이름으로
/// 씁니다. 이체에는 카테고리와 프로젝트를 붙이지 않습니다.
/// 반복하지 않으면([interval]이 null) 반복이 끝나는 때도 남기지 않습니다.
LedgerEntry composeEntry({
  required EntryType type,
  required int amount,
  required String title,
  required String memo,
  required DateTime occurredAt,
  required AssetAccount asset,
  required String categoryLabel,
  AssetAccount? toAsset,
  LedgerCategory? category,
  String? projectId,
  RecurrenceInterval? interval,
  int? recurrenceCount,
  DateTime? recurrenceEndDate,
  LedgerEntry? editing,
  LedgerEntry? copyFrom,
}) {
  final isTransfer = type == EntryType.transfer;
  final source = editing ?? copyFrom;
  final name = title.trim();
  final note = memo.trim();
  return LedgerEntry(
    id: editing?.id ?? newId(),
    type: type,
    amount: amount,
    title: name.isNotEmpty
        ? name
        : isTransfer
        ? '${asset.name} → ${toAsset!.name}'
        : categoryLabel,
    occurredAt: occurredAt,
    assetId: asset.id,
    toAssetId: isTransfer ? toAsset!.id : null,
    category: isTransfer ? null : category,
    // 세부 분류는 입력 화면에서 고치지 않으므로 카테고리가 그대로일 때만 남깁니다.
    detail: category != null && category == source?.category
        ? source?.detail
        : null,
    projectId: isTransfer ? null : projectId,
    memo: note.isEmpty ? null : note,
    isRecurring: interval != null,
    recurringDay: interval == null
        ? null
        : recurringDayFor(occurredAt, editing: editing),
    recurrenceInterval: interval ?? RecurrenceInterval.monthly,
    recurrenceHandled:
        interval != null && (editing?.recurrenceHandled ?? false),
    recurrenceCount: interval == null ? null : recurrenceCount,
    recurrenceEndDate: interval == null ? null : recurrenceEndDate,
  );
}

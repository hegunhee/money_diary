import 'package:flutter/material.dart' show DateUtils;
import 'package:money_diary/shared/models/asset_account.dart';
import 'package:money_diary/shared/models/ledger_book.dart';
import 'package:money_diary/shared/models/ledger_category.dart';
import 'package:money_diary/shared/models/ledger_entry.dart';
import 'package:money_diary/shared/models/project.dart';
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

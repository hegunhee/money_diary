import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:money_diary/core/themes/app_colors.dart';
import 'package:money_diary/core/themes/app_spacing.dart';
import 'package:money_diary/core/themes/app_typography.dart';
import 'package:money_diary/features/entry/models/entry_form_error.dart';
import 'package:money_diary/features/entry/models/recurrence_end_type.dart';
import 'package:money_diary/features/entry/widgets/amount_input_card.dart';
import 'package:money_diary/features/entry/widgets/asset_picker_tile.dart';
import 'package:money_diary/features/entry/widgets/category_add_sheet.dart';
import 'package:money_diary/features/entry/widgets/entry_section_card.dart';
import 'package:money_diary/features/entry/widgets/entry_type_segment.dart';
import 'package:money_diary/features/entry/widgets/recurrence_end_picker.dart';
import 'package:money_diary/shared/controllers/ledger_controller.dart';
import 'package:money_diary/shared/controllers/today_controller.dart';
import 'package:money_diary/shared/models/ledger_category.dart';
import 'package:money_diary/shared/models/ledger_entry.dart';
import 'package:money_diary/shared/util/entry_form.dart';
import 'package:money_diary/shared/util/ledger_calculator.dart';
import 'package:money_diary/shared/util/ledger_labels.dart';
import 'package:money_diary/shared/util/won_format.dart';
import 'package:money_diary/shared/util/won_input.dart';
import 'package:money_diary/shared/widgets/app_content_width.dart';
import 'package:money_diary/shared/widgets/app_fill_button.dart';
import 'package:money_diary/shared/widgets/app_filter_chip.dart';
import 'package:money_diary/shared/widgets/app_sheet.dart';
import 'package:money_diary/shared/widgets/asset_edit_sheet.dart';
import 'package:money_diary/shared/widgets/entry_delete_dialog.dart';
import 'package:money_diary/shared/widgets/inline_error_text.dart';

/// 거래 입력 — 지출·수입·이체 한 건을 적어 저장합니다. [entry]를 주면 그 거래를 고칩니다.
class EntryScreen extends HookConsumerWidget {
  const EntryScreen({
    this.initialType = EntryType.expense,
    this.initialAssetId,
    this.entry,
    this.copyFrom,
    super.key,
  });

  /// 처음 골라져 있는 거래 종류
  final EntryType initialType;

  /// 새 거래에 처음 골라져 있는 자산 id. null이면 첫 자산을 고릅니다.
  final String? initialAssetId;

  /// 고칠 거래. null이면 새 거래를 만듭니다.
  final LedgerEntry? entry;

  /// 내용을 그대로 가져와 새로 적을 거래. 날짜는 오늘이고 반복은 걸지 않습니다.
  final LedgerEntry? copyFrom;

  /// 아래에서 올라오는 전체 화면으로 여는 route
  static Route<void> route({
    EntryType type = EntryType.expense,
    String? assetId,
    LedgerEntry? entry,
    LedgerEntry? copyFrom,
  }) => MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => EntryScreen(
      initialType: type,
      initialAssetId: assetId,
      entry: entry,
      copyFrom: copyFrom,
    ),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final editing = entry;
    // 처음 채울 값. 고칠 때는 고칠 거래, 복제할 때는 복제할 거래에서 가져옵니다.
    final source = editing ?? copyFrom;
    final type = useState(source?.type ?? initialType);
    final amount = useTextEditingController(
      text: source == null ? null : formatWon(source.amount),
    );
    final title = useTextEditingController(text: source?.title);
    final memo = useTextEditingController(text: source?.memo);
    final occurredAt = useState<DateTime>(
      editing?.occurredAt ?? ref.read(todayProvider),
    );
    // 복제할 때는 지운 자산과 보관한 프로젝트를 새 거래로 옮기지 않습니다.
    final copiedBook = ref.read(ledgerProvider).value;
    String? usableAssetId(String? id) =>
        editing == null && (copiedBook?.assetById(id)?.isHidden ?? false)
        ? null
        : id;
    final assetId = useState(usableAssetId(source?.assetId) ?? initialAssetId);
    final toAssetId = useState(usableAssetId(source?.toAssetId));
    final category = useState(source?.category ?? LedgerCategory.food);
    final projectId = useState(
      editing == null &&
              (copiedBook?.projectById(source?.projectId)?.isArchived ?? false)
          ? null
          : source?.projectId,
    );
    final interval = useState<RecurrenceInterval?>(
      editing != null && editing.isRecurring
          ? editing.recurrenceInterval
          : null,
    );
    final endType = useState(
      editing?.recurrenceCount != null
          ? RecurrenceEndType.count
          : editing?.recurrenceEndDate != null
          ? RecurrenceEndType.date
          : RecurrenceEndType.never,
    );
    // 가장 흔한 1년짜리 적금에 맞춰 12회로 시작합니다.
    final endCount = useTextEditingController(
      text: '${editing?.recurrenceCount ?? 12}',
    );
    useListenable(endCount);
    final endDate = useState(editing?.recurrenceEndDate);
    final errors = useState(const <EntryFormError>{});
    final saving = useState(false);
    final saveFailed = useState(false);

    final book = ref.watch(ledgerProvider).value;
    if (book == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final isTransfer = type.value == EntryType.transfer;
    final accent = entryTypeColor(colors, type.value);
    final asset =
        book.assetById(assetId.value) ?? book.visibleAssets.firstOrNull;
    // 보내는 자산과 같은 자산으로는 보낼 수 없어, 같으면 고르지 않은 것으로 봅니다.
    final toAsset = toAssetId.value == asset?.id
        ? null
        : book.assetById(toAssetId.value);
    final assets = pickableAssets(book, selected: asset);
    final toAssets = pickableAssets(
      book,
      selected: toAsset,
      exceptId: asset?.id,
    );
    final categories = pickableCategories(
      book,
      type.value,
      current: editing?.category,
    );
    // 이체에는 카테고리가 없습니다.
    final selectedCategory = categories.isEmpty
        ? null
        : categories.contains(category.value)
        ? category.value
        : categories.first;

    Future<void> addCategory() async {
      final added = await showAppSheet<LedgerCategory>(
        context,
        title: 'entry.category_add_title.${type.value.name}'.tr(),
        child: CategoryAddSheet(type: type.value),
      );
      if (added != null) {
        category.value = added;
      }
    }

    Future<void> deleteCategory(LedgerCategory item) async {
      final confirmed = await confirmDelete(
        context,
        message: 'entry.category_delete_confirm'.tr(args: [item.label]),
        confirmLabel: 'common.delete'.tr(),
        cancelLabel: 'common.cancel'.tr(),
      );
      if (confirmed) {
        await ref.read(ledgerProvider.notifier).deleteCategory(item.id);
      }
    }

    final today = ref.watch(todayProvider);
    final recurringDay = recurringDayFor(occurredAt.value, editing: editing);
    final recurrenceCount =
        interval.value != null && endType.value == RecurrenceEndType.count
        ? int.tryParse(endCount.text) ?? 0
        : null;
    final recurrenceEndDate =
        interval.value != null && endType.value == RecurrenceEndType.date
        ? endDate.value
        : null;
    // 다음 등록일과 마지막 등록일은 지금 고른 값으로 미리 셈합니다.
    final preview = LedgerEntry(
      id: editing?.id ?? '',
      type: type.value,
      amount: 0,
      title: '',
      occurredAt: occurredAt.value,
      assetId: '',
      isRecurring: true,
      recurringDay: recurringDay,
      recurrenceInterval: interval.value ?? RecurrenceInterval.monthly,
      recurrenceCount: recurrenceCount,
      recurrenceEndDate: recurrenceEndDate,
    );
    final isHandled = editing?.recurrenceHandled ?? false;
    final pending = isHandled
        ? pendingOccurrence(book.entries, editing!)?.withRecurrenceEndOf(
            preview,
          )
        : preview;
    final next = pending == null
        ? null
        : nextOccurrence(
            book.entries,
            pending,
            skipped: book.skippedOccurrences,
          );
    final last = pending == null
        ? null
        : lastOccurrence(
            book.entries,
            pending,
            skipped: book.skippedOccurrences,
          );
    final projects = taggableProjects(book, selectedId: projectId.value);

    void moveDay(int daysAgo) {
      final at = occurredAt.value;
      occurredAt.value = DateTime(
        today.year,
        today.month,
        today.day - daysAgo,
        at.hour,
        at.minute,
      );
    }

    Future<void> pickDateTime() async {
      final at = occurredAt.value;
      final date = await showDatePicker(
        context: context,
        initialDate: at,
        firstDate: DateTime(today.year - 10),
        lastDate: DateTime(today.year + 1, 12, 31),
      );
      if (date == null || !context.mounted) {
        return;
      }
      final time = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(at),
      );
      occurredAt.value = DateTime(
        date.year,
        date.month,
        date.day,
        time?.hour ?? at.hour,
        time?.minute ?? at.minute,
      );
    }

    Future<void> pickEndDate() async {
      final at = occurredAt.value;
      final first = DateTime(at.year, at.month, at.day);
      final current = endDate.value;
      final date = await showDatePicker(
        context: context,
        initialDate: current == null || current.isBefore(first)
            ? DateTime(at.year + 1, at.month, at.day)
            : current,
        firstDate: first,
        lastDate: DateTime(at.year + 20, 12, 31),
      );
      if (date != null) {
        endDate.value = date;
        endType.value = RecurrenceEndType.date;
      }
    }

    Future<void> save({required bool keepAdding}) async {
      if (saving.value) {
        return;
      }
      final found = validateEntry(
        type: type.value,
        amount: parseWon(amount.text),
        assetId: asset?.id,
        toAssetId: toAsset?.id,
        occurredAt: occurredAt.value,
        recurrenceCount: recurrenceCount,
        recurrenceEndDate: recurrenceEndDate,
      );
      errors.value = found;
      if (found.isNotEmpty) {
        return;
      }
      final draft = composeEntry(
        type: type.value,
        amount: parseWon(amount.text),
        title: title.text,
        memo: memo.text,
        occurredAt: occurredAt.value,
        asset: asset!,
        categoryLabel: selectedCategory?.label ?? '',
        toAsset: toAsset,
        category: selectedCategory,
        projectId: projectId.value,
        interval: interval.value,
        editing: editing,
        copyFrom: copyFrom,
        recurrenceCount: recurrenceCount,
        recurrenceEndDate: recurrenceEndDate,
      );
      saving.value = true;
      saveFailed.value = false;
      try {
        final controller = ref.read(ledgerProvider.notifier);
        await (editing == null
            ? controller.addEntry(draft)
            : controller.updateEntry(draft));
        // 저장이 끝났다는 것을 손끝으로도 알려, 화면이 바뀌지 않는 「계속 입력」에서도 저장된 것을 압니다.
        unawaited(HapticFeedback.mediumImpact());
        if (!context.mounted) {
          return;
        }
        if (keepAdding) {
          amount.clear();
          title.clear();
          memo.clear();
        } else {
          Navigator.of(context).pop();
        }
      } on Object {
        if (context.mounted) {
          saveFailed.value = true;
        }
      } finally {
        if (context.mounted) {
          saving.value = false;
        }
      }
    }

    Future<void> delete() async {
      final choice = await askDeleteEntry(
        context,
        ref,
        editing!,
        message: 'entry.delete_confirm'.tr(),
      );
      if (choice == null || saving.value) {
        return;
      }
      saving.value = true;
      saveFailed.value = false;
      try {
        await ref
            .read(ledgerProvider.notifier)
            .deleteEntry(editing, choice: choice);
        unawaited(HapticFeedback.mediumImpact());
        if (context.mounted) {
          Navigator.of(context).pop();
        }
      } on Object {
        if (context.mounted) {
          saving.value = false;
          saveFailed.value = true;
        }
      }
    }

    InputDecoration field(String hint) => InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: colors.surfaceLow,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide.none,
      ),
    );

    return Scaffold(
      appBar: AppBar(
        leadingWidth: 72,
        leading: TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            'entry.cancel'.tr(),
            style: AppTypography.headlineSm.copyWith(color: colors.textPrimary),
          ),
        ),
        centerTitle: true,
        title: Text(
          editing == null ? 'entry.title'.tr() : 'entry.title_edit'.tr(),
          style: AppTypography.headlineSm.copyWith(color: colors.textPrimary),
        ),
        actions: [
          if (editing != null)
            IconButton(
              tooltip: 'entry.copy'.tr(),
              onPressed: saving.value
                  ? null
                  : () => Navigator.of(
                      context,
                    ).pushReplacement(EntryScreen.route(copyFrom: editing)),
              icon: Icon(Icons.copy_outlined, color: colors.textSecondary),
            ),
        ],
      ),
      body: AppContentWidth(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.gutter),
          children: [
            EntryTypeSegment(
              selected: type.value,
              onChanged: (value) {
                type.value = value;
                errors.value = const {};
              },
            ),
            const SizedBox(height: AppSpacing.md),
            AmountInputCard(
              controller: amount,
              label: 'entry.amount_label.${type.value.name}'.tr(),
              color: isTransfer ? colors.textPrimary : accent,
              errorText: errors.value.contains(EntryFormError.amount)
                  ? 'entry.error.amount'.tr()
                  : null,
            ),
            const SizedBox(height: AppSpacing.md),
            EntrySectionCard(
              icon: Icons.calendar_today_outlined,
              label: 'entry.date'.tr(),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ActionChip(
                    label: Text('common.yesterday'.tr()),
                    onPressed: () => moveDay(1),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  ActionChip(
                    label: Text('common.today'.tr()),
                    onPressed: () => moveDay(0),
                  ),
                ],
              ),
              child: InkWell(
                onTap: pickDateTime,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${dottedDateLabel(occurredAt.value)} '
                        '(${weekdayShortLabel(occurredAt.value)}) '
                        '${timeLabel(occurredAt.value)}',
                        style: AppTypography.bodyLg.copyWith(
                          color: colors.textPrimary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    Icon(Icons.schedule, size: 20, color: colors.textSecondary),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.event_repeat,
                        size: 20,
                        color: colors.textSecondary,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        'entry.recurring'.tr(),
                        style: AppTypography.bodyMd.copyWith(
                          color: colors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      for (final option in [
                        null,
                        ...RecurrenceInterval.values,
                      ])
                        AppFilterChip(
                          label: 'entry.recurrence.${option?.name ?? 'none'}'
                              .tr(),
                          selected: interval.value == option,
                          onTap: () => interval.value = option,
                        ),
                    ],
                  ),
                  if (interval.value != null) ...[
                    // 이미 멈춘 반복은 끝을 바꿔도 이어지지 않으므로 고르지 않게 합니다.
                    if (pending != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      RecurrenceEndPicker(
                        type: endType.value,
                        count: endCount,
                        endDate: endDate.value,
                        number: editing == null
                            ? null
                            : occurrenceNumber(
                                book.entries,
                                editing,
                                skipped: book.skippedOccurrences,
                              ),
                        onTypeChanged: (value) =>
                            value == RecurrenceEndType.date &&
                                endDate.value == null
                            ? pickEndDate()
                            : endType.value = value,
                        onPickDate: pickEndDate,
                        errorText:
                            errors.value.contains(
                              EntryFormError.recurrenceCount,
                            )
                            ? 'entry.error.recurrence_count'.tr()
                            : errors.value.contains(
                                EntryFormError.recurrenceEndDate,
                              )
                            ? 'entry.error.recurrence_end_date'.tr()
                            : null,
                      ),
                    ],
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      [
                        if (pending == null)
                          'entry.recurring_stopped'.tr()
                        else if (next == null)
                          'entry.recurring_last'.tr()
                        else if (isHandled)
                          'entry.recurring_handled'.tr()
                        else
                          'entry.recurring_next'.tr(
                            args: [dottedDateLabel(next.occurredAt)],
                          ),
                        if (last != null)
                          'entry.recurring_until'.tr(
                            args: [dottedDateLabel(last.occurredAt)],
                          ),
                      ].join('\n'),
                      style: AppTypography.bodySm.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            EntrySectionCard(
              icon: Icons.credit_card,
              label: 'entry.asset_label.${type.value.name}'.tr(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AssetPickerTile(
                    assets: assets,
                    selected: asset,
                    onChanged: (value) => assetId.value = value.id,
                  ),
                  if (book.visibleAssets.isEmpty)
                    Text(
                      'entry.asset_empty'.tr(),
                      style: AppTypography.bodySm.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  if (errors.value.contains(EntryFormError.asset))
                    InlineErrorText('entry.error.asset'.tr()),
                  if (isTransfer) ...[
                    const Divider(height: AppSpacing.xl),
                    Text(
                      'entry.to_asset'.tr(),
                      style: AppTypography.labelMd.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                    if (toAssets.isEmpty) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        'entry.transfer_need_asset'.tr(),
                        style: AppTypography.bodyMd.copyWith(
                          color: colors.textPrimary,
                        ),
                      ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: () => showAppSheet<void>(
                            context,
                            title: 'assets.asset_add'.tr(),
                            child: const AssetEditSheet(),
                          ),
                          icon: const Icon(Icons.add, size: 18),
                          label: Text('assets.asset_add'.tr()),
                        ),
                      ),
                    ] else
                      AssetPickerTile(
                        assets: toAssets,
                        selected: toAsset,
                        onChanged: (value) => toAssetId.value = value.id,
                      ),
                    if (errors.value.contains(EntryFormError.toAsset))
                      InlineErrorText('entry.error.to_asset'.tr())
                    else if (errors.value.contains(EntryFormError.sameAsset))
                      InlineErrorText('entry.error.same_asset'.tr()),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'entry.transfer_notice'.tr(),
                      style: AppTypography.bodySm.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (!isTransfer) ...[
              const SizedBox(height: AppSpacing.md),
              EntrySectionCard(
                icon: Icons.category_outlined,
                label: 'entry.category_label.${type.value.name}'.tr(),
                child: GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: AppSpacing.xs,
                  crossAxisSpacing: AppSpacing.xs,
                  childAspectRatio: 2.6,
                  children: [
                    for (final item in categories)
                      Semantics(
                        button: true,
                        selected: item == selectedCategory,
                        child: Material(
                          color: item == selectedCategory
                              ? (type.value == EntryType.income
                                    ? colors.incomeTint
                                    : colors.expenseTint)
                              : colors.surfaceContainer,
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          child: InkWell(
                            onTap: () => category.value = item,
                            onLongPress: item.isCustom
                                ? () => deleteCategory(item)
                                : null,
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  item.icon,
                                  size: 18,
                                  color: item == selectedCategory
                                      ? accent
                                      : colors.textSecondary,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    item.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.labelMd.copyWith(
                                      color: colors.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    Material(
                      color: colors.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        side: BorderSide(color: colors.divider),
                      ),
                      child: InkWell(
                        onTap: addCategory,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.add, size: 18, color: colors.primary),
                            const SizedBox(width: AppSpacing.xs),
                            Text(
                              'entry.category_add'.tr(),
                              style: AppTypography.labelMd.copyWith(
                                color: colors.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (projects.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                EntrySectionCard(
                  icon: Icons.folder_outlined,
                  label: 'entry.project'.tr(),
                  trailing: Text(
                    'entry.optional'.tr(),
                    style: AppTypography.labelSm.copyWith(
                      color: colors.primary,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        children: [
                          for (final project in projects)
                            AppFilterChip(
                              label: project.name,
                              icon: Icons.flight_takeoff,
                              selected: project.id == projectId.value,
                              onTap: () => projectId.value =
                                  project.id == projectId.value
                                  ? null
                                  : project.id,
                            ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        'entry.project_hint'.tr(),
                        style: AppTypography.bodySm.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
            const SizedBox(height: AppSpacing.md),
            EntrySectionCard(
              icon: Icons.edit_note,
              label: 'entry.memo'.tr(),
              child: Column(
                children: [
                  TextField(
                    controller: title,
                    textInputAction: TextInputAction.next,
                    decoration: field('entry.title_hint'.tr()),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextField(
                    controller: memo,
                    decoration: field('entry.memo_hint'.tr()),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.gutter,
            AppSpacing.sm,
            AppSpacing.gutter,
            AppSpacing.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (saveFailed.value) ...[
                InlineErrorText('entry.error.save'.tr()),
                const SizedBox(height: AppSpacing.sm),
              ],
              Row(
                children: [
                  Expanded(
                    child: AppFillButton(
                      label: editing == null
                          ? 'entry.save_and_continue'.tr()
                          : 'common.delete'.tr(),
                      variant: AppFillVariant.tonal,
                      onPressed: saving.value
                          ? null
                          : editing == null
                          ? () => save(keepAdding: true)
                          : delete,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: AppFillButton(
                      label: 'entry.save'.tr(),
                      icon: Icons.check,
                      onPressed: saving.value
                          ? null
                          : () => save(keepAdding: false),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

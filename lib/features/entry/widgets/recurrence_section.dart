import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:money_diary/core/themes/app_colors.dart';
import 'package:money_diary/core/themes/app_spacing.dart';
import 'package:money_diary/core/themes/app_typography.dart';
import 'package:money_diary/features/entry/models/recurrence_end_type.dart';
import 'package:money_diary/features/entry/widgets/recurrence_end_picker.dart';
import 'package:money_diary/shared/models/ledger_book.dart';
import 'package:money_diary/shared/models/ledger_entry.dart';
import 'package:money_diary/shared/util/entry_form.dart';
import 'package:money_diary/shared/util/ledger_calculator.dart';
import 'package:money_diary/shared/util/ledger_labels.dart';
import 'package:money_diary/shared/widgets/app_filter_chip.dart';

/// 반복 주기와 끝나는 때를 고르고, 다음·마지막 등록일을 미리 알려 주는 구역
class RecurrenceSection extends StatelessWidget {
  const RecurrenceSection({
    required this.book,
    required this.occurredAt,
    required this.editing,
    required this.interval,
    required this.onIntervalChanged,
    required this.endType,
    required this.count,
    required this.endDate,
    required this.recurrenceCount,
    required this.recurrenceEndDate,
    required this.onEndTypeChanged,
    required this.onPickEndDate,
    required this.errorText,
    super.key,
  });

  final LedgerBook book;

  final DateTime occurredAt;

  /// 고치는 거래. 새 거래면 null입니다.
  final LedgerEntry? editing;

  /// 고른 주기. null이면 반복하지 않습니다.
  final RecurrenceInterval? interval;

  final ValueChanged<RecurrenceInterval?> onIntervalChanged;

  final RecurrenceEndType endType;

  /// 횟수 입력칸
  final TextEditingController count;

  /// 종료일 칸에 보여 줄 날짜. 다른 방법을 골라도 남습니다.
  final DateTime? endDate;

  /// 저장될 횟수. 횟수로 끝내지 않으면 null입니다.
  final int? recurrenceCount;

  /// 저장될 종료일. 날짜로 끝내지 않으면 null입니다.
  final DateTime? recurrenceEndDate;

  final ValueChanged<RecurrenceEndType> onEndTypeChanged;

  final VoidCallback onPickEndDate;

  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final editing = this.editing;
    final interval = this.interval;
    final pending = interval == null
        ? null
        : recurrencePreview(
            book,
            occurredAt: occurredAt,
            interval: interval,
            recurrenceCount: recurrenceCount,
            recurrenceEndDate: recurrenceEndDate,
            editing: editing,
          );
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
    return Padding(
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
                  label: 'entry.recurrence.${option?.name ?? 'none'}'.tr(),
                  selected: interval == option,
                  onTap: () => onIntervalChanged(option),
                ),
            ],
          ),
          if (interval != null) ...[
            // 이미 멈춘 반복은 끝을 바꿔도 이어지지 않으므로 고르지 않게 합니다.
            if (pending != null) ...[
              const SizedBox(height: AppSpacing.md),
              RecurrenceEndPicker(
                type: endType,
                count: count,
                endDate: endDate,
                number: editing == null
                    ? null
                    : occurrenceNumber(
                        book.entries,
                        editing,
                        skipped: book.skippedOccurrences,
                      ),
                onTypeChanged: onEndTypeChanged,
                onPickDate: onPickEndDate,
                errorText: errorText,
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            Text(
              [
                if (pending == null)
                  'entry.recurring_stopped'.tr()
                else if (next == null)
                  'entry.recurring_last'.tr()
                else if (editing?.recurrenceHandled ?? false)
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
    );
  }
}

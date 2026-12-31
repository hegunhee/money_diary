import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:money_diary/core/themes/app_colors.dart';
import 'package:money_diary/core/themes/app_layout.dart';
import 'package:money_diary/core/themes/app_spacing.dart';
import 'package:money_diary/core/themes/app_typography.dart';
import 'package:money_diary/features/entry/models/recurrence_end_type.dart';
import 'package:money_diary/shared/util/ledger_labels.dart';
import 'package:money_diary/shared/widgets/app_filter_chip.dart';
import 'package:money_diary/shared/widgets/app_sheet.dart';
import 'package:money_diary/shared/widgets/app_tap_row.dart';
import 'package:money_diary/shared/widgets/inline_error_text.dart';

/// 반복이 끝나는 때를 고르는 칸 — 계속 · 횟수 · 종료일
class RecurrenceEndPicker extends StatelessWidget {
  const RecurrenceEndPicker({
    required this.type,
    required this.count,
    required this.endDate,
    required this.onTypeChanged,
    required this.onPickDate,
    this.number,
    this.errorText,
    super.key,
  });

  final RecurrenceEndType type;

  /// 횟수 입력칸. 처음 거래를 포함한 전체 횟수입니다.
  final TextEditingController count;

  final DateTime? endDate;

  final ValueChanged<RecurrenceEndType> onTypeChanged;

  /// 종료일을 고르는 달력을 엽니다.
  final VoidCallback onPickDate;

  /// 고치는 거래가 몇 번째 회차인지. 새 거래면 null입니다.
  final int? number;

  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final value = AppTypography.bodyLg.copyWith(
      color: colors.textPrimary,
      fontWeight: FontWeight.w500,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'entry.recurrence_end.label'.tr(),
          style: AppTypography.labelMd.copyWith(color: colors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final option in RecurrenceEndType.values)
              AppFilterChip(
                label: 'entry.recurrence_end.${option.name}'.tr(),
                selected: type == option,
                onTap: () => onTypeChanged(option),
              ),
          ],
        ),
        if (type == RecurrenceEndType.count) ...[
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              SizedBox(
                width: 96,
                child: TextField(
                  key: const ValueKey('recurrence_count'),
                  controller: count,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(3),
                  ],
                  decoration: appInputDecoration(context),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  number == null
                      ? 'entry.recurrence_end.count_unit'.tr()
                      : 'entry.recurrence_end.count_unit_at'.tr(
                          args: ['$number'],
                        ),
                  style: AppTypography.bodyMd.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ],
        if (type == RecurrenceEndType.date)
          if (endDate case final date?)
            AppTapRow(
              onTap: onPickDate,
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: AppLayout.minTouchTarget,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'entry.recurrence_end.until'.tr(
                          args: [dottedDateLabel(date)],
                        ),
                        style: value,
                      ),
                    ),
                    Icon(
                      Icons.calendar_today_outlined,
                      size: 20,
                      color: colors.textSecondary,
                    ),
                  ],
                ),
              ),
            ),
        if (errorText case final message?) ...[
          const SizedBox(height: AppSpacing.xs),
          InlineErrorText(message),
        ],
      ],
    );
  }
}

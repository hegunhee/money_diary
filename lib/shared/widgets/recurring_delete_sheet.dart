import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:money_diary/core/themes/app_colors.dart';
import 'package:money_diary/core/themes/app_layout.dart';
import 'package:money_diary/core/themes/app_spacing.dart';
import 'package:money_diary/core/themes/app_typography.dart';
import 'package:money_diary/shared/models/entry_delete_choice.dart';
import 'package:money_diary/shared/widgets/app_tap_row.dart';

/// 반복 회차를 어디까지 지울지 고르는 시트의 내용. 고른 범위를 돌려주며 닫힙니다.
class RecurringDeleteSheet extends StatelessWidget {
  const RecurringDeleteSheet({
    required this.message,
    required this.counts,
    super.key,
  });

  /// 어떤 거래를 지우는지 알리는 문구
  final String message;

  /// 고를 수 있는 범위와, 그 범위로 지워지는 거래 수
  final Map<EntryDeleteChoice, int> counts;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          message,
          style: AppTypography.bodyMd.copyWith(color: colors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.sm),
        for (final MapEntry(key: choice, value: count) in counts.entries)
          AppTapRow(
            onTap: () => Navigator.of(context).pop(choice),
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'ledger.delete_recurring.${choice.name}'.tr(),
                    style: AppTypography.bodyLg.copyWith(
                      color: choice == EntryDeleteChoice.onlyThis
                          ? colors.textPrimary
                          : colors.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'ledger.delete_recurring.${choice.name}_hint'.tr(
                      args: ['$count'],
                    ),
                    style: AppTypography.bodySm.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        SizedBox(
          height: AppLayout.minTouchTarget,
          child: TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text('common.cancel'.tr()),
          ),
        ),
      ],
    );
  }
}

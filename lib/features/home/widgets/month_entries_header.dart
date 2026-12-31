import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:money_diary/core/themes/app_colors.dart';
import 'package:money_diary/core/themes/app_spacing.dart';
import 'package:money_diary/core/themes/app_typography.dart';
import 'package:money_diary/shared/widgets/app_badge.dart';

/// 고른 달의 거래 목록 위에 놓는 머리줄. 달과 거래 수를 적습니다.
class MonthEntriesHeader extends StatelessWidget {
  const MonthEntriesHeader({
    required this.month,
    required this.count,
    super.key,
  });

  final DateTime month;

  /// 그 달의 거래 수
  final int count;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Row(
        children: [
          Flexible(
            child: Text(
              'home.month_entries_title'.tr(
                namedArgs: {'month': '${month.month}'},
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.headlineSm.copyWith(
                color: colors.textPrimary,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          AppBadge(
            '$count',
            background: colors.surfaceHigh,
            foreground: colors.textSecondary,
          ),
        ],
      ),
    );
  }
}

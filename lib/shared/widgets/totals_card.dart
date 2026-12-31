import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:money_diary/core/themes/app_colors.dart';
import 'package:money_diary/core/themes/app_spacing.dart';
import 'package:money_diary/core/themes/app_typography.dart';
import 'package:money_diary/shared/models/ledger_entry.dart';
import 'package:money_diary/shared/models/ledger_summary.dart';
import 'package:money_diary/shared/util/ledger_labels.dart';
import 'package:money_diary/shared/widgets/app_card.dart';

/// 모아 본 거래의 총 지출과 총 수입을 나란히 보여 주는 카드
class TotalsCard extends StatelessWidget {
  const TotalsCard({required this.label, required this.totals, super.key});

  /// 합계 위에 적는 설명 (번역된 문자열)
  final String label;

  final LedgerTotals totals;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppTypography.labelMd.copyWith(color: colors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              for (final (type, amount, color) in [
                (EntryType.expense, totals.expense, colors.expense),
                (EntryType.income, totals.income, colors.income),
              ])
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'report.total_${type.name}'.tr(),
                        style: AppTypography.labelSm.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                      Text(
                        signedWonLabel(type, amount),
                        style: AppTypography.amountMd.copyWith(color: color),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

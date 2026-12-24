import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:money_diary/core/themes/app_colors.dart';
import 'package:money_diary/core/themes/app_spacing.dart';
import 'package:money_diary/core/themes/app_typography.dart';
import 'package:money_diary/shared/models/ledger_summary.dart';
import 'package:money_diary/shared/util/ledger_calculator.dart';
import 'package:money_diary/shared/util/ledger_labels.dart';
import 'package:money_diary/shared/util/won_format.dart';
import 'package:money_diary/shared/widgets/app_badge.dart';
import 'package:money_diary/shared/widgets/app_card.dart';
import 'package:money_diary/shared/widgets/app_count_up_text.dart';
import 'package:money_diary/shared/widgets/app_press_scale.dart';

/// 한 달의 수입·지출·모은 돈을 요약하는 카드
class MonthlyStatusCard extends StatelessWidget {
  const MonthlyStatusCard({
    required this.month,
    required this.totals,
    required this.monthlyBudget,
    required this.onIncomeTap,
    required this.onExpenseTap,
    this.dayOfMonth,
    this.footer,
    super.key,
  });

  final DateTime month;

  final LedgerTotals totals;

  final int monthlyBudget;

  /// 총 수입을 눌렀을 때. 수입만 걸러 봅니다.
  final VoidCallback onIncomeTap;

  /// 총 지출을 눌렀을 때. 지출만 걸러 봅니다.
  final VoidCallback onExpenseTap;

  /// 이번 달의 며칠째인지. 이번 달을 보고 있지 않으면 null입니다.
  final int? dayOfMonth;

  /// 모은 돈 아래에 덧붙이는 줄 (선택)
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              // 글자를 키우면 며칠째인지가 다음 줄로 내려갑니다.
              Expanded(
                child: Wrap(
                  spacing: AppSpacing.sm,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'home.month_status'.tr(args: ['${month.month}']),
                      style: AppTypography.headlineSm.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                    if (dayOfMonth != null)
                      Text(
                        'home.day_count'.tr(args: ['$dayOfMonth']),
                        style: AppTypography.labelSm.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
              if (totals.income > 0)
                AppBadge(
                  'home.savings_rate'.tr(
                    args: [percentLabel(totals.savingsRate)],
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          // 칸은 내용에 맞춘 높이라, 총 지출 칸에만 예산 줄이 붙으면 위를 맞춥니다.
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _FlowTile(
                  label: 'home.total_income'.tr(),
                  sign: '+',
                  amount: totals.income,
                  icon: Icons.arrow_downward,
                  color: colors.income,
                  tint: colors.incomeTint,
                  onTap: onIncomeTap,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: _FlowTile(
                  label: 'home.total_expense'.tr(),
                  sign: '-',
                  amount: totals.expense,
                  caption: monthlyBudget > 0
                      ? 'home.budget_usage'.tr(
                          args: [
                            percentLabel(
                              budgetUsage(totals.expense, monthlyBudget),
                            ),
                          ],
                        )
                      : null,
                  icon: Icons.arrow_upward,
                  color: colors.expense,
                  tint: colors.expenseTint,
                  onTap: onExpenseTap,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          DecoratedBox(
            decoration: BoxDecoration(
              color: colors.surfaceContainer,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: 10,
              ),
              child: Row(
                children: [
                  Icon(Icons.savings_outlined, size: 18, color: colors.primary),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'home.month_saved'.tr(),
                      style: AppTypography.bodyMd.copyWith(
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  AppCountUpText(
                    totals.net,
                    format: (net) => net < 0
                        ? '- ${wonSymbolLabel(-net)}'
                        : wonSymbolLabel(net),
                    style: AppTypography.amountLg.copyWith(
                      color: totals.net < 0 ? colors.expense : colors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (footer case final footer?) ...[
            const SizedBox(height: AppSpacing.sm),
            footer,
          ],
        ],
      ),
    );
  }
}

class _FlowTile extends StatelessWidget {
  const _FlowTile({
    required this.label,
    required this.sign,
    required this.amount,
    this.caption,
    required this.icon,
    required this.color,
    required this.tint,
    required this.onTap,
  });

  final String label;

  /// 금액 앞의 부호 (`+` · `-`)
  final String sign;

  final int amount;

  /// 금액 아래의 설명 (선택)
  final String? caption;
  final IconData icon;
  final Color color;
  final Color tint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      button: true,
      child: AppPressScale(
        onTap: onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surfaceLow,
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          label,
                          style: AppTypography.labelMd.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: tint,
                        shape: BoxShape.circle,
                      ),
                      child: SizedBox.square(
                        dimension: 20,
                        child: Icon(icon, size: 14, color: color),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: AppCountUpText(
                    amount,
                    format: (shown) =>
                        'common.won'.tr(args: ['$sign ${formatWon(shown)}']),
                    style: AppTypography.amountLg.copyWith(
                      color: color,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (caption case final caption?) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    caption,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.labelSm.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

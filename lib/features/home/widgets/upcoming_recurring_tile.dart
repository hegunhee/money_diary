import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:money_diary/core/themes/app_colors.dart';
import 'package:money_diary/core/themes/app_layout.dart';
import 'package:money_diary/core/themes/app_spacing.dart';
import 'package:money_diary/core/themes/app_typography.dart';
import 'package:money_diary/shared/models/ledger_entry.dart';
import 'package:money_diary/shared/util/ledger_labels.dart';
import 'package:money_diary/shared/widgets/app_tap_row.dart';

/// 이번 달에 아직 나가지 않은 정기 거래. 건수를 보여 주고, 누르면 목록을 펼칩니다.
class UpcomingRecurringTile extends HookWidget {
  const UpcomingRecurringTile({
    required this.entries,
    required this.onEntryTap,
    super.key,
  });

  /// 등록될 날짜가 이른 순서의 예정 거래
  final List<LedgerEntry> entries;

  /// 예정 거래 줄을 눌렀을 때의 동작
  final ValueChanged<LedgerEntry> onEntryTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final expanded = useState(false);
    final radius = BorderRadius.circular(AppRadius.md);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceLow,
        borderRadius: radius,
      ),
      child: AnimatedSize(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        alignment: Alignment.topCenter,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              button: true,
              expanded: expanded.value,
              child: AppTapRow(
                onTap: () => expanded.value = !expanded.value,
                borderRadius: radius,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: AppLayout.minTouchTarget,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.event_repeat,
                          size: 18,
                          color: colors.textSecondary,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            'home.upcoming_title'.tr(),
                            style: AppTypography.bodyMd.copyWith(
                              color: colors.textPrimary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        Text(
                          'home.upcoming_count'.tr(
                            args: ['${entries.length}'],
                          ),
                          style: AppTypography.labelMd.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        AnimatedRotation(
                          turns: expanded.value ? 0.5 : 0,
                          duration: const Duration(milliseconds: 200),
                          child: Icon(
                            Icons.expand_more,
                            size: 20,
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (expanded.value)
              for (final entry in entries)
                _UpcomingRow(entry: entry, onTap: () => onEntryTap(entry)),
            if (expanded.value) const SizedBox(height: AppSpacing.xs),
          ],
        ),
      ),
    );
  }
}

/// 예정 거래 한 줄 — 날짜 · 이름 · 부호 붙은 금액
class _UpcomingRow extends StatelessWidget {
  const _UpcomingRow({required this.entry, required this.onTap});

  final LedgerEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final amountColor = switch (entry.type) {
      EntryType.expense => colors.expense,
      EntryType.income => colors.income,
      EntryType.transfer => colors.textPrimary,
    };
    return AppTapRow(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppLayout.minTouchTarget),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          // 글자를 키워도 이름 자리가 남도록 날짜와 금액은 줄의 일부를 넘으면 줄입니다.
          child: LayoutBuilder(
            builder: (context, constraints) => Row(
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: constraints.maxWidth * 0.25,
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${monthDayLabel(entry.occurredAt)} '
                      '${weekdayShortLabel(entry.occurredAt)}',
                      style: AppTypography.labelMd.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    entry.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodyMd.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: constraints.maxWidth * 0.4,
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      signedWonLabel(entry.type, entry.amount),
                      style: AppTypography.amountMd.copyWith(
                        color: amountColor,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

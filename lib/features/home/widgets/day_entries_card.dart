import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:money_diary/core/themes/app_colors.dart';
import 'package:money_diary/core/themes/app_spacing.dart';
import 'package:money_diary/core/themes/app_typography.dart';
import 'package:money_diary/shared/models/ledger_book.dart';
import 'package:money_diary/shared/models/ledger_entry.dart';
import 'package:money_diary/shared/models/ledger_summary.dart';
import 'package:money_diary/shared/util/ledger_calculator.dart';
import 'package:money_diary/shared/util/ledger_labels.dart';
import 'package:money_diary/shared/widgets/app_card.dart';
import 'package:money_diary/shared/widgets/app_swipe_delete.dart';
import 'package:money_diary/shared/widgets/daily_net_text.dart';
import 'package:money_diary/shared/widgets/ledger_entry_row.dart';

/// 하루치 거래를 날짜와 합계 머리줄 아래에 모아 보여 주는 카드
class DayEntriesCard extends StatelessWidget {
  const DayEntriesCard({
    required this.day,
    required this.book,
    required this.today,
    required this.onEntrySwipe,
    required this.onEntryTap,
    required this.onEntryLongPress,
    super.key,
  });

  final DailyLedger day;

  final LedgerBook book;

  final DateTime today;

  /// 거래 줄을 왼쪽으로 밀었을 때 지울지 묻고 지웁니다. 지웠으면 true
  final Future<bool> Function(LedgerEntry entry) onEntrySwipe;

  /// 거래 줄을 눌렀을 때의 동작
  final ValueChanged<LedgerEntry> onEntryTap;

  /// 거래 줄을 꾹 눌렀을 때의 동작
  final ValueChanged<LedgerEntry> onEntryLongPress;

  String _dayLabel(DateTime date) {
    final gap = daysBetween(date, today);
    final label = '${monthDayLabel(date)} ${weekdayShortLabel(date)}';
    return switch (gap) {
      0 => '${'common.today'.tr()} · $label',
      1 => '${'common.yesterday'.tr()} · $label',
      _ => label,
    };
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return AppCard(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.surfaceLow,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                // 한 줄에 다 들어가지 않으면 합계를 다음 줄로 내립니다.
                child: SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.xs,
                    children: [
                      Text(
                        _dayLabel(day.date),
                        style: AppTypography.labelMd.copyWith(
                          color: colors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: DailyNetText(day.totals),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          for (final (row, entry) in day.entries.indexed) ...[
            if (row > 0)
              Divider(
                height: 1,
                indent: AppSpacing.lg,
                endIndent: AppSpacing.lg,
                color: colors.divider.withValues(alpha: 0.3),
              ),
            AppSwipeDelete(
              key: ValueKey(entry.id),
              onDelete: () => onEntrySwipe(entry),
              child: ColoredBox(
                color: colors.surface,
                child: LedgerEntryRow(
                  entry: entry,
                  book: book,
                  onTap: () => onEntryTap(entry),
                  onLongPress: () => onEntryLongPress(entry),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:money_diary/core/themes/app_colors.dart';
import 'package:money_diary/core/themes/app_spacing.dart';
import 'package:money_diary/core/themes/app_typography.dart';
import 'package:money_diary/shared/models/ledger_book.dart';
import 'package:money_diary/shared/models/ledger_entry.dart';
import 'package:money_diary/shared/models/ledger_summary.dart';
import 'package:money_diary/shared/util/ledger_labels.dart';
import 'package:money_diary/shared/widgets/app_badge.dart';
import 'package:money_diary/shared/widgets/app_card.dart';
import 'package:money_diary/shared/widgets/app_swipe_delete.dart';
import 'package:money_diary/shared/widgets/daily_net_text.dart';
import 'package:money_diary/shared/widgets/ledger_entry_row.dart';

/// 하루치 거래를 날짜 머리줄과 카드로 보여 주는 구역
class DailyLedgerSection extends StatelessWidget {
  const DailyLedgerSection({
    required this.day,
    required this.book,
    this.onEntrySwipe,
    required this.onEntryTap,
    required this.onEntryLongPress,
    this.showYear = false,
    super.key,
  });

  final DailyLedger day;

  final LedgerBook book;

  /// 거래 줄을 왼쪽으로 밀었을 때 지울지 묻고 지웁니다. 지웠으면 true. null이면 밀 수 없습니다.
  final Future<bool> Function(LedgerEntry entry)? onEntrySwipe;

  /// 거래 줄을 눌렀을 때의 동작
  final ValueChanged<LedgerEntry> onEntryTap;

  /// 거래 줄을 꾹 눌렀을 때의 동작
  final ValueChanged<LedgerEntry> onEntryLongPress;

  /// 날짜에 연도도 적을지. 여러 해의 거래가 섞이는 목록에서 켭니다.
  final bool showYear;

  Widget _swipeable(LedgerEntry entry, Widget row) => switch (onEntrySwipe) {
    final onSwipe? => AppSwipeDelete(
      key: ValueKey(entry.id),
      onDelete: () => onSwipe(entry),
      child: row,
    ),
    null => row,
  };

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          // 한 줄에 다 들어가지 않으면 합계를 다음 줄로 내립니다.
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    showYear
                        ? yearMonthDayLabel(day.date)
                        : monthDayLabel(day.date),
                    style: AppTypography.headlineSm.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  AppBadge(
                    weekdayLabel(day.date),
                    background: colors.surfaceHigh,
                    foreground: colors.textSecondary,
                  ),
                ],
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DailyNetText(day.totals),
                    if (day.totals.transferCount > 0) ...[
                      const SizedBox(width: AppSpacing.xs),
                      Text(
                        'ledger.transfer_count'.tr(
                          args: ['${day.totals.transferCount}'],
                        ),
                        style: AppTypography.labelSm.copyWith(
                          color: colors.textSecondary,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (final (index, entry) in day.entries.indexed) ...[
                if (index > 0)
                  Divider(
                    height: 1,
                    color: colors.divider.withValues(alpha: 0.3),
                  ),
                _swipeable(
                  entry,
                  // 이체는 지출로 읽히지 않게 줄 바탕을 달리합니다.
                  ColoredBox(
                    color: entry.type == EntryType.transfer
                        ? colors.surfaceLow
                        : colors.surface,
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
        ),
      ],
    );
  }
}

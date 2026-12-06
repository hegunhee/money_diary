import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:money_diary/core/themes/app_colors.dart';
import 'package:money_diary/core/themes/app_spacing.dart';
import 'package:money_diary/core/themes/app_typography.dart';
import 'package:money_diary/features/entry/screens/entry_screen.dart';
import 'package:money_diary/shared/controllers/ledger_controller.dart';
import 'package:money_diary/shared/controllers/today_controller.dart';
import 'package:money_diary/shared/models/ledger_entry.dart';
import 'package:money_diary/shared/util/ledger_calculator.dart';
import 'package:money_diary/shared/util/ledger_labels.dart';
import 'package:money_diary/shared/widgets/app_card.dart';
import 'package:money_diary/shared/widgets/app_content_width.dart';
import 'package:money_diary/shared/widgets/app_error_view.dart';
import 'package:money_diary/shared/widgets/daily_ledger_section.dart';
import 'package:money_diary/shared/widgets/entry_delete_dialog.dart';

/// 조건 하나(분석의 몫, 홈의 총 수입·총 지출)에 드는 고른 달의 거래를 날짜별로 보여 줍니다.
class ShareEntriesScreen extends ConsumerWidget {
  const ShareEntriesScreen({
    required this.title,
    required this.matches,
    super.key,
  });

  /// 화면 제목(몫의 이름 등)
  final String title;

  /// 보여 줄 거래인지 가립니다.
  final bool Function(LedgerEntry entry) matches;

  /// 분석의 몫 줄이나 홈의 총 수입·총 지출을 눌러 여는 route
  static Route<void> route({
    required String title,
    required bool Function(LedgerEntry entry) matches,
  }) => MaterialPageRoute(
    builder: (_) => ShareEntriesScreen(title: title, matches: matches),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final ledger = ref.watch(ledgerProvider);
    final month = ref.watch(selectedMonthProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          title,
          style: AppTypography.headlineMd.copyWith(color: colors.textPrimary),
        ),
      ),
      body: ledger.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => AppErrorView(
          message: 'common.load_failed'.tr(),
          onRetry: () => ref.invalidate(ledgerProvider),
        ),
        data: (book) {
          final entries = entriesInMonth(book.entries, month).where(matches);
          final totals = totalsOf(entries);
          final days = groupByDay(entries);
          return AppContentWidth(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.gutter,
                AppSpacing.sm,
                AppSpacing.gutter,
                AppSpacing.xl,
              ),
              children: [
                AppCard(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        yearMonthLabel(month),
                        style: AppTypography.labelMd.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Row(
                        children: [
                          for (final type in [
                            EntryType.expense,
                            EntryType.income,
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
                                    signedWonLabel(
                                      type,
                                      type == EntryType.expense
                                          ? totals.expense
                                          : totals.income,
                                    ),
                                    style: AppTypography.amountMd.copyWith(
                                      color: type == EntryType.expense
                                          ? colors.expense
                                          : colors.income,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                if (days.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    child: Text(
                      'report.share_empty'.tr(),
                      textAlign: TextAlign.center,
                      style: AppTypography.bodyMd.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ),
                for (final day in days)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.xl),
                    child: DailyLedgerSection(
                      day: day,
                      book: book,
                      onEntryTap: (entry) => Navigator.of(
                        context,
                      ).push(EntryScreen.route(entry: entry)),
                      onEntryLongPress: (entry) =>
                          confirmDeleteEntry(context, ref, entry),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

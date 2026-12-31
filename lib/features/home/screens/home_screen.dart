import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:money_diary/core/themes/app_colors.dart';
import 'package:money_diary/core/themes/app_spacing.dart';
import 'package:money_diary/core/themes/app_typography.dart';
import 'package:money_diary/features/account/screens/settings_screen.dart';
import 'package:money_diary/features/entry/screens/entry_screen.dart';
import 'package:money_diary/features/home/widgets/day_entries_card.dart';
import 'package:money_diary/features/home/widgets/month_entries_header.dart';
import 'package:money_diary/features/home/widgets/monthly_status_card.dart';
import 'package:money_diary/features/home/widgets/quick_action_row.dart';
import 'package:money_diary/features/home/widgets/upcoming_recurring_tile.dart';
import 'package:money_diary/features/projects/screens/projects_screen.dart';
import 'package:money_diary/features/report/screens/share_entries_screen.dart';
import 'package:money_diary/features/search/screens/search_screen.dart';
import 'package:money_diary/shared/controllers/ledger_controller.dart';
import 'package:money_diary/shared/controllers/today_controller.dart';
import 'package:money_diary/shared/models/ledger_entry.dart';
import 'package:money_diary/shared/util/ledger_calculator.dart';
import 'package:money_diary/shared/widgets/app_card.dart';
import 'package:money_diary/shared/widgets/app_content_width.dart';
import 'package:money_diary/shared/widgets/app_error_view.dart';
import 'package:money_diary/shared/widgets/entry_delete_dialog.dart';
import 'package:money_diary/shared/widgets/month_selector.dart';
import 'package:money_diary/shared/widgets/project_card.dart';

/// 홈 대시보드 — 고른 달의 현황과 남은 정기 거래, 진행 중인 프로젝트, 그 달의 거래
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final ledger = ref.watch(ledgerProvider);
    final month = ref.watch(selectedMonthProvider);
    final today = ref.watch(todayProvider);
    final isThisMonth = month.year == today.year && month.month == today.month;

    // 그 달의 수입(또는 지출)만 모아 보여 주고, 그 화면에서 둘 사이를 오갈 수 있게 합니다.
    const types = [EntryType.income, EntryType.expense];
    void showEntriesOf(EntryType type) => Navigator.of(context).push(
      ShareEntriesScreen.route(
        titles: [for (final type in types) 'report.total_${type.name}'.tr()],
        matchers: [
          for (final type in types) (LedgerEntry entry) => entry.type == type,
        ],
        initialIndex: types.indexOf(type),
      ),
    );

    return Scaffold(
      body: ledger.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => AppErrorView(
          message: 'common.load_failed'.tr(),
          onRetry: () => ref.invalidate(ledgerProvider),
        ),
        data: (book) {
          final entries = entriesInMonth(book.entries, month);
          final totals = totalsOf(entries);
          final upcoming = isThisMonth
              ? upcomingRecurringEntries(
                  book.entries,
                  today,
                  skipped: book.skippedOccurrences,
                )
              : const <LedgerEntry>[];
          return AppContentWidth(
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.gutter,
                0,
                AppSpacing.gutter,
                AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                Row(
                  children: [
                    const MonthSelector(),
                    const Spacer(),
                    IconButton(
                      tooltip: 'home.search'.tr(),
                      onPressed: () =>
                          Navigator.of(context).push(SearchScreen.route()),
                      icon: Icon(Icons.search, color: colors.textSecondary),
                    ),
                    IconButton(
                      tooltip: 'home.settings'.tr(),
                      onPressed: () =>
                          Navigator.of(context).push(SettingsScreen.route()),
                      icon: Icon(
                        Icons.settings_outlined,
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
                MonthlyStatusCard(
                  month: month,
                  totals: totals,
                  monthlyBudget: book.monthlyBudget,
                  dayOfMonth: isThisMonth ? today.day : null,
                  onIncomeTap: () => showEntriesOf(EntryType.income),
                  onExpenseTap: () => showEntriesOf(EntryType.expense),
                  footer: upcoming.isEmpty
                      ? null
                      : UpcomingRecurringTile(
                          entries: upcoming,
                          onEntryTap: (upcomingEntry) =>
                              Navigator.of(context).push(
                                EntryScreen.route(
                                  entry: book.entries.firstWhere(
                                    (entry) => entry.id == upcomingEntry.id,
                                  ),
                                ),
                              ),
                        ),
                ),
                const SizedBox(height: AppSpacing.lg),
                QuickActionRow(
                  onAdd: (type) =>
                      Navigator.of(context).push(EntryScreen.route(type: type)),
                ),
                for (final project in book.activeProjects) ...[
                  const SizedBox(height: AppSpacing.lg),
                  ProjectCard(
                    project: project,
                    spent: projectSpent(book.entries, project.id),
                    today: today,
                    onTap: () =>
                        Navigator.of(context).push(ProjectsScreen.route()),
                  ),
                ],
                const SizedBox(height: AppSpacing.sm),
                // 한 달치를 한꺼번에 그리지 않도록 날짜마다 목록의 자식으로 둡니다.
                MonthEntriesHeader(month: month, count: entries.length),
                if (entries.isEmpty) const _EmptyCard(),
                for (final (index, day) in groupByDay(entries).indexed)
                  Padding(
                    padding: EdgeInsets.only(
                      top: index > 0 ? AppSpacing.md : 0,
                    ),
                    child: DayEntriesCard(
                      day: day,
                      book: book,
                      today: today,
                      onEntryTap: (entry) => Navigator.of(
                        context,
                      ).push(EntryScreen.route(entry: entry)),
                      onEntrySwipe: (entry) =>
                          confirmDeleteEntry(context, ref, entry),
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

/// 고른 달에 거래가 없을 때의 안내
class _EmptyCard extends StatelessWidget {
  const _EmptyCard();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return AppCard(
      child: Column(
        children: [
          Text(
            'home.empty_title'.tr(),
            style: AppTypography.headlineSm.copyWith(
              color: colors.textPrimary,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'home.empty_description'.tr(),
            textAlign: TextAlign.center,
            style: AppTypography.bodyMd.copyWith(
              color: colors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

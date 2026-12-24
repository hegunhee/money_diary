import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:money_diary/core/themes/app_colors.dart';
import 'package:money_diary/core/themes/app_spacing.dart';
import 'package:money_diary/core/themes/app_typography.dart';
import 'package:money_diary/features/entry/screens/entry_screen.dart';
import 'package:money_diary/shared/controllers/ledger_controller.dart';
import 'package:money_diary/shared/controllers/today_controller.dart';
import 'package:money_diary/shared/models/ledger_entry.dart';
import 'package:money_diary/shared/util/entry_search.dart';
import 'package:money_diary/shared/util/ledger_calculator.dart';
import 'package:money_diary/shared/util/ledger_labels.dart';
import 'package:money_diary/shared/widgets/app_card.dart';
import 'package:money_diary/shared/widgets/app_content_width.dart';
import 'package:money_diary/shared/widgets/app_error_view.dart';
import 'package:money_diary/shared/widgets/daily_ledger_section.dart';
import 'package:money_diary/shared/widgets/entry_delete_dialog.dart';

/// 거래 검색 — 모든 달의 거래를 이름·메모·카테고리·자산·프로젝트·금액으로 찾습니다.
class SearchScreen extends HookConsumerWidget {
  const SearchScreen({super.key});

  /// 홈의 검색 버튼으로 여는 route
  static Route<void> route() =>
      MaterialPageRoute(builder: (_) => const SearchScreen());

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final ledger = ref.watch(ledgerProvider);
    final today = ref.watch(todayProvider);
    final controller = useTextEditingController();
    final query = useValueListenable(controller).text;

    Widget message(String text) => Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: AppTypography.bodyMd.copyWith(color: colors.textSecondary),
      ),
    );

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          controller: controller,
          autofocus: true,
          textInputAction: TextInputAction.search,
          style: AppTypography.bodyLg.copyWith(color: colors.textPrimary),
          decoration: InputDecoration(
            hintText: 'search.hint'.tr(),
            border: InputBorder.none,
          ),
        ),
        actions: [
          if (query.isNotEmpty)
            IconButton(
              tooltip: 'search.clear'.tr(),
              onPressed: controller.clear,
              icon: Icon(Icons.close, color: colors.textSecondary),
            ),
        ],
      ),
      body: ledger.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => AppErrorView(
          message: 'common.load_failed'.tr(),
          onRetry: () => ref.invalidate(ledgerProvider),
        ),
        data: (book) {
          final found = searchEntries(
            book.entries,
            query,
            textsOf: (entry) => [
              entry.title,
              ?entry.memo,
              ?entry.detail,
              ?entry.category?.label,
              ?book.assetById(entry.assetId)?.name,
              ?book.assetById(entry.toAssetId)?.name,
              ?book.projectById(entry.projectId)?.name,
            ],
          );
          final totals = totalsOf(found);
          return AppContentWidth(
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(
                AppSpacing.gutter,
                AppSpacing.sm,
                AppSpacing.gutter,
                AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                if (query.trim().isEmpty)
                  message('search.guide'.tr())
                else if (found.isEmpty)
                  message('search.empty'.tr())
                else ...[
                  AppCard(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'search.result_count'.tr(args: ['${found.length}']),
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
                  for (final day in groupByDay(found))
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
                      child: DailyLedgerSection(
                        day: day,
                        book: book,
                        showYear: day.date.year != today.year,
                        onEntryTap: (entry) => Navigator.of(
                          context,
                        ).push(EntryScreen.route(entry: entry)),
                        onEntryLongPress: (entry) =>
                            confirmDeleteEntry(context, ref, entry),
                      ),
                    ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

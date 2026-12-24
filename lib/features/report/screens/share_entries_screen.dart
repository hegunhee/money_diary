import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:money_diary/core/themes/app_colors.dart';
import 'package:money_diary/core/themes/app_layout.dart';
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
import 'package:money_diary/shared/widgets/app_filter_chip.dart';
import 'package:money_diary/shared/widgets/daily_ledger_section.dart';
import 'package:money_diary/shared/widgets/entry_delete_dialog.dart';

/// 조건 하나(분석의 몫, 홈의 총 수입·총 지출)에 드는 고른 달의 거래를 날짜별로 보여 줍니다.
/// 같은 묶음의 다른 조건으로는 위쪽 칩이나 좌우로 밀어서 옮겨 갑니다.
class ShareEntriesScreen extends HookConsumerWidget {
  const ShareEntriesScreen({
    required this.titles,
    required this.matchers,
    this.initialIndex = 0,
    super.key,
  }) : assert(titles.length == matchers.length);

  /// 조건마다의 이름(몫의 이름 등). 화면 제목과 칩에 씁니다.
  final List<String> titles;

  /// 조건마다 보여 줄 거래인지 가립니다. [titles] 와 순서가 같습니다.
  final List<bool Function(LedgerEntry entry)> matchers;

  /// 처음 보여 줄 조건의 순서
  final int initialIndex;

  /// 분석의 몫 줄이나 홈의 총 수입·총 지출을 눌러 여는 route
  static Route<void> route({
    required List<String> titles,
    required List<bool Function(LedgerEntry entry)> matchers,
    int initialIndex = 0,
  }) => MaterialPageRoute(
    builder: (_) => ShareEntriesScreen(
      titles: titles,
      matchers: matchers,
      initialIndex: initialIndex,
    ),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final ledger = ref.watch(ledgerProvider);
    final month = ref.watch(selectedMonthProvider);
    final selected = useState(initialIndex);
    final chipKeys = useMemoized(
      () => [for (final _ in titles) GlobalKey()],
      [titles.length],
    );
    final matches = matchers[selected.value];

    // 고른 칩이 칩 줄 가운데쯤 보이게 옮깁니다.
    useEffect(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final chip = chipKeys[selected.value].currentContext;
        if (chip != null && chip.mounted) {
          Scrollable.ensureVisible(
            chip,
            alignment: 0.5,
            duration: const Duration(milliseconds: 200),
          );
        }
      });
      return null;
    }, [selected.value]);

    void select(int index) {
      if (index != selected.value) {
        HapticFeedback.lightImpact();
        selected.value = index;
      }
    }

    void move(int step) {
      final next = selected.value + step;
      if (next >= 0 && next < titles.length) {
        select(next);
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          titles[selected.value],
          style: AppTypography.headlineMd.copyWith(color: colors.textPrimary),
        ),
        bottom: titles.length < 2
            ? null
            : PreferredSize(
                preferredSize: const Size.fromHeight(
                  AppLayout.minTouchTarget + AppSpacing.md,
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.gutter,
                    0,
                    AppSpacing.gutter,
                    AppSpacing.md,
                  ),
                  child: Row(
                    children: [
                      for (final (index, title) in titles.indexed) ...[
                        if (index > 0) const SizedBox(width: AppSpacing.sm),
                        AppFilterChip(
                          key: chipKeys[index],
                          label: title,
                          selected: index == selected.value,
                          onTap: () => select(index),
                        ),
                      ],
                    ],
                  ),
                ),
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
          // 왼쪽으로 밀면 다음, 오른쪽으로 밀면 이전 조건으로 옮겨 갑니다.
          return GestureDetector(
            onHorizontalDragEnd: (details) {
              final velocity = details.primaryVelocity ?? 0;
              if (velocity.abs() > 300) {
                move(velocity < 0 ? 1 : -1);
              }
            },
            child: AppContentWidth(
              child: ListView(
                // 조건을 바꾸면 목록을 맨 위부터 보여 줍니다.
                key: ValueKey(selected.value),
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
            ),
          );
        },
      ),
    );
  }
}

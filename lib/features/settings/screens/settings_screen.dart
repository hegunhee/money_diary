import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:money_diary/core/themes/app_colors.dart';
import 'package:money_diary/core/themes/app_layout.dart';
import 'package:money_diary/core/themes/app_spacing.dart';
import 'package:money_diary/core/themes/app_typography.dart';
import 'package:money_diary/features/entry/screens/entry_screen.dart';
import 'package:money_diary/features/settings/widgets/asset_budget_row.dart';
import 'package:money_diary/features/settings/widgets/asset_reorderable_list.dart';
import 'package:money_diary/features/settings/widgets/budget_edit_sheet.dart';
import 'package:money_diary/features/settings/widgets/net_worth_card.dart';
import 'package:money_diary/shared/controllers/ledger_controller.dart';
import 'package:money_diary/shared/controllers/today_controller.dart';
import 'package:money_diary/shared/models/asset_account.dart';
import 'package:money_diary/shared/models/asset_category.dart';
import 'package:money_diary/shared/models/ledger_book.dart';
import 'package:money_diary/shared/util/ledger_calculator.dart';
import 'package:money_diary/shared/util/ledger_labels.dart';
import 'package:money_diary/shared/widgets/app_card.dart';
import 'package:money_diary/shared/widgets/app_content_width.dart';
import 'package:money_diary/shared/widgets/app_error_view.dart';
import 'package:money_diary/shared/widgets/app_filter_chip.dart';
import 'package:money_diary/shared/widgets/app_sheet.dart';
import 'package:money_diary/shared/widgets/app_tap_row.dart';
import 'package:money_diary/shared/widgets/asset_category_add_sheet.dart';
import 'package:money_diary/shared/widgets/asset_edit_sheet.dart';

/// 설정 — 한 달 예산과 자산(계좌·카드·현금)을 관리합니다.
class SettingsScreen extends HookConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    // 자산 목록을 거르는 카테고리 id. null이면 전체를 카테고리별로 나눠 보여 줍니다.
    final tab = useState<String?>(null);
    final ledger = ref.watch(ledgerProvider);
    final today = ref.watch(todayProvider);

    void editAsset([AssetAccount? asset]) => showAppSheet<void>(
      context,
      title: asset == null
          ? 'settings.asset_add'.tr()
          : 'settings.asset_edit'.tr(),
      child: AssetEditSheet(asset: asset),
    );

    Future<void> deleteAsset(AssetAccount asset) async {
      final confirmed = await confirmDelete(
        context,
        message: 'settings.asset_delete_confirm'.tr(args: [asset.name]),
        confirmLabel: 'common.delete'.tr(),
        cancelLabel: 'common.cancel'.tr(),
      );
      if (!confirmed) {
        return;
      }
      var message = 'common.delete_failed'.tr();
      try {
        if (await ref.read(ledgerProvider.notifier).deleteAsset(asset.id)) {
          return;
        }
        message = 'settings.asset_in_use'.tr();
      } on Object {
        // 아래에서 실패를 알립니다.
      }
      if (context.mounted) {
        await showNotice(
          context,
          message: message,
          closeLabel: 'common.close'.tr(),
        );
      }
    }

    Future<void> addCategory() async {
      final added = await showAppSheet<AssetCategory>(
        context,
        title: 'settings.asset_category_add'.tr(),
        child: const AssetCategoryAddSheet(),
      );
      if (added != null) {
        tab.value = added.id;
      }
    }

    Future<void> deleteCategory(AssetCategory category) async {
      final confirmed = await confirmDelete(
        context,
        message: 'settings.asset_category_delete_confirm'.tr(
          args: [category.label],
        ),
        confirmLabel: 'common.delete'.tr(),
        cancelLabel: 'common.cancel'.tr(),
      );
      if (!confirmed) {
        return;
      }
      var message = 'common.delete_failed'.tr();
      try {
        if (await ref
            .read(ledgerProvider.notifier)
            .deleteAssetCategory(category.id)) {
          if (tab.value == category.id) {
            tab.value = null;
          }
          return;
        }
        message = 'settings.asset_category_in_use'.tr();
      } on Object {
        // 아래에서 실패를 알립니다.
      }
      if (context.mounted) {
        await showNotice(
          context,
          message: message,
          closeLabel: 'common.close'.tr(),
        );
      }
    }

    Future<void> reorderAsset(
      LedgerBook book,
      AssetCategory category,
      int from,
      int to,
    ) async {
      try {
        await ref
            .read(ledgerProvider.notifier)
            .reorderAssets(
              moveAsset(
                book.assets,
                (asset) => asset.category == category,
                from,
                to,
              ),
            );
      } on Object {
        if (context.mounted) {
          await showNotice(
            context,
            message: 'settings.save_failed'.tr(),
            closeLabel: 'common.close'.tr(),
          );
        }
      }
    }

    return Scaffold(
      body: ledger.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => AppErrorView(
          message: 'common.load_failed'.tr(),
          onRetry: () => ref.invalidate(ledgerProvider),
        ),
        data: (book) {
          final thisMonth = entriesInMonth(book.entries, today);
          final budgeted = [
            for (final asset in book.assets)
              if (asset.monthlyBudget > 0) asset,
          ];
          final categories = book.allAssetCategories;
          // 카테고리마다 자산을 모읍니다. 비어 있는 카테고리는 보여 주지 않습니다.
          final groups = [
            for (final category in categories)
              if (tab.value == null || tab.value == category.id)
                (
                  category,
                  [
                    for (final asset in book.assets)
                      if (asset.category == category) asset,
                  ],
                ),
          ].where((group) => group.$2.isNotEmpty).toList();
          return AppContentWidth(
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.gutter,
                    AppSpacing.gutter,
                    AppSpacing.gutter,
                    0,
                  ),
                  sliver: SliverList.list(
                    children: [
                      AppCard(
                        padding: EdgeInsets.zero,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            AppTapRow(
                              onTap: () => showAppSheet<void>(
                                context,
                                title: 'settings.budget'.tr(),
                                child: BudgetEditSheet(
                                  monthlyBudget: book.monthlyBudget,
                                  assets: book.assets,
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(AppSpacing.lg),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.tune,
                                      size: 20,
                                      color: colors.primary,
                                    ),
                                    const SizedBox(width: AppSpacing.md),
                                    Expanded(
                                      child: Text(
                                        'settings.budget'.tr(),
                                        style: AppTypography.bodyLg.copyWith(
                                          color: colors.textPrimary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      book.monthlyBudget > 0
                                          ? wonSymbolLabel(book.monthlyBudget)
                                          : 'settings.budget_unset'.tr(),
                                      style: AppTypography.amountMd.copyWith(
                                        color: book.monthlyBudget > 0
                                            ? colors.textPrimary
                                            : colors.textSecondary,
                                      ),
                                    ),
                                    Icon(
                                      Icons.chevron_right,
                                      size: 20,
                                      color: colors.textSecondary,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (budgeted.isNotEmpty) ...[
                              Divider(
                                height: 1,
                                color: colors.divider.withValues(alpha: 0.3),
                              ),
                              Padding(
                                padding: const EdgeInsets.all(AppSpacing.lg),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    for (final (index, asset)
                                        in budgeted.indexed) ...[
                                      if (index > 0)
                                        const SizedBox(height: AppSpacing.md),
                                      AssetBudgetRow(
                                        asset: asset,
                                        spent: assetSpent(thisMonth, asset.id),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'settings.assets'.tr(),
                              style: AppTypography.headlineSm.copyWith(
                                color: colors.textPrimary,
                              ),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: editAsset,
                            icon: const Icon(Icons.add, size: 18),
                            label: Text('settings.asset_add'.tr()),
                          ),
                        ],
                      ),
                      NetWorthCard(
                        assets: book.assets,
                        monthlyChange: totalsOf(thisMonth).net,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            AppFilterChip(
                              label: 'settings.asset_tab_all'.tr(),
                              selected: tab.value == null,
                              onTap: () => tab.value = null,
                            ),
                            for (final item in categories) ...[
                              const SizedBox(width: AppSpacing.sm),
                              AppFilterChip(
                                label: item.label,
                                selected: item.id == tab.value,
                                onTap: () => tab.value = item.id,
                                onLongPress: item.isCustom
                                    ? () => deleteCategory(item)
                                    : null,
                              ),
                            ],
                            const SizedBox(width: AppSpacing.sm),
                            AppFilterChip(
                              label: 'settings.asset_category_add'.tr(),
                              icon: Icons.add,
                              selected: false,
                              onTap: addCategory,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      if (groups.isEmpty)
                        AppCard(
                          child: Text(
                            book.assets.isEmpty
                                ? 'settings.assets_empty'.tr()
                                : 'settings.asset_tab_empty'.tr(),
                            textAlign: TextAlign.center,
                            style: AppTypography.bodyMd.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                for (final (category, assets) in groups) ...[
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.gutter,
                      AppSpacing.sm,
                      AppSpacing.gutter,
                      AppSpacing.sm,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: _GroupHeader(category: category, assets: assets),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.gutter,
                      0,
                      AppSpacing.gutter,
                      AppSpacing.lg,
                    ),
                    sliver: AssetReorderableList(
                      assets: assets,
                      onTap: (asset) => Navigator.of(
                        context,
                      ).push(EntryScreen.route(assetId: asset.id)),
                      onLongPress: (asset) => showAppSheet<void>(
                        context,
                        title: asset.name,
                        child: _AssetActionSheet(
                          onEdit: () => editAsset(asset),
                          onDelete: () => deleteAsset(asset),
                        ),
                      ),
                      onDelete: deleteAsset,
                      onReorder: (from, to) =>
                          reorderAsset(book, category, from, to),
                    ),
                  ),
                ],
                const SliverPadding(
                  padding: EdgeInsets.only(bottom: AppSpacing.gutter),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// 자산 카테고리 묶음의 머리줄. 이름과 그 카테고리 자산의 합계를 적습니다.
/// 자산 줄을 꾹 눌렀을 때 수정과 삭제 중 하나를 고르는 시트
class _AssetActionSheet extends StatelessWidget {
  const _AssetActionSheet({required this.onEdit, required this.onDelete});

  final VoidCallback onEdit;

  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    Widget action(IconData icon, String label, Color color, VoidCallback run) =>
        AppTapRow(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: () {
            Navigator.of(context).pop();
            run();
          },
          child: SizedBox(
            height: AppLayout.minTouchTarget + AppSpacing.sm,
            child: Row(
              children: [
                Icon(icon, size: 22, color: color),
                const SizedBox(width: AppSpacing.md),
                Text(label, style: AppTypography.bodyLg.copyWith(color: color)),
              ],
            ),
          ),
        );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        action(
          Icons.edit_outlined,
          'settings.asset_edit'.tr(),
          colors.textPrimary,
          onEdit,
        ),
        action(
          Icons.delete_outline,
          'settings.asset_delete'.tr(),
          colors.error,
          onDelete,
        ),
      ],
    );
  }
}

class _GroupHeader extends StatelessWidget {
  const _GroupHeader({required this.category, required this.assets});

  final AssetCategory category;

  final List<AssetAccount> assets;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Row(
      children: [
        Icon(category.icon, size: 18, color: colors.textSecondary),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            'settings.asset_group'.tr(
              args: [category.label, '${assets.length}'],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.labelMd.copyWith(
              color: colors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Text(
          category.kind.countsTowardNetWorth
              ? wonLabel(assetTotal(assets))
              : 'settings.asset_group_due'.tr(
                  args: [wonLabel(assetTotal(assets))],
                ),
          style: AppTypography.amountMd.copyWith(color: colors.textSecondary),
        ),
      ],
    );
  }
}

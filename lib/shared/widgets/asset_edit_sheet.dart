import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:money_diary/core/themes/app_spacing.dart';
import 'package:money_diary/shared/controllers/ledger_controller.dart';
import 'package:money_diary/shared/models/asset_account.dart';
import 'package:money_diary/shared/models/asset_category.dart';
import 'package:money_diary/shared/util/ledger_labels.dart';
import 'package:money_diary/shared/util/won_format.dart';
import 'package:money_diary/shared/util/won_input.dart';
import 'package:money_diary/shared/widgets/app_fill_button.dart';
import 'package:money_diary/shared/widgets/app_filter_chip.dart';
import 'package:money_diary/shared/widgets/app_sheet.dart';
import 'package:money_diary/shared/widgets/asset_category_add_sheet.dart';
import 'package:money_diary/shared/widgets/inline_error_text.dart';

/// 자산을 더하거나 고치는 시트. [asset]이 null이면 새 자산을 만듭니다.
class AssetEditSheet extends HookConsumerWidget {
  const AssetEditSheet({this.asset, super.key});

  final AssetAccount? asset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final editing = asset;
    final name = useTextEditingController(text: editing?.name);
    final balance = useTextEditingController(
      text: editing == null || editing.balance == 0
          ? ''
          : formatWon(editing.balance),
    );
    final category = useState(
      editing?.category ?? AssetCategory.of(AssetKind.bank),
    );
    final categories =
        ref.watch(ledgerProvider).value?.allAssetCategories ??
        AssetCategory.builtIns;
    final error = useState<String?>(null);
    final busy = useState(false);

    Future<void> run(Future<String?> Function() action) async {
      if (busy.value) {
        return;
      }
      busy.value = true;
      String? failure;
      try {
        failure = await action();
      } on Object {
        failure = 'settings.save_failed'.tr();
      }
      if (!context.mounted) {
        return;
      }
      busy.value = false;
      error.value = failure;
      if (failure == null) {
        Navigator.of(context).pop();
      }
    }

    Future<void> save() async {
      final trimmed = name.text.trim();
      if (trimmed.isEmpty) {
        error.value = 'settings.asset_name_required'.tr();
        return;
      }
      // 지운 자산과 같은 이름이면 되살려 지난 거래와 다시 잇거나, 따로 새로 만들지 묻습니다.
      final hidden = editing == null
          ? ref.read(ledgerProvider).value?.hiddenAssetNamed(trimmed)
          : null;
      final AssetAccount? base;
      if (hidden == null) {
        base = editing;
      } else {
        final restore = await _askRestore(context, trimmed);
        if (restore == null || !context.mounted) {
          return;
        }
        base = restore ? hidden : null;
      }
      await run(() async {
        await ref
            .read(ledgerProvider.notifier)
            .saveAsset(
              AssetAccount(
                id:
                    base?.id ??
                    'asset-${DateTime.now().microsecondsSinceEpoch}',
                name: trimmed,
                kind: category.value.kind,
                customCategory: category.value.isCustom ? category.value : null,
                balance: parseWon(balance.text),
                monthlyBudget: base?.monthlyBudget ?? 0,
              ),
            );
        return null;
      });
    }

    Future<void> addCategory() async {
      final added = await showAppSheet<AssetCategory>(
        context,
        title: 'settings.asset_category_add'.tr(),
        child: const AssetCategoryAddSheet(),
      );
      if (added != null) {
        category.value = added;
      }
    }

    Future<void> delete() async {
      final confirmed = await confirmDelete(
        context,
        message: 'settings.asset_delete_confirm'.tr(args: [editing!.name]),
        confirmLabel: 'common.delete'.tr(),
        cancelLabel: 'common.cancel'.tr(),
      );
      if (!confirmed) {
        return;
      }
      await run(() async {
        await ref.read(ledgerProvider.notifier).deleteAsset(editing.id);
        return null;
      });
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: name,
          textInputAction: TextInputAction.next,
          decoration: appInputDecoration(
            context,
            label: 'settings.asset_name'.tr(),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final item in categories)
              AppFilterChip(
                label: item.label,
                icon: item.icon,
                selected: item == category.value,
                onTap: () => category.value = item,
              ),
            AppFilterChip(
              label: 'settings.asset_category_add'.tr(),
              icon: Icons.add,
              selected: false,
              onTap: addCategory,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        TextField(
          controller: balance,
          keyboardType: TextInputType.number,
          inputFormatters: [WonInputFormatter()],
          decoration: appInputDecoration(
            context,
            label: category.value.kind.countsTowardNetWorth
                ? 'settings.asset_balance'.tr()
                : 'settings.asset_due'.tr(),
            prefix: '₩ ',
          ),
        ),
        if (error.value != null) ...[
          const SizedBox(height: AppSpacing.sm),
          InlineErrorText(error.value!),
        ],
        const SizedBox(height: AppSpacing.lg),
        AppFillButton(
          label: 'common.save'.tr(),
          onPressed: busy.value ? null : save,
        ),
        if (editing != null)
          TextButton(
            onPressed: busy.value ? null : delete,
            child: Text('settings.asset_delete'.tr()),
          ),
      ],
    );
  }
}

/// 지운 자산과 같은 이름으로 만들 때 되살릴지 묻습니다. 되살리면 true, 새로 만들면 false,
/// 닫으면 null입니다.
Future<bool?> _askRestore(BuildContext context, String name) =>
    showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text('settings.asset_restore_message'.tr(args: [name])),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('settings.asset_restore_new'.tr()),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text('settings.asset_restore'.tr()),
          ),
        ],
      ),
    );

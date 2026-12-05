import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:money_diary/core/themes/app_colors.dart';
import 'package:money_diary/core/themes/app_spacing.dart';
import 'package:money_diary/core/themes/app_typography.dart';
import 'package:money_diary/shared/controllers/ledger_controller.dart';
import 'package:money_diary/shared/models/asset_account.dart';
import 'package:money_diary/shared/models/asset_category.dart';
import 'package:money_diary/shared/util/ledger_labels.dart';
import 'package:money_diary/shared/widgets/app_fill_button.dart';
import 'package:money_diary/shared/widgets/app_filter_chip.dart';
import 'package:money_diary/shared/widgets/app_sheet.dart';
import 'package:money_diary/shared/widgets/inline_error_text.dart';

/// 자산 카테고리의 이름과 따를 종류를 받아 더하는 시트. 더한 카테고리를 돌려주며 닫힙니다.
class AssetCategoryAddSheet extends HookConsumerWidget {
  const AssetCategoryAddSheet({super.key});

  /// 칩 한 개에 들어가는 이름 길이
  static const _maxLength = 12;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final name = useTextEditingController();
    final kind = useState(AssetKind.bank);
    final error = useState<String?>(null);
    final busy = useState(false);

    Future<void> save() async {
      final text = name.text.trim();
      if (text.isEmpty) {
        error.value = 'settings.asset_category_name_required'.tr();
        return;
      }
      busy.value = true;
      try {
        final added = await ref
            .read(ledgerProvider.notifier)
            .addAssetCategory(text, kind.value);
        if (!context.mounted) {
          return;
        }
        if (added == null) {
          busy.value = false;
          error.value = 'settings.asset_category_duplicate'.tr();
        } else {
          Navigator.of(context).pop<AssetCategory>(added);
        }
      } on Object {
        if (context.mounted) {
          busy.value = false;
          error.value = 'settings.save_failed'.tr();
        }
      }
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: name,
          autofocus: true,
          maxLength: _maxLength,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => save(),
          decoration: appInputDecoration(
            context,
            label: 'settings.asset_category_name'.tr(),
          ),
        ),
        Text(
          'settings.asset_category_kind_hint'.tr(),
          style: AppTypography.bodySm.copyWith(color: colors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final item in AssetKind.values)
              AppFilterChip(
                label: item.label,
                icon: item.icon,
                selected: item == kind.value,
                onTap: () => kind.value = item,
              ),
          ],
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
      ],
    );
  }
}

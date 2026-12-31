import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:money_diary/core/themes/app_colors.dart';
import 'package:money_diary/core/themes/app_spacing.dart';
import 'package:money_diary/core/themes/app_typography.dart';
import 'package:money_diary/features/entry/widgets/entry_type_segment.dart';
import 'package:money_diary/shared/models/ledger_category.dart';
import 'package:money_diary/shared/models/ledger_entry.dart';
import 'package:money_diary/shared/util/ledger_labels.dart';

/// 카테고리를 고르거나 새로 더하는 칸들. 사용자가 더한 카테고리는 꾹 눌러 지웁니다.
class CategoryPickerGrid extends StatelessWidget {
  const CategoryPickerGrid({
    required this.type,
    required this.categories,
    required this.selected,
    required this.onSelected,
    required this.onDelete,
    required this.onAdd,
    super.key,
  });

  /// 지출인지 수입인지. 고른 칸의 색이 달라집니다.
  final EntryType type;

  final List<LedgerCategory> categories;

  final LedgerCategory? selected;

  final ValueChanged<LedgerCategory> onSelected;

  final ValueChanged<LedgerCategory> onDelete;

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final accent = entryTypeColor(colors, type);
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: AppSpacing.xs,
      crossAxisSpacing: AppSpacing.xs,
      childAspectRatio: 2.6,
      children: [
        for (final item in categories)
          Semantics(
            button: true,
            selected: item == selected,
            child: Material(
              color: item == selected
                  ? (type == EntryType.income
                        ? colors.incomeTint
                        : colors.expenseTint)
                  : colors.surfaceContainer,
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: InkWell(
                onTap: () => onSelected(item),
                onLongPress: item.isCustom ? () => onDelete(item) : null,
                borderRadius: BorderRadius.circular(AppRadius.md),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      item.icon,
                      size: 18,
                      color: item == selected ? accent : colors.textSecondary,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.labelMd.copyWith(
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        Material(
          color: colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
            side: BorderSide(color: colors.divider),
          ),
          child: InkWell(
            onTap: onAdd,
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.add, size: 18, color: colors.primary),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  'entry.category_add'.tr(),
                  style: AppTypography.labelMd.copyWith(
                    color: colors.primary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

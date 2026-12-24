import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:money_diary/core/themes/app_colors.dart';
import 'package:money_diary/core/themes/app_spacing.dart';
import 'package:money_diary/core/themes/app_typography.dart';

/// 목록의 줄을 왼쪽으로 밀어 지우게 합니다.
///
/// 밀고 나면 [onDelete] 가 지울지 묻고 지운 뒤 지웠는지를 돌려줍니다. 지우지 않았으면 줄이
/// 제자리로 돌아옵니다. 지운 줄은 가계부가 바뀌며 목록에서 빠지므로, 같은 거래의 줄이 다시
/// 그려지지 않도록 [key] 는 거래마다 달라야 합니다.
///
/// 밀리는 동안 아래 바탕이 비치지 않게 [child] 는 불투명한 바탕을 가져야 합니다.
class AppSwipeDelete extends StatelessWidget {
  const AppSwipeDelete({
    required Key super.key,
    required this.onDelete,
    required this.child,
  });

  /// 지울지 묻고 지웁니다. 지웠으면 true
  final Future<bool> Function() onDelete;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Dismissible(
      key: key!,
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) => onDelete(),
      background: ColoredBox(
        color: colors.error,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Icon(Icons.delete_outline, color: colors.onPrimary),
              const SizedBox(width: AppSpacing.xs),
              Text(
                'common.delete'.tr(),
                style: AppTypography.labelMd.copyWith(color: colors.onPrimary),
              ),
            ],
          ),
        ),
      ),
      child: child,
    );
  }
}

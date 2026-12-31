import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:money_diary/core/themes/app_colors.dart';
import 'package:money_diary/core/themes/app_spacing.dart';
import 'package:money_diary/core/themes/app_typography.dart';
import 'package:money_diary/features/account/controllers/account_controller.dart';
import 'package:money_diary/features/account/widgets/google_connect.dart';
import 'package:money_diary/shared/widgets/app_content_width.dart';
import 'package:money_diary/shared/widgets/app_fill_button.dart';

/// 처음 켰을 때 구글로 시작할지 게스트로 시작할지 고르는 화면
///
/// 게스트는 이 폰에만 저장되고, 구글로 로그인해야 백업된다는 것을 여기서 알립니다.
class WelcomeScreen extends HookConsumerWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final busy = useState(false);

    Future<void> run(Future<void> Function() action) async {
      if (busy.value) {
        return;
      }
      busy.value = true;
      try {
        await action();
      } finally {
        if (context.mounted) {
          busy.value = false;
        }
      }
    }

    return Scaffold(
      body: SafeArea(
        child: AppContentWidth(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Spacer(),
                Icon(
                  Icons.account_balance_wallet_outlined,
                  size: 56,
                  color: colors.primary,
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  'common.app_name'.tr(),
                  textAlign: TextAlign.center,
                  style: AppTypography.headlineLg.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'account.welcome_description'.tr(),
                  textAlign: TextAlign.center,
                  style: AppTypography.bodyMd.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
                const Spacer(),
                AppFillButton(
                  label: 'account.google_start'.tr(),
                  icon: Icons.cloud_upload_outlined,
                  onPressed: busy.value
                      ? null
                      : () => run(() => connectGoogle(context, ref)),
                ),
                const SizedBox(height: AppSpacing.sm),
                AppFillButton(
                  label: 'account.guest_start'.tr(),
                  variant: AppFillVariant.tonal,
                  onPressed: busy.value
                      ? null
                      : () => run(
                          ref.read(accountProvider.notifier).continueAsGuest,
                        ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'account.guest_notice'.tr(),
                  textAlign: TextAlign.center,
                  style: AppTypography.bodySm.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

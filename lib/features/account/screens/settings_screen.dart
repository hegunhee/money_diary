import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:money_diary/core/themes/app_colors.dart';
import 'package:money_diary/core/themes/app_spacing.dart';
import 'package:money_diary/core/themes/app_typography.dart';
import 'package:money_diary/features/account/widgets/google_connect.dart';
import 'package:money_diary/shared/controllers/account_controller.dart';
import 'package:money_diary/shared/models/account.dart';
import 'package:money_diary/shared/repositories/analytics_repository.dart';
import 'package:money_diary/shared/widgets/app_card.dart';
import 'package:money_diary/shared/widgets/app_content_width.dart';
import 'package:money_diary/shared/widgets/app_fill_button.dart';
import 'package:money_diary/shared/widgets/app_sheet.dart';

/// 설정 — 계정과 백업
class SettingsScreen extends HookConsumerWidget {
  const SettingsScreen({super.key});

  /// 홈의 설정 버튼으로 여는 route
  static Route<void> route() =>
      MaterialPageRoute(builder: (_) => const SettingsScreen());

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final account = ref.watch(accountProvider).value;
    final busy = useState(false);
    final isGoogle = account?.mode == AccountMode.google;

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

    Future<void> signOut() async {
      final confirmed = await confirmDelete(
        context,
        message: 'account.sign_out_confirm'.tr(),
        confirmLabel: 'account.sign_out'.tr(),
        cancelLabel: 'common.cancel'.tr(),
      );
      if (confirmed) {
        await ref.read(accountProvider.notifier).signOut();
      }
    }

    Future<void> deleteAccount() async {
      final confirmed = await confirmDelete(
        context,
        message: 'account.delete_confirm'.tr(),
        confirmLabel: 'account.delete'.tr(),
        cancelLabel: 'common.cancel'.tr(),
      );
      if (!confirmed) {
        return;
      }
      try {
        if (await ref.read(accountProvider.notifier).deleteAccount()) {
          ref.read(analyticsRepositoryProvider).accountDeleted();
        }
      } on Object {
        if (context.mounted) {
          await showNotice(
            context,
            message: 'account.delete_failed'.tr(),
            closeLabel: 'common.close'.tr(),
          );
        }
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'account.settings_title'.tr(),
          style: AppTypography.headlineMd.copyWith(color: colors.textPrimary),
        ),
      ),
      body: AppContentWidth(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.gutter),
          children: [
            AppCard(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        isGoogle
                            ? Icons.cloud_done_outlined
                            : Icons.cloud_off_outlined,
                        color: isGoogle ? colors.primary : colors.textSecondary,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          isGoogle
                              ? 'account.google_title'.tr()
                              : 'account.guest_title'.tr(),
                          style: AppTypography.headlineSm.copyWith(
                            color: colors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    isGoogle
                        ? 'account.google_description'.tr(
                            args: [account?.email ?? ''],
                          )
                        : 'account.guest_description'.tr(),
                    style: AppTypography.bodyMd.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  if (isGoogle) ...[
                    AppFillButton(
                      label: 'account.sign_out'.tr(),
                      variant: AppFillVariant.tonal,
                      onPressed: busy.value ? null : () => run(signOut),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    TextButton(
                      onPressed: busy.value ? null : () => run(deleteAccount),
                      child: Text(
                        'account.delete'.tr(),
                        style: AppTypography.labelMd.copyWith(
                          color: colors.error,
                        ),
                      ),
                    ),
                  ] else
                    AppFillButton(
                      label: 'account.google_connect'.tr(),
                      icon: Icons.cloud_upload_outlined,
                      onPressed: busy.value
                          ? null
                          : () => run(() => connectGoogle(context, ref)),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:money_diary/features/account/controllers/account_controller.dart';
import 'package:money_diary/features/account/models/connect_result.dart';
import 'package:money_diary/shared/widgets/app_sheet.dart';

/// 구글 연결을 시작하고, 충돌이 있으면 묻고 실패하면 알립니다. 시작 화면과 설정이 함께 씁니다.
Future<void> connectGoogle(BuildContext context, WidgetRef ref) async {
  final result = await ref
      .read(accountProvider.notifier)
      .connectGoogle(
        askPreferServer: (conflicts) async =>
            context.mounted ? _askPreferServer(context, conflicts) : null,
      );
  final message = switch (result) {
    ConnectResult.signInFailed => 'account.sign_in_failed'.tr(),
    ConnectResult.backupFailed => 'account.backup_failed'.tr(),
    ConnectResult.connected || ConnectResult.canceled => null,
  };
  if (message != null && context.mounted) {
    await showNotice(
      context,
      message: message,
      closeLabel: 'common.close'.tr(),
    );
  }
}

/// 충돌한 기록을 백업 쪽으로 남기면 true, 이 폰 쪽이면 false 입니다.
Future<bool?> _askPreferServer(BuildContext context, int conflicts) =>
    showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('account.conflict_title'.tr()),
        content: Text('account.conflict_message'.tr(args: ['$conflicts'])),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('account.conflict_phone'.tr()),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text('account.conflict_server'.tr()),
          ),
        ],
      ),
    );

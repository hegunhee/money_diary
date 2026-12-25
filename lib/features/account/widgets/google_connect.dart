import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:money_diary/shared/controllers/account_controller.dart';
import 'package:money_diary/shared/repositories/analytics_repository.dart';
import 'package:money_diary/shared/widgets/app_sheet.dart';

/// 구글로 로그인하고 백업을 맞춥니다. 로그인해 백업이 켜졌으면 true 입니다.
///
/// 서버에 백업이 없으면 이 폰의 기록을 올리고, 있으면 둘을 합칩니다. 충돌이 있을 때만 이 폰과
/// 백업 중 어느 쪽을 남길지 한 번 묻습니다. 고르지 않고 닫으면 로그아웃해 게스트로 남습니다.
Future<bool> connectGoogle(BuildContext context, WidgetRef ref) async {
  final account = ref.read(accountProvider.notifier);
  Future<bool> fail(String message) async {
    await account.signOut();
    if (context.mounted) {
      await showNotice(
        context,
        message: message,
        closeLabel: 'common.close'.tr(),
      );
    }
    return false;
  }

  try {
    if (!await account.signInWithGoogle()) {
      return false;
    }
  } on Object {
    return fail('account.sign_in_failed'.tr());
  }
  try {
    if (await account.lastBackupAt() == null) {
      await account.uploadThisPhone();
      ref.read(analyticsRepositoryProvider).googleConnected(merged: false);
      account.finishConnecting();
      return true;
    }
    var merged = await account.mergeBackup();
    if (merged.conflicts > 0) {
      final preferServer = context.mounted
          ? await _askPreferServer(context, merged.conflicts)
          : null;
      if (preferServer == null) {
        await account.signOut();
        return false;
      }
      if (!preferServer) {
        merged = await account.mergeBackup(preferServer: false);
      }
    }
    await account.applyMerged(merged);
    ref.read(analyticsRepositoryProvider).googleConnected(merged: true);
    account.finishConnecting();
    return true;
  } on Object {
    return fail('account.backup_failed'.tr());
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

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:money_diary/shared/controllers/account_controller.dart';
import 'package:money_diary/shared/repositories/analytics_repository.dart';
import 'package:money_diary/shared/util/ledger_labels.dart';
import 'package:money_diary/shared/widgets/app_sheet.dart';

/// 구글로 로그인하고 백업을 맞춥니다. 로그인해 백업이 켜졌으면 true 입니다.
///
/// 서버에 백업이 없으면 이 폰의 기록을 올립니다. 백업이 있으면 불러올지만 묻습니다 —
/// 게스트가 실수로 서버 백업을 덮어쓰지 않도록 이 폰 기록으로 바꾸는 길은 두지 않습니다.
/// 불러오지 않으면 로그아웃해 게스트로 남습니다.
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
    final last = await account.lastBackupAt();
    if (last == null) {
      await account.uploadThisPhone();
      ref.read(analyticsRepositoryProvider).googleConnected(restored: false);
      return true;
    }
    if (!context.mounted) {
      return false;
    }
    if (await _askRestore(context, last) ?? false) {
      await account.restoreBackup();
      ref.read(analyticsRepositoryProvider).googleConnected(restored: true);
      return true;
    }
    await account.signOut();
    return false;
  } on Object {
    return fail('account.backup_failed'.tr());
  }
}

Future<bool?> _askRestore(BuildContext context, DateTime last) =>
    showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('account.restore_title'.tr()),
        content: Text(
          'account.restore_message'.tr(
            args: ['${dottedDateLabel(last)} ${timeLabel(last)}'],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('common.cancel'.tr()),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text('account.restore'.tr()),
          ),
        ],
      ),
    );

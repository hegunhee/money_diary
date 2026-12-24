import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:money_diary/core/themes/app_colors.dart';
import 'package:money_diary/shared/controllers/ledger_controller.dart';
import 'package:money_diary/shared/models/entry_delete_choice.dart';
import 'package:money_diary/shared/models/ledger_entry.dart';
import 'package:money_diary/shared/util/ledger_calculator.dart';
import 'package:money_diary/shared/util/ledger_labels.dart';
import 'package:money_diary/shared/widgets/app_sheet.dart';

/// 거래 줄을 꾹 누르거나 밀었을 때: 지울지 묻고, 지우면 자산 잔액도 되돌립니다. 지웠으면 true
Future<bool> confirmDeleteEntry(
  BuildContext context,
  WidgetRef ref,
  LedgerEntry entry,
) async {
  final choice = await askDeleteEntry(
    context,
    ref,
    entry,
    message: 'ledger.delete_confirm'.tr(
      namedArgs: {
        'title': entry.title,
        'amount': signedWonLabel(entry.type, entry.amount),
      },
    ),
  );
  if (choice == null) {
    return false;
  }
  try {
    await ref
        .read(ledgerProvider.notifier)
        .deleteEntry(
          entry,
          keepRecurring: choice == EntryDeleteChoice.skipOccurrence,
        );
    unawaited(HapticFeedback.mediumImpact());
    return true;
  } on Object {
    if (context.mounted) {
      await showNotice(
        context,
        message: 'common.delete_failed'.tr(),
        closeLabel: 'common.close'.tr(),
      );
    }
    return false;
  }
}

/// 거래를 지울지 묻습니다. 지우지 않으면 null입니다.
///
/// 다음 거래를 만들 차례인 반복 회차는 지우면 반복이 멈추므로, 이 회차만 지우고 반복을
/// 이어 갈지 반복도 멈출지 고르게 합니다.
Future<EntryDeleteChoice?> askDeleteEntry(
  BuildContext context,
  WidgetRef ref,
  LedgerEntry entry, {
  required String message,
}) async {
  final entries = ref.read(ledgerProvider).value?.entries ?? const [];
  if (!canSkipOccurrence(entries, entry)) {
    final confirmed = await confirmDelete(
      context,
      message: message,
      confirmLabel: 'common.delete'.tr(),
      cancelLabel: 'common.cancel'.tr(),
    );
    return confirmed ? EntryDeleteChoice.delete : null;
  }
  return showDialog<EntryDeleteChoice>(
    context: context,
    builder: (context) => AlertDialog(
      content: Text('$message\n\n${'ledger.delete_recurring_hint'.tr()}'),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text('common.cancel'.tr()),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(EntryDeleteChoice.delete),
          child: Text(
            'ledger.delete_recurring_stop'.tr(),
            style: TextStyle(color: context.colors.error),
          ),
        ),
        TextButton(
          onPressed: () =>
              Navigator.of(context).pop(EntryDeleteChoice.skipOccurrence),
          child: Text('ledger.delete_recurring_once'.tr()),
        ),
      ],
    ),
  );
}

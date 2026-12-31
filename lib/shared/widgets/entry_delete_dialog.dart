import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:money_diary/shared/controllers/ledger_controller.dart';
import 'package:money_diary/shared/models/entry_delete_choice.dart';
import 'package:money_diary/shared/models/ledger_entry.dart';
import 'package:money_diary/shared/util/ledger_calculator.dart';
import 'package:money_diary/shared/util/ledger_labels.dart';
import 'package:money_diary/shared/widgets/app_sheet.dart';
import 'package:money_diary/shared/widgets/recurring_delete_sheet.dart';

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
    await ref.read(ledgerProvider.notifier).deleteEntry(entry, choice: choice);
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
/// 반복 회차면 이 회차만 · 이후 모두 · 전체 가운데 고르게 합니다. 회차가 하나뿐이면 고를 것이
/// 없으므로, 지우면 반복도 끝난다고 알리고 지울지만 묻습니다.
Future<EntryDeleteChoice?> askDeleteEntry(
  BuildContext context,
  WidgetRef ref,
  LedgerEntry entry, {
  required String message,
}) async {
  final entries = ref.read(ledgerProvider).value?.entries ?? const [];
  if (seriesEntries(entries, entry).length > 1) {
    return showAppSheet<EntryDeleteChoice>(
      context,
      title: 'ledger.delete_recurring.title'.tr(),
      child: RecurringDeleteSheet(
        message: message,
        counts: {
          for (final choice in EntryDeleteChoice.values)
            choice: entriesToDelete(entries, entry, choice).length,
        },
      ),
    );
  }
  final confirmed = await confirmDelete(
    context,
    message: entry.isRecurring
        ? '$message\n\n${'ledger.delete_recurring.single_hint'.tr()}'
        : message,
    confirmLabel: 'common.delete'.tr(),
    cancelLabel: 'common.cancel'.tr(),
  );
  return confirmed ? EntryDeleteChoice.onlyThis : null;
}

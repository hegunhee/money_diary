import 'package:money_diary/shared/models/asset_account.dart';
import 'package:money_diary/shared/models/entry_delete_choice.dart';
import 'package:money_diary/shared/models/ledger_category.dart';
import 'package:money_diary/shared/models/ledger_entry.dart';
import 'package:money_diary/shared/models/ledger_summary.dart';
import 'package:money_diary/shared/models/project.dart';

/// [month]가 속한 달의 거래만 고릅니다.
List<LedgerEntry> entriesInMonth(List<LedgerEntry> entries, DateTime month) => [
  for (final entry in entries)
    if (entry.occurredAt.year == month.year &&
        entry.occurredAt.month == month.month)
      entry,
];

/// 수입·지출 합계를 냅니다. 이체는 자산 간 이동이라 어느 쪽에도 더하지 않습니다.
LedgerTotals totalsOf(Iterable<LedgerEntry> entries) {
  var income = 0;
  var expense = 0;
  var transfer = 0;
  var transferCount = 0;
  for (final entry in entries) {
    switch (entry.type) {
      case EntryType.income:
        income += entry.amount;
      case EntryType.expense:
        expense += entry.amount;
      case EntryType.transfer:
        transfer += entry.amount;
        transferCount++;
    }
  }
  return LedgerTotals(
    income: income,
    expense: expense,
    transfer: transfer,
    transferCount: transferCount,
  );
}

/// 거래를 날짜별로 묶습니다. 최근 날짜, 늦은 시각이 먼저 옵니다.
List<DailyLedger> groupByDay(Iterable<LedgerEntry> entries) {
  final byDay = <DateTime, List<LedgerEntry>>{};
  for (final entry in entries) {
    final at = entry.occurredAt;
    byDay.putIfAbsent(DateTime(at.year, at.month, at.day), () => []).add(entry);
  }
  final days = byDay.keys.toList()..sort((a, b) => b.compareTo(a));
  return [
    for (final day in days)
      DailyLedger(
        date: day,
        entries: byDay[day]!
          ..sort((a, b) => b.occurredAt.compareTo(a.occurredAt)),
        totals: totalsOf(byDay[day]!),
      ),
  ];
}

/// 카테고리별 지출 몫을 금액이 큰 순서로 냅니다. 수입·이체는 세지 않습니다.
List<CategoryShare> categoryShares(Iterable<LedgerEntry> entries) {
  final amounts = <LedgerCategory, int>{};
  for (final entry in entries) {
    if (entry.type == EntryType.expense) {
      final category = entry.category ?? LedgerCategory.etc;
      amounts[category] = (amounts[category] ?? 0) + entry.amount;
    }
  }
  final total = amounts.values.fold(0, (sum, amount) => sum + amount);
  return [
    for (final item in amounts.entries)
      CategoryShare(
        category: item.key,
        amount: item.value,
        ratio: total == 0 ? 0 : item.value / total,
      ),
  ]..sort((a, b) => b.amount.compareTo(a.amount));
}

/// [category]의 몫에 드는 거래인지 가립니다. 카테고리가 없는 지출은 [categoryShares]처럼
/// 기타로 봅니다.
bool isInCategoryShare(LedgerEntry entry, LedgerCategory category) =>
    entry.type == EntryType.expense &&
    (entry.category ?? LedgerCategory.etc) == category;

/// [assetId] 자산으로 결제한 지출인지 가립니다. 이체로 빠져나간 돈은 지출이 아닙니다.
bool isInAssetShare(LedgerEntry entry, String assetId) =>
    entry.type == EntryType.expense && entry.assetId == assetId;

/// [projectId] 프로젝트에 묶인 지출인지 가립니다.
bool isInProjectShare(LedgerEntry entry, String projectId) =>
    entry.type == EntryType.expense && entry.projectId == projectId;

/// 결제 수단별 지출 몫을 금액이 큰 순서로 냅니다. 수입·이체는 세지 않습니다.
///
/// [assets]에 없는 자산(완전히 지운 자산)의 지출은 몫으로 보여 줄 수 없으므로 비율의
/// 합계에서도 빼, 보이는 몫의 비율 합이 1이 되게 합니다.
List<AssetShare> assetShares(
  Iterable<LedgerEntry> entries,
  List<AssetAccount> assets,
) {
  final known = {for (final asset in assets) asset.id};
  final amounts = <String, int>{};
  for (final entry in entries) {
    if (entry.type == EntryType.expense && known.contains(entry.assetId)) {
      amounts[entry.assetId] = (amounts[entry.assetId] ?? 0) + entry.amount;
    }
  }
  final total = amounts.values.fold(0, (sum, amount) => sum + amount);
  return [
    for (final asset in assets)
      if (amounts.containsKey(asset.id))
        AssetShare(
          asset: asset,
          amount: amounts[asset.id]!,
          ratio: total == 0 ? 0 : amounts[asset.id]! / total,
        ),
  ]..sort((a, b) => b.amount.compareTo(a.amount));
}

/// [assetId] 자산으로 결제한 지출의 합입니다. 이체로 빠져나간 돈은 세지 않습니다.
int assetSpent(Iterable<LedgerEntry> entries, String assetId) =>
    totalsOf(entries.where((entry) => isInAssetShare(entry, assetId))).expense;

/// [assetId] 자산을 쓴 거래가 있는지 여부. 받는 쪽으로 쓴 이체도 셉니다.
bool assetInUse(Iterable<LedgerEntry> entries, String assetId) => entries.any(
  (entry) => entry.assetId == assetId || entry.toAssetId == assetId,
);

/// 자산의 종류를 [kind]로 바꿀 수 있는지 여부. 거래가 있으면 잔액이 움직이는 방향이 같은
/// 종류로만 바꿀 수 있습니다.
///
/// 순자산 자산은 지출하면 잔액이 줄고 카드·간편결제는 결제 예정 금액이 늘어 방향이
/// 반대입니다. 거래가 있는 자산을 둘 사이로 옮기면 그 거래를 고치거나 지울 때 반대로
/// 되돌려 잔액이 어긋납니다.
bool canChangeKind(
  Iterable<LedgerEntry> entries,
  AssetAccount asset,
  AssetKind kind,
) =>
    asset.kind.countsTowardNetWorth == kind.countsTowardNetWorth ||
    !assetInUse(entries, asset.id);

/// 프로젝트에 묶인 지출의 합입니다. 기간과 상관없이 전체를 셉니다.
int projectSpent(Iterable<LedgerEntry> entries, String projectId) => totalsOf(
  entries.where((entry) => isInProjectShare(entry, projectId)),
).expense;

/// 지출이 있는 프로젝트와 그 지출의 합을 [projects]의 순서대로 냅니다.
Map<Project, int> projectExpenses(
  Iterable<LedgerEntry> entries,
  List<Project> projects,
) => {
  for (final project in projects)
    if (projectSpent(entries, project.id) case final spent when spent > 0)
      project: spent,
};

/// 프로젝트의 남은 예산을 남은 날 수(오늘과 마지막 날 포함)로 나눈 하루 권장 금액입니다.
///
/// 시작 전이면 기간 전체 날 수로 나눕니다. 이미 끝났거나 남은 예산이 없으면 0입니다.
int projectDailyAllowance(Project project, int spent, DateTime today) {
  final remaining = project.budget - spent;
  final from = today.isAfter(project.startDate) ? today : project.startDate;
  final days = daysBetween(from, project.endDate) + 1;
  return remaining <= 0 || days <= 0 ? 0 : remaining ~/ days;
}

/// [from]의 다음 달 같은 날입니다. 그 달에 [day]일이 없으면 말일로 당깁니다.
DateTime nextMonthlyDate(DateTime from, int day) {
  final lastDay = DateTime(from.year, from.month + 2, 0).day;
  return DateTime(
    from.year,
    from.month + 1,
    day > lastDay ? lastDay : day,
    from.hour,
    from.minute,
  );
}

/// [from]에서 [interval]만큼 지난 다음 반복 날짜입니다. 매일은 다음 날, 매주는 다음 주
/// 같은 요일, 매달은 [day]일로 [nextMonthlyDate]를 따릅니다. 시각은 그대로 둡니다.
DateTime nextRecurringDate(
  DateTime from,
  RecurrenceInterval interval,
  int day,
) => switch (interval) {
  RecurrenceInterval.daily => DateTime(
    from.year,
    from.month,
    from.day + 1,
    from.hour,
    from.minute,
  ),
  RecurrenceInterval.weekly => DateTime(
    from.year,
    from.month,
    from.day + 7,
    from.hour,
    from.minute,
  ),
  RecurrenceInterval.monthly => nextMonthlyDate(from, day),
};

DateTime _nextOf(LedgerEntry entry) => nextRecurringDate(
  entry.occurredAt,
  entry.recurrenceInterval,
  entry.recurringDay ?? entry.occurredAt.day,
);

/// 반복으로 만든 거래 id 의 꼬리. 매달은 `-r202603`, 매일·매주는 `-r20260318` 입니다.
final _occurrenceSuffix = RegExp(r'-r\d{6}(\d{2})?$');

/// 반복 거래 [id]가 속한 시리즈의 id. 처음 거래의 id 이며, 반복으로 만든 거래는 꼬리를 뗍니다.
String recurringSeriesId(String id) => id.replaceFirst(_occurrenceSuffix, '');

String _occurrenceId(String seriesId, LedgerEntry entry, DateTime at) {
  String two(int value) => value.toString().padLeft(2, '0');
  final month = '${at.year}${two(at.month)}';
  return switch (entry.recurrenceInterval) {
    RecurrenceInterval.monthly => '$seriesId-r$month',
    _ => '$seriesId-r$month${two(at.day)}',
  };
}

/// [entry]가 시리즈의 몇 번째 회차인지 냅니다. 처음 거래가 1입니다.
///
/// 이 회차만 지운 회차([skipped])도 셉니다. 12회짜리 적금에서 한 달을 지워도 끝나는 달이
/// 밀리지 않습니다.
int occurrenceNumber(
  Iterable<LedgerEntry> entries,
  LedgerEntry entry, {
  Set<String> skipped = const {},
}) {
  final series = recurringSeriesId(entry.id);
  // 회차 id 의 꼬리는 날짜라, 같은 시리즈 안에서는 id 순서가 곧 회차 순서입니다.
  return 1 +
      {
        for (final other in entries) other.id,
        ...skipped,
      }.where((id) {
        return recurringSeriesId(id) == series && id.compareTo(entry.id) < 0;
      }).length;
}

/// [source] 다음에 올 회차를 반복이 끝날 때까지 차례로 냅니다. [skipped]에 든 회차는 빼되
/// 횟수에는 셉니다. 끝이 없는 반복이면 끝없이 이어지므로 받는 쪽에서 멈춥니다.
Iterable<LedgerEntry> _occurrencesAfter(
  LedgerEntry source,
  Iterable<LedgerEntry> entries,
  Set<String> skipped,
) sync* {
  final series = recurringSeriesId(source.id);
  final count = source.recurrenceCount;
  final endDate = source.recurrenceEndDate;
  var number = count == null
      ? 0
      : occurrenceNumber(entries, source, skipped: skipped);
  var current = source;
  while (count == null || number < count) {
    final next = _nextOf(current);
    if (endDate != null &&
        DateTime(next.year, next.month, next.day).isAfter(endDate)) {
      return;
    }
    number++;
    current = current.asNextOccurrence(
      id: _occurrenceId(series, current, next),
      occurredAt: next,
    );
    if (!skipped.contains(current.id)) {
      yield current;
    }
  }
}

/// [source] 다음에 등록될 회차. 반복이 끝나 더 등록하지 않으면 null입니다.
LedgerEntry? nextOccurrence(
  Iterable<LedgerEntry> entries,
  LedgerEntry source, {
  Set<String> skipped = const {},
}) => _occurrencesAfter(source, entries, skipped).firstOrNull;

/// [source] 뒤로 마지막에 등록될 회차. 끝이 없거나 더 등록하지 않으면 null입니다.
LedgerEntry? lastOccurrence(
  Iterable<LedgerEntry> entries,
  LedgerEntry source, {
  Set<String> skipped = const {},
}) => source.recurrenceCount == null && source.recurrenceEndDate == null
    ? null
    : _occurrencesAfter(source, entries, skipped).lastOrNull;

/// 반복으로 지금까지 등록됐어야 할 거래를 만듭니다.
///
/// 돌려주는 목록에는 새로 만든 거래와, 다음 거래를 만들었다고 표시한 원래 거래가 함께
/// 들어 있습니다. 앱을 오래 열지 않아 여러 번을 건너뛰었으면 그 사이를 모두 만듭니다.
/// 정한 횟수나 종료일을 넘는 회차는 만들지 않습니다.
/// [skipped]에 든 회차는 만들지 않고 건너뛰며, 건너뛴 회차가 마지막이면 앞의 거래가 다음
/// 거래를 만들 차례로 남습니다. 만들 것이 없으면 빈 목록입니다.
List<LedgerEntry> dueRecurringEntries(
  Iterable<LedgerEntry> entries,
  DateTime now, {
  Set<String> skipped = const {},
}) {
  final changed = <LedgerEntry>[];
  for (final source in entries) {
    if (!source.isRecurring || source.recurrenceHandled) {
      continue;
    }
    final created = _occurrencesAfter(
      source,
      entries,
      skipped,
    ).takeWhile((next) => !next.occurredAt.isAfter(now)).toList();
    if (created.isEmpty) {
      continue;
    }
    changed
      ..add(source.asRecurrenceHandled())
      ..addAll([
        for (final entry in created.take(created.length - 1))
          entry.asRecurrenceHandled(),
      ])
      ..add(created.last);
  }
  return changed;
}

/// [entry]와 같은 반복 시리즈의 거래. [entry]도 들어 있습니다.
List<LedgerEntry> seriesEntries(
  Iterable<LedgerEntry> entries,
  LedgerEntry entry,
) {
  final series = recurringSeriesId(entry.id);
  return [
    for (final other in entries)
      if (recurringSeriesId(other.id) == series) other,
  ];
}

/// [entry]의 시리즈에서 다음 거래를 만들 차례인 회차. 멈춘 반복이면 null입니다.
LedgerEntry? pendingOccurrence(
  Iterable<LedgerEntry> entries,
  LedgerEntry entry,
) => seriesEntries(
  entries,
  entry,
).where((other) => other.isRecurring && !other.recurrenceHandled).firstOrNull;

/// [entry]를 [choice]로 지울 때 함께 지워지는 거래. [entry]도 들어 있습니다.
List<LedgerEntry> entriesToDelete(
  Iterable<LedgerEntry> entries,
  LedgerEntry entry,
  EntryDeleteChoice choice,
) => [
  for (final other in seriesEntries(entries, entry))
    if (other.id == entry.id ||
        switch (choice) {
          EntryDeleteChoice.onlyThis => false,
          EntryDeleteChoice.thisAndFollowing => !other.occurredAt.isBefore(
            entry.occurredAt,
          ),
          EntryDeleteChoice.wholeSeries => true,
        })
      other,
];

/// [entry]만 지워도 반복이 이어지는지 여부. 다음 거래를 이미 만들었거나, 차례를 넘겨받을
/// 앞선 회차가 있을 때입니다.
bool keepsRecurringWithout(Iterable<LedgerEntry> entries, LedgerEntry entry) =>
    entry.isRecurring &&
    (entry.recurrenceHandled || previousOccurrence(entries, entry) != null);

/// 같은 반복 시리즈에서 [entry]보다 앞선 회차 가운데 가장 늦은 것. 없으면 null입니다.
///
/// 다음 거래를 만들 차례인 회차를 지우면서 반복을 이어 갈 때, 이 회차가 대신 차례를
/// 넘겨받습니다.
LedgerEntry? previousOccurrence(
  Iterable<LedgerEntry> entries,
  LedgerEntry entry,
) {
  final series = recurringSeriesId(entry.id);
  LedgerEntry? previous;
  for (final other in entries) {
    if (other.id != entry.id &&
        other.isRecurring &&
        recurringSeriesId(other.id) == series &&
        other.occurredAt.isBefore(entry.occurredAt) &&
        (previous == null || other.occurredAt.isAfter(previous.occurredAt))) {
      previous = other;
    }
  }
  return previous;
}

/// 이번 달에 아직 등록되지 않은 매주·매달 반복 거래를 날짜 순서로 냅니다.
///
/// 저장하지 않고 [now] 이후 이번 달 안에 올 거래를 미리 만들어 냅니다. 매주 반복은 남은
/// 주마다 한 건씩 들어갑니다. 매일 반복은 건수만 늘리므로 넣지 않습니다. id 는 원래
/// 거래의 id 를 그대로 둡니다. [skipped]에 든 회차와 반복이 끝난 뒤의 회차는 넣지 않습니다.
/// 날짜가 지나 이미 등록된 거래는 [dueRecurringEntries]가 만들었으므로 넣지 않습니다.
List<LedgerEntry> upcomingRecurringEntries(
  Iterable<LedgerEntry> entries,
  DateTime now, {
  Set<String> skipped = const {},
}) {
  final nextMonth = DateTime(now.year, now.month + 1);
  final upcoming = <LedgerEntry>[];
  for (final source in entries) {
    if (!source.isRecurring ||
        source.recurrenceHandled ||
        source.recurrenceInterval == RecurrenceInterval.daily) {
      continue;
    }
    upcoming.addAll([
      for (final next in _occurrencesAfter(
        source,
        entries,
        skipped,
      ).takeWhile((next) => next.occurredAt.isBefore(nextMonth)))
        if (next.occurredAt.isAfter(now))
          next.asNextOccurrence(id: source.id, occurredAt: next.occurredAt),
    ]);
  }
  return upcoming..sort((a, b) => a.occurredAt.compareTo(b.occurredAt));
}

/// 순자산. 카드·간편결제의 결제 예정 금액은 더하지 않습니다.
int netWorth(Iterable<AssetAccount> assets) => assetTotal(
  assets.where((asset) => asset.kind.countsTowardNetWorth),
);

/// 자산 잔액의 합
int assetTotal(Iterable<AssetAccount> assets) =>
    assets.fold(0, (sum, asset) => sum + asset.balance);

/// 보이는 자산([visible]) 가운데 [from]번째를 [to]번째 자리로 옮긴 전체 목록을 냅니다.
///
/// 종류 탭으로 걸러 본 목록에서 옮겨도, 가려져 있던 자산은 제자리에 둡니다.
List<AssetAccount> moveAsset(
  List<AssetAccount> assets,
  bool Function(AssetAccount asset) visible,
  int from,
  int to,
) {
  final shown = assets.where(visible).toList();
  shown.insert(to, shown.removeAt(from));
  final next = shown.iterator;
  return [
    for (final asset in assets)
      if (visible(asset)) (next..moveNext()).current else asset,
  ];
}

/// [month]의 하루 평균 지출입니다.
///
/// 지난 달은 그 달의 날 수로, [today]가 속한 이번 달은 오늘까지 지난 날 수(오늘 포함)로
/// 나눕니다.
int dailyAverage(int expense, DateTime month, DateTime today) {
  final current = month.year == today.year && month.month == today.month;
  return expense ~/
      (current ? today.day : DateTime(month.year, month.month + 1, 0).day);
}

/// 시각을 뗀 [from]에서 [to]까지의 날 수. [to]가 앞서면 음수입니다.
///
/// 서머타임으로 하루가 23시간인 날에도 하루로 세도록 UTC 날짜로 뺍니다.
int daysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

/// [before]에서 [after]로 바뀐 비율. [before]가 0이면 견줄 수 없어 null입니다.
double? changeRate(int before, int after) =>
    before == 0 ? null : (after - before) / before;

/// 예산에서 쓴 비율 (0 이상). 예산이 없으면 0입니다.
double budgetUsage(int expense, int budget) =>
    budget <= 0 ? 0 : expense / budget;

/// 거래 한 건을 반영한 자산 목록을 냅니다.
///
/// 지출은 결제 자산에서 빠지고(카드·간편결제는 결제 예정 금액이 늘고), 수입은 더해지며,
/// 이체는 보내는 자산에서 빠져 받는 자산에 더해집니다.
List<AssetAccount> applyEntry(List<AssetAccount> assets, LedgerEntry entry) =>
    _shiftBalances(assets, entry, 1);

/// [applyEntry]로 반영했던 거래를 자산에서 되돌립니다. 거래를 고치거나 지울 때 씁니다.
List<AssetAccount> revertEntry(List<AssetAccount> assets, LedgerEntry entry) =>
    _shiftBalances(assets, entry, -1);

List<AssetAccount> _shiftBalances(
  List<AssetAccount> assets,
  LedgerEntry entry,
  int direction,
) {
  int delta(AssetAccount asset) {
    final outflow = asset.kind.countsTowardNetWorth
        ? -entry.amount
        : entry.amount;
    if (asset.id == entry.assetId) {
      return switch (entry.type) {
        EntryType.expense || EntryType.transfer => outflow,
        EntryType.income => -outflow,
      };
    }
    if (entry.type == EntryType.transfer && asset.id == entry.toAssetId) {
      return -outflow;
    }
    return 0;
  }

  return [
    for (final asset in assets)
      asset.withBalance(asset.balance + delta(asset) * direction),
  ];
}

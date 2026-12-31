import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show DateUtils;
import 'package:money_diary/shared/models/asset_account.dart';
import 'package:money_diary/shared/models/asset_category.dart';
import 'package:money_diary/shared/models/ledger_boxes.dart';
import 'package:money_diary/shared/models/ledger_category.dart';
import 'package:money_diary/shared/models/ledger_entry.dart';
import 'package:money_diary/shared/models/merged_ledger.dart';
import 'package:money_diary/shared/models/project.dart';
import 'package:money_diary/shared/util/ledger_calculator.dart';

/// 이 폰과 백업의 가계부를 줄마다 견줘 하나로 합칩니다.
///
/// - 한쪽에만 있으면 남깁니다. 다른 쪽에서 나중에 지웠으면 지웁니다.
/// - 양쪽이 다르면 나중에 고친 쪽을 남깁니다.
/// - 이름과 종류가 같은 자산·카테고리는 따로 만들었어도 하나로 봅니다.
/// - 자산 잔액은 거래를 뺀 시작 금액에 합친 거래를 다시 반영해 구합니다.
///
/// 어느 쪽이 최신인지 모르거나 같은 거래를 양쪽에 따로 적었으면 충돌로 세고,
/// [preferServer]가 가리키는 쪽을 남깁니다.
MergedLedger mergeLedgers(
  Map<String, Map<String, Object?>> phone,
  Map<String, Map<String, Object?>> server, {
  bool preferServer = true,
}) {
  final theirs = _normalized(server);
  final phoneRows = _normalized(phone);
  final mine = _renamed(
    phoneRows,
    assets: _sameNameIds(phoneRows, theirs, LedgerBoxes.assets, 'kind'),
    categories: _sameNameIds(
      phoneRows,
      theirs,
      LedgerBoxes.categories,
      'type',
    ),
    assetCategories: _sameNameIds(
      phoneRows,
      theirs,
      LedgerBoxes.assetCategories,
      'kind',
    ),
  );
  final myOpenings = _openings(mine);
  final theirOpenings = _openings(theirs);
  final duplicates = _sameLookingIds(mine, theirs);
  for (final MapEntry(key: my, value: their) in duplicates.entries) {
    // 남기지 않을 쪽을 지운 것으로 적어, 다시 합쳐도 돌아오지 않게 합니다.
    final (boxes, id) = preferServer ? (mine, my) : (theirs, their);
    final key = LedgerBoxes.changeKey(LedgerBoxes.entries, id);
    final at = _changedAt(boxes, key);
    boxes[LedgerBoxes.entries]!.remove(id);
    boxes[LedgerBoxes.changes]![key] = {'at': at, 'deleted': true};
  }
  final openings = <String, int>{};
  final merged = <String, Map<String, Object?>>{};
  var conflicts = duplicates.length;

  for (final box in LedgerBoxes.rows) {
    final rows = merged[box] = {};
    for (final id in {...mine[box]!.keys, ...theirs[box]!.keys}) {
      final my = mine[box]![id] as _Row?;
      final their = theirs[box]![id] as _Row?;
      final key = LedgerBoxes.changeKey(box, id);
      final myAt = _changedAt(mine, key);
      final theirAt = _changedAt(theirs, key);
      final bool useMine;
      if (my == null || their == null) {
        useMine = my != null;
        final other = useMine ? theirs : mine;
        if (_isDeleted(other, key) &&
            _changedAt(other, key) >= (useMine ? myAt : theirAt)) {
          continue;
        }
      } else if (myAt != theirAt) {
        useMine = myAt > theirAt;
      } else {
        final same =
            mapEquals(_content(my), _content(their)) &&
            myOpenings[id] == theirOpenings[id];
        if (!same) {
          conflicts++;
        }
        useMine = !same && !preferServer;
      }
      rows[id] = {...(useMine ? my! : their!)};
      if (box == LedgerBoxes.assets) {
        openings[id] = (useMine ? myOpenings : theirOpenings)[id]!;
      }
    }
  }

  final changes = merged[LedgerBoxes.changes] = _mergedChanges(mine, theirs);
  final settings = merged[LedgerBoxes.settings] = {};
  final mySettings = mine[LedgerBoxes.settings]!;
  final theirSettings = theirs[LedgerBoxes.settings]!;
  for (final name in {...mySettings.keys, ...theirSettings.keys}) {
    final my = mySettings[name];
    final their = theirSettings[name];
    final key = LedgerBoxes.changeKey(LedgerBoxes.settings, name);
    final difference = _changedAt(mine, key) - _changedAt(theirs, key);
    if (my == null || their == null) {
      settings[name] = my ?? their;
    } else if (difference != 0) {
      settings[name] = difference > 0 ? my : their;
    } else if (name == LedgerSettings.monthlyBudget &&
        my != their &&
        my != 0 &&
        their != 0) {
      conflicts++;
      settings[name] = preferServer ? their : my;
    } else {
      settings[name] = their == 0 ? my : their;
    }
  }
  final skipped = {..._skipped(mine), ..._skipped(theirs)};
  settings[LedgerSettings.skippedOccurrences] = skipped.toList();
  settings[LedgerSettings.initialized] = true;

  _repairRecurrence(merged, mine, theirs, skipped);
  final projects = merged[LedgerBoxes.projects]!;
  for (final row in merged[LedgerBoxes.entries]!.values.cast<_Row>()) {
    if (!projects.containsKey(row['projectId'])) {
      row['projectId'] = null;
    }
    // 한쪽에서 지운 자산을 다른 쪽 거래가 쓰면, 거래가 자산을 잃지 않게 숨긴 채로 되살립니다.
    for (final id in [row['assetId'], row['toAssetId']].whereType<String>()) {
      final source = mine[LedgerBoxes.assets]![id] == null ? theirs : mine;
      final asset = source[LedgerBoxes.assets]![id] as _Row?;
      if (merged[LedgerBoxes.assets]!.containsKey(id) || asset == null) {
        continue;
      }
      merged[LedgerBoxes.assets]![id] = {...asset, 'isHidden': true};
      openings[id] = (source == mine ? myOpenings : theirOpenings)[id]!;
      final key = LedgerBoxes.changeKey(LedgerBoxes.assets, id);
      changes[key] = {'at': _changedAt(merged, key), 'deleted': false};
    }
  }

  var assets = [
    for (final row in merged[LedgerBoxes.assets]!.values)
      AssetAccount.fromJson(row! as _Row).withBalance(
        openings[(row as _Row)['id']]!,
      ),
  ];
  for (final entry in _entriesOf(merged)) {
    assets = applyEntry(assets, entry);
  }
  merged[LedgerBoxes.assets] = {
    for (final asset in assets) asset.id: asset.toJson(),
  };
  return MergedLedger(boxes: merged, conflicts: conflicts);
}

typedef _Row = Map<String, dynamic>;

/// 서버는 빈 값을 저장하지 않으므로, 모델을 거쳐 양쪽 줄의 모양을 맞춥니다.
Map<String, Map<String, Object?>> _normalized(
  Map<String, Map<String, Object?>> boxes,
) {
  Map<String, Object?> rows(String box, _Row Function(_Row) reshape) => {
    for (final MapEntry(:key, :value) in (boxes[box] ?? const {}).entries)
      key: reshape(_Row.from(value! as Map)),
  };
  return {
    LedgerBoxes.entries: rows(
      LedgerBoxes.entries,
      (row) => LedgerEntry.fromJson(row).toJson(),
    ),
    LedgerBoxes.assets: rows(
      LedgerBoxes.assets,
      (row) => AssetAccount.fromJson(row).toJson(),
    ),
    LedgerBoxes.projects: rows(
      LedgerBoxes.projects,
      (row) => Project.fromJson(row).toJson(),
    ),
    LedgerBoxes.categories: rows(
      LedgerBoxes.categories,
      (row) => LedgerCategory.fromJson(row).toJson(),
    ),
    LedgerBoxes.assetCategories: rows(
      LedgerBoxes.assetCategories,
      (row) => AssetCategory.fromJson(row).toJson(),
    ),
    LedgerBoxes.changes: rows(LedgerBoxes.changes, (row) => row),
    LedgerBoxes.settings: {...?boxes[LedgerBoxes.settings]},
  };
}

/// 한쪽에만 있는 줄 가운데 이름과 [group] 값이 같은 것을 이 폰의 id → 백업의 id 로 짝짓습니다.
Map<String, String> _sameNameIds(
  Map<String, Map<String, Object?>> phone,
  Map<String, Map<String, Object?>> server,
  String box,
  String group,
) {
  final candidates = [
    for (final MapEntry(:key, :value) in server[box]!.entries)
      if (!phone[box]!.containsKey(key) &&
          !_isDeleted(phone, LedgerBoxes.changeKey(box, key)) &&
          (value! as _Row)['isHidden'] != true)
        value as _Row,
  ];
  final ids = <String, String>{};
  for (final MapEntry(:key, :value) in phone[box]!.entries) {
    final row = value! as _Row;
    if (server[box]!.containsKey(key) ||
        _isDeleted(server, LedgerBoxes.changeKey(box, key)) ||
        row['isHidden'] == true) {
      continue;
    }
    final index = candidates.indexWhere(
      (other) => other['name'] == row['name'] && other[group] == row[group],
    );
    if (index >= 0) {
      ids[key] = candidates.removeAt(index)['id'] as String;
    }
  }
  return ids;
}

/// 날짜·종류·금액·이름·자산이 모두 같은데 양쪽에 따로 적은 거래를 이 폰의 id → 백업의 id 로
/// 짝짓습니다.
///
/// 하루에 똑같은 거래를 두 번 했을 수도 있으므로 한 건은 한 건하고만 짝짓습니다. 양쪽에
/// 두 건씩 있으면 두 건이 남습니다.
Map<String, String> _sameLookingIds(
  Map<String, Map<String, Object?>> phone,
  Map<String, Map<String, Object?>> server,
) {
  List<LedgerEntry> only(
    Map<String, Map<String, Object?>> boxes,
    Map<String, Map<String, Object?>> other,
  ) => [
    for (final entry in _entriesOf(boxes))
      if (!other[LedgerBoxes.entries]!.containsKey(entry.id) &&
          !_isDeleted(
            other,
            LedgerBoxes.changeKey(LedgerBoxes.entries, entry.id),
          ) &&
          !entry.isRecurring)
        entry,
  ];
  bool looksSame(LedgerEntry a, LedgerEntry b) =>
      a.type == b.type &&
      a.amount == b.amount &&
      a.title.trim() == b.title.trim() &&
      a.assetId == b.assetId &&
      a.toAssetId == b.toAssetId &&
      DateUtils.isSameDay(a.occurredAt, b.occurredAt);
  final candidates = only(server, phone);
  final ids = <String, String>{};
  for (final entry in only(phone, server)) {
    final index = candidates.indexWhere((other) => looksSame(entry, other));
    if (index >= 0) {
      ids[entry.id] = candidates.removeAt(index).id;
    }
  }
  return ids;
}

/// 자산·카테고리의 id를 바꾸고, 그것을 가리키던 거래·순서·변경 기록도 함께 옮깁니다.
Map<String, Map<String, Object?>> _renamed(
  Map<String, Map<String, Object?>> boxes, {
  required Map<String, String> assets,
  required Map<String, String> categories,
  required Map<String, String> assetCategories,
}) {
  Map<String, Object?> rename(
    String box, {
    Map<String, String> ids = const {},
    Map<String, Map<String, String>> references = const {},
  }) => {
    for (final MapEntry(:key, :value) in boxes[box]!.entries)
      ids[key] ?? key: {
        ...value! as _Row,
        'id': ids[key] ?? key,
        for (final MapEntry(key: field, value: to) in references.entries)
          field: to[(value as _Row)[field]] ?? value[field],
      },
  };
  final settings = boxes[LedgerBoxes.settings]!;
  final order = settings[LedgerSettings.assetOrder] as List<dynamic>?;
  final changeKeys = {
    for (final (box, ids) in [
      (LedgerBoxes.assets, assets),
      (LedgerBoxes.categories, categories),
      (LedgerBoxes.assetCategories, assetCategories),
    ])
      for (final MapEntry(:key, :value) in ids.entries)
        LedgerBoxes.changeKey(box, key): LedgerBoxes.changeKey(box, value),
  };
  return {
    ...boxes,
    LedgerBoxes.entries: rename(
      LedgerBoxes.entries,
      references: {
        'assetId': assets,
        'toAssetId': assets,
        'category': categories,
      },
    ),
    LedgerBoxes.assets: rename(
      LedgerBoxes.assets,
      ids: assets,
      references: {'categoryId': assetCategories},
    ),
    LedgerBoxes.categories: rename(LedgerBoxes.categories, ids: categories),
    LedgerBoxes.assetCategories: rename(
      LedgerBoxes.assetCategories,
      ids: assetCategories,
    ),
    LedgerBoxes.changes: {
      for (final MapEntry(:key, :value) in boxes[LedgerBoxes.changes]!.entries)
        changeKeys[key] ?? key: value,
    },
    LedgerBoxes.settings: {
      ...settings,
      if (order != null)
        LedgerSettings.assetOrder: [for (final id in order) assets[id] ?? id],
    },
  };
}

/// 자산마다 거래를 반영하기 전의 시작 금액을 구합니다.
Map<String, int> _openings(Map<String, Map<String, Object?>> boxes) {
  var assets = [
    for (final row in boxes[LedgerBoxes.assets]!.values)
      AssetAccount.fromJson(row! as _Row),
  ];
  for (final entry in _entriesOf(boxes)) {
    assets = revertEntry(assets, entry);
  }
  return {for (final asset in assets) asset.id: asset.balance};
}

List<LedgerEntry> _entriesOf(Map<String, Map<String, Object?>> boxes) => [
  for (final row in boxes[LedgerBoxes.entries]!.values)
    LedgerEntry.fromJson(row! as _Row),
];

/// 줄에서 거래를 따라 저절로 바뀌는 값을 뺀 내용
_Row _content(_Row row) => {...row}
  ..remove('balance')
  ..remove('recurrenceHandled');

int _changedAt(Map<String, Map<String, Object?>> boxes, String key) =>
    (boxes[LedgerBoxes.changes]![key] as Map?)?['at'] as int? ?? 0;

bool _isDeleted(Map<String, Map<String, Object?>> boxes, String key) =>
    (boxes[LedgerBoxes.changes]![key] as Map?)?['deleted'] == true;

Set<String> _skipped(Map<String, Map<String, Object?>> boxes) => {
  ...?(boxes[LedgerBoxes.settings]![LedgerSettings.skippedOccurrences]
          as List<dynamic>?)
      ?.cast<String>(),
};

/// 변경 기록은 나중 것을 남깁니다. 같은 때면 지운 기록을 남깁니다.
Map<String, Object?> _mergedChanges(
  Map<String, Map<String, Object?>> mine,
  Map<String, Map<String, Object?>> theirs,
) {
  final merged = {...theirs[LedgerBoxes.changes]!};
  for (final MapEntry(:key, :value) in mine[LedgerBoxes.changes]!.entries) {
    final difference = _changedAt(mine, key) - _changedAt(theirs, key);
    if (difference > 0 || (difference == 0 && _isDeleted(mine, key))) {
      merged[key] = value;
    }
  }
  return merged;
}

/// 합친 거래에 맞춰 반복이 다음 거래를 만들 차례를 다시 정합니다.
///
/// 한쪽에서만 반복이 이어졌거나 멈췄을 때, 같은 회차를 두 번 만들거나 멈춘 반복이 되살아나지
/// 않게 합니다.
void _repairRecurrence(
  Map<String, Map<String, Object?>> merged,
  Map<String, Map<String, Object?>> mine,
  Map<String, Map<String, Object?>> theirs,
  Set<String> skipped,
) {
  final rows = merged[LedgerBoxes.entries]!;
  final prefix = LedgerBoxes.changeKey(LedgerBoxes.entries, '');
  final deleted = [
    for (final key in merged[LedgerBoxes.changes]!.keys)
      if (key.startsWith(prefix) && _isDeleted(merged, key))
        key.substring(prefix.length),
  ];
  final stoppedSeries = <String>{};
  for (final (side, other) in [(mine, theirs), (theirs, mine)]) {
    for (final MapEntry(key: series, value: lastDeleted) in _endedByDelete(
      side,
      skipped,
    ).entries) {
      // 다른 쪽에서 나중에 고쳐 되살린 회차면 끝낸 것으로 보지 않습니다.
      if (rows.containsKey(lastDeleted)) {
        continue;
      }
      stoppedSeries.add(series);
      final key = LedgerBoxes.changeKey(LedgerBoxes.entries, lastDeleted);
      final endedAt = _changedAt(side, key);
      // 끝낸 줄 모르고 다른 쪽이 저절로 이어서 등록한 회차도 함께 지웁니다. 끝낸 뒤에
      // 사용자가 직접 고친 회차는 남깁니다.
      rows.removeWhere(
        (id, _) =>
            recurringSeriesId(id) == series &&
            id.compareTo(lastDeleted) > 0 &&
            !side[LedgerBoxes.entries]!.containsKey(id) &&
            _changedAt(other, LedgerBoxes.changeKey(LedgerBoxes.entries, id)) <=
                endedAt,
      );
    }
  }
  _shareRecurrenceEnd(merged);
  for (final MapEntry(key: id, :value) in rows.entries) {
    final my = mine[LedgerBoxes.entries]![id] as _Row?;
    final their = theirs[LedgerBoxes.entries]![id] as _Row?;
    if (my == null || their == null) {
      continue;
    }
    final row = value! as _Row;
    final series = recurringSeriesId(id);
    if (row['isRecurring'] == false &&
        (my['isRecurring'] == true || their['isRecurring'] == true)) {
      stoppedSeries.add(series);
    }
    if (my['recurrenceHandled'] != their['recurrenceHandled']) {
      bool isLater(String other) =>
          recurringSeriesId(other) == series && other.compareTo(id) > 0;
      row['recurrenceHandled'] =
          rows.keys.any(isLater) ||
          deleted.any((other) => isLater(other) && !skipped.contains(other));
    }
  }
  for (final MapEntry(key: id, :value) in rows.entries) {
    final row = value! as _Row;
    if (stoppedSeries.contains(recurringSeriesId(id)) &&
        row['recurrenceHandled'] == false) {
      row['isRecurring'] = false;
    }
  }
}

/// 회차를 지워 끝낸 반복을 시리즈 id → 지운 회차 가운데 마지막 id 로 냅니다.
///
/// 이 회차만 지운 것([skipped])은 세지 않습니다. 지운 회차보다 뒤에 남은 회차가 있거나 다음
/// 거래를 만들 차례인 회차가 남아 있으면 끝낸 것이 아닙니다.
Map<String, String> _endedByDelete(
  Map<String, Map<String, Object?>> side,
  Set<String> skipped,
) {
  final prefix = LedgerBoxes.changeKey(LedgerBoxes.entries, '');
  final ended = <String, String>{};
  for (final key in side[LedgerBoxes.changes]!.keys) {
    if (!key.startsWith(prefix) || !_isDeleted(side, key)) {
      continue;
    }
    final id = key.substring(prefix.length);
    final series = recurringSeriesId(id);
    if (!skipped.contains(id) && id.compareTo(ended[series] ?? '') > 0) {
      ended[series] = id;
    }
  }
  for (final entry in _entriesOf(side)) {
    final series = recurringSeriesId(entry.id);
    final last = ended[series];
    if (last != null &&
        (entry.id.compareTo(last) >= 0 ||
            (entry.isRecurring && !entry.recurrenceHandled))) {
      ended.remove(series);
    }
  }
  return ended;
}

/// 시리즈마다 반복이 끝나는 때를 가장 나중에 고친 회차의 것으로 맞춥니다.
///
/// 한쪽에서 끝을 정하는 동안 다른 쪽이 예전 조건으로 다음 회차를 등록했어도, 정한 때에
/// 끝나게 합니다.
void _shareRecurrenceEnd(Map<String, Map<String, Object?>> merged) {
  int changedAt(LedgerEntry entry) => _changedAt(
    merged,
    LedgerBoxes.changeKey(LedgerBoxes.entries, entry.id),
  );
  final latest = <String, LedgerEntry>{};
  final recurring = _entriesOf(merged).where((entry) => entry.isRecurring);
  for (final entry in recurring) {
    final series = recurringSeriesId(entry.id);
    final best = latest[series];
    if (best == null || changedAt(entry) > changedAt(best)) {
      latest[series] = entry;
    }
  }
  final rows = merged[LedgerBoxes.entries]!;
  for (final entry in recurring.toList()) {
    rows[entry.id] = entry
        .withRecurrenceEndOf(latest[recurringSeriesId(entry.id)]!)
        .toJson();
  }
}

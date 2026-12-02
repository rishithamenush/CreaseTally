import 'cricket.dart';
import 'scorebook.dart';
import 'unnamed_opposition.dart';

const recoveryPeriod = Duration(days: 30);
List<RowData> deletedItems(RowData book) => rows(book['trash'] ?? []);
DateTime expiresAt(RowData item) =>
    DateTime.parse(item['deletedAt']).toUtc().add(recoveryPeriod);

RowData _take(
  RowData book,
  String kind,
  List<RowData> list,
  String id, {
  String? parent,
  DateTime? now,
}) {
  final index = list.indexWhere((e) => e['id'] == id);
  require(index >= 0, 'Item is no longer available');
  var position = index;
  final siblings =
      deletedItems(
          book,
        ).where((e) => e['kind'] == kind && e['parent'] == parent).toList()
        ..sort((a, b) => (a['position'] as int).compareTo(b['position']));
  for (final sibling in siblings) {
    if (sibling['position'] <= position) {
      position++;
    }
  }
  final payload = list.removeAt(index);
  final item = <String, dynamic>{
    'id': id,
    'kind': kind,
    'parent': parent,
    'position': position,
    'deletedAt': (now ?? DateTime.now()).toUtc().toIso8601String(),
    'payload': payload,
  };
  rows(book.putIfAbsent('trash', () => <RowData>[])).add(item);
  return item;
}

void deleteMatch(RowData book, String dayId, String id, {DateTime? now}) {
  final day = dayIn(book, dayId);
  _take(
    book,
    'Match',
    rows(day['matches']),
    id,
    parent: dayId,
    now: now,
  )['dayName'] = day['name'];
}

void deleteMatchday(RowData book, String id, {DateTime? now}) {
  _take(book, 'Matchday', rows(book['days']), id, now: now);
}

Iterable<RowData> _allDays(RowData book) sync* {
  yield* rows(book['days']);
  for (final e in deletedItems(book)) {
    if (e['kind'] == 'Matchday') {
      yield e['payload'] as RowData;
    }
  }
}

void deleteRosterPlayer(RowData book, String id, {DateTime? now}) {
  final players = rows(book['players']);
  final p = players.firstWhere((p) => p['id'] == id);
  require(p['deleted'] != true, 'Player is already removed');
  final membership = <String>[];
  for (final d in _allDays(book)) {
    final squad = ids(d['squad']);
    if (!squad.contains(id)) {
      continue;
    }
    membership.add(d['id']);
    if (!rows(d['matches']).any((m) => _lineup(m).contains(id))) {
      squad.remove(id);
    }
  }
  rows(book.putIfAbsent('trash', () => <RowData>[])).add({
    'id': id,
    'kind': 'Player',
    'deletedAt': (now ?? DateTime.now()).toUtc().toIso8601String(),
    'name': p['name'],
    'nickname': p['nickname'],
    'archived': p['archived'],
    'days': membership,
  });
  p['deleted'] = true;
  p['archived'] = true;
}

Iterable<String> _lineup(RowData m) => (m['sides'] as List)
    .expand((s) => ids(s))
    .where((id) => !isUnnamedOpponent(id));

void restoreDeleted(RowData book, String id, {DateTime? now}) {
  final trash = deletedItems(book);
  final item = trash.firstWhere((e) => e['id'] == id);
  require(
    (now ?? DateTime.now()).toUtc().isBefore(expiresAt(item)),
    'Recovery period has ended',
  );
  if (item['kind'] == 'Player') {
    final player = rows(book['players']).firstWhere((p) => p['id'] == id);
    player.remove('deleted');
    player['archived'] = item['archived'];
    for (final d in _allDays(book)) {
      final squad = ids(d['squad']);
      if (ids(item['days']).contains(d['id']) && !squad.contains(id)) {
        squad.add(id);
      }
    }
  } else {
    final payload = item['payload'] as RowData;
    final List<RowData> list;
    if (item['kind'] == 'Match') {
      final day = rows(
        book['days'],
      ).where((d) => d['id'] == item['parent']).firstOrNull;
      require(day != null, 'Restore the matchday first.');
      final squad = ids(day!['squad']);
      for (final p in _lineup(payload)) {
        if (!squad.contains(p)) {
          squad.add(p);
        }
      }
      if (['Live', 'Paused'].contains(payload['state'])) {
        day['closed'] = false;
      }
      list = rows(day['matches']);
    } else {
      list = rows(book['days']);
    }
    final missing = trash
        .where(
          (e) =>
              e['kind'] == item['kind'] &&
              e['parent'] == item['parent'] &&
              e['position'] < item['position'],
        )
        .length;
    list.insert(
      ((item['position'] as int) - missing).clamp(0, list.length),
      payload,
    );
  }
  trash.removeWhere((e) => e['id'] == id);
}

void permanentlyDelete(RowData book, String id) {
  final trash = deletedItems(book);
  final item = trash.where((e) => e['id'] == id).firstOrNull;
  if (item == null) {
    return;
  }
  if (item['kind'] == 'Matchday') {
    trash.removeWhere((e) => e['kind'] == 'Match' && e['parent'] == id);
  }
  if (item['kind'] != 'Player') {
    for (final sibling in trash.where(
      (e) =>
          e['kind'] == item['kind'] &&
          e['parent'] == item['parent'] &&
          e['position'] > item['position'],
    )) {
      sibling['position']--;
    }
  } else {
    rows(book['players']).firstWhere((p) => p['id'] == id).remove('photo');
  }
  trash.removeWhere((e) => e['id'] == id);
  // Retain historical names wherever an active or recoverable scorecard needs them.
  final requiredIds = <String>{
    for (final e in trash)
      if (e['kind'] == 'Player') e['id'] as String,
  };
  for (final day in _allDays(book)) {
    requiredIds.addAll(ids(day['squad']));
  }
  for (final e in trash.where((e) => e['kind'] == 'Match')) {
    requiredIds.addAll(_lineup(e['payload']));
  }
  rows(
    book['players'],
  ).removeWhere((p) => p['deleted'] == true && !requiredIds.contains(p['id']));
}

bool purgeExpired(RowData book, {DateTime? now}) {
  final at = (now ?? DateTime.now()).toUtc();
  final expired = deletedItems(book)
      .where((e) => !at.isBefore(expiresAt(e)))
      .map((e) => e['id'] as String)
      .toList();
  for (final id in expired) {
    permanentlyDelete(book, id);
  }
  return expired.isNotEmpty;
}

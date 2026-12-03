import 'unnamed_opposition.dart';
import 'cricket.dart';

/// Deep copy of JSON-shaped data. Copies the maps and lists directly, which
/// is several times faster than a JSON round trip on a long season.
RowData clone(RowData data) => _copy(data) as RowData;

Object? _copy(Object? v) => switch (v) {
  Map() => <String, dynamic>{
    for (final e in v.entries) e.key as String: _copy(e.value),
  },
  List() => <dynamic>[for (final e in v) _copy(e)],
  String() || num() || bool() || null => v,
  _ => throw FormatException('Unsupported value ${v.runtimeType}'),
};

const maxPlayerPhotoLength = 96 * 1024;

// Older backups have no avatar assignment. Keep slots through renames, archive
// and trash so changes elsewhere in the roster never change a player's face.
int nextAvatarSlot(List<RowData> players) {
  final used = {for (final p in players) p['avatarSlot']};
  var slot = 0;
  while (used.contains(slot)) {
    slot++;
  }
  return slot;
}

void assignPlayerAvatars(List<RowData> players) {
  final used = <int>{};
  final unassigned = <RowData>[];
  for (final player in players) {
    final slot = player['avatarSlot'];
    if (slot is! int || slot < 0 || !used.add(slot)) {
      unassigned.add(player);
    }
  }
  var next = 0;
  for (final player in unassigned) {
    while (used.contains(next)) {
      next++;
    }
    player['avatarSlot'] = next++;
  }
}

void validateBook(RowData data) {
  _validateActive(data);
  if (data['trash'] == null) {
    return;
  }
  final trash = rows(data['trash']);
  if (trash.isEmpty) {
    return;
  }
  final full = clone(data);
  final allDays = rows(full['days']);
  final allPlayers = rows(full['players']);
  final trashedIds = <String>{};
  for (final entry in trash) {
    final id = entry['id'], kind = entry['kind'];
    require(
      id is String &&
          trashedIds.add(id) &&
          ['Matchday', 'Match', 'Player'].contains(kind),
      'Invalid deleted item',
    );
    require(DateTime.parse(entry['deletedAt']).isUtc, 'Invalid deletion date');
    if (kind == 'Player') {
      require(
        allPlayers.any((p) => p['id'] == id && p['deleted'] == true) &&
            entry['archived'] is bool &&
            entry['name'] is String &&
            entry['nickname'] is String,
        'Invalid deleted player',
      );
      ids(entry['days']);
    } else {
      require(
        entry['position'] is int &&
            entry['position'] >= 0 &&
            entry['payload']['id'] == id,
        'Invalid deleted record',
      );
      if (kind == 'Matchday') {
        allDays.add(clone(entry['payload']));
      }
    }
  }
  for (final entry in trash.where((e) => e['kind'] == 'Match')) {
    final d = allDays.firstWhere((d) => d['id'] == entry['parent']);
    final m = entry['payload'] as RowData;
    rows(d['matches']).add(m);
    final squad = ids(d['squad']);
    for (final s in m['sides']) {
      for (final id in ids(s)) {
        if (!isUnnamedOpponent(id) && !squad.contains(id)) {
          squad.add(id);
        }
      }
    }
  }
  _validateActive(full);
}

void _validateActive(RowData data) {
  require(data['club'] is String, 'Missing club');
  final seen = <String>{};
  void unique(dynamic id) {
    require(
      id is String && id.isNotEmpty && seen.add(id),
      'Duplicate or invalid identifier',
    );
  }

  final players = <String>{};
  for (final p in rows(data['players'])) {
    unique(p['id']);
    require(!isUnnamedOpponent(p['id']), 'Invalid roster ID');
    players.add(p['id']);
    require(
      p['name'] is String &&
          p['name'].trim().isNotEmpty &&
          p['nickname'] is String &&
          p['archived'] is bool,
      'Invalid player',
    );
    final photo = p['photo'];
    require(
      photo == null ||
          photo is String &&
              photo.isNotEmpty &&
              photo.length <= maxPlayerPhotoLength,
      'Invalid player photo',
    );
  }
  for (final d in rows(data['days'])) {
    unique(d['id']);
    DateTime.parse(d['date']);
    require(d['name'] is String && d['closed'] is bool, 'Invalid matchday');
    final squad = ids(d['squad']).toSet();
    require(
      players.containsAll(squad) && squad.length == ids(d['squad']).length,
      'Invalid squad',
    );
    for (final m in rows(d['matches'])) {
      unique(m['id']);
      require(
        m['ourSide'] == null ||
            m['ourSide'] is int && [0, 1].contains(m['ourSide']),
        'Invalid team identity',
      );
      require(
        m['overs'] is int &&
            m['overs'] >= 1 &&
            m['overs'] <= 100 &&
            ['Live', 'Paused', 'Confirmed', 'Abandoned'].contains(m['state']),
        'Invalid format',
      );
      require(
        m['stopReason'] == null ||
            m['stopReason'] is String && m['stopReason'].trim().isNotEmpty,
        'Invalid stoppage reason',
      );
      require(
        m['state'] != 'Paused' || m['stopReason'] != null,
        'Missing pause reason',
      );
      final sides = (m['sides'] as List).map(ids).toList();
      require(
        sides.length == 2 &&
            ids(m['names']).length == 2 &&
            sides.every((s) => s.length >= 2) &&
            sides.expand((s) => s).toSet().length ==
                sides.expand((s) => s).length,
        'Invalid lineups',
      );
      if (m['unnamedOpposition'] == true) {
        final ours = m['ourSide'];
        require(ours == 0 || ours == 1, 'Missing our team');
        final opposition = sides[1 - (ours as int)];
        final expected = opponentBatters(m['id'], opposition.length);
        require(
          squad.containsAll(sides[ours]) &&
              expected.indexed.every(
                (entry) => opposition[entry.$1] == entry.$2,
              ),
          'Invalid unnamed opposition',
        );
      } else {
        require(sides.every(squad.containsAll), 'Unknown player in lineup');
      }
      require(m['revisions'] is List, 'Missing revision history');
      final innings = rows(m['innings']);
      require(innings.length <= 2, 'Invalid innings');
      for (final i in innings) {
        for (final e in rows(i['events'])) {
          unique(e['id']);
        }
      }
      final c = cards(m);
      require(c.length < 2 || c.first.finished, 'First innings still open');
      require(
        m['state'] != 'Confirmed' || c.length == 2 && c.last.finished,
        'Result is incomplete',
      );
    }
  }
}

RowData dayIn(RowData b, String id) =>
    rows(b['days']).firstWhere((d) => d['id'] == id);
RowData matchIn(RowData b, String d, String m) =>
    rows(dayIn(b, d)['matches']).firstWhere((g) => g['id'] == m);

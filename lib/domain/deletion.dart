import 'cricket.dart';
import 'scorebook.dart';

void deleteMatch(RowData book, String dayId, String matchId) {
  rows(dayIn(book, dayId)['matches']).removeWhere((m) => m['id'] == matchId);
  pruneDeletedPlayers(book);
}

void deleteMatchday(RowData book, String dayId) {
  rows(book['days']).removeWhere((d) => d['id'] == dayId);
  pruneDeletedPlayers(book);
}

void deleteRosterPlayer(RowData book, String id) {
  final players = rows(book['players']);
  bool hasHistory = false;
  for (final day in rows(book['days'])) {
    final played = rows(
      day['matches'],
    ).any((m) => (m['sides'] as List).any((side) => ids(side).contains(id)));
    if (played) {
      hasHistory = true;
    } else {
      ids(day['squad']).remove(id);
    }
  }
  if (hasHistory) {
    players.firstWhere((p) => p['id'] == id).addAll({
      'deleted': true,
      'archived': true,
    });
  } else {
    players.removeWhere((p) => p['id'] == id);
  }
}

void pruneDeletedPlayers(RowData book) {
  final removed = rows(
    book['players'],
  ).where((p) => p['deleted'] == true).toList();
  for (final p in removed) {
    deleteRosterPlayer(book, p['id']);
  }
}

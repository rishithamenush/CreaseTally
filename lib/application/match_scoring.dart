import '../domain/cricket.dart';
import '../domain/scorebook.dart';
import 'book.dart';

class MatchScoring {
  const MatchScoring(this.book, this.dayId, this.matchId);
  final Book book;
  final String dayId, matchId;
  RowData get match => matchIn(book.data, dayId, matchId);

  Future<void> append(RowData event, int expectedRevision) async {
    if (rows(
      match['innings'],
    ).any((i) => rows(i['events']).any((e) => e['id'] == event['id']))) {
      return;
    }
    require(
      book.revision == expectedRevision,
      'Score changed. Review the latest delivery.',
    );
    await book.change((draft) {
      final m = matchIn(draft, dayId, matchId);
      require(m['state'] == 'Live', 'Match is closed');
      final card = cards(m).last;
      rows(rows(m['innings']).last['events']).add({
        ...event,
        'striker': card.facing,
        'nonStriker': card.other,
        'bowlerBefore': card.bowler,
        'savedAt': DateTime.now().toIso8601String(),
      });
    });
  }
}

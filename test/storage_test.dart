import 'package:creasetally/domain/deletion.dart';
import 'package:creasetally/domain/match_interruption.dart';
import 'package:creasetally/application/book.dart';
import 'package:creasetally/data/sqlite_scorebook_repository.dart';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:creasetally/domain/cricket.dart';
import 'package:creasetally/domain/scorebook.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  test(
    'SQLite reopen keeps the next striker and rejects stale writes and damaged restores',
    () async {
      final dir = await Directory.systemTemp.createTemp('crease-test-');
      final path = '${dir.path}/scorebook.db';
      final factory = databaseFactoryFfiNoIsolate;
      Book create() =>
          Book(SqliteScorebookRepository(factory: factory, path: path));
      final original = create(), stale = create(), reopened = create();
      try {
        await original.open();
        await stale.open();
        await original.change((b) {
          final squad = ['a', 'b', 'c', 'd'];
          b['players'] = [
            for (final id in squad)
              {'id': id, 'name': id, 'nickname': '', 'archived': false},
          ];
          b['days'] = [
            {
              'id': 'day',
              'name': 'Weekend',
              'date': '2026-12-02',
              'closed': false,
              'squad': squad,
              'matches': [
                {
                  'id': 'm',
                  'names': ['Green', 'Gold'],
                  'overs': 7,
                  'sides': [
                    ['a', 'b'],
                    ['c', 'd'],
                  ],
                  'state': 'Live',
                  'revisions': <RowData>[],
                  'innings': [
                    {
                      'facing': 'a',
                      'other': 'b',
                      'bowler': 'c',
                      'events': [delivery(runs: 1)],
                    },
                  ],
                },
              ],
            },
          ];
        });
        await expectLater(
          stale.change((b) => b['club'] = 'Stale'),
          throwsStateError,
        );
        expect(stale.data['club'], 'My club');
        await original.change(
          (b) => stopPlay(matchIn(b, 'day', 'm'), 'Rain', cancel: false),
        );
        await original.repository.close();
        await reopened.open();
        final score = cards(matchIn(reopened.data, 'day', 'm')).single;
        expect([score.total, score.facing, score.balls], [1, 'b', 1]);
        await expectLater(
          reopened.change((b) => b['players'] = []),
          throwsFormatException,
        );
        await reopened.reload();
        expect(reopened.players.length, 4);
        final paused = matchIn(reopened.data, 'day', 'm');
        expect(paused['state'], 'Paused');
        expect(paused['stopReason'], 'Rain');
        await reopened.change((b) => resumePlay(matchIn(b, 'day', 'm')));
        await reopened.change(
          (b) =>
              stopPlay(matchIn(b, 'day', 'm'), 'Unsafe ground', cancel: true),
        );
        await reopened.reload();
        final cancelled = matchIn(reopened.data, 'day', 'm');
        final partial = cards(cancelled).single;
        expect(resultText(cancelled, [partial]), 'No result · Unsafe ground');
        expect(partial.batting['a']!.runs, 1);
        expect(partial.bowling['c']!.runs, 1);
        expect(records(reopened.days, ['a'])['a']!.matches, 0);
        expect(() => resumePlay(cancelled), throwsFormatException);
        expect(records(reopened.days, ['a'], matchday: true)['a']!.runs, 1);
        await reopened.change((b) => deleteMatch(b, 'day', 'm'));
        await reopened.change((b) => deleteRosterPlayer(b, 'a'));
        await reopened.reload();
        expect(rows(reopened.days.first['matches']), isEmpty);
        expect(reopened.roster.length, 3);
        expect(ids(reopened.days.first['squad']), isNot(contains('a')));
        await reopened.change((b) => deleteMatchday(b, 'day'));
        await reopened.reload();
        expect(reopened.days, isEmpty);
        await reopened.change((b) => restoreDeleted(b, 'day'));
        await reopened.change((b) => restoreDeleted(b, 'm'));
        await reopened.change((b) => restoreDeleted(b, 'a'));
        await reopened.reload();
        expect(deletedItems(reopened.data), isEmpty);
        expect(reopened.roster.length, 4);
        expect(records(reopened.days, ['a'], matchday: true)['a']!.runs, 1);
        expect(
          rows(reopened.days.first['matches']).single['state'],
          'Abandoned',
        );
      } finally {
        await reopened.repository.close();
        await dir.delete(recursive: true);
      }
    },
  );
}

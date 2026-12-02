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
      } finally {
        await reopened.repository.close();
        await dir.delete(recursive: true);
      }
    },
  );
}

import 'package:creasetally/domain/deletion.dart';
import 'package:creasetally/domain/unnamed_opposition.dart';
import 'dart:convert';
import 'package:creasetally/domain/match_summary.dart';
import 'package:creasetally/domain/cricket.dart';
import 'package:creasetally/domain/scorebook.dart';
import 'package:flutter_test/flutter_test.dart';

Card start({int limit = 7, int? target}) => Card(
  ['Alex', 'Fury', 'Sam', 'Lee', 'Ray'],
  ['Owen', 'Josh'],
  limit,
  target,
  'Alex',
  'Fury',
  'Owen',
);
void main() {
  test(
    'Recovery expires exactly at 30 days and parent purge includes child matches',
    () {
      final now = DateTime.utc(2026, 12, 2, 6);
      RowData game(String id) => {
        'id': id,
        'names': ['Green', 'Gold'],
        'sides': [
          ['a', 'b'],
          ['c', 'd'],
        ],
        'overs': 7,
        'state': 'Live',
        'innings': <RowData>[],
        'revisions': <RowData>[],
      };
      final players = ['a', 'b', 'c', 'd'];
      final b = <String, dynamic>{
        'club': 'Club',
        'players': [
          for (final p in players)
            {'id': p, 'name': p, 'nickname': '', 'archived': false},
        ],
        'days': [
          {
            'id': 'day',
            'name': 'Rain day',
            'date': '2026-12-02',
            'closed': false,
            'squad': [...players],
            'matches': [
              for (final id in ['one', 'two', 'three']) game(id),
            ],
          },
        ],
      };
      deleteMatch(b, 'day', 'one', now: now);
      deleteMatch(b, 'day', 'two', now: now);
      restoreDeleted(
        b,
        'one',
        now: now.add(recoveryPeriod).subtract(const Duration(microseconds: 1)),
      );
      expect(
        () => restoreDeleted(b, 'two', now: now.add(recoveryPeriod)),
        throwsFormatException,
      );
      expect(purgeExpired(b, now: now.add(recoveryPeriod)), isTrue);
      expect(rows(dayIn(b, 'day')['matches']).map((m) => m['id']), [
        'one',
        'three',
      ]);
      deleteMatch(b, 'day', 'one', now: now);
      deleteMatchday(b, 'day', now: now);
      validateBook(b);
      expect(() => restoreDeleted(b, 'one', now: now), throwsFormatException);
      permanentlyDelete(b, 'day');
      validateBook(b);
      expect(deletedItems(b), isEmpty);
    },
  );

  for (final ourSide in [0, 1]) {
    test(
      'Unnamed opposition, our side bats ${ourSide == 0 ? "first" : "second"}',
      () {
        const home = ['Alex', 'Fury'];
        final away = opponentBatters('game', 3);
        final sides = ourSide == 0 ? [home, away] : [away, home];
        final innings = <RowData>[];
        final m = {
          'id': 'game',
          'names': ourSide == 0 ? ['Club', 'Visitors'] : ['Visitors', 'Club'],
          'sides': sides,
          'ourSide': ourSide,
          'unnamedOpposition': true,
          'overs': 2,
          'state': 'Confirmed',
          'revisions': [],
          'innings': innings,
        };
        for (final side in [0, 1]) {
          final ours = ourSide == side;
          final events = <RowData>[];
          innings.add({
            'facing': sides[side][0],
            'other': sides[side][1],
            'bowler': bowlingLineup(m, side).first,
            'events': events,
          });
          if (ours) {
            events.addAll([
              for (int n = 0; n < 6; n++) delivery(),
              delivery(runs: 4, boundary: true),
            ]);
            if (side == 0) {
              events.add(delivery(wicket: 'Bowled', dismissed: 'Fury'));
            }
          } else {
            events.addAll([
              delivery(kind: 'Wide'),
              delivery(wicket: 'Bowled', dismissed: away[0]),
              delivery(kind: 'Bye', runs: 1),
              delivery(wicket: 'Run out', dismissed: away[1]),
            ]);
          }
        }
        final d = {
          'id': 'day',
          'date': '2026-12-02',
          'name': 'Saturday',
          'closed': true,
          'squad': home,
          'matches': [m],
        };
        final b = {
          'club': 'Club',
          'players': [
            for (final id in home)
              {'id': id, 'name': id, 'nickname': '', 'archived': false},
          ],
          'days': [d],
        };
        final restored = clone(b);
        validateBook(restored);
        final totals = records(rows(restored['days']), home);
        final c = cards(m);
        expect(
          [c[ourSide].total, c[ourSide].balls, c[1 - ourSide].score],
          [4, ourSide == 0 ? 8 : 7, '2/2'],
        );
        expect(c[1 - ourSide].batting[away[2]]!.entered, isTrue);
        expect(totals.keys, unorderedEquals(home));
        expect(
          [
            totals['Fury']!.runs,
            totals['Fury']!.fours,
            totals['Alex']!.conceded,
            totals['Alex']!.wickets,
            totals['Alex']!.legal,
          ],
          [4, 1, 1, 1, 3],
        );
        expect(
          resultText(m, c),
          ourSide == 0 ? 'Club won by 2 runs' : 'Club won by 1 wicket',
        );
      },
    );
  }

  test(
    'Both team totals survive batting order, a winning wide, tie and abandonment',
    () {
      final RowData match = {
        'names': ['Gold', 'Green'],
        'sides': [
          ['g', 'h'],
          ['a', 'b'],
        ],
        'ourSide': 1,
        'overs': 1,
        'state': 'Live',
        'innings': <RowData>[],
      };
      expect(MatchSummary(match).role(0), 'Opposition');
      expect(MatchSummary(match).role(1), 'Our team');
      expect(MatchSummary(match).scoreLine(1), 'Yet to bat');
      rows(match['innings']).add({
        'facing': 'g',
        'other': 'h',
        'bowler': 'a',
        'events': [delivery(wicket: 'Bowled', dismissed: 'g')],
      });
      expect(MatchSummary(match).actionLabel, 'Start chase');
      rows(match['innings']).add({
        'facing': 'a',
        'other': 'b',
        'bowler': 'g',
        'events': [delivery(kind: 'Wide')],
      });
      var summary = MatchSummary(match);
      expect(
        [
          summary.scoreLine(0),
          summary.scoreLine(1),
          summary.status,
          summary.actionLabel,
        ],
        [
          '0/1 (0.1 ov)',
          '1/0 (0.0 ov)',
          'Green won by 1 wicket',
          'Review result',
        ],
      );
      rows(match['innings']).last['events'] = [
        delivery(wicket: 'Bowled', dismissed: 'a'),
      ];
      match['state'] = 'Confirmed';
      summary = MatchSummary(match);
      expect(
        [summary.status, summary.actionLabel],
        ['Match tied', 'View result'],
      );
      match['state'] = 'Abandoned';
      expect(MatchSummary(match).status, 'Abandoned');
      match.remove('ourSide');
      expect(ourTeamIndex(match), isNull);
      match['names'] = ['Opposition', 'Our team'];
      expect(ourTeamIndex(match), 1);
    },
  );

  test('Alex and Fury, full over and last-ball undo replay', () {
    final log = [
      for (final n in [2, 4, 6, 0, 1, 6]) delivery(runs: n, boundary: n >= 4),
    ];
    final c = start();
    for (final e in log) {
      c.apply(e);
    }
    expect(
      [
        c.score,
        overs(c.balls),
        c.facing,
        c.batting['Alex']!.runs,
        c.batting['Alex']!.balls,
        c.batting['Fury']!.runs,
        c.batting['Fury']!.balls,
      ],
      ['19/0', '1.0', 'Alex', 13, 5, 6, 1],
    );
    final undone = start();
    for (final e in log.take(5)) {
      undone.apply(e);
    }
    expect(
      [undone.score, undone.facing, overs(undone.balls)],
      ['13/0', 'Fury', '0.5'],
    );
    expect(c.history.last.number, '0.6');
  });
  test('Rishitha returns in over three and keeps his first-over figures', () {
    final c = Card(
      ['A', 'B'],
      ['Rishitha', 'Fury', 'Sam'],
      3,
      null,
      'A',
      'B',
      'Rishitha',
    );
    for (int i = 0; i < 6; i++) {
      c.apply(delivery(runs: 1));
    }
    expect(c.eligibleNextBowlers, unorderedEquals(['Fury', 'Sam']));
    c.apply({'type': 'bowler', 'player': 'Fury'});
    for (int i = 0; i < 6; i++) {
      c.apply(delivery(kind: 'Bye', runs: 1));
    }
    expect(c.eligibleNextBowlers, unorderedEquals(['Rishitha', 'Sam']));
    c.apply({'type': 'bowler', 'player': 'Rishitha'});
    c.apply(delivery(kind: 'Wide'));
    c.apply(delivery(runs: 2));
    expect(
      c.bowlingOvers.map(
        (o) => [o.number, o.bowler, o.balls, o.runs, o.maidens],
      ),
      [
        [1, 'Rishitha', 6, 6, 0],
        [2, 'Fury', 6, 0, 1],
        [3, 'Rishitha', 1, 3, 0],
      ],
    );
    expect(c.bowling['Rishitha']!.runs, 9);
  });
  test('Sixth-ball single, wides and alternating bowlers', () {
    final c = start();
    for (int n = 0; n < 5; n++) {
      c.apply(delivery());
    }
    c.apply(delivery(kind: 'Wide'));
    expect(c.balls, 5);
    c.apply(delivery(runs: 1));
    expect(c.facing, 'Alex');
    expect(c.bowler, isEmpty);
    expect(
      () => c.apply({'type': 'bowler', 'player': 'Owen'}),
      throwsFormatException,
    );
    c.apply({'type': 'bowler', 'player': 'Josh'});
    expect(c.bowler, 'Josh');
  });
  test(
    'Eight-delivery bowling example reconciles with team and batting totals',
    () {
      final c = start();
      for (final e in [
        delivery(kind: 'Wide'),
        delivery(),
        delivery(runs: 2),
        delivery(kind: 'No-ball', runs: 4, boundary: true),
        delivery(kind: 'Bye', runs: 1),
        delivery(wicket: 'Bowled', dismissed: 'Fury'),
        {'type': 'batter', 'player': 'Sam'},
        delivery(),
        delivery(runs: 1),
      ]) {
        c.apply(e);
      }
      final p = c.bowling['Owen']!;
      expect(
        [
          c.score,
          c.balls,
          c.history.length,
          p.runs,
          p.wickets,
          p.wides,
          p.noBalls,
          p.maidens,
        ],
        ['10/1', 6, 8, 9, 1, 1, 1, 0],
      );
      expect(c.batting['Alex']!.fours, 1);
      expect(
        c.total,
        c.batting.values.fold(0, (n, b) => n + b.runs) +
            c.extras.values.fold(0, (n, v) => n + v),
      );
    },
  );
  test('Wide and no-ball strike follows actual running', () {
    final c = start()..apply(delivery(kind: 'Wide', runs: 1));
    expect(c.facing, 'Fury');
    c.apply(delivery(kind: 'No-ball', source: 'Leg-bye', runs: 1));
    expect(
      [
        c.facing,
        c.total,
        c.balls,
        c.bowling['Owen']!.runs,
        c.batting['Fury']!.balls,
      ],
      ['Alex', 4, 0, 3, 0],
    );
    c.apply(delivery(kind: 'Leg-bye', runs: 1));
    expect(c.batting['Alex']!.balls, 1);
    c.apply(delivery(kind: 'No-ball', runs: 4, boundary: true));
    expect(c.batting['Fury']!.balls, 1);
  });
  test('Run out at non-striker end and restricted dismissal menu', () {
    final c = start()..apply(delivery(wicket: 'Run out', dismissed: 'Fury'));
    expect(
      [
        c.facing,
        c.other,
        c.wickets,
        c.bowling['Owen']!.wickets,
        c.batting['Fury']!.balls,
      ],
      ['Alex', '', 1, 0, 0],
    );
    c.apply({'type': 'batter', 'player': 'Sam'});
    expect(c.other, 'Sam');
    expect(
      () => c.apply(
        delivery(kind: 'No-ball', wicket: 'Caught', dismissed: 'Alex'),
      ),
      throwsFormatException,
    );
  });
  test('Target reached by wide ends chase without another legal delivery', () {
    final c = start(target: 20)..apply(delivery(runs: 19));
    c.apply(delivery(kind: 'Wide'));
    expect([c.finished, c.total, c.balls], [true, 20, 1]);
    expect(() => c.apply(delivery()), throwsFormatException);
  });
  test('All out, maiden and over limits', () {
    final c = start();
    for (final next in ['Sam', 'Lee', 'Ray', '']) {
      c.apply(delivery(wicket: 'Caught', dismissed: c.facing));
      if (next.isNotEmpty) {
        c.apply({'type': 'batter', 'player': next});
      }
    }
    expect([c.finished, c.wickets, c.balls], [true, 4, 4]);
    final b = start();
    for (int i = 0; i < 42; i++) {
      if (b.bowler.isEmpty) {
        b.apply({
          'type': 'bowler',
          'player': b.previousBowler == 'Josh' ? 'Owen' : 'Josh',
        });
      }
      b.apply(delivery(kind: 'Bye', runs: 2));
    }
    expect([b.finished, b.balls, b.bowling['Owen']!.maidens], [true, 42, 4]);
  });
  test('Manual ruling uses explicit counters and ends', () {
    final c = start()
      ..apply({
        'type': 'ruling',
        'reason': 'Umpire awards penalty',
        'batRuns': 0,
        'extra': 5,
        'charged': 0,
        'legal': false,
        'faced': false,
        'cross': false,
        'dismissed': null,
        'credit': false,
      });
    expect(
      [
        c.score,
        c.extras['Penalty'],
        c.balls,
        c.facing,
        c.bowling['Owen']!.runs,
      ],
      ['5/0', 5, 0, 'Alex', 0],
    );
  });
  test(
    'Confirmed day totals replay after restart, corrections and abandonment',
    () {
      RowData game(int score) => {
        'id': uid(),
        'names': ['Club', 'Visitors'],
        'sides': [
          ['Alex', 'Fury'],
          ['Owen', 'Josh'],
        ],
        'overs': 1,
        'state': 'Confirmed',
        'revisions': <RowData>[],
        'innings': [
          {
            'facing': 'Alex',
            'other': 'Fury',
            'bowler': 'Owen',
            'events': [
              delivery(runs: score),
              for (int i = 0; i < 5; i++) delivery(),
            ],
          },
          {
            'facing': 'Owen',
            'other': 'Josh',
            'bowler': 'Alex',
            'events': [delivery(wicket: 'Bowled', dismissed: 'Owen')],
          },
        ],
      };
      final d = {
        'id': 'day',
        'name': 'Sunday',
        'date': '2026-12-02',
        'closed': false,
        'squad': ['Alex', 'Fury', 'Owen', 'Josh', 'Idle'],
        'matches': [
          for (final n in [12, 28, 7, 19, 34]) game(n),
        ],
      };
      final data = {
        'club': 'Club',
        'days': [d],
        'players': [
          for (final n in ids(d['squad']))
            {'id': n, 'name': n, 'nickname': '', 'archived': false},
        ],
      };
      validateBook(data);
      final saved = jsonDecode(jsonEncode(data));
      final restored = rows(saved['days']);
      final stats = records(restored, ids(d['squad']));
      expect(
        [
          stats['Alex']!.runs,
          stats['Alex']!.matches,
          stats['Alex']!.best,
          stats['Idle']!.matches,
        ],
        [100, 5, 34, 0],
      );
      final m = rows(restored.single['matches']).last;
      m['state'] = 'Live';
      expect(records(restored, ['Alex'])['Alex']!.runs, 66);
      rows(rows(m['innings']).first['events']).first['runs'] = 30;
      m['state'] = 'Confirmed';
      expect(
        [
          records(restored, ['Alex'])['Alex']!.runs,
          records(restored, ['Alex'])['Alex']!.best,
        ],
        [96, 30],
      );
      final wicket = rows(rows(m['innings']).last['events']).single;
      wicket['wicket'] = 'Run out';
      expect(records(restored, ['Alex'])['Alex']!.wickets, 4);
      expect(cards(m).last.wickets, 1);
      expect(resultText(m, cards(m)), 'Club won by 30 runs');
      m['state'] = 'Abandoned';
      expect(records(restored, ['Alex'])['Alex']!.runs, 66);
    },
  );
  test('Bowling aggregates use legal balls and rank best innings figures', () {
    final r = Record()
      ..add(
        null,
        Bowl()
          ..deliveries = 8
          ..balls = 6
          ..runs = 9
          ..wickets = 1,
      )
      ..add(
        null,
        Bowl()
          ..deliveries = 8
          ..balls = 8
          ..runs = 6
          ..wickets = 2,
      );
    expect(
      [
        overs(r.legal),
        r.conceded,
        r.wickets,
        rate(6 * r.conceded, r.legal),
        r.figures,
      ],
      ['2.2', 15, 3, '6.43', '2/6'],
    );
  });
}

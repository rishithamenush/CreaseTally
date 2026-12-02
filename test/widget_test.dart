import 'package:creasetally/main.dart';
import 'package:creasetally/presentation/ui.dart';
import 'package:creasetally/domain/cricket.dart';
import 'package:flutter/material.dart' hide Card;
import 'package:creasetally/presentation/reports.dart';
import 'package:creasetally/domain/unnamed_opposition.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Empty match centre opens squad setup', (t) async {
    await t.pumpWidget(const CreaseTally(memory: true));
    await t.pumpAndSettle();
    expect(find.text('Club overview'), findsOneWidget);
    await t.tap(find.text('Create matchday'));
    await t.pumpAndSettle();
    expect(find.text('Today’s squad'), findsOneWidget);
  });
  testWidgets('Phone scorer completes two innings and confirms a result', (
    t,
  ) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 844);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final squad = ['Alex', 'Fury', 'Josh', 'Owen'];
    book.data = {
      'club': 'Club',
      'players': [
        for (final p in squad)
          {'id': p, 'name': p, 'nickname': '', 'archived': false},
      ],
      'days': [
        {
          'id': 'day',
          'name': 'Saturday',
          'date': '2026-12-02',
          'closed': false,
          'squad': squad,
          'matches': [
            {
              'id': 'game',
              'state': 'Live',
              'sides': [
                ['Alex', 'Fury'],
                ['Josh', 'Owen'],
              ],
              'names': ['Green', 'Gold'],
              'ourSide': 1,
              'overs': 1,
              'innings': <RowData>[],
              'revisions': <RowData>[],
            },
          ],
        },
      ],
    };
    await t.pumpWidget(const CreaseTally(memory: true));
    await t.pumpAndSettle();
    Future<void> press(Finder f) async {
      if (f.evaluate().isEmpty) {
        await t.scrollUntilVisible(
          f,
          300,
          scrollable: find.byType(Scrollable).first,
        );
      }
      await t.ensureVisible(f);
      await t.pumpAndSettle();
      await t.tap(f);
      await t.pumpAndSettle();
    }

    await press(find.text('Open matchday'));
    await press(find.text('Start scoring'));
    await press(find.text('Choose opening players'));
    await press(find.text('Start scoring'));
    expect(find.text('6').hitTestable(), findsOneWidget);
    expect(find.text('Opposition · Green'), findsOneWidget);
    expect(find.text('Our team · Gold'), findsOneWidget);
    expect(find.text('Facing · Alex'), findsOneWidget);
    for (final score in ['2', '4', '6', '0 · Dot', '1', '6']) {
      await press(find.widgetWithText(FilledButton, score));
      if (score == '1') {
        expect(find.text('Facing · Fury'), findsOneWidget);
        expect(find.text('Facing · Alex'), findsNothing);
      }
    }
    expect(find.text('19/0 (1.0 ov)'), findsOneWidget);
    await press(find.text('Undo last delivery'));
    await press(find.text('Undo delivery'));
    await press(find.widgetWithText(FilledButton, '6'));
    await press(find.text('Start chase · Target 20'));
    await press(find.text('Start scoring'));
    await press(find.widgetWithText(OutlinedButton, 'Wicket'));
    await press(find.text('Save delivery'));
    await press(find.text('Confirm result'));
    expect(find.text('Match scorecard'), findsOneWidget);
    final m = rows(book.days.single['matches']).single;
    expect(m['state'], 'Confirmed');
    expect(resultText(m, cards(m)), 'Green won by 19 runs');
    expect(find.text('Green won by 19 runs'), findsOneWidget);
    expect(find.text('0/1 (0.1 ov)'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await press(find.text('View result'));
    expect(find.text('Green won by 19 runs'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
  testWidgets('Two club players can start a match without adding opponents', (
    t,
  ) async {
    book.data = {
      'club': 'Club',
      'players': [
        for (final id in ['Alex', 'Fury'])
          {'id': id, 'name': id, 'nickname': '', 'archived': false},
      ],
      'days': [
        {
          'id': 'd',
          'name': 'Sunday',
          'date': '2026-12-02',
          'closed': false,
          'squad': ['Alex', 'Fury'],
          'matches': <RowData>[],
        },
      ],
    };
    await t.pumpWidget(const CreaseTally(memory: true));
    await t.pumpAndSettle();
    Future<void> tap(String label) async {
      final f = find.text(label);
      if (f.evaluate().isEmpty) {
        await t.scrollUntilVisible(
          f,
          250,
          scrollable: find.byType(Scrollable).first,
        );
      }
      await t.ensureVisible(f);
      await t.tap(f);
      await t.pumpAndSettle();
    }

    await tap('Open matchday');
    await tap('New match this day');
    expect(find.text('Opposition names unknown'), findsOneWidget);
    await tap('Create match');
    await tap('Choose opening players');
    expect(find.text('Opening bowler'), findsNothing);
    await tap('Start scoring');
    final match = rows(book.days.single['matches']).single;
    expect(match['unnamedOpposition'], true);
    expect(ids(match['sides'][1]).length, 2);
    expect(book.players.length, 2);
    expect(book.days.single['squad'], ['Alex', 'Fury']);
    await tap('4');
    await t.tap(find.byTooltip('Match options'));
    await t.pumpAndSettle();
    await tap('Pause play');
    await tap('Pause match');
    expect(find.text('Paused · Rain'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, '4'), findsNothing);
    await tap('Resume scoring');
    expect(cards(rows(book.days.single['matches']).single).single.total, 4);
    await t.tap(find.byTooltip('Match options'));
    await t.pumpAndSettle();
    await tap('Cancel match');
    await tap('End with no result');
    expect(find.text('No result · Rain'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
  testWidgets(
    'Opposition gets one row per started over and unused club bowlers are hidden',
    (t) async {
      final names = ['Alex', 'Fury', 'Rishitha', 'Sam'];
      book.data = {
        'club': 'Club',
        'days': [],
        'players': [
          for (final name in names)
            {'id': name, 'name': name, 'nickname': '', 'archived': false},
        ],
      };
      Future<void> show(Card card, bool byOver) async {
        await t.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (c) => SingleChildScrollView(
                  child: Column(
                    children: inningsWidgets(
                      c,
                      card,
                      ended: false,
                      byOver: byOver,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
      }

      final attack = oppositionAttack('game');
      final away = Card(
        ['Alex', 'Fury'],
        [attack],
        3,
        null,
        'Alex',
        'Fury',
        attack,
      );
      for (int i = 0; i < 6; i++) {
        away.apply(delivery());
      }
      await show(away, true);
      expect(find.text('Bowler 1'), findsOneWidget);
      expect(find.text('Bowler 2'), findsNothing);
      away.apply(delivery(kind: 'Wide'));
      await show(away, true);
      expect(find.text('Bowler 1'), findsOneWidget);
      expect(find.text('Bowler 2'), findsOneWidget);
      final home = Card(
        ['Alex', 'Fury'],
        ['Rishitha', 'Sam'],
        3,
        null,
        'Alex',
        'Fury',
        'Rishitha',
      );
      home.apply(delivery(kind: 'No-ball'));
      await show(home, false);
      expect(find.text('Rishitha'), findsOneWidget);
      expect(find.text('Sam'), findsNothing);
    },
  );
  testWidgets('No-result day totals and confirmed deletion flows', (t) async {
    final squad = ['Alex', 'Fury', 'Rishitha', 'Josh'];
    RowData game(String id, int n) => {
      'id': id,
      'names': ['Home', 'Away'],
      'sides': [squad.take(2).toList(), squad.skip(2).toList()],
      'ourSide': 0,
      'overs': 2,
      'state': 'Abandoned',
      'stopReason': 'Rain',
      'revisions': <RowData>[],
      'innings': n == 0
          ? []
          : [
              {
                'facing': 'Alex',
                'other': 'Fury',
                'bowler': 'Rishitha',
                'events': [
                  delivery(runs: n),
                  delivery(wicket: 'Bowled', dismissed: 'Alex'),
                ],
              },
            ],
    };
    book.data = {
      'club': 'Club',
      'players': [
        for (final id in squad)
          {'id': id, 'name': id, 'nickname': '', 'archived': false},
      ],
      'days': [
        {
          'id': 'd',
          'name': 'Rain day',
          'date': '2026-12-02',
          'closed': true,
          'squad': squad,
          'matches': [game('first', 4), game('second', 2), game('washout', 0)],
        },
      ],
    };
    await t.pumpWidget(const CreaseTally(memory: true));
    await t.pumpAndSettle();
    Future<void> press(Finder f) async {
      if (f.evaluate().isEmpty) {
        await t.scrollUntilVisible(
          f,
          250,
          scrollable: find.byType(Scrollable).first,
        );
      }
      await t.ensureVisible(f);
      await t.tap(f);
      await t.pumpAndSettle();
    }

    await press(find.text('History'));
    await press(find.text('Rain day'));
    await press(find.text('Day totals & leaders'));
    expect(find.text('Most runs   Alex · 6'), findsOneWidget);
    expect(find.text('Most wickets   Rishitha · 2'), findsOneWidget);
    final dayStats = records(book.days, squad, matchday: true);
    expect(dayStats['Alex']!.matches, 2);
    expect(dayStats['Rishitha']!.conceded, 6);
    expect(records(book.days, squad)['Alex']!.runs, 0);
    await t.pageBack();
    await t.pumpAndSettle();
    final list = t.state<ScrollableState>(find.byType(Scrollable).first);
    list.position.jumpTo(0);
    await t.pumpAndSettle();
    await press(find.byTooltip('Delete match').first);
    await press(find.text('Cancel'));
    expect(rows(book.days.first['matches']).length, 3);
    await press(find.byTooltip('Delete match').first);
    await press(find.text('Delete'));
    expect(records(book.days, squad, matchday: true)['Alex']!.runs, 2);
    await t.pageBack();
    await t.pumpAndSettle();
    await press(find.text('Roster'));
    await press(find.byTooltip('Delete player').first);
    await press(find.text('Delete'));
    expect(book.roster.length, 3);
    expect(book.name('Alex'), 'Alex');
    expect(records(book.days, squad, matchday: true)['Alex']!.runs, 2);
    await press(find.text('History'));
    await press(find.byTooltip('Delete matchday'));
    await press(find.text('Delete'));
    expect(book.days, isEmpty);
    expect(book.roster.length, 3);
    await press(find.byTooltip('Scorebook settings'));
    await press(find.text('Recently deleted'));
    await press(find.widgetWithText(TextButton, 'Restore').first);
    expect(book.days.length, 1);
    expect(records(book.days, squad, matchday: true)['Alex']!.runs, 2);
    await press(find.widgetWithText(TextButton, 'Restore').first);
    expect(book.roster.length, 4);
    await press(find.widgetWithText(TextButton, 'Delete permanently').first);
    await press(find.text('Cancel'));
    await press(find.widgetWithText(TextButton, 'Delete permanently').first);
    await press(find.widgetWithText(FilledButton, 'Delete permanently'));
    expect(find.text('The recycle bin is empty.'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}

import 'package:creasetally/main.dart';
import 'package:creasetally/presentation/ui.dart';
import 'package:creasetally/domain/cricket.dart';
import 'package:flutter/material.dart';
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
    for (final score in ['2', '4', '6', '0 · Dot', '1', '6']) {
      await press(find.widgetWithText(FilledButton, score));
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
    expect(t.takeException(), isNull);
  });
}

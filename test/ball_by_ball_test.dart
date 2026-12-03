import 'package:creasetally/domain/cricket.dart';
import 'package:creasetally/presentation/ball_by_ball.dart';
import 'package:creasetally/presentation/ui.dart';
import 'package:flutter/material.dart' hide Card;
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Overs group deliveries with their own runs, wickets and score', () {
    final card = Card(['A', 'B', 'C'], ['X', 'Y'], 2, null, 'A', 'B', 'X');
    for (final e in [
      delivery(runs: 4, boundary: true),
      delivery(kind: 'Wide'),
      delivery(),
      delivery(runs: 1),
      delivery(runs: 2),
      delivery(runs: 6, boundary: true),
      delivery(),
    ]) {
      card.apply(e);
    }
    card.apply({'id': uid(), 'type': 'bowler', 'player': 'Y'});
    card.apply(delivery(runs: 1));
    card.apply(delivery(wicket: 'Bowled', dismissed: card.facing));

    final overs = overGroups(card);
    expect(overs.map((o) => o.number), [0, 1]);
    expect(overs.first.balls.length, 7);
    expect([overs.first.runs, overs.first.wickets], [14, 0]);
    expect([overs.last.runs, overs.last.wickets], [1, 1]);
    expect(overs.last.bowler, 'Y');
    expect(overs.last.balls.last.total, 15);

    expect(card.history.map((e) => describe(e).$1).take(6), [
      'FOUR',
      'Wide',
      'No run',
      '1 run',
      '2 runs',
      'SIX',
    ]);
    expect(describe(card.history.first).$2, four);
    expect(describe(card.history.last), ('OUT · Bowled', out));
  });

  test('Extras read in plain words', () {
    final card = Card(['A', 'B'], ['X'], 2, null, 'A', 'B', 'X');
    card.apply(delivery(kind: 'No-ball', runs: 2, source: 'Leg-bye'));
    card.apply(delivery(kind: 'Bye', runs: 1));
    card.apply(delivery(kind: 'Wide', runs: 4));
    expect(card.history.map((e) => describe(e).$1), [
      'No-ball + 2 leg-byes',
      '1 bye',
      'Wide + 4 runs',
    ]);
  });

  testWidgets('Expanded overs fit a narrow phone with large text', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 1400);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    book.data = {
      'club': 'Club',
      'players': [
        for (final id in [
          'Alexandra Wickramasinghe',
          'Bartholomew Jayawardene',
        ])
          {'id': id, 'name': id, 'nickname': '', 'archived': false},
      ],
      'days': <RowData>[],
    };
    final card = Card(
      ['Alexandra Wickramasinghe', 'Bartholomew Jayawardene'],
      ['opponent:g:bowling'],
      3,
      null,
      'Alexandra Wickramasinghe',
      'Bartholomew Jayawardene',
      'opponent:g:bowling',
    );
    for (final e in [
      delivery(kind: 'No-ball', runs: 3, source: 'Leg-bye'),
      delivery(runs: 6, boundary: true),
      delivery(kind: 'Wide', runs: 4),
      delivery(runs: 1),
      delivery(),
      delivery(runs: 4, boundary: true),
      delivery(runs: 2),
      delivery(runs: 1),
      delivery(runs: 3),
    ]) {
      card.apply(e);
    }
    var edited = 0;
    await t.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(1.6)),
        child: MaterialApp(
          theme: appTheme(),
          home: Scaffold(
            body: ListView(
              children: [BallByBall(card: card, onEdit: (_) => edited++)],
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Ball by ball'));
    await t.pumpAndSettle();
    expect(find.text('Over 2'), findsOneWidget);
    expect(find.text('3 runs'), findsOneWidget);
    expect(find.text('No-ball + 3 leg-byes'), findsNothing);
    await t.tap(find.text('Over 1'));
    await t.pumpAndSettle();
    expect(find.text('No-ball + 3 leg-byes'), findsOneWidget);
    await t.tap(find.byTooltip('Correct delivery').first);
    expect(edited, 1);
    expect(t.takeException(), isNull);
  });
}

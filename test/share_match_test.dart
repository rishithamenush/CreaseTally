import 'package:creasetally/domain/cricket.dart';
import 'package:creasetally/main.dart';
import 'package:creasetally/presentation/home.dart';
import 'package:creasetally/presentation/match_poster.dart';
import 'package:creasetally/presentation/share_match.dart';
import 'package:creasetally/presentation/ui.dart';
import 'package:flutter/material.dart' hide Card;
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image;

RowData confirmedMatch() {
  final events = <RowData>[
    delivery(runs: 4, boundary: true),
    delivery(runs: 1),
    delivery(),
    delivery(runs: 6, boundary: true),
    delivery(wicket: 'Caught', dismissed: 'Fury', fielder: 'Josh'),
  ];
  final chase = <RowData>[
    delivery(runs: 2),
    delivery(wicket: 'Bowled', dismissed: 'Josh'),
  ];
  return {
    'id': 'game',
    'state': 'Confirmed',
    'sides': [
      ['Alex', 'Fury'],
      ['Josh', 'Owen'],
    ],
    'names': ['Green', 'Gold'],
    'ourSide': 0,
    'overs': 1,
    'innings': [
      {'facing': 'Alex', 'other': 'Fury', 'bowler': 'Josh', 'events': events},
      {'facing': 'Josh', 'other': 'Owen', 'bowler': 'Alex', 'events': chase},
    ],
    'revisions': <RowData>[],
  };
}

void main() {
  testWidgets('Share screen exports a Facebook-sized PNG in both formats', (
    t,
  ) async {
    t.view.devicePixelRatio = 3;
    t.view.physicalSize = const Size(390 * 3, 844 * 3);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    book.data = {
      'club': 'Club',
      'players': [
        for (final p in ['Alex', 'Fury', 'Josh', 'Owen'])
          {'id': p, 'name': p, 'nickname': '', 'archived': false},
      ],
      'days': [
        {
          'id': 'day',
          'name': 'Saturday',
          'date': '2026-12-02',
          'closed': false,
          'squad': ['Alex', 'Fury', 'Josh', 'Owen'],
          'matches': [confirmedMatch()],
        },
      ],
    };
    await t.pumpWidget(const CreaseTally(memory: true));
    await t.pumpAndSettle();
    go(t.element(find.byType(Home)), const ShareMatch('day', 'game'));
    await t.pumpAndSettle();

    expect(find.text('Green won by 9 runs'), findsOneWidget);
    expect(find.text('WON'), findsOneWidget);
    expect(find.text('Save image'), findsOneWidget);
    expect(find.text('Share image'), findsOneWidget);

    for (final f in PosterFormat.values) {
      await t.tap(find.text(f.label));
      await t.pumpAndSettle();
      final key =
          (find
                      .byType(RepaintBoundary)
                      .evaluate()
                      .firstWhere(
                        (e) =>
                            e.widget.key is GlobalKey &&
                            (e.widget.key as GlobalKey).toString().contains(
                              'poster',
                            ),
                      ))
                  .widget
                  .key!
              as GlobalKey;
      final png = (await t.runAsync(() => capturePoster(key)))!;
      final decoded = image.decodePng(png)!;
      expect(
        [decoded.width, decoded.height],
        [f.size.width.toInt(), f.size.height.toInt()],
      );
    }
    expect(posterFileName(confirmedMatch()), 'creasetally-green-v-gold.png');
    expect(shareCaption(confirmedMatch()), contains('Green won'));
    expect(t.takeException(), isNull);
  });

  test('Posters use the club name instead of the "Our team" placeholder', () {
    book.data = {
      'club': 'Kandy CC',
      'players': <RowData>[],
      'days': <RowData>[],
    };
    final m = confirmedMatch()..['names'] = ['Our team', 'Opposition'];
    expect(posterFileName(m), 'creasetally-kandy-cc-v-opposition.png');
    final caption = shareCaption(m);
    expect(caption, startsWith('Kandy CC v Opposition'));
    expect(caption, contains('Kandy CC won by 9 runs'));
    expect(caption, isNot(contains('Our team')));
  });
}

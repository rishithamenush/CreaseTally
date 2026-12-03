import 'package:creasetally/domain/cricket.dart';
import 'package:creasetally/main.dart';
import 'package:creasetally/presentation/ui.dart';
import 'package:flutter/material.dart' hide Card;
import 'package:flutter_test/flutter_test.dart';

import 'share_match_test.dart' show confirmedMatch;

void main() {
  for (final empty in [false, true]) {
    testWidgets(
      'Match centre and roster fit a narrow phone with large text${empty ? ' (new club)' : ''}',
      (t) async {
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = const Size(320, 2400);
        t.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        final live = confirmedMatch()
          ..['id'] = 'live'
          ..['state'] = 'Live'
          ..['names'] = ['Kandy Strikers Cricket Club', 'Colombo Rangers']
          ..['innings'] = [
            {
              'facing': 'Alex',
              'other': 'Fury',
              'bowler': 'Josh',
              'events': [
                delivery(runs: 4, boundary: true),
                delivery(kind: 'Wide'),
                delivery(runs: 6, boundary: true),
              ],
            },
          ];
        book.data = {
          'club': 'Kandy Strikers Cricket Club of the Hill Country',
          'players': empty
              ? <RowData>[]
              : [
                  for (final p in ['Alex', 'Fury', 'Josh', 'Owen'])
                    {
                      'id': p,
                      'name': '$p Wickramasinghe-Jayawardene',
                      'nickname': '',
                      'archived': p == 'Owen',
                    },
                ],
          'days': empty
              ? <RowData>[]
              : [
                  {
                    'id': 'day',
                    'name': 'Sunday league at the Asgiriya ground',
                    'date': '2026-12-02',
                    'closed': false,
                    'squad': ['Alex', 'Fury', 'Josh', 'Owen'],
                    'matches': [confirmedMatch(), live],
                  },
                ],
        };
        await t.pumpWidget(const CreaseTally(memory: true));
        await t.pumpAndSettle();
        expect(find.text(empty ? 'Get started' : 'Current matchday'), findsOne);
        if (!empty) {
          expect(find.text('Go to scorer'), findsOneWidget);
          expect(find.text('This over'), findsOneWidget);
        }
        expect(t.takeException(), isNull);
        await t.tap(find.text('Roster'));
        await t.pumpAndSettle();
        expect(find.byTooltip('Add player'), findsOneWidget);
        if (!empty) {
          await t.ensureVisible(find.text('Wickets'));
          await t.pumpAndSettle();
          await t.tap(find.text('Wickets'));
          await t.pumpAndSettle();
          expect(find.text('WKTS'), findsNWidgets(3));
          await t.ensureVisible(find.text('Show 1'));
          await t.pumpAndSettle();
          await t.tap(find.text('Show 1'));
          await t.pumpAndSettle();
          expect(find.text('Archived'), findsWidgets);
        }
        expect(t.takeException(), isNull);
      },
    );
  }
}

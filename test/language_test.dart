import 'package:creasetally/main.dart';
import 'package:creasetally/presentation/ui.dart';
import 'package:flutter/material.dart' hide Card, Text;
import 'package:flutter_test/flutter_test.dart';

import 'share_match_test.dart' show confirmedMatch;

void main() {
  setUp(() => language.persist = false);
  tearDown(() => language.set(Language.en));

  test('Composed lines translate piece by piece', () {
    currentLanguage = Language.si;
    expect(tr('Lions won by 12 runs'), 'Lions ලකුණු 12කින් ජය ගත්තා');
    expect(tr('3 matches · 11 players'), 'තරග 3 · ක්‍රීඩකයන් 11');
    expect(tr('HS 54 · 6 innings'), 'ඉහළම 54 · ඉනිම 6');
    currentLanguage = Language.ta;
    expect(
      tr('Tigers need 24 from 18 balls'),
      'Tigers அணிக்கு 18 பந்துகளில் 24 ஓட்டங்கள் தேவை',
    );
    expect(
      tr('Could not save. Bad state: Match is closed'),
      'சேமிக்க முடியவில்லை. போட்டி முடிக்கப்பட்டது',
    );
    // Names and anything else without a translation pass through.
    expect(tr('Kandy Strikers CC'), 'Kandy Strikers CC');
    currentLanguage = Language.en;
    expect(tr('Lions won by 12 runs'), 'Lions won by 12 runs');
  });

  testWidgets('Every tab switches language and fits a narrow phone', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(340, 2000);
    t.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    book.data = {
      'club': 'Kandy Strikers CC',
      'players': [
        for (final p in ['Alex', 'Fury', 'Josh', 'Owen'])
          {'id': p, 'name': p, 'nickname': '', 'archived': false},
      ],
      'days': [
        {
          'id': 'day',
          'name': 'Sunday league',
          'date': '2026-12-02',
          'closed': false,
          'squad': ['Alex', 'Fury', 'Josh', 'Owen'],
          'matches': [confirmedMatch()],
        },
      ],
    };
    await t.pumpWidget(const CreaseTally(memory: true));
    await t.pumpAndSettle();

    Future<void> tap(String label) async {
      await t.tap(find.text(label).last);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull, reason: label);
    }

    await tap('Settings');
    // The tick follows the chosen language.
    Finder tickOn(String name) => find.descendant(
      of: find
          .ancestor(of: find.text(name), matching: find.byType(InkWell))
          .first,
      matching: find.byIcon(Icons.check_circle_rounded),
    );
    expect(tickOn('English'), findsOneWidget);
    await tap('සිංහල');
    expect(tickOn('සිංහල'), findsOneWidget);
    expect(tickOn('English'), findsNothing);
    expect(find.text('සැකසුම්'), findsWidgets);
    expect(find.text('භාෂාව'), findsOneWidget);
    for (final tab in ['තරග මධ්‍යස්ථානය', 'ක්‍රීඩකයෝ', 'ඉතිහාසය', 'සැකසුම්']) {
      await tap(tab);
    }
    await tap('தமிழ்');
    expect(tickOn('தமிழ்'), findsOneWidget);
    expect(find.text('அமைப்புகள்'), findsWidgets);
    for (final tab in ['போட்டி மையம்', 'வீரர்கள்', 'வரலாறு', 'அமைப்புகள்']) {
      await tap(tab);
    }
    await tap('English');
    expect(find.text('Language'), findsOneWidget);
  });
}

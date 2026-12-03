// Visual review harness. Renders the main screens with real fonts and a
// realistic scorebook, writing PNGs next to this file.
//
//   flutter test tool/screens/screens_test.dart --update-goldens
import 'dart:convert';
import 'dart:io';

import 'package:creasetally/domain/cricket.dart';
import 'package:creasetally/domain/unnamed_opposition.dart';
import 'package:creasetally/main.dart';
import 'package:creasetally/presentation/home.dart';
import 'package:creasetally/presentation/reports.dart';
import 'package:creasetally/presentation/scorer.dart';
import 'package:creasetally/presentation/setup.dart';
import 'package:creasetally/presentation/match_poster.dart';
import 'package:creasetally/presentation/share_match.dart';
import 'package:creasetally/presentation/splash.dart';
import 'package:creasetally/domain/scorebook.dart';
import 'package:creasetally/presentation/ui.dart';
import 'package:flutter/material.dart' hide Card;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> loadFonts() async {
  final manifest =
      jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final family in manifest) {
    final loader = FontLoader(family['family'] as String);
    for (final font in family['fonts'] as List) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
  // The macOS Sinhala and Tamil fonts stand in for the phone's own.
  for (final (family, file) in [
    ('Noto Sans Sinhala', 'Sinhala Sangam MN.ttc'),
    ('Noto Sans Tamil', 'Tamil Sangam MN.ttc'),
  ]) {
    final f = File('/System/Library/Fonts/Supplemental/$file');
    if (f.existsSync()) {
      final bytes = f.readAsBytesSync();
      await (FontLoader(
        family,
      )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    }
  }
}

const names = {
  'p1': 'Rishitha Menusha',
  'p2': 'Kasun Perera',
  'p3': 'Dinesh Silva',
  'p4': 'Nuwan Fernando',
  'p5': 'Avishka Jayasuriya',
  'p6': 'Tharindu Bandara',
  'p7': 'Sahan Wijesinghe',
  'p8': 'Chamara Dias',
};

/// Plays [balls] into a fresh innings, inserting bowler and batter changes.
RowData innings(
  RowData match,
  List<Card> done,
  List<String> balls,
  List<String> rotation,
) {
  final side = done.length;
  final bat = ids(match['sides'][side]);
  final bowl = bowlingLineup(match, side);
  final open = {'facing': bat[0], 'other': bat[1], 'bowler': bowl.first};
  final card = Card(
    bat,
    bowl,
    match['overs'],
    side == 0 ? null : done.first.total + 1,
    bat[0],
    bat[1],
    bowl.first,
  );
  final events = <RowData>[];
  void add(RowData e) {
    card.apply(e);
    events.add(e);
  }

  var r = 1;
  for (final b in balls) {
    if (card.finished) break;
    if (card.bowler.isEmpty) {
      final next = rotation
          .skip(r++ % rotation.length)
          .followedBy(rotation)
          .firstWhere(card.eligibleNextBowlers.contains);
      add({'id': uid(), 'type': 'bowler', 'player': next});
    }
    if (card.facing.isEmpty || card.other.isEmpty) {
      add({
        'id': uid(),
        'type': 'batter',
        'player': card.batting.keys.firstWhere(
          (id) => !card.batting[id]!.entered,
        ),
      });
    }
    add(switch (b) {
      'W' => delivery(wicket: 'Bowled', dismissed: card.facing),
      'C' => delivery(wicket: 'Caught', dismissed: card.facing),
      'wd' => delivery(kind: 'Wide'),
      'nb' => delivery(kind: 'No-ball', runs: 1),
      'lb' => delivery(kind: 'Leg-bye', runs: 1),
      _ => delivery(runs: int.parse(b), boundary: b == '4' || b == '6'),
    });
  }
  if (card.bowler.isEmpty && !card.finished) {
    add({
      'id': uid(),
      'type': 'bowler',
      'player': rotation.firstWhere(card.eligibleNextBowlers.contains),
    });
  }
  return {...open, 'events': events};
}

RowData game(
  String id,
  int overs,
  String state,
  List<List<String>> plays, {
  List<String> ours = const ['p1', 'p2', 'p3', 'p4', 'p5', 'p6'],
}) {
  final m = <String, dynamic>{
    'id': id,
    'state': state,
    'ourSide': 1,
    'unnamedOpposition': true,
    'names': ['Rangers', 'Strikers'],
    'sides': [opponentBatters(id, 6), ours],
    'overs': overs,
    'innings': <RowData>[],
    'revisions': <RowData>[],
  };
  for (final p in plays) {
    final done = cards(m);
    rows(m['innings']).add(innings(m, done, p, ['p1', 'p2', 'p3', 'p4']));
  }
  return m;
}

void seed() {
  final first = game('g1', 4, 'Confirmed', [
    '1 4 0 1 2 0 6 1 W 0 1 0 4 1 1 0 wd 2 0 1 1 4 0 C 1'.split(' '),
    '0 1 1 4 0 W 2 1 0 6 0 1 1 1 W 0 4 2 1 0 1 0 C 1'.split(' '),
  ]);
  final live = game('g2', 5, 'Live', [
    '1 0 4 1 0 2 W 1 1 0 6 1 0 0 2 1 wd 4 1 0 C 1 1 0 2 0 4 1 W 1 0 1 1'.split(
      ' ',
    ),
    '1 4 0 0 2 1 6 1 0 W 1 0 0 4'.split(' '),
  ]);
  final overEnd = game('g3', 5, 'Live', ['1 0 4 1 0 2'.split(' ')]);
  final tail = rows(rows(overEnd['innings']).last['events']);
  if (tail.last['type'] == 'bowler') {
    tail.removeLast();
  }
  book.data = {
    'club': 'Kandy Strikers CC',
    'players': [
      for (final e in names.entries)
        {'id': e.key, 'name': e.value, 'nickname': '', 'archived': false},
    ],
    'days': [
      {
        'id': 'd0',
        'name': 'Club practice',
        'date': '2026-11-22',
        'closed': true,
        'squad': names.keys.toList(),
        'matches': [
          game('g0', 3, 'Confirmed', [
            '1 1 4 0 W 2 1 0 6 1 1 0 2 1 0 4 1 1'.split(' '),
            '0 0 1 4 1 W 0 1 2 1 0 0 1 C 1 0 0 1'.split(' '),
          ]),
        ],
      },
      {
        'id': 'd1',
        'name': 'Sunday league',
        'date': '2026-11-29',
        'closed': false,
        'squad': names.keys.toList(),
        'matches': [first, live, overEnd],
      },
    ],
  };
}

void main() {
  ambientMotion = false;
  setUpAll(loadFonts);

  Future<void> shoot(
    WidgetTester t,
    String name, {
    Widget? route,
    int tab = -1,
    double height = 844,
    bool empty = false,
    Language lang = Language.en,
    Future<void> Function()? before,
  }) async {
    language.persist = false;
    await language.set(lang);
    addTearDown(() => language.set(Language.en));
    t.view.devicePixelRatio = 2;
    t.view.physicalSize = Size(390 * 2, height * 2);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    seed();
    if (empty) {
      book.data = {'club': 'Kandy Strikers CC', 'players': [], 'days': []};
    }
    await t.pumpWidget(const CreaseTally(memory: true));
    await t.pumpAndSettle();
    if (tab >= 0) {
      await t.tap(find.byType(NavigationDestination).at(tab));
      await t.pumpAndSettle();
    }
    final c = t.element(find.byType(Home));
    if (route != null) {
      go(c, route);
      await t.pumpAndSettle();
    }
    if (before != null) {
      await before();
    }
    await t.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await t.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('out/$name.png'),
    );
  }

  testWidgets('home', (t) => shoot(t, 'home', height: 2300));
  testWidgets('splash', (t) async {
    t.view.devicePixelRatio = 2;
    t.view.physicalSize = const Size(390 * 2, 844 * 2);
    addTearDown(t.view.resetPhysicalSize);
    await t.pumpWidget(
      MaterialApp(theme: appTheme(), home: const SplashView()),
    );
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await t.pump(const Duration(seconds: 1));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('out/splash.png'),
    );
  });
  testWidgets(
    'home_scrolled',
    (t) => shoot(
      t,
      'home_scrolled',
      before: () async {
        await t.drag(find.byType(Scrollable).first, const Offset(0, -300));
        await t.pumpAndSettle();
      },
    ),
  );
  testWidgets('settings', (t) => shoot(t, 'settings', tab: 3, height: 1300));
  for (final l in [Language.si, Language.ta]) {
    testWidgets(
      'home_${l.code}',
      (t) => shoot(t, 'home_${l.code}', lang: l, height: 2300),
    );
    testWidgets(
      'roster_${l.code}',
      (t) => shoot(t, 'roster_${l.code}', tab: 1, lang: l, height: 1500),
    );
    testWidgets(
      'settings_${l.code}',
      (t) => shoot(t, 'settings_${l.code}', tab: 3, lang: l, height: 1300),
    );
    testWidgets(
      'scorer_${l.code}',
      (t) => shoot(
        t,
        'scorer_${l.code}',
        route: const Scorer('d1', 'g2'),
        lang: l,
        height: 2400,
      ),
    );
  }
  testWidgets('home_empty', (t) => shoot(t, 'home_empty', empty: true));
  testWidgets('roster', (t) => shoot(t, 'roster', tab: 1, height: 1500));
  testWidgets('history', (t) => shoot(t, 'history', tab: 2));
  testWidgets(
    'day',
    (t) => shoot(t, 'day', route: const DayView('d1'), height: 1300),
  );
  testWidgets(
    'scorer',
    (t) => shoot(t, 'scorer', route: const Scorer('d1', 'g2')),
  );
  testWidgets(
    'scorer_long',
    (t) =>
        shoot(t, 'scorer_long', route: const Scorer('d1', 'g2'), height: 2400),
  );
  testWidgets(
    'scorecard',
    (t) => shoot(t, 'scorecard', route: const Scorer('d1', 'g1'), height: 2200),
  );
  testWidgets(
    'report',
    (t) => shoot(t, 'report', route: const Report('d1'), height: 2400),
  );
  testWidgets(
    'profile',
    (t) => shoot(t, 'profile', route: const Profile('p1'), height: 1600),
  );
  testWidgets(
    'match_setup',
    (t) => shoot(t, 'match_setup', route: const MatchSetup('d1'), height: 1300),
  );
  testWidgets(
    'day_setup',
    (t) => shoot(t, 'day_setup', route: const DaySetup(), height: 1200),
  );
  testWidgets(
    'wicket_sheet',
    (t) => shoot(
      t,
      'wicket_sheet',
      route: const Scorer('d1', 'g2'),
      before: () async {
        await t.tap(find.text('Wicket'));
        await t.pumpAndSettle();
      },
    ),
  );
  testWidgets(
    'more_sheet',
    (t) => shoot(
      t,
      'more_sheet',
      route: const Scorer('d1', 'g2'),
      before: () async {
        await t.tap(find.text('More'));
        await t.pumpAndSettle();
      },
    ),
  );
  testWidgets(
    'ball_by_ball',
    (t) => shoot(
      t,
      'ball_by_ball',
      route: const Scorer('d1', 'g1'),
      height: 1900,
      before: () async {
        final tile = find.text('Ball by ball').last;
        await t.scrollUntilVisible(
          tile,
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await t.tap(tile);
        await t.pumpAndSettle();
        await t.drag(find.byType(Scrollable).first, const Offset(0, -900));
        await t.pumpAndSettle();
      },
    ),
  );
  testWidgets(
    'bowler_pick',
    (t) =>
        shoot(t, 'bowler_pick', route: const Scorer('d1', 'g3'), height: 1200),
  );

  Future<void> poster(WidgetTester t, String id, PosterFormat f) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = f.size;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    seed();
    assignPlayerAvatars(book.players);
    await t.pumpWidget(
      MaterialApp(
        theme: appTheme(),
        home: MatchPoster(
          match: matchIn(book.data, 'd1', id),
          day: dayIn(book.data, 'd1'),
          format: f,
        ),
      ),
    );
    await t.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await t.pumpAndSettle();
    await expectLater(
      find.byType(MatchPoster),
      matchesGoldenFile('out/poster_${id}_${f.name}.png'),
    );
  }

  for (final id in ['g1', 'g2']) {
    for (final f in PosterFormat.values) {
      testWidgets('poster $id ${f.name}', (t) => poster(t, id, f));
    }
  }
  testWidgets(
    'share_screen',
    (t) => shoot(t, 'share_screen', route: const ShareMatch('d1', 'g1')),
  );
}

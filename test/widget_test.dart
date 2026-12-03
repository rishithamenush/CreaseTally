import 'dart:convert';
import 'dart:io';

import 'package:creasetally/main.dart';
import 'package:creasetally/presentation/ui.dart';
import 'package:creasetally/domain/cricket.dart';
import 'package:flutter/material.dart' hide Card;
import 'package:creasetally/presentation/reports.dart';
import 'package:creasetally/domain/unnamed_opposition.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image/image.dart' as image;

class _PhotoPicker extends FilePicker {
  _PhotoPicker(this.file);
  final PlatformFile file;

  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    bool allowCompression = true,
    int compressionQuality = 30,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async {
    expect(type, FileType.image);
    return FilePickerResult([file]);
  }
}

void main() {
  testWidgets('Player photos can be added, shown in both views and removed', (
    t,
  ) async {
    final before = book.data;
    addTearDown(() => book.data = before);
    book.data = {
      'club': 'Club',
      'players': [
        {'id': 'p1', 'name': 'Alex Smith', 'nickname': '', 'archived': false},
      ],
      'days': <RowData>[],
    };
    final directory = Directory.systemTemp.createTempSync('player-photo-');
    addTearDown(() => directory.deleteSync(recursive: true));
    final photo = File('${directory.path}/photo.png');
    photo.writeAsBytesSync(
      image.encodePng(
        image.fillRect(
          image.Image(width: 400, height: 300),
          x1: 245,
          y1: 35,
          x2: 305,
          y2: 260,
          color: image.ColorRgb8(146, 85, 58),
        ),
      ),
    );
    try {
      final originalPicker = FilePicker.platform;
      addTearDown(() => FilePicker.platform = originalPicker);
    } on Error {
      // Some headless runners do not register platform plugins.
    }
    FilePicker.platform = _PhotoPicker(
      PlatformFile(
        path: photo.path,
        name: 'photo.png',
        size: photo.lengthSync(),
      ),
    );
    await t.pumpWidget(const CreaseTally(memory: true));
    await t.pumpAndSettle();

    Future<void> press(Finder target) async {
      await t.tap(target);
      await t.pumpAndSettle();
    }

    Finder avatarPhoto() => find.descendant(
      of: find.byType(PlayerAvatar),
      matching: find.byType(Image),
    );
    // Photos are shown through a ResizeImage so they decode at display size.
    ImageProvider displayedPhoto() =>
        (t.widget<Image>(avatarPhoto()).image as ResizeImage).imageProvider;
    void expectDefaultPortrait() {
      final portrait = t.widget<SvgPicture>(
        find.descendant(
          of: find.byType(PlayerAvatar),
          matching: find.byType(SvgPicture),
        ),
      );
      final loader = portrait.bytesLoader as SvgAssetLoader;
      expect(loader.assetName, 'assets/art/default-player.svg');
    }

    await press(find.text('Roster'));
    expectDefaultPortrait();
    await press(find.text('Alex Smith'));
    expectDefaultPortrait();
    await press(find.text('Edit player'));
    await t.runAsync(() => t.tap(find.text('Add photo')));
    for (
      var attempt = 0;
      attempt < 50 && find.text('Change photo').evaluate().isEmpty;
      attempt++
    ) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await t.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('Change photo'), findsOneWidget);
    await press(find.text('Save player'));
    final saved = image.decodeJpg(base64Decode(book.players.single['photo']));
    expect([saved!.width, saved.height], [240, 240]);
    expect(saved.getPixel(0, 0).g, closeTo(244, 3));
    expect(saved.getPixel(120, 120).r, closeTo(146, 3));
    expect(displayedPhoto(), isA<MemoryImage>());
    await t.pageBack();
    await t.pumpAndSettle();
    expect(displayedPhoto(), isA<MemoryImage>());
    await press(find.text('Alex Smith'));
    await press(find.text('Edit player'));
    await press(find.byTooltip('Remove photo'));
    await press(find.text('Save player'));
    expect(book.players.single.containsKey('photo'), isFalse);
    expectDefaultPortrait();
    expect(t.takeException(), isNull);
  });

  testWidgets('Empty match centre opens squad setup', (t) async {
    await t.pumpWidget(const CreaseTally(memory: true));
    await t.pumpAndSettle();
    expect(find.text('Get started'), findsOneWidget);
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
    expect(find.text('Green v Gold'), findsOneWidget);
    expect(find.byKey(const ValueKey('facing:Alex')), findsOneWidget);
    for (final score in ['2', '4', '6', '0', '1', '6']) {
      await press(find.widgetWithText(FilledButton, score));
      if (score == '1') {
        expect(find.byKey(const ValueKey('facing:Fury')), findsOneWidget);
        expect(find.byKey(const ValueKey('facing:Alex')), findsNothing);
      }
    }
    expect(find.text('19/0'), findsWidgets);
    expect(find.text('Innings break'), findsWidgets);
    await press(find.text('Undo last delivery'));
    await press(find.text('Undo delivery'));
    await press(find.widgetWithText(FilledButton, '6'));
    await press(find.text('Start chase · Target 20'));
    await press(find.text('Start scoring'));
    await press(find.widgetWithText(FilledButton, 'Wicket'));
    await press(find.text('Save delivery'));
    await press(find.text('Confirm result'));
    expect(find.text('Match scorecard'), findsOneWidget);
    final m = rows(book.days.single['matches']).single;
    expect(m['state'], 'Confirmed');
    expect(resultText(m, cards(m)), 'Green won by 19 runs');
    expect(find.text('Green won by 19 runs'), findsOneWidget);
    expect(find.text('0/1'), findsWidgets);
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
    Finder leader(String award) =>
        find.ancestor(of: find.text(award), matching: find.byType(Surface));
    for (final (award, name, value) in [
      ('Most runs', 'Alex', '6'),
      ('Most wickets', 'Rishitha', '2'),
    ]) {
      expect(
        find.descendant(of: leader(award), matching: find.text(name)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: leader(award), matching: find.text(value)),
        findsOneWidget,
      );
    }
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
    await press(find.byTooltip('Player options').first);
    await press(find.text('Delete player'));
    await press(find.text('Delete'));
    expect(book.roster.length, 3);
    expect(book.name('Alex'), 'Alex');
    expect(records(book.days, squad, matchday: true)['Alex']!.runs, 2);
    await press(find.text('History'));
    await press(find.byTooltip('Delete matchday'));
    await press(find.text('Delete'));
    expect(book.days, isEmpty);
    expect(book.roster.length, 3);
    await press(find.text('Settings'));
    await t.ensureVisible(find.text('Recently deleted'));
    await t.pumpAndSettle();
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

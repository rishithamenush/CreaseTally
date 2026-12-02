import 'dart:convert';

import 'package:creasetally/domain/cricket.dart';
import 'package:creasetally/domain/scorebook.dart';
import 'package:creasetally/presentation/player_photo.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('creasetally/portrait');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test(
    'Roster assignments survive reordering, deletion, renaming and older backups',
    () {
      final players = <RowData>[
        {'id': 'old', 'avatarSlot': 1},
        {'id': 'new'},
        {'id': 'another'},
        {'id': 'duplicate', 'avatarSlot': 1},
      ];
      assignPlayerAvatars(players);
      expect(players.map((p) => p['avatarSlot']), [1, 0, 2, 3]);
      final keeper = players.last..['name'] = 'New nickname';
      players.removeAt(1);
      assignPlayerAvatars(players.reversed.toList());
      expect(keeper['avatarSlot'], 3);
      expect(nextAvatarSlot(players), 0);
    },
  );

  test(
    'An off-center player is framed against mint using a lower-resolution native mask',
    () async {
      final photo = image.Image(width: 240, height: 120);
      for (final p in photo) {
        final player = p.x >= 165 && p.x < 195 && p.y >= 20 && p.y < 95;
        p.setRgb(player ? 140 : p.x, player ? 85 : p.y, player ? 60 : 195);
      }
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'personMask');
        final input = image.decodeJpg(call.arguments as Uint8List)!;
        expect([input.width, input.height], [240, 120]);
        final alpha = Uint8List(48 * 24);
        for (var y = 4; y < 19; y++) {
          alpha.fillRange(y * 48 + 33, y * 48 + 39, 255);
        }
        return {'width': 48, 'height': 24, 'alpha': alpha};
      });
      final jpeg = image.decodeJpg(
        base64Decode(await preparePlayerPhoto(image.encodeJpg(photo))),
      )!;
      expect(jpeg.getPixel(0, 0).g, closeTo(244, 3));
      expect(jpeg.getPixel(120, 120).r, closeTo(140, 4));
    },
  );

  test(
    'Transparent cutouts preserve the subject without a second segmentation pass',
    () async {
      final photo = image.Image(width: 130, height: 100, numChannels: 4);
      image.fillRect(
        photo,
        x1: 76,
        y1: 10,
        x2: 104,
        y2: 90,
        color: image.ColorRgba8(80, 70, 100, 255),
      );
      messenger.setMockMethodCallHandler(
        channel,
        (_) async => fail('Cutout was already transparent'),
      );
      final jpeg = image.decodeJpg(
        base64Decode(await preparePlayerPhoto(image.encodePng(photo))),
      )!;
      expect(jpeg.getPixel(0, 0).g, closeTo(244, 3));
      expect(jpeg.getPixel(120, 120).r, closeTo(80, 4));
    },
  );

  test('Reject a photo when the detector finds no foreground', () async {
    messenger.setMockMethodCallHandler(
      channel,
      (_) async => {'width': 1, 'height': 1, 'alpha': Uint8List(1)},
    );
    final photo = image.encodeJpg(image.Image(width: 40, height: 40));
    await expectLater(preparePlayerPhoto(photo), throwsFormatException);
  });
}

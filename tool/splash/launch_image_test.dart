// Renders the iOS launch image (the cream-framed logo) at 1x, 2x and 3x.
//
//   flutter test tool/splash/launch_image_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:creasetally/presentation/splash.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('launch image', (tester) async {
    final key = GlobalKey();
    await tester.pumpWidget(
      Center(
        child: RepaintBoundary(key: key, child: const SplashLogo()),
      ),
    );
    await tester.runAsync(
      () => Future.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    for (final (scale, suffix) in [(1.0, ''), (2.0, '@2x'), (3.0, '@3x')]) {
      final bytes = await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: scale);
        return image.toByteData(format: ui.ImageByteFormat.png);
      });
      File(
        'ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage$suffix.png',
      ).writeAsBytesSync(bytes!.buffer.asUint8List());
    }
  });
}

import 'dart:async';

import 'package:creasetally/presentation/motion.dart';

/// Runs before every test file: endless effects would keep the screen from
/// ever settling.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  ambientMotion = false;
  await testMain();
}

import 'package:flutter/material.dart';
import 'presentation/ui.dart';
import 'presentation/home.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const CreaseTally());
}

class CreaseTally extends StatelessWidget {
  final bool memory;
  const CreaseTally({super.key, this.memory = false});
  @override
  Widget build(BuildContext c) => MaterialApp(
    title: 'CreaseTally',
    debugShowCheckedModeBanner: false,
    scaffoldMessengerKey: messenger,
    theme: appTheme(),
    home: Home(memory: memory),
  );
}

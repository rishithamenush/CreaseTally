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
    theme: ThemeData(
      useMaterial3: true,
      splashFactory: InkRipple.splashFactory,
      colorScheme: ColorScheme.fromSeed(
        seedColor: green,
        primary: green,
        surface: paper,
      ),
      scaffoldBackgroundColor: paper,
      appBarTheme: const AppBarTheme(
        backgroundColor: paper,
        foregroundColor: ink,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w800,
          color: ink,
          letterSpacing: -.8,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    home: Home(memory: memory),
  );
}

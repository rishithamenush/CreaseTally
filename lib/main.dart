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
      fontFamily: 'Score Sans',
      dividerColor: line,
      navigationBarTheme: const NavigationBarThemeData(
        height: 68,
        indicatorColor: mint,
        backgroundColor: Colors.white,
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: ink,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: Colors.white,
        shape: panelShape,
      ),
      dataTableTheme: const DataTableThemeData(
        headingTextStyle: TextStyle(
          fontFamily: 'Score Sans',
          fontWeight: FontWeight.w700,
          color: green,
        ),
        dataTextStyle: TextStyle(fontFamily: 'Score Sans', color: ink),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: green,
          side: const BorderSide(color: line),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),

      splashFactory: InkRipple.splashFactory,
      colorScheme: ColorScheme.fromSeed(
        seedColor: green,
        primary: green,
        surface: paper,
        secondaryContainer: mint,
        onSecondaryContainer: ink,
      ),
      scaffoldBackgroundColor: paper,
      appBarTheme: const AppBarTheme(
        backgroundColor: paper,
        foregroundColor: ink,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: 'Score Slab',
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
        enabledBorder: OutlineInputBorder(
          borderSide: const BorderSide(color: line),
          borderRadius: BorderRadius.circular(12),
        ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    home: Home(memory: memory),
  );
}

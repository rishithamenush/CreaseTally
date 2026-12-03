import 'package:flutter/material.dart' hide Text;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'presentation/ui.dart';
import 'presentation/home.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // The native launch screen stays up while this small file is read.
  await language.load();
  runApp(const CreaseTally());
}

class CreaseTally extends StatelessWidget {
  final bool memory;
  const CreaseTally({super.key, this.memory = false});
  @override
  Widget build(BuildContext c) => ListenableBuilder(
    listenable: language,
    builder: (_, _) => MaterialApp(
      title: 'CreaseTally',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: messenger,
      theme: appTheme(),
      locale: Locale(language.value.code),
      supportedLocales: [for (final l in Language.values) Locale(l.code)],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Home(memory: memory),
    ),
  );
}

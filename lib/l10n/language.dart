import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'tr.dart';

export 'tr.dart';

/// Holds the interface language and remembers it on this device. It is a
/// device preference, so it lives beside the scorebook rather than in it and
/// does not travel with backups.
class LanguageController extends ChangeNotifier {
  LanguageController({this.persist = true});
  bool persist;
  Language get value => currentLanguage;

  Future<File> _file() async => File(
    '${await databaseFactory.getDatabasesPath()}/crease_tally_prefs.json',
  );

  Future<void> load() async {
    var language = Language.fromCode(
      PlatformDispatcher.instance.locale.languageCode,
    );
    if (persist) {
      try {
        final f = await _file();
        if (await f.exists()) {
          final saved = jsonDecode(await f.readAsString());
          language = Language.fromCode(saved['language'] as String?);
        }
      } catch (e) {
        debugPrint('Could not read preferences: $e');
      }
    }
    currentLanguage = language;
    notifyListeners();
  }

  Future<void> set(Language language) async {
    if (language == currentLanguage) {
      return;
    }
    currentLanguage = language;
    notifyListeners();
    if (persist) {
      try {
        final f = await _file();
        await f.parent.create(recursive: true);
        await f.writeAsString(jsonEncode({'language': language.code}));
      } catch (e) {
        debugPrint('Could not save preferences: $e');
      }
    }
  }
}

final language = LanguageController();

// Translation engine. English text is the key; Sinhala and Tamil tables map
// it to the shown text. Keys may hold placeholders such as
// "{team} need {runs} from {balls} balls" so composed lines translate too.
// A placeholder whose name starts with "t" ("{tKind}") is itself translated;
// one starting with "n" only matches a number or score.
import 'si.dart';
import 'ta.dart';

enum Language {
  en('en', 'English', 'English'),
  si('si', 'සිංහල', 'Sinhala'),
  ta('ta', 'தமிழ்', 'Tamil');

  const Language(this.code, this.nativeName, this.englishName);
  final String code, nativeName, englishName;

  static Language fromCode(String? code) =>
      values.firstWhere((l) => l.code == code, orElse: () => en);
}

/// The language the interface is shown in. Set through [LanguageController].
Language currentLanguage = Language.en;

final _tables = {Language.si: siStrings, Language.ta: taStrings};
final _compiled = <Language, _Table>{};
final _cache = <String, String>{};
Language? _cacheLanguage;
final _letters = RegExp(r'[A-Za-z]');

class _Template {
  _Template(this.pattern, this.names, this.output, this.weight);
  final RegExp pattern;
  final List<String> names;
  final String output;
  final int weight;
}

class _Table {
  _Table(Map<String, String> source) {
    final placeholder = RegExp(r'\{(\w+)\}');
    for (final MapEntry(:key, :value) in source.entries) {
      if (!placeholder.hasMatch(key)) {
        exact[key] = value;
        upper.putIfAbsent(key.toUpperCase(), () => value);
        continue;
      }
      final names = <String>[];
      var regex = '';
      var last = 0;
      for (final m in placeholder.allMatches(key)) {
        regex += RegExp.escape(key.substring(last, m.start));
        // {n…} holds a number or score such as 12, 4.2, 8/0 or 13*.
        // Other placeholders never run across a " · " or a line break, so
        // "HS 54 · 6 innings" splits into parts instead of one long match.
        regex += m.group(1)!.startsWith('n') ? r'(\d[\d.,/*]*)' : '([^·\n]+?)';
        names.add(m.group(1)!);
        last = m.end;
      }
      regex += RegExp.escape(key.substring(last));
      templates.add(
        _Template(
          RegExp('^$regex\$', dotAll: true),
          names,
          value,
          key.replaceAll(placeholder, '').length,
        ),
      );
    }
    // Most literal text first, so specific patterns beat general ones.
    templates.sort((a, b) => b.weight.compareTo(a.weight));
  }
  final exact = <String, String>{};
  final upper = <String, String>{};
  final templates = <_Template>[];
}

/// [text] in the current language, or unchanged when there is no
/// translation (names, scores and anything typed by the user).
String tr(String text) {
  final language = currentLanguage;
  if (language == Language.en || !_letters.hasMatch(text)) {
    return text;
  }
  if (_cacheLanguage != language) {
    _cache.clear();
    _cacheLanguage = language;
  }
  final cached = _cache[text];
  if (cached != null) {
    return cached;
  }
  final table = _compiled[language] ??= _Table(_tables[language]!);
  final result = _translate(table, text, 0);
  if (_cache.length > 3000) {
    _cache.clear();
  }
  return _cache[text] = result;
}

String _translate(_Table table, String text, int depth) {
  final direct = table.exact[text];
  if (direct != null) {
    return direct;
  }
  if (text == text.toUpperCase()) {
    final upper = table.upper[text];
    if (upper != null) {
      return upper;
    }
  }
  if (depth > 3) {
    return text;
  }
  for (final t in table.templates) {
    final m = t.pattern.firstMatch(text);
    if (m == null) {
      continue;
    }
    var out = t.output;
    for (final (i, name) in t.names.indexed) {
      final value = m.group(i + 1)!;
      out = out.replaceAll(
        '{$name}',
        name.startsWith('t') ? _translate(table, value, depth + 1) : value,
      );
    }
    return out;
  }
  for (final separator in const ['\n', '  ·  ', ' · ', ' — ']) {
    if (text.contains(separator)) {
      return text
          .split(separator)
          .map((part) => _translate(table, part, depth + 1))
          .join(separator);
    }
  }
  final trimmed = text.trim();
  if (trimmed != text && trimmed.isNotEmpty) {
    return text.replaceFirst(trimmed, _translate(table, trimmed, depth + 1));
  }
  return text;
}

const _monthsEn = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];
const _monthsSi = [
  'ජන',
  'පෙබ',
  'මාර්තු',
  'අප්‍රේල්',
  'මැයි',
  'ජූනි',
  'ජූලි',
  'අගෝ',
  'සැප්',
  'ඔක්',
  'නොවැ',
  'දෙසැ',
];
const _monthsTa = [
  'ஜன.',
  'பிப்.',
  'மார்.',
  'ஏப்.',
  'மே',
  'ஜூன்',
  'ஜூலை',
  'ஆக.',
  'செப்.',
  'அக்.',
  'நவ.',
  'டிச.',
];

/// Short month name, such as "Dec", in the current language.
String monthShort(int month) => switch (currentLanguage) {
  Language.en => _monthsEn[month - 1],
  Language.si => _monthsSi[month - 1],
  Language.ta => _monthsTa[month - 1],
};

const _weekdaysEn = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];
const _weekdaysSi = [
  'සඳුදා',
  'අඟහරුවාදා',
  'බදාදා',
  'බ්‍රහස්පතින්දා',
  'සිකුරාදා',
  'සෙනසුරාදා',
  'ඉරිදා',
];
const _weekdaysTa = [
  'திங்கள்',
  'செவ்வாய்',
  'புதன்',
  'வியாழன்',
  'வெள்ளி',
  'சனி',
  'ஞாயிறு',
];

String weekdayName(int weekday) => switch (currentLanguage) {
  Language.en => _weekdaysEn[weekday - 1],
  Language.si => _weekdaysSi[weekday - 1],
  Language.ta => _weekdaysTa[weekday - 1],
};

/// "Dec 3, 2026" in English, with the local order in Sinhala and Tamil.
String formatDate(DateTime d) => switch (currentLanguage) {
  Language.en => '${_monthsEn[d.month - 1]} ${d.day}, ${d.year}',
  Language.si => '${d.year} ${_monthsSi[d.month - 1]} ${d.day}',
  Language.ta => '${d.day} ${_monthsTa[d.month - 1]} ${d.year}',
};

const _monthsFullEn = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];
const _monthsFullSi = [
  'ජනවාරි',
  'පෙබරවාරි',
  'මාර්තු',
  'අප්‍රේල්',
  'මැයි',
  'ජූනි',
  'ජූලි',
  'අගෝස්තු',
  'සැප්තැම්බර්',
  'ඔක්තෝබර්',
  'නොවැම්බර්',
  'දෙසැම්බර්',
];
const _monthsFullTa = [
  'ஜனவரி',
  'பிப்ரவரி',
  'மார்ச்',
  'ஏப்ரல்',
  'மே',
  'ஜூன்',
  'ஜூலை',
  'ஆகஸ்ட்',
  'செப்டம்பர்',
  'அக்டோபர்',
  'நவம்பர்',
  'டிசம்பர்',
];

/// "December 2026", used for month headings.
String monthYear(DateTime d) => switch (currentLanguage) {
  Language.en => '${_monthsFullEn[d.month - 1]} ${d.year}',
  Language.si => '${d.year} ${_monthsFullSi[d.month - 1]}',
  Language.ta => '${_monthsFullTa[d.month - 1]} ${d.year}',
};

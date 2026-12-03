// Times one scored ball against a full season, the hot path of the app.
//
//   flutter test tool/bench/change_bench_test.dart
import 'package:creasetally/application/book.dart';
import 'package:creasetally/data/sqlite_scorebook_repository.dart';
import 'package:creasetally/domain/cricket.dart';
import 'package:creasetally/domain/scorebook.dart';
import 'package:creasetally/presentation/ui.dart' show book;
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../screens/screens_test.dart' as h;

void main() {
  test('one ball in a 40-matchday season', () async {
    sqfliteFfiInit();
    final balls =
        '1 0 4 1 0 2 W 1 1 0 6 1 0 0 2 1 wd 4 1 0 1 1 0 2 0 4 1 W 1 0 1 1 0 0 1 4 1 0 2 1 0 1 6 0 1 1 0 2 0 1 4 0 1 1 W 0 1 2 1 0 1 0 0 4 1 1 0 1 2 0 6 1 0 0 1 1 0 4 1 0 1 1 0 2 1 0 0 1 1 W 0 1 4 1 0 1 1 0 2 1 0 6 1 0 1 1 0 0 1 4 1 0 1 2 1 0 1 1'
            .split(' ');
    h.seed();
    book.data = clone(book.data);
    final days = rows(book.data['days']);
    for (var d = 0; d < 40; d++) {
      days.add({
        'id': 'bd$d',
        'name': 'Week $d',
        'date': '2026-01-01',
        'closed': true,
        'squad': h.names.keys.toList(),
        'matches': [
          for (var g = 0; g < 6; g++) h.game('b$d-$g', 25, 'Live', [balls]),
        ],
      });
    }
    final events = days
        .expand((d) => rows(d['matches']))
        .expand((m) => rows(m['innings']))
        .fold<int>(0, (n, i) => n + rows(i['events']).length);
    final repo = SqliteScorebookRepository(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
    final b = Book(repo)..data = book.data;
    await b.open();
    final sw = Stopwatch();
    final parts = <String, int>{};
    void time(String k, void Function() f) {
      final s = Stopwatch()..start();
      f();
      parts[k] = (parts[k] ?? 0) + s.elapsedMicroseconds;
    }

    for (var i = 0; i < 10; i++) {
      time('clone', () => clone(b.data));
      time('validate', () => validateBook(b.data));
      sw.start();
      await b.change((d) => d['club'] = 'Club $i');
      sw.stop();
    }
    // ignore: avoid_print
    print(
      '$events events · change ${sw.elapsedMilliseconds / 10} ms · '
      '${parts.map((k, v) => MapEntry(k, '${v / 10000} ms'))}',
    );
  });
}

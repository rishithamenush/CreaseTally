import 'dart:convert';
import 'dart:typed_data';
import 'package:sqflite/sqflite.dart';
import '../application/scorebook_repository.dart';
import '../domain/cricket.dart';

class SqliteScorebookRepository implements ScorebookRepository {
  SqliteScorebookRepository({this.factory, this.path});
  final DatabaseFactory? factory;
  final String? path;
  Database? db;
  // The pages as last read or written, so a commit only rewrites the pages
  // that changed. A scored ball normally touches just the last page or two.
  List<Uint8List>? _pages;
  @override
  Future<void> open(RowData initial) async {
    final engine = factory ?? databaseFactory;
    db = await engine.openDatabase(
      path ?? '${await engine.getDatabasesPath()}/crease_tally.db',
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) async {
          await db.execute(
            'CREATE TABLE book (id INTEGER PRIMARY KEY, revision INTEGER NOT NULL)',
          );
          await db.execute(
            'CREATE TABLE pages (part INTEGER PRIMARY KEY, payload BLOB NOT NULL)',
          );
          await db.insert('book', {'id': 1, 'revision': 0});
          await writePages(db, splitPages(initial));
        },
      ),
    );
  }

  @override
  Future<({int revision, RowData data})> read() => db!.transaction((txn) async {
    final record = (await txn.query('book')).single;
    final pages = [
      for (final row in await txn.query('pages', orderBy: 'part'))
        row['payload'] as Uint8List,
    ];
    final bytes = BytesBuilder(copy: false);
    pages.forEach(bytes.add);
    final loaded = jsonDecode(utf8.decode(bytes.takeBytes())) as RowData;
    _pages = pages;
    return (revision: record['revision'] as int, data: loaded);
  });
  @override
  Future<bool> commit(int expectedRevision, RowData replacement) async {
    final pages = splitPages(replacement);
    final previous = _pages;
    _pages = null;
    final saved = await db!.transaction((txn) async {
      final count = await txn.update(
        'book',
        {'revision': expectedRevision + 1},
        where: 'id = 1 AND revision = ?',
        whereArgs: [expectedRevision],
      );
      if (count == 1) {
        await writePages(txn, pages, previous);
      }
      return count == 1;
    });
    // Only trust the page copy once the transaction has committed.
    _pages = saved ? pages : previous;
    return saved;
  }

  @override
  Future<void> close() async {
    if (db?.isOpen == true) {
      await db!.close();
    }
  }
}

const _pageSize = 256 * 1024;

// Small rows keep long-running club histories below Android cursor-window limits.
List<Uint8List> splitPages(RowData data) {
  final bytes = utf8.encode(jsonEncode(data));
  return [
    for (var start = 0; start < bytes.length; start += _pageSize)
      Uint8List.sublistView(
        bytes,
        start,
        (start + _pageSize).clamp(0, bytes.length),
      ),
  ];
}

/// Writes [pages], skipping any that match [previous] (what is stored now).
Future<void> writePages(
  DatabaseExecutor db,
  List<Uint8List> pages, [
  List<Uint8List>? previous,
]) async {
  final batch = db.batch();
  if (previous == null) {
    batch.delete('pages');
  } else if (previous.length > pages.length) {
    batch.delete('pages', where: 'part >= ?', whereArgs: [pages.length]);
  }
  for (final (part, payload) in pages.indexed) {
    if (previous != null &&
        part < previous.length &&
        _same(previous[part], payload)) {
      continue;
    }
    batch.insert('pages', {
      'part': part,
      'payload': payload,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }
  await batch.commit(noResult: true);
}

bool _same(Uint8List a, Uint8List b) {
  if (a.length != b.length) {
    return false;
  }
  // Compare eight bytes at a time where the views allow it.
  if (a.offsetInBytes % 8 == 0 && b.offsetInBytes % 8 == 0) {
    final wa = a.buffer.asUint64List(a.offsetInBytes, a.length ~/ 8);
    final wb = b.buffer.asUint64List(b.offsetInBytes, b.length ~/ 8);
    for (var i = 0; i < wa.length; i++) {
      if (wa[i] != wb[i]) {
        return false;
      }
    }
    for (var i = wa.length * 8; i < a.length; i++) {
      if (a[i] != b[i]) {
        return false;
      }
    }
    return true;
  }
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) {
      return false;
    }
  }
  return true;
}

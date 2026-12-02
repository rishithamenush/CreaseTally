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
          await writePages(db, initial);
        },
      ),
    );
  }

  @override
  Future<({int revision, RowData data})> read() => db!.transaction((txn) async {
    final record = (await txn.query('book')).single;
    final pages = await txn.query('pages', orderBy: 'part');
    final bytes = pages
        .expand<int>((row) => (row['payload'] as Uint8List))
        .toList();
    final loaded = jsonDecode(utf8.decode(bytes)) as RowData;
    return (revision: record['revision'] as int, data: loaded);
  });
  @override
  Future<bool> commit(int expectedRevision, RowData replacement) =>
      db!.transaction((txn) async {
        final count = await txn.update(
          'book',
          {'revision': expectedRevision + 1},
          where: 'id = 1 AND revision = ?',
          whereArgs: [expectedRevision],
        );
        if (count == 1) {
          await writePages(txn, replacement);
        }
        return count == 1;
      });
  @override
  Future<void> close() async {
    if (db?.isOpen == true) {
      await db!.close();
    }
  }
}

// Small rows keep long-running club histories below Android cursor-window limits.
Future<void> writePages(DatabaseExecutor db, RowData data) async {
  final bytes = utf8.encode(jsonEncode(data));
  const block = 256 * 1024;
  final batch = db.batch()..delete('pages');
  for (var start = 0; start < bytes.length; start += block) {
    batch.insert('pages', {
      'part': start ~/ block,
      'payload': Uint8List.sublistView(
        bytes,
        start,
        (start + block).clamp(0, bytes.length),
      ),
    });
  }
  await batch.commit(noResult: true);
}

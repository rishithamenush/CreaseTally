import '../domain/deletion.dart';
import '../domain/unnamed_opposition.dart';
import 'package:flutter/foundation.dart';
import '../domain/cricket.dart';
import '../domain/scorebook.dart';
import 'scorebook_repository.dart';

class Book extends ChangeNotifier {
  RowData data = {
    'club': 'My club',
    'players': <RowData>[],
    'days': <RowData>[],
  };
  Book(this.repository);
  final ScorebookRepository repository;
  bool _opened = false;
  int revision = 0;
  bool busy = false;
  List<RowData> get players => rows(data['players']);
  Iterable<RowData> get roster => players.where((p) => p['deleted'] != true);
  List<RowData> get days => rows(data['days']);
  String name(String id) {
    if (id.isEmpty) {
      return 'Awaiting player';
    }
    if (isUnnamedOpponent(id)) {
      return opponentLabel(id);
    }
    final p = players.firstWhere((p) => p['id'] == id);
    return p['nickname'] == '' ? p['name'] : '${p['name']} (${p['nickname']})';
  }

  Future<void> open() async {
    await repository.open(data);
    await reload();
    _opened = true;
    await cleanTrash();
  }

  Future<void> reload() async {
    final saved = await repository.read();
    validateBook(saved.data);
    assignPlayerAvatars(rows(saved.data['players']));
    sealMatches(saved.data);
    data = saved.data;
    revision = saved.revision;
    notifyListeners();
  }

  Future<void> cleanTrash() async {
    if (!busy &&
        deletedItems(
          data,
        ).any((e) => !DateTime.now().toUtc().isBefore(expiresAt(e)))) {
      await change((_) {});
    }
  }

  Future<void> change(void Function(RowData) edit) async {
    if (busy) {
      throw StateError('A save is already in progress');
    }
    busy = true;
    notifyListeners();
    try {
      final draft = clone(data);
      edit(draft);
      purgeExpired(draft);
      validateBook(draft);
      assignPlayerAvatars(rows(draft['players']));
      if (_opened && !await repository.commit(revision, draft)) {
        await reload();
        throw StateError(
          'Scorebook updated. Review the current score and retry.',
        );
      }
      sealMatches(draft);
      data = draft;
      revision++;
    } finally {
      busy = false;
      notifyListeners();
    }
  }
}

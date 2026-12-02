import '../domain/cricket.dart';

abstract interface class ScorebookRepository {
  Future<void> open(RowData initial);
  Future<({int revision, RowData data})> read();
  Future<bool> commit(int expectedRevision, RowData replacement);
  Future<void> close();
}

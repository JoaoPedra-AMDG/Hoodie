import 'package:sqlite3/sqlite3.dart' as sqlite;

abstract class ThreadsStore {
  Future<List<Map<String, dynamic>>> select(
    String sql, [
    List<Object?> args = const [],
  ]);
  Future<void> execute(String sql, [List<Object?> args = const []]);
  Future<void> close();
}

class SqliteStore implements ThreadsStore {
  final sqlite.Database db;
  SqliteStore(this.db);
  @override
  Future<List<Map<String, dynamic>>> select(
    String sql, [
    List<Object?> args = const [],
  ]) async =>
      db.select(sql, args).map((r) => Map<String, dynamic>.from(r)).toList();
  @override
  Future<void> execute(String sql, [List<Object?> args = const []]) async =>
      db.execute(sql, args);
  @override
  Future<void> close() async => db.dispose();
}

import 'package:postgres/postgres.dart';
import 'store.dart';

/// Server-side adapter for the Seven Threads Supabase schema.
class PostgresStore implements ThreadsStore {
  final Pool pool;
  PostgresStore(String url) : pool = Pool.withUrl(url);

  static String statement(String sql) {
    var index = 0;
    return sql
        .replaceAllMapped(RegExp(r'\?'), (_) => '\$${++index}')
        .replaceAllMapped(
          RegExp(
            r'\b(FROM|JOIN|INTO|UPDATE)\s+(people|contributions|sessions)\b',
            caseSensitive: false,
          ),
          (m) => '${m[1]} seven_threads.${m[2]}',
        );
  }

  static List<Object?> parameters(String sql, List<Object?> args) {
    final values = List<Object?>.from(args);
    if (sql.startsWith('INSERT INTO contributions')) {
      values[7] = DateTime.parse(values[7] as String);
      values[8] = DateTime.parse(values[8] as String);
    } else if (sql.startsWith('UPDATE contributions')) {
      values[2] = DateTime.parse(values[2] as String);
    }
    return values;
  }

  @override
  Future<List<Map<String, dynamic>>> select(
    String sql, [
    List<Object?> args = const [],
  ]) async {
    final result = await pool.execute(
      statement(sql),
      parameters: parameters(sql, args),
    );
    return result
        .map(
          (r) => r.toColumnMap().map(
            (key, value) => MapEntry(
              key,
              value is DateTime ? value.toUtc().toIso8601String() : value,
            ),
          ),
        )
        .toList();
  }

  @override
  Future<void> execute(String sql, [List<Object?> args = const []]) async {
    await pool.execute(statement(sql), parameters: parameters(sql, args));
  }

  @override
  Future<void> close() => pool.close();
}

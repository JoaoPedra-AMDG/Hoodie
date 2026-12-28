import 'dart:io';
import 'package:seven_threads_server/postgres_store.dart';

void check(bool condition, String message) {
  if (!condition) throw StateError(message);
}

void main() {
  final query = PostgresStore.statement(
    '''SELECT p.*, COUNT(c.id) AS contribution_count
    FROM people p LEFT JOIN contributions c ON c.recipient_id = p.id
    WHERE p.id <> ? GROUP BY p.id ORDER BY p.name''',
  );
  check(query.contains('FROM seven_threads.people p'), 'People table');
  check(
    query.contains('JOIN seven_threads.contributions c'),
    'Contributions table',
  );
  check(query.contains(r'p.id <> $1'), 'Positional parameter');
  check(
    PostgresStore.statement('INSERT INTO sessions VALUES (?, ?)') ==
        r'INSERT INTO seven_threads.sessions VALUES ($1, $2)',
    'Insert parameters',
  );
  final timestamp = '2026-12-28T12:00:00.000Z';
  final inserted =
      PostgresStore.parameters('INSERT INTO contributions VALUES', [
        'id',
        'author',
        'recipient',
        'message',
        'text',
        null,
        'not_applicable',
        timestamp,
        timestamp,
      ]);
  check(
    inserted[7] is DateTime && inserted[8] is DateTime,
    'Insert timestamps',
  );
  final updated = PostgresStore.parameters('UPDATE contributions SET', [
    'text',
    null,
    timestamp,
  ]);
  check(updated[2] is DateTime, 'Update timestamp');
  stdout.writeln('Passed: PostgreSQL query conversion and timestamps.');
}

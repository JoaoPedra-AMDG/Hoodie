import 'dart:convert';
import 'dart:io';
import 'package:sqlite3/sqlite3.dart';
import 'package:seven_threads_server/app.dart';
import 'package:seven_threads_server/postgres_store.dart';
import 'package:seven_threads_server/store.dart';

Future<void> main() async {
  final env = Platform.environment;
  final demo = env['DEMO_MODE'] == 'true';
  final ids = ['troy', 'jude', 'joao', 'bella', 'clara', 'gianna', 'rosa'];
  final codes =
      demo
          ? {for (final id in ids) id: id}
          : Map<String, String>.from(
            jsonDecode(env['PARTICIPANT_CODES'] ?? '{}') as Map,
          );
  final organizer = env['ORGANIZER_CODE'] ?? (demo ? 'organizer' : '');
  if (ids.any((id) => (codes[id] ?? '').isEmpty) ||
      organizer.isEmpty ||
      {...ids.map((id) => codes[id]), organizer}.length != ids.length + 1) {
    stderr.writeln(
      'Set distinct participant and organizer codes, or enable DEMO_MODE locally.',
    );
    exitCode = 1;
    return;
  }
  final serverRoot = File.fromUri(Platform.script).parent.parent;
  final ThreadsStore store;
  final databaseUrl = env['DATABASE_URL'];
  if (databaseUrl != null && databaseUrl.isNotEmpty) {
    store = PostgresStore(databaseUrl);
    await store.select('SELECT 1');
    await store.select('SELECT * FROM people LIMIT 0');
    await store.select('SELECT * FROM contributions LIMIT 0');
    await store.select('SELECT * FROM sessions LIMIT 0');
  } else {
    final dbFile = File(env['DATABASE_PATH'] ?? 'data/seven_threads.sqlite');
    dbFile.parent.createSync(recursive: true);
    final db = sqlite3.open(dbFile.path);
    ThreadsServer.migrate(db, Directory('${serverRoot.path}/migrations'));
    store = SqliteStore(db);
  }
  final app = ThreadsServer.withStore(
    store,
    codes: codes,
    organizerCode: organizer,
    webRoot: Directory(
      env['WEB_ROOT'] ?? '${serverRoot.parent.path}/build/web',
    ),
    devOrigin: env['DEV_ORIGIN'],
  );
  final server = await HttpServer.bind(
    InternetAddress.anyIPv4,
    int.parse(env['PORT'] ?? '8080'),
  );
  stdout.writeln('Seven Threads listening on port ${server.port}');
  await for (final request in server) {
    app.handle(request);
  }
}

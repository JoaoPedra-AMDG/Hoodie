import 'dart:convert';
import 'dart:io';
import 'package:sqlite3/sqlite3.dart';
import 'package:seven_threads_server/app.dart';
import 'package:seven_threads_server/artwork.dart';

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
  final dbFile = File(env['DATABASE_PATH'] ?? 'data/seven_threads.sqlite');
  dbFile.parent.createSync(recursive: true);
  final db = sqlite3.open(dbFile.path);
  final serverRoot = File.fromUri(Platform.script).parent.parent;
  ThreadsServer.migrate(db, Directory('${serverRoot.path}/migrations'));
  final app = ThreadsServer(
    db,
    codes: codes,
    organizerCode: organizer,
    artwork: ArtworkService(
      apiKey: env['OPENAI_API_KEY'],
      model: env['OPENAI_MODEL'] ?? 'gpt-4.1-mini',
    ),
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
    // Requests may wait on illustration generation without blocking other requests.
    app.handle(request);
  }
}

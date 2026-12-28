import 'dart:convert';
import 'dart:io';
import 'package:sqlite3/sqlite3.dart';
import 'package:seven_threads_server/app.dart';
import 'package:seven_threads_server/postgres_store.dart';
import 'package:seven_threads_server/store.dart';

void check(bool condition, String message) {
  if (!condition) throw StateError(message);
}

Future<void> main() async {
  final db = sqlite3.openInMemory();
  final root = File.fromUri(Platform.script).parent.parent;
  ThreadsServer.migrate(db, Directory('${root.path}/migrations'));
  ThreadsServer.migrate(db, Directory('${root.path}/migrations'));
  final ids = ['troy', 'jude', 'joao', 'bella', 'clara', 'gianna', 'rosa'];
  final testUrl = Platform.environment['TEST_DATABASE_URL'];
  final ThreadsStore store;
  if (testUrl != null && testUrl.isNotEmpty) {
    db.dispose();
    store = PostgresStore(testUrl);
    final counts = await store.select(
      'SELECT COUNT(*) AS total FROM contributions',
    );
    check(counts.first['total'] == 0, 'Use a fresh disposable test database.');
  } else {
    store = SqliteStore(db);
  }
  final app = ThreadsServer.withStore(
    store,
    codes: {for (final id in ids) id: id},
    organizerCode: 'organizer-test',
  );
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  final subscription = server.listen(app.handle);
  final client = HttpClient();
  Future<dynamic> call(
    String method,
    String path, {
    String? token,
    Map? data,
    int status = 200,
  }) async {
    final req = await client.openUrl(
      method,
      Uri.parse('http://127.0.0.1:${server.port}/api$path'),
    );
    if (token != null) req.headers.set('Authorization', 'Bearer $token');
    if (data != null) {
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode(data));
    }
    final response = await req.close();
    final result = jsonDecode(await utf8.decoder.bind(response).join());
    check(
      response.statusCode == status,
      '$method $path: ${response.statusCode} $result',
    );
    return result;
  }

  try {
    final tokens = <String, String>{};
    for (final id in ids) {
      final result = await call(
        'POST',
        '/session',
        data: {'person_id': id, 'code': id},
      );
      tokens[id] = result['token'] as String;
      final dashboard =
          await call('GET', '/dashboard', token: tokens[id]) as List;
      check(
        dashboard.length == 6 && dashboard.every((p) => p['id'] != id),
        'Own card visible: $id',
      );
      await call('GET', '/people/$id/entries', token: tokens[id], status: 404);
      await call(
        'POST',
        '/contributions',
        token: tokens[id],
        status: 400,
        data: {'recipient_id': id, 'entry_type': 'message', 'content': 'Self'},
      );
    }
    for (var i = 0; i < ids.length; i++) {
      final author = ids[i], recipient = ids[(i + 1) % ids.length];
      final token = tokens[author];
      final message = await call(
        'POST',
        '/contributions',
        token: token,
        status: 201,
        data: {
          'recipient_id': recipient,
          'entry_type': 'message',
          'content': '  A memory from $author  ',
        },
      );
      final image = await call(
        'POST',
        '/contributions',
        token: token,
        status: 201,
        data: {
          'recipient_id': recipient,
          'entry_type': 'image',
          'content': 'A flower',
        },
      );
      check(image['generation_status'] == 'pending', 'Image should be pending');
      await call(
        'PUT',
        '/contributions/${message['id']}',
        token: token,
        data: {
          'recipient_id': recipient,
          'entry_type': 'message',
          'content': 'Edited memory',
        },
      );
      await call(
        'PUT',
        '/contributions/${message['id']}',
        token: tokens[ids[(i + 2) % ids.length]],
        status: 404,
        data: {
          'recipient_id': recipient,
          'entry_type': 'message',
          'content': 'Other edit',
        },
      );
    }
    for (final id in ids) {
      final dashboard =
          await call('GET', '/dashboard', token: tokens[id]) as List;
      check(
        dashboard.every((p) => p['id'] != id && p['contribution_count'] == 2),
        'Count or privacy mismatch: $id',
      );
      for (final card in dashboard) {
        final entries =
            await call(
                  'GET',
                  '/people/${card['id']}/entries',
                  token: tokens[id],
                )
                as List;
        check(
          entries.length == 2 && entries.every((e) => e['recipient_id'] != id),
          'Entry privacy mismatch',
        );
      }
      await call('GET', '/organizer/export', token: tokens[id], status: 401);
    }
    final organizer = await call(
      'POST',
      '/organizer/session',
      data: {'code': 'organizer-test'},
    );
    final exported =
        await call(
              'GET',
              '/organizer/export',
              token: organizer['token'] as String,
            )
            as List;
    check(
      exported.length == 7 &&
          exported.every((p) => (p['entries'] as List).length == 2),
      'Export mismatch',
    );
    await call(
      'POST',
      '/contributions',
      token: tokens['troy'],
      status: 201,
      data: {
        'recipient_id': 'jude',
        'entry_type': 'image',
        'content': 'Unavailable',
      },
    );
    final pendingEntries =
        await call('GET', '/people/jude/entries', token: tokens['troy'])
            as List;
    check(
      pendingEntries.any(
        (e) =>
            e['content'] == 'Unavailable' &&
            e['generation_status'] == 'pending',
      ),
      'Pending description was not saved',
    );
    stdout.writeln(
      'Passed: seven views, filtering, counts, messages, descriptions, edits and organizer exports.',
    );
  } finally {
    client.close(force: true);
    await subscription.cancel();
    await server.close(force: true);
    await store.close();
  }
  final directory = Directory.systemTemp.createTempSync('seven-threads-test-');
  try {
    final file = '${directory.path}/test.sqlite';
    final first = sqlite3.open(file);
    ThreadsServer.migrate(first, Directory('${root.path}/migrations'));
    first.execute(
      "INSERT INTO sessions VALUES ('test', 'troy', 'participant', '2099')",
    );
    first.dispose();
    final reopened = sqlite3.open(file);
    check(
      reopened.select('SELECT * FROM people').length == 7,
      'Seed did not persist',
    );
    check(
      reopened.select('SELECT * FROM sessions').length == 1,
      'Database did not persist',
    );
    reopened.dispose();
  } finally {
    final file = File('${directory.path}/test.sqlite');
    if (file.existsSync()) file.deleteSync();
    directory.deleteSync();
  }
}

import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:sqlite3/sqlite3.dart';
import 'artwork.dart';

class ApiError implements Exception {
  final int status;
  final String message;
  ApiError(this.status, this.message);
}

class ThreadsServer {
  final Database db;
  final Map<String, String> codes;
  final String organizerCode;
  final ArtworkService artwork;
  final Directory? webRoot;
  final String? devOrigin;
  ThreadsServer(
    this.db, {
    required this.codes,
    required this.organizerCode,
    required this.artwork,
    this.webRoot,
    this.devOrigin,
  });

  static void migrate(Database db, Directory root) {
    db.execute('PRAGMA foreign_keys = ON');
    db.execute('CREATE TABLE IF NOT EXISTS migrations (name TEXT PRIMARY KEY)');
    final files =
        root
            .listSync()
            .whereType<File>()
            .where((f) => f.path.endsWith('.sql'))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));
    for (final file in files) {
      final name = file.uri.pathSegments.last;
      if (db.select('SELECT name FROM migrations WHERE name = ?', [
        name,
      ]).isNotEmpty) {
        continue;
      }
      db.execute('BEGIN');
      try {
        db.execute(file.readAsStringSync());
        db.execute('INSERT INTO migrations VALUES (?)', [name]);
        db.execute('COMMIT');
      } catch (_) {
        db.execute('ROLLBACK');
        rethrow;
      }
    }
  }

  String id() =>
      List.generate(
        24,
        (_) => Random.secure().nextInt(256),
      ).map((n) => n.toRadixString(16).padLeft(2, '0')).join();
  String now() => DateTime.now().toUtc().toIso8601String();
  Map<String, dynamic> row(Row r) => Map<String, dynamic>.from(r);
  Map<String, dynamic>? person(String id) {
    final rows = db.select('SELECT * FROM people WHERE id = ?', [id]);
    return rows.isEmpty ? null : row(rows.first);
  }

  Map<String, dynamic> session(HttpRequest req, String role) {
    final header = req.headers.value(HttpHeaders.authorizationHeader) ?? '';
    final token = header.startsWith('Bearer ') ? header.substring(7) : '';
    final rows = db.select(
      'SELECT * FROM sessions WHERE token = ? AND role = ? AND expires_at > ?',
      [token, role, now()],
    );
    if (rows.isEmpty) throw ApiError(401, 'Please sign in again.');
    return row(rows.first);
  }

  String newSession(String? personId, String role) {
    final token = id();
    db.execute('INSERT INTO sessions VALUES (?, ?, ?, ?)', [
      token,
      personId,
      role,
      DateTime.now().toUtc().add(const Duration(days: 1)).toIso8601String(),
    ]);
    return token;
  }

  Future<Map<String, dynamic>> body(HttpRequest req) async {
    final bytes = <int>[];
    await for (final chunk in req) {
      bytes.addAll(chunk);
      if (bytes.length > 100000) throw ApiError(413, 'Request is too large.');
    }
    try {
      final value = jsonDecode(utf8.decode(bytes));
      if (value is Map<String, dynamic>) return value;
    } catch (_) {}
    throw ApiError(400, 'Invalid request.');
  }

  String contentOf(Map<String, dynamic> data) {
    final value = data['content'];
    if (value is! String || value.trim().isEmpty || value.length > 4000) {
      throw ApiError(400, 'Enter between 1 and 4,000 characters.');
    }
    return value;
  }

  String recipientOf(Map<String, dynamic> data, String author) {
    final recipient = data['recipient_id'];
    if (recipient is! String ||
        recipient == author ||
        person(recipient) == null) {
      throw ApiError(400, 'Choose another person.');
    }
    return recipient;
  }

  List<Map<String, dynamic>> entries(String recipient) =>
      db
          .select(
            '''
    SELECT c.*, p.name AS author_name FROM contributions c
    JOIN people p ON p.id = c.author_id WHERE c.recipient_id = ?
    ORDER BY c.created_at DESC, c.id DESC
  ''',
            [recipient],
          )
          .map(row)
          .toList();

  Future<void> handle(HttpRequest req) async {
    final res = req.response;
    res.headers.set('Cache-Control', 'no-store');
    if (devOrigin != null && req.headers.value('origin') == devOrigin) {
      res.headers.set('Access-Control-Allow-Origin', devOrigin!);
      res.headers.set(
        'Access-Control-Allow-Headers',
        'Authorization, Content-Type',
      );
      res.headers.set(
        'Access-Control-Allow-Methods',
        'GET, POST, PUT, OPTIONS',
      );
    }
    void send(Object value, [int status = 200]) {
      res.statusCode = status;
      res.headers.contentType = ContentType.json;
      res.write(jsonEncode(value));
    }

    try {
      final path = req.uri.path;
      final method = req.method;
      if (method == 'OPTIONS') {
        res.statusCode = 204;
      } else if (!path.startsWith('/api/')) {
        await serveFile(req);
      } else if (path == '/api/health' && method == 'GET') {
        db.select('SELECT 1');
        send({'status': 'ok'});
      } else if (path == '/api/people' && method == 'GET') {
        send(
          db.select('SELECT * FROM people ORDER BY rowid').map(row).toList(),
        );
      } else if (path == '/api/session' && method == 'POST') {
        final data = await body(req);
        final who = data['person_id'];
        if (who is! String ||
            person(who) == null ||
            codes[who] == null ||
            codes[who] != data['code']) {
          throw ApiError(401, 'Check your name and access code.');
        }
        send({'token': newSession(who, 'participant')});
      } else if (path == '/api/organizer/session' && method == 'POST') {
        final data = await body(req);
        if (data['code'] != organizerCode) {
          throw ApiError(401, 'Check the organizer code.');
        }
        send({'token': newSession(null, 'organizer')});
      } else if (path == '/api/organizer/export' && method == 'GET') {
        session(req, 'organizer');
        final people = db
            .select('SELECT * FROM people ORDER BY rowid')
            .map(row);
        send(
          people
              .map((p) => {...p, 'entries': entries(p['id'] as String)})
              .toList(),
        );
      } else if (path == '/api/dashboard' && method == 'GET') {
        final who = session(req, 'participant')['person_id'] as String;
        send(
          db
              .select(
                '''SELECT p.*, COUNT(c.id) AS contribution_count FROM people p
          LEFT JOIN contributions c ON c.recipient_id = p.id
          WHERE p.id <> ? GROUP BY p.id ORDER BY p.rowid''',
                [who],
              )
              .map(row)
              .toList(),
        );
      } else if (RegExp(r'^/api/people/[^/]+/entries$').hasMatch(path) &&
          method == 'GET') {
        final who = session(req, 'participant')['person_id'] as String;
        final recipient = path.split('/')[3];
        if (recipient == who || person(recipient) == null) {
          throw ApiError(404, 'Person not found.');
        }
        send(
          entries(
            recipient,
          ).map((e) => {...e, 'is_mine': e['author_id'] == who}).toList(),
        );
      } else if (path == '/api/artwork' && method == 'POST') {
        final who = session(req, 'participant')['person_id'] as String;
        final data = await body(req);
        final recipient = recipientOf(data, who);
        final description = contentOf(data);
        final svg = await artwork.generate(
          description,
          person(recipient)!['colour'] as String,
        );
        if (svg == null) {
          send({'status': 'pending'});
        } else {
          final draft = id();
          db.execute('INSERT INTO artwork_drafts VALUES (?, ?, ?, ?, ?, ?)', [
            draft,
            who,
            recipient,
            description,
            svg,
            now(),
          ]);
          send({'status': 'generated', 'draft_id': draft, 'svg': svg});
        }
      } else if ((path == '/api/contributions' && method == 'POST') ||
          (RegExp(r'^/api/contributions/[^/]+$').hasMatch(path) &&
              method == 'PUT')) {
        final who = session(req, 'participant')['person_id'] as String;
        final data = await body(req);
        final recipient = recipientOf(data, who);
        final content = contentOf(data);
        final type = data['entry_type'];
        if (type != 'message' && type != 'image') {
          throw ApiError(400, 'Choose an entry type.');
        }
        final editing = method == 'PUT';
        final entryId = editing ? path.split('/').last : id();
        Map<String, dynamic>? previous;
        if (editing) {
          final rows = db.select(
            'SELECT * FROM contributions WHERE id = ? AND author_id = ? AND recipient_id = ?',
            [entryId, who, recipient],
          );
          if (rows.isEmpty) throw ApiError(404, 'Entry not found.');
          previous = row(rows.first);
          if (previous['entry_type'] != type) {
            throw ApiError(400, 'Entry type cannot be changed.');
          }
        }
        String? svg;
        var status = type == 'message' ? 'not_applicable' : 'pending';
        if (type == 'image') {
          if (data['draft_id'] is String) {
            final drafts = db.select(
              'SELECT svg FROM artwork_drafts WHERE id = ? AND author_id = ? AND recipient_id = ? AND description = ?',
              [data['draft_id'], who, recipient, content],
            );
            if (drafts.isEmpty) {
              throw ApiError(400, 'Generate the artwork again.');
            }
            svg = drafts.first['svg'] as String;
            status = 'generated';
          } else if (previous != null && previous['content'] == content) {
            svg = previous['generated_svg'] as String?;
            status = previous['generation_status'] as String;
          }
        }
        final timestamp = now();
        if (editing) {
          db.execute(
            'UPDATE contributions SET content = ?, generated_svg = ?, generation_status = ?, updated_at = ? WHERE id = ?',
            [content, svg, status, timestamp, entryId],
          );
        } else {
          db.execute(
            'INSERT INTO contributions VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
            [
              entryId,
              who,
              recipient,
              type,
              content,
              svg,
              status,
              timestamp,
              timestamp,
            ],
          );
        }
        if (data['draft_id'] is String && svg != null) {
          db.execute(
            'DELETE FROM artwork_drafts WHERE id = ? AND author_id = ?',
            [data['draft_id'], who],
          );
        }
        send({'id': entryId, 'generation_status': status}, editing ? 200 : 201);
      } else {
        throw ApiError(404, 'Not found.');
      }
    } on ApiError catch (e) {
      send({'error': e.message}, e.status);
    } catch (e, stack) {
      stderr.writeln('Request failed: $e\n$stack');
      send({'error': 'Something went wrong. Please try again.'}, 500);
    } finally {
      await res.close();
    }
  }

  Future<void> serveFile(HttpRequest req) async {
    final root = webRoot;
    if (root == null || req.method != 'GET') throw ApiError(404, 'Not found.');
    final parts = req.uri.pathSegments;
    if (parts.any((p) => p == '..' || p.contains('/') || p.contains('\\'))) {
      throw ApiError(404, 'Not found.');
    }
    var file = File.fromUri(
      root.absolute.uri.resolve(parts.isEmpty ? 'index.html' : parts.join('/')),
    );
    if (!file.existsSync() && !req.uri.path.split('/').last.contains('.')) {
      file = File.fromUri(root.absolute.uri.resolve('index.html'));
    }
    if (!file.existsSync()) throw ApiError(404, 'Not found.');
    final types = {
      'html': 'text/html; charset=utf-8',
      'js': 'text/javascript; charset=utf-8',
      'json': 'application/json',
      'css': 'text/css',
      'png': 'image/png',
      'svg': 'image/svg+xml',
      'wasm': 'application/wasm',
      'ico': 'image/x-icon',
      'ttf': 'font/ttf',
      'otf': 'font/otf',
      'webmanifest': 'application/manifest+json',
      'bin': 'application/octet-stream',
    };
    req.response.headers.set(
      'Content-Type',
      types[file.path.split('.').last] ?? 'application/octet-stream',
    );
    await req.response.addStream(file.openRead());
  }
}

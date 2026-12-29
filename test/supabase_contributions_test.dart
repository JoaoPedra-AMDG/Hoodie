import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:http/http.dart' as http;
import 'package:seven_threads/public_threads.dart';
import 'package:seven_threads/supabase_contributions.dart';
import 'package:seven_threads/platform.dart';

class MemoryContributions extends SupabaseContributions {
  MemoryContributions() : super(url: 'https://example.test', key: 'test');
  final rows = <Map<String, dynamic>>[];
  @override
  Future<List<Map<String, dynamic>>> all() async => List.of(rows);
  @override
  Future<void> save({
    String? id,
    required String author,
    required String recipient,
    required String type,
    required String content,
  }) async {
    final row = {
      'id': id ?? '${rows.length}',
      'author_id': author,
      'recipient_id': recipient,
      'entry_type': type,
      'content': content,
      'generation_status': type == 'image' ? 'pending' : 'not_applicable',
    };
    if (id == null) {
      rows.add(row);
    } else {
      rows[rows.indexWhere((e) => e['id'] == id)] = row;
    }
  }
}

void main() {
  test('Supabase requests preserve wording and support edits', () async {
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      return http.Response(
        '[]',
        200,
        headers: {'content-type': 'application/json'},
      );
    });
    final store = SupabaseContributions(
      url: 'https://example.test',
      key: 'test',
      client: client,
    );
    await store.all();
    await store.save(
      author: 'troy',
      recipient: 'jude',
      type: 'image',
      content: '  A flower  ',
    );
    await store.save(
      id: '123',
      author: 'troy',
      recipient: 'jude',
      type: 'message',
      content: 'Edited',
    );
    expect(requests.map((r) => r.method), ['GET', 'POST', 'PATCH']);
    expect(jsonDecode(requests[1].body)['content'], '  A flower  ');
    expect(jsonDecode(requests[1].body)['generation_status'], 'pending');
    expect(requests[2].url.queryParameters['id'], 'eq.123');
  });

  testWidgets('Public view shows six people and saves both entry types', (
    tester,
  ) async {
    writeToken(null);
    addTearDown(() => writeToken(null));
    final store = MemoryContributions();
    await tester.pumpWidget(PublicThreadsApp(store: store));
    await tester.pumpAndSettle();
    for (final p in people) {
      await tester.ensureVisible(find.text(p['name']!).first);
      await tester.tap(find.text(p['name']!).first);
      await tester.pumpAndSettle();
      expect(find.text(p['name']!), findsNothing);
      expect(find.text('Add Entry'), findsNWidgets(6));
      await tester.tap(find.byTooltip('Switch person'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Troy').first);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Add Entry').first);
    await tester.tap(find.text('Add Entry').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Message or text'));
    await tester.enterText(find.byType(TextField), 'A memory');
    await tester.ensureVisible(find.text('Save entry'));
    await tester.tap(find.text('Save entry'));
    await tester.pumpAndSettle();
    expect(store.rows.single['content'], 'A memory');
    await tester.tap(find.text('Add Entry'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Image description'));
    await tester.enterText(find.byType(TextField), 'A flower');
    await tester.ensureVisible(find.text('Save entry'));
    await tester.tap(find.text('Save entry'));
    await tester.pumpAndSettle();
    expect(store.rows.last['generation_status'], 'pending');
  });
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seven_threads/api.dart';
import 'package:seven_threads/main.dart';
import 'package:seven_threads/platform.dart';

class FakeApi extends ThreadsApi {
  final names = ['Troy', 'Jude', 'Joao', 'Bella', 'Clara', 'Gianna', 'Rosa'];
  final colours = [
    '#F97316',
    '#3B82F6',
    '#EAB308',
    '#EF4444',
    '#A855F7',
    '#6366F1',
    '#86D9B0',
  ];
  final List<Map<String, dynamic>> contributions = [];
  List<Map<String, dynamic>> get people => [
    for (int i = 0; i < names.length; i++)
      {
        'id': names[i].toLowerCase(),
        'name': names[i],
        'colour': colours[i],
        'accent_colour': '#FFEDD5',
      },
  ];
  @override
  Future<dynamic> request(
    String method,
    String path, {
    String? token,
    Map<String, dynamic>? data,
  }) async {
    if (path == '/people') return people;
    if (path == '/session') return {'token': data!['person_id']};
    if (path == '/dashboard') {
      return [
        for (final p in people)
          if (p['id'] != token)
            {
              ...p,
              'contribution_count':
                  contributions
                      .where((e) => e['recipient_id'] == p['id'])
                      .length,
            },
      ];
    }
    if (path.startsWith('/people/')) {
      final id = path.split('/')[2];
      return [
        for (final e in contributions)
          if (e['recipient_id'] == id)
            {
              ...e,
              'is_mine': e['author_id'] == token,
              'author_name': e['author_id'],
            },
      ];
    }
    if (path == '/artwork') return {'status': 'pending'};
    if (path == '/contributions') {
      contributions.add({
        ...data!,
        'id': '${contributions.length}',
        'author_id': token,
        'generation_status':
            data['entry_type'] == 'image' ? 'pending' : 'not_applicable',
      });
      return {'id': 'new'};
    }
    throw StateError('Unexpected request $path');
  }
}

void main() {
  testWidgets('Each participant sees only the other six on a phone', (
    tester,
  ) async {
    writeToken(null);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      writeToken(null);
    });
    final api = FakeApi();
    await tester.pumpWidget(SevenThreads(api: api));
    await tester.pumpAndSettle();
    for (final name in api.names) {
      await tester.ensureVisible(find.text(name).first);
      await tester.tap(find.text(name).first);
      await tester.enterText(
        find.widgetWithText(TextField, 'Access code'),
        name.toLowerCase(),
      );
      await tester.ensureVisible(find.text('Continue'));
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('The people'), findsOneWidget);
      expect(find.text(name), findsNothing);
      expect(find.text('Add Entry'), findsNWidgets(6));
      await tester.tap(find.byTooltip('Switch person'));
      await tester.pumpAndSettle();
    }
  });
  testWidgets('Submit message and pending image, then refresh counts', (
    tester,
  ) async {
    writeToken(null);
    addTearDown(() => writeToken(null));
    String? copied;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    final api = FakeApi();
    await tester.pumpWidget(SevenThreads(api: api));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Troy').first);
    await tester.tap(find.text('Troy').first);
    await tester.enterText(
      find.widgetWithText(TextField, 'Access code'),
      'troy',
    );
    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Add Entry').first);
    await tester.tap(find.text('Add Entry').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Message or text'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField),
      'You make everyone welcome.',
    );
    await tester.ensureVisible(find.text('Submit entry'));
    await tester.tap(find.text('Submit entry'));
    await tester.pumpAndSettle();
    expect(find.text('You make everyone welcome.'), findsOneWidget);
    await tester.tap(find.text('Add Entry'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Image description'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'A sunflower');
    expect(find.textContaining('saved for the organizer'), findsOneWidget);
    await tester.ensureVisible(find.text('Submit entry'));
    await tester.tap(find.text('Submit entry'));
    await tester.pumpAndSettle();
    expect(find.text('Artwork pending'), findsOneWidget);
    await tester.ensureVisible(find.text('Copy all text'));
    await tester.tap(find.text('Copy all text'));
    await tester.pumpAndSettle();
    expect(copied, contains('Jude'));
    expect(copied, contains('You make everyone welcome.'));
    expect(copied, contains('A sunflower'));
    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    expect(find.text('2 contributions'), findsOneWidget);
  });
}

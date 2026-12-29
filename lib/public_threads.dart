import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'api.dart';
import 'platform.dart';
import 'supabase_contributions.dart';
import 'theme.dart';

const people = <Map<String, String>>[
  {'id': 'troy', 'name': 'Troy', 'colour': '#F97316', 'accent': '#FFEDD5'},
  {'id': 'jude', 'name': 'Jude', 'colour': '#3B82F6', 'accent': '#DBEAFE'},
  {'id': 'joao', 'name': 'Joao', 'colour': '#EAB308', 'accent': '#FEF3C7'},
  {'id': 'bella', 'name': 'Bella', 'colour': '#EF4444', 'accent': '#FEE2E2'},
  {'id': 'clara', 'name': 'Clara', 'colour': '#A855F7', 'accent': '#F3E8FF'},
  {'id': 'gianna', 'name': 'Gianna', 'colour': '#6366F1', 'accent': '#E0E7FF'},
  {'id': 'rosa', 'name': 'Rosa', 'colour': '#86D9B0', 'accent': '#DDF5E8'},
];

enum PublicScreen { welcome, dashboard, entries, compose, organizer }

class PublicThreadsApp extends StatelessWidget {
  final SupabaseContributions? store;
  const PublicThreadsApp({super.key, this.store});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Seven Threads',
    debugShowCheckedModeBanner: false,
    theme: ThreadsTheme.data,
    home: PublicThreadsHome(store: store ?? SupabaseContributions()),
  );
}

class PublicThreadsHome extends StatefulWidget {
  final SupabaseContributions store;
  const PublicThreadsHome({super.key, required this.store});
  @override
  State<PublicThreadsHome> createState() => _PublicThreadsHomeState();
}

class _PublicThreadsHomeState extends State<PublicThreadsHome> {
  PublicScreen screen = PublicScreen.welcome;
  String? selected, recipient, type, editing, error;
  bool busy = false;
  List<Map<String, dynamic>> entries = [];
  final content = TextEditingController();

  @override
  void initState() {
    super.initState();
    final saved = readToken();
    if (people.any((p) => p['id'] == saved)) {
      selected = saved;
      screen = PublicScreen.dashboard;
    }
    load();
  }

  @override
  void dispose() {
    content.dispose();
    super.dispose();
  }

  Future<void> run(Future<void> Function() action) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await action();
    } catch (e) {
      error =
          e is ApiFailure
              ? e.message
              : 'Something went wrong. Please try again.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> load() => run(() async {
    entries = await widget.store.all();
  });
  String nameOf(String? id) => people.firstWhere((p) => p['id'] == id)['name']!;
  List<Map<String, dynamic>> forPerson(String? id) =>
      entries.where((e) => e['recipient_id'] == id).toList();
  void go(PublicScreen next) => setState(() {
    screen = next;
    error = null;
  });

  void choose(String id) {
    selected = id;
    writeToken(id);
    go(PublicScreen.dashboard);
    load();
  }

  void switchPerson() {
    selected = null;
    writeToken(null);
    go(PublicScreen.welcome);
  }

  void compose(String id, [Map<String, dynamic>? entry]) {
    recipient = id;
    editing = entry?['id'] as String?;
    type = entry?['entry_type'] as String?;
    content.text = entry?['content'] as String? ?? '';
    go(PublicScreen.compose);
  }

  Future<void> submit() async {
    if (type == null ||
        content.text.trim().isEmpty ||
        content.text.length > 4000) {
      setState(() => error = 'Choose a type and enter up to 4,000 characters.');
      return;
    }
    await run(() async {
      await widget.store.save(
        id: editing,
        author: selected!,
        recipient: recipient!,
        type: type!,
        content: content.text,
      );
      entries = await widget.store.all();
      screen = PublicScreen.entries;
    });
  }

  String exportText(String id) =>
      '${nameOf(id)}\n\n${forPerson(id).map((e) => '${nameOf(e['author_id'] as String)} · ${e['entry_type'] == 'image' ? 'Image description' : 'Message'}\n${e['content']}').join('\n\n')}';

  Future<void> copy(String id) async {
    await Clipboard.setData(ClipboardData(text: exportText(id)));
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Text copied.')));
    }
  }

  Widget card(Widget child, {Color color = surface}) => Container(
    decoration: panel(color: color),
    padding: const EdgeInsets.all(20),
    child: child,
  );

  Widget personButton(Map<String, String> p) => FilledButton.icon(
    style: FilledButton.styleFrom(
      backgroundColor: hexColor(p['accent']!),
      foregroundColor: ink,
    ),
    onPressed: busy ? null : () => choose(p['id']!),
    icon: CircleAvatar(radius: 8, backgroundColor: hexColor(p['colour']!)),
    label: Text(p['name']!),
  );

  Widget welcome() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('Who are you?', style: display(38)),
      const SizedBox(height: 10),
      const Text('Select your name to contribute to the other hoodies.'),
      const SizedBox(height: 20),
      Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [for (final p in people) personButton(p)],
      ),
    ],
  );

  Widget dashboard() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('The people', style: display(38)),
      const SizedBox(height: 8),
      const Text('Choose a person to view or add contributions.'),
      const SizedBox(height: 20),
      LayoutBuilder(
        builder: (context, box) {
          final columns =
              box.maxWidth >= 850
                  ? 3
                  : box.maxWidth >= 550
                  ? 2
                  : 1;
          final width = (box.maxWidth - (columns - 1) * 14) / columns;
          return Wrap(
            spacing: 14,
            runSpacing: 14,
            children: [
              for (final p in people.where((p) => p['id'] != selected))
                SizedBox(
                  width: width,
                  child: card(
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p['name']!, style: display(28)),
                        Text('${forPerson(p['id']).length} contributions'),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          children: [
                            FilledButton(
                              onPressed: () => compose(p['id']!),
                              child: const Text('Add Entry'),
                            ),
                            TextButton(
                              onPressed: () {
                                recipient = p['id'];
                                go(PublicScreen.entries);
                              },
                              child: const Text('View'),
                            ),
                          ],
                        ),
                      ],
                    ),
                    color: hexColor(p['accent']!),
                  ),
                ),
            ],
          );
        },
      ),
    ],
  );

  Widget entryCard(Map<String, dynamic> e, {bool editable = false}) => card(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${nameOf(e['author_id'] as String)} · ${e['entry_type'] == 'image' ? 'Image description' : 'Message'}',
        ),
        const SizedBox(height: 8),
        SelectableText(e['content'] as String),
        if (e['generated_svg'] is String) ...[
          const SizedBox(height: 8),
          SvgPicture.string(
            e['generated_svg'] as String,
            width: 140,
            height: 140,
          ),
          TextButton(
            onPressed:
                () => saveFile(
                  '${e['id']}.svg',
                  e['generated_svg'] as String,
                  'image/svg+xml',
                ),
            child: const Text('Download SVG'),
          ),
        ] else if (e['generation_status'] == 'pending')
          const Text('Artwork pending'),
        if (editable)
          TextButton(
            onPressed: () => compose(recipient!, e),
            child: const Text('Edit'),
          ),
      ],
    ),
  );

  Widget entriesView() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('${nameOf(recipient)}’s entries', style: display(34)),
      Wrap(
        spacing: 8,
        children: [
          FilledButton(
            onPressed: () => compose(recipient!),
            child: const Text('Add Entry'),
          ),
          TextButton(
            onPressed: () => copy(recipient!),
            child: const Text('Copy all text'),
          ),
        ],
      ),
      if (forPerson(recipient).isEmpty) const Text('No contributions yet.'),
      for (final e in forPerson(recipient)) ...[
        const SizedBox(height: 12),
        entryCard(e, editable: e['author_id'] == selected),
      ],
    ],
  );

  Widget composeView() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(editing == null ? 'Add an entry' : 'Edit entry', style: display(34)),
      Text('For ${nameOf(recipient)}'),
      const SizedBox(height: 16),
      if (editing == null)
        Wrap(
          spacing: 10,
          children: [
            for (final t in ['message', 'image'])
              ChoiceChip(
                label: Text(
                  t == 'message' ? 'Message or text' : 'Image description',
                ),
                selected: type == t,
                onSelected: (_) => setState(() => type = t),
              ),
          ],
        ),
      const SizedBox(height: 12),
      TextField(
        controller: content,
        maxLines: 6,
        maxLength: 4000,
        decoration: InputDecoration(
          labelText: type == 'image' ? 'Describe the image' : 'Message',
        ),
      ),
      FilledButton(
        onPressed: busy ? null : submit,
        child: const Text('Save entry'),
      ),
    ],
  );

  Widget organizer() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('Organizer', style: display(34)),
      const SizedBox(height: 12),
      for (final p in people) ...[
        card(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(p['name']!, style: display(26)),
              Text('${forPerson(p['id']).length} contributions'),
              Wrap(
                children: [
                  TextButton(
                    onPressed: () => copy(p['id']!),
                    child: const Text('Copy all text'),
                  ),
                  TextButton(
                    onPressed:
                        () => saveFile(
                          '${p['id']}.txt',
                          exportText(p['id']!),
                          'text/plain',
                        ),
                    child: const Text('Download text'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
      ],
    ],
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      backgroundColor: surface,
      title: const Row(
        children: [ThreadMark(), SizedBox(width: 10), Text('Seven Threads')],
      ),
      actions: [
        if (screen == PublicScreen.dashboard)
          IconButton(
            tooltip: 'Switch person',
            onPressed: switchPerson,
            icon: const Icon(Icons.swap_horiz),
          ),
        if (screen == PublicScreen.entries ||
            screen == PublicScreen.compose ||
            screen == PublicScreen.organizer)
          TextButton(
            onPressed:
                () => go(
                  screen == PublicScreen.compose
                      ? PublicScreen.entries
                      : selected == null
                      ? PublicScreen.welcome
                      : PublicScreen.dashboard,
                ),
            child: const Text('Back'),
          ),
      ],
    ),
    body: Column(
      children: [
        if (busy) const LinearProgressIndicator(),
        Expanded(
          child: SingleChildScrollView(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1100),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (error != null) ...[
                        Text(error!, style: const TextStyle(color: Colors.red)),
                        TextButton(
                          onPressed: load,
                          child: const Text('Reload contributions'),
                        ),
                      ],
                      switch (screen) {
                        PublicScreen.welcome => welcome(),
                        PublicScreen.dashboard => dashboard(),
                        PublicScreen.entries => entriesView(),
                        PublicScreen.compose => composeView(),
                        PublicScreen.organizer => organizer(),
                      },
                      if (screen == PublicScreen.welcome ||
                          screen == PublicScreen.dashboard)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton(
                            onPressed: () {
                              go(PublicScreen.organizer);
                              load();
                            },
                            child: const Text('Organizer'),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

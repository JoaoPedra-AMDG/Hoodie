import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'api.dart';
import 'illustrations.dart';
import 'platform.dart';
import 'theme.dart';

void main() => runApp(const SevenThreads());

typedef Json = Map<String, dynamic>;

enum Screen { welcome, dashboard, entries, compose, organizer }

class SevenThreads extends StatelessWidget {
  final ThreadsApi? api;
  const SevenThreads({super.key, this.api});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Seven Threads',
    debugShowCheckedModeBanner: false,
    theme: ThreadsTheme.data,
    home: ThreadsHome(api: api ?? ThreadsApi()),
  );
}

class ThreadsHome extends StatefulWidget {
  final ThreadsApi api;
  const ThreadsHome({super.key, required this.api});
  @override
  State<ThreadsHome> createState() => _ThreadsHomeState();
}

class _ThreadsHomeState extends State<ThreadsHome> {
  Screen screen = Screen.welcome;
  List<Json> people = [], cards = [], entries = [], exports = [];
  String? token, organizerToken, selected, recipient, error;
  bool busy = false, generating = false, generationTried = false;
  Json? editing;
  String? entryType, draftId, svg;
  final name = TextEditingController(), code = TextEditingController();
  final content = TextEditingController(),
      organizerCode = TextEditingController();
  ThreadsApi get api => widget.api;

  @override
  void initState() {
    super.initState();
    token = readToken();
    initialize();
  }

  @override
  void dispose() {
    name.dispose();
    code.dispose();
    content.dispose();
    organizerCode.dispose();
    super.dispose();
  }

  List<Json> list(dynamic value) =>
      (value as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  Future<void> initialize() async {
    await run(() async {
      if (token != null) {
        try {
          cards = list(await api.request('GET', '/dashboard', token: token));
          people = cards;
          screen = Screen.dashboard;
        } on ApiFailure catch (e) {
          if (e.status != 401) rethrow;
          token = null;
          writeToken(null);
        }
      }
      if (token == null) {
        people = list(await api.request('GET', '/people'));
      }
    });
  }

  Future<void> run(Future<void> Function() action) async {
    if (!mounted) return;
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
      if (e is ApiFailure &&
          e.status == 401 &&
          screen != Screen.welcome &&
          screen != Screen.organizer) {
        token = null;
        writeToken(null);
        screen = Screen.welcome;
        people = [];
        try {
          people = list(await api.request('GET', '/people'));
        } catch (_) {
          // The welcome screen offers a retry if the server is unavailable.
        }
      }
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
        });
      }
    }
  }

  Json person(String id) => people.firstWhere(
    (p) => p['id'] == id,
    orElse: () => <String, dynamic>{},
  );
  void go(Screen next) {
    setState(() {
      screen = next;
      error = null;
    });
  }

  Future<void> signIn() async {
    final typed = name.text.trim().toLowerCase();
    final match = people.where(
      (p) => (p['name'] as String).toLowerCase() == typed,
    );
    if (match.isEmpty || code.text.isEmpty) {
      setState(() {
        error = 'Choose your name and enter your access code.';
      });
      return;
    }
    await run(() async {
      final result = await api.request(
        'POST',
        '/session',
        data: {'person_id': match.first['id'], 'code': code.text},
      );
      token = result['token'] as String;
      cards = list(await api.request('GET', '/dashboard', token: token));
      people = cards;
      writeToken(token);
      name.clear();
      code.clear();
      screen = Screen.dashboard;
    });
  }

  Future<void> dashboard() async {
    await run(() async {
      cards = list(await api.request('GET', '/dashboard', token: token));
      screen = Screen.dashboard;
    });
  }

  Future<void> openEntries(String id) async {
    await run(() async {
      entries = list(
        await api.request('GET', '/people/$id/entries', token: token),
      );
      recipient = id;
      screen = Screen.entries;
    });
  }

  void compose(String id, [Json? entry]) {
    recipient = id;
    editing = entry;
    entryType = entry?['entry_type'] as String?;
    content.text = entry?['content'] as String? ?? '';
    svg = entry?['generated_svg'] as String?;
    draftId = null;
    generationTried = false;
    go(Screen.compose);
  }

  Future<void> generate() async {
    if (content.text.trim().isEmpty) {
      setState(() {
        error = 'Describe the image first.';
      });
      return;
    }
    setState(() {
      generating = true;
      error = null;
    });
    final description = content.text;
    try {
      final result = await api.request(
        'POST',
        '/artwork',
        token: token,
        data: {'recipient_id': recipient, 'content': description},
      );
      if (!mounted) return;
      setState(() {
        generationTried = true;
        if (content.text == description) {
          svg = result['svg'] as String?;
          draftId = result['draft_id'] as String?;
        }
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          error = e is ApiFailure ? e.message : 'Generation failed.';
          generationTried = true;
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          generating = false;
        });
      }
    }
  }

  Future<void> submit() async {
    if (content.text.trim().isEmpty || entryType == null) {
      setState(() {
        error = 'Choose a type and enter your contribution.';
      });
      return;
    }
    await run(() async {
      final data = {
        'recipient_id': recipient,
        'entry_type': entryType,
        'content': content.text,
        if (draftId != null) 'draft_id': draftId,
      };
      await api.request(
        editing == null ? 'POST' : 'PUT',
        editing == null ? '/contributions' : '/contributions/${editing!['id']}',
        token: token,
        data: data,
      );
      cards = list(await api.request('GET', '/dashboard', token: token));
      entries = list(
        await api.request('GET', '/people/$recipient/entries', token: token),
      );
      screen = Screen.entries;
    });
  }

  void switchPerson() {
    token = null;
    writeToken(null);
    selected = null;
    name.clear();
    code.clear();
    cards = [];
    entries = [];
    people = [];
    recipient = null;
    go(Screen.welcome);
    initialize();
  }

  Future<void> organizerLogin() async {
    await run(() async {
      final result = await api.request(
        'POST',
        '/organizer/session',
        data: {'code': organizerCode.text},
      );
      organizerToken = result['token'] as String;
      exports = list(
        await api.request('GET', '/organizer/export', token: organizerToken),
      );
      selected = exports.isEmpty ? null : exports.first['id'] as String;
      organizerCode.clear();
    });
  }

  void openOrganizer() {
    organizerToken = null;
    exports = [];
    selected = null;
    organizerCode.clear();
    go(Screen.organizer);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            header(),
            if (busy)
              const LinearProgressIndicator(
                minHeight: 3,
                color: thread,
                backgroundColor: paper,
              ),
            Expanded(
              child: SingleChildScrollView(
                key: ValueKey(screen),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1180),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal:
                            MediaQuery.sizeOf(context).width < 600 ? 18 : 36,
                        vertical: 24,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (error != null) ...[
                            Semantics(
                              liveRegion: true,
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: panel(
                                  color: const Color(0xffffe7df),
                                  radius: 14,
                                ),
                                child: Text(
                                  error!,
                                  style: const TextStyle(
                                    color: Color(0xff8b3020),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                          ],
                          ...switch (screen) {
                            Screen.welcome => welcome(),
                            Screen.dashboard => dashboardView(),
                            Screen.entries => entriesView(),
                            Screen.compose => composeView(),
                            Screen.organizer => organizerView(),
                          },
                          const SizedBox(height: 32),
                          footer(),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget header() => Container(
    decoration: const BoxDecoration(
      color: surface,
      border: Border(bottom: BorderSide(color: Color(0xffe3d6c3))),
    ),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1180),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
          child: Row(
            children: [
              const ThreadMark(),
              const SizedBox(width: 11),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text('Seven Threads', style: display(24)),
                ),
              ),
              if (screen == Screen.dashboard)
                if (MediaQuery.sizeOf(context).width < 480)
                  IconButton(
                    tooltip: 'Switch person',
                    onPressed: switchPerson,
                    icon: const Icon(Icons.swap_horiz_rounded),
                  )
                else
                  TextButton.icon(
                    onPressed: switchPerson,
                    icon: const Icon(Icons.swap_horiz_rounded, size: 19),
                    label: const Text('Switch person'),
                  ),
              if (screen == Screen.entries ||
                  screen == Screen.compose ||
                  screen == Screen.organizer)
                TextButton.icon(
                  onPressed:
                      busy
                          ? null
                          : () {
                            if (screen == Screen.compose && recipient != null) {
                              openEntries(recipient!);
                            } else if (token != null) {
                              dashboard();
                            } else {
                              go(Screen.welcome);
                            }
                          },
                  icon: const Icon(Icons.arrow_back_rounded, size: 18),
                  label: const Text('Back'),
                ),
            ],
          ),
        ),
      ),
    ),
  );
  Widget footer() => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      children: [
        const Expanded(child: Divider(color: Color(0xffd9cab5))),
        if (screen == Screen.welcome || screen == Screen.dashboard)
          TextButton.icon(
            onPressed: openOrganizer,
            icon: const Icon(Icons.folder_outlined, size: 17),
            label: const Text('Organizer'),
          ),
      ],
    ),
  );
  List<Widget> welcome() => [
    LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth >= 720;
        final intro = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('A hoodie for\neach of us.', style: display(wide ? 59 : 42)),
            const SizedBox(height: 18),
            const Text(
              'Seven people, seven personalized hoodies. Share a memory or a symbol for the other six, and help create a gift that feels like them.',
              style: TextStyle(fontSize: 17, height: 1.55, color: muted),
            ),
          ],
        );
        final art = AspectRatio(
          aspectRatio: 400 / 330,
          child: const HoodieIllustration(),
        );
        return Container(
          decoration: panel(color: const Color(0xfff2e4cb), radius: 30),
          child: CustomPaint(
            painter: StitchPainter(const Color(0xffbc9d72), 26),
            child: Padding(
              padding: EdgeInsets.all(wide ? 38 : 23),
              child:
                  wide
                      ? Row(
                        children: [
                          Expanded(flex: 5, child: intro),
                          const SizedBox(width: 20),
                          Expanded(flex: 5, child: art),
                        ],
                      )
                      : Column(
                        children: [
                          intro,
                          const SizedBox(height: 10),
                          SizedBox(width: 280, child: art),
                        ],
                      ),
            ),
          ),
        );
      },
    ),
    const SizedBox(height: 28),
    Container(
      decoration: panel(),
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Who are you?', style: display(32)),
          const SizedBox(height: 6),
          const Text(
            'Select your name or type it below.',
            style: TextStyle(color: muted, fontSize: 15),
          ),
          if (people.isEmpty && !busy)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: initialize,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry connection'),
              ),
            ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 9,
            runSpacing: 9,
            children: [
              for (final p in people)
                ChoiceChip(
                  label: Text(p['name'] as String),
                  avatar: CircleAvatar(
                    backgroundColor: hexColor(p['colour'] as String),
                    radius: 8,
                  ),
                  selected:
                      name.text.toLowerCase() ==
                      (p['name'] as String).toLowerCase(),
                  selectedColor: hexColor(p['accent_colour'] as String),
                  onSelected:
                      (_) => setState(() {
                        name.text = p['name'] as String;
                      }),
                ),
            ],
          ),
          const SizedBox(height: 20),
          LayoutBuilder(
            builder: (context, b) {
              final fields = [
                TextField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Your name'),
                  onChanged: (_) => setState(() {}),
                ),
                TextField(
                  controller: code,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Access code'),
                  onSubmitted: (_) => signIn(),
                ),
              ];
              if (b.maxWidth < 600) {
                return Column(
                  children: [fields[0], const SizedBox(height: 12), fields[1]],
                );
              }
              return Row(
                children: [
                  Expanded(child: fields[0]),
                  const SizedBox(width: 12),
                  Expanded(child: fields[1]),
                ],
              );
            },
          ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: busy || people.isEmpty ? null : signIn,
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Continue'),
                SizedBox(width: 9),
                Icon(Icons.arrow_forward_rounded, size: 18),
              ],
            ),
          ),
        ],
      ),
    ),
  ];
  List<Widget> dashboardView() => [
    Row(
      children: [
        Expanded(child: Text('The people', style: display(42))),
        IconButton(
          tooltip: 'Refresh counts',
          onPressed: busy ? null : dashboard,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    ),
    const SizedBox(height: 8),
    const Text(
      'Choose someone to add a message or image idea. Your own hoodie is a surprise.',
      style: TextStyle(color: muted, fontSize: 17, height: 1.5),
    ),
    const SizedBox(height: 25),
    LayoutBuilder(
      builder: (context, b) {
        final columns =
            b.maxWidth >= 850
                ? 3
                : b.maxWidth >= 550
                ? 2
                : 1;
        const gap = 16.0;
        final width = (b.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final p in cards) SizedBox(width: width, child: personCard(p)),
          ],
        );
      },
    ),
  ];
  Widget personCard(Json p) {
    final colour = hexColor(p['colour'] as String),
        accent = hexColor(p['accent_colour'] as String);
    final id = p['id'] as String, count = p['contribution_count'] as int;
    return Container(
      decoration: panel(),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 112,
            color: accent,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CustomPaint(painter: FabricSwatch(colour)),
                CustomPaint(painter: StitchPainter(colour, 17)),
                Center(
                  child: Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      color: colour,
                      shape: BoxShape.circle,
                      border: Border.all(color: surface, width: 3),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      (p['name'] as String)[0],
                      style: display(30).copyWith(color: ink),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(19),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p['name'] as String, style: display(28)),
                const SizedBox(height: 5),
                Text(
                  '$count ${count == 1 ? 'contribution' : 'contributions'}',
                  style: const TextStyle(color: muted),
                ),
                const SizedBox(height: 17),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => compose(id),
                        icon: const Icon(Icons.add_rounded, size: 19),
                        label: const Text('Add Entry'),
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      tooltip: 'View entries for ${p['name']}',
                      onPressed: busy ? null : () => openEntries(id),
                      icon: const Icon(Icons.notes_rounded),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> entriesView() {
    final p = person(recipient ?? '');
    return [
      if (p.isNotEmpty) recipientBanner(p),
      const SizedBox(height: 14),
      Align(
        alignment: Alignment.centerLeft,
        child: FilledButton.icon(
          onPressed: () => compose(recipient!),
          icon: const Icon(Icons.add_rounded),
          label: const Text('Add Entry'),
        ),
      ),
      const SizedBox(height: 20),
      if (entries.isEmpty)
        const Text('No contributions yet.', style: TextStyle(color: muted)),
      for (final e in entries) ...[
        Container(
          decoration: panel(),
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                e['entry_type'] == 'image' ? 'Image description' : 'Message',
                style: const TextStyle(
                  color: thread,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              SelectableText(
                e['content'] as String,
                style: const TextStyle(fontSize: 17, height: 1.5),
              ),
              if (e['generated_svg'] != null) ...[
                const SizedBox(height: 12),
                SvgPicture.string(
                  e['generated_svg'] as String,
                  width: 150,
                  height: 150,
                ),
              ],
              if (e['generation_status'] == 'pending')
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'Artwork pending',
                    style: TextStyle(color: muted),
                  ),
                ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      e['is_mine'] == true
                          ? 'Your entry'
                          : 'By ${e['author_name']}',
                      style: const TextStyle(color: muted),
                    ),
                  ),
                  if (e['is_mine'] == true)
                    TextButton.icon(
                      onPressed: () => compose(recipient!, e),
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: const Text('Edit'),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
      ],
    ];
  }

  Widget recipientBanner(Json p) {
    final colour = hexColor(p['colour'] as String);
    final accent = hexColor(p['accent_colour'] as String);
    return Container(
      decoration: panel(color: accent),
      child: CustomPaint(
        painter: StitchPainter(colour, 22),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: colour,
                child: Text((p['name'] as String)[0], style: display(23)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text("${p['name']}’s entries", style: display(32)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> composeView() {
    final p = person(recipient ?? '');
    return [
      Text(editing == null ? 'Add an entry' : 'Edit entry', style: display(40)),
      const SizedBox(height: 6),
      Text(
        'For ${p['name'] ?? ''}',
        style: const TextStyle(fontSize: 18, color: muted),
      ),
      const SizedBox(height: 22),
      Container(
        decoration: panel(),
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (editing == null) ...[
              const Text(
                'Entry type',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 17,
                  color: ink,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 10,
                children: [
                  ChoiceChip(
                    avatar: const Icon(Icons.notes_rounded, size: 19),
                    label: const Text('Message or text'),
                    selected: entryType == 'message',
                    onSelected:
                        (_) => setState(() {
                          entryType = 'message';
                          svg = null;
                          draftId = null;
                          generationTried = false;
                          error = null;
                        }),
                  ),
                  ChoiceChip(
                    avatar: const Icon(Icons.image_outlined, size: 19),
                    label: const Text('Image description'),
                    selected: entryType == 'image',
                    onSelected:
                        (_) => setState(() {
                          entryType = 'image';
                          svg = null;
                          draftId = null;
                          generationTried = false;
                          error = null;
                        }),
                  ),
                ],
              ),
              const SizedBox(height: 20),
            ],
            if (entryType != null) ...[
              TextField(
                controller: content,
                maxLines: 6,
                minLines: 4,
                maxLength: 4000,
                onChanged:
                    (_) => setState(() {
                      svg = null;
                      draftId = null;
                      generationTried = false;
                    }),
                decoration: InputDecoration(
                  labelText:
                      entryType == 'image'
                          ? 'Describe an image or symbol'
                          : 'Your message',
                  alignLabelWithHint: true,
                  hintText:
                      entryType == 'image'
                          ? 'A small sunflower growing between rocks…'
                          : 'A memory, compliment or phrase…',
                ),
              ),
              if (entryType == 'image') ...[
                if (svg != null) ...[
                  Container(
                    height: 210,
                    padding: const EdgeInsets.all(14),
                    decoration: panel(
                      color: const Color(0xfff6ead6),
                      radius: 16,
                    ),
                    child: SvgPicture.string(
                      svg!,
                      semanticsLabel: 'Artwork preview',
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                if (generationTried && svg == null)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: Text(
                      'Artwork unavailable. You can submit the description as pending.',
                      style: TextStyle(color: muted),
                    ),
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: generating || busy ? null : generate,
                    icon: const Icon(Icons.auto_awesome_outlined),
                    label: Text(
                      generating
                          ? 'Generating…'
                          : svg == null
                          ? 'Generate SVG'
                          : 'Regenerate SVG',
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.icon(
                  onPressed: busy || generating ? null : submit,
                  icon: const Icon(Icons.check_rounded),
                  label: Text(
                    editing == null ? 'Submit entry' : 'Save changes',
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    ];
  }

  void exportMessages(Json p) {
    final es = list(p['entries']);
    final text = StringBuffer('${p['name']} — Seven Threads\n\n');
    for (final e in es) {
      text.writeln(
        '${e['entry_type'] == 'image' ? 'Image description' : 'Message'} · ${e['author_name']}',
      );
      text.writeln(e['content']);
      text.writeln();
    }
    saveFile(
      "${p['id']}-contributions.txt",
      text.toString(),
      'text/plain;charset=utf-8',
    );
  }

  List<Widget> organizerView() {
    final p = exports.where((e) => e['id'] == selected).firstOrNull;
    return [
      Text('Organizer', style: display(40)),
      const SizedBox(height: 8),
      const Text(
        'Prepare each hoodie from its contributions.',
        style: TextStyle(color: muted, fontSize: 17),
      ),
      const SizedBox(height: 20),
      if (organizerToken == null)
        Container(
          decoration: panel(),
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: organizerCode,
                obscureText: true,
                onSubmitted: (_) => organizerLogin(),
                decoration: const InputDecoration(labelText: 'Organizer code'),
              ),
              const SizedBox(height: 14),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton(
                  onPressed: busy ? null : organizerLogin,
                  child: const Text('Open organizer view'),
                ),
              ),
            ],
          ),
        ),
      if (p != null) ...[
        DropdownButtonFormField<String>(
          value: selected,
          decoration: const InputDecoration(labelText: 'Hoodie recipient'),
          items: [
            for (final item in exports)
              DropdownMenuItem(
                value: item['id'] as String,
                child: Text(item['name'] as String),
              ),
          ],
          onChanged:
              (v) => setState(() {
                selected = v;
              }),
        ),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: () => exportMessages(p),
            icon: const Icon(Icons.download_rounded),
            label: const Text('Export contributions'),
          ),
        ),
        const SizedBox(height: 16),
        if (list(p['entries']).isEmpty)
          const Text('No contributions yet.', style: TextStyle(color: muted)),
        for (final e in list(p['entries'])) ...[
          Container(
            decoration: panel(),
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "${e['entry_type'] == 'image' ? 'Image description' : 'Message'} · ${e['author_name']}",
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: thread,
                  ),
                ),
                const SizedBox(height: 8),
                SelectableText(e['content'] as String),
                if (e['generated_svg'] != null) ...[
                  const SizedBox(height: 12),
                  SvgPicture.string(
                    e['generated_svg'] as String,
                    width: 150,
                    height: 150,
                  ),
                  TextButton.icon(
                    onPressed:
                        () => saveFile(
                          "${p['id']}-${e['id']}.svg",
                          e['generated_svg'] as String,
                          'image/svg+xml',
                        ),
                    icon: const Icon(Icons.download_rounded),
                    label: const Text('Download SVG'),
                  ),
                ],
                if (e['generation_status'] == 'pending')
                  const Text('Artwork pending', style: TextStyle(color: muted)),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
      ],
    ];
  }
}

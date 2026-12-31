part of 'main.dart';

class Home extends StatefulWidget {
  const Home({super.key, required this.vault, this.send = sendStudy});
  final Vault vault;
  final Future<void> Function(Submission, String) send;
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  List<Data> entries = [];
  late final book = ResponseBook(widget.vault);
  void refreshResponse() => setState(() => entries = book.current.toList());
  Future<void> switchResponse(Data? record) async {
    await pending;
    if (mounted && !draftError) {
      setState(
        () => entries = book.switchTo(record, settings.shuffleActivities),
      );
    }
  }

  Future<void> markFinished(Data item) async {
    if (!await store(updated(item, {...item, 'finished': true})) && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save this response.')),
      );
    }
  }

  Future<void> pending = Future.value();
  int revision = 0;
  bool draftError = false;
  String get timestamp =>
      DateTime.now().toIso8601String().substring(0, 16).replaceFirst('T', ' ');

  // Replace only this attempt, leaving earlier responses intact.
  List<Data> updated(Data? previous, Data item) => [
    item,
    ...entries.where((e) => !identical(e, previous)),
  ];

  void checkpoint() {
    final id = ++revision;
    pending = pending.then((_) async {
      if (id != revision) return;
      try {
        await book.save(entries);
        draftError = false;
      } catch (_) {
        if (!draftError && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                kIsWeb
                    ? 'Save failed. Keep this tab open. Check storage space or changes in another tab.'
                    : 'Could not save your work. Keep the app open and unlock device storage.',
              ),
            ),
          );
        }
        draftError = true;
      }
    });
  }

  bool loading = true, failed = false, busy = false;
  @override
  void initState() {
    super.initState();
    load();
  }

  DrawingSettings settings = DrawingSettings();
  Future<void> configure() async {
    final next = await Navigator.push<DrawingSettings>(
      context,
      MaterialPageRoute(builder: (_) => DrawingSettingsPage(settings)),
    );
    if (mounted && next != null) {
      setState(() {
        settings = next;
        if (entries.isEmpty) book.arrange(next.shuffleActivities);
      });
    }
  }

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      settings = DrawingSettings.read(prefs);
    } catch (_) {
      /* Preferences are optional for offline responses. */
    }
    try {
      await book.load(settings.shuffleActivities);
      entries = book.current.toList();
      for (final entry in entries) {
        if (!entry.containsKey('exchanges') && entry['inProgress'] != true) {
          entry.addAll(resumeState(entry));
        }
      }
      failed = false;
    } catch (_) {
      failed = true;
    }
    if (mounted) setState(() => loading = false);
  }

  Future<bool> store(List<Data> next) async {
    if (busy) return false;
    setState(() => busy = true);
    try {
      await pending;
      await book.save(next);
      draftError = false;
      if (mounted) setState(() => entries = next);
      return true;
    } catch (_) {
      return false;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Data resumeState(Data result) {
    if (result.containsKey('circles')) {
      final shapes = geometry(result);
      if (!shapes.contains(null)) return {};
      return {
        'inProgress': true,
        'index': resourceOrder(result).firstWhere((i) => shapes[i] == null),
        'freehand':
            result['freehand'] ??
            shapes.whereType<Data>().lastOrNull?.containsKey('outline') ??
            false,
      };
    }
    final page = hcqSections.indexWhere(
      (section) => section.items.any(
        (q) => q.id != '1.1' && result['answers'][q.id] == null,
      ),
    );
    return page < 0
        ? {}
        : {'inProgress': true, 'page': page, 'reviewing': false};
  }

  Future<void> add(bool drawing, [Data? initial]) async {
    Data? current = initial;
    final draft = initial == null
        ? null
        : <String, dynamic>{
            if (drawing) ...{
              'index': resourceOrder(initial).first,
              'freehand': settings.freehand,
            } else ...{
              'page': 0,
              'reviewing': true,
            },
            ...initial,
          };
    void update(Data d) {
      final snapshot = <String, dynamic>{
        ...d,
        'date': timestamp,
        'inProgress': true,
        if (!drawing) 'instrument': hcqVersion,
        'history': d['history'].containsKey('pending')
            ? ResponseHistory(d['history']).finish()
            : {
                ...d['history'] as Data,
                'completedAt': DateTime.now().toUtc().toIso8601String(),
              },
      };
      entries = updated(current, snapshot);
      current = snapshot;
      checkpoint();
    }

    final result = await Navigator.push<Data>(
      context,
      MaterialPageRoute(
        builder: (_) => drawing
            ? GuidedDrawing(
                builder: (panel) => PriorityEditor(
                  it: false,
                  draft: draft,
                  onDraft: update,
                  allowPartial: true,
                  initialAutoAdvance: settings.advance,
                  allowAdvance: settings.allowAdvance,
                  allowMode: settings.allowMode,
                  initialFreehand: settings.freehand,
                  randomize: settings.randomize,
                  guideBuilder: panel,
                ),
              )
            : HcqEditor(it: false, draft: draft, onDraft: update),
      ),
    );
    if (!mounted) return;
    if (result == null) {
      setState(() => busy = true);
      await pending;
      if (mounted) setState(() => busy = false);
      return;
    }
    final item = <String, dynamic>{
      'date': timestamp,
      ...result,
      ...resumeState(result),
      'finished': true,
    };
    while (mounted) {
      if (await store(updated(current, item))) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                drawing
                    ? 'Drawing saved on this device'
                    : 'Answers saved on this device',
              ),
            ),
          );
        }
        return;
      }
      if (!mounted) return;
      final retry = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: const Text('Could not save'),
          content: const Text(
            'Unlock device storage and try again. Your entry is still here.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Keep editing later'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Retry'),
            ),
          ],
        ),
      );
      if (retry != true) return;
    }
  }

  Future<void> review(Data item) async {
    final drawing = item.containsKey('circles');
    final remove = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (ctx) => Scaffold(
          appBar: AppBar(
            title: Text(drawing ? 'My circles' : 'My answers'),
            actions: [
              IconButton(
                tooltip: 'Delete this entry',
                onPressed: () async {
                  final yes = await showDialog<bool>(
                    context: ctx,
                    builder: (d) => AlertDialog(
                      title: const Text('Delete this entry?'),
                      content: Text(
                        'The entry from ${item['date']} will be permanently removed from this device.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(d),
                          child: const Text('Keep'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(d, true),
                          child: const Text('Delete'),
                        ),
                      ],
                    ),
                  );
                  if (yes == true && ctx.mounted) Navigator.pop(ctx, true);
                },
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ),
          body: body([
            Text(item['date'], style: small),
            if (item['inProgress'] == true && item['finished'] != true)
              FilledButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(
                  drawing ? 'Resume drawing' : 'Resume questionnaire',
                ),
              ),
            gap,
            if (drawing) ...[
              DrawingReport(geometry(item), false),
              if (item['guidedChats'] != null)
                SavedDiscussions((item['guidedChats'] as List).cast<Data>()),
              if (item['note'] != '') Text(item['note']),
            ] else
              _HcqSummary(answers: item['answers'], it: false),
            if (item['history'] != null)
              ResponseTimeline(
                item['history'],
                describe: drawing
                    ? null
                    : (id, v) => hcqQuestions[id]!.describe(v),
              ),
            gap,
            FilledButton.icon(
              onPressed: () => openChat(item),
              icon: const Icon(Icons.forum_outlined),
              label: const Text('Discuss this entry'),
            ),
          ]),
        ),
      ),
    );
    if (remove == false && mounted) {
      await add(drawing, item);
      return;
    }
    if (remove == true && mounted) {
      final ok = await store([...entries]..remove(item));
      if (!ok && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not delete the entry. Try again.'),
          ),
        );
      }
    }
  }

  Future<void> openChat([Data? focus]) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatTopics(
          entries: instruments,
          focus: focus,
          exchanges: exchanges,
          onExchange: (local, pair) {
            if (!mounted) return;
            setState(() {
              entries = [
                {
                  'date': timestamp,
                  'exchanges': [
                    ...exchanges,
                    {
                      'local': local,
                      'pair': pair,
                      'at': DateTime.now().toUtc().toIso8601String(),
                    },
                  ],
                },
                ...instruments,
              ];
            });
            checkpoint();
          },
        ),
      ),
    );
    await pending;
    if (mounted) setState(() {});
  }

  Widget body(List<Widget> children) => SafeArea(
    child: Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 920),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 36),
          children: children,
        ),
      ),
    ),
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('SDU Health Capital'),
      actions: [
        if (book.editing == null)
          IconButton(
            tooltip: 'Archive',
            icon: const Icon(Icons.inventory_2_outlined),
            onPressed: loading || failed || busy ? null : archive,
          ),
        IconButton(
          tooltip: 'Settings',
          icon: const Icon(Icons.settings_outlined),
          onPressed: loading ? null : configure,
        ),
        IconButton(
          tooltip: 'About and privacy',
          icon: const Icon(Icons.info_outline),
          onPressed: () => showAboutDialog(
            context: context,
            applicationName: 'SDU Health Capital',
            applicationVersion: '0.3.0 • Research preview',
            children: const [
              Text(
                'Use fictional information while testing. Responses, including partial ones, are encrypted on this device. Open a saved entry to delete it. Guided chats are saved with drawings. Chat exchanges are saved with this response. Submitted versions remain in the encrypted archive. UCloud AI receives selected context and messages in remote mode. Only a confirmed submission sends records or a local transcript to SDU Nextcloud.',
              ),
              gap,
              SelectableText(
                'CPW Health Capital Questionnaire • Schneider-Kamp et al. (2026). English digital adaptation, CC BY 4.0.\nhttps://doi.org/10.3389/fpubh.2026.1829250.s001\nhttps://creativecommons.org/licenses/by/4.0/',
              ),
              gap,
              SelectableText(
                '12 Circles Drawing Technique • Digital adaptation with paraphrased labels and area rankings. Beltoft, Nielsen, Askegaard and Schneider-Kamp (2026). Article licensed CC BY-NC 4.0.\nhttps://doi.org/10.1177/16094069261417903\nhttps://creativecommons.org/licenses/by-nc/4.0/',
              ),
            ],
          ),
        ),
      ],
    ),
    body: loading
        ? const Center(child: CircularProgressIndicator())
        : failed
        ? body([
            const Text(
              kIsWeb
                  ? 'Cannot open saved entries. Allow site storage and use a secure browser window.'
                  : 'Unable to open saved entries. Unlock this device and try again.',
            ),
            gap,
            FilledButton(onPressed: load, child: const Text('Retry')),
          ])
        : AbsorbPointer(absorbing: busy, child: checklist()),
  );
}

part of 'main.dart';

class Home extends StatefulWidget {
  const Home({super.key, required this.vault});
  final Vault vault;
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  List<Data> entries = [];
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
        await widget.vault.save(entries);
        draftError = false;
      } catch (_) {
        if (!draftError && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Could not save your work. Keep the app open and unlock device storage.',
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

  static const _advanceKey = 'cdt.autoAdvance';
  bool autoAdvance = false;
  Future<void> rememberAdvance(bool enabled) async {
    autoAdvance = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (await prefs.setBool(_advanceKey, enabled)) return;
    } catch (_) {}
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Auto-advance changed for this session only.'),
        ),
      );
    }
  }

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      autoAdvance = prefs.getBool(_advanceKey) ?? false;
    } catch (_) {
      /* Preferences are optional for offline responses. */
    }
    try {
      entries = await widget.vault.load();
      for (final entry in entries) {
        if (entry['inProgress'] != true) entry.addAll(resumeState(entry));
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
      await widget.vault.save(next);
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
        'index': shapes.indexOf(null),
        'freehand':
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
                  draft: initial,
                  onDraft: update,
                  allowPartial: true,
                  initialAutoAdvance: autoAdvance,
                  onAutoAdvance: rememberAdvance,
                  guideBuilder: panel,
                ),
              )
            : HcqEditor(it: false, draft: initial, onDraft: update),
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
            if (item['inProgress'] == true)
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

  void openChat([Data? focus]) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatSetup(entries: entries, focus: focus),
      ),
    );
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
  Widget instrument(bool drawing, {bool wide = false}) {
    final last = entries
        .where((e) => e.containsKey('circles') == drawing)
        .firstOrNull;
    final draft = last?['inProgress'] == true ? last : null;
    return panel([
      Row(
        children: [
          CircleAvatar(
            radius: 23,
            backgroundColor: drawing ? peach : mint,
            child: Icon(
              drawing ? Icons.bubble_chart_outlined : Icons.checklist_rounded,
              color: ink,
            ),
          ),
          const Spacer(),
          Text(drawing ? '12-CDT' : 'HCQ', style: small),
        ],
      ),
      gap,
      Text(drawing ? 'My priorities' : 'My resources', style: heading),
      const SizedBox(height: 6),
      Text(
        drawing ? 'Draw 12 circles to show what matters most to you.' : 'Explore the people, knowledge and support you can draw on in six short sections.',
        style: const TextStyle(height: 1.45),
      ),
      gap,
      if (wide) const Spacer(),
      if (last != null) ...[
        Text(
          draftError ? 'Unsaved changes' : 'Saved ${last['date']}',
          style: small,
        ),
        const SizedBox(height: 8),
      ],
      if (draft != null) ...[
        Text(
          drawing
              ? '${geometry(draft).whereType<Data>().length} of 12 drawn'
              : '${_answered(draft['answers'])} of 56 answered',
          style: strong,
        ),

        const SizedBox(height: 8),
      ],
      FilledButton(
        onPressed: () => add(drawing, draft),
        child: Text(
          draft != null
              ? (drawing ? 'Resume drawing' : 'Resume questionnaire')
              : drawing
              ? (last == null ? 'Draw my circles' : 'New drawing')
              : (last == null ? 'Start questionnaire' : 'New questionnaire'),
        ),
      ),
      if (draft != null)
        TextButton(
          onPressed: () => add(drawing),
          child: Text(drawing ? 'New drawing' : 'New questionnaire'),
        ),
      if (last != null) ...[
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () => review(last),
          child: Text(drawing ? 'View drawing' : 'View answers'),
        ),
      ],
    ]);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('SDU Health Capital'),
      actions: [
        IconButton(
          tooltip: 'About and privacy',
          icon: const Icon(Icons.info_outline),
          onPressed: () => showAboutDialog(
            context: context,
            applicationName: 'SDU Health Capital',
            applicationVersion: '0.2.0 • Research preview',
            children: const [
              Text(
                'Use fictional information while testing. Responses, including partial ones, are encrypted on this device. Open a saved entry to delete it. Guided chats are saved with drawings. Standalone chats are temporary. UCloud AI receives selected context and messages in remote mode. Only a confirmed submission sends records or a local transcript to SDU Nextcloud.',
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
              'Unable to open saved entries. Unlock this device and try again.',
            ),
            gap,
            FilledButton(onPressed: load, child: const Text('Retry')),
          ])
        : AbsorbPointer(
            absorbing: busy,
            child: body([
              const Text(
                'What matters to you?',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 32,
                  height: 1.1,
                  letterSpacing: -1,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Start with either activity. Both work offline.',
                style: TextStyle(color: muted, fontSize: 16),
              ),
              gap,
              if (draftError)
                TextButton(
                  onPressed: () => store(entries),
                  child: const Text(
                    'Changes only in memory. Unlock storage and retry saving.',
                  ),
                ),
              LayoutBuilder(
                builder: (_, box) => box.maxWidth < 630
                    ? stack([instrument(false), gap, instrument(true)])
                    : IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(child: instrument(false, wide: true)),
                            const SizedBox(width: 16),
                            Expanded(child: instrument(true, wide: true)),
                          ],
                        ),
                      ),
              ),
              gap,
              panel([
                const Row(
                  children: [
                    Icon(Icons.forum_outlined, color: pine),
                    SizedBox(width: 10),
                    Expanded(child: Text('Talk it through', style: strong)),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  entries.isEmpty
                      ? 'Save an activity to reflect on your answers in a conversation.'
                      : 'Discuss your answers or explore the priorities you haven’t drawn yet. Choose what to include.',
                ),
                if (entries.isNotEmpty) ...[
                  gap,
                  FilledButton(
                    onPressed: () => openChat(),
                    child: const Text('Set up a chat'),
                  ),
                ],
              ], color: mint),
              gap,
              if (entries.isNotEmpty) ...[
                const Text('Saved on this device', style: strong),
                const SizedBox(height: 8),
                for (final e in entries)
                  ListTile(
                    leading: Icon(
                      e.containsKey('circles')
                          ? Icons.bubble_chart_outlined
                          : Icons.checklist,
                    ),
                    title: Text(
                      e.containsKey('circles')
                          ? '12-CDT · ${geometry(e).whereType<Data>().length} of 12 drawn'
                          : 'HCQ · ${_answered(e['answers'])} of 56 answered',
                    ),
                    subtitle: Text(e['date']),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => review(e),
                  ),
                gap,
                OutlinedButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => StudyView(entries: entries),
                    ),
                  ),
                  icon: const Icon(Icons.cloud_upload_outlined),
                  label: const Text('Share with a study via SDU Nextcloud'),
                ),
                gap,
              ],
              const Text(
                'Research preview · Use fictional information only. For reflection, not medical advice.',
                style: small,
              ),
            ]),
          ),
  );
}

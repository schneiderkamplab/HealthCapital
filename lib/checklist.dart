part of 'main.dart';

extension _Checklist on _HomeState {
  List<Data> get instruments =>
      entries.where((e) => !e.containsKey('exchanges')).toList();
  List<Data> get exchanges => recordsOf(
    entries
            .where((e) => e.containsKey('exchanges'))
            .firstOrNull?['exchanges'] ??
        [],
  );
  List<Data> get localTranscript => [
    for (final e in exchanges)
      if (e['local'] == true) ...recordsOf(e['pair']),
  ];
  Data? activity(int id) => instruments
      .where((e) => e.containsKey('circles') == (id == 1))
      .firstOrNull;
  bool done(int id) {
    if (id == 2) return exchanges.isNotEmpty;
    final item = activity(id);
    return item != null &&
        (item['finished'] == true || item['inProgress'] != true);
  }

  Future<void> submit() async {
    var newEntry = false;
    await pending;
    if (!mounted || draftError) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => StudyView(
          entries: instruments,
          transcript: localTranscript,
          amends: book.editing?['receipt'],
          send: widget.send,
          afterUpload: (upload) async {
            await book.finish(entries, upload, settings.shuffleActivities);
            newEntry = book.current.isEmpty;
            if (mounted) refreshResponse();
          },
        ),
      ),
    );
    if (mounted && widget.chooseLanguage && newEntry) {
      Language.current = Language('en', const {});
      participantLanguage.value = null;
    }
  }

  Future<void> archive() async {
    await pending;
    if (!mounted || draftError) return;
    final choice = await Navigator.push<Data>(
      context,
      MaterialPageRoute(
        builder: (archiveContext) => Scaffold(
          appBar: AppBar(title: Text(tr('Archive'))),
          body: body([
            if (book.archive.isEmpty)
              Text(tr('Submitted responses will appear here.')),
            for (final record in book.archive)
              Card(
                child: ExpansionTile(
                  title: Text(
                    record['legacyDate'] ??
                        DateTime.parse(record['submittedAt'])
                            .toLocal()
                            .toString()
                            .substring(0, 16),
                  ),
                  subtitle: Text(
                    record['receipt'] == null
                        ? tr('Earlier saved entry')
                        : '${record['amends'] == null ? tr("Submitted") : tr("Amendment")} · ${record['receipt']}',
                  ),
                  children: [
                    for (final e in recordsOf(record['snapshot']))
                      ExpansionTile(
                        title: Text(
                          e.containsKey('circles')
                              ? '12-CDT'
                              : e.containsKey('answers')
                              ? 'HCQ'
                              : tr('Chat'),
                        ),
                        children: [
                          if (e.containsKey('circles')) ...[
                            DrawingReport(geometry(e), false),
                            if (e['note'] != '') Text(e['note']),
                            if (e['guidedChats'] != null)
                              SavedDiscussions(recordsOf(e['guidedChats'])),
                          ] else if (e.containsKey('answers'))
                            _HcqSummary(
                              answers: e['answers'],
                              order: HcqOrder.restore(e),
                            )
                          else
                            for (final exchange in recordsOf(e['exchanges']))
                              for (final m in recordsOf(exchange['pair']))
                                ListTile(
                                  title: Text(
                                    m['role'] == 'user'
                                        ? tr('You')
                                        : tr('Assistant'),
                                  ),
                                  subtitle: Text(m['content']),
                                ),
                        ],
                      ),
                    if (record['submitted'] != null)
                      ExpansionTile(
                        title: Text(tr('What was sent')),
                        children: [SelectableText(record['submitted'])],
                      ),
                    Padding(
                      padding: EdgeInsets.all(12),
                      child: Text(
                        tr(
                          'Edit a copy of the complete local response. Check what to include again before resubmitting.',
                        ),
                      ),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(archiveContext, record),
                      child: Text(
                        record.containsKey('draft')
                            ? tr('Resume amendment')
                            : tr('Amend response'),
                      ),
                    ),
                    gap,
                  ],
                ),
              ),
          ]),
        ),
      ),
    );
    if (mounted && choice != null) switchResponse(choice);
  }

  Widget task(int id) {
    final item = activity(id);
    final draw = id == 1, chat = id == 2;
    final complete = done(id);
    final label = chat
        ? tr('Talk it through')
        : draw
        ? tr('My health priorities')
        : tr('My everyday life');
    final status = chat
        ? exchanges.isEmpty
              ? tr(
                  'Chat with a virtual assistant about what helps you stay well.',
                )
              : exchanges.length == 1
              ? tr('1 chat exchange saved')
              : tr("{0} chat exchanges saved", [exchanges.length])
        : item == null
        ? draw
              ? tr(
                  'Draw bigger circles for the things that matter more to you.',
                )
              : tr('Answer questions about your home, health care and support.')
        : draw
        ? tr("{0} of 12 answered", [geometry(item).whereType<Data>().length])
        : tr("{0} of 56 questions answered", [_answered(item['answers'])]);
    final actions = Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        FilledButton(
          onPressed: chat ? () => openChat() : () => add(draw, item),
          child: Text(
            chat
                ? exchanges.isEmpty
                      ? tr('Open chat')
                      : tr('Continue chat')
                : item == null
                ? draw
                      ? tr('Draw my circles')
                      : tr('Start questionnaire')
                : item['inProgress'] != true
                ? draw
                      ? tr('Edit drawing')
                      : tr('Edit answers')
                : draw
                ? tr('Resume drawing')
                : tr('Resume questionnaire'),
          ),
        ),
        if (!chat && item != null) ...[
          OutlinedButton(
            onPressed: () => review(item),
            child: Text(draw ? tr('View drawing') : tr('View answers')),
          ),
          if (!complete && canShare(item))
            TextButton(
              onPressed: () => markFinished(item),
              child: Text(tr('Finish with partial answers')),
            ),
        ],
      ],
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: complete ? pine : line),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: LayoutBuilder(
            builder: (context, box) {
              final wide =
                  box.maxWidth >= 630 &&
                  MediaQuery.textScalerOf(context).scale(16) <= 19;
              final info = Row(
                children: [
                  HcqArt(
                    section: const [0, 6, 2][id],
                    width: wide
                        ? 106
                        : box.maxWidth < 290
                        ? 58
                        : 78,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: stack([
                      Row(
                        children: [
                          if (complete) ...[
                            Icon(
                              Icons.check_circle,
                              color: pine,
                              size: 20,
                              semanticLabel: tr('Complete'),
                            ),
                            const SizedBox(width: 6),
                          ],
                          Expanded(child: Text(label, style: strong)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(status, style: small),
                    ]),
                  ),
                ],
              );
              if (wide) {
                return Row(
                  children: [
                    Expanded(child: info),
                    const SizedBox(width: 16),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: box.maxWidth * .45),
                      child: actions,
                    ),
                  ],
                );
              }
              return stack([info, const SizedBox(height: 10), actions]);
            },
          ),
        ),
      ),
    );
  }

  Widget welcome(int count) => panel([
    LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth > 460;
        return Row(
          children: [
            Expanded(
              child: stack([
                Text(tr('What matters for your health?'), style: heading),
                const SizedBox(height: 6),
                Text(
                  kIsWeb
                      ? tr(
                          'Web preview · Use fictional information only. Start anywhere.',
                        )
                      : tr(
                          'Start anywhere. Take a break and come back anytime.',
                        ),
                  style: small,
                ),
                const SizedBox(height: 12),
                Text(tr("{0} of 3 complete", [count]), style: strong),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerLeft,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 320),
                    child: Row(
                      children: [
                        for (int i = 0; i < 3; i++) ...[
                          if (i != 0) const SizedBox(width: 5),
                          Expanded(
                            child: Container(
                              height: 7,
                              decoration: BoxDecoration(
                                color: i < count ? pine : Colors.white,
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ]),
            ),
            const SizedBox(width: 8),
            HcqArt(section: 5, width: wide ? 190 : box.maxWidth * .32),
          ],
        );
      },
    ),
  ], color: mint);

  Widget checklist() {
    final count = book.order.where(done).length;
    final amendment = book.editing?['receipt'] != null;
    final eligible = instruments.any(canShare) || localTranscript.isNotEmpty;
    return body([
      if (book.editing != null)
        ListTile(
          title: Text(
            book.editing!['receipt'] == null
                ? tr('Earlier response')
                : tr("Amending {0}", [book.editing!['receipt']]),
          ),
          trailing: OutlinedButton(
            onPressed: () => switchResponse(null),
            child: Text(tr('Save & return')),
          ),
        ),
      welcome(count),
      gap,
      if (draftError)
        TextButton(
          onPressed: () => store(entries),
          child: Text(
            kIsWeb
                ? tr('Retry saving in this browser')
                : tr('Unlock storage and retry saving.'),
          ),
        ),
      stack([for (final id in book.order) task(id)]),
      panel([
        Text(
          amendment ? tr('Resubmit results') : tr('Submit results'),
          style: strong,
        ),
        const SizedBox(height: 6),
        Text(
          count == 3
              ? tr(
                  'Choose what to share with the research team. You’ll review it before sending.',
                )
              : tr(
                  'You can share what you’ve done so far, even if you haven’t finished all three activities.',
                ),
          style: small,
        ),
        if (!eligible && exchanges.isNotEmpty)
          Text(
            tr(
              'Chats with UCloud AI can’t be submitted. You can share your answers, your drawing or a chat with the on-device assistant.',
            ),
          ),
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: eligible && !draftError ? submit : null,
          icon: const Icon(Icons.cloud_upload_outlined),
          label: Text(
            amendment
                ? tr('Review resubmission')
                : count == 3
                ? tr('Review submission')
                : tr('Review partial submission'),
          ),
        ),
      ], color: const Color(0xfffff4e4)),
      gap,
      Text(
        kIsWeb
            ? tr(
                'Anyone using this browser profile can reopen your responses. Clearing site data removes them. For reflection, not medical advice.',
              )
            : tr(
                'Research preview · Use fictional information only. For reflection, not medical advice.',
              ),
        style: small,
      ),
    ]);
  }
}

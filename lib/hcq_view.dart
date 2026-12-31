part of 'main.dart';

int _answered(Data answers) =>
    answers.length - (answers.containsKey('1.1') ? 1 : 0);

class _HcqSummary extends StatelessWidget {
  const _HcqSummary({required this.answers, required this.order, this.edit});
  final Data answers;
  final HcqOrder order;
  final ValueChanged<int>? edit;
  @override
  Widget build(BuildContext context) => stack([
    for (final (i, section) in order.sections.indexed)
      ExpansionTile(
        key: ValueKey(i),
        leading: HcqArt(section: section.index, width: 42),
        title: Text('${i + 1} · ${section.title}'),
        subtitle: Text(
          '${section.items.where((q) => answers.containsKey(q.id) && q.id != "1.1").length}/${section.items.length - (section.index == 0 ? 1 : 0)}',
        ),
        children: [
          if (edit != null)
            TextButton(
              onPressed: () => edit!(i),
              child: Text(tr('Edit section')),
            ),
          for (final q in section.items)
            ListTile(
              title: Text('${order.number(i, q)} · ${q.label}', style: strong),
              subtitle: Text(
                answers[q.id] == null
                    ? (tr('Unanswered'))
                    : q.describe(answers[q.id]),
              ),
            ),
        ],
      ),
  ]);
}

class HcqEditor extends StatefulWidget {
  const HcqEditor({super.key, this.draft, this.onDraft, this.settings});
  final Data? draft;
  final DrawingSettings? settings;
  final ValueChanged<Data>? onDraft;
  @override
  State<HcqEditor> createState() => _HcqEditorState();
}

class _HcqEditorState extends State<HcqEditor> {
  final answers = <String, dynamic>{};
  late final ResponseHistory history;
  late final HcqOrder order;
  @override
  void initState() {
    super.initState();
    final d = widget.draft;
    history = ResponseHistory(d?['history']);
    order = d != null
        ? HcqOrder.restore(d)
        : HcqOrder.create(
            shuffleSections: widget.settings?.shuffleSections ?? false,
            shuffleQuestions: widget.settings?.shuffleQuestions ?? false,
            shuffleOptions: widget.settings?.shuffleOptions ?? false,
          );
    if (d == null && order.custom) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) checkpoint();
      });
    }
    if (d == null) return;
    page = d['page'];
    reviewing = d['reviewing'];
    answers.addAll(d['answers']);
  }

  void checkpoint() {
    if (!order.custom &&
        answers.isEmpty &&
        history.length == 0 &&
        widget.draft == null &&
        !_edited) {
      return;
    }
    widget.onDraft?.call({
      'answers': Data.of(answers),
      ...order.metadata,
      'page': page,
      'reviewing': reviewing,
      'history': history.snapshot(),
    });
  }

  @override
  void dispose() {
    history.dispose();
    super.dispose();
  }

  int page = 0;
  bool reviewing = false;
  final _fields = <String, GlobalKey>{};
  String? _highlight;

  Future<void> advance() async {
    final missing = order.sections[page].items
        .where((q) => q.id != '1.1' && !answers.containsKey(q.id))
        .toList();
    if (missing.isNotEmpty) {
      FocusScope.of(context).unfocus();
      final count = missing.length;
      final skip = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          scrollable: true,
          title: Text(
            count == 1
                ? tr('One unanswered question')
                : tr("{0} unanswered questions", [count]),
          ),
          content: Text(
            count == 1
                ? tr('Would you like to answer it before leaving this section?')
                : tr(
                    'Would you like to answer them before leaving this section?',
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(
                count == 1
                    ? tr('Skip this question')
                    : tr('Skip remaining questions'),
              ),
            ),
            FilledButton(
              autofocus: true,
              onPressed: () => Navigator.pop(dialog, false),
              child: Text(
                count == 1 ? tr('Answer question') : tr('Answer questions'),
              ),
            ),
          ],
        ),
      );
      if (!mounted) return;
      if (skip != true) {
        final id = missing.first.id;
        setState(() => _highlight = id);
        await Scrollable.ensureVisible(
          _fields[id]!.currentContext!,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 280),
          curve: Curves.easeOut,
        );
        return;
      }
    }
    go(reviewing ? hcqSections.length : page + 1);
  }

  void go(int next) {
    _highlight = null;
    history.flush();
    FocusScope.of(context).unfocus();
    setState(() => page = next);
    checkpoint();
  }

  bool _edited = false;
  void change(String key, dynamic value, {bool typing = false}) {
    _edited = true;
    if (key == _highlight) _highlight = null;
    history.answer(
      key,
      value,
      typing: typing,
      valid: value == null || hcqQuestions[key]!.valid(value),
    );
    setState(() {
      if (value == null) {
        answers.remove(key);
      } else {
        answers[key] = value;
      }
    });
    checkpoint();
  }

  @override
  Widget build(BuildContext context) {
    final end = hcqSections.length;
    final section = page == end ? null : order.sections[page];
    final invalid =
        section?.items
            .where((q) => answers.containsKey(q.id) && !q.valid(answers[q.id]))
            .toList() ??
        [];
    final data = {'instrument': hcqVersion, 'answers': answers};
    final canSubmit = validHcq(data) && _answered(answers) > 0;
    final finish = page == end;
    return Scaffold(
      appBar: AppBar(
        title: Text('HCQ · ${_answered(answers)}/56'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(tr('Close')),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              children: [
                LinearProgressIndicator(value: _answered(answers) / 56),
                Expanded(
                  child: SingleChildScrollView(
                    key: ValueKey(page),
                    padding: const EdgeInsets.all(16),
                    child: stack([
                      if (section != null) ...[
                        HcqHeading(
                          section: section.index,
                          title: '${page + 1}/$end · ${section.title}',
                          style: heading,
                        ),
                        gap,
                        if (page == 0) ...[
                          panel([
                            Text(
                              tr(
                                'Use fictional answers only. Skip any question. Saving keeps earlier answers and their times. Your answers are saved as you go. You can resume or discuss them at any time.',
                              ),
                              style: strong,
                            ),
                            Text(
                              tr(
                                'Answers are saved locally. You choose what goes into chat.',
                              ),
                            ),
                            const Text(
                              'CPW Health Capital Questionnaire · Schneider-Kamp et al. (2026) · CC BY 4.0 · Digital adaptation',
                              style: small,
                            ),
                            const SelectableText(
                              'https://doi.org/10.3389/fpubh.2026.1829250.s001',
                              style: small,
                            ),
                          ], color: mint),
                          if (Language.current.code != 'en')
                            Text(
                              tr('Draft translation for review'),
                              style: strong,
                            ),
                          gap,
                        ],
                        Text(section.intro),
                        gap,
                        for (final q in section.items) ...[
                          _HcqField(
                            key: _fields.putIfAbsent(q.id, GlobalKey.new),
                            highlighted: _highlight == q.id,
                            q: q,
                            number: order.number(page, q),
                            optionIds: order.choices[q.id] ?? const [],
                            value: answers[q.id],
                            onChanged: (v) => change(q.id, v),
                            onTyped: (v) => change(q.id, v, typing: true),
                            commit: () => history.flush(q.id),
                          ),
                          gap,
                        ],
                      ] else ...[
                        Text(tr('Review your responses'), style: heading),
                        gap,
                        Text(
                          tr(
                            'Open a section to check or edit it. Skipped items stay blank.',
                          ),
                        ),
                        _HcqSummary(
                          answers: answers,
                          order: order,
                          edit: (i) {
                            reviewing = true;
                            go(i);
                          },
                        ),
                        gap,
                        Text(tr('Save an encrypted copy on this device.')),
                        Text(
                          tr('Choose what to include when you open Chat.'),
                          style: small,
                        ),
                        Text(
                          tr(
                            'Response history includes times, earlier answers and cleared entries.',
                          ),
                          style: small,
                        ),
                        if (!canSubmit)
                          Text(
                            tr(
                              'Answer at least one question beyond the ID to save.',
                            ),
                          ),
                      ],
                    ]),
                  ),
                ),
                if (invalid.isNotEmpty)
                  Text(
                    "${tr('Check')} ${invalid.map((q) => order.number(page, q)).join(', ')}",
                  ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Wrap(
                    spacing: 8,
                    children: [
                      if (page > 0)
                        TextButton(
                          onPressed: invalid.isNotEmpty
                              ? null
                              : () {
                                  reviewing = false;
                                  go(page - 1);
                                },
                          child: Text(tr('Back')),
                        ),
                      if (finish)
                        FilledButton(
                          onPressed: canSubmit
                              ? () => Navigator.pop(context, {
                                  ...data,
                                  'history': history.finish(),
                                  ...order.metadata,
                                })
                              : null,
                          child: Text(tr('Save answers')),
                        )
                      else
                        FilledButton(
                          onPressed: invalid.isNotEmpty ? null : advance,
                          child: Text(
                            reviewing || page == end - 1
                                ? tr('Review answers')
                                : tr('Next section'),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HcqField extends StatelessWidget {
  const _HcqField({
    super.key,
    required this.q,
    required this.optionIds,
    required this.number,
    required this.highlighted,
    required this.value,
    required this.onChanged,
    required this.onTyped,
    required this.commit,
  });
  final HcqItem q;
  final List<int> optionIds;
  final String number;
  final bool highlighted;
  final dynamic value;
  final ValueChanged<dynamic> onChanged, onTyped;
  final VoidCallback commit;
  @override
  Widget build(BuildContext context) {
    final picked = value is Data ? List<int>.from(value['selected']) : <int>[];
    void choose(int i) {
      final next = q.multiple ? [...picked] : <int>[];
      if (!next.remove(i)) next.add(i);
      next.sort();
      onChanged(
        next.isEmpty
            ? null
            : {
                'selected': next,
                if (next.contains(q.other) && value?['other'] != null)
                  'other': value['other'],
              },
      );
    }

    return Focus(
      onFocusChange: (focused) {
        if (!focused) commit();
      },
      child: panel([
        Material(
          type: MaterialType.transparency,
          child: stack([
            Text('$number · ${q.label}', style: strong),
            if (q.options.isEmpty)
              TextFormField(
                initialValue: value as String?,
                maxLength: q.numeric ? 11 : 100,
                keyboardType: q.numeric
                    ? TextInputType.numberWithOptions(decimal: !q.count)
                    : TextInputType.text,
                onFieldSubmitted: (_) => commit(),
                onChanged: (v) => onTyped(v.trim().isEmpty ? null : v.trim()),
                decoration: InputDecoration(
                  labelText: q.label,
                  errorText: value != null && !q.valid(value)
                      ? (q.count
                            ? tr('Enter a whole number')
                            : tr('Enter a positive number'))
                      : null,
                ),
              )
            else ...[
              if (q.multiple)
                for (final i in optionIds)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: picked.contains(i),
                    onChanged: (_) => choose(i),
                    title: Text(q.options[i]),
                  )
              else
                RadioGroup<int>(
                  groupValue: picked.firstOrNull,
                  onChanged: (i) {
                    if (i != null) choose(i);
                  },
                  child: stack([
                    for (final i in optionIds)
                      RadioListTile<int>(
                        contentPadding: EdgeInsets.zero,
                        value: i,
                        title: Text(q.options[i]),
                      ),
                  ]),
                ),
              if (picked.contains(q.other))
                TextFormField(
                  initialValue: value['other'],
                  maxLength: 500,
                  decoration: InputDecoration(labelText: tr('Other · specify')),
                  onFieldSubmitted: (_) => commit(),
                  onChanged: (v) => onTyped({'selected': picked, 'other': v}),
                ),
              if (value != null)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => onChanged(null),
                    child: Text(tr('Clear answer')),
                  ),
                ),
            ],
          ]),
        ),
      ], color: highlighted ? mint : Colors.white),
    );
  }
}

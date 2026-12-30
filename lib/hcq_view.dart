part of 'main.dart';

int _answered(Data answers) =>
    answers.length - (answers.containsKey('1.1') ? 1 : 0);

class _HcqSummary extends StatelessWidget {
  const _HcqSummary({required this.answers, required this.it, this.edit});
  final Data answers;
  final bool it;
  final ValueChanged<int>? edit;
  @override
  Widget build(BuildContext context) => stack([
    for (final (i, section) in hcqSections.indexed)
      ExpansionTile(
        key: ValueKey(i),
        leading: HcqArt(section: i, width: 42),
        title: Text('${i + 1} · ${section.title}'),
        subtitle: Text(
          '${section.items.where((q) => answers.containsKey(q.id) && q.id != "1.1").length}/${section.items.length - (i == 0 ? 1 : 0)}',
        ),
        children: [
          if (edit != null)
            TextButton(
              onPressed: () => edit!(i),
              child: Text(it ? 'Modifica sezione' : 'Edit section'),
            ),
          for (final q in section.items)
            ListTile(
              title: Text('${q.id} · ${q.label}', style: strong),
              subtitle: Text(
                answers[q.id] == null
                    ? (it ? 'Senza risposta' : 'Unanswered')
                    : q.describe(answers[q.id]),
              ),
            ),
        ],
      ),
  ]);
}

class HcqEditor extends StatefulWidget {
  const HcqEditor({super.key, required this.it, this.draft, this.onDraft});
  final Data? draft;
  final ValueChanged<Data>? onDraft;
  final bool it;
  @override
  State<HcqEditor> createState() => _HcqEditorState();
}

class _HcqEditorState extends State<HcqEditor> {
  final answers = <String, dynamic>{};
  late final ResponseHistory history;
  @override
  void initState() {
    super.initState();
    final d = widget.draft;
    history = ResponseHistory(d?['history']);
    if (d == null) return;
    page = d['page'];
    reviewing = d['reviewing'];
    answers.addAll(d['answers']);
  }

  void checkpoint() {
    if (answers.isEmpty &&
        history.length == 0 &&
        widget.draft == null &&
        !_edited) {
      return;
    }
    widget.onDraft?.call({
      'answers': Data.of(answers),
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
  String t(String en, String it) => widget.it ? it : en;
  void go(int next) {
    history.flush();
    FocusScope.of(context).unfocus();
    setState(() => page = next);
    checkpoint();
  }

  bool _edited = false;
  void change(String key, dynamic value, {bool typing = false}) {
    _edited = true;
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
    final section = page == end ? null : hcqSections[page];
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
            child: Text(t('Close', 'Chiudi')),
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
                          section: page,
                          title: '${page + 1}/$end · ${section.title}',
                          style: heading,
                        ),
                        gap,
                        if (page == 0) ...[
                          panel([
                            Text(
                              t(
                                'Use fictional answers only. Skip any question. Saving keeps earlier answers and their times. Your answers are saved as you go. You can resume or discuss them at any time.',
                                'Usa solo risposte fittizie. Puoi saltare le domande. Il salvataggio include le risposte precedenti e gli orari. La bozza resta sul dispositivo.',
                              ),
                              style: strong,
                            ),
                            Text(
                              t(
                                'Answers are saved locally. You choose what goes into chat.',
                                'Le risposte salvate qui restano su questo dispositivo.',
                              ),
                            ),
                            const Text(
                              'CPW Health Capital Questionnaire · Schneider-Kamp et al. (2026) · CC BY 4.0 · English digital adaptation',
                              style: small,
                            ),
                            const SelectableText(
                              'https://doi.org/10.3389/fpubh.2026.1829250.s001',
                              style: small,
                            ),
                          ], color: mint),
                          gap,
                        ],
                        Text(section.intro),
                        gap,
                        for (final q in section.items) ...[
                          _HcqField(
                            key: ValueKey(q.id),
                            q: q,
                            value: answers[q.id],
                            it: widget.it,
                            onChanged: (v) => change(q.id, v),
                            onTyped: (v) => change(q.id, v, typing: true),
                            commit: () => history.flush(q.id),
                          ),
                          gap,
                        ],
                      ] else ...[
                        Text(
                          t('Review your responses', 'Controlla le risposte'),
                          style: heading,
                        ),
                        gap,
                        Text(
                          t(
                            'Open a section to check or edit it. Skipped items stay blank.',
                            'Apri una sezione per controllarla o modificarla. Le domande saltate restano vuote.',
                          ),
                        ),
                        _HcqSummary(
                          answers: answers,
                          it: widget.it,
                          edit: (i) {
                            reviewing = true;
                            go(i);
                          },
                        ),
                        gap,
                        Text(
                          t(
                            'Save an encrypted copy on this device.',
                            'Il salvataggio conserva le risposte su questo dispositivo.',
                          ),
                        ),
                        Text(
                          t(
                            'Choose what to include when you open Chat.',
                            'Scegli cosa includere quando apri la chat.',
                          ),
                          style: small,
                        ),
                        Text(
                          t(
                            'Response history includes times, earlier answers and cleared entries.',
                            'La cronologia include orari, risposte precedenti e risposte cancellate.',
                          ),
                          style: small,
                        ),
                        if (!canSubmit)
                          Text(
                            t(
                              'Answer at least one question beyond the ID to save.',
                              'Rispondi ad almeno una domanda oltre all’ID per salvare.',
                            ),
                          ),
                      ],
                    ]),
                  ),
                ),
                if (invalid.isNotEmpty)
                  Text(
                    "${t('Check', 'Controlla')} ${invalid.map((q) => q.id).join(', ')}",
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
                          child: Text(t('Back', 'Indietro')),
                        ),
                      if (finish)
                        FilledButton(
                          onPressed: canSubmit
                              ? () => Navigator.pop(context, {
                                  ...data,
                                  'history': history.finish(),
                                })
                              : null,
                          child: Text(t('Save answers', 'Salva risposte')),
                        )
                      else
                        FilledButton(
                          onPressed: invalid.isNotEmpty
                              ? null
                              : () => go(reviewing ? end : page + 1),
                          child: Text(
                            reviewing || page == end - 1
                                ? t('Review answers', 'Rivedi risposte')
                                : t('Next section', 'Sezione successiva'),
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
    required this.value,
    required this.onChanged,
    required this.onTyped,
    required this.commit,
    required this.it,
  });
  final HcqItem q;
  final dynamic value;
  final ValueChanged<dynamic> onChanged, onTyped;
  final VoidCallback commit;
  final bool it;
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
            Text('${q.id} · ${q.label}', style: strong),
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
                            ? 'Enter a whole number'
                            : 'Enter a positive number')
                      : null,
                ),
              )
            else ...[
              if (q.multiple)
                for (final (i, opt) in q.options.indexed)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: picked.contains(i),
                    onChanged: (_) => choose(i),
                    title: Text(opt),
                  )
              else
                RadioGroup<int>(
                  groupValue: picked.firstOrNull,
                  onChanged: (i) {
                    if (i != null) choose(i);
                  },
                  child: stack([
                    for (final (i, opt) in q.options.indexed)
                      RadioListTile<int>(
                        contentPadding: EdgeInsets.zero,
                        value: i,
                        title: Text(opt),
                      ),
                  ]),
                ),
              if (picked.contains(q.other))
                TextFormField(
                  initialValue: value['other'],
                  maxLength: 500,
                  decoration: const InputDecoration(
                    labelText: 'Other · specify',
                  ),
                  onFieldSubmitted: (_) => commit(),
                  onChanged: (v) => onTyped({'selected': picked, 'other': v}),
                ),
              if (value != null)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => onChanged(null),
                    child: Text(it ? 'Cancella risposta' : 'Clear answer'),
                  ),
                ),
            ],
          ]),
        ),
      ]),
    );
  }
}

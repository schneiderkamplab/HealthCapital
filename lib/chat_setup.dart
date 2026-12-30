import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'chat_view.dart';
import 'inference.dart';
import 'model_files.dart';
import 'reflection.dart';
import 'types.dart';

class ChatSetup extends StatefulWidget {
  const ChatSetup({super.key, required this.entries, this.focus})
    : forDrawing = false,
      sending = false;
  const ChatSetup.forDrawing({super.key, this.sending = false})
    : forDrawing = true,
      entries = const [],
      focus = null;
  final bool forDrawing, sending;
  final List<Data> entries;
  final Data? focus;
  @override
  State<ChatSetup> createState() => _ChatSetupState();
}

class _ChatSetupState extends State<ChatSetup> {
  final name = TextEditingController(),
      key = TextEditingController(),
      repo = TextEditingController();
  late final prefs = SharedPreferencesAsync();
  final selected = <String>{};
  final sources = <MapEntry<Data, List<String>>>[];
  List<ModelFile> installed = [], custom = [];
  ModelFile? pick = defaultFile;
  bool remote = false, show = false, looking = false, loading = true;
  ModelDownload? job;
  double progress = 0;
  String? error;
  @override
  void initState() {
    super.initState();
    for (final draw in [true, false]) {
      final list = widget.entries.where(
        (e) => e.containsKey('circles') == draw,
      );
      if (list.isEmpty) continue;
      final item = list.contains(widget.focus) ? widget.focus! : list.first;
      final facts = summaries(item);
      sources.add(MapEntry(item, facts));
      if (widget.focus == null || widget.focus == item) selected.addAll(facts);
    }
    load();
  }

  Future<void> load() async {
    try {
      final previous = await prefs.getString('localModel');
      installed = await ModelFile.installed();
      pick =
          installed.where((m) => m.digest == previous).firstOrNull ??
          installed.firstOrNull ??
          defaultFile;
      final model = await prefs.getString('model');
      if (!mounted) return;

      name.text = model ?? '';
    } catch (_) {
      error = 'Could not load preferences. Select a model below.';
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  void dispose() {
    job?.cancel();
    for (final c in [name, key, repo]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get busy => job != null || looking;
  bool get ready =>
      pick != null && installed.any((f) => f.digest == pick!.digest);
  Future<void> lookup() async {
    setState(() {
      error = null;
      looking = true;
    });
    try {
      custom = await ModelFile.lookup(repo.text.trim());
      pick = custom.first;
    } catch (e) {
      error = e is Problem
          ? e.message
          : 'Could not read the public repository.';
    }
    if (mounted) setState(() => looking = false);
  }

  Future<void> download() async {
    final model = pick!;
    final current = ModelDownload();
    setState(() {
      job = current;
      progress = 0;
      error = null;
    });
    try {
      await current.install(model, (v) {
        if (mounted && (v - progress >= .005 || v == 1)) {
          setState(() => progress = v);
        }
      });
      installed = await ModelFile.installed();
    } catch (e) {
      error = e is Problem
          ? e.message
          : 'Download interrupted. Check your connection and free space.';
    }
    if (mounted) setState(() => job = null);
  }

  Future<void> remove() async {
    final model = pick!;
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove download?'),
        content: Text(
          'Free ${model.sizeLabel}. Your saved entries will stay on this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Keep'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    setState(() => looking = true);
    try {
      await model.remove();
      installed = await ModelFile.installed();
      pick = installed.firstOrNull ?? defaultFile;
    } catch (_) {
      error = 'Could not remove the download.';
    }
    if (mounted) setState(() => looking = false);
  }

  Future<void> start() async {
    try {
      final uri = remote ? endpoint(studyApi) : null;
      if (remote && key.text.trim().isEmpty) {
        throw const Problem('Enter your UCloud inference key.');
      }
      if (remote && name.text.trim().isEmpty) {
        throw const Problem(
          'Enter the model name shown in the UCloud Inference Hub.',
        );
      }
      final engine = remote
          ? Inference.api(uri!, name.text.trim(), key.text.trim())
          : Inference.local(pick!);
      final label = remote ? uri!.authority : labelFor(pick!);
      if (remote) {
        await prefs.setString('model', name.text.trim());
      } else {
        await prefs.setString('localModel', pick!.digest);
      }
      if (!mounted) return;
      if (widget.forDrawing) {
        Navigator.pop(context, (engine: engine, label: label));
        return;
      }
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatView(
            engine: engine,
            label: label,
            facts: selected.toList(),
            entries: widget.entries,
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(
          () => error = e is Problem
              ? e.message
              : 'Could not start chat. Check device storage.',
        );
      }
    }
  }

  String labelFor(ModelFile f) {
    final p = ModelPreset.forFile(f);
    return p == ModelPreset.custom ? f.name : p.title;
  }

  Widget source(MapEntry<Data, List<String>> group) {
    final e = group.key, facts = group.value;
    final picked = facts.where(selected.contains).length;
    return Card(
      elevation: 0,
      child: ExpansionTile(
        leading: Checkbox(
          tristate: true,
          value: picked == 0
              ? false
              : picked == facts.length
              ? true
              : null,
          onChanged: facts.isEmpty
              ? null
              : (_) => setState(() {
                  if (picked == facts.length) {
                    selected.removeAll(facts);
                  } else {
                    selected.addAll(facts);
                  }
                }),
        ),
        title: Text(
          e.containsKey('circles') ? '12-CDT priorities' : 'HCQ responses',
        ),
        subtitle: Text(
          facts.isEmpty
              ? 'No shareable answers in this entry'
              : '${e['inProgress'] == true ? "In progress · " : ""}${e['date']} · $picked of ${facts.length} selected',
        ),
        children: [
          for (final f in facts)
            CheckboxListTile(
              value: selected.contains(f),
              title: Text(f),
              onChanged: (v) => setState(() {
                if (v == true) {
                  selected.add(f);
                } else {
                  selected.remove(f);
                }
              }),
            ),
        ],
      ),
    );
  }

  Widget local() {
    final models = {
      for (final f in [
        for (final p in ModelPreset.values)
          if (p.file != null) p.file!,
        ...custom,
        ...installed,
      ])
        f.digest: f,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String>(
          key: ValueKey(pick?.digest),
          initialValue: pick?.digest ?? 'custom',
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'On-device model'),
          items: [
            for (final f in models.values)
              DropdownMenuItem(
                value: f.digest,
                child: Text(
                  '${labelFor(f)} · ${f.sizeLabel}',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            const DropdownMenuItem(
              value: 'custom',
              child: Text('Other Hugging Face model'),
            ),
          ],
          onChanged: busy
              ? null
              : (s) => setState(() {
                  pick = models[s];
                  error = null;
                }),
        ),
        const SizedBox(height: 12),
        if (pick == null) ...[
          TextField(
            controller: repo,
            decoration: const InputDecoration(
              labelText: 'Public repository',
              hintText: 'owner/model-GGUF',
            ),
          ),
          OutlinedButton(
            onPressed: busy ? null : lookup,
            child: Text(looking ? 'Looking up…' : 'Find downloads'),
          ),
        ] else if (ready)
          Row(
            children: [
              const Icon(Icons.check_circle_outline),
              const Expanded(child: Text('  Available offline')),
              TextButton(
                onPressed: busy ? null : remove,
                child: const Text('Remove'),
              ),
            ],
          )
        else if (job != null) ...[
          LinearProgressIndicator(value: progress),
          TextButton(
            onPressed: job!.cancel,
            child: Text(
              progress >= 1
                  ? 'Checking download…'
                  : 'Cancel download · ${(progress * 100).floor()}%',
            ),
          ),
        ] else ...[
          Text(
            '${ModelPreset.forFile(pick!).description} · ${pick!.repo}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          const Text(
            'Download once from Hugging Face. Your answers stay here. Choose a smaller model if memory is limited.',
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: busy ? null : download,
            icon: const Icon(Icons.download),
            label: Text('Download ${pick!.sizeLabel}'),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Set up a chat')),
    body: loading
        ? const Center(child: CircularProgressIndicator())
        : SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: ListView(
                  padding: const EdgeInsets.all(18),
                  children: [
                    if (widget.forDrawing)
                      const Text(
                        'Messages are saved with your drawing on this device. The model uses only this resource and its recent messages from the same chat mode.',
                      )
                    else ...[
                      Text(
                        'What should we discuss?',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Expand to choose individual items. Your ID, first HCQ section, numeric fields, write-ins and drawing notes are excluded.',
                      ),
                      for (final group in sources) source(group),
                      if (selected.isEmpty)
                        const Text(
                          'Select at least one item, or save more answers first.',
                        ),
                    ],
                    const SizedBox(height: 22),
                    Text(
                      'Where should chat run?',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 12),
                    SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(value: false, label: Text('This device')),
                        ButtonSegment(value: true, label: Text('UCloud AI')),
                      ],
                      selected: {remote},
                      onSelectionChanged: busy
                          ? null
                          : (v) => setState(() {
                              remote = v.single;
                              error = null;
                              key.clear();
                            }),
                    ),
                    const SizedBox(height: 16),
                    if (!remote)
                      local()
                    else ...[
                      Text(
                        'UCloud AI receives ${widget.forDrawing ? 'the current topic' : 'selected items'} and recent messages. Use the model name and inference key from the UCloud Inference Hub. Requests use project credits. The key stays in memory for this session.',
                      ),
                      SelectableText(studyApi),
                      const SizedBox(height: 12),
                      TextField(
                        controller: name,
                        autocorrect: false,
                        decoration: const InputDecoration(
                          labelText: 'Model name',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: key,
                        obscureText: !show,
                        autocorrect: false,
                        enableSuggestions: false,
                        decoration: InputDecoration(
                          labelText: 'UCloud inference key',
                          suffixIcon: IconButton(
                            tooltip: show ? 'Hide key' : 'Show key',
                            onPressed: () => setState(() => show = !show),
                            icon: Icon(
                              show ? Icons.visibility_off : Icons.visibility,
                            ),
                          ),
                        ),
                      ),
                    ],
                    if (error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(
                          error!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed:
                          busy ||
                              (!widget.forDrawing && selected.isEmpty) ||
                              (!remote && !ready)
                          ? null
                          : start,
                      child: Text(
                        widget.forDrawing
                            ? widget.sending
                                  ? 'Use model and send message'
                                  : 'Use for guided chat'
                            : remote
                            ? 'Chat with UCloud AI'
                            : 'Start private chat',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
  );
}

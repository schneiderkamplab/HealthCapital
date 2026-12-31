import 'package:twelve_cdt/language.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'inference.dart';
import 'model_files.dart';

import 'types.dart';

Future<void> openChatSettings(BuildContext context) => Navigator.push<void>(
  context,
  MaterialPageRoute(builder: (_) => const ChatSettingsPage()),
);

String labelFor(ModelFile f) {
  final p = ModelPreset.forFile(f);
  return p == ModelPreset.custom ? f.name : p.title;
}

class ChatProfile {
  const ChatProfile({this.remote = false, this.file, this.name = ''});
  final bool remote;
  final ModelFile? file;
  final String name;
  static String _sessionKey = '';
  bool get ready =>
      remote ? name.isNotEmpty && _sessionKey.isNotEmpty : file != null;
  String get label => remote
      ? 'UCloud AI · $name'
      : file == null
      ? tr('This device')
      : labelFor(file!);
  String get status => remote
      ? ready
            ? label
            : tr('UCloud AI · Enter key for this session')
      : ready
      ? tr("On device · {0}", [label])
      : tr('Choose or download a chat model');
  Inference create() => remote
      ? Inference.api(endpoint(studyApi), name, _sessionKey)
      : Inference.local(file!);
  static Future<ChatProfile> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool('chat.remote') == true) {
        return ChatProfile(
          remote: true,
          name: prefs.getString('chat.model') ?? '',
        );
      }
      final files = await ModelFile.installed();
      final digest =
          prefs.getString('chat.local') ??
          await SharedPreferencesAsync().getString('localModel');
      return ChatProfile(
        file: digest == null
            ? files.firstOrNull
            : files.where((f) => f.digest == digest).firstOrNull,
      );
    } catch (_) {
      return const ChatProfile();
    }
  }
}

class ChatSettingsPage extends StatefulWidget {
  const ChatSettingsPage({super.key});
  @override
  State<ChatSettingsPage> createState() => _ChatSettingsState();
}

class _ChatSettingsState extends State<ChatSettingsPage> {
  final name = TextEditingController(),
      key = TextEditingController(),
      repo = TextEditingController();
  List<ModelFile> installed = [], custom = [];
  ModelFile? pick = defaultFile;
  bool remote = false, show = false, looking = false, loading = true;
  ModelDownload? job;
  double progress = 0;
  String? error;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      remote = prefs.getBool('chat.remote') ?? false;
      key.text = ChatProfile._sessionKey;
      name.text = prefs.getString('chat.model') ?? '';
      final previous =
          prefs.getString('chat.local') ??
          await SharedPreferencesAsync().getString('localModel');
      installed = await ModelFile.installed();
      pick =
          installed.where((m) => m.digest == previous).firstOrNull ??
          installed.firstOrNull ??
          defaultFile;
      final model =
          prefs.getString('chat.model') ??
          await SharedPreferencesAsync().getString('model');
      if (!mounted) return;

      name.text = model ?? '';
    } catch (_) {
      error = tr('Could not load preferences. Select a model below.');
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
          ? tr('Choose a public model using owner/model-GGUF.')
          : tr('Could not read the public repository.');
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
      error = switch (e) {
        Problem(message: 'Download cancelled.') => tr('Download cancelled.'),
        Problem(:final message) when message.contains('verification failed') =>
          tr('Model verification failed. Download discarded.'),
        Problem() => tr(
          'Model unavailable. Check your connection, storage and model selection.',
        ),
        _ => tr('Download interrupted. Check your connection and free space.'),
      };
    }
    if (mounted) setState(() => job = null);
  }

  Future<void> remove() async {
    final model = pick!;
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Remove download?')),
        content: Text(
          tr("Free {0}. Your saved entries will stay on this device.", [
            model.sizeLabel,
          ]),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(tr('Keep')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('Remove')),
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
      error = tr('Could not remove the download.');
    }
    if (mounted) setState(() => looking = false);
  }

  Future<void> start() async {
    try {
      if (remote && key.text.trim().isEmpty) {
        throw Problem(tr('Enter your UCloud inference key.'));
      }
      if (remote && name.text.trim().isEmpty) {
        throw Problem(
          tr('Enter the model name shown in the UCloud Inference Hub.'),
        );
      }
      final prefs = await SharedPreferences.getInstance();
      final ok = remote
          ? await prefs.setString('chat.model', name.text.trim())
          : await prefs.setString('chat.local', pick!.digest);
      if (!ok || !await prefs.setBool('chat.remote', remote)) {
        throw Problem(tr('Could not save chat settings.'));
      }
      ChatProfile._sessionKey = remote ? key.text.trim() : '';
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(
          () => error = e is Problem
              ? e.message
              : tr('Could not save chat settings. Check device storage.'),
        );
      }
    }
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
          decoration: InputDecoration(labelText: tr('On-device model')),
          items: [
            for (final f in models.values)
              DropdownMenuItem(
                value: f.digest,
                child: Text(
                  '${labelFor(f)} · ${f.sizeLabel}',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            DropdownMenuItem(
              value: 'custom',
              child: Text(tr('Other Hugging Face model')),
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
            decoration: InputDecoration(
              labelText: tr('Public repository'),
              hintText: 'owner/model-GGUF',
            ),
          ),
          OutlinedButton(
            onPressed: busy ? null : lookup,
            child: Text(looking ? tr('Looking up…') : tr('Find downloads')),
          ),
        ] else if (ready)
          Row(
            children: [
              const Icon(Icons.check_circle_outline),
              Expanded(child: Text(tr('  Available offline'))),
              TextButton(
                onPressed: busy ? null : remove,
                child: Text(tr('Remove')),
              ),
            ],
          )
        else if (job != null) ...[
          LinearProgressIndicator(value: progress),
          TextButton(
            onPressed: job!.cancel,
            child: Text(
              progress >= 1
                  ? tr('Checking download…')
                  : tr("Cancel download · {0}%", [(progress * 100).floor()]),
            ),
          ),
        ] else ...[
          Text(
            '${tr(ModelPreset.forFile(pick!).description)} · ${pick!.repo}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          Text(
            kIsWeb
                ? tr(
                    'Experimental browser chat. Start with a small model such as Qwen. Large models need substantial memory and browser storage. Clearing site data removes downloads.',
                  )
                : tr(
                    'Download once from Hugging Face. Your answers stay here. Choose a smaller model if memory is limited.',
                  ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: busy ? null : download,
            icon: const Icon(Icons.download),
            label: Text(tr("Download {0}", [pick!.sizeLabel])),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(tr('Chat settings'))),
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
                    Text(
                      tr(
                        'These settings apply to both standalone chat and guided discussions in your drawing.',
                      ),
                    ),
                    const SizedBox(height: 22),
                    Text(
                      tr('Where should chat run?'),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 12),
                    SegmentedButton<bool>(
                      segments: [
                        ButtonSegment(
                          value: false,
                          label: Text(tr('This device')),
                        ),
                        ButtonSegment(value: true, label: Text('UCloud AI')),
                      ],
                      selected: {remote},
                      onSelectionChanged: busy
                          ? null
                          : (v) => setState(() {
                              remote = v.single;
                              error = null;
                            }),
                    ),
                    const SizedBox(height: 16),
                    if (!remote)
                      local()
                    else ...[
                      Text(
                        tr(
                          'UCloud AI receives selected responses or the current drawing topic and recent messages. Use the model name and inference key from the UCloud Inference Hub. Requests use project credits. The key stays in memory for this session.',
                        ),
                      ),
                      SelectableText(studyApi),
                      const SizedBox(height: 12),
                      TextField(
                        controller: name,
                        autocorrect: false,
                        decoration: InputDecoration(
                          labelText: tr('Model name'),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: key,
                        obscureText: !show,
                        autocorrect: false,
                        enableSuggestions: false,
                        decoration: InputDecoration(
                          labelText: tr('UCloud inference key'),
                          suffixIcon: IconButton(
                            tooltip: show ? tr('Hide key') : tr('Show key'),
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
                      onPressed: busy || (!remote && !ready) ? null : start,
                      child: Text(tr('Save chat settings')),
                    ),
                  ],
                ),
              ),
            ),
          ),
  );
}

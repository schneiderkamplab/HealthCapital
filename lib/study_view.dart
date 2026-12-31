import 'package:twelve_cdt/language.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import 'types.dart';
import 'study.dart';
import 'vault.dart';

class StudyView extends StatefulWidget {
  const StudyView({
    super.key,
    required this.entries,
    this.transcript = const [],
    this.send = sendStudy,
    this.afterUpload,
    this.amends,
  });
  final String? amends;
  final Future<void> Function(Submission)? afterUpload;
  final List<Data> entries, transcript;
  final Future<void> Function(Submission, String) send;
  @override
  State<StudyView> createState() => _StudyViewState();
}

class _StudyViewState extends State<StudyView> {
  final link = TextEditingController(), password = TextEditingController();
  final selected = <Data>{};
  bool uploaded = false;
  bool includeHistory = true, includeGuidedChats = true;
  bool get hasHistory => selected.any((e) => e['history'] != null);
  bool get hasId => selected.any(
    (e) =>
        e['answers']?['1.1'] != null ||
        (includeHistory &&
            (e['history']?['events'] as List? ?? const []).any(
              (v) => v['item'] == '1.1',
            )),
  );
  bool includeChat = false, text = true, id = true, busy = false, done = false;
  String? error;
  Submission? review;
  static const _dropKey = 'dk.sdu.healthcapital.drop.v1';
  final storage = Vault().credentials;
  bool savedLink = false;
  @override
  void initState() {
    super.initState();
    selected.addAll(widget.entries.where(canShare));
    includeChat = widget.transcript.isNotEmpty;
    readDrop();
  }

  Future<void> readDrop() async {
    try {
      final stored = await storage.read(key: _dropKey);
      if (mounted && stored != null && link.text.isEmpty && review == null) {
        setState(() {
          link.text = stored;
          savedLink = true;
        });
      }
    } catch (_) {
      /* Manual entry is still available. */
    }
  }

  Future<void> editDrop() async {
    try {
      if (savedLink) {
        await storage.delete(key: _dropKey);
        if (!mounted) return;
        link.clear();
        password.clear();
      } else {
        fileDrop(link.text, 'check.json');
        await storage.write(key: _dropKey, value: link.text.trim());
        if (!mounted) return;
      }
      setState(() {
        savedLink = !savedLink;
        error = null;
      });
    } catch (e) {
      if (mounted) {
        setState(
          () => error = e is Problem
              ? e.message
              : tr('Could not update the stored link.'),
        );
      }
    }
  }

  @override
  void dispose() {
    link.dispose();
    password.dispose();
    super.dispose();
  }

  void prepare() {
    setState(() {
      error = null;
      try {
        review = Submission.prepare(
          link.text,
          selected.toList(),
          amends: widget.amends,
          includeText: text,
          includeId: id,
          includeHistory: includeHistory,
          includeGuidedChats: includeGuidedChats,
          transcript: includeChat ? widget.transcript : const [],
        );
      } on Problem catch (e) {
        error = e.message;
      }
    });
  }

  Future<void> confirm() async {
    if (busy || done || review == null) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (!uploaded) {
        await widget.send(review!, password.text);
        uploaded = true;
        password.clear();
      }
      await widget.afterUpload?.call(review!);
      done = true;
      link.clear();
      password.clear();
    } catch (e) {
      error = uploaded
          ? tr(
              'Uploaded. Unlock device storage and retry archiving. The upload will not repeat.',
            )
          : e is Problem
          ? e.message
          : tr('Could not confirm upload.');
    }
    if (mounted) setState(() => busy = false);
  }

  Widget field(String label, TextEditingController input) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: TextField(
      controller: input,
      obscureText: true,
      autocorrect: false,
      enableSuggestions: false,
      decoration: InputDecoration(labelText: label),
    ),
  );
  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy && (!uploaded || done),
    child: Scaffold(
      appBar: AppBar(title: const Text('SDU Nextcloud')),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              key: ValueKey((review != null, done)),
              padding: const EdgeInsets.all(18),
              children: [
                if (done) ...[
                  const Icon(Icons.check_circle_outline, size: 48),
                  Text(
                    tr('File created on SDU Nextcloud'),
                    textAlign: TextAlign.center,
                  ),
                  SelectableText(
                    tr("{0}\nChecksum prefix: {1}", [
                      review!.filename,
                      review!.receipt,
                    ]),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(tr('Done')),
                  ),
                ] else if (uploaded) ...[
                  Text(error ?? tr('Saving to archive…')),
                  FilledButton(
                    onPressed: busy ? null : confirm,
                    child: Text(tr('Retry archiving')),
                  ),
                ] else if (review == null) ...[
                  Text(
                    tr('Choose entries'),
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  Text(
                    tr(
                      'Optional study submission. Use fictional data and a File Drop supplied by your study team. Everything below is selected by default. Uncheck anything you wish to keep private.',
                    ),
                  ),
                  if (widget.afterUpload != null)
                    Padding(
                      padding: EdgeInsets.symmetric(vertical: 10),
                      child: Text(
                        tr(
                          'After upload, the complete response stays in Archive on this device, including items you leave out of the upload.',
                        ),
                      ),
                    ),
                  if (widget.transcript.isNotEmpty)
                    CheckboxListTile(
                      value: includeChat,
                      title: Text(tr('This on-device chat')),
                      subtitle: Text(
                        tr(
                          "{0} messages in full, including anything you typed. The hidden prompt is excluded.",
                          [widget.transcript.length],
                        ),
                      ),
                      onChanged: (v) => setState(() => includeChat = v!),
                    ),
                  for (final entry in widget.entries)
                    CheckboxListTile(
                      value: selected.contains(entry),
                      title: Text(
                        entry.containsKey('circles')
                            ? tr('12-CDT drawing')
                            : tr('HCQ responses'),
                      ),
                      subtitle: Text(
                        !canShare(entry)
                            ? tr('Add a valid response before sharing')
                            : '${entry['inProgress'] == true ? "In progress · " : ""}${entry['date']}',
                      ),
                      onChanged: !canShare(entry)
                          ? null
                          : (v) => setState(() {
                              if (v == true) {
                                selected.add(entry);
                              } else {
                                selected.remove(entry);
                              }
                            }),
                    ),
                  const Divider(),
                  if (hasHistory)
                    CheckboxListTile(
                      value: includeHistory,
                      title: Text(tr('Include response history')),
                      subtitle: Text(
                        tr(
                          'Timestamps, previous answers, cleared entries and earlier drawings. ID and write-in choices also apply to history.',
                        ),
                      ),
                      onChanged: (v) => setState(() => includeHistory = v!),
                    ),
                  if (selected.any((e) => localDiscussions(e).isNotEmpty))
                    CheckboxListTile(
                      value: includeGuidedChats,
                      title: Text(tr('Include on-device guided chats')),
                      subtitle: Text(
                        tr(
                          'Includes everything typed in these chats and reply times. UCloud AI chats are excluded.',
                        ),
                      ),
                      onChanged: (v) => setState(() => includeGuidedChats = v!),
                    ),
                  if (hasId)
                    CheckboxListTile(
                      value: id,
                      title: Text(tr('Include participant ID')),
                      onChanged: (v) => setState(() => id = v!),
                    ),
                  if (selected.isNotEmpty)
                    CheckboxListTile(
                      value: text,
                      title: Text(tr('Include assessment notes and write-ins')),
                      onChanged: (v) => setState(() => text = v!),
                    ),
                  const SizedBox(height: 14),
                  if (!savedLink)
                    field(tr('SDU File Drop link'), link)
                  else
                    Text(tr('Saved SDU File Drop · nextcloud.sdu.dk')),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: editDrop,
                      icon: Icon(
                        savedLink ? Icons.delete_outline : Icons.lock_outline,
                      ),
                      label: Text(
                        savedLink
                            ? tr('Forget saved link')
                            : kIsWeb
                            ? tr('Remember link until reload')
                            : tr('Remember link on this device'),
                      ),
                    ),
                  ),
                  field(tr('Share password if required'), password),
                  Text(
                    tr(
                      'Use the share password only. Never enter your SDU account password. The password is cleared when you leave.',
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: selected.isEmpty && !includeChat
                        ? null
                        : prepare,
                    child: Text(tr('Review upload')),
                  ),
                ] else ...[
                  Text(
                    tr('Confirm submission'),
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  Text(
                    tr("{0} selected · {1}", [
                      selected.length + (includeChat ? 1 : 0),
                      review!.destination.host,
                    ]),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    tr(
                      'The recipient can read this JSON file. It may contain sensitive health and demographic information. Deleting your local entries will not recall it. Confirm the study link with your team first.',
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (includeChat)
                    Text(tr('Includes the full local conversation.')),
                  if (includeHistory && hasHistory)
                    Text(
                      tr(
                        'Includes response times and earlier versions, even those later cleared.',
                      ),
                    ),
                  if (id && hasId) Text(tr('Includes participant ID.')),
                  if (text && selected.isNotEmpty)
                    Text(tr('Includes any assessment notes or write-ins.')),
                  SelectableText(review!.filename),
                  ExpansionTile(
                    title: Text(tr('Exact file contents')),
                    children: [SelectableText(review!.json)],
                  ),
                  const SizedBox(height: 12),
                  if (busy)
                    const LinearProgressIndicator()
                  else ...[
                    FilledButton.icon(
                      onPressed: confirm,
                      icon: const Icon(Icons.cloud_upload_outlined),
                      label: Text(tr('Confirm upload to SDU Nextcloud')),
                    ),
                    OutlinedButton(
                      onPressed: () => setState(() {
                        review = null;
                        error = null;
                      }),
                      child: Text(tr('Back to selection')),
                    ),
                  ],
                ],
                if (error != null)
                  Text(
                    error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

import 'dart:convert';

import 'types.dart';
import 'vault.dart';
import 'study.dart';

List<Data> recordsOf(dynamic value) => (value as List).cast<Data>();
List<Data> _copy(List<Data> input) => recordsOf(jsonDecode(jsonEncode(input)));

/// Active records stay in the original vault format. Each submitted version
/// owns an immutable snapshot and may have one independent amendment draft.
class ResponseBook {
  ResponseBook(this.vault);
  final Vault vault;
  List<Data> archive = [];
  List<Data> active = [];
  Data? editing;
  List<int> order = [0, 1, 2];
  List<Data> get current => editing == null
      ? active
      : recordsOf(editing!['draft'] ?? editing!['snapshot']);
  void arrange(bool shuffle) {
    final saved = current.firstOrNull?['activityOrder'];
    order = saved == null ? [0, 1, 2] : List<int>.from(saved);
    if (saved == null && shuffle) order.shuffle();
  }

  Future<void> load(bool shuffle) async {
    final all = await vault.load();
    archive = all.where((e) => e.containsKey('snapshot')).toList();
    active = [];
    final kinds = <String>{};
    for (final e in all.where((e) => !e.containsKey('snapshot'))) {
      final kind = e.containsKey('answers')
          ? 'answers'
          : e.containsKey('circles')
          ? 'circles'
          : 'exchanges';
      if (kinds.add(kind)) {
        active.add(e);
      } else {
        archive.add({
          'snapshot': [e],
          'legacyDate': e['date'],
        });
      }
    }
    arrange(shuffle);
  }

  List<Data> stamp(List<Data> entries) => [
    for (final e in entries) {...e, 'activityOrder': order},
  ];
  Future<void> save(List<Data> entries) async {
    final target = editing;
    final next = stamp(entries);
    if (target == null) {
      await vault.save([...next, ...archive]);
      active = next;
    } else {
      final change = {...target, 'draft': next};
      await vault.save([
        ...active,
        for (final e in archive) identical(e, target) ? change : e,
      ]);
      target['draft'] = next;
    }
  }

  List<Data> switchTo(Data? target, bool shuffle) {
    editing = target;
    arrange(shuffle);
    return _copy(current);
  }

  Future<void> finish(
    List<Data> entries,
    Submission upload,
    bool shuffle,
  ) async {
    final target = editing;
    final snapshot = <String, dynamic>{
      'snapshot': _copy(stamp(entries)),
      'submittedAt': DateTime.now().toUtc().toIso8601String(),
      'receipt': upload.receipt,
      'submitted': upload.json,
      'amends': ?target?['receipt'],
    };
    final next = [
      snapshot,
      for (final e in archive)
        if (identical(e, target)) ({...e}..remove('draft')) else e,
    ];
    final remaining = target == null ? <Data>[] : active;
    await vault.save([...remaining, ...next]);
    active = remaining;
    archive = next;
    editing = null;
    arrange(shuffle);
  }
}

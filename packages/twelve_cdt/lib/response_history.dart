import 'dart:async';
import 'dart:convert';

import 'outlines.dart' show Data, isNotImportant;

String _now() => DateTime.now().toUtc().toIso8601String();

/// One timeline per attempt. Drafts retain the original start time and pending write-in.
class ResponseHistory {
  ResponseHistory([Data? draft]) : startedAt = draft?['startedAt'] ?? _now() {
    if (draft == null) return;
    for (final event in (draft['events'] as List).cast<Data>()) {
      _events.add(event);
      _previous[event['item']] = jsonEncode(event['value']);
    }
    _pending = draft['pending'];
    _value = draft['value'];
    _at = draft['at'];
    flush();
  }
  final String startedAt;
  Data snapshot() => {
    'startedAt': startedAt,
    'events': List<Data>.of(_events),
    if (_pending != null) ...{'pending': _pending, 'value': _value, 'at': _at},
  };
  final List<Data> _events = [];
  final Map<String, String> _previous = {};
  Timer? _timer;
  String? _pending;
  Object? _value;
  String? _at;
  int get length => _events.length;

  // Commit one field at a time, never an input stream of keystrokes.
  void answer(
    String item,
    Object? value, {
    bool typing = false,
    bool valid = true,
  }) {
    if (_pending != item || !typing) flush();
    if (typing) {
      _timer?.cancel();
      _pending = valid ? item : null;
      if (!valid) return;
      _value = value;
      _at = _now();
      _timer = Timer(const Duration(milliseconds: 1200), flush);
    } else {
      _answer(item, value, _now());
    }
  }

  void _answer(String item, Object? value, String at) {
    final encoded = jsonEncode(value);
    if ((_previous[item] ?? 'null') == encoded) return;
    final action = value == null
        ? 'clear'
        : _previous.containsKey(item)
        ? 'change'
        : 'answer';
    _previous[item] = encoded;
    _events.add({
      'item': item,
      'action': action,
      'at': at,
      'value': jsonDecode(encoded),
    });
  }

  void flush([String? item]) {
    if (item != null && item != _pending) return;
    _timer?.cancel();
    if (_pending != null) _answer(_pending!, _value, _at!);
    _pending = null;
    _value = null;
  }

  void shape(int index, String action, Data? geometry) {
    _events.add({
      'item': '${index + 1}',
      'action': action,
      'at': _now(),
      'value': jsonDecode(jsonEncode(geometry)),
    });
  }

  Data finish() {
    flush();
    return {
      'startedAt': startedAt,
      'completedAt': _now(),
      'events': List<Data>.of(_events),
    };
  }

  void dispose() => _timer?.cancel();
}

bool _date(dynamic value) =>
    value is String && value.endsWith('Z') && DateTime.tryParse(value) != null;
bool validHistory(
  dynamic data, {
  required bool drawing,
  required bool Function(String, dynamic) check,
}) {
  if (data is! Data ||
      data.length != 3 ||
      !_date(data['startedAt']) ||
      !_date(data['completedAt']) ||
      data['events'] is! List) {
    return false;
  }
  final actions = drawing
      ? const {'draw', 'redraw', 'move', 'resize', 'notImportant', 'clear'}
      : const {'answer', 'change', 'clear'};
  for (final e in data['events']) {
    if (e is! Data ||
        e.length != 4 ||
        !_date(e['at']) ||
        e['item'] is! String ||
        !actions.contains(e['action']) ||
        (drawing &&
            (e['action'] == 'notImportant') != isNotImportant(e['value'])) ||
        !e.containsKey('value') ||
        (e['action'] == 'clear') != (e['value'] == null) ||
        !check(e['item'], e['value'])) {
      return false;
    }
  }
  return true;
}

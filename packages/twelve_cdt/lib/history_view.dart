import 'package:twelve_cdt/language.dart';

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'outlines.dart';
import 'priorities.dart';

class ResponseTimeline extends StatelessWidget {
  const ResponseTimeline(
    this.history, {
    super.key,
    this.it = false,
    this.describe,
  });
  final Data history;
  final bool it;
  final String Function(String, dynamic)? describe;
  String t(String en, String italian) => it ? italian : en;
  String time(String utc) =>
      DateTime.parse(utc).toLocal().toString().split('.').first;
  @override
  Widget build(BuildContext context) {
    final events = history['events'] as List;
    return ExpansionTile(
      title: Text(t(tr('Response history'), 'Cronologia risposte')),
      subtitle: Text(
        '${events.length} · ${time(history["startedAt"])} → ${time(history["completedAt"])}',
      ),
      children: [for (final e in events) row(e)],
    );
  }

  Widget row(Data e) {
    final String item = e['item'];
    final value = e['value'];
    final isDrawing = describe == null;
    final index = isDrawing ? int.parse(item) - 1 : 0;
    final label = isDrawing
        ? (it ? healthResources[index].$2 : healthResources[index].$1)
        : 'HCQ $item';
    final action = switch (e['action']) {
      'notImportant' => t(tr('Not important to me'), 'Non è importante per me'),
      'clear' => t(tr('Cleared'), 'Cancellato'),
      'change' => t(tr('Changed'), 'Modificato'),
      'redraw' => t(tr('Redrawn'), 'Ridisegnato'),
      'resize' => t(tr('Resized'), 'Ridimensionato'),
      'move' => t(tr('Moved'), 'Spostato'),
      'draw' => t(tr('Drawn'), 'Disegnato'),
      _ => t(tr('Answered'), 'Risposta'),
    };
    final result = value == null
        ? ''
        : isDrawing && isNotImportant(value)
        ? '0%'
        : isDrawing
        ? '${value.containsKey("outline") ? t(tr("Freehand"), "A mano libera") : t(tr("Circle"), "Cerchio")} · ${(100 * shapeArea(value) / (math.pi * boardRadius * boardRadius)).toStringAsFixed(2)}%'
        : describe!(item, value);
    return ListTile(
      title: Text('$label · $action'),
      subtitle: Text([time(e['at']), if (result.isNotEmpty) result].join('\n')),
    );
  }
}

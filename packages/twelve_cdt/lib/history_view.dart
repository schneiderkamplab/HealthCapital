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
      title: Text(t('Response history', 'Cronologia risposte')),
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
      'notImportant' => t('Not important to me', 'Non è importante per me'),
      'clear' => t('Cleared', 'Cancellato'),
      'change' => t('Changed', 'Modificato'),
      'redraw' => t('Redrawn', 'Ridisegnato'),
      'resize' => t('Resized', 'Ridimensionato'),
      'move' => t('Moved', 'Spostato'),
      'draw' => t('Drawn', 'Disegnato'),
      _ => t('Answered', 'Risposta'),
    };
    final result = value == null
        ? ''
        : isDrawing && isNotImportant(value)
        ? '0%'
        : isDrawing
        ? '${value.containsKey("outline") ? t("Freehand", "A mano libera") : t("Circle", "Cerchio")} · ${(100 * shapeArea(value) / (math.pi * boardRadius * boardRadius)).toStringAsFixed(2)}%'
        : describe!(item, value);
    return ListTile(
      title: Text('$label · $action'),
      subtitle: Text([time(e['at']), if (result.isNotEmpty) result].join('\n')),
    );
  }
}

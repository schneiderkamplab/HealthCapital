part of 'editor.dart';

/// Each segment is tied to a resource, even when drawn out of order.
class _DrawingProgress extends StatelessWidget {
  const _DrawingProgress({
    required this.shapes,
    required this.index,
    required this.it,
  });
  final List<Data?> shapes;
  final int index;
  final bool it;

  @override
  Widget build(BuildContext context) {
    final count = shapes.whereType<Data>().length;
    return Semantics(
      label: it ? 'Risorse completate' : tr('Resources answered'),
      value: '$count / ${shapes.length}',
      child: Row(
        children: [
          for (final (i, shape) in shapes.indexed)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 1.5),
                child: AnimatedContainer(
                  key: ValueKey('progress-$i'),
                  duration: const Duration(milliseconds: 160),
                  height: i == index ? 10 : 7,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(4),
                    color: shape != null ? pine : line,
                    border: i == index
                        ? Border.all(color: const Color(0xffa8441c), width: 2)
                        : null,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

part of 'editor.dart';

class _ResourcePicker extends StatelessWidget {
  const _ResourcePicker({
    required this.circles,
    required this.order,
    required this.selected,
    required this.it,
    required this.onPick,
    required this.named,
  });
  final List<Data?> circles;
  final List<int> order;
  final int selected;
  final bool it, named;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
      final side = math.max(48.0, 32 * scale);
      final columns = named
          ? (box.maxWidth >= 560 * scale ? 2 : 1)
          : const [
              12,
              6,
              4,
              3,
              2,
              1,
            ].firstWhere((n) => n * side <= box.maxWidth, orElse: () => 1);
      final width = named
          ? box.maxWidth
          : math.min(box.maxWidth, columns * (side + 8));
      return Center(
        child: SizedBox(
          width: width,
          child: Column(
            children: [
              for (int start = 0; start < circles.length; start += columns)
                Row(
                  children: [
                    for (int i = start; i < start + columns; i++)
                      Expanded(
                        child: named
                            ? entry(context, order[i])
                            : Center(child: number(order[i], side)),
                      ),
                  ],
                ),
            ],
          ),
        ),
      );
    },
  );

  Widget number(int i, double side) => Semantics(
    selected: selected == i,
    value: circles[i] == null
        ? null
        : isNotImportant(circles[i])
        ? _zeroLabel(it)
        : it
        ? 'Completato'
        : tr('Complete'),
    child: SizedBox.square(
      dimension: side,
      child: IconButton(
        key: ValueKey('resource-number-$i'),
        tooltip: _resource(i, it),
        style: IconButton.styleFrom(
          backgroundColor: selected == i
              ? pine
              : circles[i] != null
              ? mint
              : paper,
        ),
        onPressed: () => onPick(i),
        icon: Text(
          '${i + 1}',
          style: TextStyle(
            color: selected == i ? Colors.white : ink,
            fontWeight: FontWeight.bold,
            decoration: circles[i] == null ? null : TextDecoration.underline,
          ),
        ),
      ),
    ),
  );

  Widget entry(BuildContext context, int i) {
    final active = selected == i;
    final done = circles[i] != null;
    final foreground = active ? Colors.white : ink;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1, horizontal: 2),
      child: Semantics(
        selected: active,
        button: true,
        child: Material(
          color: active
              ? pine
              : done
              ? mint
              : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          child: InkWell(
            key: ValueKey('resource-name-$i'),
            borderRadius: BorderRadius.circular(9),
            onTap: () => onPick(i),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: MediaQuery.sizeOf(context).height > 990 ? 46 : 34,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Row(
                  children: [
                    SizedBox(
                      width: 24,
                      child: Text(
                        '${i + 1}',
                        style: strong.copyWith(fontSize: 14, color: foreground),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    Icon(
                      _resourceIcons[i],
                      color: active ? Colors.white : pine,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _resource(i, it),
                        style: small.copyWith(
                          fontSize: 14,
                          height: 1.15,
                          color: foreground,
                          fontWeight: active
                              ? FontWeight.bold
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                    if (done)
                      Icon(
                        isNotImportant(circles[i])
                            ? Icons.remove_circle_outline
                            : Icons.check_rounded,
                        color: foreground,
                        size: 18,
                        semanticLabel: isNotImportant(circles[i])
                            ? _zeroLabel(it)
                            : it
                            ? 'Completato'
                            : tr('Complete'),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

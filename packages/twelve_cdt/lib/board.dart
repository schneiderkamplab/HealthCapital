part of 'editor.dart';

class _Board extends StatefulWidget {
  const _Board({
    required this.circles,
    this.selected,
    this.onDraw,
    this.onOutline,
    this.it = false,
    this.expanded = false,
  });
  final ValueChanged<Data?>? onOutline;
  final bool it, expanded;
  final List<Data?> circles;
  final int? selected;
  final void Function(Data, bool)? onDraw;
  @override
  State<_Board> createState() => _BoardState();
}

class _BoardState extends State<_Board> {
  Offset? origin;
  final stroke = <Offset>[];
  final contacts = <int, Offset>{};
  Data? draft;
  bool moving = false, navigating = false;
  double zoom = 1;
  Offset shift = Offset.zero;
  void abort() {
    stroke.clear();
    draft = null;
    origin = null;
  }

  void transform(double factor, Offset from, Offset to) {
    final next = (zoom * factor).clamp(1.0, 8.0);
    final proposed = to - (from - shift) * (next / zoom);
    final limit = (next - 1) / 2;
    shift = Offset(
      proposed.dx.clamp(-limit, limit),
      proposed.dy.clamp(-limit, limit),
    );
    zoom = next;
  }

  Widget zoomBar() {
    String t(String en, String it) => widget.it ? it : en;
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        IconButton(
          tooltip: t(tr('Zoom out'), 'Riduci'),
          onPressed: zoom <= 1
              ? null
              : () => setState(() => transform(.5, Offset.zero, Offset.zero)),
          icon: const Icon(Icons.remove),
        ),
        TextButton(
          onPressed: () => setState(() {
            zoom = 1;
            shift = Offset.zero;
            moving = false;
          }),
          child: Text('${(100 * zoom).round()}% · ${t(tr("Fit"), "Adatta")}'),
        ),
        IconButton(
          tooltip: t(tr('Zoom in'), 'Ingrandisci'),
          onPressed: zoom >= 8
              ? null
              : () => setState(() => transform(2, Offset.zero, Offset.zero)),
          icon: const Icon(Icons.add),
        ),
        IconButton(
          isSelected: moving,
          tooltip: moving ? t(tr('Draw'), 'Disegna') : t(tr('Pan'), 'Sposta'),
          onPressed: () => setState(() {
            moving = !moving;
            abort();
          }),
          icon: Icon(moving ? Icons.edit : Icons.pan_tool_outlined),
        ),
      ],
    );
  }

  @override
  void didUpdateWidget(_Board old) {
    super.didUpdateWidget(old);
    if (widget.selected != old.selected ||
        (widget.onOutline == null) != (old.onOutline == null)) {
      abort();
      contacts.clear();
      navigating = false;
      moving = false;
    }
  }

  void append(Offset point) {
    if (point.distance > boardRadius) {
      point = point * (boardRadius / point.distance);
    }
    if (stroke.isNotEmpty && (stroke.last - point).distance < 4) return;
    if (stroke.length >= 2048) return;
    setState(() => stroke.add(point));
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.expanded && widget.onOutline == null) return surface();
    final current = widget.circles[widget.selected!];
    final area = stroke.isEmpty
        ? (current == null ? null : shapeArea(current))
        : outlineArea(stroke.map(_vertex).toList());
    final percentage = area == null
        ? null
        : 100 * area / (math.pi * boardRadius * boardRadius);
    return LayoutBuilder(
      builder: (context, box) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (box.hasBoundedHeight) Expanded(child: surface()) else surface(),
          if (widget.onOutline != null &&
              (!widget.expanded || box.maxHeight > 330))
            Text(
              percentage == null
                  ? (widget.it
                        ? 'Disegna una forma chiusa per misurare l’area'
                        : tr('Trace a loop to measure its area'))
                  : '${stroke.isEmpty ? "" : "≈ "}${percentage == 0
                        ? '0'
                        : percentage < .1
                        ? "<0.1"
                        : percentage.toStringAsFixed(1)}% ${widget.it ? "dell’area totale" : tr('of the board')}',
              style: small,
              textAlign: TextAlign.center,
            ),
          if (widget.expanded) zoomBar(),
        ],
      ),
    );
  }

  Widget surface() => LayoutBuilder(
    builder: (context, box) {
      // In a wide layout the controls sit alongside the board. In a
      // scrolling column the available width determines the diameter.
      final size = math.min(box.maxWidth, box.maxHeight);
      if (size <= 8) return const SizedBox.shrink();
      final frame = widget.expanded ? box.biggest : Size.square(size);
      final mid = frame.center(Offset.zero);
      Offset normalized(Offset p) => (p - mid) / size;
      Offset local(Offset p) =>
          (normalized(p) - shift) *
          (size * boardRadius / ((size / 2 - 4) * zoom));
      final shapes = List<Data?>.of(widget.circles);
      if (draft != null) shapes[widget.selected!] = draft;
      final paint = CustomPaint(
        size: Size.square(size),
        painter: _CirclePainter(shapes, widget.selected, stroke),
      );
      if (widget.selected == null) return Center(child: paint);
      void finish(int id) {
        contacts.remove(id);
        if (contacts.isEmpty) navigating = false;
        abort();
      }

      void down(PointerDownEvent e) {
        if (e.buttons != 1 || contacts.length >= 2) return;
        contacts[e.pointer] = normalized(e.localPosition);
        if (contacts.length > 1 || moving) {
          navigating = true;
          setState(abort);
          return;
        }
        final p = local(e.localPosition);
        if (p.distance > boardRadius) return;
        origin = p;
        if (widget.onOutline != null) append(p);
      }

      void move(PointerMoveEvent e) {
        final before = contacts[e.pointer];
        if (before == null) return;
        final after = normalized(e.localPosition);
        contacts[e.pointer] = after;
        if (navigating) {
          if (!widget.expanded) return;
          if (contacts.length == 2) {
            final other = contacts.entries
                .firstWhere((v) => v.key != e.pointer)
                .value;
            final old = (other - before).distance;
            if (old > .001) {
              setState(
                () => transform(
                  (other - after).distance / old,
                  (before + other) / 2,
                  (after + other) / 2,
                ),
              );
            }
          } else if (moving) {
            setState(() => transform(1, before, after));
          }
          return;
        }
        if (origin == null) return;
        final p = local(e.localPosition);
        if (widget.onOutline != null) {
          append(p);
          return;
        }
        if (draft != null ||
            (p - origin!).distance * zoom * (size / 2 - 4) / boardRadius > 3) {
          setState(
            () => draft = _circle(origin!, (p - origin!).distance.round()),
          );
        }
      }

      void up(PointerUpEvent e) {
        if (!contacts.containsKey(e.pointer)) return;
        if (origin != null && !navigating) {
          if (widget.onOutline != null) {
            append(local(e.localPosition));
            widget.onOutline!(
              finishOutline(stroke.map(_vertex).toList(), boardRadius),
            );
          } else {
            final c = shapes[widget.selected!];
            widget.onDraw!(
              draft ?? _circle(origin!, c?['r'] ?? 100),
              draft == null,
            );
          }
        }
        setState(() => finish(e.pointer));
      }

      return Center(
        child: RawGestureDetector(
          gestures: {
            EagerGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
                  EagerGestureRecognizer.new,
                  (_) {},
                ),
          },
          child: Listener(
            key: const ValueKey('priority-board'),
            behavior: HitTestBehavior.opaque,
            onPointerDown: down,
            onPointerMove: move,
            onPointerUp: up,
            onPointerCancel: (e) {
              if (contacts.containsKey(e.pointer)) {
                setState(() => finish(e.pointer));
              }
            },
            child: SizedBox.fromSize(
              size: frame,
              child: ClipRect(
                child: Center(
                  child: Transform.translate(
                    offset: shift * size,
                    child: Transform.scale(scale: zoom, child: paint),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _CirclePainter extends CustomPainter {
  _CirclePainter(this.items, this.selected, this.stroke);
  final List<Offset> stroke;
  final List<Data?> items;
  final int? selected;
  @override
  void paint(Canvas canvas, Size size) {
    final mid = size.center(Offset.zero);
    final radius = size.width / 2 - 4;
    final scale = radius / boardRadius;
    canvas.drawCircle(mid, radius, Paint()..color = Colors.white);
    canvas.drawCircle(
      mid,
      radius,
      Paint()
        ..color = muted
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    final indices = [
      for (int i = 0; i < items.length; i++)
        if (i != selected && items[i] != null && !isNotImportant(items[i])) i,
      if (stroke.isEmpty &&
          selected != null &&
          items[selected!] != null &&
          !isNotImportant(items[selected!]))
        selected!,
    ];
    Offset project(Offset p) => mid + p * scale;
    Offset center(Data v) => project(_point(labelCenter(v)));
    void paintShape(Path path, bool active) {
      final color = active ? const Color(0xffa8441c) : pine;
      canvas.drawPath(path, Paint()..color = color.withValues(alpha: .12));
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = active ? 3 : 1.6,
      );
    }

    for (final i in indices) {
      final c = items[i]!;
      final path = Path();
      if (c.containsKey('outline')) {
        path.addPolygon(vertices(c).map(_point).map(project).toList(), true);
      } else {
        path.addOval(
          Rect.fromCircle(center: center(c), radius: c['r'] * scale),
        );
      }
      paintShape(path, i == selected);
    }
    if (stroke.isNotEmpty) {
      paintShape(Path()..addPolygon(stroke.map(project).toList(), false), true);
    }
    for (final i in indices) {
      final point = center(items[i]!);
      final label = TextPainter(
        text: TextSpan(
          text: '${i + 1}',
          style: TextStyle(
            color: i == selected ? Colors.white : ink,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      canvas.drawCircle(
        point,
        10,
        Paint()..color = i == selected ? const Color(0xffa8441c) : mint,
      );
      label.paint(canvas, point - Offset(label.width / 2, label.height / 2));
      label.dispose();
    }
  }

  @override
  bool shouldRepaint(_CirclePainter old) => true;
}

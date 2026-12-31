import 'package:twelve_cdt/language.dart';

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart'
    show
        EagerGestureRecognizer,
        PointerDownEvent,
        PointerMoveEvent,
        PointerUpEvent;

import 'priorities.dart';
import 'resource_examples.dart';
import 'outlines.dart';
import 'response_history.dart';
part 'board.dart';
part 'drawing_progress.dart';
part 'resource_help.dart';
part 'resource_picker.dart';

String wording((String, String) pair, bool it) => it ? pair.$2 : pair.$1;
const ink = Color(0xff183c36),
    pine = Color(0xff136854),
    mint = Color(0xffd9eee2),
    paper = Color(0xfff6f7f2),
    muted = Color(0xff506862),
    line = Color(0xffdce5df);
const heading = TextStyle(
  fontSize: 24,
  fontWeight: FontWeight.w700,
  letterSpacing: -.8,
  height: 1.2,
  color: ink,
);
const small = TextStyle(
  fontSize: 13,
  fontWeight: FontWeight.w500,
  color: muted,
);
const strong = TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: ink);
const gap = SizedBox(height: 16);
Widget stack(List<Widget> children) =>
    Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
Offset _point(Vertex v) => Offset(v.x, v.y);
Vertex _vertex(Offset p) => Vertex(p.dx, p.dy);
String _resource(int index, bool it) => wording(healthResources[index], it);
String _description(int index, bool it) =>
    wording(resourceDescriptions[index], it);
List<Data?> geometry(Data drawing) =>
    (drawing['circles'] as List).cast<Data?>();

String _zeroLabel(bool it) =>
    it ? 'Non è importante per me' : tr('Not important to me');

class DrawingReport extends StatelessWidget {
  const DrawingReport(this.circles, this.it, {super.key});
  final List<Data?> circles;
  final bool it;
  @override
  Widget build(BuildContext context) {
    final ranked = rankResources(circles);
    final zeros = [
      for (final (i, c) in circles.indexed)
        if (isNotImportant(c)) _resource(i, it),
    ];
    final answered = ranked.length + zeros.length;
    return stack([
      if (answered < circles.length) ...[
        Text(
          it
              ? 'Disegno parziale · $answered/12'
              : tr("Partial drawing · {0} of 12", [answered]),
          style: heading,
        ),
        Text(
          it
              ? 'Risorse senza ordine di priorità'
              : tr('Left blank and unranked'),
          style: strong,
        ),
        Text(
          [
            for (final (i, c) in circles.indexed)
              if (c == null) _resource(i, it),
          ].join(' · '),
        ),
      ],
      if (zeros.isNotEmpty) ...[
        Text('${_zeroLabel(it)} · 0%', style: strong),
        Text(zeros.join(' · ')),
        gap,
      ],
      if (ranked.isNotEmpty) ...[
        _Board(circles: circles),
        Text(
          it
              ? 'Ordine per area · A parità di area il posto è condiviso.'
              : tr('Ranked by area · Equal sizes share a rank.'),
          style: strong,
        ),
        Text(
          it
              ? 'Percentuali dell’area totale dei cerchi disegnati. Indicano importanza personale, non disponibilità o rischio.'
              : tr(
                  'Shares of the drawn shapes’ combined area reflect personal importance, not access or risk.',
                ),
          style: small,
        ),
      ],
      for (final r in ranked)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _ResourceHeading(r.index, it),
              Text(_description(r.index, it), style: small),
              const SizedBox(height: 6),
              Row(
                children: [
                  Text('#${r.rank}', style: strong),
                  const SizedBox(width: 10),
                  Expanded(
                    child: LinearProgressIndicator(
                      value: r.share / ranked.first.share,
                      semanticsLabel: _resource(r.index, it),
                      semanticsValue: '${(100 * r.share).toStringAsFixed(1)}%',
                      color: r.rank <= 3 ? pine : muted,
                      backgroundColor: line,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    r.share < .001
                        ? '<0.1%'
                        : '${(100 * r.share).toStringAsFixed(1)}%',
                  ),
                ],
              ),
            ],
          ),
        ),
    ]);
  }
}

typedef GuideBuilder = Widget Function(
  int resource,
  bool notImportant,
  VoidCallback? skip,
  List<Data> saved,
  ValueChanged<List<Data>> save,
);

class PriorityEditor extends StatefulWidget {
  const PriorityEditor({
    super.key,
    required this.it,
    this.connected = false,
    this.demo = false,
    this.draft,
    this.onDraft,
    this.allowPartial = false,
    this.initialAutoAdvance,
    this.guideBuilder,
    this.initialFreehand = false,
    this.allowMode = true,
    this.allowAdvance = true,
    this.randomize = false,
  });
  final bool initialFreehand, allowMode, allowAdvance, randomize;
  final GuideBuilder? guideBuilder;
  final bool connected, demo, allowPartial;
  final bool? initialAutoAdvance;
  final Data? draft;
  final ValueChanged<Data>? onDraft;
  final bool it;
  @override
  State<PriorityEditor> createState() => _PriorityEditorState();
}

class _PriorityEditorState extends State<PriorityEditor> {
  final circles = List<Data?>.filled(healthResources.length, null);
  List<Data> chats = const [];
  void saveChats(List<Data> next) {
    if (!mounted || ModalRoute.of(context)?.isActive == false) return;
    chats = next;
    checkpoint();
  }

  int index = 0;
  bool preview = false, guiding = false;
  bool freehand = false, retry = false;
  late bool autoAdvance;
  late final List<int> order;
  Data get preferences => widget.initialAutoAdvance == null
      ? {}
      : {
          'resourceOrder': [for (final i in order) i + 1],
          'autoAdvance': autoAdvance,
          'freehand': freehand,
        };
  Timer? pendingAdvance;
  int? previousIndex;

  void cancelAdvance() {
    pendingAdvance?.cancel();
    pendingAdvance = null;
  }

  void afterDrawing() {
    checkpoint();
    cancelAdvance();
    if (!autoAdvance) return;
    pendingAdvance = Timer(const Duration(milliseconds: 600), () {
      if (mounted && !preview && ModalRoute.of(context)?.isCurrent != false) {
        advance();
      }
    });
  }

  void select(int i) {
    cancelAdvance();
    previousIndex = null;
    index = i;
    retry = false;
    if (widget.allowMode && circles[i] != null && !isNotImportant(circles[i])) {
      freehand = circles[i]!.containsKey('outline');
    }
    checkpoint();
  }

  void trace(Data? result) {
    setState(() {
      retry = result == null;
      if (result != null) {
        history.shape(
          index,
          circles[index] == null ? 'draw' : 'redraw',
          result,
        );
        circles[index] = result;
        afterDrawing();
      }
    });
  }

  final note = TextEditingController();
  String t(String en, String it) => widget.it ? it : en;
  @override
  void dispose() {
    cancelAdvance();
    history.dispose();
    note.dispose();
    super.dispose();
  }

  int get count => circles.whereType<Data>().length;
  late final ResponseHistory history;
  @override
  void initState() {
    super.initState();
    autoAdvance = widget.initialAutoAdvance ?? false;
    final d = widget.draft;
    order = resourceOrder(d);
    if (d == null && widget.randomize) order.shuffle();
    index = order.first;
    freehand = widget.initialFreehand;
    if (widget.allowAdvance && d?['autoAdvance'] is bool) {
      autoAdvance = d!['autoAdvance'];
    }
    history = ResponseHistory(d?['history']);
    if (d != null) {
      chats = (d['guidedChats'] as List? ?? const []).cast<Data>();
      circles.setAll(0, geometry(d));
      index = d['index'];
      if (widget.allowMode) freehand = d['freehand'] ?? widget.initialFreehand;
      note.text = d['note'];
    }
  }

  void checkpoint() {
    if (history.length == 0 &&
        count == 0 &&
        note.text.isEmpty &&
        chats.isEmpty) {
      return;
    }
    widget.onDraft?.call({
      'circles': circles.toList(),
      ...preferences,
      if (chats.isNotEmpty) 'guidedChats': chats,
      'note': note.text,
      'index': index,
      if (widget.initialAutoAdvance == null) 'freehand': freehand,
      'history': history.snapshot(),
    });
  }

  bool expanded = false;
  Widget importanceChoice() {
    final selected = isNotImportant(circles[index]);
    return FilterChip(
      key: const ValueKey('not-important'),
      label: Text(_zeroLabel(widget.it)),
      selected: selected,
      onSelected: (value) {
        if (!value) {
          clear();
          return;
        }
        history.shape(index, 'notImportant', noImportance);
        setState(() {
          retry = false;
          circles[index] = noImportance;
        });
        afterDrawing();
      },
    );
  }

  void clear() {
    cancelAdvance();
    history.shape(index, 'clear', null);
    setState(() {
      circles[index] = null;
      checkpoint();
      retry = false;
    });
  }

  void draw(Data shape, bool tap) {
    final previous = circles[index];
    history.shape(
      index,
      previous == null
          ? 'draw'
          : tap && previous.containsKey('r')
          ? 'move'
          : 'redraw',
      shape,
    );
    setState(() => circles[index] = shape);
    afterDrawing();
  }

  bool sliding = false;
  bool creating = false;
  void resize(double value) {
    cancelAdvance();
    final c = isNotImportant(circles[index]) ? null : circles[index];
    final a = index * math.pi / 6 - math.pi / 2;
    setState(
      () => circles[index] = _circle(
        c == null ? Offset.fromDirection(a, 600) : _point(labelCenter(c)),
        value.round(),
      ),
    );
    if (!sliding) {
      history.shape(index, c == null ? 'draw' : 'resize', circles[index]);
      checkpoint();
    }
  }

  void advance() {
    cancelAdvance();
    if (circles[index] == null || preview) return;
    if (count == circles.length) {
      setState(() => preview = true);
      return;
    }
    moveTo(nextOpen!);
  }

  int? get nextOpen {
    for (var step = 1; step < circles.length; step++) {
      final candidate = order[(order.indexOf(index) + step) % order.length];
      if (circles[candidate] == null) return candidate;
    }
    return null;
  }

  void moveTo(int next) {
    final last = index;
    setState(() {
      select(next);
      previousIndex = last;
    });
  }

  Widget progressControls() {
    final previous = previousIndex;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _DrawingProgress(
          shapes: [for (final i in order) circles[i]],
          index: order.indexOf(index),
          it: widget.it,
        ),
        Row(
          children: [
            if (widget.allowAdvance) ...[
              Semantics(
                label: t(tr('Auto-advance'), 'Avanza automaticamente'),
                child: Switch.adaptive(
                  key: const ValueKey('auto-advance'),
                  value: autoAdvance,
                  onChanged: (enabled) {
                    cancelAdvance();
                    setState(() => autoAdvance = enabled);
                    checkpoint();
                  },
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  t(tr('Auto-advance'), 'Avanza automaticamente'),
                  style: small,
                ),
              ),
            ] else
              Expanded(
                child: Text(
                  autoAdvance ? tr("Auto-advance on") : tr("Auto-advance off"),
                  style: small,
                ),
              ),
            if (previous != null)
              IconButton(
                tooltip: t(
                  tr("Edit previous · {0}", [_resource(previous, widget.it)]),
                  'Modifica precedente · ${_resource(previous, widget.it)}',
                ),
                icon: const Icon(Icons.undo_rounded),
                onPressed: () => setState(() => select(previous)),
              ),
            if (expanded || guiding) ...[
              Text('$count / 12', style: small),
              resourcesButton(),
            ],
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) =>
      Listener(onPointerDown: (_) => cancelAdvance(), child: editor(context));

  Widget editor(BuildContext context) {
    final viewport = MediaQuery.sizeOf(context);
    final wide =
        viewport.width >= 720 && viewport.width >= viewport.height * .95;
    final controls = actions();
    final options = tools();
    final panelWidth = (viewport.width * .29).clamp(298.0, 376.0);
    final safe = MediaQuery.paddingOf(context);
    final height = viewport.height - safe.vertical - kToolbarHeight;
    final spare = viewport.width - safe.horizontal - panelWidth - height - 2;
    final rail = wide && spare >= 280 && height >= 460;
    final showNames = wide ? height >= 740 : viewport.width >= 620;
    final picker = resourcePicker(named: rail || showNames);
    final board = _Board(
      expanded: expanded || guiding,
      circles: circles,
      selected: index,
      onDraw: freehand ? null : draw,
      onOutline: freehand ? trace : null,
      it: widget.it,
    );
    if ((expanded || guiding) && !preview) return focusView(board);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          preview
              ? t(tr('Review · 12-CDT'), 'Riepilogo · 12-CDT')
              : widget.guideBuilder != null && viewport.width < 480
              ? '12-CDT'
              : '12-CDT · $count / 12',
        ),
        actions: [
          if (!preview &&
              widget.allowPartial &&
              count > 0 &&
              count < circles.length)
            TextButton(
              onPressed: () => setState(() => preview = true),
              child: Text(t(tr('Review'), 'Rivedi')),
            ),
          if (!preview && widget.guideBuilder != null) guideButton(),
          if (!preview)
            IconButton(
              tooltip: t(tr('Full screen'), 'Schermo intero'),
              icon: const Icon(Icons.fullscreen),
              onPressed: () => setState(() => expanded = true),
            ),
          if (!preview) resourcesButton(),
        ],
        leading: preview
            ? BackButton(onPressed: () => setState(() => preview = false))
            : null,
      ),
      bottomNavigationBar: preview || wide ? null : controls,
      body: SafeArea(
        child: preview
            ? reviewForm()
            : wide
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (rail) ...[
                    SizedBox(
                      width: math.min(340.0, spare),
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(10, 0, 10, 12),
                        children: picker,
                      ),
                    ),
                    const VerticalDivider(width: 1, color: line),
                  ],
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: board,
                    ),
                  ),
                  const VerticalDivider(width: 1, color: line),
                  SizedBox(
                    width: panelWidth,
                    child: Column(
                      children: [
                        Expanded(
                          child: ListView(
                            padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
                            children: [...options, if (!rail) ...picker],
                          ),
                        ),
                        const Divider(height: 1, color: line),
                        controls,
                      ],
                    ),
                  ),
                ],
              )
            : ListView(
                padding: const EdgeInsets.symmetric(vertical: 6),
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: stack(options),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: board,
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    child: stack(picker),
                  ),
                ],
              ),
      ),
    );
  }

  Widget resourcesButton() => IconButton(
    tooltip: t(tr('All 12 resources'), 'Tutte le 12 risorse'),
    icon: const Icon(Icons.format_list_numbered),
    onPressed: () async {
      final pick = await showModalBottomSheet<int>(
        context: context,
        showDragHandle: true,
        builder: (ctx) => SafeArea(
          child: ListView(
            children: [
              for (final i in order)
                ListTile(
                  leading: _ResourceIcon(i),
                  title: Text('${i + 1} · ${_resource(i, widget.it)}'),
                  subtitle: Text(
                    isNotImportant(circles[i])
                        ? '${_zeroLabel(widget.it)} · 0%'
                        : _description(i, widget.it),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (circles[i] != null)
                        Icon(
                          Icons.check,
                          color: pine,
                          semanticLabel: t(tr('Complete'), 'Completato'),
                        ),
                      _HelpButton(i, widget.it),
                    ],
                  ),
                  onTap: () => Navigator.pop(ctx, i),
                ),
            ],
          ),
        ),
      );
      if (mounted && pick != null) setState(() => select(pick));
    },
  );

  Widget guideButton() {
    void toggle() => setState(() => guiding = !guiding);
    final icon = Icon(guiding ? Icons.chat_bubble : Icons.chat_bubble_outline);
    final label = guiding ? tr('Hide chat') : tr('Guided chat');
    return MediaQuery.sizeOf(context).width >= 720
        ? TextButton.icon(onPressed: toggle, icon: icon, label: Text(label))
        : IconButton(tooltip: label, onPressed: toggle, icon: icon);
  }

  Widget guidedBoard(Widget board) {
    final next = nextOpen;
    final panel = widget.guideBuilder!(
      index,
      isNotImportant(circles[index]),
      circles[index] == null && next != null ? () => moveTo(next) : null,
      chats,
      saveChats,
    );
    return LayoutBuilder(
      builder: (context, box) {
        if (box.maxHeight < 150) {
          return SingleChildScrollView(
            child: SizedBox(height: 180, child: panel),
          );
        }
        final side =
            box.maxWidth >= 720 ||
            (box.maxWidth >= 550 && box.maxWidth > box.maxHeight * 1.35);
        return Flex(
          direction: side ? Axis.horizontal : Axis.vertical,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (box.maxHeight >= 260 || side) Expanded(child: board),
            if (side)
              const VerticalDivider(width: 1)
            else
              const Divider(height: 1),
            SizedBox(
              width: side
                  ? (box.maxWidth * .36).clamp(
                      math.min(280.0, box.maxWidth * .53),
                      420.0,
                    )
                  : null,
              height: side
                  ? null
                  : box.maxHeight < 260
                  ? box.maxHeight - 1
                  : (box.maxHeight * .38).clamp(168.0, 355.0),
              child: panel,
            ),
          ],
        );
      },
    );
  }

  Widget focusView(Widget board) {
    void leave() {
      cancelAdvance();
      setState(() {
        if (guiding) {
          guiding = false;
        } else {
          expanded = false;
        }
      });
    }

    final narrow = MediaQuery.sizeOf(context).width < 720;
    final label = '${index + 1} · ${_resource(index, widget.it)}';
    final landscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) leave();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: guiding
                ? tr('Back to drawing')
                : t(tr('Exit full screen'), 'Esci da schermo intero'),
            icon: Icon(guiding ? Icons.arrow_back : Icons.fullscreen_exit),
            onPressed: leave,
          ),
          title: Text(narrow ? '12-CDT' : label, style: strong),
          actions: [
            if (widget.guideBuilder != null) guideButton(),
            _HelpButton(index, widget.it),
            IconButton(
              tooltip: t(tr('Clear shape'), 'Cancella forma'),
              onPressed:
                  circles[index] == null || isNotImportant(circles[index])
                  ? null
                  : clear,
              icon: const Icon(Icons.delete_outline),
            ),
            IconButton(
              tooltip: count == circles.length
                  ? t(tr('Review drawing'), 'Rivedi disegno')
                  : t(tr('Next circle'), 'Cerchio successivo'),
              onPressed: circles[index] == null ? null : advance,
              icon: Icon(
                count == circles.length ? Icons.done : Icons.arrow_forward,
              ),
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              if (narrow && !guiding)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
                  child: Text(
                    label,
                    style: strong,
                    textAlign: TextAlign.center,
                  ),
                ),
              if (widget.initialAutoAdvance != null &&
                  (!guiding || MediaQuery.viewInsetsOf(context).bottom == 0))
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 580),
                    child: progressControls(),
                  ),
                ),
              if ((!landscape && !guiding) || retry)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Text(
                    retry
                        ? t(
                            tr('Close the loop and try again.'),
                            'Chiudi la forma e riprova.',
                          )
                        : t(
                            tr(
                              'Draw with one finger. Pinch or slide with two.',
                            ),
                            'Disegna con un dito. Usa due dita per zoom e spostamento.',
                          ),
                    style: small,
                    textAlign: TextAlign.center,
                  ),
                ),
              if (MediaQuery.viewInsetsOf(context).bottom == 0)
                importanceChoice(),
              Expanded(child: guiding ? guidedBoard(board) : board),
            ],
          ),
        ),
      ),
    );
  }

  Widget actions() {
    final current = circles[index];
    final all = count == circles.length;
    return SafeArea(
      top: false,
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 580),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.initialAutoAdvance != null) progressControls(),
                if (retry)
                  Text(
                    t(
                      tr(
                        'Try again with one closed loop. Avoid crossing your own line.',
                      ),
                      'Riprova con una forma chiusa senza incrociare il tratto.',
                    ),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                importanceChoice(),
                if (freehand)
                  TextButton.icon(
                    onPressed: current == null || isNotImportant(current)
                        ? null
                        : clear,
                    icon: const Icon(Icons.delete_outline),
                    label: Text(t(tr('Clear shape'), 'Cancella forma')),
                  )
                else
                  Row(
                    children: [
                      IconButton(
                        tooltip: t(tr('Clear circle'), 'Cancella cerchio'),
                        onPressed: current == null || isNotImportant(current)
                            ? null
                            : clear,
                        icon: const Icon(Icons.delete_outline),
                      ),
                      Expanded(
                        child: Slider(
                          value: current == null
                              ? 0
                              : math
                                    .sqrt(shapeArea(current) / math.pi)
                                    .clamp(0, 1000)
                                    .toDouble(),
                          max: 1000,
                          divisions: 1000,
                          onChangeStart: (_) {
                            sliding = true;
                            creating =
                                circles[index] == null ||
                                isNotImportant(circles[index]);
                          },
                          onChanged: resize,
                          onChangeEnd: (_) {
                            sliding = false;
                            if (circles[index] != null) {
                              history.shape(
                                index,
                                creating ? 'draw' : 'resize',
                                circles[index],
                              );
                              checkpoint();
                            }
                          },
                          semanticFormatterCallback: (v) =>
                              '${v.round()} / 1000',
                        ),
                      ),
                      const Icon(Icons.circle_outlined),
                    ],
                  ),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: current == null ? null : advance,
                    child: Text(
                      all
                          ? t(tr('Review drawing'), 'Rivedi disegno')
                          : t(tr('Next circle'), 'Cerchio successivo'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> tools() => [
    if (widget.allowMode)
      SegmentedButton<bool>(
        segments: [
          ButtonSegment(
            value: false,
            icon: const Icon(Icons.circle_outlined),
            label: Text(t(tr('Circle'), 'Cerchio')),
          ),
          ButtonSegment(
            value: true,
            icon: const Icon(Icons.gesture),
            label: Text(t(tr('Freehand'), 'A mano libera')),
          ),
        ],
        selected: {freehand},
        showSelectedIcon: false,
        onSelectionChanged: (v) => setState(() {
          freehand = v.single;
          checkpoint();
          retry = false;
        }),
      ),
    const SizedBox(height: 6),
    Text(
      freehand
          ? t(
              tr(
                'Draw a closed loop. Larger means more important to your health. Shapes may overlap.',
              ),
              'Disegna un cerchio in un solo tratto con dito, mouse o penna. Chiudilo vicino alla partenza. Un’area maggiore indica più importanza. Puoi sovrapporre le forme.',
            )
          : t(
              tr(
                'Drag from the centre or use the slider. Larger means more important to your health. Circles may overlap.',
              ),
              'Trascina dal centro al bordo o usa il cursore. Un’area maggiore indica più importanza. I cerchi possono sovrapporsi.',
            ),
      style: small,
    ),
    gap,
    _ResourceHeading(index, widget.it),
    Text(_description(index, widget.it), style: small),
  ];
  List<Widget> resourcePicker({required bool named}) => [
    gap,
    if (named) ...[
      Text(t(tr('Resources'), 'Risorse'), style: strong),
      const SizedBox(height: 6),
    ],
    _ResourcePicker(
      order: order,
      circles: circles,
      selected: index,
      it: widget.it,
      named: named,
      onPick: (i) => setState(() => select(i)),
    ),
    gap,
    if (!named)
      Text(
        t(
          tr('Select a number to redraw it. Underlined numbers are complete.'),
          'Seleziona un numero per ridisegnarlo. I numeri sottolineati sono completi.',
        ),
        style: small,
      ),
    Text(
      t(
        tr('Digital adaptation of Beltoft et al. (2026)'),
        'Adattamento digitale di Beltoft et al. (2026)',
      ),
      style: small,
    ),
  ];

  Widget reviewForm() => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 720),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 24),
        children: [
          if (widget.initialAutoAdvance != null && count == circles.length) ...[
            _DrawingProgress(shapes: circles, index: -1, it: widget.it),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => setState(() {
                  preview = false;
                  select(index);
                }),
                icon: const Icon(Icons.undo_rounded),
                label: Text(
                  t(
                    tr("Edit last · {0}", [_resource(index, widget.it)]),
                    'Modifica ultimo · ${_resource(index, widget.it)}',
                  ),
                ),
              ),
            ),
          ],
          if (count < circles.length) ...[
            FilledButton(
              onPressed: () => setState(() {
                preview = false;
                select(order.firstWhere((i) => circles[i] == null));
              }),
              child: Text(
                t(
                  tr("Continue drawing · {0} left", [12 - count]),
                  'Continua · ne mancano ${12 - count}',
                ),
              ),
            ),
            gap,
          ],
          DrawingReport(circles, widget.it),
          gap,
          TextField(
            controller: note,
            onChanged: (_) => checkpoint(),
            maxLength: 500,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: t(
                tr('What should we know? (optional)'),
                'Cosa vuoi aggiungere? (facoltativo)',
              ),
            ),
          ),
          Text(
            widget.connected
                ? t(
                    tr(
                      'Saving shares this drawing, note and edit history with your care team.',
                    ),
                    'Il disegno, la nota e la cronologia saranno condivisi con il team.',
                  )
                : widget.demo
                ? t(
                    tr('Saved only in this demo.'),
                    'Salvato solo in questa demo.',
                  )
                : t(
                    tr('Saved on this device.'),
                    'Salvato su questo dispositivo.',
                  ),
          ),
          Text(
            t(
              tr(
                'Timing and earlier shapes are saved with the drawing. Edit history stays out of chat.',
              ),
              'Orari e forme precedenti vengono salvati. Note e cronologia sono escluse dalla chat.',
            ),
            style: small,
          ),
          gap,
          FilledButton(
            onPressed: () => Navigator.pop(context, {
              'circles': circles.toList(),
              ...preferences,
              if (chats.isNotEmpty) 'guidedChats': chats,
              'note': note.text,
              'history': history.finish(),
            }),
            child: Text(
              count < circles.length
                  ? t(tr('Save partial drawing'), 'Salva disegno parziale')
                  : widget.connected
                  ? t(tr('Save and share'), 'Salva e condividi')
                  : t(tr('Save drawing'), 'Salva disegno'),
            ),
          ),
          OutlinedButton(
            onPressed: () => setState(() => preview = false),
            child: Text(t(tr('Edit circles'), 'Modifica cerchi')),
          ),
        ],
      ),
    ),
  );
}

Data _circle(Offset center, int radius) {
  final r = radius.clamp(1, boardRadius);
  final room = boardRadius - r;
  if (center.distance > room) center = center * (room / center.distance);
  return {'x': center.dx.truncate(), 'y': center.dy.truncate(), 'r': r};
}

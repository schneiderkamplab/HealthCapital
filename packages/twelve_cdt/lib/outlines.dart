import 'dart:math' as math;

typedef Data = Map<String, dynamic>;
typedef Vertex = math.Point<double>;

const maxVertices = 192;

List<Vertex> vertices(Data shape) => [
  for (final p in shape['outline'] as List)
    Vertex(p[0].toDouble(), p[1].toDouble()),
];

double _cross(Vertex a, Vertex b) => a.x * b.y - a.y * b.x;

double _twiceArea(List<Vertex> points) {
  var sum = 0.0;
  for (final (i, p) in points.indexed) {
    sum += _cross(p, points[(i + 1) % points.length]);
  }
  return sum;
}

double outlineArea(List<Vertex> points) => _twiceArea(points).abs() / 2;

/// An explicit answer has no board geometry. Null still means unanswered.
const noImportance = <String, dynamic>{'notImportant': true, 'area': 0};
bool isNotImportant(dynamic value) =>
    value is Data &&
    value.length == 2 &&
    value['notImportant'] == true &&
    value['area'] is int &&
    value['area'] == 0;

double shapeArea(Data shape) => isNotImportant(shape)
    ? 0.0
    : shape.containsKey('outline')
    ? outlineArea(vertices(shape))
    : math.pi * shape['r'] * shape['r'];

Vertex labelCenter(Data shape) {
  if (!shape.containsKey('outline')) {
    return Vertex(shape['x'].toDouble(), shape['y'].toDouble());
  }
  final points = vertices(shape);
  var sum = const Vertex(0, 0);
  for (final (i, p) in points.indexed) {
    final q = points[(i + 1) % points.length];
    sum += (p + q) * _cross(p, q);
  }
  return sum * (1 / (3 * _twiceArea(points)));
}

// A crossing makes enclosed area ambiguous. Trim overdraw at the join,
// but ask for a retry if there are additional loops.
(int, int)? _crossing(List<Vertex> points) {
  final n = points.length;
  for (int i = 0; i < n; i++) {
    final a = points[i], b = points[(i + 1) % n];
    for (int j = i + 2; j < n; j++) {
      if (i == 0 && j == n - 1) continue;
      final c = points[j], d = points[(j + 1) % n];
      if (_cross(b - a, c - a) * _cross(b - a, d - a) < 0 &&
          _cross(d - c, a - c) * _cross(d - c, b - c) < 0) {
        return (i, j);
      }
    }
  }
  return null;
}

bool validOutline(Data shape, int radius) {
  final raw = shape['outline'];
  if (shape.length != 1 ||
      raw is! List ||
      raw.length < 3 ||
      raw.length > maxVertices) {
    return false;
  }
  for (final p in raw) {
    if (p is! List ||
        p.length != 2 ||
        p[0] is! int ||
        p[1] is! int ||
        (p[0] as int).abs() > radius ||
        (p[1] as int).abs() > radius ||
        p[0] * p[0] + p[1] * p[1] > radius * radius) {
      return false;
    }
  }
  final points = vertices(shape);
  return points.toSet().length == points.length &&
      _twiceArea(points).abs() >= 1200 &&
      _crossing(points) == null;
}

Data? finishOutline(List<Vertex> stroke, int radius) {
  if (stroke.length < 3) return null;
  final n = math.min(stroke.length, maxVertices);
  var points = <Vertex>[];
  for (int i = 0; i < n; i++) {
    final p = stroke[(i * (stroke.length - 1) / (n - 1)).round()];
    final q = p.magnitude > radius ? p * (radius / p.magnitude) : p;
    final point = Vertex(q.x.truncateToDouble(), q.y.truncateToDouble());
    if (points.isEmpty || point != points.last) points.add(point);
  }
  if (points.length < 3) return null;
  final gap = (points.first - points.last).magnitude;
  final xs = points.map((p) => p.x), ys = points.map((p) => p.y);
  final span = math.max(
    xs.reduce(math.max) - xs.reduce(math.min),
    ys.reduce(math.max) - ys.reduce(math.min),
  );
  if (points.first == points.last) points.removeLast();
  if (points.length < 3) return null;
  final crossing = _crossing(points);
  if (crossing != null && crossing.$2 - crossing.$1 > points.length * .65) {
    points = points.sublist(crossing.$1 + 1, crossing.$2 + 1);
  }
  if (points.length < 3) return null;
  if (gap > span * .45 && crossing == null) {
    return null;
  }
  final result = <String, dynamic>{
    'outline': [
      for (final p in points) [p.x.toInt(), p.y.toInt()],
    ],
  };
  return validOutline(result, radius) ? result : null;
}

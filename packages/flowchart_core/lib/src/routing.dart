import 'geometry.dart';
import 'model.dart';
import 'shape.dart';

/// The drawn path of an edge.
final class EdgeRoute {
  /// Creates a route from its polyline.
  EdgeRoute(Iterable<Vec> points) : points = List.unmodifiable(points);

  /// At least two points, from source to target.
  final List<Vec> points;

  /// Where the label is centered: halfway along the path.
  Vec get labelPosition => pointAlong(points, 0.5);
}

/// Distance an orthogonal line runs straight out of a node before turning.
const routeMargin = 16.0;

const _bendPenalty = 30.0;
const _fallbackPenalty = 1e7;

/// Computes the path of [edge]; its nodes must exist in [diagram].
EdgeRoute routeEdge(Diagram diagram, Edge edge) {
  final from = diagram.node(edge.from), to = diagram.node(edge.to);
  if (from == null || to == null) {
    throw ArgumentError('edge ${edge.id} points to a missing node');
  }
  if (edge.style == EdgeStyle.straight) return _straight(from, to, edge);

  List<Vec>? best;
  var bestCost = double.infinity;
  for (final a in _choices(edge.fromAnchor)) {
    for (final b in _choices(edge.toAnchor)) {
      final (points, cost) = _orthogonal(from, a, to, b);
      if (cost < bestCost - 1e-9) {
        best = points;
        bestCost = cost;
      }
    }
  }
  return EdgeRoute(best!);
}

List<Anchor> _choices(Anchor? fixed) => fixed == null ? Anchor.values : [fixed];

EdgeRoute _straight(Node from, Node to, Edge edge) {
  final a = edge.fromAnchor, b = edge.toAnchor;
  final start = a != null ? anchorPoint(from, a) : null;
  final end = b != null ? anchorPoint(to, b) : null;
  return EdgeRoute([
    start ?? borderPoint(from, end ?? to.bounds.center),
    end ?? borderPoint(to, start ?? from.bounds.center),
  ]);
}

Vec _direction(Anchor a) => switch (a) {
      Anchor.top => const Vec(0, -1),
      Anchor.right => const Vec(1, 0),
      Anchor.bottom => const Vec(0, 1),
      Anchor.left => const Vec(-1, 0),
    };

Vec _stub(Box box, Vec p, Anchor a, double margin) => switch (a) {
      Anchor.top => Vec(p.x, box.top - margin),
      Anchor.right => Vec(box.right + margin, p.y),
      Anchor.bottom => Vec(p.x, box.bottom + margin),
      Anchor.left => Vec(box.left - margin, p.y),
    };

(List<Vec>, double) _orthogonal(Node from, Anchor a, Node to, Anchor b) {
  final start = anchorPoint(from, a), end = anchorPoint(to, b);
  // Shorter stubs let lines pass between nodes that are close together.
  for (final margin in const [routeMargin, routeMargin / 4, 0.5]) {
    final s = _stub(from.bounds, start, a, margin);
    final t = _stub(to.bounds, end, b, margin);
    final obstacles = [from.bounds, to.bounds];
    if (obstacles.any((o) => _inside(o, s) || _inside(o, t))) continue;
    // A stub long enough to jump over the other node would cut through it.
    if (_crosses(to.bounds, start, s) || _crosses(from.bounds, t, end)) {
      continue;
    }
    final path = _search(s, t, _direction(a), _direction(b), obstacles, margin);
    if (path != null) {
      final points = _simplify([start, ...path, end]);
      return (points, _cost(points));
    }
  }
  // Overlapping nodes: no clean path exists, so draw a single elbow.
  final corner = a == Anchor.left || a == Anchor.right
      ? Vec(end.x, start.y)
      : Vec(start.x, end.y);
  final points = _simplify([start, corner, end]);
  return (points, _cost(points) + _fallbackPenalty);
}

bool _inside(Box box, Vec p) =>
    p.x > box.left && p.x < box.right && p.y > box.top && p.y < box.bottom;

bool _crosses(Box box, Vec a, Vec b) {
  final segment = Box.fromPoints(a, b);
  return segment.left < box.right &&
      segment.right > box.left &&
      segment.top < box.bottom &&
      segment.bottom > box.top;
}

List<double> _lines(Iterable<double> values) => values.toSet().toList()..sort();

/// Cheapest path on the sparse grid of lines around both boxes.
List<Vec>? _search(
    Vec s, Vec t, Vec outS, Vec outT, List<Box> boxes, double margin) {
  final [a, b] = boxes;
  final xs = _lines([
    s.x,
    t.x,
    for (final o in boxes) ...[o.left - margin, o.right + margin],
    (a.right + b.left) / 2,
    (b.right + a.left) / 2,
  ]);
  final ys = _lines([
    s.y,
    t.y,
    for (final o in boxes) ...[o.top - margin, o.bottom + margin],
    (a.bottom + b.top) / 2,
    (b.bottom + a.top) / 2,
  ]);
  const moves = [Vec(1, 0), Vec(0, 1), Vec(-1, 0), Vec(0, -1)];
  // State: column, row, heading.
  final first = (xs.indexOf(s.x), ys.indexOf(s.y), moves.indexOf(outS));
  final cost = <(int, int, int), double>{first: 0};
  final previous = <(int, int, int), (int, int, int)>{};
  final open = <(int, int, int)>{first};
  final goalX = xs.indexOf(t.x), goalY = ys.indexOf(t.y);
  final arrival = (moves.indexOf(outT) + 2) % 4;

  (int, int, int)? goal;
  var goalCost = double.infinity;
  while (open.isNotEmpty) {
    var here = open.first;
    for (final state in open) {
      if (cost[state]! < cost[here]!) here = state;
    }
    open.remove(here);
    final (x, y, heading) = here;
    final soFar = cost[here]!;
    if (soFar >= goalCost) break;
    if (x == goalX && y == goalY) {
      // Turning back into the target stub is never allowed.
      if (heading != (arrival + 2) % 4) {
        final total = soFar + (heading == arrival ? 0 : _bendPenalty);
        if (total < goalCost) {
          goal = here;
          goalCost = total;
        }
      }
      continue;
    }
    for (var m = 0; m < 4; m++) {
      if (m == (heading + 2) % 4) continue;
      final nx = x + moves[m].x.toInt(), ny = y + moves[m].y.toInt();
      if (nx < 0 || ny < 0 || nx >= xs.length || ny >= ys.length) continue;
      final p = Vec(xs[x], ys[y]), q = Vec(xs[nx], ys[ny]);
      if (boxes.any((o) => _crosses(o, p, q))) continue;
      final next = (nx, ny, m);
      final value = soFar + p.distanceTo(q) + (m == heading ? 0 : _bendPenalty);
      if (value < (cost[next] ?? double.infinity)) {
        cost[next] = value;
        previous[next] = here;
        open.add(next);
      }
    }
  }
  if (goal == null) return null;
  final path = <Vec>[];
  for ((int, int, int)? k = goal; k != null; k = previous[k]) {
    path.add(Vec(xs[k.$1], ys[k.$2]));
  }
  return path.reversed.toList();
}

List<Vec> _simplify(List<Vec> points) {
  final out = <Vec>[points.first];
  for (final p in points.skip(1)) {
    if (p == out.last) continue;
    if (out.length > 1) {
      final a = out[out.length - 2], b = out.last;
      if ((a.x == b.x && b.x == p.x) || (a.y == b.y && b.y == p.y)) {
        out.removeLast();
      }
    }
    out.add(p);
  }
  if (out.length == 1) out.add(points.last);
  return out;
}

double _cost(List<Vec> points) {
  var total = (points.length - 2) * _bendPenalty;
  for (var i = 1; i < points.length; i++) {
    total += points[i - 1].distanceTo(points[i]);
  }
  return total;
}

import 'package:flowchart_core/flowchart_core.dart';
import 'package:test/test.dart';

import 'support.dart';

void expectNear(Vec actual, double x, double y) {
  expect(actual.x, closeTo(x, 1e-6));
  expect(actual.y, closeTo(y, 1e-6));
}

/// Fails if an axis-parallel segment runs through the inside of a node.
void expectClear(Diagram d, List<Vec> points) {
  for (var i = 1; i < points.length; i++) {
    final a = points[i - 1], b = points[i];
    expect(a.x == b.x || a.y == b.y, isTrue, reason: '$a $b');
    for (var t = 0.0; t <= 1; t += 0.02) {
      final p = a + (b - a) * t;
      for (final n in d.nodes) {
        final r = n.bounds;
        expect(p.x > r.left && p.x < r.right && p.y > r.top && p.y < r.bottom,
            isFalse,
            reason: '$p is inside ${n.id}');
      }
    }
  }
}

void main() {
  test('border points per shape', () {
    // Center (50, 25), ray at 45 degrees down and right.
    const target = Vec(150, 125);
    expectNear(borderPoint(node('r'), target), 75, 50);
    // |t|/50 + |t|/25 = 1 gives t = 50/3.
    expectNear(borderPoint(node('d', 0, 0, NodeShape.decision), target),
        50 + 50 / 3, 25 + 50 / 3);
    // End cap centered at (75, 25), r = 25: (t - 25)^2 + t^2 = 625, t = 25.
    expectNear(
        borderPoint(node('t', 0, 0, NodeShape.terminator), target), 75, 50);
    // Skew 12.5; the bottom side is y = 50.
    expectNear(borderPoint(node('i', 0, 0, NodeShape.io), target), 75, 50);
    // Right side of the parallelogram at center height.
    expectNear(borderPoint(node('i', 0, 0, NodeShape.io), const Vec(500, 25)),
        93.75, 25);
  });

  test('anchors', () {
    final io = node('i', 0, 0, NodeShape.io);
    expectNear(anchorPoint(io, Anchor.left), 6.25, 25);
    expect(nearestAnchor(io, const Vec(50, 500)), Anchor.bottom);
    expect(nearestAnchor(io, const Vec(-500, 25)), Anchor.left);
  });

  test('straight line between facing sides', () {
    final d = Diagram(
        nodes: [node('a'), node('b', 300)],
        edges: [edge('e', 'a', 'b', EdgeStyle.straight)]);
    final route = routeEdge(d, d.edges.single);
    expectNear(route.points.first, 100, 25);
    expectNear(route.points.last, 300, 25);
    expectNear(route.labelPosition, 200, 25);
  });

  test('orthogonal line picks the facing anchors', () {
    final d = Diagram(
        nodes: [node('a'), node('b', 0, 200)], edges: [edge('e', 'a', 'b')]);
    expect(routeEdge(d, d.edges.single).points,
        [const Vec(50, 50), const Vec(50, 200)]);
  });

  test('orthogonal line goes around when anchors face away', () {
    final d = Diagram(nodes: [
      node('a'),
      node('b', 300, 100)
    ], edges: [
      edge('e', 'a', 'b')
          .copyWith(fromAnchor: () => Anchor.left, toAnchor: () => Anchor.right)
    ]);
    final points = routeEdge(d, d.edges.single).points;
    expect(points.first, const Vec(0, 25));
    expect(points.last, const Vec(400, 125));
    expectClear(d, points);
  });

  test('never cuts through either node, for any anchor pair', () {
    for (final b in [node('b', 130, 10), node('b', -40, 120)]) {
      for (final from in Anchor.values) {
        for (final to in Anchor.values) {
          final e = edge('e', 'a', 'b')
              .copyWith(fromAnchor: () => from, toAnchor: () => to);
          final d = Diagram(nodes: [node('a'), b], edges: [e]);
          expectClear(d, routeEdge(d, e).points);
        }
      }
    }
  });

  test('overlapping nodes still give a path; missing node throws', () {
    final d = Diagram(
        nodes: [node('a'), node('b', 10, 10)], edges: [edge('e', 'a', 'b')]);
    expect(routeEdge(d, d.edges.single).points.length, greaterThan(1));
    expect(() => routeEdge(d, edge('x', 'a', 'z')), throwsArgumentError);
  });
}

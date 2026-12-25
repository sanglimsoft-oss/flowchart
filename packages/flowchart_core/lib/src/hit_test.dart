import 'geometry.dart';
import 'model.dart';
import 'routing.dart';
import 'shape.dart';

/// The front-most node whose outline contains [p], or null.
Node? nodeAt(Diagram diagram, Vec p) {
  for (final n in diagram.nodes.reversed) {
    if (shapeContains(n, p)) return n;
  }
  return null;
}

/// Nodes inside [area]; with [partial], nodes that merely overlap it too.
List<Node> nodesInRect(Diagram diagram, Box area, {bool partial = false}) => [
      for (final n in diagram.nodes)
        if (partial ? area.overlaps(n.bounds) : area.containsBox(n.bounds)) n,
    ];

/// The closest edge within [tolerance] of [p]; ties go to the front-most.
Edge? edgeAt(Diagram diagram, Vec p, {double tolerance = 6}) {
  Edge? best;
  var bestDistance = tolerance;
  for (final e in diagram.edges.reversed) {
    final points = routeEdge(diagram, e).points;
    for (var i = 1; i < points.length; i++) {
      final d = distanceToSegment(p, points[i - 1], points[i]);
      if (d < bestDistance || (best == null && d == bestDistance)) {
        best = e;
        bestDistance = d;
      }
    }
  }
  return best;
}

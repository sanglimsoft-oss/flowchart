import 'dart:math' as math;

import 'geometry.dart';
import 'model.dart';

/// Horizontal slant of the sides of an input/output parallelogram.
double ioSkew(Box b) => math.min(b.width, b.height) / 4;

/// Size of the folded corner of a note.
double noteFold(Box b) => math.min(12, math.min(b.width, b.height) / 4);

/// Outline corners, clockwise. Empty for terminators, whose ends are round.
List<Vec> shapePolygon(Node node) {
  final b = node.bounds;
  final c = b.center;
  switch (node.shape) {
    case NodeShape.process:
      return [
        Vec(b.left, b.top),
        Vec(b.right, b.top),
        Vec(b.right, b.bottom),
        Vec(b.left, b.bottom),
      ];
    case NodeShape.decision:
      return [
        Vec(c.x, b.top),
        Vec(b.right, c.y),
        Vec(c.x, b.bottom),
        Vec(b.left, c.y),
      ];
    case NodeShape.io:
      final s = ioSkew(b);
      return [
        Vec(b.left + s, b.top),
        Vec(b.right, b.top),
        Vec(b.right - s, b.bottom),
        Vec(b.left, b.bottom),
      ];
    case NodeShape.note:
      final f = noteFold(b);
      return [
        Vec(b.left, b.top),
        Vec(b.right - f, b.top),
        Vec(b.right, b.top + f),
        Vec(b.right, b.bottom),
        Vec(b.left, b.bottom),
      ];
    case NodeShape.terminator:
      return const [];
  }
}

/// Whether [p] is inside the outline of [node].
bool shapeContains(Node node, Vec p) {
  final b = node.bounds;
  if (!b.contains(p)) return false;
  if (node.shape == NodeShape.terminator) {
    final r = math.min(b.width, b.height) / 2;
    final nearest = Vec(
        p.x.clamp(b.left + r, b.right - r), p.y.clamp(b.top + r, b.bottom - r));
    return p.distanceTo(nearest) <= r + 1e-9;
  }
  final poly = shapePolygon(node);
  // All outlines are convex and clockwise on screen.
  for (var i = 0; i < poly.length; i++) {
    final a = poly[i], d = poly[(i + 1) % poly.length] - a;
    if (d.x * (p.y - a.y) - d.y * (p.x - a.x) < -1e-9) return false;
  }
  return true;
}

/// The position of a connection point on the outline of [node].
Vec anchorPoint(Node node, Anchor anchor) {
  final b = node.bounds;
  final c = b.center;
  final inset = node.shape == NodeShape.io ? ioSkew(b) / 2 : 0.0;
  return switch (anchor) {
    Anchor.top => Vec(c.x, b.top),
    Anchor.right => Vec(b.right - inset, c.y),
    Anchor.bottom => Vec(c.x, b.bottom),
    Anchor.left => Vec(b.left + inset, c.y),
  };
}

/// The connection point of [node] closest to [p].
Anchor nearestAnchor(Node node, Vec p) {
  var best = Anchor.top;
  for (final a in Anchor.values) {
    if (anchorPoint(node, a).distanceTo(p) <
        anchorPoint(node, best).distanceTo(p)) {
      best = a;
    }
  }
  return best;
}

/// Where the ray from the center of [node] towards [target] leaves the
/// outline. Returns the right anchor if [target] is the center.
Vec borderPoint(Node node, Vec target) {
  final c = node.bounds.center;
  final d = target - c;
  if (d.x == 0 && d.y == 0) return anchorPoint(node, Anchor.right);
  // The outline is convex and holds the center, so bisection along the ray
  // finds the single crossing.
  final length = math.sqrt(d.x * d.x + d.y * d.y);
  var low = 0.0;
  var high = (node.bounds.width + node.bounds.height) / length;
  for (var i = 0; i < 60; i++) {
    final mid = (low + high) / 2;
    if (shapeContains(node, c + d * mid)) {
      low = mid;
    } else {
      high = mid;
    }
  }
  return c + d * low;
}

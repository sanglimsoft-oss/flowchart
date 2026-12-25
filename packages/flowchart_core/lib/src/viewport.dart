import 'dart:math' as math;

import 'geometry.dart';
import 'model.dart';
import 'routing.dart';

/// The rectangle covering all nodes and edge paths, or null when empty.
/// Label text is not measured.
Box? contentBounds(Diagram diagram) {
  Box? box;
  void add(Box other) => box = box?.union(other) ?? other;
  for (final n in diagram.nodes) {
    add(n.bounds);
  }
  for (final e in diagram.edges) {
    for (final p in routeEdge(diagram, e).points) {
      add(Box(p.x, p.y, 0, 0));
    }
  }
  return box;
}

/// Maps diagram coordinates to view coordinates: `view = p * scale + offset`.
final class ViewTransform {
  /// Creates a transform.
  const ViewTransform(this.scale, this.offset);

  /// Zoom factor.
  final double scale;

  /// Translation in view units.
  final Vec offset;

  /// Diagram point to view point.
  Vec toView(Vec p) => p * scale + offset;

  /// View point to diagram point.
  Vec toDiagram(Vec p) => (p - offset) * (1 / scale);
}

/// Centers [content] in a view, zooming at most to [maxScale].
ViewTransform fitToView(Box content, double viewWidth, double viewHeight,
    {double padding = 24, double maxScale = 2}) {
  if (!(viewWidth > 0) || !(viewHeight > 0) || !(maxScale > 0)) {
    throw ArgumentError('view size and maxScale must be > 0');
  }
  final width = math.max(viewWidth - 2 * padding, 1);
  final height = math.max(viewHeight - 2 * padding, 1);
  var scale = maxScale;
  if (content.width > 0) scale = math.min(scale, width / content.width);
  if (content.height > 0) scale = math.min(scale, height / content.height);
  return ViewTransform(
      scale, Vec(viewWidth / 2, viewHeight / 2) - content.center * scale);
}

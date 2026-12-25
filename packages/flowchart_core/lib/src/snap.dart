import 'dart:math' as math;

import 'geometry.dart';

/// Rounds [value] to the nearest multiple of [grid].
double snapToGrid(double value, double grid) {
  if (!(grid > 0) || !grid.isFinite) {
    throw ArgumentError.value(grid, 'grid', 'must be > 0');
  }
  return (value / grid).roundToDouble() * grid;
}

/// Why a guide is shown.
enum GuideKind {
  /// Edges or centers line up.
  alignment,

  /// Gaps between neighbors are equal.
  spacing,
}

/// A line to draw while dragging.
final class SnapGuide {
  /// Creates a guide.
  const SnapGuide({
    required this.kind,
    required this.vertical,
    required this.position,
    required this.start,
    required this.end,
  });

  /// Reason for the guide.
  final GuideKind kind;

  /// True for a line of constant x.
  final bool vertical;

  /// The x of a vertical line, or the y of a horizontal one.
  final double position;

  /// Where the line begins along the other axis.
  final double start;

  /// Where the line ends along the other axis.
  final double end;
}

/// Result of [snapBox].
final class SnapResult {
  /// Creates a result.
  SnapResult(this.box, Iterable<SnapGuide> guides)
      : guides = List.unmodifiable(guides);

  /// The adjusted rectangle.
  final Box box;

  /// Guides that hold for [box].
  final List<SnapGuide> guides;
}

/// Snaps a dragged [box] to the edges, centers and gaps of [others] that are
/// within [threshold]. An axis without a match snaps to [grid], if given.
SnapResult snapBox(Box box, List<Box> others,
    {double threshold = 6, double? grid}) {
  final x = _snapAxis(box, others, threshold, grid);
  // The y axis is the x axis of the mirrored picture.
  final y = _snapAxis(
      _flip(box), [for (final o in others) _flip(o)], threshold, grid);
  final snapped = box.translate(x.delta, y.delta);
  return SnapResult(snapped, [
    ...x.guides(snapped, true),
    ...y.guides(_flip(snapped), false),
  ]);
}

Box _flip(Box b) => Box(b.top, b.left, b.height, b.width);

typedef _Axis = ({
  double delta,
  List<SnapGuide> Function(Box snapped, bool vertical) guides,
});

List<double> _keys(Box b) => [b.left, b.center.x, b.right];

_Axis _snapAxis(Box box, List<Box> others, double threshold, double? grid) {
  double? align;
  for (final o in others) {
    for (final target in _keys(o)) {
      for (final own in _keys(box)) {
        final d = target - own;
        if (d.abs() <= threshold && (align == null || d.abs() < align.abs())) {
          align = d;
        }
      }
    }
  }

  // Only neighbors in the same row count for equal spacing.
  final row = [
    for (final o in others)
      if (o.top <= box.bottom && box.top <= o.bottom) o,
  ]..sort((a, b) => a.left.compareTo(b.left));
  double? space;
  var spans = <(double, double)>[];
  for (var i = 1; i < row.length; i++) {
    final a = row[i - 1], b = row[i];
    final gap = b.left - a.right;
    if (gap <= 0) continue;
    final half = (gap - box.width) / 2;
    for (final (left, found) in [
      (b.right + gap, [(a.right, b.left), (b.right, b.right + gap)]),
      (a.left - gap - box.width, [(a.left - gap, a.left), (a.right, b.left)]),
      if (half > 0)
        (a.right + half, [(a.right, a.right + half), (b.left - half, b.left)]),
    ]) {
      final d = left - box.left;
      if (d.abs() <= threshold && (space == null || d.abs() < space.abs())) {
        space = d;
        spans = found;
      }
    }
  }

  if (space != null && (align == null || space.abs() < align.abs())) {
    return (
      delta: space,
      guides: (snapped, vertical) => [
            // A spacing guide runs across the gap it measures.
            for (final (from, to) in spans)
              SnapGuide(
                kind: GuideKind.spacing,
                vertical: !vertical,
                position: snapped.center.y,
                start: from,
                end: to,
              ),
          ],
    );
  }
  if (align != null) {
    return (
      delta: align,
      guides: (snapped, vertical) {
        final lines = <double, (double, double)>{};
        for (final o in others) {
          for (final target in _keys(o)) {
            if (_keys(snapped).any((own) => (own - target).abs() < 1e-6)) {
              final old = lines[target] ?? (snapped.top, snapped.bottom);
              lines[target] =
                  (math.min(old.$1, o.top), math.max(old.$2, o.bottom));
            }
          }
        }
        return [
          for (final MapEntry(key: position, value: (start, end))
              in lines.entries)
            SnapGuide(
              kind: GuideKind.alignment,
              vertical: vertical,
              position: position,
              start: start,
              end: end,
            ),
        ];
      },
    );
  }
  final delta = grid == null ? 0.0 : snapToGrid(box.left, grid) - box.left;
  return (delta: delta, guides: (snapped, vertical) => const []);
}

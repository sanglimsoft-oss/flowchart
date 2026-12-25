import 'dart:math' as math;

/// An immutable point or vector in diagram units; the y axis points down.
final class Vec {
  /// Creates a point at ([x], [y]).
  const Vec(this.x, this.y);

  /// Horizontal coordinate.
  final double x;

  /// Vertical coordinate.
  final double y;

  /// Component-wise sum.
  Vec operator +(Vec o) => Vec(x + o.x, y + o.y);

  /// Component-wise difference.
  Vec operator -(Vec o) => Vec(x - o.x, y - o.y);

  /// Scaling by [k].
  Vec operator *(double k) => Vec(x * k, y * k);

  /// Euclidean distance to [o].
  double distanceTo(Vec o) {
    final dx = x - o.x, dy = y - o.y;
    return math.sqrt(dx * dx + dy * dy);
  }

  @override
  bool operator ==(Object other) =>
      other is Vec && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => 'Vec($x, $y)';
}

/// An immutable axis-aligned rectangle.
final class Box {
  /// Creates a rectangle from its top-left corner and size.
  const Box(this.left, this.top, this.width, this.height);

  /// Creates the rectangle spanned by two opposite corners in any order.
  factory Box.fromPoints(Vec a, Vec b) => Box(math.min(a.x, b.x),
      math.min(a.y, b.y), (a.x - b.x).abs(), (a.y - b.y).abs());

  /// Left edge.
  final double left;

  /// Top edge.
  final double top;

  /// Width.
  final double width;

  /// Height.
  final double height;

  /// Right edge.
  double get right => left + width;

  /// Bottom edge.
  double get bottom => top + height;

  /// Center point.
  Vec get center => Vec(left + width / 2, top + height / 2);

  /// Moves the rectangle by ([dx], [dy]).
  Box translate(double dx, double dy) =>
      Box(left + dx, top + dy, width, height);

  /// Whether [p] lies inside or on the border.
  bool contains(Vec p) =>
      p.x >= left && p.x <= right && p.y >= top && p.y <= bottom;

  /// Whether [other] lies completely inside this rectangle.
  bool containsBox(Box other) =>
      other.left >= left &&
      other.right <= right &&
      other.top >= top &&
      other.bottom <= bottom;

  /// Whether the two rectangles share any point.
  bool overlaps(Box other) =>
      left <= other.right &&
      other.left <= right &&
      top <= other.bottom &&
      other.top <= bottom;

  /// The smallest rectangle covering this one and [other].
  Box union(Box other) {
    final l = math.min(left, other.left), t = math.min(top, other.top);
    return Box(l, t, math.max(right, other.right) - l,
        math.max(bottom, other.bottom) - t);
  }

  @override
  bool operator ==(Object other) =>
      other is Box &&
      other.left == left &&
      other.top == top &&
      other.width == width &&
      other.height == height;

  @override
  int get hashCode => Object.hash(left, top, width, height);

  @override
  String toString() => 'Box($left, $top, $width, $height)';
}

/// Distance from [p] to the segment from [a] to [b].
double distanceToSegment(Vec p, Vec a, Vec b) {
  final d = b - a;
  final len2 = d.x * d.x + d.y * d.y;
  if (len2 == 0) return p.distanceTo(a);
  final t = (((p.x - a.x) * d.x + (p.y - a.y) * d.y) / len2).clamp(0.0, 1.0);
  return p.distanceTo(a + d * t);
}

/// The point at [fraction] (0 to 1) of the arc length of a polyline.
Vec pointAlong(List<Vec> points, double fraction) {
  if (points.isEmpty) throw ArgumentError('points must not be empty');
  var total = 0.0;
  for (var i = 1; i < points.length; i++) {
    total += points[i - 1].distanceTo(points[i]);
  }
  var rest = total * fraction.clamp(0.0, 1.0);
  for (var i = 1; i < points.length; i++) {
    final length = points[i - 1].distanceTo(points[i]);
    if (rest <= length && length > 0) {
      return points[i - 1] + (points[i] - points[i - 1]) * (rest / length);
    }
    rest -= length;
  }
  return points.last;
}

import 'dart:convert';

import 'geometry.dart';

/// Outline of a node.
enum NodeShape {
  /// Start or end of a flow (rounded ends).
  terminator,

  /// A processing step (rectangle).
  process,

  /// A decision (diamond).
  decision,

  /// Input or output (parallelogram).
  io,

  /// A free-standing comment (rectangle with a folded corner).
  note,
}

/// Connection point on a node: the middle of one side.
enum Anchor {
  /// Middle of the top side.
  top,

  /// Middle of the right side.
  right,

  /// Middle of the bottom side.
  bottom,

  /// Middle of the left side.
  left,
}

/// How an edge is drawn.
enum EdgeStyle {
  /// A single straight segment.
  straight,

  /// Horizontal and vertical segments only.
  orthogonal,
}

/// Where an edge has arrow heads.
enum ArrowHeads {
  /// No arrow heads.
  none,

  /// At the source.
  start,

  /// At the target.
  end,

  /// At both ends.
  both,
}

/// A shape with text. Colors are 32-bit ARGB integers.
final class Node {
  /// Creates a node; throws [ArgumentError] on an empty id or a bad size.
  Node({
    required this.id,
    required this.shape,
    required this.bounds,
    this.text = '',
    this.fillColor = 0xFFFFFFFF,
    this.strokeColor = 0xFF333333,
    this.textColor = 0xFF111111,
  }) {
    if (id.isEmpty) throw ArgumentError('id must not be empty');
    final values = [bounds.left, bounds.top, bounds.width, bounds.height];
    if (values.any((v) => !v.isFinite) ||
        bounds.width <= 0 ||
        bounds.height <= 0) {
      throw ArgumentError.value(bounds, 'bounds', 'must be finite, size > 0');
    }
  }

  /// Reads a node written by [toJson].
  factory Node.fromJson(Object? json) {
    final m = _map(json, 'node');
    return _guard(() => Node(
          id: _string(m, 'id'),
          shape: _enum(m, 'shape', NodeShape.values),
          bounds: Box(_number(m, 'x'), _number(m, 'y'), _number(m, 'width'),
              _number(m, 'height')),
          text: _string(m, 'text', ''),
          fillColor: _color(m, 'fillColor', 0xFFFFFFFF),
          strokeColor: _color(m, 'strokeColor', 0xFF333333),
          textColor: _color(m, 'textColor', 0xFF111111),
        ));
  }

  /// Identifier, unique among all nodes and edges of a diagram.
  final String id;

  /// Outline.
  final NodeShape shape;

  /// Position and size.
  final Box bounds;

  /// Label; may contain line breaks.
  final String text;

  /// Background color.
  final int fillColor;

  /// Outline color.
  final int strokeColor;

  /// Text color.
  final int textColor;

  /// A copy with some fields replaced.
  Node copyWith({
    String? id,
    NodeShape? shape,
    Box? bounds,
    String? text,
    int? fillColor,
    int? strokeColor,
    int? textColor,
  }) =>
      Node(
        id: id ?? this.id,
        shape: shape ?? this.shape,
        bounds: bounds ?? this.bounds,
        text: text ?? this.text,
        fillColor: fillColor ?? this.fillColor,
        strokeColor: strokeColor ?? this.strokeColor,
        textColor: textColor ?? this.textColor,
      );

  /// JSON form.
  Map<String, Object?> toJson() => {
        'id': id,
        'shape': shape.name,
        'x': bounds.left,
        'y': bounds.top,
        'width': bounds.width,
        'height': bounds.height,
        'text': text,
        'fillColor': fillColor,
        'strokeColor': strokeColor,
        'textColor': textColor,
      };

  List<Object?> get _fields =>
      [id, shape, bounds, text, fillColor, strokeColor, textColor];

  @override
  bool operator ==(Object other) =>
      other is Node && listEquals(other._fields, _fields);

  @override
  int get hashCode => Object.hashAll(_fields);
}

/// A connection between two different nodes.
final class Edge {
  /// Creates an edge; a null anchor means "choose automatically".
  Edge({
    required this.id,
    required this.from,
    required this.to,
    this.fromAnchor,
    this.toAnchor,
    this.style = EdgeStyle.orthogonal,
    this.arrows = ArrowHeads.end,
    this.label = '',
    this.color = 0xFF333333,
  }) {
    if (id.isEmpty) throw ArgumentError('id must not be empty');
    if (from == to) throw ArgumentError('an edge needs two different nodes');
  }

  /// Reads an edge written by [toJson].
  factory Edge.fromJson(Object? json) {
    final m = _map(json, 'edge');
    return _guard(() => Edge(
          id: _string(m, 'id'),
          from: _string(m, 'from'),
          to: _string(m, 'to'),
          fromAnchor: m['fromAnchor'] == null
              ? null
              : _enum(m, 'fromAnchor', Anchor.values),
          toAnchor: m['toAnchor'] == null
              ? null
              : _enum(m, 'toAnchor', Anchor.values),
          style: _enum(m, 'style', EdgeStyle.values, EdgeStyle.orthogonal),
          arrows: _enum(m, 'arrows', ArrowHeads.values, ArrowHeads.end),
          label: _string(m, 'label', ''),
          color: _color(m, 'color', 0xFF333333),
        ));
  }

  /// Identifier, unique among all nodes and edges of a diagram.
  final String id;

  /// Id of the source node.
  final String from;

  /// Id of the target node.
  final String to;

  /// Fixed connection point at the source, or null.
  final Anchor? fromAnchor;

  /// Fixed connection point at the target, or null.
  final Anchor? toAnchor;

  /// Line style.
  final EdgeStyle style;

  /// Arrow heads.
  final ArrowHeads arrows;

  /// Text shown at the middle of the line.
  final String label;

  /// Line color.
  final int color;

  /// A copy with some fields replaced. Anchors are set through the
  /// functions so that they can be reset to null.
  Edge copyWith({
    String? id,
    String? from,
    String? to,
    Anchor? Function()? fromAnchor,
    Anchor? Function()? toAnchor,
    EdgeStyle? style,
    ArrowHeads? arrows,
    String? label,
    int? color,
  }) =>
      Edge(
        id: id ?? this.id,
        from: from ?? this.from,
        to: to ?? this.to,
        fromAnchor: fromAnchor == null ? this.fromAnchor : fromAnchor(),
        toAnchor: toAnchor == null ? this.toAnchor : toAnchor(),
        style: style ?? this.style,
        arrows: arrows ?? this.arrows,
        label: label ?? this.label,
        color: color ?? this.color,
      );

  /// JSON form.
  Map<String, Object?> toJson() => {
        'id': id,
        'from': from,
        'to': to,
        if (fromAnchor != null) 'fromAnchor': fromAnchor!.name,
        if (toAnchor != null) 'toAnchor': toAnchor!.name,
        'style': style.name,
        'arrows': arrows.name,
        'label': label,
        'color': color,
      };

  List<Object?> get _fields =>
      [id, from, to, fromAnchor, toAnchor, style, arrows, label, color];

  @override
  bool operator ==(Object other) =>
      other is Edge && listEquals(other._fields, _fields);

  @override
  int get hashCode => Object.hashAll(_fields);
}

/// A whole diagram. Later list entries are drawn in front of earlier ones.
final class Diagram {
  /// Creates a diagram; throws [ArgumentError] on duplicate ids or edges
  /// that point to missing nodes.
  Diagram({Iterable<Node> nodes = const [], Iterable<Edge> edges = const []})
      : nodes = List.unmodifiable(nodes),
        edges = List.unmodifiable(edges) {
    final nodeIds = <String>{};
    for (final n in this.nodes) {
      if (!nodeIds.add(n.id)) throw ArgumentError('duplicate id: ${n.id}');
    }
    final edgeIds = <String>{};
    for (final e in this.edges) {
      if (nodeIds.contains(e.id) || !edgeIds.add(e.id)) {
        throw ArgumentError('duplicate id: ${e.id}');
      }
      if (!nodeIds.contains(e.from) || !nodeIds.contains(e.to)) {
        throw ArgumentError('edge ${e.id} points to a missing node');
      }
    }
  }

  /// Reads a diagram written by [toJson]; unknown fields are ignored.
  factory Diagram.fromJson(Object? json) {
    final m = _map(json, 'diagram');
    if (m['version'] != 1) {
      throw FormatException('unsupported version: ${m['version']}');
    }
    final nodes = [for (final n in _list(m, 'nodes')) Node.fromJson(n)];
    final edges = [for (final e in _list(m, 'edges')) Edge.fromJson(e)];
    return _guard(() => Diagram(nodes: nodes, edges: edges));
  }

  /// Parses the text of a `diagram.json` file.
  factory Diagram.decode(String source) => Diagram.fromJson(jsonDecode(source));

  /// Conventional file name of a saved diagram.
  static const fileName = 'diagram.json';

  /// Nodes from back to front.
  final List<Node> nodes;

  /// Edges from back to front.
  final List<Edge> edges;

  /// The node with [id], or null.
  Node? node(String id) => _nodesById[id];

  /// Built on first use; routing looks up two nodes per edge.
  late final Map<String, Node> _nodesById = {for (final n in nodes) n.id: n};

  /// The edge with [id], or null.
  Edge? edge(String id) {
    for (final e in edges) {
      if (e.id == id) return e;
    }
    return null;
  }

  /// The first id of the form `prefix1`, `prefix2`, … that is unused.
  String nextId(String prefix) {
    final used = {for (final n in nodes) n.id, for (final e in edges) e.id};
    var i = 1;
    while (used.contains('$prefix$i')) {
      i++;
    }
    return '$prefix$i';
  }

  /// A copy with the node or edge lists replaced.
  Diagram copyWith({Iterable<Node>? nodes, Iterable<Edge>? edges}) =>
      Diagram(nodes: nodes ?? this.nodes, edges: edges ?? this.edges);

  /// JSON form with `version: 1`.
  Map<String, Object?> toJson() => {
        'version': 1,
        'nodes': [for (final n in nodes) n.toJson()],
        'edges': [for (final e in edges) e.toJson()],
      };

  /// The text of a `diagram.json` file.
  String encode() => jsonEncode(toJson());

  @override
  bool operator ==(Object other) =>
      other is Diagram &&
      listEquals(other.nodes, nodes) &&
      listEquals(other.edges, edges);

  @override
  int get hashCode => Object.hash(Object.hashAll(nodes), Object.hashAll(edges));
}

/// Element-wise list equality.
bool listEquals(List<Object?> a, List<Object?> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

T _guard<T>(T Function() build) {
  try {
    return build();
  } on ArgumentError catch (e) {
    throw FormatException('invalid data: ${e.message}');
  }
}

Map<String, Object?> _map(Object? v, String what) => v is Map<String, Object?>
    ? v
    : throw FormatException('$what must be an object');

List<Object?> _list(Map<String, Object?> m, String key) {
  final v = m[key];
  return v is List ? v : throw FormatException('$key must be a list');
}

String _string(Map<String, Object?> m, String key, [String? fallback]) {
  final v = m[key] ?? fallback;
  return v is String ? v : throw FormatException('$key must be a string');
}

double _number(Map<String, Object?> m, String key) {
  final v = m[key];
  // Far larger values overflow the routing arithmetic.
  return v is num && v.abs() <= 1e7
      ? v.toDouble()
      : throw FormatException('$key must be a number within ±10,000,000');
}

int _color(Map<String, Object?> m, String key, int fallback) {
  final v = m[key] ?? fallback;
  return v is int && v >= 0 && v <= 0xFFFFFFFF
      ? v
      : throw FormatException('$key must be an ARGB integer');
}

T _enum<T extends Enum>(Map<String, Object?> m, String key, List<T> values,
    [T? fallback]) {
  final v = m[key];
  if (v == null && fallback != null) return fallback;
  for (final e in values) {
    if (e.name == v) return e;
  }
  throw FormatException('unknown $key: $v');
}

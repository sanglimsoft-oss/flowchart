import 'dart:math' as math;

import 'package:flowchart_core/flowchart_core.dart';
import 'package:flutter/material.dart';

const double diagramFontSize = 14;
const double _lineHeight = 1.25;

/// Screen colour of the drawing surface; slightly dimmed in dark mode so that
/// the stored shape colours look the same as in the exported file.
Color paperColor(Brightness brightness) => brightness == Brightness.dark
    ? const Color(0xFFDDDFE3)
    : const Color(0xFFFCFCFD);

/// Text written on the empty paper.
const Color paperHint = Color(0xFF55595F);

Offset offsetOf(Vec v) => Offset(v.x, v.y);

Vec vecOf(Offset o) => Vec(o.dx, o.dy);

Rect rectOf(Box b) => Rect.fromLTWH(b.left, b.top, b.width, b.height);

// Routing is the costly part of drawing; a route only changes with its edge and
// the two shapes it joins, so panning and zooming reuse it.
final _routes = <(Edge, Node, Node), EdgeRoute>{};

EdgeRoute cachedRoute(Diagram diagram, Edge edge) {
  final key = (edge, diagram.node(edge.from)!, diagram.node(edge.to)!);
  if (_routes.length > 4000) _routes.clear();
  return _routes[key] ??= routeEdge(diagram, edge);
}

/// The edge closest to [p] within [tolerance], or null.
Edge? hitEdge(Diagram diagram, Vec p, double tolerance) {
  Edge? best;
  var distance = tolerance;
  for (final e in diagram.edges.reversed) {
    final points = cachedRoute(diagram, e).points;
    for (var i = 1; i < points.length; i++) {
      final d = distanceToSegment(p, points[i - 1], points[i]);
      if (d < distance) {
        best = e;
        distance = d;
      }
    }
  }
  return best;
}

final _texts = <(String, int, double, int), TextPainter>{};

TextPainter _layout(String text, int color, double width, int maxLines) {
  if (_texts.length > 1000) _texts.clear();
  return _texts[(text, color, width, maxLines)] ??= TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        color: Color(color),
        fontFamily: 'Roboto',
        fontSize: diagramFontSize,
        height: _lineHeight,
      ),
    ),
    textAlign: TextAlign.center,
    textDirection: TextDirection.ltr,
    maxLines: maxLines,
    ellipsis: '…',
  )..layout(maxWidth: width);
}

/// The area covered by the label of [edge].
Rect labelRect(Diagram diagram, Edge edge) {
  final painter = _layout(edge.label, edge.color, 160, 3);
  return Rect.fromCenter(
    center: offsetOf(cachedRoute(diagram, edge).labelPosition),
    width: painter.width + 8,
    height: painter.height + 2,
  );
}

Path _outline(Node node) {
  final b = node.bounds;
  if (node.shape == NodeShape.terminator) {
    return Path()..addRRect(
      RRect.fromRectAndRadius(
        rectOf(b),
        Radius.circular(math.min(b.width, b.height) / 2),
      ),
    );
  }
  return Path()
    ..addPolygon([for (final p in shapePolygon(node)) offsetOf(p)], true);
}

/// Width and line count available to the text of [node].
(double, int) _textArea(Node node) {
  final b = node.bounds;
  final slant = switch (node.shape) {
    NodeShape.decision => b.width * 0.3,
    NodeShape.io => ioSkew(b) * 2,
    _ => 8.0,
  };
  return (
    math.max(24, b.width - slant),
    math.max(1, (b.height / (diagramFontSize * _lineHeight)).floor()),
  );
}

String _wrap(String text, double width, int maxLines) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: const TextStyle(
        fontFamily: 'Roboto',
        fontSize: diagramFontSize,
        height: _lineHeight,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: width);
  final lines = <String>[];
  var start = 0;
  while (start < text.length && lines.length < maxLines) {
    var end = painter.getLineBoundary(TextPosition(offset: start)).end;
    if (end <= start) end = start + 1;
    lines.add(text.substring(start, end).trimRight());
    start = end;
    if (start < text.length && text[start] == '\n') start++;
  }
  painter.dispose();
  if (start < text.length) lines.last = '${lines.last}…';
  return lines.join('\n');
}

/// [diagram] with the line breaks seen on screen written into its texts, for
/// formats that do not wrap text themselves.
Diagram wrapTexts(Diagram diagram) => diagram.copyWith(
  nodes: [
    for (final n in diagram.nodes)
      n.copyWith(text: _wrap(n.text, _textArea(n).$1, _textArea(n).$2)),
  ],
  edges: [
    for (final e in diagram.edges) e.copyWith(label: _wrap(e.label, 160, 3)),
  ],
);

/// Draws [diagram] in diagram coordinates, both on screen and for export.
/// Items outside [visible] are skipped. [labelBackground] hides the line
/// behind a label.
void drawDiagram(
  Canvas canvas,
  Diagram diagram, {
  required Color labelBackground,
  Rect? visible,
}) {
  final line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5;
  final fill = Paint();

  for (final e in diagram.edges) {
    final points = cachedRoute(diagram, e).points;
    final path = Path()
      ..addPolygon([for (final p in points) offsetOf(p)], false);
    if (visible != null && !visible.overlaps(path.getBounds().inflate(12))) {
      continue;
    }
    canvas.drawPath(path, line..color = Color(e.color));
    void head(Vec tip, Vec back) {
      final length = tip.distanceTo(back);
      if (length == 0) return;
      final dir = (tip - back) * (1 / length);
      final size = math.min(10.0, length);
      final base = tip - dir * size;
      final side = Vec(-dir.y, dir.x) * (size / 2);
      canvas.drawPath(
        Path()..addPolygon([
          offsetOf(tip),
          offsetOf(base + side),
          offsetOf(base - side),
        ], true),
        fill..color = Color(e.color),
      );
    }

    if (e.arrows == ArrowHeads.end || e.arrows == ArrowHeads.both) {
      head(points.last, points[points.length - 2]);
    }
    if (e.arrows == ArrowHeads.start || e.arrows == ArrowHeads.both) {
      head(points.first, points[1]);
    }
  }

  for (final n in diagram.nodes) {
    final b = n.bounds;
    if (visible != null && !visible.overlaps(rectOf(b))) continue;
    final path = _outline(n);
    canvas.drawPath(path, fill..color = Color(n.fillColor));
    canvas.drawPath(path, line..color = Color(n.strokeColor));
    if (n.shape == NodeShape.note) {
      final f = noteFold(b);
      canvas.drawPath(
        Path()
          ..moveTo(b.right - f, b.top)
          ..lineTo(b.right - f, b.top + f)
          ..lineTo(b.right, b.top + f),
        line,
      );
    }
    if (n.text.isEmpty) continue;
    final (width, maxLines) = _textArea(n);
    final text = _layout(n.text, n.textColor, width, maxLines);
    text.paint(
      canvas,
      offsetOf(b.center) - Offset(text.width / 2, text.height / 2),
    );
  }

  for (final e in diagram.edges) {
    if (e.label.isEmpty) continue;
    final rect = labelRect(diagram, e);
    if (visible != null && !visible.overlaps(rect)) continue;
    canvas.drawRect(rect, fill..color = labelBackground);
    final text = _layout(e.label, e.color, 160, 3);
    text.paint(canvas, rect.center - Offset(text.width / 2, text.height / 2));
  }
}

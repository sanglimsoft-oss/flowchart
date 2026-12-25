import 'dart:math' as math;

import 'geometry.dart';
import 'model.dart';
import 'routing.dart';
import 'shape.dart';
import 'viewport.dart';

/// Escapes text for XML and drops characters XML does not allow.
String escapeXml(String text) {
  final out = StringBuffer();
  for (final rune in text.runes) {
    final allowed = rune == 9 ||
        rune == 10 ||
        rune == 13 ||
        (rune >= 0x20 && rune <= 0xD7FF) ||
        (rune >= 0xE000 && rune <= 0xFFFD) ||
        rune >= 0x10000;
    if (!allowed) continue;
    out.write(switch (rune) {
      0x26 => '&amp;',
      0x3C => '&lt;',
      0x3E => '&gt;',
      0x22 => '&quot;',
      0x27 => '&apos;',
      _ => String.fromCharCode(rune),
    });
  }
  return out.toString();
}

String _n(double v) {
  final s = v.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
  return s == '-0' ? '0' : s;
}

String _paint(String name, int argb) {
  final rgb = (argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0');
  final alpha = argb >>> 24;
  return '$name="#$rgb"'
      '${alpha == 255 ? '' : ' $name-opacity="${_n(alpha / 255)}"'}';
}

String _points(List<Vec> points) =>
    points.map((p) => '${_n(p.x)},${_n(p.y)}').join(' ');

/// Renders [diagram] as a standalone SVG document. Text is centered and only
/// wraps at explicit line breaks.
String toSvg(Diagram diagram,
    {double padding = 20,
    double fontSize = 14,
    String fontFamily = 'sans-serif',
    int? backgroundColor}) {
  final content = contentBounds(diagram) ?? const Box(0, 0, 0, 0);
  final view = Box(content.left - padding, content.top - padding,
      content.width + 2 * padding, content.height + 2 * padding);
  final out = StringBuffer()
    ..writeln('<svg xmlns="http://www.w3.org/2000/svg" '
        'width="${_n(view.width)}" height="${_n(view.height)}" '
        'viewBox="${_n(view.left)} ${_n(view.top)} '
        '${_n(view.width)} ${_n(view.height)}" '
        'font-family="${escapeXml(fontFamily)}" font-size="${_n(fontSize)}">');
  if (backgroundColor != null) {
    out.writeln('<rect x="${_n(view.left)}" y="${_n(view.top)}" '
        'width="${_n(view.width)}" height="${_n(view.height)}" '
        '${_paint('fill', backgroundColor)}/>');
  }

  void text(String value, Vec center, int color, [String extra = '']) {
    if (value.isEmpty) return;
    final lines = value.split('\n');
    final lineHeight = fontSize * 1.25;
    out.write('<text text-anchor="middle" dominant-baseline="central" '
        '${_paint('fill', color)}$extra>');
    for (var i = 0; i < lines.length; i++) {
      final y = center.y + (i - (lines.length - 1) / 2) * lineHeight;
      out.write('<tspan x="${_n(center.x)}" y="${_n(y)}">'
          '${escapeXml(lines[i])}</tspan>');
    }
    out.writeln('</text>');
  }

  for (final e in diagram.edges) {
    final route = routeEdge(diagram, e);
    final p = route.points;
    out.writeln('<polyline points="${_points(p)}" fill="none" '
        '${_paint('stroke', e.color)} stroke-width="1.5"/>');
    void head(Vec tip, Vec back) {
      final length = tip.distanceTo(back);
      if (length == 0) return;
      final dir = (tip - back) * (1 / length);
      final size = math.min(10.0, length);
      final base = tip - dir * size;
      final side = Vec(-dir.y, dir.x) * (size / 2);
      out.writeln(
          '<polygon points="${_points([tip, base + side, base - side])}"'
          ' ${_paint('fill', e.color)}/>');
    }

    if (e.arrows == ArrowHeads.end || e.arrows == ArrowHeads.both) {
      head(p.last, p[p.length - 2]);
    }
    if (e.arrows == ArrowHeads.start || e.arrows == ArrowHeads.both) {
      head(p.first, p[1]);
    }
  }

  for (final n in diagram.nodes) {
    final b = n.bounds;
    final style = '${_paint('fill', n.fillColor)} '
        '${_paint('stroke', n.strokeColor)} stroke-width="1.5"';
    if (n.shape == NodeShape.terminator) {
      out.writeln('<rect x="${_n(b.left)}" y="${_n(b.top)}" '
          'width="${_n(b.width)}" height="${_n(b.height)}" '
          'rx="${_n(math.min(b.width, b.height) / 2)}" $style/>');
    } else {
      out.writeln('<polygon points="${_points(shapePolygon(n))}" $style/>');
    }
    if (n.shape == NodeShape.note) {
      final f = noteFold(b);
      out.writeln('<polyline points="${_points([
            Vec(b.right - f, b.top),
            Vec(b.right - f, b.top + f),
            Vec(b.right, b.top + f),
          ])}" fill="none" ${_paint('stroke', n.strokeColor)}/>');
    }
    text(n.text, b.center, n.textColor);
  }

  // Labels go last so that no shape hides them.
  for (final e in diagram.edges) {
    final at = routeEdge(diagram, e).labelPosition;
    // A white copy underneath keeps the line from striking through the label.
    text(e.label, at, 0xFFFFFFFF, ' stroke="#ffffff" stroke-width="6"');
    text(e.label, at, e.color);
  }
  out.writeln('</svg>');
  return out.toString();
}

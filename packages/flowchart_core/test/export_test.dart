import 'package:flowchart_core/flowchart_core.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  test('bounds and fit', () {
    expect(contentBounds(Diagram()), isNull);
    final d = Diagram(nodes: [node('a'), node('b', 300, 150)]);
    expect(contentBounds(d), const Box(0, 0, 400, 200));
    final t = fitToView(const Box(0, 0, 400, 200), 248, 248);
    expect(t.scale, 0.5);
    expect(t.toView(const Vec(200, 100)), const Vec(124, 124));
    expect(t.toDiagram(const Vec(124, 124)), const Vec(200, 100));
    expect(fitToView(const Box(0, 0, 1, 1), 100, 100).scale, 2);
    expect(() => fitToView(const Box(0, 0, 1, 1), 0, 1), throwsArgumentError);
  });

  test('SVG escapes text and keeps the size', () {
    final d = Diagram(nodes: [
      node('a').copyWith(text: '<b> & "x"\u0001\nsecond', fillColor: 0x80FF0000)
    ]);
    final svg = toSvg(d, fontFamily: 'a"b');
    expect(svg, contains('viewBox="-20 -20 140 90"'));
    expect(svg, contains('&lt;b&gt; &amp; &quot;x&quot;</tspan>'));
    expect(svg, contains('second'));
    expect(svg, contains('font-family="a&quot;b"'));
    expect(svg, contains('fill="#ff0000" fill-opacity="0.5"'));
    expect(svg, isNot(contains('\u0001')));
    expect(toSvg(Diagram()), contains('</svg>'));
  });

  test('examples are valid, round-trip and do not overlap', () {
    final examples = exampleDiagrams();
    expect(examples.length, 3);
    for (final d in examples.values) {
      expect(Diagram.decode(d.encode()), d);
      for (final a in d.nodes) {
        for (final b in d.nodes) {
          if (a != b) expect(a.bounds.overlaps(b.bounds), isFalse);
        }
      }
      expect(toSvg(d), contains('<polygon'));
    }
  });
}

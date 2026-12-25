import 'package:flowchart_core/flowchart_core.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  final d = Diagram(
      nodes: [node('a'), node('b', 200)],
      edges: [edge('e', 'a', 'b').copyWith(fromAnchor: () => Anchor.right)]);

  test('JSON round trip keeps everything', () {
    expect(Diagram.decode(d.encode()), d);
    expect(d.toJson()['version'], 1);
    expect(Diagram.fileName, 'diagram.json');
  });

  test('unknown fields are ignored and optional ones default', () {
    final read = Diagram.decode('{"version":1,"extra":true,"edges":[],'
        '"nodes":[{"id":"a","shape":"io","x":1,"y":2,"width":3,"height":4,'
        '"future":0}]}');
    expect(read.nodes.single.bounds, const Box(1, 2, 3, 4));
    expect(read.nodes.single.fillColor, 0xFFFFFFFF);
  });

  test('broken input throws FormatException', () {
    const a = '{"id":"a","shape":"io","x":0,"y":0,"width":1,"height":1}';
    for (final source in [
      'not json',
      '[]',
      '{"version":2,"nodes":[],"edges":[]}',
      '{"version":1,"nodes":{},"edges":[]}',
      '{"version":1,"nodes":[$a,$a],"edges":[]}',
      '{"version":1,"nodes":[${a.replaceFirst('"io"', '"star"')}],"edges":[]}',
      '{"version":1,"nodes":[${a.replaceFirst('"width":1', '"width":0')}],'
          '"edges":[]}',
      '{"version":1,"nodes":[$a],"edges":[{"id":"e","from":"a","to":"z"}]}',
      '{"version":1,"nodes":[$a],"edges":[{"id":"e","from":"a","to":"a"}]}',
    ]) {
      expect(() => Diagram.decode(source), throwsFormatException,
          reason: source);
    }
  });

  test('invalid construction and nextId', () {
    expect(() => node(''), throwsArgumentError);
    expect(() => node('a', double.nan), throwsArgumentError);
    expect(() => Diagram(nodes: [node('a'), node('a')]), throwsArgumentError);
    expect(d.nextId('n'), 'n1');
    expect(Diagram(nodes: [node('n1'), node('n2')]).nextId('n'), 'n3');
  });
}

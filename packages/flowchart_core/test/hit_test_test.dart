import 'package:flowchart_core/flowchart_core.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  final d = Diagram(nodes: [
    node('a'),
    node('b', 50, 0, NodeShape.decision),
    node('c', 300),
  ], edges: [
    edge('e', 'a', 'c', EdgeStyle.straight)
  ]);

  test('front-most node wins, outline matters', () {
    expect(nodeAt(d, const Vec(90, 25))!.id, 'b');
    // Inside the box of b but outside its diamond.
    expect(nodeAt(d, const Vec(55, 2))!.id, 'a');
    expect(nodeAt(d, const Vec(500, 500)), isNull);
  });

  test('rectangle selection', () {
    List<String> ids(Box area, bool partial) => [
          for (final n in nodesInRect(d, area, partial: partial)) n.id,
        ];
    expect(ids(const Box(-1, -1, 120, 60), false), ['a']);
    expect(ids(const Box(-1, -1, 120, 60), true), ['a', 'b']);
  });

  test('distance to lines', () {
    expect(
        distanceToSegment(const Vec(5, 3), const Vec(0, 0), const Vec(10, 0)),
        3);
    expect(
        distanceToSegment(const Vec(13, 4), const Vec(0, 0), const Vec(10, 0)),
        5);
    expect(edgeAt(d, const Vec(200, 30))!.id, 'e');
    expect(edgeAt(d, const Vec(200, 32)), isNull);
  });
}

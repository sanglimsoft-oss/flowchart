import 'package:flowchart_core/flowchart_core.dart';
import 'package:test/test.dart';

void main() {
  Node node(String id, double left, double top) => Node(
        id: id,
        shape: NodeShape.values.first,
        bounds: Box(left, top, 100, 50),
      );
  final diagram = Diagram(
    nodes: [node('a', 0, 0), node('b', 130, 40), node('c', 500, 90)],
  );

  List<double> lefts(Diagram d) => [for (final n in d.nodes) n.bounds.left];

  test('aligns left edges as one undo step', () {
    final editor = DiagramEditor(diagram)
      ..execute(const ArrangeNodes({'a', 'b', 'c'}, Arrangement.left));
    expect(lefts(editor.diagram), [0, 0, 0]);
    editor.undo();
    expect(lefts(editor.diagram), [0, 130, 500]);
  });

  test('spaces shapes evenly between the outer two', () {
    final out =
        const ArrangeNodes({'a', 'b', 'c'}, Arrangement.spaceX).apply(diagram);
    expect(lefts(out), [0, 250, 500]);
  });
}

import 'package:flowchart_core/flowchart_core.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  Diagram base() => Diagram(
      nodes: [node('a'), node('b', 200), node('c', 400)],
      edges: [edge('ab', 'a', 'b'), edge('bc', 'b', 'c')]);
  String order(Diagram d) => d.nodes.map((n) => n.id).join();

  test('delete removes attached edges and can be undone', () {
    final editor = DiagramEditor(base())..execute(const Delete({'b'}));
    expect(order(editor.diagram), 'ac');
    expect(editor.diagram.edges, isEmpty);
    editor.undo();
    expect(editor.diagram, base());
    editor.redo();
    expect(order(editor.diagram), 'ac');
  });

  test('move, resize, text', () {
    final editor = DiagramEditor(base())
      ..execute(const MoveNodes({'a'}, Vec(5, -5)))
      ..execute(const ResizeNode('b', Box(0, 0, 10, 20)))
      ..execute(const SetText('ab', 'yes'))
      ..execute(const SetText('a', 'go'));
    expect(editor.diagram.node('a')!.bounds, const Box(5, -5, 100, 50));
    expect(editor.diagram.node('b')!.bounds, const Box(0, 0, 10, 20));
    expect(editor.diagram.edge('ab')!.label, 'yes');
    expect(editor.diagram.node('a')!.text, 'go');
  });

  test('duplicate copies inner edges only', () {
    final d = const Duplicate({'a', 'b'}).apply(base());
    expect(d.nodes.length, 5);
    expect(d.node('n1')!.bounds, const Box(20, 20, 100, 50));
    expect(d.node('n2')!.bounds.left, 220);
    expect(d.edges.length, 3);
    expect((d.edges.last.from, d.edges.last.to), ('n1', 'n2'));
  });

  test('reorder', () {
    String after(Set<String> ids, Order o) =>
        order(Reorder(ids, o).apply(base()));
    expect(after({'a'}, Order.toFront), 'bca');
    expect(after({'c'}, Order.toBack), 'cab');
    expect(after({'a'}, Order.forward), 'bac');
    expect(after({'b', 'c'}, Order.backward), 'bca');
    expect(after({'c'}, Order.forward), 'abc');
  });

  test('a drag is a single step', () {
    final editor = DiagramEditor(base());
    for (var i = 0; i < 3; i++) {
      editor.execute(const MoveNodes({'a'}, Vec(10, 0)), mergeKey: 'drag');
    }
    editor.endMerge();
    editor.execute(const MoveNodes({'a'}, Vec(10, 0)), mergeKey: 'drag');
    expect(editor.diagram.node('a')!.bounds.left, 40);
    editor.undo();
    expect(editor.diagram.node('a')!.bounds.left, 30);
    editor.undo();
    expect(editor.diagram, base());
    expect(editor.canUndo, isFalse);
  });

  test('no-op changes, round-trip drags, limit and bad ids', () {
    final editor = DiagramEditor(base(), 2)
      ..execute(const MoveNodes({'a'}, Vec(0, 0)));
    expect(editor.canUndo, isFalse);
    editor
      ..execute(const MoveNodes({'a'}, Vec(10, 0)), mergeKey: 'd')
      ..execute(const MoveNodes({'a'}, Vec(-10, 0)), mergeKey: 'd');
    expect(editor.canUndo, isFalse);
    for (var i = 0; i < 3; i++) {
      editor.execute(const MoveNodes({'a'}, Vec(1, 0)));
    }
    editor
      ..undo()
      ..undo()
      ..undo();
    expect(editor.diagram.node('a')!.bounds.left, 1);
    expect(() => editor.execute(const Delete({'zz'})), throwsArgumentError);
    expect(() => editor.execute(AddNode(node('a'))), throwsArgumentError);
    expect(() => editor.execute(AddEdge(edge('x', 'a', 'q'))),
        throwsArgumentError);
    expect(() => DiagramEditor(null, 0), throwsArgumentError);
  });
}

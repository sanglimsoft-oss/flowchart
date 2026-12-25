# flowchart_core

Core logic of the SanglimSoft Flowchart Maker app, in pure Dart with no dependencies.

- Diagrams of start/end, process, decision, input/output and note nodes, joined by straight or right-angled edges
- Editing commands with undo and redo; a whole drag counts as one step
- Outline intersections, automatic connection points and label positions
- Point, rectangle and line hit testing, grid snapping and alignment or spacing guides
- Fit-to-view transforms, SVG export, three example diagrams and a versioned `diagram.json` format

```dart
import 'package:flowchart_core/flowchart_core.dart';

void main() {
  final editor = DiagramEditor(loginFlowExample())
    ..execute(const SetText('start', 'Launch'))
    ..execute(const MoveNodes({'start'}, Vec(10, 0)), mergeKey: 'drag')
    ..endMerge()
    ..undo();
  final json = editor.diagram.encode(); // the app writes diagram.json
  final svg = toSvg(Diagram.decode(json));
  print(svg);
}
```

## Limits

- An edge joins two different nodes; self-loops are not supported.
- Right-angled routing avoids only the two nodes an edge connects, not other nodes or lines. When those two overlap, a plain elbow is drawn.
- Text is not measured or wrapped. SVG output breaks lines only at `\n`, and content bounds ignore text that sticks out.
- Undo history lives in memory and is not saved.

## License

Apache-2.0. The SanglimSoft name, app names and icons are not included; see `NOTICE`.

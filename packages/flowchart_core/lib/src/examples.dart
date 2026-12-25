import 'geometry.dart';
import 'model.dart';

Node _node(String id, NodeShape shape, double cx, double y, String text) {
  final height = shape == NodeShape.decision ? 80.0 : 50.0;
  return Node(
      id: id, shape: shape, bounds: Box(cx - 80, y, 160, height), text: text);
}

Edge _edge(String from, String to,
        {String label = '', Anchor? out, Anchor? into}) =>
    Edge(
        id: '$from-$to',
        from: from,
        to: to,
        label: label,
        fromAnchor: out,
        toAnchor: into);

/// Example: signing in with a retry loop.
Diagram loginFlowExample() => Diagram(nodes: [
      _node('start', NodeShape.terminator, 200, 0, 'Open app'),
      _node('input', NodeShape.io, 200, 100, 'Enter email\nand password'),
      _node('check', NodeShape.decision, 200, 200, 'Match?'),
      _node('error', NodeShape.process, 440, 215, 'Show error'),
      _node('done', NodeShape.terminator, 200, 340, 'Signed in'),
    ], edges: [
      _edge('start', 'input'),
      _edge('input', 'check'),
      _edge('check', 'done', label: 'Yes', out: Anchor.bottom),
      _edge('check', 'error', label: 'No', out: Anchor.right),
      _edge('error', 'input', out: Anchor.top, into: Anchor.right),
    ]);

/// Example: handling a returned item.
Diagram returnHandlingExample() => Diagram(nodes: [
      _node('start', NodeShape.terminator, 200, 0, 'Return requested'),
      _node('inspect', NodeShape.process, 200, 100, 'Inspect item'),
      _node('ok', NodeShape.decision, 200, 200, 'Unused?'),
      _node('refund', NodeShape.process, 200, 340, 'Refund payment'),
      _node('reject', NodeShape.process, 440, 215, 'Send item back'),
      _node('end', NodeShape.terminator, 200, 440, 'Close case'),
      _node('note', NodeShape.note, 440, 100, 'Keep a photo\nof the item'),
    ], edges: [
      _edge('start', 'inspect'),
      _edge('inspect', 'ok'),
      _edge('ok', 'refund', label: 'Yes', out: Anchor.bottom),
      _edge('ok', 'reject', label: 'No', out: Anchor.right),
      _edge('refund', 'end'),
      _edge('reject', 'end', out: Anchor.bottom, into: Anchor.right),
    ]);

/// Example: getting ready in the morning.
Diagram morningRoutineExample() => Diagram(nodes: [
      _node('wake', NodeShape.terminator, 200, 0, 'Alarm rings'),
      _node('wash', NodeShape.process, 200, 100, 'Wash up'),
      _node('time', NodeShape.decision, 200, 200, 'Time to cook?'),
      _node('cook', NodeShape.process, 200, 340, 'Make breakfast'),
      _node('grab', NodeShape.process, 440, 215, 'Grab a banana'),
      _node('leave', NodeShape.terminator, 200, 440, 'Head out'),
    ], edges: [
      _edge('wake', 'wash'),
      _edge('wash', 'time'),
      _edge('time', 'cook', label: 'Yes', out: Anchor.bottom),
      _edge('time', 'grab', label: 'No', out: Anchor.right),
      _edge('cook', 'leave'),
      _edge('grab', 'leave', out: Anchor.bottom, into: Anchor.right),
    ]);

/// All built-in examples, keyed by a stable name.
Map<String, Diagram> exampleDiagrams() => {
      'login': loginFlowExample(),
      'return': returnHandlingExample(),
      'morning': morningRoutineExample(),
    };

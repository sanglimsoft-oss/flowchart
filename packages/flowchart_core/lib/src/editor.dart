import 'geometry.dart';
import 'model.dart';

/// A change to a diagram. Commands never modify their input.
sealed class EditCommand {
  /// Base constructor.
  const EditCommand();

  /// The diagram after the change; throws [ArgumentError] on unknown ids.
  Diagram apply(Diagram diagram);
}

void _requireIds(Diagram d, Iterable<String> ids) {
  for (final id in ids) {
    if (d.node(id) == null && d.edge(id) == null) {
      throw ArgumentError('unknown id: $id');
    }
  }
}

/// Adds a node in front of the others.
final class AddNode extends EditCommand {
  /// Creates the command.
  const AddNode(this.node);

  /// The new node.
  final Node node;

  @override
  Diagram apply(Diagram diagram) =>
      diagram.copyWith(nodes: [...diagram.nodes, node]);
}

/// Adds an edge between existing nodes.
final class AddEdge extends EditCommand {
  /// Creates the command.
  const AddEdge(this.edge);

  /// The new edge.
  final Edge edge;

  @override
  Diagram apply(Diagram diagram) =>
      diagram.copyWith(edges: [...diagram.edges, edge]);
}

/// Replaces the node with the same id (color, shape and so on).
final class UpdateNode extends EditCommand {
  /// Creates the command.
  const UpdateNode(this.node);

  /// The new version of the node.
  final Node node;

  @override
  Diagram apply(Diagram diagram) {
    if (diagram.node(node.id) == null) {
      throw ArgumentError('unknown node: ${node.id}');
    }
    return diagram.copyWith(
        nodes: [for (final n in diagram.nodes) n.id == node.id ? node : n]);
  }
}

/// Replaces the edge with the same id (style, anchors, ends and so on).
final class UpdateEdge extends EditCommand {
  /// Creates the command.
  const UpdateEdge(this.edge);

  /// The new version of the edge.
  final Edge edge;

  @override
  Diagram apply(Diagram diagram) {
    if (diagram.edge(edge.id) == null) {
      throw ArgumentError('unknown edge: ${edge.id}');
    }
    return diagram.copyWith(
        edges: [for (final e in diagram.edges) e.id == edge.id ? edge : e]);
  }
}

/// Moves nodes by an offset; attached edges follow.
final class MoveNodes extends EditCommand {
  /// Creates the command.
  const MoveNodes(this.ids, this.delta);

  /// Ids of the nodes to move.
  final Set<String> ids;

  /// Offset.
  final Vec delta;

  @override
  Diagram apply(Diagram diagram) {
    for (final id in ids) {
      if (diagram.node(id) == null) throw ArgumentError('unknown node: $id');
    }
    return diagram.copyWith(nodes: [
      for (final n in diagram.nodes)
        ids.contains(n.id)
            ? n.copyWith(bounds: n.bounds.translate(delta.x, delta.y))
            : n,
    ]);
  }
}

/// Gives a node new bounds.
final class ResizeNode extends EditCommand {
  /// Creates the command.
  const ResizeNode(this.id, this.bounds);

  /// Id of the node.
  final String id;

  /// New position and size.
  final Box bounds;

  @override
  Diagram apply(Diagram diagram) {
    final node = diagram.node(id);
    if (node == null) throw ArgumentError('unknown node: $id');
    return UpdateNode(node.copyWith(bounds: bounds)).apply(diagram);
  }
}

/// Changes the text of a node or the label of an edge.
final class SetText extends EditCommand {
  /// Creates the command.
  const SetText(this.id, this.text);

  /// Id of a node or edge.
  final String id;

  /// New text.
  final String text;

  @override
  Diagram apply(Diagram diagram) {
    _requireIds(diagram, [id]);
    return diagram.copyWith(
      nodes: [
        for (final n in diagram.nodes) n.id == id ? n.copyWith(text: text) : n,
      ],
      edges: [
        for (final e in diagram.edges) e.id == id ? e.copyWith(label: text) : e,
      ],
    );
  }
}

/// Copies nodes, together with the edges running between them.
final class Duplicate extends EditCommand {
  /// Creates the command.
  const Duplicate(this.ids, {this.offset = const Vec(20, 20)});

  /// Ids of the nodes to copy.
  final Set<String> ids;

  /// Where the copies go relative to the originals.
  final Vec offset;

  @override
  Diagram apply(Diagram diagram) {
    for (final id in ids) {
      if (diagram.node(id) == null) throw ArgumentError('unknown node: $id');
    }
    var result = diagram;
    final copies = <String, String>{};
    for (final n in diagram.nodes.where((n) => ids.contains(n.id))) {
      final id = copies[n.id] = result.nextId('n');
      result = AddNode(n.copyWith(
              id: id, bounds: n.bounds.translate(offset.x, offset.y)))
          .apply(result);
    }
    for (final e in diagram.edges) {
      final from = copies[e.from], to = copies[e.to];
      if (from == null || to == null) continue;
      result = AddEdge(e.copyWith(id: result.nextId('e'), from: from, to: to))
          .apply(result);
    }
    return result;
  }
}

/// Removes nodes and edges; edges of a removed node are removed too.
final class Delete extends EditCommand {
  /// Creates the command.
  const Delete(this.ids);

  /// Ids of nodes and edges.
  final Set<String> ids;

  @override
  Diagram apply(Diagram diagram) {
    _requireIds(diagram, ids);
    return Diagram(
      nodes: diagram.nodes.where((n) => !ids.contains(n.id)),
      edges: diagram.edges.where((e) =>
          !ids.contains(e.id) && !ids.contains(e.from) && !ids.contains(e.to)),
    );
  }
}

/// A change of drawing order.
enum Order {
  /// In front of everything.
  toFront,

  /// Behind everything.
  toBack,

  /// One step towards the front.
  forward,

  /// One step towards the back.
  backward,
}

/// Changes the drawing order, keeping the selected items' relative order.
final class Reorder extends EditCommand {
  /// Creates the command.
  const Reorder(this.ids, this.order);

  /// Ids of nodes and edges.
  final Set<String> ids;

  /// Direction.
  final Order order;

  @override
  Diagram apply(Diagram diagram) {
    _requireIds(diagram, ids);
    return Diagram(
      nodes: _sorted(diagram.nodes, (n) => ids.contains(n.id)),
      edges: _sorted(diagram.edges, (e) => ids.contains(e.id)),
    );
  }

  List<T> _sorted<T>(List<T> items, bool Function(T) selected) {
    final picked = items.where(selected).toList();
    final rest = items.where((i) => !selected(i)).toList();
    final list = [...items];
    switch (order) {
      case Order.toFront:
        return [...rest, ...picked];
      case Order.toBack:
        return [...picked, ...rest];
      case Order.forward:
        for (var i = list.length - 2; i >= 0; i--) {
          if (selected(list[i]) && !selected(list[i + 1])) _swap(list, i);
        }
      case Order.backward:
        for (var i = 0; i < list.length - 1; i++) {
          if (!selected(list[i]) && selected(list[i + 1])) _swap(list, i);
        }
    }
    return list;
  }

  void _swap<T>(List<T> list, int i) {
    final item = list[i];
    list[i] = list[i + 1];
    list[i + 1] = item;
  }
}

/// Holds the current diagram with undo and redo.
final class DiagramEditor {
  /// Starts editing [initial]; at most [limit] undo steps are kept.
  DiagramEditor([Diagram? initial, this.limit = 200])
      : _current = initial ?? Diagram() {
    if (limit < 1) throw ArgumentError.value(limit, 'limit', 'must be >= 1');
  }

  /// Maximum number of undo steps.
  final int limit;

  Diagram _current;
  final _undo = <Diagram>[];
  final _redo = <Diagram>[];
  String? _mergeKey;

  /// The current diagram.
  Diagram get diagram => _current;

  /// Whether [undo] would change anything.
  bool get canUndo => _undo.isNotEmpty;

  /// Whether [redo] would change anything.
  bool get canRedo => _redo.isNotEmpty;

  /// Applies [command]. Consecutive calls with the same non-null [mergeKey]
  /// (for example one drag gesture) become a single undo step.
  void execute(EditCommand command, {String? mergeKey}) {
    final next = command.apply(_current);
    if (next == _current) return;
    final merge = mergeKey != null && mergeKey == _mergeKey;
    if (!merge) {
      _undo.add(_current);
      if (_undo.length > limit) _undo.removeAt(0);
    }
    _current = next;
    _redo.clear();
    _mergeKey = mergeKey;
    // A drag that returns to its starting point leaves no step behind.
    if (merge && _undo.last == next) {
      _undo.removeLast();
      _mergeKey = null;
    }
  }

  /// Ends the current merge group, for example when a drag is released.
  void endMerge() => _mergeKey = null;

  /// Reverts the last step.
  void undo() {
    if (_undo.isEmpty) return;
    _redo.add(_current);
    _current = _undo.removeLast();
    _mergeKey = null;
  }

  /// Applies the last reverted step again.
  void redo() {
    if (_redo.isEmpty) return;
    _undo.add(_current);
    _current = _redo.removeLast();
    _mergeKey = null;
  }
}

/// How [ArrangeNodes] lines shapes up.
enum Arrangement {
  /// Left edges on the leftmost one.
  left,

  /// Centres on one vertical line.
  centerX,

  /// Right edges on the rightmost one.
  right,

  /// Top edges on the topmost one.
  top,

  /// Centres on one horizontal line.
  centerY,

  /// Bottom edges on the lowest one.
  bottom,

  /// Equal horizontal gaps between the outermost two.
  spaceX,

  /// Equal vertical gaps between the outermost two.
  spaceY,
}

/// Aligns or evenly spaces nodes.
final class ArrangeNodes extends EditCommand {
  /// Creates the command.
  const ArrangeNodes(this.ids, this.arrangement);

  /// Ids of the nodes to arrange.
  final Set<String> ids;

  /// What to do with them.
  final Arrangement arrangement;

  @override
  Diagram apply(Diagram diagram) {
    for (final id in ids) {
      if (diagram.node(id) == null) throw ArgumentError('unknown node: $id');
    }
    if (ids.length < 2) return diagram;
    final boxes = {for (final id in ids) id: diagram.node(id)!.bounds};
    final all = boxes.values.reduce((a, b) => a.union(b));
    final moves = <String, Vec>{};
    if (arrangement == Arrangement.spaceX ||
        arrangement == Arrangement.spaceY) {
      final x = arrangement == Arrangement.spaceX;
      double start(Box b) => x ? b.left : b.top;
      double size(Box b) => x ? b.width : b.height;
      final order = boxes.keys.toList()
        ..sort((a, b) => (start(boxes[a]!) + size(boxes[a]!) / 2)
            .compareTo(start(boxes[b]!) + size(boxes[b]!) / 2));
      if (order.length < 3) return diagram;
      final first = boxes[order.first]!, last = boxes[order.last]!;
      var space = start(last) - start(first) - size(first);
      for (final id in order.sublist(1, order.length - 1)) {
        space -= size(boxes[id]!);
      }
      final gap = space / (order.length - 1);
      var at = start(first) + size(first) + gap;
      for (final id in order.sublist(1, order.length - 1)) {
        final delta = at - start(boxes[id]!);
        moves[id] = x ? Vec(delta, 0) : Vec(0, delta);
        at += size(boxes[id]!) + gap;
      }
    } else {
      for (final MapEntry(key: id, value: b) in boxes.entries) {
        moves[id] = switch (arrangement) {
          Arrangement.left => Vec(all.left - b.left, 0),
          Arrangement.centerX =>
            Vec(all.left + all.width / 2 - b.left - b.width / 2, 0),
          Arrangement.right => Vec(all.right - b.right, 0),
          Arrangement.top => Vec(0, all.top - b.top),
          Arrangement.centerY =>
            Vec(0, all.top + all.height / 2 - b.top - b.height / 2),
          _ => Vec(0, all.bottom - b.bottom),
        };
      }
    }
    return diagram.copyWith(nodes: [
      for (final n in diagram.nodes)
        if (moves[n.id] case final move?)
          n.copyWith(bounds: n.bounds.translate(move.x, move.y))
        else
          n,
    ]);
  }
}

import 'dart:async';
import 'dart:math' as math;

import 'package:flowchart_core/flowchart_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/doc_store.dart';

const double gridSize = 10;
const double minNodeWidth = 40;
const double minNodeHeight = 30;

/// A connection being dragged from a shape.
class LinkDrag {
  const LinkDrag({
    required this.from,
    required this.fromAnchor,
    required this.pointer,
    this.target,
    this.toAnchor,
  });

  final String from;
  final Anchor fromAnchor;
  final Vec pointer;
  final String? target;
  final Anchor? toAnchor;
}

class EditorState {
  const EditorState({
    required this.diagram,
    required this.name,
    this.selection = const {},
    this.guides = const [],
    this.link,
    this.connectFrom,
    this.canUndo = false,
    this.canRedo = false,
    this.snap = true,
    this.saveFailed = false,
  });

  final Diagram diagram;
  final String name;
  final Set<String> selection;
  final List<SnapGuide> guides;
  final LinkDrag? link;

  /// Set while waiting for the user to tap the target of a new line.
  final String? connectFrom;
  final bool canUndo;
  final bool canRedo;
  final bool snap;
  final bool saveFailed;

  Node? get selectedNode =>
      selection.length == 1 ? diagram.node(selection.first) : null;

  Edge? get selectedEdge =>
      selection.length == 1 ? diagram.edge(selection.first) : null;
}

class EditorController extends Notifier<EditorState> {
  EditorController(this.doc);

  final Doc doc;

  late DiagramEditor _editor;
  late DocStore _store;
  late String _name;
  Set<String> _selection = {};
  List<SnapGuide> _guides = const [];
  LinkDrag? _link;
  String? _connectFrom;
  bool _snap = true;
  bool _saveFailed = false;
  bool _dirty = false;
  Timer? _timer;
  int _gesture = 0;
  Map<String, Box> _origins = {};

  @override
  EditorState build() {
    _store = ref.read(docStoreProvider);
    _editor = DiagramEditor(doc.diagram);
    _name = doc.name;
    ref.onDispose(() => unawaited(_write()));
    return _snapshot();
  }

  EditorState _snapshot() => EditorState(
    diagram: _editor.diagram,
    name: _name,
    selection: _selection,
    guides: _guides,
    link: _link,
    connectFrom: _connectFrom,
    canUndo: _editor.canUndo,
    canRedo: _editor.canRedo,
    snap: _snap,
    saveFailed: _saveFailed,
  );

  void _emit() => state = _snapshot();

  void _changed() {
    _dirty = true;
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 500), flush);
  }

  void _execute(EditCommand command, {String? mergeKey}) {
    final before = _editor.diagram;
    _editor.execute(command, mergeKey: mergeKey);
    if (!identical(before, _editor.diagram)) _changed();
  }

  void _prune() => _selection = {
    for (final id in _selection)
      if (_editor.diagram.node(id) != null || _editor.diagram.edge(id) != null)
        id,
  };

  Future<bool> _write() async {
    _timer?.cancel();
    if (!_dirty) return true;
    _dirty = false;
    try {
      await _store.save(doc.copyWith(name: _name, diagram: _editor.diagram));
      return true;
    } on Exception {
      _dirty = true;
      return false;
    }
  }

  /// Saves pending changes now.
  Future<void> flush() async {
    final ok = await _write();
    if (ref.mounted && ok == _saveFailed) {
      _saveFailed = !ok;
      _emit();
    }
  }

  void rename(String name) {
    _name = name;
    _changed();
    _emit();
  }

  void toggleSnap() {
    _snap = !_snap;
    _emit();
  }

  void select(Set<String> ids) {
    _selection = ids;
    _connectFrom = null;
    _emit();
  }

  void toggleSelected(String id) => select(
    _selection.contains(id)
        ? ({..._selection}..remove(id))
        : {..._selection, id},
  );

  /// Adds a shape centred on [center], stepping aside from existing shapes.
  void addNode(NodeShape shape, Vec center) {
    final d = _editor.diagram;
    final size = switch (shape) {
      NodeShape.decision => const Vec(140, 80),
      NodeShape.note => const Vec(140, 70),
      _ => const Vec(140, 50),
    };
    double round(double v) => _snap ? snapToGrid(v, gridSize) : v;
    var box = Box(
      round(center.x - size.x / 2),
      round(center.y - size.y / 2),
      size.x,
      size.y,
    );
    while (d.nodes.any(
      (n) =>
          (n.bounds.left - box.left).abs() < 10 &&
          (n.bounds.top - box.top).abs() < 10,
    )) {
      box = box.translate(20, 20);
    }
    final note = shape == NodeShape.note;
    final node = Node(
      id: d.nextId('n'),
      shape: shape,
      bounds: box,
      fillColor: note ? 0xFFFFF6D5 : 0xFFFFFFFF,
    );
    _execute(AddNode(node));
    select({node.id});
  }

  void setText(String id, String text) {
    _execute(SetText(id, text));
    _emit();
  }

  void updateNode(Node node) {
    _execute(UpdateNode(node));
    _emit();
  }

  void updateEdge(Edge edge) {
    _execute(UpdateEdge(edge));
    _emit();
  }

  void colorNodes(int fill, int stroke, int text) {
    final merge = 'color${++_gesture}';
    for (final id in _selection) {
      final node = _editor.diagram.node(id);
      if (node == null) continue;
      _execute(
        UpdateNode(
          node.copyWith(fillColor: fill, strokeColor: stroke, textColor: text),
        ),
        mergeKey: merge,
      );
    }
    _editor.endMerge();
    _emit();
  }

  void deleteSelection() {
    if (_selection.isEmpty) return;
    _execute(Delete(_selection));
    select({});
  }

  void duplicateSelection() {
    final ids = {
      for (final id in _selection)
        if (_editor.diagram.node(id) != null) id,
    };
    if (ids.isEmpty) return;
    final old = {for (final n in _editor.diagram.nodes) n.id};
    _execute(Duplicate(ids));
    select({
      for (final n in _editor.diagram.nodes)
        if (!old.contains(n.id)) n.id,
    });
  }

  /// Aligns or spaces the selected shapes as one undo step.
  void arrange(Arrangement arrangement) {
    final ids = {
      for (final id in _selection)
        if (_editor.diagram.node(id) != null) id,
    };
    if (ids.length < 2) return;
    _execute(ArrangeNodes(ids, arrangement));
    _emit();
  }

  void reorder(Order order) {
    if (_selection.isEmpty) return;
    _execute(Reorder(_selection, order));
    _emit();
  }

  void undo() {
    _editor.undo();
    _prune();
    _connectFrom = null;
    _changed();
    _emit();
  }

  void redo() {
    _editor.redo();
    _prune();
    _connectFrom = null;
    _changed();
    _emit();
  }

  void startConnect(String from) {
    _connectFrom = from;
    _emit();
  }

  /// Draws a line between two shapes and selects it.
  void connect(String from, String to, {Anchor? fromAnchor, Anchor? toAnchor}) {
    final d = _editor.diagram;
    if (from == to || d.node(from) == null || d.node(to) == null) return;
    final edge = Edge(
      id: d.nextId('e'),
      from: from,
      to: to,
      fromAnchor: fromAnchor,
      toAnchor: toAnchor,
    );
    _execute(AddEdge(edge));
    select({edge.id});
  }

  // Dragging shapes.

  void startDrag() {
    _gesture++;
    _origins = {
      for (final n in _editor.diagram.nodes)
        if (_selection.contains(n.id)) n.id: n.bounds,
    };
  }

  /// Moves the selection by [total] from where the drag began. [threshold] is
  /// the snapping distance in diagram units.
  void moveBy(Vec total, double threshold) {
    // Undo or delete with another finger can remove a shape mid-drag.
    if (_origins.isEmpty ||
        _origins.keys.any((id) => _editor.diagram.node(id) == null)) {
      return;
    }
    var target = _origins.values
        .reduce((a, b) => a.union(b))
        .translate(total.x, total.y);
    if (_snap) {
      final snapped = snapBox(
        target,
        [
          for (final n in _editor.diagram.nodes)
            if (!_origins.containsKey(n.id)) n.bounds,
        ],
        threshold: threshold,
        grid: gridSize,
      );
      target = snapped.box;
      _guides = snapped.guides;
    }
    final current = _origins.keys
        .map((id) => _editor.diagram.node(id)!.bounds)
        .reduce((a, b) => a.union(b));
    _execute(
      MoveNodes(
        _origins.keys.toSet(),
        Vec(target.left - current.left, target.top - current.top),
      ),
      mergeKey: 'drag$_gesture',
    );
    _emit();
  }

  /// Drags the corner [corner] (0 top-left, clockwise) of the selected shape.
  void resize(int corner, Vec pointer) {
    if (_origins.length != 1) return;
    final MapEntry(key: id, value: box) = _origins.entries.first;
    if (_editor.diagram.node(id) == null) return;
    final left = corner == 0 || corner == 3;
    final top = corner == 0 || corner == 1;
    var x = pointer.x, y = pointer.y;
    if (_snap) {
      x = snapToGrid(x, gridSize);
      y = snapToGrid(y, gridSize);
    }
    x = left
        ? math.min(x, box.right - minNodeWidth)
        : math.max(x, box.left + minNodeWidth);
    y = top
        ? math.min(y, box.bottom - minNodeHeight)
        : math.max(y, box.top + minNodeHeight);
    _execute(
      ResizeNode(
        id,
        Box.fromPoints(
          Vec(x, y),
          Vec(left ? box.right : box.left, top ? box.bottom : box.top),
        ),
      ),
      mergeKey: 'drag$_gesture',
    );
    _emit();
  }

  /// Follows the finger while a line is dragged; [reach] is the magnet range.
  void dragLink(String from, Anchor fromAnchor, Vec pointer, double reach) {
    Node? target;
    for (final n in _editor.diagram.nodes.reversed) {
      final b = n.bounds;
      final near = Box(
        b.left - reach,
        b.top - reach,
        b.width + 2 * reach,
        b.height + 2 * reach,
      ).contains(pointer);
      if (n.id == from || !near) continue;
      if (shapeContains(n, pointer)) {
        target = n;
        break;
      }
      target ??= n;
    }
    Anchor? anchor;
    if (target != null) {
      var best = reach;
      for (final a in Anchor.values) {
        final distance = anchorPoint(target, a).distanceTo(pointer);
        if (distance <= best) {
          anchor = a;
          best = distance;
        }
      }
    }
    _link = LinkDrag(
      from: from,
      fromAnchor: fromAnchor,
      pointer: pointer,
      target: target?.id,
      toAnchor: anchor,
    );
    _emit();
  }

  /// Ends the current drag; a dragged line is kept only when [commit] is set.
  void endDrag({bool commit = true}) {
    final link = _link;
    _link = null;
    _guides = const [];
    _origins = {};
    _editor.endMerge();
    if (commit && link?.target != null) {
      connect(
        link!.from,
        link.target!,
        fromAnchor: link.fromAnchor,
        toAnchor: link.toAnchor,
      );
    } else {
      _emit();
    }
  }
}

final editorProvider = NotifierProvider.autoDispose
    .family<EditorController, EditorState, Doc>(EditorController.new);

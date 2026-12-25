import 'dart:math' as math;

import 'package:flowchart_core/flowchart_core.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/doc_store.dart';
import 'diagram_painter.dart';
import 'editor_controller.dart';

const double minScale = 0.15;
const double maxScale = 4;
const double _handleGap = 24;

/// Zoom and pan of the canvas, shared with the editor page.
class CanvasController extends ValueNotifier<ViewTransform> {
  CanvasController() : super(const ViewTransform(1, Vec(0, 0)));

  Size size = Size.zero;

  Vec get center => value.toDiagram(Vec(size.width / 2, size.height / 2));

  void fit(Diagram diagram) {
    if (size.isEmpty) return;
    final content = contentBounds(diagram);
    value = content == null
        ? ViewTransform(1, Vec(size.width / 2, size.height / 2))
        : fitToView(content, size.width, size.height, maxScale: 1);
  }

  /// Scales by [factor], keeping the view point [focus] in place.
  void zoom(double factor, [Offset? focus]) {
    final at = focus ?? size.center(Offset.zero);
    final fixed = value.toDiagram(vecOf(at));
    final scale = (value.scale * factor).clamp(minScale, maxScale);
    value = ViewTransform(scale, vecOf(at) - fixed * scale);
  }
}

/// Connection handles just outside each side of [node], in view coordinates.
Map<Anchor, Offset> linkHandles(Node node, ViewTransform t) => {
  for (final a in Anchor.values)
    a:
        offsetOf(t.toView(anchorPoint(node, a))) +
        switch (a) {
          Anchor.top => const Offset(0, -_handleGap),
          Anchor.right => const Offset(_handleGap, 0),
          Anchor.bottom => const Offset(0, _handleGap),
          Anchor.left => const Offset(-_handleGap, 0),
        },
};

/// Resize handles, clockwise from the top left.
List<Offset> cornerHandles(Node node, ViewTransform t) {
  final b = node.bounds;
  return [
    for (final p in [
      Vec(b.left, b.top),
      Vec(b.right, b.top),
      Vec(b.right, b.bottom),
      Vec(b.left, b.bottom),
    ])
      offsetOf(t.toView(p)),
  ];
}

enum _Mode { none, pan, move, resize, link }

class CanvasView extends ConsumerStatefulWidget {
  const CanvasView({
    super.key,
    required this.doc,
    required this.controller,
    required this.onEditText,
  });

  final Doc doc;
  final CanvasController controller;
  final void Function(String id) onEditText;

  @override
  ConsumerState<CanvasView> createState() => _CanvasViewState();
}

class _CanvasViewState extends ConsumerState<CanvasView> {
  final _pointers = <int>{};
  bool _zoomed = false;
  Offset _down = Offset.zero;
  Offset _focal = Offset.zero;
  double _scale = 1;
  _Mode _mode = _Mode.none;
  int _corner = 0;
  Anchor _anchor = Anchor.bottom;
  String _from = '';

  CanvasController get _view => widget.controller;
  EditorController get _editor => ref.read(editorProvider(widget.doc).notifier);
  EditorState get _state => ref.read(editorProvider(widget.doc));

  void _finish({required bool commit}) {
    if (_mode != _Mode.none && _mode != _Mode.pan) {
      _editor.endDrag(commit: commit);
    }
    _mode = _Mode.none;
  }

  void _start(ScaleStartDetails details) {
    _focal = details.localFocalPoint;
    _scale = 1;
    // The finger left after a pinch only pans; it must not move a shape.
    if (_zoomed || details.pointerCount > 1) {
      _mode = _Mode.pan;
      return;
    }
    final state = _state;
    final t = _view.value;
    final selected = state.selectedNode;
    if (selected != null) {
      for (final MapEntry(key: anchor, value: at) in linkHandles(
        selected,
        t,
      ).entries) {
        if ((at - _down).distance <= 22) {
          _mode = _Mode.link;
          _anchor = anchor;
          _from = selected.id;
          return;
        }
      }
      final corners = cornerHandles(selected, t);
      final small = math.min(
        selected.bounds.width * t.scale,
        selected.bounds.height * t.scale,
      );
      for (var i = 0; i < corners.length; i++) {
        final distance = (corners[i] - _down).distance;
        final inside = selected.bounds.contains(t.toDiagram(vecOf(_down)));
        // On a tiny shape the middle must still move it.
        if (distance <= 20 && (!inside || distance <= small / 3)) {
          _mode = _Mode.resize;
          _corner = i;
          _editor.startDrag();
          return;
        }
      }
    }
    final node = nodeAt(state.diagram, t.toDiagram(vecOf(_down)));
    if (node == null) {
      _mode = _Mode.pan;
      return;
    }
    if (!state.selection.contains(node.id)) _editor.select({node.id});
    _mode = _Mode.move;
    _editor.startDrag();
  }

  void _update(ScaleUpdateDetails details) {
    final at = details.localFocalPoint;
    final t = _view.value;
    switch (_mode) {
      case _Mode.pan:
        _view.value = ViewTransform(t.scale, t.offset + vecOf(at - _focal));
        if (details.scale != _scale && details.scale > 0) {
          _view.zoom(details.scale / _scale, at);
        }
      case _Mode.move:
        _editor.moveBy(vecOf(at - _down) * (1 / t.scale), 8 / t.scale);
      case _Mode.resize:
        _editor.resize(_corner, t.toDiagram(vecOf(at)));
      case _Mode.link:
        _editor.dragLink(_from, _anchor, t.toDiagram(vecOf(at)), 28 / t.scale);
      case _Mode.none:
        break;
    }
    _focal = at;
    _scale = details.scale;
  }

  void _tap(Offset at) {
    final state = _state;
    final t = _view.value;
    final p = t.toDiagram(vecOf(at));
    final node = nodeAt(state.diagram, p);
    final from = state.connectFrom;
    if (from != null) {
      if (node != null && node.id != from) {
        _editor.connect(from, node.id);
      } else {
        _editor.select({from});
      }
      return;
    }
    String? hit = node?.id;
    if (hit == null) {
      for (final e in state.diagram.edges.reversed) {
        if (e.label.isNotEmpty &&
            labelRect(state.diagram, e).contains(offsetOf(p))) {
          hit = e.id;
          break;
        }
      }
      hit ??= hitEdge(state.diagram, p, 16 / t.scale)?.id;
    }
    if (hit == null) {
      _editor.select({});
    } else if (state.selection.length == 1 && state.selection.first == hit) {
      widget.onEditText(hit);
    } else {
      _editor.select({hit});
    }
  }

  void _longPress(Offset at) {
    final node = nodeAt(_state.diagram, _view.value.toDiagram(vecOf(at)));
    if (node != null) _editor.toggleSelected(node.id);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(editorProvider(widget.doc));
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        if (_view.size != size) {
          final first = _view.size.isEmpty;
          _view.size = size;
          if (first) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _view.fit(_state.diagram);
            });
          }
        }
        return Listener(
          onPointerDown: (e) {
            _pointers.add(e.pointer);
            if (_pointers.length == 1) {
              _down = e.localPosition;
              _zoomed = false;
            } else {
              // A second finger means zooming: drop the line being dragged.
              _zoomed = true;
              _finish(commit: false);
              _mode = _Mode.pan;
            }
          },
          onPointerUp: (e) => _pointers.remove(e.pointer),
          onPointerCancel: (e) => _pointers.remove(e.pointer),
          onPointerSignal: (e) {
            if (e is PointerScaleEvent) _view.zoom(e.scale, e.localPosition);
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) => _tap(d.localPosition),
            onLongPressStart: (d) => _longPress(d.localPosition),
            onScaleStart: _start,
            onScaleUpdate: _update,
            onScaleEnd: (_) => _finish(commit: true),
            child: ClipRect(
              child: CustomPaint(
                size: size,
                painter: _CanvasPainter(
                  state: state,
                  view: _view,
                  paper: paperColor(scheme.brightness),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CanvasPainter extends CustomPainter {
  _CanvasPainter({required this.state, required this.view, required this.paper})
    : super(repaint: view);

  final EditorState state;
  final CanvasController view;
  final Color paper;

  static const _accent = Color(0xFF1E63C6);
  static const _guide = Color(0xFFC2416B);

  @override
  void paint(Canvas canvas, Size size) {
    final t = view.value;
    final diagram = state.diagram;
    canvas.drawRect(Offset.zero & size, Paint()..color = paper);
    final visible = Rect.fromPoints(
      offsetOf(t.toDiagram(const Vec(0, 0))),
      offsetOf(t.toDiagram(Vec(size.width, size.height))),
    );

    var step = gridSize * 2;
    while (step * t.scale < 16) {
      step *= 2;
    }
    final dot = Paint()..color = const Color(0x33000000);
    for (
      var x = (visible.left / step).ceil() * step;
      x <= visible.right;
      x += step
    ) {
      for (
        var y = (visible.top / step).ceil() * step;
        y <= visible.bottom;
        y += step
      ) {
        canvas.drawCircle(offsetOf(t.toView(Vec(x, y))), 0.8, dot);
      }
    }

    canvas
      ..save()
      ..translate(t.offset.x, t.offset.y)
      ..scale(t.scale);
    drawDiagram(canvas, diagram, labelBackground: paper, visible: visible);
    canvas.restore();

    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = _accent;
    final white = Paint()..color = Colors.white;

    for (final guide in state.guides) {
      final a = guide.vertical
          ? Vec(guide.position, guide.start)
          : Vec(guide.start, guide.position);
      final b = guide.vertical
          ? Vec(guide.position, guide.end)
          : Vec(guide.end, guide.position);
      canvas.drawLine(
        offsetOf(t.toView(a)),
        offsetOf(t.toView(b)),
        Paint()
          ..color = _guide
          ..strokeWidth = 1,
      );
    }

    Rect viewRect(Box b) => Rect.fromPoints(
      offsetOf(t.toView(Vec(b.left, b.top))),
      offsetOf(t.toView(Vec(b.right, b.bottom))),
    );

    for (final id in state.selection) {
      final node = diagram.node(id);
      if (node != null) {
        canvas.drawRect(viewRect(node.bounds).inflate(3), line);
        continue;
      }
      final edge = diagram.edge(id);
      if (edge != null) {
        canvas.drawPath(
          Path()..addPolygon([
            for (final p in cachedRoute(diagram, edge).points)
              offsetOf(t.toView(p)),
          ], false),
          line..strokeWidth = 3,
        );
        line.strokeWidth = 2;
      }
    }

    final from = state.connectFrom;
    if (from != null) {
      final node = diagram.node(from);
      if (node != null) {
        canvas.drawRect(viewRect(node.bounds).inflate(8), line);
      }
    }

    final selected = state.selectedNode;
    if (selected != null && state.link == null) {
      for (final corner in cornerHandles(selected, t)) {
        final r = Rect.fromCircle(center: corner, radius: 6);
        canvas
          ..drawRect(r, white)
          ..drawRect(r, line);
      }
      for (final at in linkHandles(selected, t).values) {
        canvas
          ..drawCircle(at, 9, Paint()..color = _accent)
          ..drawCircle(at, 3, white);
      }
    }

    final link = state.link;
    if (link != null) {
      final source = diagram.node(link.from);
      if (source == null) return;
      var end = link.pointer;
      final target = link.target == null ? null : diagram.node(link.target!);
      if (target != null) {
        canvas.drawRect(viewRect(target.bounds).inflate(4), line);
        for (final a in Anchor.values) {
          final at = offsetOf(t.toView(anchorPoint(target, a)));
          final active = a == link.toAnchor;
          canvas
            ..drawCircle(at, active ? 9 : 5, Paint()..color = _accent)
            ..drawCircle(at, active ? 3 : 2, white);
        }
        if (link.toAnchor != null) end = anchorPoint(target, link.toAnchor!);
      }
      canvas.drawLine(
        offsetOf(t.toView(anchorPoint(source, link.fromAnchor))),
        offsetOf(t.toView(end)),
        line,
      );
    }
  }

  @override
  bool shouldRepaint(_CanvasPainter old) =>
      old.state != state || old.paper != paper;
}

import 'package:flowchart_core/flowchart_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sanglimsoft_design/sanglimsoft_design.dart';

import '../../core/l10n.dart';
import '../../data/doc_store.dart';
import 'editor_controller.dart';

/// Fill, outline and text colour of a shape.
const nodeColors = [
  (0xFFFFFFFF, 0xFF333333, 0xFF111111),
  (0xFFEDEFF2, 0xFF5B6472, 0xFF1F242B),
  (0xFFDCEAFB, 0xFF2B5C99, 0xFF102A49),
  (0xFFDDF0E3, 0xFF2F7048, 0xFF12321F),
  (0xFFFFF6D5, 0xFF8A6D1F, 0xFF3D2F08),
  (0xFFF9E0E0, 0xFF9B3B3B, 0xFF451515),
  (0xFFEAE3F6, 0xFF5E4A91, 0xFF281D45),
  (0xFF33465C, 0xFF1F2B39, 0xFFFFFFFF),
];

const edgeColors = [0xFF333333, 0xFF2B5C99, 0xFF2F7048, 0xFF9B3B3B, 0xFF7A808A];

/// Actions for the current selection.
class PropertyBar extends ConsumerWidget {
  const PropertyBar({super.key, required this.doc, required this.onEditText});

  final Doc doc;
  final void Function(String id) onEditText;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(editorProvider(doc));
    final editor = ref.read(editorProvider(doc).notifier);
    if (state.connectFrom != null) {
      return ListTile(
        dense: true,
        title: Text(context.tr('Tap the target shape', '연결할 도형을 누르세요')),
        trailing: TextButton(
          onPressed: () => editor.select({state.connectFrom!}),
          child: Text(context.tr('Cancel', '취소')),
        ),
      );
    }
    if (state.selection.isEmpty) return const SizedBox.shrink();
    final node = state.selectedNode;
    final edge = state.selectedEdge;
    final shapes = state.selection
        .where((id) => state.diagram.node(id) != null)
        .length;

    Widget button(IconData icon, String label, VoidCallback onPressed) =>
        IconButton(icon: Icon(icon), tooltip: label, onPressed: onPressed);

    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        children: [
          if (node != null || edge != null)
            button(
              Icons.text_fields,
              context.tr('Text', '글자'),
              () => onEditText(state.selection.first),
            ),
          if (node != null)
            button(
              Icons.timeline,
              context.tr('Connect', '선 연결'),
              () => editor.startConnect(node.id),
            ),
          if (edge == null && shapes >= 2)
            PopupMenuButton<Arrangement>(
              icon: const Icon(Icons.align_horizontal_left),
              tooltip: context.tr('Align and space', '정렬·간격'),
              onSelected: editor.arrange,
              itemBuilder: (context) => [
                for (final (value, text) in [
                  (Arrangement.left, context.tr('Align left', '왼쪽 맞춤')),
                  (Arrangement.centerX, context.tr('Align centre', '가운데 맞춤')),
                  (Arrangement.right, context.tr('Align right', '오른쪽 맞춤')),
                  (Arrangement.top, context.tr('Align top', '위쪽 맞춤')),
                  (Arrangement.centerY, context.tr('Align middle', '중간 맞춤')),
                  (Arrangement.bottom, context.tr('Align bottom', '아래쪽 맞춤')),
                  if (shapes >= 3) ...[
                    (
                      Arrangement.spaceX,
                      context.tr('Space across', '가로 간격 맞춤'),
                    ),
                    (Arrangement.spaceY, context.tr('Space down', '세로 간격 맞춤')),
                  ],
                ])
                  PopupMenuItem(value: value, child: Text(text)),
              ],
            ),
          if (edge == null) ...[
            button(
              Icons.copy_outlined,
              context.tr('Duplicate', '복제'),
              editor.duplicateSelection,
            ),
            _ColorMenu(
              colors: [for (final c in nodeColors) c.$1],
              outlines: [for (final c in nodeColors) c.$2],
              onSelected: (i) => editor.colorNodes(
                nodeColors[i].$1,
                nodeColors[i].$2,
                nodeColors[i].$3,
              ),
            ),
          ],
          if (edge != null) ...[
            button(
              edge.style == EdgeStyle.orthogonal
                  ? Icons.turn_right
                  : Icons.north_east,
              context.tr('Straight or elbow line', '직선·꺾은선 바꾸기'),
              () => editor.updateEdge(
                edge.copyWith(
                  style: edge.style == EdgeStyle.orthogonal
                      ? EdgeStyle.straight
                      : EdgeStyle.orthogonal,
                ),
              ),
            ),
            PopupMenuButton<ArrowHeads>(
              icon: const Icon(Icons.sync_alt),
              tooltip: context.tr('Arrowheads', '화살표'),
              initialValue: edge.arrows,
              onSelected: (a) => editor.updateEdge(edge.copyWith(arrows: a)),
              itemBuilder: (context) => [
                for (final (value, text) in [
                  (ArrowHeads.end, context.tr('At the end', '끝')),
                  (ArrowHeads.start, context.tr('At the start', '시작')),
                  (ArrowHeads.both, context.tr('Both ends', '양쪽')),
                  (ArrowHeads.none, context.tr('None', '없음')),
                ])
                  PopupMenuItem(value: value, child: Text(text)),
              ],
            ),
            _ColorMenu(
              colors: edgeColors,
              outlines: edgeColors,
              onSelected: (i) =>
                  editor.updateEdge(edge.copyWith(color: edgeColors[i])),
            ),
          ],
          if (edge == null) ...[
            button(
              Icons.flip_to_front,
              context.tr('Bring to front', '맨 앞으로'),
              () => editor.reorder(Order.toFront),
            ),
            button(
              Icons.flip_to_back,
              context.tr('Send to back', '맨 뒤로'),
              () => editor.reorder(Order.toBack),
            ),
          ],
          button(
            Icons.delete_outline,
            context.tr('Delete', '삭제'),
            editor.deleteSelection,
          ),
        ],
      ),
    );
  }
}

class _ColorMenu extends StatelessWidget {
  const _ColorMenu({
    required this.colors,
    required this.outlines,
    required this.onSelected,
  });

  final List<int> colors;
  final List<int> outlines;
  final void Function(int index) onSelected;

  @override
  Widget build(BuildContext context) => PopupMenuButton<int>(
    icon: const Icon(Icons.palette_outlined),
    tooltip: context.tr('Color', '색'),
    onSelected: onSelected,
    itemBuilder: (context) => [
      for (var i = 0; i < colors.length; i++)
        PopupMenuItem(
          value: i,
          child: Semantics(
            label: context.tr('Color ${i + 1}', '색 ${i + 1}'),
            child: Container(
              width: 64,
              height: 24,
              decoration: BoxDecoration(
                color: Color(colors[i]),
                border: Border.all(color: Color(outlines[i]), width: 2),
                borderRadius: slCorners,
              ),
            ),
          ),
        ),
    ],
  );
}

String shapeLabel(BuildContext context, NodeShape shape) => switch (shape) {
  NodeShape.terminator => context.tr('Start/End', '시작/끝'),
  NodeShape.process => context.tr('Process', '처리'),
  NodeShape.decision => context.tr('Decision', '판단'),
  NodeShape.io => context.tr('In/Out', '입출력'),
  NodeShape.note => context.tr('Note', '주석'),
};

/// Chips that add the five shapes; the one of the selected shape is inked.
class ShapeBar extends StatelessWidget {
  const ShapeBar({super.key, required this.onAdd, this.selected});

  final void Function(NodeShape shape) onAdd;
  final NodeShape? selected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: SlGap.s),
      child: Row(
        children: [
          for (final shape in const [
            NodeShape.terminator,
            NodeShape.process,
            NodeShape.decision,
            NodeShape.io,
            NodeShape.note,
          ])
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: SlGap.xs),
              child: ChoiceChip(
                key: ValueKey('add-${shape.name}'),
                avatar: CustomPaint(
                  size: const Size(18, 14),
                  painter: _ShapeIcon(
                    shape,
                    shape == selected ? scheme.onPrimary : scheme.onSurface,
                  ),
                ),
                label: Text(shapeLabel(context, shape)),
                selected: shape == selected,
                onSelected: (_) => onAdd(shape),
              ),
            ),
        ],
      ),
    );
  }
}

class _ShapeIcon extends CustomPainter {
  _ShapeIcon(this.shape, this.color);

  final NodeShape shape;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final node = Node(
      id: 'icon',
      shape: shape,
      bounds: Box(1, 1, size.width - 2, size.height - 2),
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = color;
    if (shape == NodeShape.terminator) {
      canvas.drawRRect(
        RRect.fromLTRBR(
          1,
          3,
          size.width - 1,
          size.height - 3,
          Radius.circular(size.height),
        ),
        paint,
      );
      return;
    }
    canvas.drawPath(
      Path()..addPolygon([
        for (final p in shapePolygon(node)) Offset(p.x, p.y),
      ], true),
      paint,
    );
  }

  @override
  bool shouldRepaint(_ShapeIcon old) =>
      old.shape != shape || old.color != color;
}

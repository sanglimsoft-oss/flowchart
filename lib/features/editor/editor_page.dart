import 'dart:async';

import 'package:flowchart_core/flowchart_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sanglimsoft_design/sanglimsoft_design.dart';

import '../../core/l10n.dart';
import '../../data/doc_store.dart';
import '../export/export_sheet.dart';
import 'canvas_view.dart';
import 'diagram_painter.dart';
import 'editor_controller.dart';
import 'property_bar.dart';
import 'text_dialog.dart';

class EditorPage extends ConsumerStatefulWidget {
  const EditorPage({super.key, required this.doc});

  final Doc doc;

  @override
  ConsumerState<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends ConsumerState<EditorPage> {
  final _view = CanvasController();
  late final AppLifecycleListener _lifecycle;

  /// The shape the round button adds: the one added last.
  NodeShape _shape = NodeShape.process;

  EditorController get _editor => ref.read(editorProvider(widget.doc).notifier);

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onInactive: () => unawaited(_editor.flush()),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _view.dispose();
    super.dispose();
  }

  Future<void> _editText(String id) async {
    final diagram = ref.read(editorProvider(widget.doc)).diagram;
    final node = diagram.node(id);
    final edge = diagram.edge(id);
    if (node == null && edge == null) return;
    final text = await showTextDialog(
      context,
      title: node != null
          ? context.tr('Shape text', '도형 글자')
          : context.tr('Line label', '선 글자'),
      initial: node?.text ?? edge!.label,
      maxLines: 4,
      suggestions: edge == null
          ? const []
          : [context.tr('Yes', '예'), context.tr('No', '아니오')],
    );
    if (text != null && mounted) _editor.setText(id, text);
  }

  Future<void> _rename() async {
    final name = await showTextDialog(
      context,
      title: context.tr('Rename', '이름 바꾸기'),
      initial: ref.read(editorProvider(widget.doc)).name,
    );
    if (name != null && name.isNotEmpty && mounted) _editor.rename(name);
  }

  void _add(NodeShape shape) {
    _shape = shape;
    _editor.addNode(shape, _view.center);
  }

  Widget _dock(EditorState state) {
    final node = state.selectedNode;
    final count = state.selection.length;
    final shapes = state.diagram.nodes.length;
    return ActionDock(
      action: ActionDot(
        icon: Icons.add,
        tooltip: context.tr('Add shape', '도형 추가'),
        onPressed: () => _add(_shape),
      ),
      title: context.tr('Add shape', '도형 추가'),
      caption: node != null
          ? context.tr(
              '${shapeLabel(context, node.shape)} selected',
              '${shapeLabel(context, node.shape)} 선택됨',
            )
          : state.selectedEdge != null
          ? context.tr('Line selected', '선 선택됨')
          : count > 1
          ? context.tr('$count selected', '$count개 선택됨')
          : context.tr('$shapes shapes', '도형 $shapes개'),
      trailing: IconButton(
        tooltip: context.tr('Export', '내보내기'),
        icon: const Icon(Icons.ios_share),
        onPressed: () {
          _editor.select({});
          showExportSheet(context, state.diagram, state.name);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(editorProvider(widget.doc));
    final scheme = Theme.of(context).colorScheme;
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) unawaited(_editor.flush());
      },
      child: Scaffold(
        appBar: AppBar(
          titleSpacing: 0,
          title: Text(state.name, overflow: TextOverflow.ellipsis),
          actions: [
            IconButton(
              tooltip: context.tr('Undo', '실행 취소'),
              icon: const Icon(Icons.undo),
              onPressed: state.canUndo ? _editor.undo : null,
            ),
            IconButton(
              tooltip: context.tr('Redo', '다시 실행'),
              icon: const Icon(Icons.redo),
              onPressed: state.canRedo ? _editor.redo : null,
            ),
            PopupMenuButton<String>(
              onSelected: (v) =>
                  v == 'rename' ? _rename() : _editor.toggleSnap(),
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'rename',
                  child: Text(context.tr('Rename', '이름 바꾸기')),
                ),
                CheckedPopupMenuItem(
                  value: 'snap',
                  checked: state.snap,
                  child: Text(context.tr('Snap to grid', '격자·안내선 맞춤')),
                ),
              ],
            ),
          ],
        ),
        bottomNavigationBar: _dock(state),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              if (state.saveFailed)
                MaterialBanner(
                  content: Text(context.tr('Could not save', '저장하지 못했습니다')),
                  actions: [
                    TextButton(
                      onPressed: _editor.flush,
                      child: Text(context.tr('Retry', '다시 시도')),
                    ),
                  ],
                ),
              Expanded(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: CanvasView(
                        doc: widget.doc,
                        controller: _view,
                        onEditText: _editText,
                      ),
                    ),
                    if (state.diagram.nodes.isEmpty)
                      Center(
                        child: IgnorePointer(
                          child: Padding(
                            padding: const EdgeInsets.all(SlGap.xl),
                            child: Text(
                              context.tr(
                                'Add a shape, then drag its blue dot to connect.',
                                '도형을 추가하고 파란 점을 끌어 연결하세요.',
                              ),
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: paperHint),
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      right: 8,
                      bottom: 8,
                      child: Material(
                        color: scheme.surfaceContainerHigh,
                        borderRadius: slCorners,
                        child: Column(
                          children: [
                            IconButton(
                              tooltip: context.tr('Zoom in', '확대'),
                              icon: const Icon(Icons.add),
                              onPressed: () => _view.zoom(1.25),
                            ),
                            IconButton(
                              tooltip: context.tr('Zoom out', '축소'),
                              icon: const Icon(Icons.remove),
                              onPressed: () => _view.zoom(0.8),
                            ),
                            IconButton(
                              tooltip: context.tr('Fit to screen', '화면에 맞추기'),
                              icon: const Icon(Icons.fit_screen_outlined),
                              onPressed: () => _view.fit(state.diagram),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              PropertyBar(doc: widget.doc, onEditText: _editText),
              const Divider(height: 1),
              ShapeBar(onAdd: _add, selected: state.selectedNode?.shape),
            ],
          ),
        ),
      ),
    );
  }
}

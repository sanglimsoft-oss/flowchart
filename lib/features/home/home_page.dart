import 'package:flowchart_core/flowchart_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_info.dart';
import '../../core/l10n.dart';
import '../../data/doc_store.dart';
import '../../data/examples.dart';
import '../editor/diagram_painter.dart';
import '../editor/editor_page.dart';
import '../editor/text_dialog.dart';
import '../settings/settings_page.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  Future<void> _open(BuildContext context, WidgetRef ref, Doc doc) async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => EditorPage(doc: doc)));
    ref.invalidate(docListProvider);
  }

  Future<void> _change(
    BuildContext context,
    WidgetRef ref,
    Future<void> Function(DocStore store) change,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final failed = context.tr('Could not save', '저장하지 못했습니다');
    try {
      await change(ref.read(docStoreProvider));
    } on Exception {
      messenger.showSnackBar(SnackBar(content: Text(failed)));
    }
    ref.invalidate(docListProvider);
  }

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final korean = context.isKorean;
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.note_add_outlined),
              title: Text(context.tr('Blank diagram', '빈 문서')),
              onTap: () => Navigator.pop(context, ''),
            ),
            for (final MapEntry(key: key, value: (en, ko))
                in exampleNames.entries)
              ListTile(
                leading: const Icon(Icons.account_tree_outlined),
                title: Text(context.tr('Example: $en', '예시: $ko')),
                onTap: () => Navigator.pop(context, key),
              ),
          ],
        ),
      ),
    );
    if (choice == null || !context.mounted) return;
    final name = exampleNames[choice];
    final doc = Doc(
      id: newDocId(),
      name: name == null
          ? context.tr('Untitled', '제목 없음')
          : (korean ? name.$2 : name.$1),
      updatedAt: DateTime.now(),
      diagram: choice.isEmpty
          ? Diagram()
          : exampleDiagram(choice, korean: korean),
    );
    await _change(context, ref, (store) => store.save(doc));
    if (context.mounted) await _open(context, ref, doc);
  }

  Future<void> _menu(
    BuildContext context,
    WidgetRef ref,
    Doc doc,
    String action,
  ) async {
    switch (action) {
      case 'rename':
        final name = await showTextDialog(
          context,
          title: context.tr('Rename', '이름 바꾸기'),
          initial: doc.name,
        );
        if (name == null || name.isEmpty || !context.mounted) return;
        await _change(context, ref, (s) => s.save(doc.copyWith(name: name)));
      case 'copy':
        final name = '${doc.name} ${context.tr('copy', '사본')}';
        await _change(
          context,
          ref,
          (s) => s.save(doc.copyWith(id: newDocId(), name: name)),
        );
      case 'delete':
        final sure = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            scrollable: true,
            title: Text(context.tr('Delete diagram?', '문서를 삭제할까요?')),
            content: Text(doc.name),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(context.tr('Cancel', '취소')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(context.tr('Delete', '삭제')),
              ),
            ],
          ),
        );
        if (sure != true || !context.mounted) return;
        await _change(context, ref, (s) => s.delete(doc.id));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final docs = ref.watch(docListProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr(AppInfo.nameEn, AppInfo.nameKo)),
        actions: [
          IconButton(
            tooltip: context.tr('Settings', '설정'),
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SettingsPage()),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _create(context, ref),
        icon: const Icon(Icons.add),
        label: Text(context.tr('New', '새 문서')),
      ),
      body: docs.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: TextButton(
            onPressed: () => ref.invalidate(docListProvider),
            child: Text(context.tr('Retry', '다시 시도')),
          ),
        ),
        data: (list) => list.isEmpty
            ? Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(32),
                  child: Text(
                    context.tr(
                      'No diagrams yet. Tap New to start from a blank page or '
                          'an example.',
                      '아직 문서가 없습니다. 새 문서를 눌러 빈 화면이나 예시로 '
                          '시작하세요.',
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            : ListView.builder(
                padding: const EdgeInsets.only(bottom: 88),
                itemCount: list.length,
                itemBuilder: (context, i) {
                  final doc = list[i];
                  final date = MaterialLocalizations.of(context)
                      .formatShortDate(doc.updatedAt);
                  return ListTile(
                    key: ValueKey(doc.id),
                    leading: _Thumbnail(doc.diagram),
                    title: Text(
                      doc.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      context.tr(
                        '$date · ${doc.diagram.nodes.length} shapes',
                        '$date · 도형 ${doc.diagram.nodes.length}개',
                      ),
                    ),
                    onTap: () => _open(context, ref, doc),
                    trailing: PopupMenuButton<String>(
                      onSelected: (v) => _menu(context, ref, doc, v),
                      itemBuilder: (context) => [
                        PopupMenuItem(
                          value: 'rename',
                          child: Text(context.tr('Rename', '이름 바꾸기')),
                        ),
                        PopupMenuItem(
                          value: 'copy',
                          child: Text(context.tr('Duplicate', '복제')),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          child: Text(context.tr('Delete', '삭제')),
                        ),
                      ],
                    ),
                  );
                },
              ),
      ),
    );
  }
}

class _Thumbnail extends StatelessWidget {
  const _Thumbnail(this.diagram);

  final Diagram diagram;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(8),
    child: CustomPaint(
      size: const Size.square(56),
      painter: _ThumbnailPainter(
        diagram,
        paperColor(Theme.of(context).brightness),
      ),
    ),
  );
}

class _ThumbnailPainter extends CustomPainter {
  _ThumbnailPainter(this.diagram, this.paper);

  final Diagram diagram;
  final Color paper;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = paper);
    final content = contentBounds(diagram);
    if (content == null) return;
    final t = fitToView(content, size.width, size.height, padding: 4);
    canvas
      ..clipRect(Offset.zero & size)
      ..translate(t.offset.x, t.offset.y)
      ..scale(t.scale);
    drawDiagram(canvas, diagram, labelBackground: paper);
  }

  @override
  bool shouldRepaint(_ThumbnailPainter old) =>
      old.diagram != diagram || old.paper != paper;
}

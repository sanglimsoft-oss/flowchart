import 'dart:typed_data';

import 'package:flowchart/app.dart';
import 'package:flowchart/data/doc_store.dart';
import 'package:flowchart/data/examples.dart';
import 'package:flowchart/features/editor/editor_controller.dart';
import 'package:flowchart/features/export/exporter.dart';
import 'package:flowchart_core/flowchart_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeExporter extends Exporter {
  final saved = <String>[];

  @override
  Future<Uint8List> build(
    Diagram diagram,
    ExportFormat format, {
    bool transparent = false,
  }) async => Uint8List(1);

  @override
  Future<bool> save(
    Uint8List bytes,
    String fileName,
    ExportFormat format,
  ) async {
    saved.add(fileName);
    return true;
  }
}

Future<void> _pump(
  WidgetTester tester,
  MemoryDocStore store, {
  Exporter? exporter,
  Locale locale = const Locale('en'),
}) async {
  tester.view.physicalSize = const Size(360, 640);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.localesTestValue = [locale];
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        docStoreProvider.overrideWithValue(store),
        if (exporter != null) exporterProvider.overrideWithValue(exporter),
      ],
      child: const App(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('creates a diagram, adds shapes, undoes and saves', (
    tester,
  ) async {
    final store = MemoryDocStore();
    await _pump(tester, store);

    await tester.tap(find.text('New'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Blank diagram'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('add-process')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('add-decision')));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    expect(store.docs.values.single.diagram.nodes, hasLength(2));

    await tester.tap(find.byTooltip('Undo'));
    await tester.pump(const Duration(seconds: 1));
    expect(store.docs.values.single.diagram.nodes, hasLength(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('long Korean names and labels fit a small screen', (
    tester,
  ) async {
    final diagram = exampleDiagram('return', korean: true);
    final store = MemoryDocStore();
    await store.save(
      Doc(
        id: 'a',
        name: '아주 긴 순서도 문서 이름 ' * 6,
        updatedAt: DateTime(2026),
        diagram: diagram.copyWith(
          nodes: [
            for (final n in diagram.nodes) n.copyWith(text: '긴 글자 ' * 30),
          ],
        ),
      ),
    );
    await _pump(tester, store, locale: const Locale('ko'));
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey('a')));
    await tester.pumpAndSettle();
    final element = tester.element(find.byTooltip('확대'));
    final container = ProviderScope.containerOf(element);
    final doc = (await store.list()).single;
    final editor = container.read(editorProvider(doc).notifier);
    editor.select({diagram.nodes.first.id});
    await tester.pumpAndSettle();
    editor.select({diagram.edges.first.id});
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('exports to a file from the sheet', (tester) async {
    final store = MemoryDocStore();
    final exporter = _FakeExporter();
    await store.save(
      Doc(
        id: 'a',
        name: 'Flow: one/two',
        updatedAt: DateTime(2026),
        diagram: exampleDiagram('login', korean: false),
      ),
    );
    await _pump(tester, store, exporter: exporter);
    await tester.tap(find.byKey(const ValueKey('a')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Export'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save to file'));
    await tester.pumpAndSettle();

    expect(exporter.saved, ['Flow  one two.png']);
    expect(find.text('Saved'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('dragging a line onto a shape connects the two', () {
    final container = ProviderContainer(
      overrides: [docStoreProvider.overrideWithValue(MemoryDocStore())],
    );
    addTearDown(container.dispose);
    final doc = Doc(
      id: 'a',
      name: 'a',
      updatedAt: DateTime(2026),
      diagram: Diagram(),
    );
    final provider = editorProvider(doc);
    container.listen(provider, (_, _) {});
    final editor = container.read(provider.notifier)
      ..addNode(NodeShape.process, const Vec(0, 0))
      ..addNode(NodeShape.process, const Vec(0, 200));
    final [a, b] = container.read(provider).diagram.nodes;

    editor
      ..dragLink(a.id, Anchor.bottom, anchorPoint(b, Anchor.top), 28)
      ..endDrag();

    final edge = container.read(provider).diagram.edges.single;
    expect((edge.from, edge.to, edge.toAnchor), (a.id, b.id, Anchor.top));
  });
}

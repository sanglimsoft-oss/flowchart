import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flowchart/app.dart';
import 'package:flowchart/data/doc_store.dart';
import 'package:flowchart/data/examples.dart';
import 'package:flowchart/features/editor/canvas_view.dart';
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
    // The chips scroll sideways on a narrow screen.
    await tester.ensureVisible(find.byKey(const ValueKey('add-decision')));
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

  test('a new store restores saved files and skips damaged ones', () async {
    final root = await Directory.systemTemp.createTemp('flowchart');
    addTearDown(() => root.delete(recursive: true));
    final diagram = exampleDiagram('login', korean: true);
    await FileDocStore(root).save(
      Doc(id: 'a', name: '저장', updatedAt: DateTime(2026), diagram: diagram),
    );
    File('${root.path}/diagrams/broken.json').writeAsStringSync('{"name":');
    File('${root.path}/diagrams/binary.json').writeAsBytesSync([0xff, 0xfe]);
    File('${root.path}/diagrams/huge.json').writeAsStringSync(
      '{"diagram":{"version":1,"edges":[],"nodes":[{"id":"n","shape":'
      '"process","x":1e308,"y":0,"width":1e308,"height":10}]}}',
    );
    File('${root.path}/diagrams/date.json').writeAsStringSync(
      '{"updatedAt":9223372036854775807,'
      '"diagram":{"version":1,"nodes":[],"edges":[]}}',
    );

    final docs = await FileDocStore(root).list();
    expect(docs.map((d) => d.id), ['a', 'date']);
    expect(docs.first.diagram, diagram);
  });

  testWidgets('PNG, PDF and SVG exports produce real files', (tester) async {
    final diagram = exampleDiagram('return', korean: false);
    final long = diagram.copyWith(
      nodes: [for (final n in diagram.nodes) n.copyWith(text: 'word ' * 40)],
    );
    await tester.runAsync(() async {
      const exporter = Exporter();
      final png = await exporter.build(long, ExportFormat.png);
      expect(png.take(4), [0x89, 0x50, 0x4E, 0x47]);
      final pdf = await exporter.build(long, ExportFormat.pdf);
      expect(ascii.decode(pdf.sublist(0, 4)), '%PDF');
      final svg = utf8.decode(await exporter.build(long, ExportFormat.svg));
      expect(svg, contains('…</tspan>'));
      expect(svg, isNot(contains('word ' * 20)));
    });
  });

  testWidgets('dragging a shape on the canvas moves it and saves', (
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
    await tester.pump(const Duration(seconds: 1));
    final before = store.docs.values.single.diagram.nodes.single.bounds;

    // The shape was added mid-canvas, before the property bar appeared below
    // and made the canvas 48 high shorter.
    await tester.dragFrom(
      tester.getCenter(find.byType(CanvasView)) + const Offset(0, 24),
      const Offset(80, 60),
    );
    await tester.pump(const Duration(seconds: 1));
    final after = store.docs.values.single.diagram.nodes.single.bounds;
    expect(after.left, greaterThan(before.left));
    expect(after.top, greaterThan(before.top));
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

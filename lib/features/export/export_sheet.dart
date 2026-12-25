import 'package:flowchart_core/flowchart_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n.dart';
import 'exporter.dart';

Future<void> showExportSheet(
  BuildContext context,
  Diagram diagram,
  String name,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  useSafeArea: true,
  builder: (_) => ExportSheet(diagram: diagram, name: name),
);

class ExportSheet extends ConsumerStatefulWidget {
  const ExportSheet({super.key, required this.diagram, required this.name});

  final Diagram diagram;
  final String name;

  @override
  ConsumerState<ExportSheet> createState() => _ExportSheetState();
}

class _ExportSheetState extends ConsumerState<ExportSheet> {
  ExportFormat _format = ExportFormat.png;
  bool _transparent = false;
  bool _busy = false;
  String? _message;

  Future<void> _run({required bool share}) async {
    final exporter = ref.read(exporterProvider);
    final box = context.findRenderObject() as RenderBox?;
    final origin = box == null
        ? null
        : box.localToGlobal(Offset.zero) & box.size;
    final saved = context.tr('Saved', '저장했습니다');
    final failed = context.tr(
      'Export failed. Please try again.',
      '내보내지 못했습니다. 다시 시도해 주세요.',
    );
    setState(() {
      _busy = true;
      _message = null;
    });
    String? message;
    try {
      final format = _format;
      final bytes = await exporter.build(
        widget.diagram,
        format,
        transparent: _transparent,
      );
      final fileName = exportFileName(widget.name, format);
      if (share) {
        await exporter.share(bytes, fileName, format, origin);
      } else if (await exporter.save(bytes, fileName, format)) {
        message = saved;
      }
    } catch (error, stack) {
      // Any failure, including running out of memory, is shown to the user.
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack),
      );
      message = failed;
    }
    if (mounted) {
      setState(() {
        _busy = false;
        _message = message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final empty = widget.diagram.nodes.isEmpty;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.tr('Export', '내보내기'),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 16),
          SegmentedButton<ExportFormat>(
            segments: const [
              ButtonSegment(value: ExportFormat.png, label: Text('PNG')),
              ButtonSegment(value: ExportFormat.pdf, label: Text('PDF')),
              ButtonSegment(value: ExportFormat.svg, label: Text('SVG')),
            ],
            selected: {_format},
            onSelectionChanged: (v) => setState(() => _format = v.first),
          ),
          if (_format != ExportFormat.pdf)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(context.tr('Transparent background', '투명 배경')),
              value: _transparent,
              onChanged: (v) => setState(() => _transparent = v),
            ),
          const SizedBox(height: 16),
          if (empty) Text(context.tr('Add a shape first.', '먼저 도형을 추가하세요.')),
          FilledButton.icon(
            onPressed: empty || _busy ? null : () => _run(share: true),
            icon: const Icon(Icons.ios_share),
            label: Text(context.tr('Share', '공유')),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: empty || _busy ? null : () => _run(share: false),
            icon: const Icon(Icons.save_alt),
            label: Text(context.tr('Save to file', '파일로 저장')),
          ),
          if (_busy)
            const Padding(
              padding: EdgeInsets.only(top: 16),
              child: LinearProgressIndicator(),
            ),
          if (_message != null)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Text(_message!, textAlign: TextAlign.center),
            ),
        ],
      ),
    );
  }
}

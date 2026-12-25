import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flowchart_core/flowchart_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../editor/diagram_painter.dart';

enum ExportFormat {
  png('image/png'),
  pdf('application/pdf'),
  svg('image/svg+xml');

  const ExportFormat(this.mimeType);

  final String mimeType;
}

const double _padding = 24;
const double _maxPixels = 4096;

/// A file name that is safe on both platforms.
String exportFileName(String name, ExportFormat format) {
  var base = name.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f]'), ' ').trim();
  // Cut by code point so that an emoji is never split in half.
  base = String.fromCharCodes(base.runes.take(60)).trim();
  base = base.replaceFirst(RegExp(r'^\.+'), '');
  return '${base.isEmpty ? 'flowchart' : base}.${format.name}';
}

/// The diagram area to export, including line labels.
Rect exportBounds(Diagram diagram) {
  final content = contentBounds(diagram);
  var area = content == null ? Rect.zero : rectOf(content);
  for (final e in diagram.edges) {
    if (e.label.isNotEmpty) {
      area = area.expandToInclude(labelRect(diagram, e));
    }
  }
  return area.inflate(_padding);
}

Future<Uint8List> renderPng(Diagram diagram, {bool transparent = false}) async {
  final area = exportBounds(diagram);
  final scale = math.min(3.0, _maxPixels / area.longestSide);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)
    ..scale(scale)
    ..translate(-area.left, -area.top);
  const white = Color(0xFFFFFFFF);
  if (!transparent) canvas.drawRect(area, Paint()..color = white);
  drawDiagram(canvas, diagram, labelBackground: white);
  final picture = recorder.endRecording();
  final image = await picture.toImage(
    math.max(1, (area.width * scale).ceil()),
    math.max(1, (area.height * scale).ceil()),
  );
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  picture.dispose();
  if (data == null) throw const FormatException('could not encode the image');
  return data.buffer.asUint8List();
}

/// Places the picture on one A4 page, turned to match its shape.
Future<Uint8List> buildPdf((Uint8List, double, double) input) async {
  final (png, width, height) = input;
  final format = width > height ? PdfPageFormat.a4.landscape : PdfPageFormat.a4;
  const margin = 36.0;
  final scale = [
    1.0,
    (format.width - 2 * margin) / width,
    (format.height - 2 * margin) / height,
  ].reduce(math.min);
  final document = pw.Document()
    ..addPage(
      pw.Page(
        pageFormat: format,
        margin: const pw.EdgeInsets.all(margin),
        build: (_) => pw.Center(
          child: pw.Image(
            pw.MemoryImage(png),
            width: width * scale,
            height: height * scale,
          ),
        ),
      ),
    );
  return document.save();
}

class Exporter {
  const Exporter();

  Future<Uint8List> build(
    Diagram diagram,
    ExportFormat format, {
    bool transparent = false,
  }) async {
    switch (format) {
      case ExportFormat.png:
        return renderPng(diagram, transparent: transparent);
      case ExportFormat.pdf:
        final area = exportBounds(diagram);
        return compute(buildPdf, (
          await renderPng(diagram),
          area.width,
          area.height,
        ));
      case ExportFormat.svg:
        return utf8.encode(
          toSvg(
            wrapTexts(diagram),
            backgroundColor: transparent ? null : 0xFFFFFFFF,
          ),
        );
    }
  }

  /// Opens the system share sheet. [origin] anchors it on tablets.
  Future<void> share(
    Uint8List bytes,
    String fileName,
    ExportFormat format,
    Rect? origin,
  ) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$fileName');
    await file.writeAsBytes(bytes, flush: true);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: format.mimeType)],
        sharePositionOrigin: origin,
      ),
    );
  }

  /// Opens the system save dialog; false when the user cancels.
  Future<bool> save(
    Uint8List bytes,
    String fileName,
    ExportFormat format,
  ) async =>
      await FilePicker.saveFile(
        fileName: fileName,
        bytes: bytes,
        mimeType: format.mimeType,
      ) !=
      null;
}

final exporterProvider = Provider<Exporter>((ref) => const Exporter());

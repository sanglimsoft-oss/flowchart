import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flowchart_core/flowchart_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

/// A saved diagram with its title.
class Doc {
  const Doc({
    required this.id,
    required this.name,
    required this.updatedAt,
    required this.diagram,
  });

  factory Doc.decode(String id, String source) {
    final json = jsonDecode(source);
    if (json is! Map<String, Object?>) {
      throw const FormatException('not a document');
    }
    final name = json['name'];
    final updated = json['updatedAt'];
    return Doc(
      id: id,
      name: name is String ? name : '',
      // DateTime throws beyond this range.
      updatedAt: DateTime.fromMillisecondsSinceEpoch(
        updated is int && updated.abs() <= 8640000000000000 ? updated : 0,
      ),
      diagram: Diagram.fromJson(json['diagram']),
    );
  }

  final String id;
  final String name;
  final DateTime updatedAt;
  final Diagram diagram;

  String encode() => jsonEncode({
    'name': name,
    'updatedAt': updatedAt.millisecondsSinceEpoch,
    'diagram': diagram.toJson(),
  });

  Doc copyWith({String? id, String? name, Diagram? diagram}) => Doc(
    id: id ?? this.id,
    name: name ?? this.name,
    updatedAt: DateTime.now(),
    diagram: diagram ?? this.diagram,
  );
}

String newDocId() => 'd${DateTime.now().microsecondsSinceEpoch}';

abstract class DocStore {
  /// All readable documents, newest first.
  Future<List<Doc>> list();
  Future<void> save(Doc doc);
  Future<void> delete(String id);
}

class MemoryDocStore implements DocStore {
  final docs = <String, Doc>{};

  @override
  Future<List<Doc>> list() async =>
      docs.values.toList()..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

  @override
  Future<void> save(Doc doc) async => docs[doc.id] = doc;

  @override
  Future<void> delete(String id) async => docs.remove(id);
}

/// One JSON file per document in the app's private folder.
class FileDocStore implements DocStore {
  FileDocStore([this._root]);

  final Directory? _root;
  Future<void> _queue = Future.value();

  Future<Directory> _dir() async {
    final root = _root ?? await getApplicationDocumentsDirectory();
    return Directory('${root.path}/diagrams').create(recursive: true);
  }

  /// Runs file operations one after another so that writes never overlap.
  Future<T> _run<T>(Future<T> Function() task) {
    final result = _queue.then((_) => task());
    _queue = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  @override
  Future<List<Doc>> list() => _run(() async {
    final docs = <Doc>[];
    await for (final file in (await _dir()).list()) {
      final name = file.uri.pathSegments.last;
      if (file is! File || !name.endsWith('.json')) continue;
      try {
        docs.add(
          Doc.decode(
            name.substring(0, name.length - 5),
            await file.readAsString(),
          ),
        );
      } catch (error) {
        // A damaged or unreadable file stays on disk but is not listed; it
        // must never hide the other documents.
        debugPrint('skipped $name: $error');
      }
    }
    return docs..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  });

  @override
  Future<void> save(Doc doc) => _run(() async {
    final dir = await _dir();
    final temp = File('${dir.path}/${doc.id}.tmp');
    await temp.writeAsString(doc.encode(), flush: true);
    await temp.rename('${dir.path}/${doc.id}.json');
  });

  @override
  Future<void> delete(String id) => _run(() async {
    final file = File('${(await _dir()).path}/$id.json');
    if (await file.exists()) await file.delete();
  });
}

final docStoreProvider = Provider<DocStore>((ref) => FileDocStore());

final docListProvider = FutureProvider.autoDispose<List<Doc>>(
  (ref) => ref.watch(docStoreProvider).list(),
);

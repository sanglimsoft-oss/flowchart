import 'package:flutter/material.dart';

import '../../core/l10n.dart';

/// Asks for text; returns null when cancelled.
Future<String?> showTextDialog(
  BuildContext context, {
  required String title,
  required String initial,
  int maxLines = 1,
  List<String> suggestions = const [],
}) => showDialog<String>(
  context: context,
  builder: (_) => _TextDialog(title, initial, maxLines, suggestions),
);

class _TextDialog extends StatefulWidget {
  const _TextDialog(this.title, this.initial, this.maxLines, this.suggestions);

  final String title;
  final String initial;
  final int maxLines;
  final List<String> suggestions;

  @override
  State<_TextDialog> createState() => _TextDialogState();
}

class _TextDialogState extends State<_TextDialog> {
  late final _text = TextEditingController(text: widget.initial)
    ..selection = TextSelection(
      baseOffset: 0,
      extentOffset: widget.initial.length,
    );

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _done(String value) => Navigator.of(context).pop(value.trim());

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    scrollable: true,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _text,
          autofocus: true,
          minLines: 1,
          maxLines: widget.maxLines,
          onSubmitted: widget.maxLines == 1 ? _done : null,
        ),
        if (widget.suggestions.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Wrap(
              spacing: 8,
              children: [
                for (final s in widget.suggestions)
                  ActionChip(label: Text(s), onPressed: () => _done(s)),
              ],
            ),
          ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(context.tr('Cancel', '취소')),
      ),
      FilledButton(
        onPressed: () => _done(_text.text),
        child: Text(context.tr('OK', '확인')),
      ),
    ],
  );
}

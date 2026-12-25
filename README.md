# Flowchart Maker

Open-source app by SanglimSoft for iOS and Android. 한국어 이름: 순서도 & 다이어그램

A flowchart editor that works entirely on the device: no account, no network, no ads.

| Diagrams | Editor | Export |
|---|---|---|
| <img src="docs/home.png" width="240" alt="Saved diagrams with previews"> | <img src="docs/editor.png" width="240" alt="Editing a sign-in flowchart"> | <img src="docs/export.png" width="240" alt="Export to PNG, PDF or SVG"> |

## Features

- Five standard shapes (start/end, process, decision, input/output, note) with move, resize, text and colors
- Connect shapes by dragging a dot from one onto another; lines follow when shapes move
- Straight or elbow lines, arrowheads, line labels
- Grid snapping and alignment guides, undo and redo, duplicate, pinch to zoom
- Align or evenly space several selected shapes
- Export to PNG (optionally transparent), PDF (one A4 page) or SVG (optionally transparent)
- Several documents with automatic saving, plus three built-in examples
- English and Korean, light and dark

In the PDF the diagram is embedded as a high-resolution picture.

- `lib/` — the Flutter app
- `packages/flowchart_core/` — the logic, in pure Dart

## Build

```sh
flutter pub get
flutter run
flutter test
(cd packages/flowchart_core && dart test)
```

## License

Apache-2.0. The SanglimSoft name, the app name and the icons are not included; see `NOTICE`.

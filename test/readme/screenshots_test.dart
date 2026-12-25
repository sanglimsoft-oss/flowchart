// Walks through the main screens with made-up data. To save them for the README:
// SHOTS=1 flutter test test/readme
import 'package:flowchart/app.dart';
import 'package:flowchart/data/doc_store.dart';
import 'package:flowchart/data/examples.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'shot.dart';

void main() {
  setUpAll(loadShotFonts);

  testWidgets('screenshots', (tester) async {
    usePhone(tester);
    final store = MemoryDocStore();
    for (final (key, day) in [('login', 19), ('return', 15), ('morning', 9)]) {
      await store.save(
        Doc(
          id: key,
          name: exampleNames[key]!.$1,
          updatedAt: DateTime(2026, 12, day),
          diagram: exampleDiagram(key, korean: false),
        ),
      );
    }
    await tester.pumpWidget(
      ProviderScope(
        overrides: [docStoreProvider.overrideWithValue(store)],
        child: const App(),
      ),
    );
    await tester.pumpAndSettle();
    await saveShot(tester, 'home');

    await tester.tap(find.byKey(const ValueKey('login')));
    await tester.pumpAndSettle();
    await saveShot(tester, 'editor');

    await tester.tap(find.byTooltip('Export'));
    await tester.pumpAndSettle();
    await saveShot(tester, 'export');
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:cubiclm/views/documents/doc_catalog.dart';
import 'package:cubiclm/views/documents/documents_home_view.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('CubicDocuments home lists every requested tool', (tester) async {
    tester.view.physicalSize = const Size(1200, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(const GetMaterialApp(home: CubicDocumentsView()));
    await tester.pumpAndSettle();
    for (final tool in docTools) {
      expect(find.text(tool.title), findsOneWidget,
          reason: '${tool.title} missing from the converter workspace');
    }
    expect(docTools.length, 35);
    expect(
        docTools.map((t) => t.id).toSet().length, docTools.length,
        reason: 'Duplicate tool ids');
  });

  testWidgets('tool search filters the workspace', (tester) async {
    await tester.pumpWidget(const GetMaterialApp(home: CubicDocumentsView()));
    await tester.pump();
    await tester.enterText(find.byType(TextField).first, 'merge');
    await tester.pump();
    expect(find.text('Merge PDF'), findsOneWidget);
    expect(find.text('Split PDF'), findsNothing);
  });
}

// Extra smoke coverage for the solver UI is in automata_solver_view_test.dart.

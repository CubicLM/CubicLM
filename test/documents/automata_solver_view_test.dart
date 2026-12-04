import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:cubiclm/views/documents/automata_solver_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('regex → NFA build and string test', (tester) async {
    await tester.pumpWidget(const GetMaterialApp(home: AutomataSolverScreen()));
    await tester.pump();

    await tester.tap(find.text('Build NFA'));
    await tester.pumpAndSettle();
    expect(find.text('STATE GRAPH'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('TRANSITION TABLE  (editable)'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('TRANSITION TABLE  (editable)'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Test String'),
      -400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Test String'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'aabb');
    await tester.scrollUntilVisible(
      find.text('Run'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Run'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('SIMULATION'),
      600,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('ACCEPTED'), findsOneWidget);
  });
}

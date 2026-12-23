import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/views/log_monitoring_tree.dart';

void main() {
  testWidgets('monitoring tree lists features and expands on tap',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: LogMonitoringTree()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('System Logs'), findsOneWidget);
    expect(find.text('CubicAgent Workspace'), findsOneWidget);
    expect(find.text('Terminal & Sandbox'), findsOneWidget);
    expect(find.text('Runtime & Toolchains'), findsOneWidget);
    expect(find.text('Models & Inference'), findsOneWidget);

    // Children are hidden until the feature row is expanded.
    expect(find.text('Tool execution'), findsNothing);
    await tester.tap(find.text('CubicAgent Workspace'));
    await tester.pumpAndSettle();
    expect(find.text('Tool execution'), findsOneWidget);
    expect(find.text('Preview & file watcher'), findsOneWidget);

    // Collapsing hides them again.
    await tester.tap(find.text('CubicAgent Workspace'));
    await tester.pumpAndSettle();
    expect(find.text('Tool execution'), findsNothing);
  });
}

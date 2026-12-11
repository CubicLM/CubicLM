import 'dart:ui' show Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:cubiclm/views/file_manager/file_manager_view.dart';

void main() {
  testWidgets('CubicFiles home renders storage categories without plugins',
      (tester) async {
    // The home list is tall (pinned CubicLM card + tool tiles +
    // categories); the default 800x600 test surface leaves the
    // categories below the fold and unbuilt. Use a phone-tall
    // surface so the whole home renders like on device.
    tester.view.physicalSize = const Size(1080, 3600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const GetMaterialApp(home: FileManagerView()));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('CubicFiles'), findsOneWidget);
    expect(find.text('Categories'), findsOneWidget);
    expect(find.text('Images'), findsOneWidget);
    expect(find.text('Documents'), findsOneWidget);
  });
}

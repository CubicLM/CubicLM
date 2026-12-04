import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:cubiclm/views/file_manager/file_manager_view.dart';

void main() {
  testWidgets('CubicFiles home renders storage categories without plugins',
      (tester) async {
    await tester.pumpWidget(const GetMaterialApp(home: FileManagerView()));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('CubicFiles'), findsOneWidget);
    expect(find.text('Categories'), findsOneWidget);
    expect(find.text('Images'), findsOneWidget);
    expect(find.text('Documents'), findsOneWidget);
  });
}

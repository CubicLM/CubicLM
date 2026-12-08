import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/services/runtime/project_detector.dart';
import 'package:cubiclm/services/runtime/project_validator.dart';
import 'package:cubiclm/utils/web_project.dart';
import 'package:cubiclm/utils/web_scaffold.dart';

void main() {
  test('every framework scaffold validates with no blocking issues', () {
    for (final fw in webFrameworks) {
      final files = frameworkScaffoldFiles(fw, 'Validate Site');
      final kind = detectProject(files);
      final blocking =
          validateProject(kind, files).where((i) => i.blocksPreview).toList();
      // ignore: avoid_print
      print('$fw kind=$kind blocking=$blocking');
      expect(blocking, isEmpty, reason: '$fw scaffold must preview');
    }
  });
}

import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/utils/web_project.dart';
import 'package:cubiclm/views/cubicweb/framework_icons.dart';

void main() {
  test('every selectable framework has a brand icon + color', () {
    for (final framework in webFrameworks) {
      final icon = frameworkIcons[framework];
      expect(icon, isNotNull, reason: 'missing icon for $framework');
      expect(icon!.color.a, greaterThan(0), reason: framework);
    }
  });
}

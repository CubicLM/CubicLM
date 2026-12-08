import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/views/cubicweb/dependency_updates_view.dart';

void main() {
  group('specVersion', () {
    test('parses three-part specs', () {
      expect(specVersion('^17.3.0'), '17.3.0');
      expect(specVersion('==1.2.3'), '1.2.3');
      expect(specVersion('~0.14.0'), '0.14.0');
    });

    test('parses two-part pip specs (flask>=3.0 regression)', () {
      expect(specVersion('>=3.0'), '3.0');
      expect(specVersion('flask>=3.0'), '3.0');
    });

    test('null/empty/garbage yields null', () {
      expect(specVersion(null), isNull);
      expect(specVersion(''), isNull);
      expect(specVersion('latest'), isNull);
      expect(specVersion('*'), isNull);
    });
  });

  group('semverNewer', () {
    test('compares tuples', () {
      expect(semverNewer('18.0.0', '17.3.0'), isTrue);
      expect(semverNewer('17.3.1', '17.3.0'), isTrue);
      expect(semverNewer('17.3.0', '17.3.0'), isFalse);
      expect(semverNewer('16.9.9', '17.0.0'), isFalse);
    });

    test('two-part versions compare against three-part latest', () {
      // flask>=3.0 (current "3.0") vs PyPI latest 3.0.3 → outdated.
      expect(semverNewer('3.0.3', '3.0'), isTrue);
      expect(semverNewer('3.0', '3.0.0'), isFalse);
    });

    test('ignores v prefix and prerelease/build suffixes', () {
      expect(semverNewer('v2.0.0', '1.9.9'), isTrue);
      expect(semverNewer('2.0.0-beta', '2.0.0'), isFalse);
      expect(semverNewer('2.0.1+build5', '2.0.0'), isTrue);
    });
  });
}

import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/services/cubicapp/cubicapp_dependency_updates.dart';

void main() {
  group('parseGradleDependencies', () {
    test('extracts pinned coordinates, skips aliases and variables', () {
      const content = '''
dependencies {
    implementation("androidx.core:core-ktx:1.12.0")
    implementation("androidx.appcompat:appcompat:1.6.1")
    implementation(platform("androidx.compose:compose-bom:2024.02.01"))
    implementation(libs.androidx.lifecycle.runtime.ktx)
    implementation("com.squareup.retrofit2:retrofit:\$retrofitVersion")
    api('com.google.code.gson:gson:2.10.1')
}
''';
      final deps = parseGradleDependencies(content, 'app/build.gradle.kts');
      expect(deps.map((d) => d.coordinate), [
        'androidx.core:core-ktx',
        'androidx.appcompat:appcompat',
        'androidx.compose:compose-bom',
        'com.google.code.gson:gson',
      ]);
      expect(deps.first.currentVersion, '1.12.0');
      expect(deps[2].currentVersion, '2024.02.01');
    });

    test('dedupes repeated coordinates', () {
      const content = '"a:b:1.0"\n"a:b:2.0"';
      final deps = parseGradleDependencies(content, 'build.gradle.kts');
      expect(deps.length, 1);
      expect(deps.first.currentVersion, '1.0');
    });
  });

  group('parseLatestFromMetadata', () {
    test('prefers release over latest', () {
      const xml = '<metadata><versioning><latest>2.0.0-beta</latest>'
          '<release>1.13.1</release></versioning></metadata>';
      expect(parseLatestFromMetadata(xml), '1.13.1');
    });

    test('prefers highest stable over alpha/rc release', () {
      const xml = '<metadata><versioning><latest>1.14.0-alpha03</latest>'
          '<release>1.20.0-rc01</release><versions>'
          '<version>1.9.0</version><version>1.10.0</version>'
          '<version>1.14.0-alpha03</version><version>1.20.0-rc01</version>'
          '</versions></versioning></metadata>';
      expect(parseLatestFromMetadata(xml), '1.10.0');
    });

    test('falls back to latest, null on garbage', () {
      expect(
          parseLatestFromMetadata(
              '<metadata><versioning><latest>3.1.0</latest></versioning></metadata>'),
          '3.1.0');
      expect(parseLatestFromMetadata('<html>nope</html>'), isNull);
    });
  });

  group('update application', () {
    test('isOutdated compares against latest', () {
      expect(isOutdated('1.12.0', '1.13.1'), isTrue);
      expect(isOutdated('1.13.1', '1.13.1'), isFalse);
      expect(isOutdated('1.13.1', null), isFalse);
    });

    test('applyDependencyUpdate rewrites only the target coordinate', () {
      const content =
          'implementation("androidx.core:core-ktx:1.12.0")\n'
          'implementation("androidx.appcompat:appcompat:1.6.1")';
      final dep = parseGradleDependencies(content, 'app/build.gradle.kts')
          .first;
      final updated = applyDependencyUpdate(content, dep, '1.15.0');
      expect(updated, contains('core-ktx:1.15.0'));
      expect(updated, contains('appcompat:1.6.1'));
      expect(updated, isNot(contains('core-ktx:1.12.0')));
    });
  });

  group('metadataUri', () {
    test('androidx resolves on Google Maven, others on Central', () {
      expect(
        metadataUri('androidx.core', 'core-ktx').toString(),
        contains('dl.google.com/dl/android/maven2/androidx/core/core-ktx'),
      );
      expect(
        metadataUri('com.google.code.gson', 'gson').toString(),
        contains('repo1.maven.org/maven2/com/google/code/gson/gson'),
      );
    });
  });
}

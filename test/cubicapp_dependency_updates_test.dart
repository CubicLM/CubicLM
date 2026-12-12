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

  group('version catalogs', () {
    const toml = '''
[versions]
coreKtx = "1.12.0"
lifecycle = "2.7.0"

[libraries]
androidx-core-ktx = { group = "androidx.core", name = "core-ktx", version.ref = "coreKtx" }
androidx-lifecycle = { module = "androidx.lifecycle:lifecycle-runtime-ktx", version.ref = "lifecycle" }
gson = { group = "com.google.code.gson", name = "gson", version = "2.10.1" }
okhttp = "com.squareup.okhttp3:okhttp:4.12.0"
''';

    test('parses inline, ref, module and shorthand entries', () {
      final deps = parseCatalogDependencies(toml, 'gradle/libs.versions.toml');
      expect(deps.map((d) => d.coordinate), [
        'androidx.core:core-ktx',
        'androidx.lifecycle:lifecycle-runtime-ktx',
        'com.google.code.gson:gson',
        'com.squareup.okhttp3:okhttp',
      ]);
      expect(deps.first.currentVersion, '1.12.0'); // via version.ref
      expect(deps.first.catalogAlias, 'androidx-core-ktx');
      expect(deps.first.versionRef, 'coreKtx');
      expect(deps[2].versionRef, isNull);
      expect(deps[2].currentVersion, '2.10.1');
      expect(deps[3].currentVersion, '4.12.0');
    });

    test('applyCatalogUpdate rewrites version.ref in [versions]', () {
      final dep = parseCatalogDependencies(toml, 'gradle/libs.versions.toml')
          .first;
      final updated = applyCatalogUpdate(toml, dep, '1.15.0');
      expect(updated, contains('coreKtx = "1.15.0"'));
      expect(updated, isNot(contains('coreKtx = "1.12.0"')));
      // Round-trip: re-parsing sees the new version.
      final again =
          parseCatalogDependencies(updated, 'gradle/libs.versions.toml');
      expect(again.first.currentVersion, '1.15.0');
    });

    test('applyCatalogUpdate rewrites inline and shorthand versions', () {
      final deps = parseCatalogDependencies(toml, 'gradle/libs.versions.toml');
      final gson = deps.firstWhere((d) => d.artifact == 'gson');
      final u1 = applyCatalogUpdate(toml, gson, '2.11.0');
      expect(u1, contains('version = "2.11.0"'));
      final okhttp = deps.firstWhere((d) => d.artifact == 'okhttp');
      final u2 = applyCatalogUpdate(toml, okhttp, '4.12.1');
      expect(u2, contains('okhttp:4.12.1'));
      expect(u2, isNot(contains('okhttp:4.12.0')));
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

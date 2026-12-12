import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/services/cubicapp/cubicapp_build_service.dart';
import 'package:cubiclm/services/cubicapp/cubicapp_templates.dart';

void main() {
  group('CubicApp on-device build inputs', () {
    test('settings pins AGP + Kotlin versions so Gradle can resolve them', () {
      final settings = cubicAppSettingsGradle('Demo');
      expect(settings, contains('com.android.application') );
      expect(settings, contains('8.3.2'));
      expect(settings, contains('org.jetbrains.kotlin.android'));
      // 1.9.23 is the known-good pair for Compose Compiler 1.5.11
      // (device-verified compileDebugKotlin compatibility check).
      expect(settings, contains('1.9.23'));
      expect(settings, contains('rootProject.name = "Demo"'));
    });

    test('generated root build file has no android block', () {
      final template = cubicAppTemplates().first;
      final files = buildCubicAppProject(
        template: template,
        appId: 'com.example.demo',
        appName: 'Demo',
      );
      expect(files['build.gradle.kts']!.contains('android {'), isFalse);
      expect(files['settings.gradle.kts']!.contains('8.3.2'), isTrue);
    });

    test('app module targets the bundled android.jar (API 34)', () {
      final template = cubicAppTemplates().first;
      final files = buildCubicAppProject(
        template: template,
        appId: 'com.example.demo',
        appName: 'Demo',
      );
      final module = files['app/build.gradle.kts']!;
      expect(module, contains('compileSdk = 34'));
      expect(module, contains('targetSdk = 34'));
      expect(module, contains('namespace = "com.example.demo"'));
    });

    test('APK output path is the standard debug location', () {
      expect(CubicAppBuildService.apkRelativePath,
          'app/build/outputs/apk/debug/app-debug.apk');
    });
  });

  group('parseBuildErrors', () {
    final service = CubicAppBuildService();

    test('parses modern Kotlin error format (file://, line:col)', () {
      const log = '''
> Task :app:compileDebugKotlin
e: file:///workspace/cubicapp_build/project/app/src/main/java/com/example/MainActivity.kt:32:1: Expecting a declaration
e: file:///workspace/cubicapp_build/project/app/src/main/java/com/example/MainActivity.kt:33:9: Unresolved reference: foo
''';
      final errors = service.parseBuildErrors(log);
      expect(errors, hasLength(2));
      expect(errors.first.file, 'MainActivity.kt');
      expect(errors.first.line, 32);
      expect(errors.first.message, contains('Expecting a declaration'));
      expect(errors.last.line, 33);
    });

    test('parses device format without colon before message', () {
      const log = '''
e: file:///workspace/app/src/main/java/com/example/MainActivity.kt:54:6 Expecting a top level declaration
e: file:///workspace/app/src/main/java/com/cubiclm/calm_kalam/MainActivity.kt:9:24 Unresolved reference: R
''';
      final errors = service.parseBuildErrors(log);
      expect(errors, hasLength(2));
      expect(errors.first.file, 'MainActivity.kt');
      expect(errors.first.line, 54);
      expect(errors.first.message, contains('Expecting a top level'));
      expect(errors.last.message, contains('Unresolved reference'));
    });

    test('still parses legacy parenthesized format', () {
      const log =
          'e: /path/MainActivity.kt: (12, 34): unresolved reference: foo';
      final errors = service.parseBuildErrors(log);
      expect(errors, hasLength(1));
      expect(errors.first.line, 12);
    });

    test('falls back to generic e: lines when nothing else matches', () {
      const log = 'e: Compilation failed unexpectedly\nsome other line';
      final errors = service.parseBuildErrors(log);
      expect(errors, hasLength(1));
      expect(errors.first.message, contains('Compilation failed'));
    });
  });
}

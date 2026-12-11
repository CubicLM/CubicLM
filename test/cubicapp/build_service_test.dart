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
}

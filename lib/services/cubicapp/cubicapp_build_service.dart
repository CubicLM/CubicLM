/// CubicApp Builder — on-device Android build pipeline.
///
/// Stages the generated project in app-private storage, then runs the real
/// Gradle build inside the PRoot Ubuntu runtime (JDK 17 + Gradle 8.7 +
/// android.jar API 34 + build-tools). On success the debug APK can be
/// installed on the same device through [ApkInstallerService].
library;

import 'dart:async';
import 'dart:io';

import 'package:get/get.dart';
import 'package:path_provider/path_provider.dart';

import '../app_log_service.dart';
import '../sandbox/sandbox_manager.dart';
import 'cubicapp_templates.dart';

/// Outcome of one on-device build.
class CubicAppBuildResult {
  final bool success;
  final String? apkPath;
  final String log;

  const CubicAppBuildResult({
    required this.success,
    required this.log,
    this.apkPath,
  });
}

class CubicAppBuildService extends GetxService {
  Future<CubicAppBuildService> init() async => this;

  /// Relative APK path inside a staged project.
  static const apkRelativePath = 'app/build/outputs/apk/debug/app-debug.apk';

  /// Stage [files] into the persistent build dir, pinning the toolchain
  /// files the on-device runtime needs (AGP/Kotlin versions, SDK path).
  Future<Directory> stageProject(Map<String, String> files) async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/cubicapp_build/project');
    await dir.create(recursive: true);

    for (final entry in files.entries) {
      final rel = entry.key.replaceAll('\\', '/');
      if (rel.isEmpty || rel.contains('..') || rel.startsWith('/')) continue;
      final file = File('${dir.path}/$rel');
      await file.parent.create(recursive: true);
      await file.writeAsString(entry.value);
    }

    // Toolchain-critical files are always canonical, even if the model
    // rewrote them: this is what makes the on-device build reproducible.
    final appName = files['README.md']?.split('\n').first.replaceAll('# ', '') ??
        'CubicApp';
    await File('${dir.path}/settings.gradle.kts')
        .writeAsString(cubicAppSettingsGradle(appName));
    await File('${dir.path}/build.gradle.kts').writeAsString(
        '// Root project — module config lives in app/build.gradle.kts.\n');
    await File('${dir.path}/gradle.properties').writeAsString(
        'android.useAndroidX=true\n'
        'kotlin.code.style=official\n'
        'android.nonTransitiveRClass=true\n'
        'org.gradle.jvmargs=-Xmx1024m -Dfile.encoding=UTF-8\n'
        'org.gradle.daemon=false\n');
    await File('${dir.path}/local.properties')
        .writeAsString('sdk.dir=/opt/android\n');

    // A previous build's output must never be mistaken for a fresh APK.
    final previous = Directory('${dir.path}/app/build');
    if (await previous.exists()) {
      await previous.delete(recursive: true);
    }
    return dir;
  }

  /// Build the staged project. Never throws; the full Gradle output is
  /// returned for the log sheet. First run downloads AGP/AndroidX from
  /// Maven, so it can take several minutes — later runs reuse the cache.
  Future<CubicAppBuildResult> buildOnDevice(
    Map<String, String> files,
  ) async {
    Directory dir;
    try {
      dir = await stageProject(files);
    } catch (e) {
      return CubicAppBuildResult(
          success: false, log: 'Could not stage project: $e');
    }
    return buildStaged(dir);
  }

  /// Build an already-staged project directory.
  Future<CubicAppBuildResult> buildStaged(Directory dir) async {
    if (!Get.isRegistered<SandboxManager>()) {
      return const CubicAppBuildResult(
        success: false,
        log: 'Sandbox is not available. Install the runtime in '
            'Toolkit → Runtime & Toolchains first.',
      );
    }
    const command =
        'gradle :app:assembleDebug --no-daemon --console=plain --stacktrace';
    try {
      final result = await Get.find<SandboxManager>().run(
        command,
        workDir: dir.path,
        timeout: const Duration(seconds: 300),
      );
      final log = [
        if (result.stdout.trim().isNotEmpty) result.stdout.trim(),
        if (result.stderr.trim().isNotEmpty) result.stderr.trim(),
        '--- exit code: ${result.exitCode} ---',
      ].join('\n');
      final apk = File('${dir.path}/$apkRelativePath');
      if (await apk.exists()) {
        _log('CubicApp build succeeded: ${apk.path}');
        return CubicAppBuildResult(success: true, apkPath: apk.path, log: log);
      }
      _log('CubicApp build failed', log);
      return CubicAppBuildResult(success: false, log: log);
    } catch (e) {
      _log('CubicApp build error', e);
      return CubicAppBuildResult(success: false, log: 'Build error: $e');
    }
  }

  void _log(String message, [Object? details]) {
    try {
      if (Get.isRegistered<AppLogService>()) {
        Get.find<AppLogService>().info(message,
            details: details, category: LogCategory.system);
      }
    } catch (_) {}
  }
}

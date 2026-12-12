/// CubicApp Builder — on-device Android build pipeline.
///
/// Stages the generated project in app-private storage, then runs the real
/// Gradle build inside the PRoot Ubuntu runtime (JDK 17 + Gradle 8.7 +
/// android.jar API 34 + build-tools). On success the debug APK can be
/// installed on the same device through [ApkInstallerService].
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';

import 'package:get/get.dart';
import 'package:path_provider/path_provider.dart';

import '../app_log_service.dart';
import '../sandbox/sandbox_manager.dart';
import 'cubicapp_templates.dart';

/// A parsed Android build error (Kotlin syntax, AAPT2 XML resource, Dependency).
class CubicAppBuildError {
  final String file;
  final int? line;
  final String message;
  final String raw;

  const CubicAppBuildError({
    required this.file,
    this.line,
    required this.message,
    required this.raw,
  });

  @override
  String toString() => line != null ? '$file:$line: $message' : '$file: $message';
}

/// Outcome of one on-device build.
class CubicAppBuildResult {
  final bool success;
  final String? apkPath;
  final String? aabPath;
  final String log;
  final List<CubicAppBuildError> errors;

  const CubicAppBuildResult({
    required this.success,
    required this.log,
    this.apkPath,
    this.aabPath,
    this.errors = const [],
  });

  String get errorSummary => errors.map((e) => e.toString()).join('\n');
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
    // Clean slate: the staging dir is shared across projects and
    // build entry points (CubicApp Builder + agent build_apk), so
    // stale sources from an earlier project would otherwise leak
    // into compilation as ghost errors (device-verified).
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
    await dir.create(recursive: true);

    for (final entry in files.entries) {
      final rel = entry.key.replaceAll('\\', '/');
      if (rel.isEmpty || rel.contains('..') || rel.startsWith('/')) continue;
      final file = File('${dir.path}/$rel');
      await file.parent.create(recursive: true);
      await file.writeAsString(entry.value);
    }

    // Normalize legacy toolchain issues in staged app builds:
    // bogus id("kotlin-android") (Gradle cannot resolve it; settings
    // pin the real id's version) and minSdk < 23 (current AndroidX
    // manifest-merge minimum).
    final appBuildFile = File('${dir.path}/app/build.gradle.kts');
    if (await appBuildFile.exists()) {
      var text = await appBuildFile.readAsString();
      final original = text;
      if (text.contains('id("kotlin-android")')) {
        if (text.contains('id("org.jetbrains.kotlin.android")')) {
          text = text.replaceAll(
            RegExp(r'^[ \t]*id\("kotlin-android"\)[ \t]*\n',
                multiLine: true),
            '',
          );
        } else {
          text = text.replaceAll(
            'id("kotlin-android")',
            'id("org.jetbrains.kotlin.android")',
          );
        }
      }
      // Current AndroidX requires minSdk 23+ (appcompat 1.8);
      // older templates/AI output pin 21 and fail manifest merge.
      text = text.replaceAllMapped(
        RegExp(r'minSdk\s*=\s*(\d+)'),
        (m) {
          final v = int.tryParse(m.group(1) ?? '') ?? 23;
          return 'minSdk = ${v < 23 ? 23 : v}';
        },
      );
      // Compose Compiler 1.5.11 is the known-good pair for the
      // pinned Kotlin 1.9.23 (canonical settings); AI output often
      // pins a different extension version and compileDebugKotlin
      // then fails its compatibility check ("This version (x) of
      // the Compose Compiler requires Kotlin version ...").
      text = text.replaceAllMapped(
        RegExp(r'kotlinCompilerExtensionVersion\s*=\s*"[^"]*"'),
        (_) => 'kotlinCompilerExtensionVersion = "1.5.11"',
      );
      // Manifest themes (Theme.Material3.*, Theme.AppCompat.*) and
      // AppCompatActivity need appcompat + Google Material on the
      // compile classpath. Older templates/AI output omit them and
      // resource linking fails with "style/... not found".
      // Inject any missing one into the staged copy only.
      final missingDeps = <String>[
        if (!text.contains('androidx.appcompat:appcompat'))
          '    implementation("androidx.appcompat:appcompat:1.6.1")\n',
        if (!text.contains('com.google.android.material:material'))
          '    implementation("com.google.android.material:material:1.11.0")\n',
      ];
      if (missingDeps.isNotEmpty) {
        final depIdx = text.indexOf('dependencies');
        if (depIdx >= 0) {
          final braceIdx = text.indexOf('{', depIdx);
          if (braceIdx >= 0) {
            text = text.replaceRange(
                braceIdx + 1, braceIdx + 1, '\n${missingDeps.join()}');
          }
        }
      }
      // (Build-tools arch repair happens in the pre-build cleanup
      // in buildOnDevice — the staged project needs no pin.)
      if (text != original) await appBuildFile.writeAsString(text);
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
        // 1GB heap + serialized workers: larger heaps and parallel
        // transforms starve PRoot daemon forks (AAPT2 daemon
        // startup failures device-verified under load; the binary
        // itself starts fine standalone). Serial tasks keep a
        // single aapt2 daemon alive and reused.
        'org.gradle.jvmargs=-Xmx1024m -Dfile.encoding=UTF-8\n'
        'org.gradle.workers.max=1\n'
        'org.gradle.parallel=false\n'
        // Maven aapt2 is x86_64-only and cannot exec in the arm64
        // PRoot runtime ("Daemon startup failed"); the SDK-local
        // build-tools aapt2 (arm64) works.
        'android.aapt2FromMaven=false\n'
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
    await _wrapMavenAapt2();
    // Clear stale AAPT2 daemons/sockets left by earlier killed
    // builds — a leftover daemon/lock makes new startups fail.
    // (Transforms cache intentionally kept: cached transforms
    // avoid daemon startups entirely on rebuilds.)
    try {
      await Get.find<SandboxManager>().run(
        'pkill -9 -f aapt2 2>/dev/null; '
        'rm -rf /tmp/aapt2* /tmp/.aapt2* 2>/dev/null; '
        // The runtime's build-tools 34.0.0 binaries are x86_64 and
        // cannot exec on arm64 PRoot ("AAPT2 daemon startup
        // failed"); 34.0.3 ships the arm64 builds. Patch them in
        // place (34.0.3 lacks package metadata, so pinning to it
        // fails discovery instead). Explicit cps, no shell loop —
        // the sandbox runner mangles loop quoting.
        'cp /opt/android/build-tools/34.0.3/aapt2 '
        '/opt/android/build-tools/34.0.0/aapt2 2>/dev/null; '
        'cp /opt/android/build-tools/34.0.3/zipalign '
        '/opt/android/build-tools/34.0.0/zipalign 2>/dev/null; '
        'cp /opt/android/build-tools/34.0.3/aapt '
        '/opt/android/build-tools/34.0.0/aapt 2>/dev/null; '
        'cp /opt/android/build-tools/34.0.3/aidl '
        '/opt/android/build-tools/34.0.0/aidl 2>/dev/null; '
        'cp /opt/android/build-tools/34.0.3/dexdump '
        '/opt/android/build-tools/34.0.0/dexdump 2>/dev/null; '
        'cp /opt/android/build-tools/34.0.3/split-select '
        '/opt/android/build-tools/34.0.0/split-select 2>/dev/null; '
        'true',
        workDir: dir.path,
        timeout: const Duration(seconds: 60),
      );
    } catch (_) {}
    var result = await buildStaged(dir);
    // AAPT2 daemon startup is flaky inside PRoot (device-verified):
    // retries on the warm cache clear it within a couple of tries.
    // Re-wrap before each retry: on a cold cache the Maven aapt2
    // jar is only downloaded during the first (failing) attempt,
    // so the wrapper installed above had nothing to patch yet.
    var attempts = 0;
    while (!result.success &&
        (result.log.contains('Daemon startup failed') ||
            result.log.contains('[timeout]')) &&
        attempts < 2) {
      attempts++;
      await _wrapMavenAapt2();
      result = await buildStaged(dir);
    }
    return result;
  }

  /// AGP 8.x always downloads the x86_64 Maven aapt2 artifact
  /// (android.aapt2FromMaven is ignored since AGP 8.0), which
  /// cannot exec on arm64 PRoot ("Daemon startup failed",
  /// error=2). Replace that binary inside the cached artifact jar
  /// with a wrapper that execs the SDK arm64 aapt2. Host-side,
  /// idempotent; stale extracted transforms are dropped so the
  /// wrapped jar is re-extracted this build.
  Future<void> _wrapMavenAapt2() async {
    try {
      final support = await getApplicationSupportDirectory();
      final runtime = Directory('${support.path}/runtime/ubuntu');
      if (!await runtime.exists()) return;
      final wrapper = utf8.encode(
          '#!/bin/sh\nexec /opt/android/build-tools/34.0.3/aapt2 "\$@"\n');
      for (final guhRel in ['tmp/guh', 'root/.gradle']) {
        final base = Directory(
            '${runtime.path}/$guhRel/caches/modules-2/files-2.1/'
            'com.android.tools.build/aapt2');
        if (!await base.exists()) continue;
        await for (final e
            in base.list(recursive: true, followLinks: false)) {
          if (e is! File || !e.path.endsWith('-linux.jar')) continue;
          try {
            final archive = ZipDecoder().decodeBytes(await e.readAsBytes());
            ArchiveFile? target;
            for (final f in archive.files) {
              if (f.name == 'aapt2') {
                target = f;
                break;
              }
            }
            if (target == null) continue;
            final cur = target.content;
            if (cur.length >= 2 && cur[0] == 0x23 && cur[1] == 0x21) {
              continue; // already a wrapper script
            }
            final out = Archive();
            for (final f in archive.files) {
              if (f.name == 'aapt2') {
                final nf = ArchiveFile(f.name, wrapper.length, wrapper);
                nf.mode = 493; // 0o755
                out.addFile(nf);
              } else {
                final nf = ArchiveFile(f.name, f.size, f.content);
                nf.mode = f.mode;
                out.addFile(nf);
              }
            }
            final encoded = ZipEncoder().encode(out);
            if (encoded.isNotEmpty) {
              await e.writeAsBytes(encoded, flush: true);
            }
            await _deleteAapt2TransformDirs(runtime, guhRel);
          } catch (_) {}
        }
      }
    } catch (_) {}
  }

  Future<void> _deleteAapt2TransformDirs(
      Directory runtime, String guhRel) async {
    try {
      final t4 = Directory(
          '${runtime.path}/$guhRel/caches/transforms-4');
      if (!await t4.exists()) return;
      await for (final hashDir in t4.list(followLinks: false)) {
        if (hashDir is! Directory) continue;
        final transformed = Directory('${hashDir.path}/transformed');
        var hit = false;
        try {
          await for (final e in transformed.list(followLinks: false)) {
            if (e.path.split('/').last.startsWith('aapt2')) hit = true;
          }
        } catch (_) {
          continue;
        }
        if (hit) {
          try {
            await hashDir.delete(recursive: true);
          } catch (_) {}
        }
      }
    } catch (_) {}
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
        // Short guest paths for TMPDIR + GRADLE_USER_HOME: the
        // inherited host paths make AAPT2 daemon socket paths
        // exceed the 108-char unix socket limit after PRoot
        // translation ("Daemon startup failed" on every resource
        // transform). /tmp/guh cache persists in the rootfs.
        'TMPDIR=/tmp GRADLE_USER_HOME=/tmp/guh gradle '
        ':app:assembleDebug --no-daemon --console=plain '
        '--stacktrace';
    try {
      final result = await Get.find<SandboxManager>().run(
        command,
        workDir: dir.path,
        // First build downloads AGP/AndroidX and compiles in PRoot —
        // device-verified: the first Kotlin/Compose compile alone
        // exceeded 15 minutes (timeout race: the orphaned Gradle
        // finished and wrote the APK seconds after the check).
        // 30 minutes leaves real headroom on slow devices.
        timeout: const Duration(seconds: 1800),
      );
      final log = [
        if (result.stdout.trim().isNotEmpty) result.stdout.trim(),
        if (result.stderr.trim().isNotEmpty) result.stderr.trim(),
        '--- exit code: ${result.exitCode} ---',
      ].join('\n');
      final apk = File('${dir.path}/$apkRelativePath');
      final parsedErrors = parseBuildErrors(log);
      // Grace poll: on sandbox timeout the shell is killed but the
      // PRoot Gradle child can outlive it briefly and still write
      // the APK — a fresh APK from this run is a real success.
      var apkReady = await apk.exists();
      if (!apkReady) {
        for (var i = 0; i < 9 && !apkReady; i++) {
          await Future<void>.delayed(const Duration(seconds: 5));
          apkReady = await apk.exists();
        }
      }
      if (apkReady) {
        _log('CubicApp build succeeded: ${apk.path}');
        return CubicAppBuildResult(
          success: true,
          apkPath: apk.path,
          log: log,
          errors: parsedErrors,
        );
      }
      _log('CubicApp build failed', log);
      return CubicAppBuildResult(
        success: false,
        log: log,
        errors: parsedErrors,
      );
    } catch (e) {
      _log('CubicApp build error', e);
      return CubicAppBuildResult(success: false, log: 'Build error: $e');
    }
  }

  /// Build AAB bundle on-device.
  Future<CubicAppBuildResult> buildAabOnDevice(Map<String, String> files) async {
    Directory dir;
    try {
      dir = await stageProject(files);
    } catch (e) {
      return CubicAppBuildResult(
          success: false, log: 'Could not stage project: $e');
    }
    if (!Get.isRegistered<SandboxManager>()) {
      return const CubicAppBuildResult(
        success: false,
        log: 'Sandbox is not available. Install runtime in Toolkit.',
      );
    }
    const command =
        'TMPDIR=/tmp GRADLE_USER_HOME=/tmp/guh gradle '
        ':app:bundleDebug --no-daemon --console=plain '
        '--stacktrace';
    try {
      final result = await Get.find<SandboxManager>().run(
        command,
        workDir: dir.path,
        // Same PRoot compile budget as assembleDebug (device-verified
        // first Kotlin compile exceeds 15 minutes).
        timeout: const Duration(seconds: 1800),
      );
      final log = [
        if (result.stdout.trim().isNotEmpty) result.stdout.trim(),
        if (result.stderr.trim().isNotEmpty) result.stderr.trim(),
      ].join('\n');
      final aab = File('${dir.path}/app/build/outputs/bundle/debug/app-debug.aab');
      final errors = parseBuildErrors(log);
      var aabReady = await aab.exists();
      if (!aabReady) {
        for (var i = 0; i < 9 && !aabReady; i++) {
          await Future<void>.delayed(const Duration(seconds: 5));
          aabReady = await aab.exists();
        }
      }
      if (aabReady) {
        return CubicAppBuildResult(
            success: true, aabPath: aab.path, log: log, errors: errors);
      }
      return CubicAppBuildResult(success: false, log: log, errors: errors);
    } catch (e) {
      return CubicAppBuildResult(success: false, log: 'AAB Build error: $e');
    }
  }

  /// Parse Kotlin syntax errors and AAPT2 XML resource errors from Gradle output log.
  List<CubicAppBuildError> parseBuildErrors(String log) {
    final errors = <CubicAppBuildError>[];
    final seen = <String>{};

    void addError(String file, int? line, String msg, String raw) {
      final key = '$file|$line|$msg';
      if (!seen.add(key)) return;
      errors.add(CubicAppBuildError(
        file: file,
        line: line,
        message: msg,
        raw: raw,
      ));
    }

    String baseOf(String p) {
      final clean = p.startsWith('file://') ? p.substring(7) : p;
      return clean.split('/').last;
    }

    // Modern Kotlin errors (1.9.x plain console):
    // e: file:///path/MainActivity.kt:32:1: Expecting a declaration
    // (message is space-separated, no colon before it — device log
    // verified.)
    final ktModern =
        RegExp(r'e:\s+([^\n]*?\.kts?):(\d+):\d+:?\s+(.+)');
    for (final match in ktModern.allMatches(log)) {
      addError(
        baseOf(match.group(1) ?? ''),
        int.tryParse(match.group(2) ?? ''),
        match.group(3) ?? '',
        match.group(0) ?? '',
      );
    }

    // Legacy Kotlin errors: e: /path/file.kt: (12, 34): unresolved reference: foo
    final ktRegex = RegExp(r'e:\s+([^\n:]+):\s+\((\d+),\s+\d+\):\s+(.+)');
    for (final match in ktRegex.allMatches(log)) {
      addError(
        baseOf(match.group(1) ?? ''),
        int.tryParse(match.group(2) ?? ''),
        match.group(3) ?? '',
        match.group(0) ?? '',
      );
    }

    // Any other `e:` compiler lines (no file/line parsed): keep the
    // message so diagnosis/auto-fix still see the failure.
    if (errors.isEmpty) {
      for (final line in log.split('\n')) {
        final t = line.trim();
        if (t.startsWith('e: ') && t.length > 3) {
          addError('Kotlin', null, t.substring(3), t);
          if (errors.length >= 10) break;
        }
      }
    }

    // AAPT2 errors: error: resource ... not found
    final aaptRegex = RegExp(r'error:\s+resource\s+([^\n]+)\s+not\s+found');
    for (final match in aaptRegex.allMatches(log)) {
      errors.add(CubicAppBuildError(
        file: 'AndroidManifest.xml / layout.xml',
        message: 'Resource not found: ${match.group(1)}',
        raw: match.group(0) ?? '',
      ));
    }

    return errors;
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

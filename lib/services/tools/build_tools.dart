/// CubicAgent Workspace — universal build & verify tools.
///
/// - detect_project: classify the workspace (Android / Node web /
///   Flutter / Python / static) and report what can be built/run.
/// - build_apk: the on-device Gradle pipeline (same staging +
///   AAPT2-wrapper fixes as CubicApp Builder) for Android projects.
///   Long-running by design — no 300s run_command cap.
/// - verify_project: end-to-end check per project kind (Android →
///   assembleDebug, Node → install + build/test script, Python →
///   compileall, Flutter → analyze, static → asset references).
///
/// All file access is jailed to [ToolContext.workspacePath].
library;

import 'dart:convert';
import 'dart:io';

import 'package:get/get.dart';

import '../agent/workspace_capabilities.dart';
import '../cubicapp/cubicapp_build_service.dart';
import '../sandbox/apk_installer_service.dart';
import '../sandbox/host_backend.dart';
import '../sandbox/sandbox_backend.dart';
import '../sandbox/sandbox_manager.dart';
import 'document_tools.dart' show extractDocumentText;
import 'tool_interface.dart';

const _skipSegments = {
  '.git',
  'node_modules',
  'build',
  '.gradle',
  '.dart_tool',
  'dist',
  '.next',
  '.nuxt',
  '__pycache__',
  'target',
  '.checkpoints',
  '.idea',
};

/// Relative POSIX paths of workspace files (bounded walk).
Future<List<String>> _workspaceFiles(String root) async {
  final out = <String>[];
  final rootDir = Directory(root);
  if (!await rootDir.exists()) return out;
  final stack = <Directory>[rootDir];
  while (stack.isNotEmpty && out.length < 4000) {
    final dir = stack.removeLast();
    List<FileSystemEntity> entries;
    try {
      entries = await dir.list(followLinks: false).toList();
    } catch (_) {
      continue;
    }
    for (final e in entries) {
      final name = e.path.replaceAll('\\', '/').split('/').last;
      if (e is Directory) {
        if (_skipSegments.contains(name.toLowerCase())) continue;
        stack.add(e);
      } else if (e is File) {
        out.add(_relative(e.path, root));
      }
    }
  }
  return out;
}

String _relative(String full, String root) {
  final r = root.replaceAll('\\', '/').replaceAll(RegExp(r'/+$'), '');
  final f = full.replaceAll('\\', '/');
  if (f.startsWith('$r/')) return f.substring(r.length + 1);
  return f;
}

/// Read the workspace as a text-file map for the build service.
/// Skips binaries, oversized files and generated trees; caps count
/// and total bytes so a huge repo cannot blow up staging.
Future<Map<String, String>> _readProjectFiles(String root) async {
  final files = <String, String>{};
  var total = 0;
  for (final rel in await _workspaceFiles(root)) {
    if (files.length >= 500 || total > 8 * 1024 * 1024) break;
    final file = File('$root/$rel');
    try {
      final bytes = await file.readAsBytes();
      if (bytes.length > 2 * 1024 * 1024) continue;
      final probe = bytes.length < 8192 ? bytes.length : 8192;
      var binary = false;
      for (var i = 0; i < probe; i++) {
        if (bytes[i] == 0) binary = true;
      }
      if (binary) continue;
      final text = utf8.decode(bytes);
      files[rel] = text;
      total += bytes.length;
    } catch (_) {
      continue;
    }
  }
  return files;
}

/// Sandbox run with the same backend preference as run_command.
Future<SandboxResult> _sandboxRun(
  String command,
  String workDir,
  Duration timeout,
) async {
  if (Get.isRegistered<SandboxManager>()) {
    return Get.find<SandboxManager>()
        .run(command, workDir: workDir, timeout: timeout);
  }
  return HostBackend().run(command, workDir: workDir, timeout: timeout);
}

/// Head+tail truncation that keeps failure summaries readable.
String _trimLog(String text, {int max = 12000}) {
  if (text.length <= max) return text;
  return '${text.substring(0, 2000)}\n…(${text.length - max} chars omitted)…\n${text.substring(text.length - (max - 2000))}';
}

/// Extract the actionable section of a Gradle log.
String _gradleFailureSummary(String log) {
  final wi = log.indexOf('* What went wrong:');
  if (wi >= 0) {
    var end = log.indexOf('* Try:', wi);
    if (end < 0 || end > wi + 1800) end = wi + 1800;
    if (end > log.length) end = log.length;
    return log.substring(wi, end).trim();
  }
  return _trimLog(log.trim(), max: 4000);
}

ApkInstallerService _apkInstaller() {
  if (!Get.isRegistered<ApkInstallerService>()) {
    Get.put(ApkInstallerService());
  }
  return Get.find<ApkInstallerService>();
}

/// Shared Android build execution (build_apk tool + verify).
Future<ToolResult> _buildApkTool(
  ToolContext context, {
  required bool install,
  required String modeLabel,
}) async {
  final root = context.workspacePath;
  final paths = await _workspaceFiles(root);
  final kind = detectWorkspaceKind(paths);
  if (kind != WorkspaceKind.android) {
    return ToolResult.error(
        'Not an Android project (detected: ${workspaceKindLabel(kind)}). '
        'build_apk needs settings.gradle(.kts) or an app module. '
        'Use detect_project to inspect this workspace.');
  }
  final files = await _readProjectFiles(root);
  if (files.isEmpty) {
    return ToolResult.error('Workspace appears empty — nothing to build.');
  }
  final result = await CubicAppBuildService().buildOnDevice(files);
  if (!result.success || result.apkPath == null) {
    final buf = StringBuffer('$modeLabel FAILED.\n');
    if (result.errors.isNotEmpty) {
      buf.writeln('Parsed errors:');
      for (final e in result.errors.take(8)) {
        buf.writeln('- $e');
      }
    }
    buf.writeln(_gradleFailureSummary(result.log));
    return ToolResult(
      output: buf.toString(),
      success: false,
      truncated: result.log.length > 12000,
    );
  }
  final apk = File(result.apkPath!);
  final sizeMb = await apk.exists()
      ? (await apk.length()) / (1024 * 1024)
      : 0.0;
  final buf = StringBuffer(
      '$modeLabel succeeded.\nAPK: ${result.apkPath} (${sizeMb.toStringAsFixed(1)} MB)\n');
  if (install) {
    final err = await _apkInstaller().installApkFile(result.apkPath!);
    if (err != null && err.isNotEmpty) {
      buf.writeln('Install step reported: $err');
    } else {
      buf.writeln(
          'Install intent launched — complete the system installer prompt on the device to finish installing.');
    }
  }
  return ToolResult(output: buf.toString());
}

/// Classify the workspace and report build/run options.
class DetectProjectTool extends Tool {
  @override
  String get name => 'detect_project';

  @override
  String get description =>
      'Classify the workspace project type (Android, Node web, Flutter, '
      'Python, static website, blank) from its files and list the build, '
      'verify and run options available. Call this first on any build, '
      'run or debug task.';

  @override
  Map<String, dynamic> get parameters => {
        'type': 'object',
        'properties': <String, dynamic>{},
      };

  @override
  ToolRisk get risk => ToolRisk.safe;

  @override
  Future<ToolResult> execute(
      Map<String, dynamic> args, ToolContext context) async {
    final root = context.workspacePath;
    if (root.isEmpty) {
      return ToolResult.error('No project is open in the workspace.');
    }
    final paths = await _workspaceFiles(root);
    final kind = detectWorkspaceKind(paths);
    final signals = <String>[];
    final roots = paths.where((p) => !p.contains('/')).toList()..sort();
    if (roots.isNotEmpty) signals.add('root files: ${roots.take(14).join(', ')}');
    if (paths.any((p) => p.endsWith('package.json'))) {
      signals.add('has package.json');
    }
    if (paths.any((p) => p.endsWith('.py'))) signals.add('has Python sources');
    if (paths.any((p) => p.toLowerCase().endsWith('androidmanifest.xml'))) {
      signals.add('has AndroidManifest.xml');
    }
    final actions = workspaceActionsFor(kind).map((a) => a.label).join(', ');
    final buf = StringBuffer()
      ..writeln('Project type: ${workspaceKindLabel(kind)} (${filesCount(paths)} files scanned)')
      ..writeln('Signals: ${signals.isEmpty ? 'none' : signals.join('; ')}')
      ..writeln('Available actions: $actions')
      ..writeln(workspaceCapabilitySummary(kind));
    return ToolResult(output: buf.toString());
  }

  String filesCount(List<String> p) => '${p.length}';
}

/// Build the debug APK on-device (Android projects only).
class BuildApkTool extends Tool {
  @override
  String get name => 'build_apk';

  @override
  String get description =>
      'Build a debug APK for an Android/Gradle project on this device '
      '(full Gradle pipeline: staging, resource compile, Kotlin, dex, '
      'packaging). Takes several minutes on first run. Returns the APK '
      'path or the root-cause build errors. Set install=true to also '
      'open the system installer for the built APK.';

  @override
  Map<String, dynamic> get parameters => {
        'type': 'object',
        'properties': {
          'install': {
            'type': 'boolean',
            'description':
                'After a successful build, launch the system installer for the APK (default false).',
          },
        },
      };

  @override
  ToolRisk get risk => ToolRisk.review;

  @override
  Future<ToolResult> execute(
      Map<String, dynamic> args, ToolContext context) async {
    if (context.workspacePath.isEmpty) {
      return ToolResult.error('No project is open in the workspace.');
    }
    return _buildApkTool(context,
        install: args['install'] == true, modeLabel: 'APK build');
  }
}

/// End-to-end project verification per kind.
class VerifyProjectTool extends Tool {
  @override
  String get name => 'verify_project';

  @override
  String get description =>
      'Verify the project end-to-end and report the first root-cause '
      'errors: Android → debug APK build; Node web → npm install (if '
      'needed) + build/test script; Python → byte-compile all sources; '
      'Flutter → flutter analyze; static site → entry page + local '
      'asset references. Run after changes; fix what it reports and '
      're-run until clean.';

  @override
  Map<String, dynamic> get parameters => {
        'type': 'object',
        'properties': {
          'install_deps': {
            'type': 'boolean',
            'description':
                'Install missing dependencies first (npm/pip). Default true.',
          },
        },
      };

  @override
  ToolRisk get risk => ToolRisk.review;

  @override
  Future<ToolResult> execute(
      Map<String, dynamic> args, ToolContext context) async {
    final root = context.workspacePath;
    if (root.isEmpty) {
      return ToolResult.error('No project is open in the workspace.');
    }
    final installDeps = args['install_deps'] != false;
    final paths = await _workspaceFiles(root);
    final kind = detectWorkspaceKind(paths);
    switch (kind) {
      case WorkspaceKind.android:
        return _buildApkTool(context, install: false, modeLabel: 'Verify (APK build)');
      case WorkspaceKind.webNode:
        return _verifyNode(root, installDeps);
      case WorkspaceKind.python:
        return _verifyPython(root, installDeps);
      case WorkspaceKind.flutter:
        return _verifyFlutter(root);
      case WorkspaceKind.staticWeb:
        return _verifyStatic(root, paths);
      case WorkspaceKind.documents:
        return _verifyDocuments(root, paths);
      case WorkspaceKind.blank:
        return ToolResult.error(
            'Nothing recognizable to verify in this workspace '
            '(${paths.length} files). Use detect_project, or create '
            'project files first.');
    }
  }

  Future<ToolResult> _verifyDocuments(
      String root, List<String> paths) async {
    const docExts = {'pdf', 'docx', 'pptx', 'xlsx', 'odt', 'ods', 'odp'};
    final docs = paths.where((p) {
      final dot = p.lastIndexOf('.');
      return dot >= 0 &&
          docExts.contains(p.substring(dot + 1).toLowerCase());
    }).toList();
    if (docs.isEmpty) {
      return ToolResult.error('No documents found to verify.');
    }
    final buf = StringBuffer('Documents verify: ${docs.length} file(s).\n');
    var ok = 0;
    for (final d in docs) {
      try {
        final text = await extractDocumentText('$root/$d');
        final chars = text.trim().length;
        if (chars > 0) {
          ok++;
          buf.writeln('- $d: $chars chars extractable');
        } else {
          buf.writeln('- $d: NO text layer (scanned image?)');
        }
      } catch (e) {
        buf.writeln('- $d: extraction failed ($e)');
      }
    }
    buf.writeln(ok == docs.length
        ? 'All documents have a readable text layer.'
        : '$ok/${docs.length} documents readable. Unreadable ones likely need OCR (CubicDocuments Converter) before they can be summarized.');
    return ToolResult(output: buf.toString(), success: ok > 0);
  }

  Future<ToolResult> _verifyNode(String root, bool installDeps) async {
    final pkgFile = File('$root/package.json');
    if (!await pkgFile.exists()) {
      return ToolResult.error('package.json not found at workspace root.');
    }
    Map<String, dynamic> pkg;
    try {
      pkg = jsonDecode(await pkgFile.readAsString()) as Map<String, dynamic>;
    } catch (e) {
      return ToolResult.error('package.json is not valid JSON: $e');
    }
    final scripts =
        (pkg['scripts'] as Map?)?.cast<String, dynamic>() ?? const {};
    final script = scripts.containsKey('build')
        ? 'build'
        : scripts.containsKey('test')
            ? 'test'
            : null;
    final buf = StringBuffer('Node project verify (package: ${pkg['name'] ?? 'unnamed'}).\n');
    if (installDeps && !await Directory('$root/node_modules').exists()) {
      buf.writeln('Installing dependencies (npm install)…');
      final inst = await _sandboxRun(
          'npm install', root, const Duration(seconds: 900));
      buf.writeln(_trimLog('${inst.stdout}\n${inst.stderr}'));
      if (!inst.success) {
        return ToolResult(
            output: '$buf\nnpm install FAILED (exit ${inst.exitCode}).',
            success: false);
      }
    }
    if (script == null) {
      buf.writeln(
          'No build/test script in package.json — dependency install only. Add a "build" or "test" script to verify more.');
      return ToolResult(output: buf.toString());
    }
    buf.writeln('Running npm run $script…');
    final res = await _sandboxRun(
        'npm run $script', root, const Duration(seconds: 1200));
    buf.writeln(_trimLog('${res.stdout}\n${res.stderr}'));
    buf.writeln('--- exit code: ${res.exitCode} ---');
    return ToolResult(
        output: buf.toString(),
        success: res.success,
        truncated: res.stdout.length + res.stderr.length > 12000);
  }

  Future<ToolResult> _verifyPython(String root, bool installDeps) async {
    final buf = StringBuffer('Python project verify.\n');
    if (installDeps && await File('$root/requirements.txt').exists()) {
      buf.writeln('Installing requirements…');
      final inst = await _sandboxRun('python3 -m pip install -r requirements.txt',
          root, const Duration(seconds: 900));
      buf.writeln(_trimLog('${inst.stdout}\n${inst.stderr}', max: 4000));
      if (!inst.success) {
        return ToolResult(
            output: '$buf\npip install FAILED (exit ${inst.exitCode}).',
            success: false);
      }
    }
    final res = await _sandboxRun(
        'python3 -m compileall -q .', root, const Duration(seconds: 300));
    buf.writeln(_trimLog('${res.stdout}\n${res.stderr}', max: 8000));
    buf.writeln('--- exit code: ${res.exitCode} ---');
    final ok = res.success;
    buf.writeln(ok
        ? 'All Python sources compile. (Runtime behavior is not covered — run the program to check behavior.)'
        : 'Python compilation FAILED — fix the reported files.');
    return ToolResult(output: buf.toString(), success: ok);
  }

  Future<ToolResult> _verifyFlutter(String root) async {
    final res = await _sandboxRun(
        'flutter analyze', root, const Duration(seconds: 900));
    final text = '${res.stdout}\n${res.stderr}';
    if (text.toLowerCase().contains('command not found') ||
        text.toLowerCase().contains('no such file')) {
      return ToolResult.error(
          'Flutter SDK is not available in the on-device runtime yet, so '
          'flutter analyze cannot run here. The project files were '
          'detected; report this limitation instead of claiming a pass.');
    }
    return ToolResult(
        output:
            'Flutter analyze:\n${_trimLog(text)}\n--- exit code: ${res.exitCode} ---',
        success: res.success);
  }

  Future<ToolResult> _verifyStatic(String root, List<String> paths) async {
    final entry = paths.contains('index.html')
        ? 'index.html'
        : paths.firstWhere(
            (p) => p.toLowerCase().endsWith('.html'),
            orElse: () => '',
          );
    if (entry.isEmpty) {
      return ToolResult.error('No HTML entry page found.');
    }
    final html = await File('$root/$entry').readAsString();
    final missing = <String>[];
    final refRe = RegExp(r'''(?:src|href)\s*=\s*["']([^"']+)["']''');
    for (final m in refRe.allMatches(html)) {
      final ref = (m.group(1) ?? '').trim();
      if (ref.isEmpty ||
          ref.startsWith('http://') ||
          ref.startsWith('https://') ||
          ref.startsWith('//') ||
          ref.startsWith('#') ||
          ref.startsWith('data:') ||
          ref.startsWith('mailto:')) {
        continue;
      }
      final clean = ref.split('?').first.split('#').first;
      if (clean.isEmpty) continue;
      if (!paths.contains(clean) && !await File('$root/$clean').exists()) {
        missing.add(clean);
      }
    }
    if (missing.isEmpty) {
      return ToolResult(
          output:
              'Static site verify passed: $entry found and every local asset reference resolves (${paths.length} files in workspace).');
    }
    return ToolResult(
      output:
          'Static site verify FAILED: $entry references missing local files: ${missing.join(', ')}. Create them or fix the references.',
      success: false,
    );
  }
}

/// Get all built-in build/verify tools.
List<Tool> buildTools() => [
      DetectProjectTool(),
      BuildApkTool(),
      VerifyProjectTool(),
    ];

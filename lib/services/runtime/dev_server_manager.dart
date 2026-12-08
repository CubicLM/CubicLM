/// Long-running dev-server manager (GetxService).
///
/// Real pipeline for framework projects:
///   Node probe → npm install (if node_modules missing) — or
///   pip install -r requirements.txt for Python → spawn
///   `npm run dev -- --host 127.0.0.1 --port <free>` → parse the actual
///   `Local: http://…` URL from stdout (never assume 5173) → HTTP
///   health-check → hand the URL to Preview.
///
/// One server per project (reused, never duplicated). Servers are
/// stopped explicitly or with [stopAll].
library;

import 'dart:async';
import 'dart:io';

import 'package:get/get.dart';
import 'package:http/http.dart' as http;

import 'dev_url_parser.dart';
import 'framework_runtime.dart';
import 'process_runner.dart';
import 'project_detector.dart';
import 'proot_process_runner.dart';
import 'runtime_manager.dart';

/// Machine-readable dev-server failure.
class DevServerException implements Exception {
  /// e.g. 'node-missing', 'install-failed', 'start-timeout', 'unhealthy'.
  final String code;
  final String message;

  const DevServerException(this.code, this.message);

  @override
  String toString() => message;
}

/// A running dev server for one project.
class DevServerSession {
  final String projectId;
  final ProjectKind kind;
  final ProcessSession proc;
  final String url;
  final DateTime startedAt;
  final List<String> recentLogs;

  DevServerSession({
    required this.projectId,
    required this.kind,
    required this.proc,
    required this.url,
    required this.startedAt,
    List<String>? recentLogs,
  }) : recentLogs = recentLogs ?? [];

  /// Actual port parsed from the live URL (never assumed).
  int? get port => parseDevServerPort(url);

  /// Framework adapter driving this session.
  FrameworkRuntime get runtime => runtimeFor(kind);
}

class DevServerManager extends GetxService {
  final _sessions = <String, DevServerSession>{};

  @override
  void onInit() {
    super.onInit();
    try {
      Get.find<RuntimeManager>().registerRunner('dev-servers', () {
        if (_sessions.isEmpty) return '';
        return _sessions.values
            .map((s) =>
                '• ${s.runtime.label} dev server ${s.url} (project ${s.projectId})')
            .join('\n');
      });
    } catch (_) {}
  }

  /// Active servers (projectId → session).
  Map<String, DevServerSession> get sessions => Map.unmodifiable(_sessions);

  DevServerSession? sessionFor(String projectId) => _sessions[projectId];

  bool isRunning(String projectId) => _sessions.containsKey(projectId);

  /// Start (or reuse) the dev server for [projectId].
  ///
  /// [workDir] is the SHARED project workspace dir — the same files the
  /// AI agent writes, so `npm install` sees exactly those files.
  /// All progress streams through [onLog] for the terminal UI.
  /// [onUnexpectedExit] fires only when the process dies on its own
  /// (explicit [stop] deregisters first, so it never false-fires).
  Future<DevServerSession> start({
    required String projectId,
    required String workDir,
    required ProjectKind kind,
    required void Function(String line) onLog,
    void Function(String projectId, int exitCode)? onUnexpectedExit,
  }) async {
    final existing = _sessions[projectId];
    if (existing != null) {
      onLog('↻ reusing running dev server ${existing.url}');
      return existing;
    }
    if (!ProcessRunner.isSupported) {
      throw const DevServerException(
          'unsupported-platform', 'Local processes are unavailable on Web builds.');
    }
    final adapter = runtimeFor(kind);
    final tool = await _resolveTool(adapter.tool, workDir);

    await _ensureDeps(
        npm: tool.executable,
        useProot: tool.useProot,
        workDir: workDir,
        onLog: onLog,
        isNode: adapter.tool == 'node');
    await _ensurePipDeps(
        python: tool.executable,
        useProot: tool.useProot,
        workDir: workDir,
        onLog: onLog,
        isPython: adapter.tool == 'python');

    final port = await _freePort();
    final args = adapter.devArgsFor(workDir, port);
    onLog('> ${tool.executable} ${args.join(' ')}  (${adapter.label}${tool.useProot ? ' · PRoot' : ''})');
    ProcessSession proc;
    try {
      proc = await _spawn(
        executable: tool.executable,
        args: args,
        useProot: tool.useProot,
        workDir: workDir,
        label: '${adapter.label} dev',
      );
    } catch (e) {
      throw DevServerException('spawn-failed', 'Could not start dev server: $e');
    }

    final logs = <String>[];
    void keep(String line) {
      logs.add(line);
      if (logs.length > 300) logs.removeAt(0);
      onLog(line);
    }

    final sub1 = proc.stdoutLines.listen(keep);
    final sub2 = proc.stderrLines.listen(keep);

    try {
      final url = await _waitForUrl(logs,
          timeout: const Duration(seconds: 180));
      if (url == null) {
        await _killQuietly(proc);
        throw const DevServerException('start-timeout',
            'Dev server printed no Local URL within 180s — see terminal log.');
      }
      final healthy = await _waitHealthy(url);
      if (!healthy) {
        await _killQuietly(proc);
        throw DevServerException('unhealthy',
            'Dev server printed $url but it never answered HTTP — see terminal log.');
      }
      final session = DevServerSession(
        projectId: projectId,
        kind: kind,
        proc: proc,
        url: url,
        startedAt: DateTime.now(),
        recentLogs: logs,
      );
      _sessions[projectId] = session;
      // Detach listeners (session streams stay live for log viewers).
      unawaited(sub1.cancel());
      unawaited(sub2.cancel());
      // Crash watcher (§18 RUNTIME_CRASHED): unexpected death drops
      // the session so Preview never points at a dead port.
      unawaited(proc.exitCode.then((code) {
        if (_sessions[projectId]?.proc == proc) {
          _sessions.remove(projectId);
          try {
            onUnexpectedExit?.call(projectId, code);
          } catch (_) {}
        }
      }));
      onLog('✓ dev server live at $url');
      return session;
    } catch (e) {
      try {
        await sub1.cancel();
      } catch (_) {}
      try {
        await sub2.cancel();
      } catch (_) {}
      if (e is DevServerException) rethrow;
      await _killQuietly(proc);
      throw DevServerException('start-failed', 'Dev server failed: $e');
    }
  }

  /// Stop one project's server (no-op when absent). Never throws.
  Future<void> stop(String projectId) async {
    final s = _sessions.remove(projectId);
    if (s == null) return;
    await _killQuietly(s.proc);
  }

  /// Stop everything (app lifecycle). Never throws.
  Future<void> stopAll() async {
    final ids = _sessions.keys.toList();
    for (final id in ids) {
      await stop(id);
    }
  }

  // ── internals ──

  Future<void> _ensureDeps({
    required String npm,
    required bool useProot,
    required String workDir,
    required void Function(String line) onLog,
    required bool isNode,
  }) async {
    if (!isNode) return; // PHP/Python sites need no npm install
    final pkg = File('$workDir/package.json');
    if (!await pkg.exists()) return; // nothing to install
    final modules = Directory('$workDir/node_modules');
    if (await modules.exists()) {
      onLog('✓ node_modules present — skipping install');
      return;
    }
    onLog('> npm install  (first run — downloads dependencies…)');
    ProcessSession proc;
    try {
      proc = await _spawn(
        executable: npm,
        args: const ['install', '--no-audit', '--no-fund'],
        useProot: useProot,
        workDir: workDir,
        label: 'npm install',
      );
    } catch (e) {
      throw DevServerException(
          'install-spawn-failed', 'Could not run npm install: $e');
    }
    final sub1 = proc.stdoutLines.listen(onLog);
    final sub2 = proc.stderrLines.listen(onLog);
    int code;
    try {
      code = await proc.exitCode
          .timeout(const Duration(minutes: 10), onTimeout: () => -1);
    } finally {
      try {
        await sub1.cancel();
      } catch (_) {}
      try {
        await sub2.cancel();
      } catch (_) {}
    }
    if (code == -1) {
      await _killQuietly(proc);
      throw const DevServerException('install-timeout',
          'npm install timed out after 10 minutes — check network and retry.');
    }
    if (code != 0) {
      throw DevServerException('install-failed',
          'npm install failed (exit $code) — see terminal log above.');
    }
    onLog('✓ dependencies installed');
  }

  /// Flask/Python projects: install `requirements.txt` the first time
  /// (mirrors the npm flow). Skipped when the file is absent/empty,
  /// and when a hash marker beside it matches the current contents —
  /// so repeat previews start instantly and offline-safe. Without
  /// this, `python -m flask` dies with "No module named flask" and
  /// the preview only fails after the 180s start timeout.
  Future<void> _ensurePipDeps({
    required String python,
    required bool useProot,
    required String workDir,
    required void Function(String line) onLog,
    required bool isPython,
  }) async {
    if (!isPython) return; // Node/PHP flows handle their own deps
    final req = File('$workDir/requirements.txt');
    if (!await req.exists()) return; // nothing to install
    String content;
    try {
      content = await req.readAsString();
    } catch (_) {
      return;
    }
    if (content.trim().isEmpty) return;
    final marker = File('$workDir/.cubiclm-pip-${_requirementsHash(content)}');
    if (await marker.exists()) {
      onLog('✓ Python requirements already installed — skipping pip');
      return;
    }
    onLog('> pip install -r requirements.txt  (first run — downloads packages…)');
    ProcessSession proc;
    try {
      proc = await _spawn(
        executable: python,
        args: const ['-m', 'pip', 'install', '-r', 'requirements.txt'],
        useProot: useProot,
        workDir: workDir,
        label: 'pip install',
      );
    } catch (e) {
      throw DevServerException(
          'pip-install-spawn-failed', 'Could not run pip install: $e');
    }
    final sub1 = proc.stdoutLines.listen(onLog);
    final sub2 = proc.stderrLines.listen(onLog);
    int code;
    try {
      code = await proc.exitCode
          .timeout(const Duration(minutes: 10), onTimeout: () => -1);
    } finally {
      try {
        await sub1.cancel();
      } catch (_) {}
      try {
        await sub2.cancel();
      } catch (_) {}
    }
    if (code == -1) {
      await _killQuietly(proc);
      throw const DevServerException('pip-install-timeout',
          'pip install timed out after 10 minutes — check network and retry.');
    }
    if (code != 0) {
      throw DevServerException('pip-install-failed',
          'pip install failed (exit $code) — see terminal log above.');
    }
    try {
      await marker.writeAsString(content);
    } catch (_) {}
    onLog('✓ Python packages installed');
  }

  /// Stable short hash of a requirements file (djb2) for the pip
  /// marker filename. Pure — changing any requirement busts the
  /// marker and reinstalls.
  static String _requirementsHash(String s) {
    var h = 5381;
    for (final u in s.codeUnits) {
      h = ((h << 5) + h + u) & 0x7fffffff;
    }
    return h.toRadixString(16);
  }

  /// Resolve the executable for a framework's tool, preferring host
  /// binaries and falling back to the PRoot runtime on Android.
  Future<_ToolChoice> _resolveTool(String tool, String workDir) async {
    if (tool == 'node') {
      final rt = Get.find<RuntimeManager>();
      final st = await rt.refresh();
      if (st.nodeAvailable && st.npmPath != null) {
        return _ToolChoice(st.npmPath!, false);
      }
      if (await ProotProcessRunner.isAvailable()) {
        return const _ToolChoice('npm', true);
      }
      throw DevServerException('node-missing', st.missingGuidance());
    }
    final candidates =
        tool == 'php' ? const ['php'] : const ['python3', 'python'];
    for (final name in candidates) {
      final path = await ProcessRunner.resolveExecutable(name);
      if (path != null) return _ToolChoice(path, false);
    }
    if (await ProotProcessRunner.isAvailable()) {
      return _ToolChoice(tool == 'php' ? 'php' : 'python3', true);
    }
    throw DevServerException('$tool-missing',
        'No $tool runtime found. Install it in Toolkit → Runtime & Toolchains, or export the project and run it where $tool exists.');
  }

  /// Spawn a command on the host or inside PRoot, with identical streaming.
  Future<ProcessSession> _spawn({
    required String executable,
    required List<String> args,
    required bool useProot,
    required String workDir,
    required String label,
  }) {
    if (useProot) {
      final command = [executable, ...args].map(_shQuote).join(' ');
      return ProotProcessRunner.startSession(
          command: command, workDir: workDir, commandLabel: label);
    }
    return ProcessRunner.startSession(executable, args,
        workingDirectory: workDir, commandLabel: label);
  }

  static String _shQuote(String arg) {
    if (arg.isEmpty) return "''";
    if (RegExp(r'^[A-Za-z0-9_./:=@+-]+$').hasMatch(arg)) return arg;
    return "'${arg.replaceAll("'", r"'\''")}'";
  }

  /// Run a short-lived tool command (npm update, pip upgrade…) inside
  /// a project directory through the same host/PRoot resolution as
  /// dev servers. Returns the exit code (-1 on timeout).
  Future<int> runToolCommand({
    required String workDir,
    required String tool,
    required List<String> args,
    required void Function(String line) onLog,
  }) async {
    final choice = await _resolveTool(tool, workDir);
    onLog('> ${choice.executable} ${args.join(' ')}');
    final proc = await _spawn(
      executable: choice.executable,
      args: args,
      useProot: choice.useProot,
      workDir: workDir,
      label: '${choice.executable} ${args.isEmpty ? '' : args.first}',
    );
    final sub1 = proc.stdoutLines.listen(onLog);
    final sub2 = proc.stderrLines.listen(onLog);
    try {
      final code = await proc.exitCode
          .timeout(const Duration(minutes: 5), onTimeout: () => -1);
      if (code == -1) await _killQuietly(proc);
      return code;
    } finally {
      try {
        await sub1.cancel();
      } catch (_) {}
      try {
        await sub2.cancel();
      } catch (_) {}
    }
  }

  /// Production-build a framework project and return the directory that
  /// can be served statically (dist/build/out/.output/public).
  Future<String> buildForPreview({
    required String workDir,
    required ProjectKind kind,
    required void Function(String line) onLog,
  }) async {
    final adapter = runtimeFor(kind);
    if (adapter.staticOutputDir == null) {
      throw DevServerException('no-static-export',
          '${adapter.label} has no static export — use the dev server instead.');
    }
    final tool = await _resolveTool(adapter.tool, workDir);
    await _ensureDeps(
        npm: tool.executable,
        useProot: tool.useProot,
        workDir: workDir,
        onLog: onLog,
        isNode: adapter.tool == 'node');
    final args = adapter.buildArgs();
    onLog('> ${tool.executable} ${args.join(' ')} (production build)');
    final proc = await _spawn(
      executable: tool.executable,
      args: args,
      useProot: tool.useProot,
      workDir: workDir,
      label: '${adapter.label} build',
    );
    final sub1 = proc.stdoutLines.listen(onLog);
    final sub2 = proc.stderrLines.listen(onLog);
    int code;
    try {
      code = await proc.exitCode
          .timeout(const Duration(minutes: 10), onTimeout: () => -1);
    } finally {
      try {
        await sub1.cancel();
      } catch (_) {}
      try {
        await sub2.cancel();
      } catch (_) {}
    }
    if (code == -1) {
      await _killQuietly(proc);
      throw const DevServerException('build-timeout',
          'Production build timed out after 10 minutes.');
    }
    if (code != 0) {
      throw DevServerException('build-failed',
          'Production build failed (exit $code) — see the log above.');
    }

    final candidates = <String>[
      adapter.staticOutputDir!,
      'dist',
      'build',
      'out',
      '.output/public',
    ];
    for (final rel in candidates) {
      final dir = Directory('$workDir/$rel');
      if (!await dir.exists()) continue;
      if (rel == 'dist') {
        // Angular emits dist/<project-name>; unwrap that single child.
        final children =
            await dir.list().where((e) => e is Directory).toList();
        if (children.length == 1 &&
            !await File('${dir.path}/index.html').exists()) {
          return children.first.path;
        }
      }
      return dir.path;
    }
    throw const DevServerException('no-static-output',
        'Build finished but no static output folder was found - use the dev server instead.');
  }

  Future<int> _freePort() async {
    ServerSocket? s;
    try {
      s = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      return s.port;
    } finally {
      try {
        await s?.close();
      } catch (_) {}
    }
  }

  Future<String?> _waitForUrl(List<String> logs,
      {required Duration timeout}) async {
    final deadline = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(deadline)) {
      final url = parseDevServerUrl(logs.join('\n'));
      if (url != null) return url;
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
    return parseDevServerUrl(logs.join('\n'));
  }

  Future<bool> _waitHealthy(String url) async {
    // First compiles are slow on-device (Next/Angular/Nuxt can take
    // 30-90s in PRoot before the first 200). A 15s window killed
    // healthy Next servers mid-compile — probe patiently instead:
    // each GET either succeeds once ready or times out harmlessly
    // while the server keeps compiling.
    final deadline = DateTime.now().add(const Duration(seconds: 150));
    while (DateTime.now().isBefore(deadline)) {
      try {
        final r = await http
            .get(Uri.parse(url))
            .timeout(const Duration(seconds: 10));
        if (r.statusCode < 500) return true;
      } catch (_) {}
      await Future<void>.delayed(const Duration(milliseconds: 1000));
    }
    return false;
  }

  Future<void> _killQuietly(ProcessSession proc) async {
    try {
      await proc.kill();
      await proc.exitCode.timeout(const Duration(seconds: 5));
    } catch (_) {
      try {
        await proc.kill(true);
      } catch (_) {}
    }
  }
}

/// Resolved executable + whether it must run inside the PRoot guest.
class _ToolChoice {
  final String executable;
  final bool useProot;
  const _ToolChoice(this.executable, this.useProot);
}

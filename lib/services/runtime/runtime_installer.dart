/// CubicLM Runtime Toolchain Installer — downloads, verifies and extracts
/// the on-device Linux runtime + opt-in stacks (GetxService).
///
/// Mirrors the reference app's toolchain setup as our own cross-platform
/// implementation:
/// - Catalog: [ToolchainCatalog] (core Ubuntu rootfs + node/python/
///   android/cpp/php overlays, self-hostable base URL).
/// - Download: HTTP Range resume into `.part` files with progress.
/// - Verify: SHA-256 from the catalog or a `<file>.sha256` sidecar.
/// - Extract: system `tar -tzf` listing validated with
///   [ToolchainCatalog.unsafeMemberReason] (traversal guard that
///   understands symlinks), then `tar -xzf`.
/// - State: per-stack observables + Hive persistence + marker files.
/// - Keep-alive: `com.cubiclm.app/runtime` channel holds a foreground
///   service + wakelock during long installs (Android; no-op elsewhere).
///
/// When the core marker + `usr/bin/bash` exist, the native `proot`
/// channel reports ready and [SandboxManager] auto-switches the terminal
/// and agent shell into isolated Ubuntu — no caller changes.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:path_provider/path_provider.dart';

import '../hive_service.dart';
import '../app_log_service.dart';
import '../screen_capture_service.dart';
import '../sandbox/sandbox_manager.dart';
import 'guest_rootfs.dart';
import 'toolchain_catalog.dart';

/// Live install status of one stack (bound by the setup UI).
class StackStatus {
  final ToolchainState state;
  final double fraction;
  final int downloadedBytes;
  final int totalBytes;
  final String line;
  final String? error;

  const StackStatus({
    this.state = ToolchainState.unknown,
    this.fraction = 0,
    this.downloadedBytes = 0,
    this.totalBytes = -1,
    this.line = '',
    this.error,
  });

  StackStatus copyWith({
    ToolchainState? state,
    double? fraction,
    int? downloadedBytes,
    int? totalBytes,
    String? line,
    String? error,
  }) =>
      StackStatus(
        state: state ?? this.state,
        fraction: fraction ?? this.fraction,
        downloadedBytes: downloadedBytes ?? this.downloadedBytes,
        totalBytes: totalBytes ?? this.totalBytes,
        line: line ?? this.line,
        error: error,
      );
}

/// Toolchain bundle installer (registered in main deferred init).
class RuntimeInstaller extends GetxService {
  static const _channel = MethodChannel('com.cubiclm.app/runtime');
  static const _kInstalledKey = 'runtime_installed_stacks_v1';
  static const _kBaseUrlKey = 'runtime_base_url';

  /// Observable status per stack id.
  final statuses = <ToolchainId, StackStatus>{}.obs;

  /// Host-mode toolchains found on PATH (desktop). Maps a stack to the
  /// version line it reported, e.g. `v22.11.0`.
  final hostVersions = <ToolchainId, String>{}.obs;

  /// Overall busy flag (one install at a time, like the CLI queue).
  final busy = false.obs;

  String _root = '';
  bool _cancelRequested = false;

  /// FIFO install queue: installs run one at a time in the background
  /// so users can queue several toolchains without babysitting them.
  final List<ToolchainId> _queue = [];
  bool _processing = false;
  ToolchainId? _current;

  bool get isQueued => _queue.isNotEmpty;

  /// True on Windows/macOS/Linux — the PRoot rootfs cannot run there,
  /// so stacks are satisfied by system toolchains instead.
  static bool get hostModeSupported => !kIsWeb && !Platform.isAndroid;

  Future<RuntimeInstaller> init() async {
    for (final s in ToolchainCatalog.stacks()) {
      statuses[s.id] = const StackStatus();
    }
    await detectHost();
    await refresh();
    await _reportRuntimeRoot();
    return this;
  }

  HiveService? get _hive =>
      Get.isRegistered<HiveService>() ? Get.find<HiveService>() : null;

  // ── Paths ──────────────────────────────────────────────────────────

  Future<String> get _runtimeRoot async {
    if (_root.isNotEmpty) return _root;
    final base = await getApplicationSupportDirectory();
    _root = '${base.path}/runtime';
    return _root;
  }

  /// Public probe for shell sessions: the runtime root when the core
  /// stack is installed and runnable, else null. Never throws.
  Future<String?> runtimeRootPath() async {
    try {
      final root = await _runtimeRoot;
      final ok = await _isStackReady(ToolchainId.core);
      return ok ? root : null;
    } catch (_) {
      return null;
    }
  }

  Future<Directory> get _cacheDir async =>
      Directory('${await _runtimeRoot}/cache')..createSync(recursive: true);

  Future<Directory> get _rootfsDir async =>
      Directory('${await _runtimeRoot}/ubuntu');

  String _markerFor(ToolchainId id) => '$_root/.ready-${id.name}';

  String get baseUrl =>
      _hive?.getSetting<String>(_kBaseUrlKey) ??
      ToolchainCatalog.defaultBaseUrl;

  /// Runtime tree root (`.../runtime`), empty until first probe.
  String get rootPath => _root;

  /// Total on-disk size of the runtime tree in bytes (0 absent).
  /// Manual stack walk: one unreadable subdir (gradle locks,
  /// sockets) must not abort the whole measurement.
  Future<int> runtimeSizeBytes() async {
    try {
      final root = await _runtimeRoot;
      final start = Directory(root);
      if (!await start.exists()) return 0;
      var total = 0;
      final stack = <Directory>[start];
      while (stack.isNotEmpty) {
        final dir = stack.removeLast();
        List<FileSystemEntity> entries;
        try {
          entries = await dir.list(followLinks: false).toList();
        } catch (_) {
          continue;
        }
        for (final e in entries) {
          if (e is File) {
            try {
              total += await e.length();
            } catch (_) {}
          } else if (e is Directory) {
            stack.add(e);
          }
        }
      }
      return total;
    } catch (_) {
      return 0;
    }
  }

  Future<void> setBaseUrl(String url) async {
    try {
      await _hive?.setSetting(_kBaseUrlKey, url.trim());
    } catch (_) {}
  }

  // ── State ──────────────────────────────────────────────────────────

  /// Re-probe marker files → statuses. Call on start + after changes.
  Future<void> refresh() async {
    if (kIsWeb) return;
    try {
      await _runtimeRoot;
      for (final s in ToolchainCatalog.stacks()) {
        final installed = await _isStackReady(s.id);
        final host = hostVersions[s.id];
        final ready = installed || host != null;
        final cur = statuses[s.id] ?? const StackStatus();
        // Never clobber an in-flight state.
        if (cur.state == ToolchainState.downloading ||
            cur.state == ToolchainState.verifying ||
            cur.state == ToolchainState.extracting) {
          continue;
        }
        statuses[s.id] = cur.copyWith(
          state: ready ? ToolchainState.ready : ToolchainState.notInstalled,
          line: host != null ? 'Host toolchain: $host' : cur.line,
          error: null,
        );
      }
      // Self-heal known Android build-tools breakage on existing
      // installs (x86_64 binaries in 34.0.0 + unseeded 34.0.3
      // metadata) without forcing a 370MB reinstall.
      if (!kIsWeb && await _isStackReady(ToolchainId.android)) {
        await repairAndroidTools();
      }
    } catch (_) {}
  }

  /// Probe the host PATH for desktop toolchains (Windows/macOS/Linux).
  /// The PRoot rootfs is ARM64-only, so on desktop the stacks are
  /// satisfied by what is already installed — no download involved.
  Future<void> detectHost() async {
    if (!hostModeSupported) return;
    final found = <ToolchainId, String>{};
    for (final entry in ToolchainCatalog.hostProbes.entries) {
      final version = await _probeFirst(entry.value);
      if (version == null) continue;
      final extras = <String>[];
      for (final companion
          in ToolchainCatalog.hostCompanions[entry.key] ?? const <String>[]) {
        final v = await _probeBinary(companion);
        if (v != null) extras.add('$companion ${_short(v)}');
      }
      found[entry.key] =
          extras.isEmpty ? version : '$version · ${extras.join(' · ')}';
    }
    hostVersions.assignAll(found);
  }

  Future<String?> _probeFirst(List<String> bins) async {
    for (final bin in bins) {
      final v = await _probeBinary(bin);
      if (v != null) return v;
    }
    return null;
  }

  Future<String?> _probeBinary(String bin) async {
    try {
      final r = await Process.run(
        bin,
        ['--version'],
        runInShell: true,
      ).timeout(const Duration(seconds: 6));
      final out = '${r.stdout}\n${r.stderr}'.trim();
      if (out.isEmpty) return r.exitCode == 0 ? bin : null;
      final first = out.split('\n').first.trim();
      return first.isEmpty ? bin : _short(first);
    } catch (_) {
      return null;
    }
  }

  String _short(String line) =>
      line.length > 46 ? '${line.substring(0, 46)}…' : line;

  Future<bool> _isStackReady(ToolchainId id) async {
    try {
      if (!File(_markerFor(id)).existsSync()) return false;
      if (id == ToolchainId.core) {
        // Bash proves the rootfs extracted; the loader link and proot
        // binaries prove the native exec path survives packaging. A stale
        // non-usrmerged `lib/` directory from an older rootfs is repaired
        // here so upgrading in place does not leave bash unexecutable.
        final merged = await ensureGuestUsrMerge('$_root/ubuntu');
        return merged &&
            File('$_root/ubuntu/usr/bin/bash').existsSync() &&
            File('$_root/bin/proot').existsSync() &&
            File('$_root/libexec/proot/loader').existsSync();
      }
      // Anchor check catches half-extracted overlays (and the old
      // `ubuntu/ubuntu` nesting bug) instead of trusting the marker.
      final anchors = _anchorsFor(id);
      return anchors.every((a) => File('$_root/ubuntu/$a').existsSync());
    } catch (_) {
      return false;
    }
  }

  /// Real files that prove an overlay was extracted to the right place
  /// inside the rootfs. Python needs its shared libraries too: they live
  /// under `lib/`, which only resolves into usr/lib when the rootfs is
  /// usr-merged.
  static List<String> _anchorsFor(ToolchainId id) => switch (id) {
        ToolchainId.core => const [],
        ToolchainId.node => const ['usr/local/bin/node'],
        ToolchainId.python => const [
            'usr/local/bin/python3.12',
            'usr/local/lib/python3.12/site-packages/pip/__init__.py',
          ],
        ToolchainId.android => const ['usr/lib/jvm/temurin-17/bin/java'],
        ToolchainId.cpp => const ['usr/bin/gcc'],
        ToolchainId.php => const ['usr/local/bin/php'],
        ToolchainId.go => const ['usr/local/go/bin/go'],
        ToolchainId.rust => const [
            'usr/local/bin/cargo',
            'usr/local/bin/rustc',
          ],
        ToolchainId.bun => const ['usr/local/bin/bun'],
        ToolchainId.ruby => const ['usr/bin/ruby'],
        ToolchainId.sqlite => const ['usr/bin/sqlite3'],
        ToolchainId.ffmpeg => const ['usr/local/bin/ffmpeg'],
      };

  /// True when the isolated Ubuntu runtime can execute commands.
  Future<bool> get isCoreReady async {
    if (kIsWeb) return false;
    try {
      await _runtimeRoot;
      return await _isStackReady(ToolchainId.core);
    } catch (_) {
      return false;
    }
  }

  /// Preflight warnings for installing [id]. Empty = good to go.
  /// Core needs Android + ARM64 (proot + rootfs are ARM64-only).
  Future<List<String>> preflight(ToolchainId id) async {
    final warnings = <String>[];
    if (kIsWeb) {
      return ['Toolchain install needs Android or desktop.'];
    }
    if (hostModeSupported) {
      // Desktop never downloads the ARM64 rootfs; it uses PATH tools.
      if (hostVersions[id] != null) return warnings;
      return [
        'Desktop uses your system toolchain instead of the ARM64 bundle. '
            '${_hostHint(id)} was not found on PATH — install it with your '
            'package manager, then reopen this page.',
      ];
    }
    if (id == ToolchainId.core && !Platform.isAndroid) {
      warnings.add('Core Ubuntu runtime needs Android (PRoot).');
    }
    if (id == ToolchainId.core && Platform.isAndroid) {
      final abi = await _androidAbi();
      if (abi.isNotEmpty && !abi.contains('arm64')) {
        warnings.add('Core runtime needs an ARM64 device (found $abi).');
      }
    }
    final stack = ToolchainCatalog.stackOf(id);
    if (stack.needsCore && !await isCoreReady) {
      warnings.add('Install the Core Ubuntu runtime first.');
    }
    // Free-space guard: bundles extract to several times their
    // download size; a full disk mid-extract corrupts the stack.
    try {
      final info = await ScreenCaptureService.deviceInfo();
      final free = (info['freeStorageBytes'] as num?)?.toDouble() ?? 0;
      final needMb = switch (id) {
        ToolchainId.core => 1200,
        ToolchainId.android => 1800,
        ToolchainId.node => 500,
        ToolchainId.python => 400,
        ToolchainId.cpp => 600,
        ToolchainId.php => 300,
        _ => 500,
      };
      if (free > 0 && free < needMb * 1024 * 1024 * 1.2) {
        warnings.add(
            'Low storage: ${ToolchainCatalog.formatBytes(free)} free, '
            'this install needs ~${needMb}MB. Free space, then retry.');
      }
    } catch (_) {}
    return warnings;
  }

  String _hostHint(ToolchainId id) => switch (id) {
        ToolchainId.core => 'bash',
        ToolchainId.node => 'Node.js',
        ToolchainId.python => 'Python 3',
        ToolchainId.android => 'a JDK (javac)',
        ToolchainId.cpp => 'GCC/Clang',
        ToolchainId.php => 'PHP',
        ToolchainId.go => 'Go',
        ToolchainId.rust => 'Rust (cargo)',
        ToolchainId.bun => 'Bun',
        ToolchainId.ruby => 'Ruby',
        ToolchainId.sqlite => 'SQLite',
        ToolchainId.ffmpeg => 'FFmpeg',
      };

  Future<String> _androidAbi() async {
    try {
      final r = await Process.run(
        'getprop',
        ['ro.product.cpu.abi'],
        runInShell: false,
      ).timeout(const Duration(seconds: 5));
      return (r.stdout ?? '').toString().trim();
    } catch (_) {
      return '';
    }
  }

  // ── Install / remove ───────────────────────────────────────────────

  /// Runtime-lane logging: trail every install/remove, warning row only
  /// on failure. Never throws.
  void _rtLog(String message, {bool warn = false, Object? details}) {
    try {
      AppLogService.trailAction(message);
      if (warn && Get.isRegistered<AppLogService>()) {
        Get.find<AppLogService>().warning(
          message,
          details: details,
          category: LogCategory.runtime,
        );
      }
    } catch (_) {}
  }

  /// Install [id] (all its bundles in order). When another install is
  /// running, [id] is queued FIFO and null is returned immediately —
  /// the queue drains in the background. Returns an error string only
  /// for immediate validation failures; per-stack errors land in
  /// [statuses] when their turn runs. Never throws.
  Future<String?> install(ToolchainId id) async {
    if (kIsWeb) return 'Toolchain install needs Android or desktop.';
    final stack = ToolchainCatalog.stackOf(id);
    if (!stack.available) {
      return 'This stack is not published yet — coming soon.';
    }
    final blocks = await preflight(id);
    if (blocks.isNotEmpty) return blocks.join('\n');
    if (_processing || busy.value) {
      if (!_queue.contains(id) && _current != id) {
        _queue.add(id);
        _set(id,
            state: ToolchainState.queued, line: 'Queued — waiting…');
      }
      return null;
    }
    return _runQueue(id);
  }

  Future<String?> _runQueue(ToolchainId first) async {
    _processing = true;
    busy.value = true;
    _cancelRequested = false;
    await _setKeepAlive(true);
    String? lastErr;
    try {
      ToolchainId? cur = first;
      while (cur != null) {
        _current = cur;
        lastErr = await _installOne(cur);
        cur = _queue.isEmpty ? null : _queue.removeAt(0);
        if (cur != null) _cancelRequested = false;
      }
      return lastErr;
    } finally {
      _processing = false;
      _current = null;
      busy.value = false;
      await _setKeepAlive(false);
    }
  }

  /// Remove [id] from the pending queue (no-op if not queued).
  void dequeue(ToolchainId id) {
    if (_queue.remove(id)) {
      _set(id, state: ToolchainState.notInstalled, line: 'Cancelled.');
    }
  }

  Future<String?> _installOne(ToolchainId id) async {
    final stack = ToolchainCatalog.stackOf(id);
    _cancelRequested = false;
    _rtLog('runtime install ${id.name} started');
    try {
      for (final bundle in stack.bundles) {
        final err = await _installBundle(id, bundle);
        if (err != null) {
          _set(id, state: ToolchainState.failed, error: err);
          _rtLog('runtime install ${id.name} failed', warn: true, details: err);
          return err;
        }
        if (_cancelRequested) {
          _set(id, state: ToolchainState.notInstalled, line: 'Cancelled.');
          AppLogService.trailAction('runtime install ${id.name} cancelled');
          return 'Cancelled.';
        }
      }
      await _writeMarker(id, stack.bundles.map((b) => b.version).join(','));
      if (id == ToolchainId.android) await repairAndroidTools();
      await _persistInstalled();
      _set(id, state: ToolchainState.ready, fraction: 1, line: 'Ready.');
      AppLogService.trailAction('runtime install ${id.name} ready');
      await _refreshSandbox();
      return null;
    } catch (e) {
      _set(id, state: ToolchainState.failed, error: '$e');
      return '$e';
    }
  }

  /// Cancel the in-flight install and clear the pending queue
  /// (checked between bundles/chunks).
  void cancel() {
    _cancelRequested = true;
    for (final id in _queue) {
      _set(id, state: ToolchainState.notInstalled, line: 'Cancelled.');
    }
    _queue.clear();
  }

  /// Remove [id]. Core removal wipes the whole runtime tree (overlays live
  /// inside it); other stacks drop their marker for a clean reinstall.
  /// Never throws.
  Future<void> remove(ToolchainId id) async {
    if (_queue.contains(id)) {
      dequeue(id);
      return;
    }
    if (busy.value) return;
    try {
      await _runtimeRoot;
      if (id == ToolchainId.core) {
        final dir = Directory(_root);
        if (await dir.exists()) await dir.delete(recursive: true);
      } else {
        final m = File(_markerFor(id));
        if (await m.exists()) await m.delete();
      }
      await _persistInstalled();
      await refresh();
      await _refreshSandbox();
      AppLogService.trailAction('runtime ${id.name} removed');
    } catch (_) {}
  }

  /// ELF e_machine (18) of [f], or -1 when unreadable. 183 =
  /// AArch64, 62 = x86-64.
  Future<int> _elfMachine(File f) async {
    try {
      final raf = await f.open();
      try {
        await raf.setPosition(18);
        final b = await raf.read(2);
        return b.length == 2 ? b[0] + b[1] * 256 : -1;
      } finally {
        await raf.close();
      }
    } catch (_) {
      return -1;
    }
  }

  /// Repairs the Android stack's build-tools in place (host-side
  /// file ops, no guest shell): copies the arm64 binaries from
  /// 34.0.3 over the x86_64 ones shipped in 34.0.0, and seeds
  /// 34.0.3's source.properties/package.xml metadata so AGP can
  /// discover that revision. Idempotent; also runs automatically
  /// from [refresh] and after fresh installs. Returns a human
  /// summary, or an error string. [rootOverride] is for tests.
  Future<String?> repairAndroidTools({String? rootOverride}) async {
    if (kIsWeb) return 'Not available on web.';
    try {
      final root = rootOverride ?? await _runtimeRoot;
      final bt = Directory('$root/ubuntu/opt/android/build-tools');
      if (!await bt.exists()) {
        return 'Android build-tools not found — install the '
            'Android stack first.';
      }
      final patched = <String>[];
      for (final name in [
        'aapt',
        'aapt2',
        'aidl',
        'dexdump',
        'split-select',
        'zipalign',
      ]) {
        final src = File('${bt.path}/34.0.3/$name');
        final dst = File('${bt.path}/34.0.0/$name');
        if (!await src.exists() || !await dst.exists()) continue;
        if (await _elfMachine(dst) == 183) continue;
        await dst.writeAsBytes(await src.readAsBytes(), flush: true);
        patched.add(name);
      }
      var seeded = false;
      final sp300 = File('${bt.path}/34.0.3/source.properties');
      final sp200 = File('${bt.path}/34.0.0/source.properties');
      if (!await sp300.exists() && await sp200.exists()) {
        final txt = (await sp200.readAsString()).replaceAll(
          RegExp(r'^Pkg\.Revision=.*$', multiLine: true),
          'Pkg.Revision=34.0.3',
        );
        await sp300.writeAsString(txt, flush: true);
        seeded = true;
      }
      final px300 = File('${bt.path}/34.0.3/package.xml');
      final px200 = File('${bt.path}/34.0.0/package.xml');
      if (!await px300.exists() && await px200.exists()) {
        final txt = (await px200.readAsString())
            .replaceFirst('<micro>0</micro>', '<micro>3</micro>');
        await px300.writeAsString(txt, flush: true);
        seeded = true;
      }
      if (patched.isEmpty && !seeded) {
        return 'Android build-tools already patched (arm64).';
      }
      return 'Patched ${patched.length} binaries'
          '${seeded ? ' + seeded 34.0.3 metadata' : ''}.';
    } catch (e) {
      return 'Repair failed: $e';
    }
  }

  /// Runs the patched aapt2 inside the guest and returns its
  /// version line, or null when it cannot execute.
  Future<String?> probeAndroidAapt2() async {
    try {
      if (!Get.isRegistered<SandboxManager>()) return null;
      final r = await Get.find<SandboxManager>().run(
        '/opt/android/build-tools/34.0.0/aapt2 version',
        timeout: const Duration(seconds: 30),
      );
      final out = '${r.stdout}\n${r.stderr}'.trim();
      return out.isEmpty ? null : out.split('\n').first.trim();
    } catch (_) {
      return null;
    }
  }

  Future<void> _refreshSandbox() async {
    try {
      if (Get.isRegistered<SandboxManager>()) {
        await Get.find<SandboxManager>().refresh();
      }
    } catch (_) {}
  }

  /// True when every archive member sits under a single top-level
  /// `ubuntu/` directory (android/cpp/php bundles are packed that way;
  /// node/python bundles are rootfs-relative without the prefix). Pure.
  static bool isUbuntuPrefixedArchive(List<String> members) {
    var sawEntry = false;
    for (final raw in members) {
      var m = raw.trim();
      while (m.startsWith('./')) {
        m = m.substring(2);
      }
      if (m.isEmpty) continue;
      if (m == 'ubuntu' || m == 'ubuntu/') continue;
      if (!m.startsWith('ubuntu/')) return false;
      sawEntry = true;
    }
    return sawEntry;
  }

  /// True when an archive writes real files under one of the rootfs
  /// usrmerge paths (`bin`, `sbin`, `lib`, `lib64`) — php/cpp ship
  /// coreutils decoys like `/bin/cat` and `kill`/`ps`/`tar`, python
  /// and cpp/php ship libraries under `lib/`. Toybox tar replaces the
  /// `bin -> usr/bin` (etc.) symlink with a real directory for such a
  /// member, so those archives must extract into a real directory; the
  /// caller merges it back into `usr/<dir>` afterwards.
  static bool archiveTouchesUsrMerge(
    List<String> members, {
    required bool prefixed,
  }) {
    for (final raw in members) {
      var m = raw.trim();
      while (m.startsWith('./')) {
        m = m.substring(2);
      }
      final prefix =
          prefixed ? (m.startsWith('ubuntu/') ? 'ubuntu/' : null) : '';
      if (prefix == null) continue; // prefixed archives only match ubuntu/...
      final rel = m.substring(prefix.length);
      final first = rel.split('/').first;
      if (const {'bin', 'sbin', 'lib', 'lib64'}.contains(first)) return true;
    }
    return false;
  }

  /// Replace usrmerge links with empty real directories so an overlay's
  /// `bin/...` / `lib/...` members land somewhere writable. Best effort.
  static Future<void> _materializeUsrMergeDirs(String rootfsPath) async {
    for (final name in const ['bin', 'sbin', 'lib', 'lib64']) {
      final path = '$rootfsPath/$name';
      try {
        final type = await FileSystemEntity.type(path, followLinks: false);
        if (type == FileSystemEntityType.link) {
          await Link(path).delete();
          await Directory(path).create(recursive: true);
        } else if (type == FileSystemEntityType.notFound) {
          await Directory(path).create(recursive: true);
        }
      } catch (_) {}
    }
  }

  /// Extract destination per stack. Core lays down the whole tree —
  /// `ubuntu/` (rootfs) + `bin/proot` (Android PRoot binary, which must
  /// live OUTSIDE the rootfs and can never arrive via a rootfs-relative
  /// extract). Overlays merge into the rootfs. Pure for unit tests.
  static String extractSubdirFor(ToolchainId id) =>
      id == ToolchainId.core ? '' : 'ubuntu';

  /// Guest DNS: ubuntu-base ships no resolv.conf, so without this every
  /// network call inside proot (npm, apt, git) fails.
  static const _resolvConf = 'nameserver 8.8.8.8\nnameserver 1.1.1.1\n';

  Future<String?> _installBundle(ToolchainId id, RuntimeBundle bundle) async {
    final cache = await _cacheDir;
    final dest = File('${cache.path}/${bundle.fileName}');

    // 1. Download (resume .part).
    _set(id,
        state: ToolchainState.downloading,
        line: 'Downloading ${bundle.title}…');
    final url = ToolchainCatalog.bundleUrl(baseUrl, bundle);
    final dlErr = await _downloadWithResume(url, dest, id);
    if (dlErr != null) return dlErr;
    if (_cancelRequested) return 'Cancelled.';

    // 2. Verify SHA-256.
    _set(id,
        state: ToolchainState.verifying, line: 'Verifying ${bundle.title}…');
    final sumErr = await _verifyChecksum(url, dest, bundle, id);
    if (sumErr != null) return sumErr;
    if (_cancelRequested) return 'Cancelled.';

    // 3. Extract (core → runtime root, overlays → rootfs).
    _set(id,
        state: ToolchainState.extracting, line: 'Extracting ${bundle.title}…');
    final root = await _runtimeRoot;
    final sub = extractSubdirFor(id);
    final target = sub.isEmpty ? Directory(root) : await _rootfsDir;
    await target.create(recursive: true);
    // Heal a stale non-usrmerged `lib/` before overlays extract: their
    // libs live under `lib/...` and must follow the link into usr/lib.
    await ensureGuestUsrMerge('$root/ubuntu');
    // Some overlays are packed with a top-level `ubuntu/` (android, cpp,
    // php); others are rootfs-relative (node, python). Detect the layout
    // so both land at `<root>/ubuntu/...` instead of nesting an extra
    // `ubuntu/ubuntu/` that the guest shell can never see.
    final exErr = await _extractTarGz(
      dest,
      target,
      rootForPrefixed: sub.isEmpty ? null : Directory(root),
    );
    if (exErr != null) return exErr;
    // 4. Core post-steps: guest DNS + proot exec bit (best effort —
    // tar usually preserves modes, toybox chmod is the backstop).
    if (id == ToolchainId.core) {
      final finErr = await _finalizeCore(root);
      if (finErr != null) return finErr;
    }
    return null;
  }

  /// Write resolv.conf + ensure `bin/proot` is executable. Returns an
  /// error string, or null on success. Never throws.
  Future<String?> _finalizeCore(String root) async {
    try {
      final etc = Directory('$root/ubuntu/etc');
      await etc.create(recursive: true);
      await File('${etc.path}/resolv.conf')
          .writeAsString(_resolvConf, flush: true);
    } catch (e) {
      return 'Could not write guest DNS config: $e';
    }
    // Upgrades over an older non-usrmerged rootfs can keep a real `lib/`
    // directory, which hides `/lib/ld-linux-aarch64.so.1` and makes every
    // guest binary fail with "No such file or directory". Normalize it
    // before the install is marked ready.
    if (!await ensureGuestUsrMerge('$root/ubuntu')) {
      return 'Guest rootfs is missing its ELF loader; reinstall Core.';
    }
    try {
      final proot = File('$root/bin/proot');
      if (await proot.exists()) {
        await Process.run(
          'chmod',
          ['0755', proot.path],
          runInShell: false,
        ).timeout(const Duration(seconds: 10));
      }
    } catch (_) {}
    return null;
  }

  // ── Download ───────────────────────────────────────────────────────

  Future<String?> _downloadWithResume(
      String url, File dest, ToolchainId id) async {
    final part = File('${dest.path}.part');
    var startAt = 0;
    try {
      if (await part.exists()) startAt = await part.length();
      if (await dest.exists() && startAt == 0) {
        // Complete file from a previous run — keep it, verify next.
        _set(id, fraction: 1, line: 'Found cached download.');
        return null;
      }
    } catch (_) {}

    HttpClient? client;
    try {
      client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 30);
      var target = url;
      HttpClientResponse? resp;
      for (var redirects = 0; redirects < 5; redirects++) {
        final req = await client.getUrl(Uri.parse(target));
        req.headers.set('User-Agent', 'CubicLM-runtime-installer/1.0');
        if (startAt > 0) req.headers.set('Range', 'bytes=$startAt-');
        req.followRedirects = false;
        resp = await req.close().timeout(const Duration(seconds: 60));
        if (resp.isRedirect && resp.statusCode != 304) {
          final loc = resp.headers.value('location');
          await resp.drain();
          if (loc == null || loc.isEmpty) {
            return 'Download redirect without location.';
          }
          target = loc;
          continue;
        }
        break;
      }
      final r = resp!;
      if (r.statusCode == 416) {
        // Range beyond EOF — restart cleanly.
        try {
          await part.delete();
        } catch (_) {}
        startAt = 0;
        return await _downloadWithResume(url, dest, id);
      }
      if (r.statusCode != 200 && r.statusCode != 206) {
        await r.drain();
        if (r.statusCode == 404) {
          return 'Bundle not published yet (${Uri.parse(url).pathSegments.last}). '
              'Core + stacks ship with the runtime release — check Settings → Runtime.';
        }
        return 'Download failed (HTTP ${r.statusCode}).';
      }
      if (r.statusCode == 200 && startAt > 0) {
        // Server ignored Range — restart from zero.
        startAt = 0;
        try {
          await part.delete();
        } catch (_) {}
      }
      final total = (r.contentLength < 0 ? -1 : r.contentLength + startAt);
      var received = startAt;
      final sink = part.openWrite(mode: FileMode.append);
      try {
        await for (final chunk in r) {
          if (_cancelRequested) {
            await sink.flush();
            await sink.close();
            return 'Cancelled.';
          }
          sink.add(chunk);
          received += chunk.length;
          final frac = total > 0 ? (received / total).clamp(0.0, 1.0) : 0.0;
          _set(
            id,
            fraction: frac,
            downloadedBytes: received,
            totalBytes: total,
            line:
                'Downloading… ${ToolchainCatalog.formatBytes(received)}${total > 0 ? ' / ${ToolchainCatalog.formatBytes(total)}' : ''}',
          );
          if (received % (4 * 1024 * 1024) < chunk.length) {
            await _pushProgress(id);
          }
        }
        await sink.flush();
        await sink.close();
      } catch (_) {
        try {
          await sink.close();
        } catch (_) {}
        rethrow;
      }
      try {
        if (await dest.exists()) await dest.delete();
        await part.rename(dest.path);
      } catch (e) {
        return 'Could not finalize download: $e';
      }
      _set(id, fraction: 1, line: 'Download complete.');
      return null;
    } catch (e) {
      return 'Download failed: $e';
    } finally {
      try {
        client?.close(force: true);
      } catch (_) {}
    }
  }

  // ── Verify ─────────────────────────────────────────────────────────

  Future<String?> _verifyChecksum(
    String url,
    File dest,
    RuntimeBundle bundle,
    ToolchainId id,
  ) async {
    var expected = bundle.sha256.trim().toLowerCase();
    if (!bundle.hasEmbeddedChecksum) {
      expected = await _fetchSidecarChecksum(
        ToolchainCatalog.checksumUrl(baseUrl, bundle),
      );
    }
    if (expected.isEmpty) {
      _set(id, line: 'No checksum published — skipping verify.');
      return null;
    }
    try {
      final digest = await _sha256File(dest, (done, total) {
        _set(
          id,
          fraction: total > 0 ? (done / total).clamp(0.0, 1.0) : 0,
          line: 'Verifying… ${ToolchainCatalog.formatBytes(done)}',
        );
      });
      if (digest != expected) {
        try {
          await dest.delete();
        } catch (_) {}
        return 'Checksum mismatch — deleted the corrupt file, retry the install.';
      }
      return null;
    } catch (e) {
      return 'Verify failed: $e';
    }
  }

  Future<String> _fetchSidecarChecksum(String url) async {
    HttpClient? client;
    try {
      client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 20);
      final req = await client.getUrl(Uri.parse(url));
      req.headers.set('User-Agent', 'CubicLM-runtime-installer/1.0');
      final resp = await req.close().timeout(const Duration(seconds: 30));
      if (resp.statusCode != 200) {
        await resp.drain();
        return '';
      }
      final text = await resp.transform(utf8.decoder).join();
      final m = RegExp(r'[0-9a-fA-F]{64}').firstMatch(text);
      return (m?.group(0) ?? '').toLowerCase();
    } catch (_) {
      return '';
    } finally {
      try {
        client?.close(force: true);
      } catch (_) {}
    }
  }

  Future<String> _sha256File(
    File file,
    void Function(int done, int total) onProgress,
  ) async {
    final total = await file.length();
    var done = 0;
    // Stream the file through sha256 without holding it all in memory.
    // Report progress per chunk (matches Mobile-Harness verify UX).
    final digest = await sha256
        .bind(
          file.openRead().map((chunk) {
            done += chunk.length;
            onProgress(done, total);
            return chunk;
          }),
        )
        .first;
    return digest.toString();
  }

  // ── Extract ────────────────────────────────────────────────────────

  /// List-then-extract with a traversal guard. Uses system `tar`
  /// (Android toybox, desktop bsdtar/GNU) so multi-hundred-MB bundles never
  /// sit fully in memory.
  Future<String?> _extractTarGz(
    File archive,
    Directory dest, {
    Directory? rootForPrefixed,
  }) async {
    // 1. List members.
    List<String> members;
    try {
      final list = await Process.run(
        _tarBin(),
        ['-tzf', archive.path],
        runInShell: false,
      ).timeout(const Duration(minutes: 5));
      if (list.exitCode != 0) {
        return 'Could not list bundle: ${(list.stderr ?? '').toString().trim()}';
      }
      members = (list.stdout ?? '')
          .toString()
          .split('\n')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
    } catch (e) {
      return 'Archive listing failed: $e';
    }
    if (members.isEmpty) return 'Bundle is empty.';
    // Prefixed overlays extract from the runtime root so their `ubuntu/`
    // members resolve to `<root>/ubuntu/...`; unprefixed ones extract
    // straight into the rootfs.
    final extractDest =
        rootForPrefixed != null && isUbuntuPrefixedArchive(members)
            ? rootForPrefixed
            : dest;
    final extractedPrefixed = extractDest.path != dest.path;
    // Overlays that ship real files under usrmerge paths (`bin/`,
    // `sbin/`, `lib/`, `lib64/` — python, cpp, php) must extract into a
    // real directory; toybox tar replaces the usrmerge symlink with a
    // directory for such a member. Merge it back below.
    final overlayTouchesUsrMerge = rootForPrefixed != null &&
        archiveTouchesUsrMerge(members, prefixed: extractedPrefixed);
    if (overlayTouchesUsrMerge) await _materializeUsrMergeDirs(dest.path);
    // 2. Traversal guard (pure, no I/O). Understands `a -> b` symlink
    // lines and in-root `..` (distro links like fstab); rejects escapes.
    for (final m in members) {
      final reason = ToolchainCatalog.unsafeMemberReason(extractDest.path, m);
      if (reason != null) {
        return 'Blocked unsafe bundle entry: $reason';
      }
    }
    // 3. Extract.
    try {
      final ex = await Process.run(
        _tarBin(),
        ['-xzf', archive.path, '-C', extractDest.path],
        runInShell: false,
      ).timeout(const Duration(minutes: 30));
      // Even a failed extract may have clobbered a usrmerge link; restore
      // the links and move any files that did land before reporting the
      // error.
      if (overlayTouchesUsrMerge) await ensureGuestUsrMerge(dest.path);
      if (ex.exitCode != 0) {
        return 'Extract failed: ${(ex.stderr ?? '').toString().trim()}';
      }
      // Heal installs made before the prefix fix: those extracted a
      // `ubuntu/`-prefixed overlay INTO the rootfs, leaving a duplicate
      // `<rootfs>/ubuntu` tree. Correct files are now beside it.
      if (extractedPrefixed) {
        try {
          final nested = Directory('${dest.path}/ubuntu');
          if (await nested.exists()) await nested.delete(recursive: true);
        } catch (_) {}
      }
      return null;
    } catch (e) {
      return 'Extract failed: $e';
    }
  }

  String _tarBin() => Platform.isWindows ? 'tar.exe' : 'tar';

  // ── Markers + persistence ──────────────────────────────────────────

  Future<void> _writeMarker(ToolchainId id, String version) async {
    try {
      await _runtimeRoot;
      await File(_markerFor(id)).writeAsString(
        'version=$version\ninstalled=${DateTime.now().millisecondsSinceEpoch}\n',
      );
    } catch (_) {}
  }

  Future<void> _persistInstalled() async {
    try {
      final ready = <String>[];
      for (final s in ToolchainCatalog.stacks()) {
        if (await _isStackReady(s.id)) ready.add(s.id.name);
      }
      await _hive?.setSetting(_kInstalledKey, ready);
    } catch (_) {}
  }

  // ── Native keep-alive + progress ───────────────────────────────────

  /// Tell the native side where the runtime root lives (proot ping/exec).
  Future<void> _reportRuntimeRoot() async {
    try {
      if (kIsWeb) return;
      final root = await _runtimeRoot;
      await _channel.invokeMethod('setRuntimeRoot', {'path': root}).timeout(
        const Duration(seconds: 5),
      );
    } on MissingPluginException {
      // No native runtime channel (desktop/web tests) — ignore.
    } catch (_) {}
  }

  Future<void> _setKeepAlive(bool active) async {
    try {
      await _channel.invokeMethod('setKeepAlive', {'active': active}).timeout(
        const Duration(seconds: 5),
      );
    } on MissingPluginException {
      // Desktop/web — no foreground service needed.
    } catch (_) {}
  }

  Future<void> _pushProgress(ToolchainId id) async {
    try {
      final st = statuses[id] ?? const StackStatus();
      await _channel.invokeMethod('updateProgress', {
        'title': 'Installing ${ToolchainCatalog.stackOf(id).title}',
        'fraction': st.fraction.clamp(0.0, 1.0),
        'line': st.line,
      }).timeout(const Duration(seconds: 3));
    } on MissingPluginException {
      // Desktop/web — no native progress surface.
    } catch (_) {}
  }

  void _set(
    ToolchainId id, {
    ToolchainState? state,
    double? fraction,
    int? downloadedBytes,
    int? totalBytes,
    String? line,
    String? error,
  }) {
    final cur = statuses[id] ?? const StackStatus();
    statuses[id] = cur.copyWith(
      state: state ?? cur.state,
      fraction: fraction ?? cur.fraction,
      downloadedBytes: downloadedBytes ?? cur.downloadedBytes,
      totalBytes: totalBytes ?? cur.totalBytes,
      line: line ?? cur.line,
      error: error,
    );
  }
}

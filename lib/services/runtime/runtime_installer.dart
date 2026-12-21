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

part 'runtime_detect.dart';
part 'runtime_download.dart';
part 'runtime_install.dart';
part 'runtime_repair.dart';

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

  /// Extract destination per stack. Core lays down the whole tree —
  /// `ubuntu/` (rootfs) + `bin/proot` (Android PRoot binary, which must
  /// live OUTSIDE the rootfs and can never arrive via a rootfs-relative
  /// extract). Overlays merge into the rootfs. Pure for unit tests.
  static String extractSubdirFor(ToolchainId id) =>
      id == ToolchainId.core ? '' : 'ubuntu';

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

  /// Guest DNS: ubuntu-base ships no resolv.conf, so without this every
  /// network call inside proot (npm, apt, git) fails.
  static const _resolvConf = 'nameserver 8.8.8.8\nnameserver 1.1.1.1\n';
}

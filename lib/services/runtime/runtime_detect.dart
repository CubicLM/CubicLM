part of 'runtime_installer.dart';

extension RuntimeDetect on RuntimeInstaller {
  /// Probe the host PATH for desktop toolchains (Windows/macOS/Linux).
  /// The PRoot rootfs is ARM64-only, so on desktop the stacks are
  /// satisfied by what is already installed — no download involved.
  Future<void> detectHost() async {
    if (!RuntimeInstaller.hostModeSupported) return;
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
    if (RuntimeInstaller.hostModeSupported) {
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

}

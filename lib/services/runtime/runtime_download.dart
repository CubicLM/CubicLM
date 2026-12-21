part of 'runtime_installer.dart';

extension RuntimeDownload on RuntimeInstaller {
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
    final sub = RuntimeInstaller.extractSubdirFor(id);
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
          .writeAsString(RuntimeInstaller._resolvConf, flush: true);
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
        rootForPrefixed != null && RuntimeInstaller.isUbuntuPrefixedArchive(members)
            ? rootForPrefixed
            : dest;
    final extractedPrefixed = extractDest.path != dest.path;
    // Overlays that ship real files under usrmerge paths (`bin/`,
    // `sbin/`, `lib/`, `lib64/` — python, cpp, php) must extract into a
    // real directory; toybox tar replaces the usrmerge symlink with a
    // directory for such a member. Merge it back below.
    final overlayTouchesUsrMerge = rootForPrefixed != null &&
        RuntimeInstaller.archiveTouchesUsrMerge(members, prefixed: extractedPrefixed);
    if (overlayTouchesUsrMerge) await RuntimeInstaller._materializeUsrMergeDirs(dest.path);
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
      await _hive?.setSetting(RuntimeInstaller._kInstalledKey, ready);
    } catch (_) {}
  }

  // ── Native keep-alive + progress ───────────────────────────────────

  /// Tell the native side where the runtime root lives (proot ping/exec).
  Future<void> _reportRuntimeRoot() async {
    try {
      if (kIsWeb) return;
      final root = await _runtimeRoot;
      await RuntimeInstaller._channel.invokeMethod('setRuntimeRoot', {'path': root}).timeout(
        const Duration(seconds: 5),
      );
    } on MissingPluginException {
      // No native runtime channel (desktop/web tests) — ignore.
    } catch (_) {}
  }

  Future<void> _setKeepAlive(bool active) async {
    try {
      await RuntimeInstaller._channel.invokeMethod('setKeepAlive', {'active': active}).timeout(
        const Duration(seconds: 5),
      );
    } on MissingPluginException {
      // Desktop/web — no foreground service needed.
    } catch (_) {}
  }

  Future<void> _pushProgress(ToolchainId id) async {
    try {
      final st = statuses[id] ?? const StackStatus();
      await RuntimeInstaller._channel.invokeMethod('updateProgress', {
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

part of 'runtime_installer.dart';

extension RuntimeRepair on RuntimeInstaller {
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


}

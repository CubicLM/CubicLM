/// PRoot process runner — long-running commands inside the Ubuntu rootfs.
///
/// The CubicWeb dev-server pipeline originally spawned `node`/`npm` on the
/// host, which can never work on Android: the bundled Node/Python/PHP live
/// inside the PRoot guest. This runner starts those same commands through
/// PRoot (bound to `/workspace`) while keeping the exact [ProcessSession]
/// streaming contract, so URL parsing, health checks and log viewers work
/// unchanged. Desktop keeps using host processes.
library;

import 'dart:io';

import 'package:get/get.dart';

import '../sandbox/proot_backend.dart';
import 'guest_rootfs.dart';
import 'process_runner.dart';
import 'runtime_installer.dart';

class ProotProcessRunner {
  /// Installer instance, auto-registering if the deferred init hasn't
  /// run yet (builder previews can race app startup).
  static RuntimeInstaller _installer() {
    if (!Get.isRegistered<RuntimeInstaller>()) {
      Get.put(RuntimeInstaller());
    }
    return Get.find<RuntimeInstaller>();
  }

  /// Resolve (proot, loader, loader32) from installer-root candidates
  /// and the native library dir — mirroring the terminal backend.
  static Future<({File proot, File loader, File loader32})> _resolveBinaries(
      String root) async {
    var proot = File('$root/bin/proot');
    var loader = File('$root/libexec/proot/loader');
    var loader32 = File('$root/libexec/proot/loader32');
    final nativeLib = await ProotBackend.nativeLibraryDir();
    if (nativeLib != null) {
      final nativeProot = File('$nativeLib/libproot.so');
      final nativeLoader = File('$nativeLib/libproot_loader.so');
      if (nativeProot.existsSync() && nativeLoader.existsSync()) {
        proot = nativeProot;
        loader = nativeLoader;
        final l32 = File('$nativeLib/libproot_loader32.so');
        if (l32.existsSync()) loader32 = l32;
      }
    }
    // Rootfs-local fallbacks (some bundle layouts ship them there).
    if (!proot.existsSync()) {
      final alt = File('$root/ubuntu/usr/bin/proot');
      if (alt.existsSync()) proot = alt;
    }
    if (!loader.existsSync()) {
      final alt = File('$root/ubuntu/usr/libexec/proot/loader');
      if (alt.existsSync()) loader = alt;
    }
    return (proot: proot, loader: loader, loader32: loader32);
  }

  /// True when a PRoot runtime is installed (rootfs + proot + loader).
  static Future<bool> isAvailable() async {
    try {
      final root = await _installer().runtimeRootPath();
      if (root == null) return false;
      final bins = await _resolveBinaries(root);
      return bins.proot.existsSync() && bins.loader.existsSync();
    } catch (_) {
      return false;
    }
  }

  /// Spawn [command] inside the guest with [workDir] bound at /workspace.
  /// Output streams exactly like a host [ProcessSession].
  static Future<ProcessSession> startSession({
    required String command,
    required String workDir,
    required String commandLabel,
  }) async {
    final root = await _installer().runtimeRootPath();
    if (root == null) {
      throw const ProcessException(
          'proot', [], 'PRoot runtime is not installed.');
    }
    // Self-heal the rootfs usrmerge links FIRST (the terminal backend
    // does the same): stale overlay dirs break guest ELF loading and
    // every dev-server spawn fails with "No such file or directory".
    await ensureGuestUsrMerge('$root/ubuntu');
    final bins = await _resolveBinaries(root);
    final proot = bins.proot;
    final loader = bins.loader;
    final loader32 = bins.loader32;
    final nativeLib = await ProotBackend.nativeLibraryDir();
    final hostDir = Directory(workDir);
    if (!await hostDir.exists()) await hostDir.create(recursive: true);
    final tmp = Directory('${Directory.systemTemp.path}/proot-dev');
    if (!await tmp.exists()) await tmp.create(recursive: true);

    final args = <String>[
      '--link2symlink',
      '--kill-on-exit',
      '-0',
      '-r',
      '$root/ubuntu',
      '-b',
      '/dev',
      '-b',
      '/proc',
      '-b',
      '/sys',
      '-b',
      '${hostDir.path}:/workspace',
      '-w',
      '/workspace',
      '/usr/bin/bash',
      '-c',
      command,
    ];
    final env = <String, String>{
      'HOME': '/root',
      'PATH': '/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin'
          ':/opt/android/platform-tools'
          ':/opt/android/cmdline-tools/latest/bin'
          ':/opt/gradle/gradle-8.7/bin',
      'ANDROID_HOME': '/opt/android',
      'ANDROID_SDK_ROOT': '/opt/android',
      'JAVA_HOME': '/usr/lib/jvm/temurin-17',
      'LANG': 'C.UTF-8',
      'LC_ALL': 'C.UTF-8',
      'TERM': 'xterm-256color',
      'PROOT_NO_SECCOMP': '1',
      'PROOT_TMP_DIR': tmp.path,
      'PROOT_LOADER': loader.path,
      'PROOT_LOADER_32':
          loader32.existsSync() ? loader32.path : loader.path,
      'LD_LIBRARY_PATH': nativeLib == null
          ? '$root/lib'
          : '$nativeLib:$root/lib',
    };
    return ProcessRunner.startSession(
      proot.path,
      args,
      workingDirectory: workDir,
      environment: env,
      commandLabel: commandLabel,
    );
  }
}

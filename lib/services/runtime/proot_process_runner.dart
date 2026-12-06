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
import 'process_runner.dart';
import 'runtime_installer.dart';

class ProotProcessRunner {
  /// True when a PRoot runtime is installed (rootfs + proot + loader).
  static Future<bool> isAvailable() async {
    try {
      if (!Get.isRegistered<RuntimeInstaller>()) return false;
      final root = await Get.find<RuntimeInstaller>().runtimeRootPath();
      if (root == null) return false;
      final proot = File('$root/bin/proot');
      final loader = File('$root/libexec/proot/loader');
      final nativeLib = await ProotBackend.nativeLibraryDir();
      final nativeProot = nativeLib == null
          ? null
          : File('$nativeLib/libproot.so');
      return (await proot.exists() || (nativeProot?.existsSync() ?? false)) &&
          (await loader.exists() ||
              (nativeLib != null &&
                  File('$nativeLib/libproot_loader.so').existsSync()));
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
    final root = await Get.find<RuntimeInstaller>().runtimeRootPath();
    if (root == null) {
      throw const ProcessException(
          'proot', [], 'PRoot runtime is not installed.');
    }
    final nativeLib = await ProotBackend.nativeLibraryDir();
    var proot = File('$root/bin/proot');
    var loader = File('$root/libexec/proot/loader');
    var loader32 = File('$root/libexec/proot/loader32');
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

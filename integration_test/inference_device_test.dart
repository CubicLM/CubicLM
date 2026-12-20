import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';

import 'package:cubiclm/controllers/settings_controller.dart';
import 'package:cubiclm/services/app_log_service.dart';
import 'package:cubiclm/services/device_info_service.dart';
import 'package:cubiclm/services/hive_service.dart';
import 'package:cubiclm/services/inference_service.dart';
import 'package:cubiclm/services/secure_key_store.dart';

/// On-device inference lifecycle verification (Phase 9 integration).
///
/// Runs the REAL production path (InferenceService -> GGUF engine ->
/// llama.cpp) on a physical Android device:
///   load -> generate -> stop mid-stream -> generate again -> unload.
///
/// Requires a small GGUF on the device at CUBICLM_TEST_MODEL
/// (--dart-define, absolute path) or, by default,
/// <external-files>/cubiclm_device_test.gguf. Push one with e.g.:
///   adb push smollm2-135m-q4_k_m.gguf \
///     /sdcard/Android/data/com.cubiclm.app/files/cubiclm_device_test.gguf
/// then:
///   flutter test integration_test/inference_device_test.dart -d <device>
Future<void> pollUntil(
  bool Function() condition, {
  required Duration timeout,
  required String reason,
}) async {
  final deadline = DateTime.now().add(timeout);
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) {
      fail('Timed out waiting: $reason');
    }
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'device: load, generate, stop, regenerate, unload (GGUF)',
    (tester) async {
      await tester.runAsync(() async {
        Get.testMode = true;
        Get.put(HiveService.fallback());
        Get.put(SecureKeyStore());
        Get.put(AppLogService());
        Get.put(DeviceInfoService());
        // ignore: unused_local_variable
        final settings = Get.put(SettingsController());
        final inf = Get.put(InferenceService());

        // ── Locate the test model ────────────────────────────────
        String modelPath = const String.fromEnvironment(
          'CUBICLM_TEST_MODEL',
          defaultValue: '',
        );
        if (modelPath.isEmpty) {
          final ext = await getExternalStorageDirectory();
          final base = ext?.path ?? '/sdcard/Android/data/com.cubiclm.app/files';
          modelPath = '$base/cubiclm_device_test.gguf';
        }
        final modelFile = File(modelPath);
        final exists = await modelFile.exists();
        // ignore: avoid_print
        print('[DEVICE-TEST] model=$modelPath exists=$exists supportsLocal=${inf.supportsLocalInference}');
        if (!exists) {
          fail('Test GGUF not found at $modelPath — adb push one first.');
        }

        // ── Load ─────────────────────────────────────────────────
        final loadWatch = Stopwatch()..start();
        final loadResult = await inf.loadModel(
          modelPath,
          modelName: modelPath.split('/').last,
          skipGate: true,
        );
        loadWatch.stop();
        // ignore: avoid_print
        print('[DEVICE-TEST] load (${loadWatch.elapsedMilliseconds}ms): $loadResult '
            'runtime=${inf.loadedModelRuntime.value} backend=${inf.loadedBackend.value} '
            'gpuLayers=${inf.gpuLayersUsed.value} ctx=${inf.contextTokensTotal.value}');
        expect(loadResult, contains('loaded'));
        expect(inf.isModelLoaded.value, isTrue);
        expect(inf.loadedModelRuntime.value, 'llama');

        // ── Basic generation ─────────────────────────────────────
        final genStart = DateTime.now();
        DateTime? firstTokenAt;
        final genWatch = Stopwatch()..start();
        var sawFirstToken = false;
        final tokens = <String>[];
        final answer = await inf.generate(
          prompt: 'Say hello in one short sentence.',
          source: 'device-test',
          maxTokensOverride: 48,
          onToken: (t) {
            if (!sawFirstToken) {
              sawFirstToken = true;
              firstTokenAt = DateTime.now();
            }
            tokens.add(t);
          },
        ).timeout(const Duration(seconds: 120));
        genWatch.stop();
        // ignore: avoid_print
        print('[DEVICE-TEST] generate ttft~${firstTokenAt?.difference(genStart).inMilliseconds ?? -1}ms '
            'total=${genWatch.elapsedMilliseconds}ms tokens=${tokens.length} '
            'answer="${answer.length > 120 ? answer.substring(0, 120) : answer}"');
        expect(answer, isNotEmpty);
        expect(answer.startsWith('ERROR'), isFalse, reason: answer);
        expect(inf.isGenerating.value, isFalse);
        expect(inf.generationSource.value, '');
        expect(
          await inf.waitForIdle(timeout: const Duration(seconds: 5)),
          isTrue,
        );

        // ── Stop mid-stream, then engine must be reusable ────────
        final longFuture = inf.generate(
          prompt:
              'Write a very long story about a dragon flying over mountains, keep going and going.',
          source: 'device-test',
          maxTokensOverride: 512,
        );
        await pollUntil(
          () => inf.tokenCount.value >= 5,
          timeout: const Duration(seconds: 90),
          reason: 'long generation produced tokens',
        );
        final stopWatch = Stopwatch()..start();
        final stopFuture = inf.stopGeneration();
        // UI state resets synchronously.
        expect(inf.isGenerating.value, isFalse);
        await stopFuture;
        final partial = await longFuture.timeout(
          const Duration(seconds: 60),
          onTimeout: () => '__TIMEOUT__',
        );
        stopWatch.stop();
        final idleAfterStop = await inf.waitForIdle(
          timeout: const Duration(seconds: 15),
        );
        // ignore: avoid_print
        print('[DEVICE-TEST] stop settled in ${stopWatch.elapsedMilliseconds}ms '
            'idle=$idleAfterStop partialLen=${partial.length}');
        expect(partial, isNot('__TIMEOUT__'),
            reason: 'stopped generation future never completed');
        expect(idleAfterStop, isTrue);

        final again = await inf.generate(
          prompt: 'Say goodbye in one word.',
          source: 'device-test',
          maxTokensOverride: 32,
        ).timeout(const Duration(seconds: 90));
        // ignore: avoid_print
        print('[DEVICE-TEST] regenerate after stop: "${again.length > 80 ? again.substring(0, 80) : again}"');
        expect(again.startsWith('ERROR'), isFalse, reason: again);
        expect(again.trim(), isNotEmpty);
        expect(inf.isGenerating.value, isFalse);

        // ── Concurrent generate: newcomer preempts safely ────────
        final firstLong = inf.generate(
          prompt: 'Count upwards slowly in words, one long list, keep going forever.',
          source: 'device-test',
          maxTokensOverride: 512,
        );
        await pollUntil(
          () => inf.tokenCount.value >= 3,
          timeout: const Duration(seconds: 90),
          reason: 'concurrent-test first generation started',
        );
        final second = inf.generate(
          prompt: 'What is 2+2? Answer with just the number.',
          source: 'device-test',
          maxTokensOverride: 32,
        );
        final results = await Future.wait([
          firstLong.timeout(const Duration(seconds: 120),
              onTimeout: () => '__TIMEOUT__'),
          second.timeout(const Duration(seconds: 120),
              onTimeout: () => '__TIMEOUT__'),
        ]);
        // ignore: avoid_print
        print('[DEVICE-TEST] concurrent: firstLen=${results[0].length} second="${results[1]}"');
        expect(results[0], isNot('__TIMEOUT__'));
        expect(results[1], isNot('__TIMEOUT__'));
        expect(results[1].startsWith('ERROR'), isFalse, reason: results[1]);
        expect(inf.isGenerating.value, isFalse);
        expect(
          await inf.waitForIdle(timeout: const Duration(seconds: 10)),
          isTrue,
        );

        // ── Unload ───────────────────────────────────────────────
        await inf.unloadModel();
        expect(inf.isModelLoaded.value, isFalse);
        final afterUnload = await inf.generate(prompt: 'hello');
        expect(afterUnload, contains('No model loaded'));
        // ignore: avoid_print
        print('[DEVICE-TEST] unload ok; generate-after-unload refused as expected');
      });
    },
    timeout: const Timeout(Duration(minutes: 8)),
  );
}

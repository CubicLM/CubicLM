import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:llama_flutter_android/llama_flutter_android.dart'
    show ContextInfo;

import 'package:cubiclm/core/constants.dart';
import 'package:cubiclm/services/app_log_service.dart';
import 'package:cubiclm/services/device_info_service.dart';
import 'package:cubiclm/services/hive_service.dart';
import 'package:cubiclm/services/inference_android.dart';
import 'package:cubiclm/services/inference_service.dart';
import 'package:cubiclm/services/inference_types.dart';

/// Test double for [InferenceEngine] so lifecycle/concurrency behavior can be
/// exercised without native plugins. Implements the facade interface directly.
class FakeInferenceEngine implements InferenceEngine {
  final events = <String>[];
  ContextInfo? info =
      ContextInfo(tokensUsed: 0, contextSize: 4096, usagePercentage: 0);

  Future<LoadResult> Function()? loadHandler;
  Future<String> Function(String prompt, void Function(String)? onToken)?
      generateHandler;
  Future<void> Function()? stopHandler;
  Future<ContextInfo?> Function()? getContextInfoHandler;

  int loadCalls = 0;
  final loadForceCpuCalls = <bool>[];
  int generateCalls = 0;
  int stopCalls = 0;
  int disposeCalls = 0;
  int resetCalls = 0;
  int getContextInfoCalls = 0;
  int activeGenerates = 0;
  int maxConcurrentGenerates = 0;
  void Function(String token)? lastOnToken;

  @override
  Future<LoadResult> loadModel({
    required String modelPath,
    String? modelRuntime,
    required int contextSize,
    required String deviceTier,
    bool isTensorSoC = false,
    int fileBytes = 0,
    String liteRtPerformanceMode = 'auto_fast',
    bool forceLiteRtCpu = false,
    bool clearLiteRtCache = false,
    bool enableLiteRtVision = false,
    void Function(double)? onProgress,
  }) async {
    loadCalls++;
    loadForceCpuCalls.add(forceLiteRtCpu);
    events.add(
        'engine.load:${modelPath.split(RegExp(r'[/\\]')).last}');
    onProgress?.call(0.5);
    final handler = loadHandler;
    if (handler != null) return handler();
    return LoadResult(
      success: true,
      message: 'Model loaded (CPU).',
      runtime: 'litert',
      backend: 'cpu',
    );
  }

  @override
  Future<bool> switchActiveModel(String modelPath) async {
    events.add('engine.switch');
    return false;
  }

  @override
  Future<List<String>> residentModels() async => const [];

  @override
  Future<void> freeResidentModel(String modelPath) async {}

  @override
  Future<String> generate({
    required String prompt,
    List<Map<String, String>>? conversationHistory,
    required String systemPrompt,
    required String modelName,
    required int maxTokens,
    required double temperature,
    double? topP,
    int? topK,
    double? repeatPenalty,
    String? imagePath,
    String? audioPath,
    void Function(String token)? onToken,
  }) async {
    generateCalls++;
    lastOnToken = onToken;
    activeGenerates++;
    if (activeGenerates > maxConcurrentGenerates) {
      maxConcurrentGenerates = activeGenerates;
    }
    events.add('engine.generate:start:$prompt');
    try {
      final handler = generateHandler;
      final result =
          handler != null ? await handler(prompt, onToken) : 'ok:$prompt';
      events.add('engine.generate:done:$prompt');
      return result;
    } finally {
      activeGenerates--;
    }
  }

  @override
  Future<void> stop() async {
    stopCalls++;
    events.add('engine.stop:start');
    final handler = stopHandler;
    if (handler != null) await handler();
    events.add('engine.stop:done');
  }

  @override
  Future<void> resetConversation() async {
    resetCalls++;
    events.add('engine.reset');
  }

  @override
  Future<ContextInfo?> getContextInfo() async {
    getContextInfoCalls++;
    final handler = getContextInfoHandler;
    if (handler != null) return handler();
    return info;
  }

  @override
  Future<void> dispose() async {
    disposeCalls++;
    events.add('engine.dispose');
  }
}

Future<void> eventually(
  bool Function() condition, {
  Duration timeout = const Duration(seconds: 3),
  String reason = 'condition not met',
}) async {
  final deadline = DateTime.now().add(timeout);
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) {
      fail('Timed out: $reason');
    }
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

int indexOfEvent(List<String> events, String prefix) =>
    events.indexWhere((e) => e.startsWith(prefix));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeInferenceEngine engine;
  late InferenceService inf;
  late List<Directory> tempDirs;

  setUp(() {
    Get.testMode = true;
    tempDirs = [];
    Get.put(HiveService.fallback());
    Get.put(AppLogService());
    engine = FakeInferenceEngine();
    inf = InferenceService();
    inf.debugSupportsLocalInferenceOverride = true;
    inf.debugSupportsLocalServerOverride = false;
    inf.debugGenerationIdleWait = const Duration(milliseconds: 80);
    inf.debugGenerationStopWait = const Duration(milliseconds: 300);
    inf.debugEngineStopTimeout = const Duration(milliseconds: 300);
    inf.debugDrainIdleTimeout = const Duration(milliseconds: 500);
    inf.debugAttachEngine(engine);
    inf.isModelLoaded.value = true;
    inf.loadedModelName.value = 'test-model';
    inf.loadedModelRuntime.value = 'llama';
    inf.contextTokensTotal.value = 4096;
    Get.put(inf);
  });

  tearDown(() async {
    Get.reset();
    for (final dir in tempDirs) {
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    }
  });

  Future<File> tempModelFile(String filename) async {
    final dir = await Directory.systemTemp.createTemp('cubiclm_inf_test_');
    tempDirs.add(dir);
    final file = File('${dir.path}${Platform.pathSeparator}$filename');
    await file.writeAsBytes(List<int>.filled(1024, 1));
    return file;
  }

  group('early returns reset generation state', () {
    test('context-full refusal does not leave isGenerating stuck', () async {
      engine.info = ContextInfo(
        tokensUsed: 0,
        contextSize: 512,
        usagePercentage: 0,
      );

      final result = await inf.generate(prompt: 'x' * 2400);

      expect(result, contains('Context is full'));
      expect(engine.generateCalls, 0);
      expect(inf.isGenerating.value, isFalse);
      expect(inf.generationSource.value, '');
      expect(await inf.waitForIdle(timeout: const Duration(milliseconds: 100)),
          isTrue);
    });

    test('low-RAM refusal does not leave isGenerating stuck', () async {
      final device = DeviceInfoService();
      device.availableRamGB.value = 0.1;
      Get.put(device);

      final result = await inf.generate(prompt: 'hi', source: 'chat');

      expect(result, contains('too low'));
      expect(engine.generateCalls, 0);
      expect(inf.isGenerating.value, isFalse);
      expect(inf.generationSource.value, '');
      expect(await inf.waitForIdle(timeout: const Duration(milliseconds: 100)),
          isTrue);
    });
  });

  group('stop / idle / stale run guards', () {
    test(
        'stopGeneration resets UI instantly while waitForIdle waits for real stop',
        () async {
      final genCompleter = Completer<String>();
      final stopGate = Completer<void>();
      engine.info = ContextInfo(
        tokensUsed: 11,
        contextSize: 4096,
        usagePercentage: 0.3,
      );
      engine.generateHandler = (prompt, onToken) {
        return genCompleter.future;
      };
      engine.stopHandler = () async {
        await stopGate.future;
        if (!genCompleter.isCompleted) genCompleter.complete('partial');
      };

      final tokens = <String>[];
      final genFuture =
          inf.generate(prompt: 'hi', source: 'chat', onToken: tokens.add);
      await eventually(() => engine.generateCalls == 1,
          reason: 'generate did not start');
      engine.lastOnToken!('A');
      expect(inf.tokenCount.value, 1);
      expect(inf.streamingText.value, 'A');
      expect(tokens, ['A']);

      final stopFuture = inf.stopGeneration();
      // Synchronous UI reset before any await completes.
      expect(inf.isGenerating.value, isFalse);
      expect(inf.tokenCount.value, 0);
      expect(inf.generationSource.value, '');
      expect(inf.streamingText.value, '');
      // Late tokens from the stopped run are ignored.
      engine.lastOnToken!('B');
      expect(inf.tokenCount.value, 0);
      expect(inf.streamingText.value, '');
      expect(tokens, ['A']);

      // Public context refresh is skipped while stop/teardown is pending.
      final infoCallsBefore = engine.getContextInfoCalls;
      await inf.refreshContextInfo();
      expect(engine.getContextInfoCalls, infoCallsBefore);

      // waitForIdle must not report idle while native stop is still pending.
      var idleReturned = false;
      final idleFuture = inf
          .waitForIdle(timeout: const Duration(milliseconds: 250))
          .then((v) {
        idleReturned = true;
        return v;
      });
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(idleReturned, isFalse);

      stopGate.complete();
      expect(await idleFuture, isTrue);
      await stopFuture;
      expect(await genFuture, 'partial');
      expect(engine.stopCalls, 1);
      expect(inf.isGenerating.value, isFalse);
    });

    test('stopped run post-processing cannot overwrite newer state', () async {
      final postRefresh = Completer<ContextInfo?>();
      var getInfoCall = 0;
      engine.getContextInfoHandler = () {
        getInfoCall++;
        if (getInfoCall == 1) return Future.value(engine.info);
        return postRefresh.future;
      };

      final genFuture = inf.generate(prompt: 'hi', source: 'chat');
      await eventually(() => getInfoCall == 2,
          reason: 'post-generation refresh did not start');
      expect(inf.isGenerating.value, isTrue);

      final stopFuture = inf.stopGeneration();
      expect(inf.isGenerating.value, isFalse);
      inf.contextTokensUsed.value = 123;
      inf.generationSource.value = 'newer-run';

      postRefresh.complete(ContextInfo(
        tokensUsed: 77,
        contextSize: 4096,
        usagePercentage: 1,
      ));
      await genFuture;
      await stopFuture;

      // Stale refresh did not write 77, and finally did not clear the newer
      // run's source (token guard makes the old run a no-op).
      expect(inf.contextTokensUsed.value, 123);
      expect(inf.generationSource.value, 'newer-run');
      expect(inf.isGenerating.value, isFalse);
    });

    test('resetConversation drains active generation before reset', () async {
      final genCompleter = Completer<String>();
      engine.generateHandler = (prompt, onToken) => genCompleter.future;
      engine.stopHandler = () async {
        if (!genCompleter.isCompleted) genCompleter.complete('partial');
      };

      final genFuture = inf.generate(prompt: 'hi', source: 'chat');
      await eventually(() => engine.generateCalls == 1,
          reason: 'generate did not start');

      await inf.resetConversation();

      expect(engine.stopCalls, 1);
      expect(engine.resetCalls, 1);
      final generateDone = indexOfEvent(engine.events, 'engine.generate:done');
      final reset = indexOfEvent(engine.events, 'engine.reset');
      expect(generateDone, greaterThanOrEqualTo(0));
      expect(reset, greaterThan(generateDone));
      expect(await genFuture, 'partial');
      expect(inf.isGenerating.value, isFalse);
    });
  });

  group('concurrent generate calls', () {
    test('serialize and a newcomer stops a long-running old run', () async {
      final first = Completer<String>();
      final second = Completer<String>();
      engine.generateHandler = (prompt, onToken) {
        if (prompt == 'first') return first.future;
        return second.future;
      };
      engine.stopHandler = () async {
        if (!first.isCompleted) first.complete('first-partial');
      };

      final firstFuture = inf.generate(prompt: 'first', source: 'chat');
      await eventually(() => engine.generateCalls == 1,
          reason: 'first generate did not start');
      final secondFuture = inf.generate(prompt: 'second', source: 'chat');

      await eventually(() => engine.generateCalls == 2,
          reason: 'second generate never got admitted');
      expect(engine.maxConcurrentGenerates, 1);
      expect(engine.stopCalls, greaterThanOrEqualTo(1));
      expect(inf.generationSource.value, 'chat');

      second.complete('second-answer');
      expect(await secondFuture, 'second-answer');
      expect(await firstFuture, 'first-partial');
      expect(engine.maxConcurrentGenerates, 1);
      expect(inf.isGenerating.value, isFalse);
      expect(inf.generationSource.value, '');
    });
  });

  group('load/unload lifecycle', () {
    test('concurrent loadModel is rejected and generate is blocked while loading',
        () async {
      final file = await tempModelFile('model.litertlm');
      await Get.find<HiveService>()
          .setSetting('litert_gpu_load_pending', true);
      inf.isModelLoaded.value = false;
      inf.loadedModelRuntime.value = '';

      final loadGate = Completer<LoadResult>();
      engine.loadHandler = () => loadGate.future;

      final load1 =
          inf.loadModel(file.path, modelName: 'model.litertlm', skipGate: true);
      final load2 =
          inf.loadModel(file.path, modelName: 'model.litertlm', skipGate: true);
      expect(await load2, contains('already loading'));

      await eventually(() => engine.loadCalls == 1,
          reason: 'first load never reached engine');
      final whileLoading = await inf.generate(prompt: 'hi');
      expect(whileLoading, contains('loading or unloading'));
      expect(engine.generateCalls, 0);
      expect(inf.isLoadingModel.value, isTrue);
      // A public stop during the native load must not race the loader by
      // calling stop() on the engine being replaced.
      await inf.stopGeneration();
      expect(engine.stopCalls, 0);
      expect(inf.isLoadingModel.value, isTrue);

      loadGate.complete(LoadResult(
        success: true,
        message: 'Model loaded (CPU).',
        runtime: 'litert',
        backend: 'cpu',
      ));
      final result = await load1;
      expect(result, contains('loaded'));
      expect(engine.loadCalls, 1);
      expect(inf.isLoadingModel.value, isFalse);
      expect(inf.isModelLoaded.value, isTrue);
      expect(inf.loadedModelName.value, 'model.litertlm');
      expect(inf.loadedModelRuntime.value, 'litert');
      expect(inf.lastModelLoadMs.value, greaterThanOrEqualTo(0));
      expect(
          Get.find<HiveService>().getSetting<int>('last_model_load_ms'),
          greaterThanOrEqualTo(0));
    });

    test('loadModel drains active generation before mutating the engine',
        () async {
      final file = await tempModelFile('model.litertlm');
      final genCompleter = Completer<String>();
      engine.generateHandler = (prompt, onToken) => genCompleter.future;
      engine.stopHandler = () async {
        if (!genCompleter.isCompleted) genCompleter.complete('stopped');
      };

      final genFuture = inf.generate(prompt: 'hi', source: 'chat');
      await eventually(() => engine.generateCalls == 1,
          reason: 'generate did not start');

      final loadFuture =
          inf.loadModel(file.path, modelName: 'model.litertlm', skipGate: true);
      final result = await loadFuture;
      expect(result, contains('loaded'));

      final generateDone = indexOfEvent(engine.events, 'engine.generate:done');
      final loadStart = indexOfEvent(engine.events, 'engine.load:');
      expect(generateDone, greaterThanOrEqualTo(0));
      expect(loadStart, greaterThan(generateDone));
      expect(await genFuture, 'stopped');
      expect(inf.isModelLoaded.value, isTrue);
      expect(engine.disposeCalls, 0);
    });

    test('unloadModel drains generation then disposes the live engine', () async {
      final genCompleter = Completer<String>();
      final stopGate = Completer<void>();
      engine.generateHandler = (prompt, onToken) => genCompleter.future;
      engine.stopHandler = () async {
        await stopGate.future;
        if (!genCompleter.isCompleted) genCompleter.complete('partial');
      };

      final genFuture = inf.generate(prompt: 'hi', source: 'chat');
      await eventually(() => engine.generateCalls == 1,
          reason: 'generate did not start');

      final unloadFuture = inf.unloadModel();
      // Stop started, but dispose must wait for the real teardown.
      expect(engine.stopCalls, 1);
      expect(engine.disposeCalls, 0);
      expect(inf.isGenerating.value, isFalse);

      stopGate.complete();
      await unloadFuture;
      expect(await genFuture, 'partial');
      expect(engine.disposeCalls, 1);
      expect(inf.isModelLoaded.value, isFalse);
      expect(inf.loadedModelName.value, '');
      expect(inf.lastModelUnloadMs.value, greaterThanOrEqualTo(0));
      expect(inf.isGenerating.value, isFalse);
      expect(inf.generationSource.value, '');

      final stopDone = indexOfEvent(engine.events, 'engine.stop:done');
      final dispose = indexOfEvent(engine.events, 'engine.dispose');
      expect(stopDone, greaterThanOrEqualTo(0));
      expect(dispose, greaterThan(stopDone));
      // New generations are refused once no model is loaded.
      final after = await inf.generate(prompt: 'after');
      expect(after, contains('No model loaded'));
      expect(engine.generateCalls, 1);
    });

    test('unloadModel waits for an in-progress load before disposing',
        () async {
      final file = await tempModelFile('model.litertlm');
      inf.isModelLoaded.value = false;
      inf.loadedModelRuntime.value = '';
      final loadGate = Completer<LoadResult>();
      engine.loadHandler = () => loadGate.future;

      final loadFuture =
          inf.loadModel(file.path, modelName: 'model.litertlm', skipGate: true);
      await eventually(() => engine.loadCalls == 1,
          reason: 'load did not reach engine');
      final unloadFuture = inf.unloadModel();
      expect(engine.disposeCalls, 0);

      loadGate.complete(LoadResult(
        success: true,
        message: 'Model loaded (CPU).',
        runtime: 'litert',
        backend: 'cpu',
      ));
      await loadFuture;
      await unloadFuture;
      expect(engine.disposeCalls, 1);
      expect(inf.isModelLoaded.value, isFalse);
    });

    test('litert weights-offset CPU failure retries on GPU backend',
        () async {
      final file = await tempModelFile('model.litertlm');
      await Get.find<HiveService>()
          .setSetting(AppConstants.keyLiteRtPerformanceMode, 'cpu_safe');
      inf.isModelLoaded.value = false;
      inf.loadedModelRuntime.value = '';
      var attempts = 0;
      engine.loadHandler = () async {
        attempts++;
        if (engine.loadForceCpuCalls.last) {
          throw Exception(
              'Failed to create engine: INVALID_ARGUMENT: Weights section '
              'offset is only supported for GPU backend.');
        }
        return LoadResult(
          success: true,
          message: 'LiteRT-LM model loaded (GPU backend).',
          runtime: 'litert',
          backend: 'gpu',
        );
      };

      final result = await inf.loadModel(file.path,
          modelName: 'model.litertlm', skipGate: true);

      expect(result, contains('loaded'));
      expect(attempts, 2);
      expect(engine.loadForceCpuCalls, [true, false]);
      expect(inf.isModelLoaded.value, isTrue);
      expect(inf.loadedBackend.value, 'gpu');
    });
  });
}

import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:get/get.dart';
import 'package:dynamic_color/dynamic_color.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:window_manager/window_manager.dart';
import 'controllers/settings_controller.dart';
import 'controllers/profile_controller.dart';
import 'controllers/chat_controller.dart';
import 'controllers/browser_controller.dart';
import 'controllers/cubic_ai_helper_controller.dart';
import 'controllers/cloud_model_controller.dart';
import 'controllers/server_controller.dart';
import 'controllers/model_controller.dart';
import 'controllers/vision_live_controller.dart';
import 'core/theme.dart';
import 'core/routes.dart';
import 'services/hive_service.dart';
import 'services/secure_key_store.dart';
import 'services/inference_service.dart';
import 'services/cloud_service.dart';
import 'services/cubicdata/controller.dart';
import 'services/download_service.dart';
import 'services/cache_auto_clean_service.dart';
import 'services/device_info_service.dart';
import 'services/local_image_service.dart';
import 'services/app_log_service.dart';
import 'services/log_route_observer.dart';
import 'services/crash_reporting_service.dart';
import 'services/image_generation_notification_service.dart';
import 'services/notification_history_service.dart';
import 'services/skills/skill_registry_service.dart';
import 'services/mcp/mcp_registry_service.dart';
import 'services/tts_service.dart';
import 'services/usage_tracker_service.dart';
import 'services/stats_service.dart';
import 'services/agent_workspace.dart';
import 'services/agent/agent_runner.dart';
import 'services/agent_progress_service.dart';
import 'services/sandbox/apk_installer_service.dart';
import 'services/sandbox/sandbox_manager.dart';
import 'services/security/api_key_vault.dart';
import 'services/terminal/terminal_service.dart';
import 'controllers/file_watcher_controller.dart';
import 'services/tools/build_tools.dart';
import 'services/tools/document_tools.dart';
import 'services/tools/file_tools.dart';
import 'services/tools/git_tools.dart';
import 'services/tools/shell_tools.dart';
import 'services/tools/todo_tools.dart';
import 'services/tools/tool_registry.dart';
import 'services/tools/web_tools.dart';
import 'services/workspace/checkpoint_manager.dart';
import 'services/workspace/workspace_manager.dart';
import 'services/preview_server.dart';
import 'services/cubicweb/cubicweb_logger.dart';
import 'services/runtime/cli_manager.dart';
import 'services/runtime/dev_server_manager.dart';
import 'services/runtime/runtime_manager.dart';
import 'services/runtime/runtime_installer.dart';
import 'services/browser/news_service.dart';
import 'services/browser/browser_download_service.dart';
import 'services/browser/browser_sound_service.dart';
import 'services/deploy_service.dart';
import 'services/update_service.dart';
import 'services/vector_service.dart';
import 'services/code_interpreter_service.dart';
import 'services/tool_service.dart';
import 'services/memory_service.dart';
import 'core/constants.dart';
import 'core/languages.dart';
import 'core/app_translations.dart';
import 'utils/error_diagnostics.dart'
    show fullCreatorChain, diagnosticEnv, trimStack;

part 'main_app.dart';
part 'main_boot.dart';

void main() {
  final appLogBuffer = <String>[];
  _bootStart = DateTime.now();
  // Cold-start trace: single stopwatch, phase lines in System Logs so the
  // slowest init is visible without a profiler attached.
  final bootClock = Stopwatch()..start();
  void trace(String phase) {
    final ms = bootClock.elapsedMilliseconds;
    final line = '[boot +${ms}ms] $phase';
    if (Get.isRegistered<AppLogService>()) {
      try {
        Get.find<AppLogService>().info(line, category: LogCategory.system);
      } catch (_) {}
    } else {
      appLogBuffer.add(line);
    }
  }

  runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();

    // ── Windows Desktop: native window config (before any UI shows) ──
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.windows) {
      try {
        await windowManager.ensureInitialized();
        const opts = WindowOptions(
          minimumSize: Size(400, 700),
          size: Size(1280, 800),
          center: true,
          title: 'CubicLM',
          titleBarStyle: TitleBarStyle.normal,
          backgroundColor: Colors.transparent,
        );
        await windowManager.waitUntilReadyToShow(opts, () async {
          await windowManager.show();
          await windowManager.focus();
        });
        // Intercept close so generation/downloads aren't killed silently —
        // LockGate.onWindowClose confirms when busy, destroys otherwise.
        await windowManager.setPreventClose(true);
      } catch (_) {
        // window_manager is Windows-only; ignore on other platforms.
      }
    }

    // Register logger first so everything routes to it
    final appLog = AppLogService();
    Get.put(appLog);

    // Flush buffered prints
    for (final line in appLogBuffer) {
      appLog.info(line);
    }
    appLogBuffer.clear();

    appLog.info('App started', category: LogCategory.system);

    // Boot-hang forensics: if the previous boot never reached first frame,
    // its last milestone breadcrumb is still on disk — surface it once.
    unawaited(() async {
      try {
        final bc = await appLog.takeBreadcrumb();
        final detail = bc?['detail'] ?? '';
        if (bc?['step'] == 'boot' &&
            detail.isNotEmpty &&
            detail != 'first-frame') {
          appLog.warning(
              '[Boot] Previous boot stopped at milestone: $detail. '
              'If the app hung on splash, this is where it was stuck.',
              category: LogCategory.system);
        }
      } catch (_) {}
    }());

    // Support phones and tablets in portrait or landscape.
    // Fire-and-forget: safe any time after binding, must not sit in
    // the critical path before runApp.
    if (!kIsWeb) {
      unawaited(SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]).timeout(const Duration(seconds: 2)).then((_) {}, onError: (_) {}));
    }

    // ── Helpers ──
    // Boot milestones persisted to the breadcrumb file so a hung /
    // splash-stuck boot leaves its last completed step on disk for the
    // next launch's logs (see consumption right after 'App started').
    Future<void> bootMark(String milestone) async {
      try {
        await appLog.setBreadcrumb('boot', milestone);
      } catch (_) {}
    }

    Future<T> withTimeout<T>(Future<T> f, String name,
        {Duration timeout = const Duration(seconds: 5)}) async {
      try {
        return await f.timeout(timeout);
      } catch (e, s) {
        appLog.error('Init $name timed out / failed',
            details: '$e\n$s', category: LogCategory.system);
        rethrow;
      }
    }

    // ── CRITICAL PATH: Hive must be ready before SettingsController, but must NEVER block runApp >6s ──
    // Use short timeouts + memory fallback so native launch_background is removed quickly.
    // Hive.initFlutter and SecureKeyStore.init are INDEPENDENT (only
    // HiveService.init needs both) — run them concurrently so wall time
    // is max(), not sum(). On sick KeyStores (code-7 storms seen on
    // Redmi K20 Pro) the sequential version cost up to 8s of black.
    Future<void> initHiveFiles() async {
      try {
        await withTimeout(Hive.initFlutter(), 'Hive.initFlutter',
            timeout: const Duration(seconds: 4));
      } catch (e) {
        appLog.error('Hive.initFlutter failed — trying recovery',
            details: e.toString(), category: LogCategory.system);
        try {
          await Hive.deleteFromDisk().timeout(const Duration(seconds: 3));
          await Hive.initFlutter().timeout(const Duration(seconds: 3));
        } catch (_) {}
      }
    }

    // ── Secure storage for API keys (needed before HiveService for encryption) ──
    Future<void> initKeyStore() async {
      try {
        await withTimeout(
            Get.putAsync(() => SecureKeyStore().init()), 'SecureKeyStore',
            timeout: const Duration(seconds: 4));
      } catch (e) {
        appLog.error('SecureKeyStore init failed — API keys stay in memory',
            details: e.toString(), category: LogCategory.system);
        if (!Get.isRegistered<SecureKeyStore>()) {
          Get.put(SecureKeyStore(), permanent: true);
          unawaited(Get.find<SecureKeyStore>().init());
        }
      }
    }

    await Future.wait([initHiveFiles(), initKeyStore()]);
    await bootMark('storage-ready');
    bool hiveIsFallback = false;

    // ── Hive with encrypted storage ──
    SecureKeyStore? secureKeyStore;
    if (Get.isRegistered<SecureKeyStore>()) {
      secureKeyStore = Get.find<SecureKeyStore>();
    }

    try {
      await withTimeout(
          Get.putAsync(
              () => HiveService().init(secureKeyStore: secureKeyStore)),
          'HiveService',
          timeout: const Duration(seconds: 5));
    } catch (e) {
      appLog.error('HiveService init failed — using memory fallback',
          details: e.toString(), category: LogCategory.system);
      if (!Get.isRegistered<HiveService>()) {
        try {
          await Hive.deleteFromDisk().timeout(const Duration(seconds: 3));
          await Hive.initFlutter().timeout(const Duration(seconds: 3));
          await Get.putAsync(
                  () => HiveService().init(secureKeyStore: secureKeyStore))
              .timeout(const Duration(seconds: 5));
        } catch (_) {
          Get.put(HiveService.fallback());
          hiveIsFallback = true;
        }
      }
    }
    if (!Get.isRegistered<HiveService>()) {
      Get.put(HiveService.fallback());
      hiveIsFallback = true;
    } else {
      try {
        hiveIsFallback = Get.find<HiveService>().isFallback;
      } catch (_) {}
    }
    if (hiveIsFallback) {
      appLog.warning(
          'Running with in-memory storage — settings will not persist until storage is cleared or app is reinstalled',
          category: LogCategory.system);
    }

    // One-time migration: Hive plaintext API keys → secure storage.
    await bootMark('hive-ready');
    try {
      // Bounded like every other critical-path init: a hung secure-storage
      // write must never leave the native splash up forever (the whole
      // migration is idempotent and retried next boot).
      await withTimeout(_migrateApiKeysFromHive(), 'migrateApiKeysFromHive',
          timeout: const Duration(seconds: 4));
    } catch (e) {
      appLog.error('API key migration failed',
          details: e.toString(), category: LogCategory.system);
    }
    await bootMark('migration-done');

    // Settings controller must be initialized before runApp for theme support.
    // Hive fallback ensures this never throws.
    late SettingsController settingsController;
    try {
      settingsController = Get.put(SettingsController());
    } catch (e, s) {
      appLog.error('SettingsController init failed',
          details: '$e\n$s', category: LogCategory.system);
      // Force fallback hive and retry once.
      if (!Get.isRegistered<HiveService>() ||
          !Get.find<HiveService>().isFallback) {
        try {
          if (Get.isRegistered<HiveService>()) {
            Get.delete<HiveService>(force: true);
          }
        } catch (_) {}
        Get.put(HiveService.fallback());
      }
      settingsController = Get.put(SettingsController());
    }

    // Lightweight sync services — no async, never blocks first frame.
    try {
      Get.put(ProfileController());
    } catch (_) {}
    try {
      Get.put(CloudModelController());
      Get.put(InferenceService());
      Get.put(CloudService());
      final memoryService = MemoryService();
      Get.put(memoryService);
      unawaited(memoryService.init().then((_) {}, onError: (_) {}));
      Get.put(UsageTrackerService());
      Get.put(StatsService());
      unawaited(Get.find<StatsService>().init().then((_) {}, onError: (_) {}));
      Get.put(AgentWorkspaceService());
      unawaited(Get.find<AgentWorkspaceService>()
          .init()
          .then((_) {}, onError: (_) {}));
      Get.put(PreviewServerService());
      Get.put(RuntimeManager());
      Get.put(DevServerManager());
      Get.put(CliManagerService());
      unawaited(
          Get.find<CliManagerService>().init().then((_) {}, onError: (_) {}));
      Get.put(CubicWebLogger());
      unawaited(
          Get.find<CubicWebLogger>().init().then((_) {}, onError: (_) {}));
      Get.put(BrowserController());
      // Page-aware browser chat (shared by the full page and split pane).
      Get.put(CubicAiHelperController());
      Get.put(NewsService());
      Get.put(BrowserDownloadService());
      Get.put(BrowserSoundService());
      Get.put(DownloadService());
      final cacheCleaner = Get.put(CacheAutoCleanService());
      unawaited(cacheCleaner.init().then((_) {}, onError: (_) {}));
      Get.put(LocalImageService());
      Get.put(VisionLiveController());
      Get.put(ServerController(), permanent: true);
      Get.put(ModelController());
      // DataSheet vault: SlideSourceSelector (slide maker) reads it without
      // ever opening the DataSheet home, so it must exist from startup.
      Get.put(CubicDataController());
      // TTS — GetxService, async init deferred but instance available immediately.
      Get.put(TtsService());
      unawaited(Get.find<TtsService>().init().then((_) {}, onError: (_) {}));
      Get.put(DeployService());
      // Notification bell builds at t≈0 (Chat is the default tab) — must
      // exist before runApp. (Deferred safePut becomes a no-op guard.)
      Get.put(NotificationHistoryService());
      unawaited(Get.find<NotificationHistoryService>()
          .init()
          .then((_) {}, onError: (_) {}));
    } catch (e, s) {
      appLog.error('Sync service put failed',
          details: '$e\n$s', category: LogCategory.system);
    }

    // Crash reporting — put dummy now, real init deferred.
    CrashReportingService crashReporting;
    if (Get.isRegistered<CrashReportingService>()) {
      crashReporting = Get.find<CrashReportingService>();
    } else {
      crashReporting = Get.put(CrashReportingService());
    }

    FlutterError.onError = (details) {
      FlutterError.presentError(details);
      final message = StringBuffer(details.exceptionAsString());
      // Collect once: rendered into the message AND scanned for the
      // creator element (collectors are pure renderers — single call).
      Iterable<DiagnosticsNode> infoNodes = const [];
      try {
        infoNodes = details.informationCollector?.call() ?? const [];
      } catch (_) {}
      for (final line in infoNodes) {
        message.write('\n$line');
      }
      // ── Diagnostics power-up: Flutter truncates the creator chain
      // with ⋯, which makes layout errors unfixable from the log alone.
      // Capture the FULL untruncated ancestor widget path (private widget
      // names included — they pinpoint the exact file widget) plus the
      // screen environment overflows depend on.
      try {
        message.write(
            '\n--- full widget path (nearest first) ---\n${fullCreatorChain(details, infoNodes)}');
      } catch (_) {}
      try {
        message.write('\n--- environment ---\n${diagnosticEnv()}');
      } catch (_) {}
      final text = message.toString();
      if (text.contains('improper use of a GetX')) {
        // Harmless GetX empty-scope hint, not an app failure: keep it
        // searchable in logs but out of errors, diagnostics and crash
        // reports (it used to file a Crashlytics FATAL per occurrence).
        // Stack is trimmed (GetX rows ship 500+ mount frames); crash
        // reporters are untouched (this only shapes the logged row).
        appLog.debug(
          text,
          details: trimStack(details.stack),
          category: LogCategory.system,
        );
        return;
      }
      appLog.error(
        text,
        details: trimStack(details.stack),
        category: LogCategory.system,
      );
      crashReporting.recordFlutterFatal(details);
    };
    PlatformDispatcher.instance.onError = (error, stack) {
      appLog.error(
        error.toString(),
        details: stack.toString(),
        category: LogCategory.system,
      );
      crashReporting.recordFatal(error, stack, reason: 'platform_dispatcher');
      return true;
    };

    final imageNotifications = Get.put(ImageGenerationNotificationService());

    // ── RUN APP IMMEDIATELY — removes Android launch_background native splash ──
    await bootMark('runapp');
    trace('critical path done (Hive + Settings)');
    runApp(const CubicLMApp());

    // Apply system UI after first frame so Get.mediaQuery is available.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      trace('first frame');
      unawaited(bootMark('first-frame'));
      try {
        settingsController.setThemeMode(settingsController.themeMode.value);
      } catch (_) {}
    });

    // ── DEFERRED HEAVY INIT — after splash (~2.1s) + Home first frame, never janks shimmer ──
    unawaited(Future.delayed(const Duration(milliseconds: 2200),
        () => _initDeferredServices(appLog, imageNotifications)));

    // Auto-configure inference settings based on device RAM (fire-and-forget).
    unawaited(withTimeout(
            Future(() => _autoConfigureForDevice()), 'autoConfigureForDevice',
            timeout: const Duration(seconds: 2))
        .catchError((e) => appLog.error('autoConfigure failed',
            details: e.toString(), category: LogCategory.system)));

    // Keep last model as a quick-load option, but do not auto-load on startup.
    unawaited(withTimeout(
            Future(() => _validateLastModel()), 'validateLastModel',
            timeout: const Duration(seconds: 3))
        .catchError((e) => appLog.error('validateLastModel failed',
            details: e.toString(), category: LogCategory.system)));
  }, (error, stack) async {
    if (Get.isRegistered<AppLogService>()) {
      Get.find<AppLogService>().error(
        'Uncaught zone error: $error',
        details: stack.toString(),
        category: LogCategory.system,
      );
      // Persist now — the app may be about to be killed.
      unawaited(Get.find<AppLogService>().flush());
    }
    if (Get.isRegistered<CrashReportingService>()) {
      await Get.find<CrashReportingService>()
          .recordFatal(error, stack, reason: 'run_zoned_guarded');
    }
  }, zoneSpecification: ZoneSpecification(
    print: (self, parent, zone, line) {
      if (Get.isRegistered<AppLogService>()) {
        Get.find<AppLogService>().info(line);
      } else {
        appLogBuffer.add(line);
      }
      parent.print(zone, line);
    },
  ));
}


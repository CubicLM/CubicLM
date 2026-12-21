part of 'main.dart';

/// Deferred services that previously blocked runApp and caused native splash to hang.
Future<void> _initDeferredServices(AppLogService appLog,
    ImageGenerationNotificationService imageNotifications) async {
  Future<T> withTimeout<T>(Future<T> f, String name,
      {Duration timeout = const Duration(seconds: 4)}) async {
    // No logging here: callers log once with their own context (safePut
    // logs service failures; specific blocks log specifics). Logging here
    // too produced duplicate rows for every timeout.
    return f.timeout(timeout);
  }

  Future<void> safePut<T extends GetxService>(
      Future<T> Function() factory, String name,
      {Duration timeout = const Duration(seconds: 4)}) async {
    if (Get.isRegistered<T>()) return;
    try {
      await withTimeout(Get.putAsync(factory), name, timeout: timeout);
    } catch (e) {
      appLog.error('Service $name failed to init',
          details: e.toString(), category: LogCategory.system);
    }
  }

  await safePut(
      () => NotificationHistoryService().init(), 'NotificationHistoryService',
      timeout: const Duration(seconds: 4));
  await safePut(() => SkillRegistryService().init(), 'SkillRegistryService',
      timeout: const Duration(seconds: 4));
  await safePut(() => McpRegistryService().init(), 'McpRegistryService',
      timeout: const Duration(seconds: 4));
  // ── Agentic workspace (roadmap Phases 1–6) ──
  // Built-in tool registry: file + shell + web + git tools, merged with
  // MCP tools at request time by the cloud providers.
  try {
    if (!Get.isRegistered<ToolRegistry>()) {
      final registry = ToolRegistry();
      registry.registerAll(fileTools());
      registry.registerAll(shellTools());
      registry.registerAll(webTools());
      registry.registerAll(gitTools());
      registry.registerAll(todoTools());
      registry.registerAll(buildTools());
      registry.registerAll(documentTools());
      Get.put(registry, permanent: true);
      unawaited(registry.init());
    }
  } catch (e) {
    appLog.error('Service ToolRegistry failed to init',
        details: e.toString(), category: LogCategory.system);
  }
  await safePut(() => ApiKeyVault().init(), 'ApiKeyVault',
      timeout: const Duration(seconds: 4));
  await safePut(() => CheckpointManager().init(), 'CheckpointManager',
      timeout: const Duration(seconds: 4));
  await safePut(() => WorkspaceManager().init(), 'WorkspaceManager',
      timeout: const Duration(seconds: 4));
  await safePut(() => TerminalService().init(), 'TerminalService',
      timeout: const Duration(seconds: 4));
  await safePut(() => AgentRunner().init(), 'AgentRunner',
      timeout: const Duration(seconds: 4));
  await safePut(() => SandboxManager().init(), 'SandboxManager',
      timeout: const Duration(seconds: 4));
  await safePut(() => RuntimeInstaller().init(), 'RuntimeInstaller',
      timeout: const Duration(seconds: 4));
  await safePut(() => AgentProgressService().init(), 'AgentProgressService',
      timeout: const Duration(seconds: 4));
  await safePut(() => ApkInstallerService().init(), 'ApkInstallerService',
      timeout: const Duration(seconds: 4));
  Get.put(FileWatcherController());
  // DeviceInfo probes hardware (getprop/Vulkan) — slow devices need room.
  await safePut(() => DeviceInfoService().init(), 'DeviceInfoService',
      timeout: const Duration(seconds: 10));
  await safePut(() => UpdateService().init(), 'UpdateService',
      timeout: const Duration(seconds: 4));
  Get.put(VectorService());
  Get.put(CodeInterpreterService());
  Get.put(ToolService());
  // Kick off auto-check (3s delay + 24h throttle inside the service),
  // honoring the Update-center "Check automatically" pref.
  try {
    if (Get.isRegistered<UpdateService>()) {
      final svc = Get.find<UpdateService>();
      if (svc.autoCheck.value) unawaited(svc.check());
    }
  } catch (_) {}

  // Upgrade crash reporting from dummy to real.
  try {
    final cr = Get.find<CrashReportingService>();
    await withTimeout(cr.init(), 'CrashReportingService',
        timeout: const Duration(seconds: 4));
  } catch (e) {
    appLog.error('Service CrashReportingService failed to init',
        details: e.toString(), category: LogCategory.system);
  }

  try {
    await withTimeout(imageNotifications.init(), 'ImageNotifications.init',
        timeout: const Duration(seconds: 4));
  } catch (e) {
    appLog.error('ImageNotifications.init failed',
        details: e.toString(), category: LogCategory.system);
  }
  try {
    await withTimeout(imageNotifications.configureBackgroundService(),
        'ImageNotifications.configureBackgroundService',
        timeout: const Duration(seconds: 4));
  } catch (e) {
    appLog.error('ImageNotifications.configureBackgroundService failed',
        details: e.toString(), category: LogCategory.system);
  }
  final bootMs =
      DateTime.now().difference(_bootStart ?? DateTime.now()).inMilliseconds;
  appLog.info('[boot +${bootMs}ms] deferred init done',
      category: LogCategory.system);
}

/// Process start, captured before anything else for boot tracing.
DateTime? _bootStart;

Future<void> _migrateApiKeysFromHive() async {
  if (!Get.isRegistered<HiveService>() || !Get.isRegistered<SecureKeyStore>()) {
    return;
  }
  final hive = Get.find<HiveService>();
  if (hive.isFallback) return;
  if (hive.getSetting<bool>('api_keys_migrated_to_secure') ?? false) return;
  final keys = Get.find<SecureKeyStore>();
  const optionKeys = [
    AppConstants.keyOpenaiKey,
    AppConstants.keyAnthropicKey,
    AppConstants.keyGoogleKey,
    AppConstants.keyKimiKey,
    AppConstants.keyStabilityKey,
    AppConstants.keyNvidiaKey,
    AppConstants.keyOpenRouterKey,
    AppConstants.keyDeepSeekKey,
    AppConstants.keyZaiKey,
    AppConstants.keyGroqKey,
    AppConstants.keyMistralKey,
    AppConstants.keyTogetherKey,
    AppConstants.keyXaiKey,
    AppConstants.keyPerplexityKey,
    AppConstants.keyCerebrasKey,
    AppConstants.keyFireworksKey,
    AppConstants.keyCohereKey,
    AppConstants.keyHuggingFaceKey,
    AppConstants.keyXkiroKey,
    AppConstants.keyTokenRouterKey,
    AppConstants.keyCustomCloudKey,
    AppConstants.keyServerApiKey,
  ];
  var moved = 0;
  for (final k in optionKeys) {
    final legacy = hive.getSetting<String>(k);
    if (legacy != null && legacy.isNotEmpty && keys.read(k).isEmpty) {
      await keys.write(k, legacy);
      moved++;
    }
    await hive.deleteSetting(k);
  }
  // Custom-profile inline keys → per-profile secure slots
  final raw = hive.getSetting<List>(AppConstants.keyCustomCloudProfiles);
  if (raw != null) {
    for (var i = 0; i < raw.length; i++) {
      final m = raw[i];
      if (m is Map) {
        final ak = m['apiKey']?.toString() ?? '';
        if (ak.isNotEmpty) {
          final perKey = '${AppConstants.keyCustomCloudKey}_p$i';
          if (keys.read(perKey).isEmpty) {
            await keys.write(perKey, ak);
            moved++;
          }
        }
      }
    }
    // Wipe inline keys from the persisted list
    final sanitized = raw.map((e) {
      if (e is Map) {
        final copy = Map<String, dynamic>.from(e);
        copy['apiKey'] = '';
        return copy;
      }
      return e;
    }).toList();
    await hive.setSetting(AppConstants.keyCustomCloudProfiles, sanitized);
  }
  await hive.setSetting('api_keys_migrated_to_secure', true);
  if (moved > 0) {
    Get.find<AppLogService>().info(
        '[Migration] Moved $moved API keys Hive -> secure storage',
        category: LogCategory.system);
  }
}

/// Validates that remembered models still exist on disk.
/// Does NOT auto-load — the HomeView will ask the user on first launch.
void _validateLastModel() async {
  if (!Get.isRegistered<HiveService>() ||
      !Get.isRegistered<DownloadService>()) {
    return;
  }
  final hive = Get.find<HiveService>();
  final downloadService = Get.find<DownloadService>();

  // Validate last text/LLM model
  final textModelName = hive.getSetting<String>(AppConstants.keyLocalModelName);
  final textModelPath = hive.getSetting<String>(AppConstants.keyLocalModelPath);
  if (textModelName != null &&
      textModelName.isNotEmpty &&
      textModelPath != null &&
      textModelPath.isNotEmpty) {
    if (!await downloadService.isModelDownloaded(textModelName)) {
      await hive.setSetting(AppConstants.keyLocalModelPath, '');
      await hive.setSetting(AppConstants.keyLocalModelName, '');
    }
  }

  // Validate last image model
  final imageModelName =
      hive.getSetting<String>(AppConstants.keyImageModelName);
  final imageModelPath =
      hive.getSetting<String>(AppConstants.keyImageModelPath);
  if (imageModelName != null &&
      imageModelName.isNotEmpty &&
      imageModelPath != null &&
      imageModelPath.isNotEmpty) {
    if (!await downloadService.isModelDownloaded(imageModelName)) {
      await hive.setSetting(AppConstants.keyImageModelPath, '');
      await hive.setSetting(AppConstants.keyImageModelName, '');
    }
  }
}

/// Auto-set optimized inference params based on device RAM (only on first launch).
void _autoConfigureForDevice() {
  if (!Get.isRegistered<HiveService>() ||
      !Get.isRegistered<DeviceInfoService>()) {
    return;
  }
  final hive = Get.find<HiveService>();
  final device = Get.find<DeviceInfoService>();

  // Only auto-configure if user hasn't already set values (first launch)
  final hasConfigured =
      hive.getSetting<bool>('device_auto_configured') ?? false;
  if (hasConfigured) return;

  hive.setSetting(AppConstants.keyContextSize, device.recommendedContextSize);
  hive.setSetting(AppConstants.keyMaxTokens, device.recommendedMaxTokens);
  hive.setSetting(AppConstants.keyTemperature, 0.3);
  hive.setSetting('device_auto_configured', true);

  Get.find<AppLogService>().info(
      '[AutoConfig] Set context=${device.recommendedContextSize}, '
      'maxTokens=${device.recommendedMaxTokens} for ${device.totalRamGB.value.toStringAsFixed(1)}GB RAM',
      category: LogCategory.system);
}


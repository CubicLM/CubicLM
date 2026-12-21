part of 'main.dart';

class CubicLMApp extends StatelessWidget {
  const CubicLMApp({super.key});

  @override
  Widget build(BuildContext context) {
    // SettingsController is put before runApp, but guard for fallback / hot-restart.
    if (!Get.isRegistered<SettingsController>()) {
      return GetMaterialApp(
        title: 'CubicLM',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: ThemeMode.system,
        initialRoute: AppRoutes.splash,
        getPages: AppPages.pages,
        translations: AppTranslations(),
        locale: AppLanguage.localeFromCode('en'),
        fallbackLocale: AppLanguage.localeFromCode('en'),
        navigatorObservers: [LogRouteObserver()],
      );
    }
    final settings = Get.find<SettingsController>();
    return DynamicColorBuilder(builder: (lightDynamic, dark) {
      return Obx(() {
        final themeMode = settings.themeMode.value;
        final scale = settings.fontScale.value;
        final currentLocale = settings.locale.value.locale;
        final accent = settings.customAccentColor.value;
        final family = settings.selectedFontFamily.value;
        final dynamicColor = settings.dynamicColorEnabled.value;
        final isBold = settings.isBoldTheme.value;

        final lightTheme = AppTheme.buildTheme(
          Brightness.light,
          accentColor: accent,
          fontFamily: family,
          seedColor: dynamicColor ? lightDynamic?.primary : null,
          isBold: isBold,
        );
        final darkTheme = AppTheme.buildTheme(
          Brightness.dark,
          accentColor: accent,
          fontFamily: family,
          seedColor: dynamicColor ? dark?.primary : null,
          isBold: isBold,
        );

        return GetMaterialApp(
          title: 'CubicLM',
          debugShowCheckedModeBanner: false,
          theme: lightTheme,
          darkTheme: darkTheme,
          themeMode: themeMode,
          initialRoute: AppRoutes.splash,
          getPages: AppPages.pages,
          translations: AppTranslations(),
          locale: currentLocale,
          fallbackLocale: AppLanguage.localeFromCode('en'),
          // Route trail for System Logs: every push/pop (pages, dialogs,
          // bottom sheets) is recorded so error rows name what was open.
          navigatorObservers: [LogRouteObserver()],
          builder: (ctx, child) => MediaQuery(
            data: MediaQuery.of(ctx).copyWith(
              textScaler: TextScaler.linear(scale),
            ),
            child: LockGate(child: child!),
          ),
        );
      });
    });
  }
}

/// ── App Lock gate ────────────────────────────────────────────────────
/// When App Lock is enabled, covers the whole app with an unlock screen
/// on launch and every time the app returns from the background.
class LockGate extends StatefulWidget {
  final Widget child;
  const LockGate({super.key, required this.child});

  @override
  State<LockGate> createState() => _LockGateState();
}

class _LockGateState extends State<LockGate>
    with WidgetsBindingObserver, WindowListener {
  bool _authAttempted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Desktop has no mobile lifecycle — window blur (Alt-Tab/minimize)
    // must arm the lock too. Android never touches window_manager.
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.windows) {
      windowManager.addListener(this);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeAuth());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.windows) {
      windowManager.removeListener(this);
    }
    super.dispose();
  }

  /// window_manager: losing focus counts as "background" on desktop.
  @override
  void onWindowBlur() {
    final settings = _settings();
    if (settings == null) return;
    if (settings.appLockEnabled.value) settings.isLocked.value = true;
    // Desktop never hits AppLifecycleState.paused, so snapshot a
    // streaming draft here too (same kill-recovery as Android).
    try {
      if (Get.isRegistered<ChatController>()) {
        Get.find<ChatController>().saveStreamingDraft();
      }
    } catch (_) {}
  }

  /// window_manager: close is intercepted (setPreventClose at startup).
  /// Destroy immediately when idle; confirm when a reply is generating
  /// or models are downloading so work isn't killed silently.
  @override
  void onWindowClose() async {
    var busyReason = '';
    try {
      if (Get.isRegistered<ChatController>()) {
        final chat = Get.find<ChatController>();
        if (chat.isLoading.value || chat.isStreaming.value) {
          busyReason = 'A reply is still generating.';
        }
      }
      if (busyReason.isEmpty && Get.isRegistered<ModelController>()) {
        if (Get.find<ModelController>().activeDownloads.isNotEmpty) {
          busyReason = 'Model downloads are still in progress.';
        }
      }
    } catch (_) {}
    if (busyReason.isEmpty) {
      await windowManager.destroy();
      return;
    }
    final quit = await Get.dialog<bool>(
      AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Quit CubicLM?'),
        content: Text('$busyReason Quitting now will stop it.'),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Get.back(result: true),
            child: const Text('Quit anyway'),
          ),
        ],
      ),
    );
    if (quit == true) await windowManager.destroy();
  }

  SettingsController? _settings() {
    try {
      if (Get.isRegistered<SettingsController>()) {
        return Get.find<SettingsController>();
      }
    } catch (_) {}
    return null;
  }

  void _maybeAuth() async {
    if (_authAttempted) return;
    final settings = _settings();
    if (settings == null) return;
    if (settings.appLockEnabled.value && settings.isLocked.value) {
      _authAttempted = true;
      // Wait for biometric detection: authenticating before it completes
      // fail-opens the lock on first launch (race).
      await settings.biometricsReady;
      if (!mounted) return;
      _authenticate(settings);
    }
  }

  DateTime? _backgroundedAt;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final settings = _settings();
    if (settings == null) return;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _backgroundedAt = DateTime.now();
      // Timeout 0 locks at once; timed mode decides on resume.
      if (settings.appLockEnabled.value &&
          settings.lockTimeoutMinutes.value <= 0) {
        settings.isLocked.value = true;
      }
      // Hands-free must not keep listening in the background.
      // Streaming answers snapshot a pause-draft (kill recovery).
      try {
        if (Get.isRegistered<ChatController>()) {
          final chat = Get.find<ChatController>();
          if (chat.voiceMode.value) chat.setVoiceMode(false);
          chat.saveStreamingDraft();
        }
      } catch (_) {}
    } else if (state == AppLifecycleState.resumed) {
      final t = settings.lockTimeoutMinutes.value;
      if (settings.appLockEnabled.value && !settings.isLocked.value && t > 0) {
        final bg = _backgroundedAt;
        if (bg != null && DateTime.now().difference(bg).inMinutes >= t) {
          settings.isLocked.value = true;
        }
      }
      if (settings.isLocked.value) _authenticate(settings);
      // Pick up Android share-target text (warm resume).
      try {
        if (Get.isRegistered<ChatController>()) {
          unawaited(Get.find<ChatController>().checkSharedText());
        }
      } catch (_) {}
    }
  }

  Future<void> _authenticate(SettingsController settings) async {
    final ok = await settings.authenticate();
    if (!mounted) return;
    if (ok) settings.isLocked.value = false;
    // On failure the lock screen stays up with a manual retry button.
  }

  @override
  Widget build(BuildContext context) {
    final settings = _settings();
    if (settings == null) return widget.child;
    return Obx(() {
      final locked = settings.appLockEnabled.value && settings.isLocked.value;
      if (!locked) return widget.child;
      return _LockScreen(onUnlock: () => _authenticate(settings));
    });
  }
}

class _LockScreen extends StatelessWidget {
  final VoidCallback onUnlock;
  const _LockScreen({required this.onUnlock});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: isDark ? const Color(0xFF0D0D0F) : const Color(0xFFF8F4ED),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: const Color(0xFFFF4D00).withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.lock_rounded,
                  size: 40, color: Color(0xFFFF4D00)),
            ),
            const SizedBox(height: 24),
            Text(
              'CubicLM is locked',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white : const Color(0xFF1C1C1E),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Authenticate to continue',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 14,
                color: isDark ? Colors.white60 : Colors.black54,
              ),
            ),
            const SizedBox(height: 28),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFFF4D00),
                padding:
                    const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
              ),
              onPressed: onUnlock,
              icon: const Icon(Icons.fingerprint_rounded, size: 22),
              label: Text(
                'Unlock',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 15, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

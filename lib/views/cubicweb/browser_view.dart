/// CubicWeb Browser: privacy-focused in-app browser for the Toolkit.
///
/// - Multi-tab support via BrowserController (capped, session-only history).
/// - Static ad-block list + per-site allowlist, Reader Mode, Forced Dark.
/// - Downloads, find-in-page, long-press actions, bookmarks, error pages.
/// - Bottom navigation for better ergonomics.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:path_provider/path_provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../controllers/browser_controller.dart';
import '../../controllers/chat_controller.dart';
import '../../controllers/cubic_ai_helper_controller.dart';
import '../../controllers/home_controller.dart';
import '../../controllers/settings_controller.dart';
import '../../services/browser/adblock_service.dart';
import '../../services/browser/browser_download_service.dart';
import '../../services/browser/news_service.dart';
import '../../services/device_info_service.dart';
import '../../services/stats_service.dart';
import '../../services/tts_service.dart';
import '../../theme/design_tokens.dart';
import '../../utils/browser_utils.dart';
import '../../utils/export_file.dart';
import '../../widgets/site_favicon.dart';
import '../../widgets/voice_overlay.dart';
import 'browser_files_view.dart';
import 'cubic_ai_helper_view.dart';
import 'qr_scanner_view.dart';

part 'browser_sheets_menu.dart';
part 'browser_sheets_library.dart';
part 'browser_sheets_ai.dart';
part 'browser_sheets_engine.dart';
part 'browser_home.dart';
part 'browser_actions.dart';
part 'browser_navigation.dart';
part 'browser_page_tools.dart';
part 'browser_ai_tools.dart';
part 'browser_bottombar.dart';
part 'browser_overlays.dart';
part 'browser_reader.dart';
part 'browser_tabs.dart';
part 'browser_topbar.dart';
part 'browser_webview.dart';

class BrowserView extends StatefulWidget {
  /// Optional start URL (research source tap opens it directly).
  final String? initialUrl;
  const BrowserView({super.key, this.initialUrl});

  static bool looksLikeSearch(String s) {
    if (s.contains(' ')) return true;
    if (s.contains('://')) return false;
    if (s.contains(':')) return false;
    return !s.contains('.');
  }

  /// Default-engine (DuckDuckGo) search URL. Kept for compatibility;
  /// the view routes through the user's chosen engine instead.
  static String searchUrl(String query) =>
      BrowserSearchEngines.searchUrl(BrowserSearchEngines.defaultId, query);

  static void pushCapped(List<String> stack, String url, [int cap = 50]) {
    stack.add(url);
    while (stack.length > cap) {
      stack.removeAt(0);
    }
  }

  @override
  State<BrowserView> createState() => _BrowserViewState();
}

class _BrowserViewState extends State<BrowserView> {
  final BrowserController _browser = Get.find<BrowserController>();
  SettingsController get _settings => Get.find<SettingsController>();
  String? _pipUrl;
  Offset _pipPos = const Offset(20, 100);

  final _urlCtrl = TextEditingController();
  final _findCtrl = TextEditingController();
  final List<Worker> _workers = [];

  /// Opera-style search suggestions (DuckDuckGo autocomplete, no key).
  final _suggestFocus = FocusNode();
  final RxList<String> _suggestions = <String>[].obs;
  Timer? _suggestTimer;
  int _suggestSeq = 0;

  /// Cached ad-block state — refreshed via workers so the per-request
  /// interceptor never calls Get.find (hot path).
  bool _adblockOn = true;
  bool _dataSaverOn = false;
  bool _extremeModeOn = false;
  Set<String> _allowlist = {};

  final RxBool _voiceActive = false.obs;
  final RxBool _isListening = false.obs;
  final RxString _voiceText = ''.obs;
  final SpeechToText _speech = SpeechToText();
  final RxBool _isReading = false.obs;

  Color _parseColor(String? hex, Color fallback) {
    if (hex == null || !hex.startsWith('#')) return fallback;
    try {
      return Color(int.parse(hex.replaceFirst('#', '0xFF')));
    } catch (_) {
      return fallback;
    }
  }

  bool _finding = false;
  double _readerFontSize = 18;

  @override
  void initState() {
    super.initState();
    AdblockService.ensureLoaded();
    _adblockOn = _settings.adblockEnabled.value;
    _dataSaverOn = _settings.browserDataSaver.value;
    _extremeModeOn = _settings.browserExtremeTextMode.value;
    _allowlist = _settings.browserAllowlist.toSet();
    // Sync URL bar with current tab
    _workers.add(ever(_browser.currentTabIndex, (_) => _syncUrl()));
    _workers.add(ever(_settings.adblockEnabled, (v) => _adblockOn = v));
    _workers.add(ever(_settings.browserDataSaver, (v) {
      _dataSaverOn = v;
      _updateSettingsForAllTabs();
    }));
    _workers.add(ever(_settings.browserExtremeTextMode, (v) {
      _extremeModeOn = v;
      _updateSettingsForAllTabs();
    }));
    _workers.add(ever(
        _settings.browserAllowlist, (_) => _allowlist = _settings.browserAllowlist.toSet()));
    _workers.add(ever(
        _settings.browserTextZoom, (_) => _updateSettingsForAllTabs()));
    _suggestFocus.addListener(() {
      if (!_suggestFocus.hasFocus) _suggestions.clear();
    });
    // The helper (full page or split pane) reads this closure for every
    // message, so its context follows whichever tab is currently active.
    CubicAiHelperController.bind(_currentPageSnapshot);
    _syncUrl();
    // Deep-link start URL (e.g. Builder research source tap).
    final start = widget.initialUrl;
    if (start != null && start.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _go(start.trim());
      });
    }
    _checkClipboard();
    Get.find<NewsService>().fetchNews();

    _workers.add(ever(_browser.currentTabIndex, (index) {
      if (index >= 0 && index < _browser.tabs.length) {
        final t = _browser.tabs[index];
        if (t.isHibernated.value) {
          t.isHibernated.value = false;
          _reload(t);
        }
      }
    }));
  }

  void _haptic() {
    if (_settings.browserHapticsEnabled.value) {
      HapticFeedback.lightImpact();
    }
  }

  /// setState bridge for part-file extensions: protected [State.setState]
  /// isn't callable from extensions, so parts refresh through this.
  void refreshBrowserUi(VoidCallback fn) => setState(fn);

  Future<void> _checkClipboard() async {
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final text = data?.text?.trim() ?? '';
      if (text.isEmpty) return;
      if (text.startsWith('http://') || text.startsWith('https://')) {
        _showClipboardSnackbar(text);
      }
    } catch (_) {}
  }

  Future<void> _triggerAiSearchInsight(String query) async {
    await _openCubicAiHelper(
      prompt: 'Give me a brief 2-sentence expert overview of this search topic: "$query".',
    );
  }

  void _showClipboardSnackbar(String url) {
    Get.snackbar(
      'Link in Clipboard',
      url,
      snackPosition: SnackPosition.TOP,
      duration: const Duration(seconds: 5),
      mainButton: TextButton(
        onPressed: () {
          Get.closeAllSnackbars();
          _go(url);
        },
        child: const Text('Open'),
      ),
    );
  }

  void _updateSettingsForAllTabs() {
    for (final tab in _browser.tabs) {
      tab.webController?.setSettings(
          settings: InAppWebViewSettings(
        blockNetworkImage: _dataSaverOn,
        javaScriptEnabled: !_extremeModeOn,
        textZoom: _settings.browserTextZoom.value,
      ));
    }
  }

  void _syncUrl() {
    final tab = _browser.currentTab;
    if (tab != null && _urlCtrl.text != tab.url.value) {
      _urlCtrl.text = tab.url.value;
    }
    _suggestions.clear();
  }

  /// Debounced address-bar suggestions (search text only, never URLs).
  void _onUrlChanged(String v) {
    _suggestTimer?.cancel();
    final q = v.trim();
    if (!_suggestFocus.hasFocus ||
        q.length < 2 ||
        !BrowserView.looksLikeSearch(q)) {
      if (_suggestions.isNotEmpty) _suggestions.clear();
      return;
    }
    _suggestTimer =
        Timer(const Duration(milliseconds: 350), () => _fetchSuggest(q));
  }

  Future<void> _fetchSuggest(String q) async {
    final seq = ++_suggestSeq;
    try {
      final res = await http
          .get(Uri.parse(
              'https://duckduckgo.com/ac/?q=${Uri.encodeComponent(q)}'))
          .timeout(const Duration(seconds: 6));
      if (seq != _suggestSeq || res.statusCode != 200) return;
      final list = jsonDecode(res.body);
      if (list is! List) return;
      final out = <String>[];
      for (final e in list) {
        if (e is Map && e['phrase'] is String) {
          final p = (e['phrase'] as String).trim();
          if (p.isNotEmpty && !out.contains(p)) out.add(p);
        }
        if (out.length >= 6) break;
      }
      _suggestions.assignAll(out);
    } catch (_) {}
  }

  @override
  void dispose() {
    for (final w in _workers) {
      w.dispose();
    }
    _suggestTimer?.cancel();
    _suggestFocus.dispose();
    _urlCtrl.dispose();
    _findCtrl.dispose();
    super.dispose();
  }

  void _toast(String title, String message) {
    Get.snackbar(title, message, snackPosition: SnackPosition.BOTTOM);
  }

  /// Rebuild trigger for part-file extensions (setState is @protected).
  void applyState(VoidCallback fn) => setState(fn);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Obx(() {
      final custom = _settings.browserCustomTheme;
      final bgColor =
          _parseColor(custom['bg'], isDark ? Dt.canvasDark : Dt.canvas);

      return Stack(
        children: [
          Scaffold(
            backgroundColor: bgColor,
            body: SafeArea(
              child: Column(children: [
                Obx(() => _suggestions.isEmpty
                    ? const SizedBox.shrink()
                    : _buildSuggestBox(context, isDark)),
                // Single top bar for both home and browsing — the extra
                // unconditional copy below used to render a second
                // identical address bar on every loaded page.
                _buildTopBar(context, isDark),
                if (_finding) _buildFindBar(context, isDark),
                Expanded(
                  child: Obx(() {
                    final tab = _browser.currentTab;
                    if (tab == null) return _emptyState(context, isDark);
                    final isSplit = _settings.browserSplitEnabled.value;

                    return Row(
                      children: [
                        Expanded(
                          flex: 1,
                          child: Stack(children: [
                            IndexedStack(
                              index: _browser.currentTabIndex.value,
                              children: _browser.tabs
                                  .map((t) => _buildWebView(t, isDark))
                                  .toList(),
                            ),
                            if (tab.url.value.isEmpty || tab.url.value == 'about:blank')
                              Positioned.fill(
                                  child: Container(
                                      color: bgColor,
                                      child: _emptyState(context, isDark))),
                            if (tab.errorDesc.value.isNotEmpty &&
                                tab.url.value.isNotEmpty)
                              Positioned.fill(
                                  child: Container(
                                      color: bgColor,
                                      child:
                                          _buildErrorView(context, isDark, tab))),
                          ]),
                        ),
                        if (isSplit) ...[
                          const VerticalDivider(width: 1),
                          Expanded(
                            flex: 1,
                            child: _buildSplitWindow(context, isDark),
                          ),
                        ],
                      ],
                    );
                  }),
                ),
                _buildBottomBar(context, isDark),
              ]),
            ),
          ),
          if (_pipUrl != null) _buildPipOverlay(isDark),
          Obx(() {
            if (!_voiceActive.value) return const SizedBox.shrink();
            return VoiceOverlay(
              isListening: _isListening.value,
              isSpeaking: _isReading.value,
              text: _voiceText.value,
              onStop: () => _voiceActive.value = false,
            );
          }),
          Obx(() {
            final intensity = _settings.browserNightIntensity.value;
            if (intensity <= 0) return const SizedBox.shrink();
            return Positioned.fill(
              child: IgnorePointer(
                child:
                    Container(color: Colors.black.withValues(alpha: intensity)),
              ),
            );
          }),
        ],
      );
    });
  }

}


part of 'browser_view.dart';

extension _BrowserPageTools on _BrowserViewState {
  Future<void> _saveForOffline(WebTab tab) async {
    if (tab.url.value.isEmpty || tab.url.value == 'about:blank') return;
    try {
      final dir = await getApplicationDocumentsDirectory();
      final offlineDir = Directory('${dir.path}/offline_pages');
      if (!await offlineDir.exists()) {
        await offlineDir.create(recursive: true);
      }
      final filename = '${DateTime.now().millisecondsSinceEpoch}.mhtml';
      final savePath = '${offlineDir.path}/$filename';
      
      await tab.webController?.saveWebArchive(filePath: savePath, autoname: false);
      
      await _browser.saveOfflinePage(
        title: tab.title.value,
        url: tab.url.value,
        path: savePath,
      );

      Get.snackbar(
        'Saved for Offline',
        tab.title.value,
        snackPosition: SnackPosition.BOTTOM,
        mainButton: TextButton(
          onPressed: () {
            Get.closeAllSnackbars();
            _showSavedPagesSheet(context, Theme.of(context).brightness == Brightness.dark);
          },
          child: const Text('View'),
        ),
      );
    } catch (e) {
      _toast('Save failed', e.toString());
    }
  }

  Future<void> _saveAsPdf(WebTab tab) async {
    try {
      await tab.webController?.printCurrentPage();
    } catch (e) {
      _toast('Print failed', 'Not supported on this device.');
    }
  }

  Future<void> _reload(WebTab tab) async {
    _haptic();
    tab.errorDesc.value = '';
    try {
      await tab.webController?.reload();
    } catch (_) {}
  }

  Future<void> _stop(WebTab tab) async {
    try {
      await tab.webController?.stopLoading();
    } catch (_) {}
    tab.loading.value = false;
    tab.progress.value = 0;
    try {
      await tab.pullCtrl?.endRefreshing();
    } catch (_) {}
  }


  Future<Map<String, String>?> _extractPage(WebTab tab) async {
    if (tab.url.value.isEmpty) return null;
    try {
      final raw = await tab.webController
          ?.evaluateJavascript(source: AdblockService.extractJs);
      String title = '';
      String text = '';
      if (raw is Map) {
        title = '${raw['title'] ?? ''}';
        text = '${raw['text'] ?? ''}';
      } else if (raw is String && raw.isNotEmpty) {
        try {
          final decoded = jsonDecode(raw);
          if (decoded is Map) {
            title = '${decoded['title'] ?? ''}';
            text = '${decoded['text'] ?? ''}';
          }
        } catch (_) {}
      }
      text = text.trim();
      if (text.isEmpty) return null;
      return {'title': title, 'text': text};
    } catch (_) {
      return null;
    }
  }

  Future<void> _extractToChat(WebTab tab) async {
    final page = await _extractPage(tab);
    if (page == null) {
      _toast('Empty page', 'No readable text found.');
      return;
    }
    if (!Get.isRegistered<ChatController>()) return;
    Get.find<ChatController>()
        .insertBrowserExtract(page['title']!, tab.url.value, page['text']!);
    _toast('Added to chat', 'Page text is in the composer.');
  }

  /// A fresh snapshot of whichever tab is active *at call time* — the helper
  /// re-reads it for every message so switching tabs changes its context.
  Future<Map<String, String>?> _currentPageSnapshot() async {
    final tab = _browser.currentTab;
    if (tab == null ||
        tab.url.value.isEmpty ||
        tab.url.value == 'about:blank') {
      return null;
    }
    // Read the live DOM directly (bigger budget than the 12k quick extract)
    // so the helper can reason about long articles too.
    try {
      final raw = await tab.webController?.evaluateJavascript(
        source:
            '(function(){return JSON.stringify({title:(document.title||"").slice(0,200),'
            'text:(document.body?document.body.innerText:"")});})()',
      );
      String title = '';
      String text = '';
      if (raw is Map) {
        title = '${raw['title'] ?? ''}';
        text = '${raw['text'] ?? ''}';
      } else if (raw is String && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          title = '${decoded['title'] ?? ''}';
          text = '${decoded['text'] ?? ''}';
        }
      }
      if (text.trim().isNotEmpty) {
        return {
          'title': title.trim().isEmpty ? tab.title.value : title.trim(),
          'url': tab.url.value,
          'text': text.trim().length > 30000
              ? text.trim().substring(0, 30000)
              : text.trim(),
        };
      }
    } catch (_) {}
    // Fallback to the shared, bounded extractor.
    final page = await _extractPage(tab);
    if (page == null) return null;
    return {
      'title': (page['title'] ?? '').isEmpty ? tab.title.value : page['title']!,
      'url': tab.url.value,
      'text': page['text'] ?? '',
    };
  }

  /// Opens the standalone CubicAi Helper chat page (never the old notes drawer).
  Future<void> _openCubicAiHelper({String? prompt, String? extraContext}) async {
    CubicAiHelperController.bind(
      _currentPageSnapshot,
      initialPrompt: prompt,
      extraContext: extraContext,
    );
    await Get.to(() => const CubicAiHelperView());
  }

  Future<void> _autoFillIdentity(WebTab tab) async {
    final identity = _settings.browserIdentity;
    if (identity.isEmpty) return;

    final json = jsonEncode(identity);
    await tab.webController?.evaluateJavascript(source: """
      (function() {
        var data = $json;
        var inputs = document.querySelectorAll('input');
        for (var i = 0; i < inputs.length; i++) {
          var input = inputs[i];
          var name = (input.name || input.id || input.placeholder || '').toLowerCase();
          
          if (name.includes('name') && data['name']) input.value = data['name'];
          if (name.includes('email') && data['email']) input.value = data['email'];
          if ((name.includes('phone') || name.includes('tel')) && data['phone']) input.value = data['phone'];
          if (name.includes('address') && data['address']) input.value = data['address'];
          if (name.includes('city') && data['city']) input.value = data['city'];
          if (name.includes('zip') && data['zip']) input.value = data['zip'];
          
          // Trigger input events
          input.dispatchEvent(new Event('input', { bubbles: true }));
          input.dispatchEvent(new Event('change', { bubbles: true }));
        }
      })();
    """);
    _toast('Auto-fill', 'Fields populated.');
  }

  Future<void> _toggleDarkMode(WebTab tab) async {
    final next = !_settings.browserForcedDark.value;
    await _settings.setBrowserForcedDark(next);
    try {
      await tab.webController?.evaluateJavascript(
          source: next ? AdblockService.darkModeJs : AdblockService.lightModeJs);
    } catch (_) {}
  }

  Future<void> _toggleDesktopMode(WebTab tab) async {
    tab.desktopMode.toggle();
    try {
      final ua = tab.desktopMode.value
          ? kDesktopUserAgent
          : (tab.defaultUa ?? '');
      await tab.webController
          ?.setSettings(settings: InAppWebViewSettings(userAgent: ua));
      await tab.webController?.reload();
    } catch (_) {}
    _toast(tab.desktopMode.value ? 'Desktop mode' : 'Mobile mode',
        tab.desktopMode.value ? 'Reloading as desktop…' : 'Reloading…');
  }

  Future<void> _injectBlockedSelectors(WebTab tab) async {
    final host = AdblockService.hostOf(tab.url.value);
    if (host == null) return;
    final selectors = _settings.browserBlockedSelectors[host];
    if (selectors == null || selectors.isEmpty) return;

    final css = selectors.map((s) => '$s { display: none !important; }').join(' ');
    await tab.webController?.evaluateJavascript(source: """
      (function() {
        var style = document.createElement('style');
        style.innerText = '$css';
        document.head.appendChild(style);
      })();
    """);
  }

  Future<void> _startElementPicker(WebTab tab) async {
    _toast('Element Picker', 'Tap any element to block it.');
    await tab.webController?.evaluateJavascript(source: AdblockService.elementPickerJs);
  }

  void _showQrHandoff(WebTab tab) {
    // Encode URL and any other useful data
    final data = {
      'url': tab.url.value,
      'title': tab.title.value,
      'source': 'CubicLM Mobile',
    };
    _showQrGenerator(jsonEncode(data));
  }

  Future<void> _checkSiteRules(WebTab tab) async {
    final host = AdblockService.hostOf(tab.url.value);
    if (host == null) return;
    final rule = _settings.browserSiteAiRules[host];
    if (rule == null) return;

    if (rule == 'summarize') {
      _summarizePage(tab);
    } else if (rule == 'skim') {
      _skimPage(tab);
    }
  }

  void _showSiteRulesSheet(WebTab tab) {
    final host = AdblockService.hostOf(tab.url.value) ?? '';
    Get.bottomSheet(
      Container(
        padding: const EdgeInsets.all(20),
        decoration: _sheetDecor(Theme.of(context).brightness == Brightness.dark),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _sheetHandle(),
            Text('AI Rules for $host', style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            ListTile(
              leading: const Icon(LucideIcons.list),
              title: const Text('Auto-Summarize on Load'),
              trailing: Obx(() => Switch(
                value: _settings.browserSiteAiRules[host] == 'summarize',
                onChanged: (v) => v ? _settings.addSiteAiRule(host, 'summarize') : _settings.removeSiteAiRule(host),
              )),
            ),
            ListTile(
              leading: const Icon(LucideIcons.eye),
              title: const Text('Auto-Skim on Load'),
              trailing: Obx(() => Switch(
                value: _settings.browserSiteAiRules[host] == 'skim',
                onChanged: (v) => v ? _settings.addSiteAiRule(host, 'skim') : _settings.removeSiteAiRule(host),
              )),
            ),
          ],
        ),
      ),
    );
  }

  // ── Find in page ──────────────────────────────────────────────────


}

part of 'browser_view.dart';

extension _BrowserNavigation on _BrowserViewState {
  String _normalize(String input) {
    var u = input.trim();
    if (u.isEmpty) return u;
    if (!u.contains('://')) u = 'https://$u';
    return u;
  }

  Future<void> _go(String input) async {
    _haptic();
    final raw = input.trim();
    if (raw.isEmpty) return;

    final isSearch = BrowserView.looksLikeSearch(raw);
    var url = isSearch
        ? BrowserSearchEngines.searchUrl(
            _settings.browserSearchEngine.value, raw,
            custom: _settings.browserCustomEngines
                .map((e) => BrowserEngine(
                    id: e['name']!, name: e['name']!, template: e['template']!))
                .toList())
        : _normalize(raw);

    if (isSearch && _settings.browserSearchEnhancer.value) {
      _triggerAiSearchInsight(raw);
    }

    // HTTPS-only mode: upgrade HTTP to HTTPS
    if (_settings.browserHttpsOnly.value && url.startsWith('http://')) {
      url = url.replaceFirst('http://', 'https://');
    }

    final tab = _browser.currentTab;
    if (tab == null) return;

    // HTTPS-only mode: block plain HTTP navigation
    if (_settings.browserHttpsOnly.value && url.startsWith('http://')) {
      _toast('HTTPS-only', 'This site does not support HTTPS.');
      return;
    }

    Get.focusScope?.unfocus();
    tab.blockedCount.value = 0;
    tab.errorDesc.value = '';
    if (_finding) _stopFind(tab);
    _loadUrl(tab, url);
  }

  Future<void> _loadUrl(WebTab tab, String url) async {
    tab.url.value = url;
    tab.faviconUrl.value = '';
    if (_browser.currentTab == tab) _urlCtrl.text = url;
    try {
      final headers = <String, String>{};
      if (_settings.browserDntEnabled.value) {
        headers['DNT'] = '1';
        headers['Sec-GPC'] = '1';
      }
      final req = URLRequest(
        url: WebUri(url),
        headers: headers.isNotEmpty ? headers : null,
      );
      await tab.webController?.loadUrl(urlRequest: req);
    } catch (_) {}
  }

  /// Shared history bookkeeping for onLoadStart + onUpdateVisitedHistory.
  /// The equality guard means the second of the two callbacks is a no-op.
  void _noteNavigation(WebTab tab, String u) {
    if (u.isEmpty || u == 'about:blank' || u == tab.url.value) return;
    if (tab.url.value.isNotEmpty) {
      if (tab.historyNav) {
        if (tab.historyBack) {
          tab.fwdStack.add(tab.url.value);
        } else {
          BrowserView.pushCapped(tab.backStack, tab.url.value);
        }
      } else if (shouldPushHistory(
        current: tab.url.value,
        next: u,
        lastInStack:
            tab.backStack.isEmpty ? null : tab.backStack.last,
      )) {
        BrowserView.pushCapped(tab.backStack, tab.url.value);
        tab.fwdStack.clear();
      }
    }
    tab.url.value = u;
    tab.faviconUrl.value = '';
    if (_browser.currentTab == tab) _urlCtrl.text = u;
    tab.historyNav = false;
  }

  Future<void> _goBack(WebTab tab) async {
    if (tab.backStack.isEmpty) return;
    final url = tab.backStack.removeLast();
    tab.historyNav = true;
    tab.historyBack = true;
    tab.blockedCount.value = 0;
    tab.errorDesc.value = '';
    await _loadUrl(tab, url);
  }

  Future<void> _goForward(WebTab tab) async {
    if (tab.fwdStack.isEmpty) return;
    final url = tab.fwdStack.removeLast();
    tab.historyNav = true;
    tab.historyBack = false;
    tab.blockedCount.value = 0;
    tab.errorDesc.value = '';
    await _loadUrl(tab, url);
  }


  void _goHome(WebTab tab) {
    final home = _settings.browserHomepage.value.trim();
    if (home.isNotEmpty) {
      _loadUrl(tab, home);
      return;
    }
    _browser.resetTab(tab);
    _urlCtrl.clear();
    if (_finding) applyState(() => _finding = false);
  }

  bool _adBlocked(String url) {
    if (!_adblockOn) return false;
    if (_allowlist.isNotEmpty &&
        AdblockService.matchesRules(url, _allowlist)) {
      return false;
    }
    return true;
  }

  // ── Extract / Ask AI ──────────────────────────────────────────────


}

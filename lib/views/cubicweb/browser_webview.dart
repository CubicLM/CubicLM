part of 'browser_view.dart';

extension _BrowserWebView on _BrowserViewState {
  Widget _buildWebView(WebTab tab, bool isDark) {
    tab.pullCtrl ??= defaultTargetPlatform == TargetPlatform.windows
        ? null
        : PullToRefreshController(
            settings: PullToRefreshSettings(color: Dt.accent),
            onRefresh: () async {
              try {
                await tab.webController?.reload();
              } catch (_) {
                try {
                  await tab.pullCtrl?.endRefreshing();
                } catch (_) {}
              }
            },
          );
    return Stack(
      key: ValueKey(tab.id),
      children: [
        InAppWebView(
          initialSettings: InAppWebViewSettings(
            javaScriptEnabled: !_settings.browserExtremeTextMode.value,
            domStorageEnabled: true,
            supportZoom: true,
            transparentBackground: false,
            allowsBackForwardNavigationGestures: true,
            useOnDownloadStart: true,
            incognito: tab.isIncognito.value,
            blockNetworkImage: _settings.browserDataSaver.value,
            textZoom: _settings.browserTextZoom.value,
            userAgent:
                tab.desktopMode.value ? kDesktopUserAgent : null,
          ),
          pullToRefreshController: tab.pullCtrl,
          // v6 replaced onContextMenu with ContextMenu.onCreateContextMenu.
          // Links/images keep the long-press sheet; anything else with
          // text (e.g. a selection) opens the text-action sheet.
          contextMenu: ContextMenu(
            onCreateContextMenu: (hitTestResult) {
              final t = hitTestResult.type;
              if (t == InAppWebViewHitTestResultType.IMAGE_TYPE ||
                  t == InAppWebViewHitTestResultType
                      .SRC_IMAGE_ANCHOR_TYPE ||
                  t == InAppWebViewHitTestResultType.SRC_ANCHOR_TYPE) {
                return;
              }
              final text = (hitTestResult.extra ?? '').trim();
              if (text.isNotEmpty) {
                _showTextSelectionSheet(context, isDark, tab, text);
              }
            },
          ),
          findInteractionController: tab.findCtrl ??=
              FindInteractionController(
            onFindResultReceived:
                (_, activeMatchOrdinal, numberOfMatches, __) {
              tab.findActive.value = activeMatchOrdinal + 1;
              tab.findTotal.value = numberOfMatches;
            },
          ),
          onWebViewCreated: (ctrl) async {
            tab.webController = ctrl;

            ctrl.addJavaScriptHandler(
              handlerName: 'onElementSelected',
              callback: (args) async {
                final selector = args[0] as String;
                final host = AdblockService.hostOf(tab.url.value);
                if (host != null) {
                  await _settings.addBlockedSelector(host, selector);
                  _toast('Element Blocked', 'Selector: $selector');
                  _reload(tab);
                }
              },
            );

            try {
              final ua = await ctrl.evaluateJavascript(
                  source: 'navigator.userAgent');
              if (ua is String && ua.isNotEmpty) tab.defaultUa = ua;
            } catch (_) {}
            // Tabs opened with a URL (popups, long-press, deep links)
            // start blank — kick off the pending navigation here.
            final pending = tab.url.value.trim();
            if (pending.isNotEmpty && pending != 'about:blank') {
              try {
                await ctrl.loadUrl(
                    urlRequest: URLRequest(url: WebUri(pending)));
              } catch (_) {}
            }
          },
          shouldInterceptRequest: (controller, request) async {
            if (!_adBlocked(request.url.toString())) return null;
            final url = request.url.toString();
            if (AdblockService.isBlockedUrl(url,
                isMainFrame: request.isForMainFrame ?? false)) {
              tab.blockedCount.value++;
              // Estimate savings: trackers ~50KB
              _settings.addBrowserDataSaved(50 * 1024);

              final host = AdblockService.hostOf(url);
              if (host != null && !tab.blockedHosts.contains(host)) {
                tab.blockedHosts.add(host);
              }
              return WebResourceResponse(
                  contentType: 'text/plain',
                  statusCode: 404,
                  reasonPhrase: 'Blocked');
            }
            return null;
          },
          onLoadStart: (controller, url) {
            tab.errorDesc.value = '';
            final u = url?.toString() ?? '';
            if (u.isNotEmpty && u != 'about:blank') {
              _noteNavigation(tab, u);
            }
            tab.loading.value = true;
          },
          onUpdateVisitedHistory: (controller, url, isReload) {
            final u = url?.toString() ?? '';
            if (u.isNotEmpty && u != 'about:blank') {
              _noteNavigation(tab, u);
            }
          },
          onProgressChanged: (_, progress) =>
              tab.progress.value = progress / 100,
          onTitleChanged: (_, title) {
            if (title != null) tab.title.value = title;
          },
          onLoadStop: (controller, url) async {
            tab.loading.value = false;
            tab.progress.value = 0;
            try {
              await tab.pullCtrl?.endRefreshing();
            } catch (_) {}
            if (_settings.adblockEnabled.value) {
              try {
                await tab.webController?.evaluateJavascript(
                    source: AdblockService.cosmeticJs);
              } catch (_) {}
            }
            if (_settings.browserForcedDark.value) {
              try {
                await tab.webController?.evaluateJavascript(
                    source: AdblockService.darkModeJs);
              } catch (_) {}
            }
            // Resolve the site's own icon so tabs / history / speed dial show
            // the real favicon instead of a generic placeholder.
            try {
              final href = await tab.webController
                  ?.evaluateJavascript(source: AdblockService.faviconJs);
              if (href is String && href.trim().isNotEmpty) {
                tab.faviconUrl.value = href.trim();
              }
            } catch (_) {}
            try {
              final vids = await tab.webController
                  ?.evaluateJavascript(source: AdblockService.videoDetectJs);
              if (vids is String) {
                final list = jsonDecode(vids);
                if (list is List) {
                  tab.detectedVideos.assignAll(list.cast<String>());
                }
              }
            } catch (_) {}
            if (tab.errorDesc.value.isEmpty) {
              final u = url?.toString() ?? tab.url.value;
              _browser.recordVisit(tab.title.value, u, 
                  isIncognito: tab.isIncognito.value);
              
              _injectBlockedSelectors(tab);
              _checkSiteRules(tab);
            }
          },
          onReceivedError: (controller, request, error) async {
            try {
              await tab.pullCtrl?.endRefreshing();
            } catch (_) {}
            if (request.isForMainFrame ?? true) {
              tab.loading.value = false;
              tab.progress.value = 0;
              tab.errorDesc.value = error.description.isEmpty
                  ? 'Page could not be loaded.'
                  : error.description;
            }
          },
          onReceivedHttpError: (controller, request, errorResponse) async {
            try {
              await tab.pullCtrl?.endRefreshing();
            } catch (_) {}
            if (request.isForMainFrame ?? true) {
              tab.loading.value = false;
              tab.progress.value = 0;
              tab.errorDesc.value =
                  'HTTP ${errorResponse.statusCode ?? '?'} — page could not be loaded.';
            }
          },
          onCreateWindow: (controller, action) async {
            final url = action.request.url?.toString() ?? '';
            if (url.isEmpty || url == 'about:blank') return false;
            _openInNewTab(url, incognito: tab.isIncognito.value);
            return true;
          },
          onDownloadStartRequest: (controller, request) {
            _downloadFile(
              request.url.toString(),
              suggested: request.suggestedFilename,
              contentDisposition: request.contentDisposition,
              mimeType: request.mimeType,
            );
          },
          onLongPressHitTestResult: (controller, hitTestResult) {
            final extra = (hitTestResult.extra ?? '').trim();
            if (extra.isEmpty) return;
            final isImage =
                hitTestResult.type == InAppWebViewHitTestResultType.IMAGE_TYPE ||
                    hitTestResult.type ==
                        InAppWebViewHitTestResultType.SRC_IMAGE_ANCHOR_TYPE;
            _showLinkSheet(context, isDark, tab, extra, isImage: isImage);
          },
        ),
        Obx(() => tab.detectedVideos.isNotEmpty
            ? Positioned(
                right: 16,
                bottom: 24,
                child: FloatingActionButton(
                  mini: true,
                  backgroundColor: Dt.accentGx,
                  onPressed: () =>
                      _showVideoDownloadSheet(context, isDark, tab),
                  child: const Icon(LucideIcons.video,
                      size: 18, color: Colors.white),
                ),
              )
            : const SizedBox.shrink()),
        Obx(() => tab.loading.value
            ? LinearProgressIndicator(
                value: tab.progress.value <= 0 || tab.progress.value >= 1
                    ? null
                    : tab.progress.value,
                minHeight: 2,
                backgroundColor: Colors.transparent,
                valueColor:
                    const AlwaysStoppedAnimation<Color>(Dt.accent),
              )
            : const SizedBox.shrink()),
      ],
    );
  }

  Widget _buildErrorView(BuildContext context, bool isDark, WebTab tab) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.cloudOff,
                size: 56, color: Dt.accent.withValues(alpha: 0.4)),
            const SizedBox(height: 16),
            Text('Could not load page',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Obx(() => Text(tab.errorDesc.value,
                textAlign: TextAlign.center,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 13, color: Theme.of(context).hintColor))),
            const SizedBox(height: 8),
            Text(tab.url.value,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 12, color: Theme.of(context).hintColor)),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ElevatedButton.icon(
                  onPressed: () => _reload(tab),
                  icon: const Icon(LucideIcons.refreshCw, size: 16),
                  label: const Text('Retry'),
                ),
                const SizedBox(width: 12),
                OutlinedButton.icon(
                  onPressed: () => _openExternal(tab.url.value),
                  icon: const Icon(LucideIcons.externalLink, size: 16),
                  label: const Text('Open externally'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }


  Widget _buildSplitWindow(BuildContext context, bool isDark) {
    // Persistent CubicAi Helper pane next to the live page.
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: isDark ? Dt.cardDark : Dt.card,
            border: Border(bottom: BorderSide(color: Dt.borderColor(isDark))),
          ),
          child: Row(
            children: [
              const Icon(LucideIcons.sparkles, color: Dt.accent, size: 14),
              const SizedBox(width: 8),
              Text('CubicAi Helper',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 12, fontWeight: FontWeight.bold)),
              const Spacer(),
              IconButton(
                icon: const Icon(LucideIcons.externalLink, size: 14),
                tooltip: 'Open full page',
                onPressed: () => _openCubicAiHelper(),
              ),
              IconButton(
                icon: const Icon(LucideIcons.maximize2, size: 14),
                tooltip: 'Close split',
                onPressed: () => _settings.browserSplitEnabled.value = false,
              ),
            ],
          ),
        ),
        const Expanded(child: CubicAiHelperPanel(compact: true)),
      ],
    );
  }
}

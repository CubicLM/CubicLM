part of 'browser_view.dart';

extension _BrowserActions on _BrowserViewState {
  void _startFind() => applyState(() => _finding = true);

  void _stopFind(WebTab tab) {
    applyState(() {
      _finding = false;
      _findCtrl.clear();
    });
    tab.findActive.value = 0;
    tab.findTotal.value = 0;
    try {
      tab.findCtrl?.clearMatches();
    } catch (_) {}
  }

  Future<void> _runFind(WebTab tab, {bool forward = true}) async {
    final q = _findCtrl.text.trim();
    if (q.isEmpty) return;
    try {
      await tab.findCtrl?.findAll(find: q);
      await tab.findCtrl?.findNext(forward: forward);
    } catch (_) {
      _toast('Find in page', 'Not supported on this platform.');
    }
  }

  // ── Downloads (UC-style manager: progress, pause, resume) ──────

  BrowserDownloadService get _dl => Get.find<BrowserDownloadService>();

  Future<void> _downloadFile(
    String url, {
    String? suggested,
    String? contentDisposition,
    String? mimeType,
  }) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null ||
        !(uri.scheme == 'http' || uri.scheme == 'https')) {
      _toast('Download', 'Only http(s) downloads are supported.');
      return;
    }
    final defaultName = downloadFilename(
        suggested: suggested,
        contentDisposition: contentDisposition,
        url: url);

    var finalName = defaultName;
    if (_settings.browserAutoRenameDownloads.value && Get.isRegistered<ChatController>()) {
      _toast('AI Organizer', 'Cleaning up filename...');
      final chat = Get.find<ChatController>();
      final suggestion = await chat.askOnce(
          'Suggest a clean, descriptive filename for this URL: "$url". Original name: "$defaultName". Return ONLY the filename with extension, no quotes or preamble.');
      if (suggestion != null && suggestion.trim().isNotEmpty) {
        finalName = suggestion.trim().replaceAll('"', '');
      }
    }

    final nameCtrl = TextEditingController(text: finalName);
    final confirmedName = await Get.dialog<String>(
      AlertDialog(
        title: const Text('Download File'),
        content: TextField(
          controller: nameCtrl,
          decoration: const InputDecoration(labelText: 'Filename'),
        ),
        actions: [
          TextButton(onPressed: () => Get.back(), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Get.back(result: nameCtrl.text),
            child: const Text('Download'),
          ),
        ],
      ),
    );
    nameCtrl.dispose();

    if (confirmedName == null || confirmedName.isEmpty) return;

    final job = await _dl.enqueue(
      url: url.trim(),
      fileName: confirmedName,
      mimeType: mimeType,
    );
    if (job == null || !context.mounted) return;
    Get.snackbar(
      'Downloading',
      confirmedName,
      snackPosition: SnackPosition.BOTTOM,
      duration: const Duration(seconds: 4),
      mainButton: TextButton(
        onPressed: () {
          Get.closeAllSnackbars();
          _showDownloadsSheet(context, Theme.of(context).brightness == Brightness.dark);
        },
        child: const Text('View'),
      ),
    );
  }

  // ── Share / copy / external ───────────────────────────────────────

  Future<void> _shareLink(String url, {String? title}) async {
    try {
      await Share.share(url.trim(),
          subject: (title ?? '').trim().isEmpty ? null : title!.trim());
    } catch (_) {
      _toast('Share', 'Could not open the share sheet.');
    }
  }

  Future<void> _copyLink(String url) async {
    try {
      await Clipboard.setData(ClipboardData(text: url.trim()));
      _toast('Copied', 'Link copied to clipboard.');
    } catch (_) {}
  }

  Future<void> _openExternal(String url) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null) return;
    try {
      final ok =
          await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok) _toast('Open externally', 'No app can open this link.');
    } catch (_) {
      _toast('Open externally', 'Could not open this link.');
    }
  }

  void _openInNewTab(String url, {bool incognito = false}) {
    final ok = _browser.addTab(url: url, incognito: incognito);
    if (!ok) {
      _toast('Tab limit', 'Close a tab first (max ${BrowserController.maxTabs}).');
    }
  }

  Future<void> _clearBrowsingData(WebTab? tab) async {
    try {
      await CookieManager.instance().deleteAllCookies();
    } catch (_) {}
    try {
      await InAppWebViewController.clearAllCache();
    } catch (_) {}
    _toast('Browsing data', 'Cookies and cache cleared.');
  }

  // ── Screenshot ──────────────────────────────────────────────────────

  Future<void> _takeScreenshot(WebTab tab) async {
    try {
      final controller = tab.webController;
      if (controller == null) return;
      final screenshot = await controller.takeScreenshot();
      if (screenshot == null || screenshot.isEmpty) {
        _toast('Screenshot', 'Could not capture the page.');
        return;
      }
      await ExportFile.quickExport(
        bytes: screenshot,
        fileName: 'screenshot-${DateTime.now().millisecondsSinceEpoch}.png',
        mimeType: 'image/png',
        shareText: 'Screenshot',
        category: 'browser',
      );
      _toast('Screenshot', 'Saved.');
    } catch (e) {
      _toast('Screenshot', 'Failed: $e');
    }
  }

  Future<void> _takeLongScreenshot(WebTab tab) async {
    _toast('Long Screenshot', 'Capturing full page...');
    try {
      // For now, we'll use printCurrentPage() as a way to "Save as PDF" 
      // which is a better version of "Long Screenshot" for pro users.
      // A true stitched image is extremely memory intensive on Android.
      await tab.webController?.printCurrentPage();
      _toast('Long Screenshot', 'Use "Save as PDF" from print dialog.');
    } catch (e) {
      _toast('Long Screenshot', 'Failed: $e');
    }
  }

  Future<void> _pickWallpaper() async {
    try {
      final picker = ImagePicker();
      final image = await picker.pickImage(source: ImageSource.gallery);
      if (image != null) {
        await _settings.setBrowserWallpaper(image.path);
        _toast('Wallpaper', 'Updated.');
      }
    } catch (e) {
      _toast('Wallpaper', 'Failed to pick image.');
    }
  }

  Future<void> _showQrScanner() async {
    final code = await Get.to<String>(() => const QrScannerView());
    if (code != null && code.isNotEmpty) {
      _go(code);
    }
  }

  Future<void> _startVoiceControl() async {
    final available = await _speech.initialize();
    if (!available) {
      _toast('Voice Control', 'Speech recognition not available.');
      return;
    }

    _voiceActive.value = true;
    _isListening.value = true;
    _voiceText.value = '';

    await _speech.listen(
      onResult: (result) {
        _voiceText.value = result.recognizedWords;
        if (result.finalResult) {
          _isListening.value = false;
          Future.delayed(const Duration(milliseconds: 800), () {
            _voiceActive.value = false;
            _handleVoiceCommand(result.recognizedWords.toLowerCase());
          });
        }
      },
    );
  }

  void _handleVoiceCommand(String cmd) {
    if (cmd.contains('open')) {
      final site = cmd.split('open').last.trim();
      if (site.isNotEmpty) _go(site);
    } else if (cmd.contains('back')) {
      if (_browser.currentTab != null) _goBack(_browser.currentTab!);
    } else if (cmd.contains('forward')) {
      if (_browser.currentTab != null) _goForward(_browser.currentTab!);
    } else if (cmd.contains('summarize')) {
      if (_browser.currentTab != null) _summarizePage(_browser.currentTab!);
    } else if (cmd.contains('dark mode') || cmd.contains('night mode')) {
      if (_browser.currentTab != null) _toggleDarkMode(_browser.currentTab!);
    } else {
      _toast('Voice Control', 'Unknown command: $cmd');
    }
  }

  void _showQrGenerator(String url) {
    Get.dialog(
      AlertDialog(
        title: const Text('Share Page QR'),
        content: SizedBox(
          width: 250,
          height: 250,
          child: Center(
            child: QrImageView(
              data: url,
              version: QrVersions.auto,
              size: 200.0,
              backgroundColor: Colors.white,
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Get.back(), child: const Text('Close')),
        ],
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────

}

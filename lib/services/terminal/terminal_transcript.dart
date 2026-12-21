part of 'terminal_service.dart';

extension TerminalTranscript on TerminalService {
  void _append(TerminalLine line) {
    // Strip ANSI escapes + control chars first (reference-app parity):
    // colored output must never render as raw glyph soup. The sniff
    // below then sees clean text.
    final clean = line.isCommand || line.keepAnsi
        ? line
        : TerminalLine(sanitizeAnsi(line.text),
            isError: line.isError, isCommand: false);
    lines.add(clean);
    if (lines.length > TerminalService.maxLines) {
      lines.removeRange(0, lines.length - TerminalService.maxLines);
    }
    var total = 0;
    for (final l in lines) {
      total += l.text.length;
    }
    while (total > TerminalService.maxLiveChars && lines.length > 1) {
      total -= lines.first.text.length;
      lines.removeAt(0);
    }
    // Sniff loopback dev-server URLs for the preview chip. Cheap gate
    // first; full regex only on matching lines.
    if (!clean.isCommand &&
        previewUrl.value == null &&
        (clean.text.contains('localhost') ||
            clean.text.contains('127.0.0.1'))) {
      previewUrl.value = findPreviewUrl(clean.text);
    }
    // Auth/printable links (CLI login flows) surface as an open chip.
    if (!clean.isCommand) _scanForUrls(clean.text);
  }

  static final _urlPattern =
      RegExp(r'''https?://[^\s<>"'()\[\]{}]+''');

  /// Finds printable http(s) URLs in shell output and exposes the
  /// latest as [authUrl] for the "open link" chip. Loopback URLs are
  /// skipped (dev-server noise); trailing punctuation is trimmed.
  void _scanForUrls(String text) {
    if (text.isEmpty || !text.contains('http')) return;
    for (final m in _urlPattern.allMatches(text)) {
      var url = m.group(0)!;
      while (url.isNotEmpty &&
          '.,;:'.contains(url[url.length - 1])) {
        url = url.substring(0, url.length - 1);
      }
      if (url.contains('127.0.0.1') || url.contains('localhost')) continue;
      if (url != previewUrl.value) authUrl.value = url;
    }
  }

  /// Install an `xdg-open`/`open` shim into the guest so CLIs that
  /// spawn a browser (auth flows) hand their URL to us via a shared
  /// file the poller below surfaces as an auth chip.
  Future<void> _ensureOpenShim(String root) async {
    const script = '''#!/bin/sh\n'''
        '''for a in "\$@"; do\n'''
        '''  case "\$a" in\n'''
        '''    http://*|https://*) printf '%s\\n' "\$a" >> /workspace/.cubiclm-open-urls ;;\n'''
        '''  esac\n'''
        '''done\nexit 0\n''';
    for (final name in ['xdg-open', 'open']) {
      try {
        final f = File('$root/ubuntu/usr/local/bin/$name');
        if (await f.exists()) continue;
        await f.parent.create(recursive: true);
        await f.writeAsString(script);
        await Process.run('chmod', ['+x', f.path]);
      } catch (_) {}
    }
  }

  void _startOpenUrlPoll(String workDir, {String? historyPath}) {
    _stopOpenUrlPoll();
    // Set AFTER stop: _stopOpenUrlPoll clears the history path.
    if (historyPath != null) _bashHistoryPath = historyPath;
    _openUrlPollPath = '$workDir/.cubiclm-open-urls';
    _pollTicks = 0;
    unawaited(_syncBashHistory());
    _openUrlPoll = Timer.periodic(const Duration(milliseconds: 1500), (_) async {
      final path = _openUrlPollPath;
      if (path != null) {
        try {
          final f = File(path);
          if (await f.exists()) {
            final content = await f.readAsString();
            if (content.trim().isNotEmpty) {
              await f.writeAsString('');
              _scanForUrls(content);
            }
          }
        } catch (_) {}
      }
      // Throttled bash-history sync (every ~6s).
      if (++_pollTicks % 4 == 0) await _syncBashHistory();
    });
  }

  Future<void> _syncBashHistory() async {
    final path = _bashHistoryPath;
    if (path == null) return;
    try {
      final f = File(path);
      if (!await f.exists()) return;
      final lines = (await f.readAsString())
          .split('\n')
          .map((l) => l.trim())
          .where((l) => l.isNotEmpty && !l.startsWith('#'))
          .toList();
      final recent = <String>[];
      for (final cmd in lines.reversed) {
        if (recent.isEmpty || recent.first != cmd) recent.insert(0, cmd);
        if (recent.length >= 30) break;
      }
      bashHistory.assignAll(recent.reversed);
    } catch (_) {}
  }

  void _stopOpenUrlPoll() {
    _openUrlPoll?.cancel();
    _openUrlPoll = null;
    _openUrlPollPath = null;
    _bashHistoryPath = null;
  }

  void _pushHistory(String cmd) {
    history.remove(cmd);
    history.insert(0, cmd);
    if (history.length > TerminalService.maxHistory) {
      history.removeRange(TerminalService.maxHistory, history.length);
    }
  }
}

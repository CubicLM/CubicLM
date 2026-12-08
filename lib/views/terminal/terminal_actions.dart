part of 'terminal_view.dart';

extension _TerminalActions on _TerminalViewState {
  Future<void> _copyScreen() async {
    final text = term.emulator?.screenText() ?? '';
    if (text.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    _toast('Screen copied');
  }

  /// OSC 8 hyperlink tap. Bare hostnames become https:// URLs; only
  /// web links are opened (terminal output is untrusted).
  Future<void> _openLink(String raw) async {
    final target = raw.contains('://') ? raw : 'https://$raw';
    final uri = Uri.tryParse(target);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      _toast('Blocked unsafe link: $raw');
      return;
    }
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        _toast('Cannot open $raw');
      }
    } catch (_) {
      _toast('Invalid link: $raw');
    }
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ));
  }

  void _runQuick(String cmd, {bool fromDrawer = false}) {
    if (fromDrawer) Navigator.of(context).maybePop();
    if (term.isPty) {
      term.writeRaw('$cmd\r');
      _focusKeyboard();
    } else if (term.persistentMode.value) {
      final verdict = _submitToShell(cmd);
      if (verdict == SubmitVerdict.fallback) _launchLegacy(cmd);
    } else {
      _input.text = cmd;
      _runLegacy();
    }
  }
  void _export() {
    unawaited(_exportToFile());
  }

  Future<void> _exportToFile() async {
    final text = term.exportTranscript();
    if (text.trim().isEmpty) {
      _toast('Nothing to export yet');
      return;
    }
    final saved = await ExportFile.quickExport(
      text: text,
      fileName: 'terminal-transcript.txt',
      mimeType: 'text/plain',
    );
    if (!mounted) return;
    if (saved != null) _toast('Transcript saved');
  }

  Future<void> _copyAll() async {
    final text = term.exportTranscript();
    if (text.trim().isEmpty) {
      _toast('Nothing to copy yet');
      return;
    }
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    _toast('Scrollback copied (${text.length} chars)');
  }

}
const _quickCommands = [
    'clear',
    'ls -la',
    'pwd',
    'git status',
    'git log --oneline -5',
    'node -v',
    'python3 --version',
    'php -v',
    'df -h',
    'free -m',
    'whoami',
    'uname -a',
  ];

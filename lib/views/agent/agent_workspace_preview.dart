part of 'agent_workspace_view.dart';

/// Live project preview (Phase 2 of the agent-IDE upgrade).
///
/// Serves the selected project on loopback through [PreviewServerService]
/// and renders it in an [InAppWebView]. The workspace file watcher reloads
/// the page automatically after edits, so the agent's changes appear without
/// a manual refresh. Only static HTML/CSS/JS projects preview here; framework
/// projects need their own dev server (run it from the Terminal tab).
class _AgentPreviewPane extends StatefulWidget {
  final String? projectId;
  final bool isDark;
  final ValueChanged<String>? onFixErrors;

  const _AgentPreviewPane({
    super.key,
    required this.projectId,
    required this.isDark,
    this.onFixErrors,
  });

  @override
  State<_AgentPreviewPane> createState() => _AgentPreviewPaneState();
}

class _AgentPreviewPaneState extends State<_AgentPreviewPane> {
  InAppWebViewController? _web;
  PreviewServerService? _server;
  String? _url;
  String? _customUrl;
  String? _emptyReason;
  bool _loading = true;
  final _consoleErrors = <String>[];
  Timer? _reloadTimer;
  Worker? _watchWorker;

  PreviewServerService? get _previewService =>
      _server ??= Get.isRegistered<PreviewServerService>()
          ? Get.find<PreviewServerService>()
          : null;

  @override
  void initState() {
    super.initState();
    _start();
    // File watcher → debounced reload. Registered lazily so a fresh test
    // environment without the controller still renders the pane.
    try {
      if (Get.isRegistered<FileWatcherController>()) {
        final watcher = Get.find<FileWatcherController>();
        _watchWorker = ever<List<FileChange>>(watcher.recentChanges, (_) {
          if (!mounted || _url == null) return;
          _reloadTimer?.cancel();
          _reloadTimer = Timer(const Duration(milliseconds: 350), () {
            if (mounted) _web?.reload();
          });
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _reloadTimer?.cancel();
    _watchWorker?.dispose();
    try {
      if (_previewService?.servingProjectId == widget.projectId) {
        _previewService?.stop();
      }
    } catch (_) {}
    super.dispose();
  }

  Future<void> _start() async {
    if (_customUrl != null) {
      setState(() {
        _url = _customUrl;
        _emptyReason = null;
        _loading = true;
        _consoleErrors.clear();
      });
      return;
    }
    final pid = widget.projectId;
    if (pid == null || pid.isEmpty) {
      setState(() {
        _emptyReason = 'Select a project to preview it.';
        _loading = false;
      });
      return;
    }
    final service = _previewService;
    if (service == null) {
      setState(() {
        _emptyReason = 'Preview server is not available.';
        _loading = false;
      });
      return;
    }
    try {
      final ws = Get.find<AgentWorkspaceService>();
      final dir = await ws.dirFor(pid);
      final index = File('${dir.path}/index.html');
      if (!index.existsSync()) {
        if (mounted) {
          setState(() {
            _emptyReason =
                'No index.html at the project root.\n\nStatic preview works '
                'for plain HTML/CSS/JS projects. For framework projects run '
                'the dev server in the Terminal tab (e.g. `!npm run dev`), '
                'then connect its localhost port below.';
            _loading = false;
          });
        }
        return;
      }
      final url = await service.start(pid, dir.path);
      if (!mounted) return;
      setState(() {
        _url = url;
        _emptyReason = url == null ? 'Could not start the preview server.' : null;
        _loading = false;
        _consoleErrors.clear();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _emptyReason = 'Preview failed: $e';
        _loading = false;
      });
    }
  }

  Future<void> _promptDevServerUrl() async {
    final ctrl = TextEditingController(text: _customUrl ?? 'http://127.0.0.1:5173');
    try {
      final input = await Get.dialog<String>(
        AlertDialog(
          title: const Text('Connect local dev server'),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            style: GoogleFonts.firaCode(fontSize: 12),
            decoration: const InputDecoration(
              labelText: 'Loopback URL or port',
              hintText: '5173 or http://localhost:5173',
            ),
            onSubmitted: (v) => Get.back(result: v.trim()),
          ),
          actions: [
            if (_customUrl != null)
              TextButton(
                onPressed: () => Get.back(result: ''),
                child: const Text('Use static'),
              ),
            TextButton(
              onPressed: () => Get.back(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Get.back(result: ctrl.text.trim()),
              child: const Text('Connect'),
            ),
          ],
        ),
      );
      if (input == null) return;
      if (input.isEmpty) {
        _customUrl = null;
        await _start();
        return;
      }
      final normalized = RegExp(r'^\d{2,5}$').hasMatch(input)
          ? 'http://127.0.0.1:$input/'
          : (input.startsWith('http://') || input.startsWith('https://'))
              ? input
              : 'http://$input';
      if (!isPreviewUrlAllowed(normalized)) {
        AppSnackbar.showTop(
            'Blocked URL', 'Preview only connects to localhost / 127.0.0.1.');
        return;
      }
      _customUrl = normalized;
      await _start();
    } finally {
      ctrl.dispose();
    }
  }

  Future<void> _openExternal() async {
    final url = _url;
    if (url == null) return;
    try {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    if (_emptyReason != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(LucideIcons.globe,
                  size: 34, color: Theme.of(context).hintColor),
              const SizedBox(height: 12),
              Text(
                _emptyReason!,
                textAlign: TextAlign.center,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 12.5, color: Theme.of(context).hintColor),
              ),
              if (widget.projectId != null) ...[
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  icon: const Icon(LucideIcons.plug, size: 14),
                  label: const Text('Connect localhost dev server',
                      style: TextStyle(fontSize: 12)),
                  onPressed: _promptDevServerUrl,
                ),
              ],
            ],
          ),
        ),
      );
    }
    return Column(
      children: [
        Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF16161E) : const Color(0xFFF7F7FA),
            border: Border(
              bottom:
                  BorderSide(color: isDark ? Colors.white10 : Dt.hairline),
            ),
          ),
          child: Row(
            children: [
              const Icon(LucideIcons.globe, size: 14, color: Dt.accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _url ?? 'Starting preview…',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.firaCode(fontSize: 10.5),
                ),
              ),
              IconButton(
                tooltip: 'Connect dev server port/URL',
                icon: Icon(LucideIcons.plug,
                    size: 14, color: _customUrl != null ? Dt.accent : null),
                onPressed: _promptDevServerUrl,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
              ),
              IconButton(
                tooltip: 'Reload',
                icon: const Icon(Icons.refresh_rounded, size: 16),
                onPressed: () => _web?.reload(),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
              ),
              IconButton(
                tooltip: 'Open in browser',
                icon: const Icon(Icons.open_in_new_rounded, size: 16),
                onPressed: _url == null ? null : _openExternal,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
              ),
              IconButton(
                tooltip: 'Restart server',
                icon: const Icon(Icons.restart_alt_rounded, size: 16),
                onPressed: () async {
                  await _previewService?.stop();
                  setState(() {
                    _url = null;
                    _emptyReason = null;
                    _loading = true;
                  });
                  await _start();
                },
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
              ),
            ],
          ),
        ),
        if (_consoleErrors.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            color: AppColors.error.withValues(alpha: 0.12),
            child: Row(
              children: [
                const Icon(Icons.error_outline,
                    size: 15, color: AppColors.error),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${_consoleErrors.length} console error(s): ${_consoleErrors.last}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.firaCode(
                        fontSize: 10.5, color: AppColors.error),
                  ),
                ),
                if (widget.onFixErrors != null)
                  TextButton(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(0, 26),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () {
                      final joined = _consoleErrors.join('\n');
                      setState(() => _consoleErrors.clear());
                      widget.onFixErrors!(joined);
                    },
                    child: const Text('Fix with agent',
                        style: TextStyle(fontSize: 11)),
                  ),
                IconButton(
                  tooltip: 'Dismiss',
                  icon: const Icon(Icons.close, size: 14),
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints(minWidth: 24, minHeight: 24),
                  onPressed: () => setState(() => _consoleErrors.clear()),
                ),
              ],
            ),
          ),
        Expanded(
          child: Stack(
            children: [
              if (_url != null)
                InAppWebView(
                  key: ValueKey(_url),
                  initialUrlRequest: URLRequest(url: WebUri(_url!)),
                  initialSettings: InAppWebViewSettings(
                    javaScriptEnabled: true,
                    domStorageEnabled: true,
                    supportZoom: false,
                    useWideViewPort: true,
                    loadWithOverviewMode: true,
                    transparentBackground: true,
                  ),
                  onWebViewCreated: (ctrl) => _web = ctrl,
                  onLoadStart: (_, __) {
                    if (mounted) {
                      setState(() {
                        _loading = true;
                        _consoleErrors.clear();
                      });
                    }
                  },
                  onLoadStop: (_, __) {
                    if (mounted) setState(() => _loading = false);
                  },
                  onConsoleMessage: (_, msg) {
                    if (msg.messageLevel == ConsoleMessageLevel.ERROR) {
                      final text = msg.message.trim();
                      if (text.isNotEmpty &&
                          !_consoleErrors.contains(text) &&
                          mounted) {
                        setState(() {
                          if (_consoleErrors.length >= 5) {
                            _consoleErrors.removeAt(0);
                          }
                          _consoleErrors.add(text);
                        });
                      }
                    }
                  },
                  // Keep the preview on loopback; external links open in the
                  // system browser instead of inside the app.
                  shouldOverrideUrlLoading: (ctrl, action) async {
                    final url = action.request.url?.toString() ?? '';
                    if (isPreviewUrlAllowed(url)) {
                      return NavigationActionPolicy.ALLOW;
                    }
                    try {
                      await launchUrl(Uri.parse(url),
                          mode: LaunchMode.externalApplication);
                    } catch (_) {}
                    return NavigationActionPolicy.CANCEL;
                  },
                ),
              if (_loading)
                const Center(
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Dt.accent),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

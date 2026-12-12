part of '../cubicapp_builder_view.dart';

extension _CubicAppBuild on _CubicAppBuilderViewState {
  bool _runtimeReady() {
    if (Get.isRegistered<SandboxManager>()) return true;
    const message =
        'The Android build runtime is not installed. Open Toolkit → Runtime '
        '& Toolchains and install it first — the Gradle build runs inside it.';
    _refresh(() {
      _buildStatus = 'failed';
      _buildLog = message;
    });
    AppSnackbar.showTop('Runtime needed', message, type: 'error');
    return false;
  }

  String _summarizeBuildError(CubicAppBuildResult result) {
    final buf = <String>[];
    final errs = result.errors.take(3).join('\n');
    if (errs.isNotEmpty) buf.add(errs);
    final log = result.log;
    // The actionable section — a bare stack-trace tail (the old
    // behavior) rarely tells the model what to actually change.
    final wi = log.indexOf('* What went wrong:');
    if (wi >= 0) {
      var end = log.indexOf('* Try:', wi);
      if (end < 0) end = log.indexOf('BUILD FAILED', wi);
      if (end < 0 || end > wi + 1800) end = wi + 1800;
      if (end > log.length) end = log.length;
      buf.add(log.substring(wi, end).trim());
    }
    final tail = log.length > 1200 ? log.substring(log.length - 1200) : log;
    buf.add(tail);
    final joined = buf.join('\n').trim();
    return joined.isEmpty ? 'Build failed — see Console tab.' : joined;
  }

  /// Sends the build failure to the AI and rebuilds when the fix
  /// lands. Automatic fixing iterates up to 3 rounds (reset by a
  /// manual build or a success) so multi-error failures converge
  /// without the user re-tapping each time. [onlyErrors] limits the
  /// fix prompt to one diagnosed category.
  void _fixBuildWithAi({List<CubicAppBuildError>? onlyErrors}) {
    final err = (onlyErrors != null && onlyErrors.isNotEmpty)
        ? onlyErrors.map((e) => e.toString()).join('\n')
        : _lastBuildError.value;
    if (err == null || err.isEmpty) return;
    if (_buildFixRounds >= 3) {
      AppSnackbar.showTop(
        'Auto-fix paused',
        'Stopped after 3 automatic fix rounds. Review the Console '
        'log, fix manually, or describe the change you want.',
        type: 'error',
      );
      return;
    }
    _buildFixRounds++;
    _pendingBuildRetry = true;
    _promptCtrl.text =
        'The last Gradle build failed (auto-fix round '
        '$_buildFixRounds of 3). Fix the project files so the build '
        'succeeds. Return only the corrected files.\n\nBuild error:\n```\n'
        '${err.length > 2800 ? err.substring(0, 2800) : err}\n```';
    _tab.value = 'chat';
    _generate();
  }

  Future<void> _buildOnDevice({bool manual = true}) async {
    if (_generatedFiles.isEmpty || _building) return;
    if (!_runtimeReady()) {
      _tab.value = 'console';
      return;
    }
    _refresh(() {
      _building = true;
      _buildStatus = 'building';
      _buildLog = '';
      _builtApk = null;
      _lastBuildError.value = null;
      _lastBuildErrors.clear();
      if (manual) _buildFixRounds = 0;
    });
    _tab.value = 'console';
    _showBuildSheet();
    final result = await _buildService
        .buildOnDevice(Map<String, String>.from(_generatedFiles));
    if (!mounted) return;
    _refresh(() {
      _building = false;
      _buildStatus = result.success ? 'success' : 'failed';
      _buildLog = result.log;
      _builtApk = result.apkPath;
      _lastBuildError.value =
          result.success ? null : _summarizeBuildError(result);
      _lastBuildErrors
        ..clear()
        ..addAll(result.errors);
      if (result.success) _buildFixRounds = 0;
    });
    _buildSheetRefresh?.call();
    AppSnackbar.showTop(
      result.success ? 'APK ready' : 'Build failed',
      result.success
          ? 'Install it on this device or share the APK.'
          : (result.errors.isNotEmpty
              ? result.errors.first.toString()
              : 'Read the Gradle log in the Console tab.'),
      type: result.success ? 'success' : 'error',
    );
  }

  Future<void> _buildAabOnDevice() async {
    if (_generatedFiles.isEmpty || _building) return;
    if (!_runtimeReady()) {
      _tab.value = 'console';
      return;
    }
    _refresh(() {
      _building = true;
      _buildStatus = 'building';
      _buildLog = 'Running gradle :app:bundleDebug…';
      _lastBuildError.value = null;
      _lastBuildErrors.clear();
      _buildFixRounds = 0;
    });
    _tab.value = 'console';
    final result = await _buildService
        .buildAabOnDevice(Map<String, String>.from(_generatedFiles));
    if (!mounted) return;
    _refresh(() {
      _building = false;
      _buildStatus = result.success ? 'success' : 'failed';
      _buildLog = result.log;
      _builtAab = result.aabPath;
      _lastBuildError.value =
          result.success ? null : _summarizeBuildError(result);
      _lastBuildErrors
        ..clear()
        ..addAll(result.errors);
      if (result.success) _buildFixRounds = 0;
    });
    AppSnackbar.showTop(
      result.success ? 'AAB ready' : 'Bundle build failed',
      result.success ? result.aabPath ?? '' : 'See the Console tab for the log.',
      type: result.success ? 'success' : 'error',
    );
  }

  /// Single entry point for every app-bar menu action.
  void _showBuildSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          _buildSheetRefresh = () {
            if (ctx.mounted) setModalState(() {});
          };
          return _buildSheetContent(ctx);
        },
      ),
    ).whenComplete(() => _buildSheetRefresh = null);
  }

  Widget _buildSheetContent(BuildContext ctx) {
    final running = _buildStatus == 'building';
    final success = _buildStatus == 'success';
    return SafeArea(
      child: Container(
        height: MediaQuery.of(ctx).size.height * 0.72,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  success
                      ? Icons.check_circle_rounded
                      : running
                          ? LucideIcons.hammer
                          : Icons.error_outline_rounded,
                  color: success ? Colors.green : Dt.accent,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    running
                        ? 'Building APK on this device…'
                        : success
                            ? 'APK built successfully'
                            : 'Build failed',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
            Text(
              running
                  ? 'Gradle is compiling your project. The first build '
                      'downloads AndroidX/AGP from Maven and can take several '
                      'minutes — later builds reuse the cache.'
                  : success
                      ? 'Install it now to test on this phone, or share the APK.'
                      : 'Read the Gradle output below, fix the project, then retry.',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 11.5, color: Theme.of(ctx).hintColor),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F172A),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: SingleChildScrollView(
                  child: SelectableText.rich(
                    TextSpan(
                      style: GoogleFonts.firaCode(
                          fontSize: 10,
                          height: 1.45,
                          color: const Color(0xFFE2E8F0)),
                      children: styledLogSpans(
                        _buildLog.isEmpty
                            ? (running
                                ? 'Running gradle :app:assembleDebug…'
                                : '')
                            : _buildLog,
                        base: const Color(0xFFE2E8F0),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                if (success && _builtApk != null) ...[
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: Dt.accent),
                      icon: const Icon(Icons.install_mobile_rounded, size: 18),
                      label: const Text('Install on this device'),
                      onPressed: _installBuiltApk,
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Share APK',
                    icon: const Icon(LucideIcons.share2),
                    onPressed: _shareBuiltApk,
                  ),
                ] else if (!running)
                  Expanded(
                    child: FilledButton.icon(
                      icon: const Icon(LucideIcons.refreshCw, size: 16),
                      label: const Text('Retry build'),
                      onPressed: _buildOnDevice,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _installBuiltApk() async {
    final path = _builtApk;
    if (path == null) return;
    final error = await _apkInstaller.installApkFile(path);
    if (error == null && mounted) {
      // Keep preview-card state in sync (Capture/Open enablement).
      _refresh(() => _installedFor = path);
    }
    AppSnackbar.showTop(
      error == null ? 'Installer opened' : 'Install failed',
      error ??
          'Confirm on your device to install, then open the app from the launcher.',
      type: error == null ? 'success' : 'error',
    );
  }

  Future<void> _shareBuiltApk() async {
    final path = _builtApk;
    if (path == null) return;
    try {
      await Share.shareXFiles([XFile(path)]);
    } catch (e) {
      AppSnackbar.showTop('Share failed', '$e', type: 'error');
    }
  }

  // ─── Build UI ───────────────────────────────────────────────────────

  String _errorCategory(CubicAppBuildError e) {
    final f = e.file.toLowerCase();
    final m = e.message.toLowerCase();
    if (m.contains('could not resolve') ||
        m.contains('failed to transform') ||
        m.contains('no cached version') ||
        m.contains('dependenc')) {
      return 'Dependencies';
    }
    if (f.endsWith('.kt') ||
        f.endsWith('.kts') ||
        m.contains('unresolved reference') ||
        m.contains('type mismatch') ||
        m.contains('cannot access')) {
      return 'Kotlin';
    }
    if (m.contains('resource') ||
        (m.contains('not found') &&
            (f.contains('manifest') || f.endsWith('.xml')))) {
      return 'Resources';
    }
    if (m.contains('duplicate class') || m.contains('manifest merger')) {
      return 'Manifest / Dex';
    }
    return 'Build';
  }

  /// Categorized diagnosis of the last failed build: tap a group to
  /// send only those errors to the AI fix loop.
  Widget _buildDiagnosisStrip(BuildContext context) {
    if (_building || _lastBuildErrors.isEmpty) {
      return const SizedBox.shrink();
    }
    final byCat = <String, List<CubicAppBuildError>>{};
    for (final e in _lastBuildErrors) {
      byCat.putIfAbsent(_errorCategory(e), () => []).add(e);
    }
    final cats = byCat.keys.toList()
      ..sort((a, b) => byCat[b]!.length.compareTo(byCat[a]!.length));
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.red.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.red.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.bug_report_rounded,
                  size: 15, color: Colors.red),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Diagnosed ${_lastBuildErrors.length} error(s) — tap a group to fix only those:',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.red.shade800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final cat in cats) ...[
                  ActionChip(
                    avatar: const Icon(Icons.bug_report_rounded,
                        size: 13, color: Colors.red),
                    label: Text('$cat · ${byCat[cat]!.length}'),
                    onPressed: () =>
                        _fixBuildWithAi(onlyErrors: byCat[cat]),
                  ),
                  const SizedBox(width: 6),
                ],
                TextButton(
                  onPressed: () => _fixBuildWithAi(),
                  child: const Text('Fix all with AI'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _consolePane(BuildContext context, bool isDark) {
    final running = _buildStatus == 'building';
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  running
                      ? 'Building on this device…'
                      : _buildStatus == 'success'
                          ? 'Last build succeeded'
                          : _buildStatus == 'failed'
                              ? 'Last build failed'
                              : 'No build yet',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
              ),
              TextButton.icon(
                onPressed: () => Get.to(() => const CubicAppLogcatView()),
                icon: const Icon(LucideIcons.activity, size: 14),
                label: const Text('Logcat'),
              ),
              const SizedBox(width: 4),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: Dt.accent),
                onPressed: _building ? null : _buildOnDevice,
                icon: const Icon(LucideIcons.hammer, size: 14),
                label: Text(running ? 'Building…' : 'Build APK'),
              ),
            ],
          ),
        ),
        _buildDiagnosisStrip(context),
        Expanded(
          child: Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF0F172A),
              borderRadius: BorderRadius.circular(12),
            ),
            child: SingleChildScrollView(
              child: SelectableText.rich(
                TextSpan(
                  style: GoogleFonts.firaCode(
                      fontSize: 10.5,
                      height: 1.5,
                      color: const Color(0xFFE2E8F0)),
                  children: styledLogSpans(
                    _buildLog.isEmpty
                        ? '> gradle :app:assembleDebug\n\n'
                            'Gradle output appears here. The first build downloads '
                            'AndroidX/AGP and can take several minutes; later builds '
                            'reuse the cache.'
                        : _buildLog,
                    base: const Color(0xFFE2E8F0),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (_builtApk != null || _builtAab != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Row(
              children: [
                if (_builtApk != null)
                  Expanded(
                    child: FilledButton.icon(
                      icon: const Icon(Icons.install_mobile_rounded, size: 18),
                      label: const Text('Install APK'),
                      onPressed: _installBuiltApk,
                    ),
                  ),
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'Share artifact',
                  icon: const Icon(LucideIcons.share2),
                  onPressed: _builtApk != null ? _shareBuiltApk : _shareBuiltAab,
                ),
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _shareBuiltAab() async {
    final path = _builtAab;
    if (path == null) return;
    try {
      await Share.shareXFiles([XFile(path)]);
    } catch (e) {
      AppSnackbar.showTop('Share failed', '$e', type: 'error');
    }
  }
}

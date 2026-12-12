part of '../cubicapp_builder_view.dart';

extension _CubicAppPreview on _CubicAppBuilderViewState {
  // ─── Preview pane ───────────────────────────────────────────────────

  String _fmtGb(Object? v) {
    final n = (v as num?)?.toDouble() ?? 0;
    return n <= 0 ? '—' : '${(n / 1073741824).toStringAsFixed(1)} GB';
  }

  Future<void> _installAndLaunch() async {
    final apk = _builtApk;
    final pkg = _project.value?.appId ?? '';
    if (apk == null || _building || pkg.isEmpty) return;
    final err = await _apkInstaller.installApkFile(apk);
    if (!mounted) return;
    if (err != null && err.isNotEmpty) {
      AppSnackbar.showTop('Install failed', err, type: 'error');
      return;
    }
    _refresh(() => _installedFor = apk);
    final ok = await ScreenCaptureService.launchApp(pkg);
    if (!mounted) return;
    _refresh(() => _launched = ok);
    AppSnackbar.showTop(
      ok ? 'App launched' : 'Installed',
      ok
          ? '$pkg is running on this phone. Capture a screenshot to preview it here.'
          : 'Installed — open it from your home screen.',
      logHistory: false,
    );
  }

  Future<void> _openInstalledApp() async {
    final pkg = _project.value?.appId ?? '';
    if (pkg.isEmpty) return;
    final ok = await ScreenCaptureService.launchApp(pkg);
    if (!mounted) return;
    _refresh(() => _launched = ok);
    if (!ok) {
      AppSnackbar.showTop('Not installed',
          'Build and install the APK first.', logHistory: false);
    }
  }

  Future<void> _capturePreview() async {
    final pkg = _project.value?.appId ?? '';
    if (pkg.isEmpty || _capturing) return;
    _refresh(() => _capturing = true);
    final path = await ScreenCaptureService.captureApp(pkg);
    if (!mounted) return;
    _refresh(() {
      _capturing = false;
      if (path != null) {
        _previewShotPath = path;
        _launched = true;
      }
    });
    AppSnackbar.showTop(
      path != null ? 'Preview captured' : 'Capture failed',
      path != null
          ? 'Screenshot from this phone is in the frame below.'
          : 'Permission denied or capture timed out.',
      type: path == null ? 'error' : 'success',
      logHistory: false,
    );
  }

  Widget _previewStep(IconData icon, String label, bool done, bool isDark) {
    final color = done
        ? const Color(0xFF10B981)
        : Theme.of(context).hintColor.withValues(alpha: 0.55);
    return Expanded(
      child: Column(children: [
        Icon(done ? Icons.check_circle_rounded : icon, size: 20, color: color),
        const SizedBox(height: 4),
        Text(label,
            style: GoogleFonts.plusJakartaSans(
                fontSize: 11, fontWeight: FontWeight.w700, color: color)),
      ]),
    );
  }

  /// On-device preview: this phone's specs + build/install/launch
  /// steps + a phone frame holding the latest screen capture.
  Widget _devicePreviewCard(BuildContext context, bool isDark) {
    final built = _builtApk != null || _builtAab != null;
    final installed = _builtApk != null && _installedFor == _builtApk;
    final shot = _previewShotPath;
    final hasShot = shot != null && File(shot).existsSync();
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.06)
                : Colors.black.withValues(alpha: 0.04)),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(LucideIcons.smartphone, size: 16, color: Dt.accent),
            const SizedBox(width: 8),
            Text('On-device preview',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 14, fontWeight: FontWeight.w800)),
          ]),
          const SizedBox(height: 8),
          FutureBuilder<Map<String, dynamic>>(
            future: ScreenCaptureService.deviceInfo(),
            builder: (context, snap) {
              final info = snap.data ?? const {};
              TextStyle s(bool strong) => GoogleFonts.plusJakartaSans(
                    fontSize: 11.5,
                    fontWeight: strong ? FontWeight.w700 : FontWeight.w500,
                    color: strong
                        ? Theme.of(context).colorScheme.onSurface
                        : Theme.of(context).hintColor,
                  );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    [
                      if ((info['model'] as String?)?.isNotEmpty == true)
                        info['model'],
                      if ((info['androidVersion'] as String?)
                              ?.isNotEmpty ==
                          true)
                        info['androidVersion'],
                    ].join(' · '),
                    style: s(true),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'RAM ${_fmtGb(info['availRamBytes'])} free of ${_fmtGb(info['totalRamBytes'])} · Storage ${_fmtGb(info['freeStorageBytes'])} free of ${_fmtGb(info['totalStorageBytes'])}',
                    style: s(false),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          Row(children: [
            _previewStep(Icons.build_rounded, 'Build', built, isDark),
            _previewStep(
                Icons.download_rounded, 'Install', installed, isDark),
            _previewStep(
                Icons.play_arrow_rounded, 'Launch', _launched, isDark),
          ]),
          const SizedBox(height: 14),
          Center(
            child: Container(
              width: 190,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                border: Border.all(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.25)
                        : Colors.black.withValues(alpha: 0.3),
                    width: 2),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(26),
                child: AspectRatio(
                  aspectRatio: 9 / 17.5,
                  child: hasShot
                      ? Image.file(File(shot), fit: BoxFit.cover)
                      : Container(
                          color: isDark
                              ? const Color(0xFF23232E)
                              : const Color(0xFFF1F5F9),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(LucideIcons.smartphone,
                                  size: 34,
                                  color: Theme.of(context)
                                      .hintColor
                                      .withValues(alpha: 0.5)),
                              const SizedBox(height: 10),
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 16),
                                child: Text(
                                  installed
                                      ? 'Launched app will appear here.\nTap Capture screenshot.'
                                      : 'Build & install the APK,\nthen capture a screenshot.',
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.plusJakartaSans(
                                      fontSize: 11,
                                      color: Theme.of(context).hintColor),
                                ),
                              ),
                            ],
                          ),
                        ),
                ),
              ),
            ),
          ),
          if (_capturing) ...[
            const SizedBox(height: 10),
            const LinearProgressIndicator(minHeight: 2),
            const SizedBox(height: 6),
            Text('Capturing from this phone…',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 11, color: Theme.of(context).hintColor)),
          ],
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            FilledButton.icon(
              onPressed: (_builtApk != null && !_building)
                  ? _installAndLaunch
                  : null,
              icon: const Icon(LucideIcons.download, size: 15),
              label: const Text('Install & launch'),
            ),
            OutlinedButton.icon(
              onPressed: (installed && !_capturing) ? _capturePreview : null,
              icon: const Icon(LucideIcons.camera, size: 15),
              label: Text(_capturing ? 'Capturing…' : 'Capture screenshot'),
            ),
            OutlinedButton.icon(
              onPressed: installed ? _openInstalledApp : null,
              icon: const Icon(LucideIcons.play, size: 15),
              label: const Text('Open app'),
            ),
          ]),
          if (installed && !_capturing && !hasShot)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                "When Android asks to record the screen, choose "
                "\"Entire screen\" so the launched app is captured.",
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 10.5, color: Theme.of(context).hintColor),
              ),
            ),
        ],
      ),
    );
  }

  Widget _previewPane(BuildContext context, bool isDark) {
    if (_generatedFiles.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(LucideIcons.smartphone,
                  size: 48,
                  color: Theme.of(context).hintColor.withValues(alpha: 0.3)),
              const SizedBox(height: 16),
              Text(
                'No project yet',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).hintColor),
              ),
              const SizedBox(height: 8),
              Text(
                'Pick a starter template, or describe your app below and AI will generate the Android project.',
                textAlign: TextAlign.center,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 12.5,
                    height: 1.45,
                    color: Theme.of(context).hintColor),
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: _backToGallery,
                icon: const Icon(LucideIcons.layoutGrid, size: 15),
                label: const Text('Browse starter templates'),
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _appIdentityCard(context, isDark),
        const SizedBox(height: 16),
        _devicePreviewCard(context, isDark),
        const SizedBox(height: 16),
        if (_builtApk != null || _builtAab != null) ...[
          _artifactReadyCard(context, isDark),
          const SizedBox(height: 16),
        ],
        // Live preview for HTML/JS/CSS content (WebView wrapper apps)
        if (_hasWebPreview()) _livePreviewSection(context, isDark),
        if (_hasWebPreview()) const SizedBox(height: 16),
        _infoCard(context, isDark),
        const SizedBox(height: 16),
        _projectSummary(context, isDark),
      ],
    );
  }

  /// The "home" card of a project: identity + the two primary actions, so the
  /// main job (build an APK) is always one tap away.
  Widget _appIdentityCard(BuildContext context, bool isDark) {
    final p = _project.value;
    final t = _selectedTemplate.value;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surface : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? Colors.white.withValues(alpha: 0.07) : Dt.hairline,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Dt.accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(_iconForTemplate(t?.icon ?? 'file'),
                    size: 20, color: Dt.accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p?.name ?? 'Android project',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 15, fontWeight: FontWeight.w800)),
                    Text(p?.appId ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.firaCode(
                            fontSize: 10.5,
                            color: Theme.of(context).hintColor)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '${t?.name ?? 'Custom'} · ${_generatedFiles.length} files · Android (Kotlin, API 34)',
            style: GoogleFonts.plusJakartaSans(
                fontSize: 11.5, color: Theme.of(context).hintColor),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: Dt.accent),
                  onPressed: _building ? null : _buildOnDevice,
                  icon: const Icon(LucideIcons.hammer, size: 16),
                  label: Text(_building ? 'Building…' : 'Build APK on device'),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Export ZIP',
                icon: const Icon(LucideIcons.download, size: 18),
                onPressed: _exportZip,
              ),
              IconButton(
                tooltip: 'Build console',
                icon: const Icon(LucideIcons.terminal, size: 18),
                onPressed: () => _tab.value = 'console',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _artifactReadyCard(BuildContext context, bool isDark) {
    final isApk = _builtApk != null;
    final path = _builtApk ?? _builtAab ?? '';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.green.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.green.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(Icons.check_circle_rounded,
                size: 18, color: Colors.green),
            const SizedBox(width: 8),
            Expanded(
              child: Text(isApk ? 'APK built on this device' : 'AAB built',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 13, fontWeight: FontWeight.w800)),
            ),
          ]),
          const SizedBox(height: 6),
          Text(path,
              style: GoogleFonts.firaCode(
                  fontSize: 10, color: Theme.of(context).hintColor)),
          const SizedBox(height: 10),
          Row(children: [
            if (isApk)
              Expanded(
                child: FilledButton.icon(
                  icon: const Icon(Icons.install_mobile_rounded, size: 16),
                  label: const Text('Install on this device'),
                  onPressed: _installBuiltApk,
                ),
              )
            else
              Expanded(
                child: FilledButton.icon(
                  icon: const Icon(LucideIcons.share2, size: 16),
                  label: const Text('Share AAB'),
                  onPressed: _shareBuiltAab,
                ),
              ),
            if (isApk) ...[
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Share APK',
                icon: const Icon(LucideIcons.share2),
                onPressed: _shareBuiltApk,
              ),
            ],
          ]),
        ],
      ),
    );
  }

  Widget _infoCard(BuildContext context, bool isDark) {
    final t = _selectedTemplate.value;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Dt.accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Dt.accent.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(_iconForTemplate(t?.icon ?? 'file'),
                  size: 18, color: Dt.accent),
              const SizedBox(width: 8),
              Text(t?.name ?? 'Project',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 14, fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Build the APK right here (Gradle runs on-device), or push the exported ZIP to GitHub — the included Actions workflow builds it there too.',
            style: GoogleFonts.plusJakartaSans(
                fontSize: 12, height: 1.45, color: Theme.of(context).hintColor),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _stepBadge('1', 'Build APK'),
              const SizedBox(width: 8),
              Icon(LucideIcons.arrowRight, size: 12, color: Theme.of(context).hintColor),
              const SizedBox(width: 8),
              _stepBadge('2', 'Install'),
              const SizedBox(width: 8),
              Icon(LucideIcons.arrowRight, size: 12, color: Theme.of(context).hintColor),
              const SizedBox(width: 8),
              _stepBadge('3', 'Test app'),
            ],
          ),
          const SizedBox(height: 12),
          // APK install is inherently Android (PackageInstaller). On
          // desktop the OS can't install APKs — hide instead of failing.
          if (Platform.isAndroid)
            OutlinedButton.icon(
              icon: const Icon(LucideIcons.packageOpen, size: 14),
              label: const Text('Install APK from device'),
              onPressed: _installApk,
            ),
        ],
      ),
    );
  }

  /// Pick a downloaded APK (SAF) and install it without ADB.
  Future<void> _installApk() async {
    if (!Get.isRegistered<ApkInstallerService>()) {
      AppSnackbar.showTop('Unavailable', 'Installer service is not running.');
      return;
    }
    final err =
        await Get.find<ApkInstallerService>().pickAndInstall();
    if (err == null) {
      AppSnackbar.showTop('Installing', 'Confirm the install on your device.');
    } else if (err != 'No file picked.') {
      AppSnackbar.showTop('Install failed', err);
    }
  }

  Widget _stepBadge(String num, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 18,
          height: 18,
          decoration: const BoxDecoration(
            color: Dt.accent,
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(num,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 9, fontWeight: FontWeight.w800, color: Colors.white)),
          ),
        ),
        const SizedBox(width: 4),
        Text(label,
            style: GoogleFonts.plusJakartaSans(
                fontSize: 10, fontWeight: FontWeight.w600)),
      ],
    );
  }

  bool _hasWebPreview() {
    if (_generatedFiles.isEmpty) return false;
    // Check if any generated file is HTML/JS/CSS (previewable content)
    return _generatedFiles.keys.any((f) =>
        f.endsWith('.html') ||
        f.endsWith('.js') ||
        f.endsWith('.css') ||
        f.endsWith('.htm'));
  }

  Widget _livePreviewSection(BuildContext context, bool isDark) {
    return Container(
      height: 300,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? Colors.white.withValues(alpha: 0.08) : Dt.hairline,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: LivePreview(
        htmlContent: _composePreviewHtml(),
        title: 'Live Preview',
      ),
    );
  }

  String _composePreviewHtml() {
    // If there's an index.html, use it; otherwise compose from all files
    final indexHtml = _generatedFiles['index.html'] ?? _generatedFiles['assets/index.html'];
    if (indexHtml != null) {
      // Inline CSS/JS into HTML
      var html = indexHtml;
      final cssFiles = _generatedFiles.entries.where((e) => e.key.endsWith('.css'));
      final jsFiles = _generatedFiles.entries.where((e) => e.key.endsWith('.js'));
      for (final css in cssFiles) {
        html = html.replaceAll(
          RegExp(r'<link\s+rel="stylesheet"\s+href="[^"]*${css.key}"\s*/?>'),
          '<style>${css.value}</style>',
        );
      }
      for (final js in jsFiles) {
        html = html.replaceAll(
          RegExp(r'<script\s+src="[^"]*${js.key}"\s*></script>'),
          '<script>${js.value}</script>',
        );
      }
      return html;
    }
    // Fallback: compose from all files
    final buffer = StringBuffer('<!DOCTYPE html><html><head><meta charset="utf-8"></head><body>');
    for (final entry in _generatedFiles.entries) {
      if (entry.key.endsWith('.css')) {
        buffer.write('<style>${entry.value}</style>');
      } else if (entry.key.endsWith('.js')) {
        buffer.write('<script>${entry.value}</script>');
      } else if (entry.key.endsWith('.html') || entry.key.endsWith('.htm')) {
        buffer.write(entry.value);
      }
    }
    buffer.write('</body></html>');
    return buffer.toString();
  }

  Widget _projectSummary(BuildContext context, bool isDark) {
    final files = _generatedFiles.keys.toList()..sort();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surface : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? Colors.white.withValues(alpha: 0.07) : Dt.hairline,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(LucideIcons.folderOpen, size: 16, color: Dt.accent),
              const SizedBox(width: 8),
              Text('${files.length} files',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 13, fontWeight: FontWeight.w800)),
              const Spacer(),
              TextButton.icon(
                onPressed: _exportZip,
                icon: const Icon(LucideIcons.download, size: 14),
                label: const Text('Export ZIP'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...files.map((f) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    Icon(_iconForFile(f),
                        size: 12,
                        color: Dt.accent.withValues(alpha: 0.7)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(f,
                          style: GoogleFonts.firaCode(
                              fontSize: 10.5, color: Theme.of(context).hintColor)),
                    ),
                  ],
                ),
              )),
        ],
      ),
    );
  }

}

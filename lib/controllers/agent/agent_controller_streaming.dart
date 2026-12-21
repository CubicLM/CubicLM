/// CubicWeb Builder feature file: agent_controller_streaming
part of '../agent_controller.dart';

extension AgentControllerStreaming on AgentController {
  void _touch() => revision.value++;


  void _streamStatus(String prefix, int chars) {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _lastStatusMs < 300) return;
    _lastStatusMs = now;
    buildStatus.value = '$prefix… ${(chars / 1024).toStringAsFixed(1)}k chars';
    // Mirror streaming progress into the activity timeline too (throttled
    // to one step per 20s, and only when no real step landed recently),
    // so Chat shows the model actively working between file steps
    // without flooding the timeline with near-identical lines.
    try {
      var lastMs = 0;
      if (buildSteps.isNotEmpty) {
        lastMs = int.tryParse(buildSteps.last['ms'] ?? '') ?? 0;
      }
      if (now - lastMs >= 20000) {
        stepWorking(
            '$prefix · ${(chars / 1024).toStringAsFixed(1)}k chars received');
      }
    } catch (_) {}
  }


  /// Merge one streamed buffer into live file state.
  ///
  /// - Updates [streamingFiles] so the Files tab + streaming editor
  ///   show code AS the AI writes it (v0/Replit-style).
  /// - For previewable output (no package.json in the partial set) each
  ///   COMPLETE file is also written to disk (throttled) so the preview
  ///   WebView reloads live. The still-streaming trailing file is never
  ///   written — executing truncated JS only produces phantom errors.
  ///   npm/framework output skips disk writes - it cannot execute until
  ///   installed/built anyway.
  /// - Never throws; streaming must not break generation.
  Future<void> _flushPartial(String buf, String projectId) async {
    List<PartialWebFile> partial;
    try {
      partial = parsePartialFiles(buf);
    } catch (_) {
      return;
    }
    if (partial.isEmpty || _cancelled) return;
    streamingActive.value = true;
    var changed = false;
    for (final f in partial) {
      if (streamingFiles[f.path] != f.content) {
        streamingFiles[f.path] = f.content;
        changed = true;
        if (_announcedPaths.add(f.path)) {
          step('file', 'Writing ${f.path}…',
              path: f.path,
              diff: fileDiffBody('', f.content),
              ins: '${f.content.split('\n').length}');
        }
      }
    }
    if (!changed) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    final hasPackageJson = partial.any((f) {
      final p = f.path.toLowerCase();
      return p == 'package.json' || p.endsWith('/package.json');
    });
    if (!hasPackageJson && enableLivePreview.value && now - _lastLiveWriteMs >= liveFlushThrottle.value) {
      _lastLiveWriteMs = now;
      try {
        var wrote = false;
        for (final f in partial) {
          // NEVER write the still-streaming trailing file to disk: the
          // preview would execute truncated JS and report phantom
          // SyntaxErrors (then "auto-fix" fights the live stream).
          // Incomplete files only feed the streaming card.
          if (!f.complete) continue;
          final err = await _ws.writeFile(projectId, f.path, f.content);
          if (err == null) wrote = true;
        }
        if (wrote && !_cancelled) {
          await refreshFiles();
          livePreviewReady.value = true;
          _touch(); // reload the preview WebView
        }
      } catch (_) {}
    }
  }

  /// Merge issue lists without code+path duplicates (disk validation
  /// and write-fidelity often flag the same file twice).
  void _mergeIssues(List<ProjectIssue> base, List<ProjectIssue> extra) {
    final have = base.map((i) => '${i.code}:${i.path}').toSet();
    for (final i in extra) {
      if (have.add('${i.code}:${i.path}')) base.add(i);
    }
  }

  /// Generation integrity (§8): read back what was just written and
  /// compare byte-for-byte, plus hygiene-scan the generated source.
  /// Catches truncation/corruption between model output and disk —
  /// surfaced as blockers, never silently previewed.
  Future<List<ProjectIssue>> _verifyWriteFidelity(
      String projectId, Map<String, String> expected) async {
    final issues = <ProjectIssue>[];
    for (final e in expected.entries) {
      String? actual;
      try {
        actual = await _ws.readFile(projectId, e.key);
      } catch (_) {}
      if (actual == null) {
        issues.add(ProjectIssue('write-missing',
            '"${e.key}" is missing on disk after writing — the write failed.',
            path: e.key));
      } else if (actual.length != e.value.length) {
        issues.add(ProjectIssue('write-truncated',
            '"${e.key}" on disk (${actual.length} chars) differs from generated source (${e.value.length} chars) — truncated or corrupted in transit.',
            path: e.key));
      } else if (actual != e.value) {
        issues.add(ProjectIssue('write-corrupted',
            '"${e.key}" on disk differs from generated source — serialization corrupted it.',
            path: e.key));
      }
      issues.addAll(sourceHygieneIssues(e.key, e.value));
    }
    return issues;
  }

  /// Parse + collect silent truncations (file/total caps) so callers can
  /// surface them as blocking issues instead of serving partial source.
  List<WebFile> _parseChecked(String raw, List<String> truncatedOut) =>
      parseFiles(raw, onTruncated: truncatedOut.add);

  /// Turn collected truncations into blocking preview issues (§13).
  void _mergeTruncation(List<ProjectIssue> issues, List<String> truncated) {
    for (final t in truncated) {
      issues.add(ProjectIssue(
        'truncated-source',
        '"$t" was cut to fit size limits — ask the AI to regenerate it smaller or split it.',
        path: t.startsWith('(') ? null : t,
      ));
    }
    if (truncated.isNotEmpty) {
      step('error', 'Truncated ${truncated.length} file(s) — see issues.');
    }
  }

  /// Production build validation (`npm run build`) for Node projects.
  /// Streams real compiler output to the terminal; failures flow into
  /// the existing Ask-AI loop via the terminal wand button.
  Future<void> validateBuild() async {
    final p = project.value;
    if (p == null ||
        validatingBuild.value ||
        generating.value ||
        fixing.value) {
      return;
    }
    if (!projectNeedsNode(previewKind.value)) {
      AppSnackbar.showTop('Build check',
          'Only Node projects need `npm run build` — this one previews statically.',
          logHistory: false);
      return;
    }
    validatingBuild.value = true;
    buildStatus.value = 'Running production build…';
    term('> production build (host or PRoot runtime)');
    try {
      final dir = await _ws.dirFor(p.id);
      // Shared pipeline: host npm when present, PRoot guest on Android,
      // per-framework build args + static output detection.
      final outputDir = await Get.find<DevServerManager>().buildForPreview(
        workDir: dir.path,
        kind: previewKind.value,
        onLog: term,
      );
      term('✓ production build passed — static output: $outputDir');
      _say('assistant',
          'Production build passed ✅ Static output: $outputDir. Preview keeps running the dev server.');
      AppSnackbar.showTop('Build passed', 'Static output: $outputDir',
          logHistory: false);
    } on DevServerException catch (e) {
      term('✗ BUILD_FAILED (${e.code}) — ${e.message}');
      lastError.value = e.message;
      _say('assistant',
          'The production build failed (${e.code}) — full compiler output is in the Terminal. Tap the wand button there (Ask AI to Fix) and I’ll repair the source.');
    } catch (e) {
      term('✗ build check failed: $e');
      lastError.value = '$e';
    } finally {
      validatingBuild.value = false;
      buildStatus.value = null;
    }
  }

  /// Clear all live-streaming state (call when generation settles).
  void _clearStreaming() {
    try {
      streamingFiles.clear();
    } catch (_) {}
    streamingActive.value = false;
    livePreviewReady.value = false;
    _lastLiveWriteMs = 0;
  }
}

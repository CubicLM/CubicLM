/// CubicWeb Builder feature file: agent_controller_repair
part of '../agent_controller.dart';
/// Console-error repair loop + auto-test review.
extension AgentControllerRepair on AgentController {
  /// Called by the view's WebView console hook. Auto-repairs (bounded),
  /// otherwise surfaces with a manual Fix button.
  ///
  /// Page-load failures are classified first: a dead dev server is an
  /// environment problem (System Logs), never a rewrite trigger (§27).
  Future<void> onConsoleError(String message) async {
    final p = project.value;
    consoleError.value = message;
    term(
        '✗ console: ${message.length > 160 ? '${message.substring(0, 160)}…' : message}');
    if (message.startsWith('Page load failed') && p != null) {
      ClassificationResult? c;
      try {
        c = classifyFailure(
          stderr: message,
          platform: _cwPlatform(),
          localhostExpected: devServerUrl.value != null,
        );
      } catch (_) {}
      try {
        if (c != null && c.errorCode != null && !c.aiCanFix) {
          _cw?.log(
            severity: CwSeverity.error,
            category: c.category,
            component: 'WEBVIEW',
            errorCode: c.errorCode!,
            title: c.title,
            message: c.explanation,
            technicalDetails: message,
            operation: 'preview-load',
            projectId: p.id,
            traceId: currentTraceId,
            platform: _cwPlatform(),
            aiCanFix: false,
            fallbackAvailable: c.fallbackAvailable,
          );
          term(
              '■ ${c.errorCode} — ${c.title} (see System Logs; no code rewrite)');
        }
      } catch (_) {}
      // A failed page load is a serve problem, never a code problem:
      // restart the preview server instead of asking AI to "fix" code.
      term('■ preview load failed — restarting preview server…');
      await _serve();
      return;
    }
    if (p == null || fixing.value || generating.value) return;
    if (!autoFix.value || _autoRounds >= AgentController.maxRepairRounds) return;
    _autoRounds++;
    try {
      final short =
          message.length > 120 ? '${message.substring(0, 120)}…' : message;
      step('error', short);
      step('fix', 'Auto-fix round $_autoRounds/${AgentController.maxRepairRounds} — diagnosing…');
    } catch (_) {}
    await repairFromError(autoApply: true);
  }

  /// True when the triggering error deserves a file rewrite. Separated
  /// so the auto-fix trigger, the manual button and tests share it.
  bool _shouldRewriteForError(String err) {
    ClassificationResult c;
    try {
      c = classifyFailure(stderr: err, platform: _cwPlatform());
    } catch (_) {
      return true;
    }
    if (c.errorCode != null && !c.aiCanFix) {
      term(
          '■ ${c.errorCode} — ${c.title}: environment problem, skipping code rewrite (see System Logs)');
      _say('assistant',
          '${c.title} (${c.errorCode}). ${c.explanation} I did not modify your files — open CubicWeb System Logs for details.');
      return false;
    }
    return true;
  }

  Future<void> repairFromError({bool autoApply = false}) async {
    final p = project.value;
    final err = consoleError.value;
    if (p == null || err == null || err.isEmpty || fixing.value) return;
    if (!_hasUsableModel()) {
      lastError.value = _noModelMessage;
      AppSnackbar.showTop('Model needed', _noModelMessage, logHistory: false);
      return;
    }
    // No-loop guard (§5): environment failures must not trigger rewrites.
    if (!_shouldRewriteForError(err)) return;
    fixing.value = true;
    _cancelled = false; stopping.value = false;
    lastError.value = null;
    currentTraceId = newTraceId();
    _say('user', 'Auto-fix error: ${err.length > 200 ? '${err.substring(0, 200)}…' : err}');
    _say('activity', '');
    buildStatus.value = 'Fixing error…';
    term('⚙ auto-fix round $_autoRounds/${AgentController.maxRepairRounds}…');
    try {
      await _ws.saveCheckpoint(p.id, label: 'Before auto-fix');
      final projContext = await _projectContext(p.id, err);
      final raw = await _ask(
        prompt: 'Fix this runtime error in the "${p.name}" '
            '${p.framework} project:\n\nERROR:\n$err\n\n'
            'CURRENT FILES:\n$projContext\n\n'
            '${_cwDiagnosticsForAi()}'
            'LOCAL DEV CLIs (on-device): ${_cliContextLine()}\n\n'
            'RECENT TERMINAL (what happened so far):\n'
            '${terminalTail()}\n\n'
            'Return a files-JSON object with ONLY the corrected files '
            '(complete new contents).',
        system:
            '${webSystemPrompt(
              framework: p.framework, 
              brandIdentity: brandIdentity,
              library: selectedLibrary.value,
              designSystem: selectedDesignSystem.value,
            )}\nSTRICT: output only files that change.',
        onProgress: (n) => _streamStatus('Writing fix', n),
      );
      final truncated = <String>[];
      final parsed = _parseChecked(raw, truncated);
      if (_cancelled) return;
      
      pendingChanges.clear();
      final currentFiles = await _projectContents(p.id);
      for (final f in parsed) {
        final old = currentFiles[f.path] ?? '';
        pendingChanges[f.path] = {'old': old, 'new': f.content};
      }

      if (pendingChanges.isNotEmpty) {
        reviewingChanges.value = true;
        term('✓ auto-fix ready for review');
        step('fix', 'Auto-fix ready for review.');
        if (autoApply) {
          // Automatic path (console-error trigger): apply immediately —
          // leaving fixes unapplied just re-fires the same error loop.
          term('⚙ applying auto-fix…');
          await applyPendingChanges();
          _snapshotActivity();
          _say('assistant',
              'Auto-fix applied. I\'ll verify the preview again — if the error persists, I\'ll keep diagnosing (up to ${AgentController.maxRepairRounds} rounds).');
          _markLastAssistantWithBuild();
          return;
        }
      } else {
        term('! auto-fix suggested no changes');
        step('fix', 'No changes suggested.');
      }

      _snapshotActivity();
      final summary = buildTaskCompletionSummary(
        userPrompt: 'Diagnose and fix project issue',
        files: parsed,
        diffs: pendingChanges,
        thinkingText: _thinkingFull,
      );
      _say('assistant', summary);
      _markLastAssistantWithBuild();
      
      AppSnackbar.showTop(
        'Auto-fix ready',
        'Review the suggested fixes.',
        logHistory: false,
      );
      Future.delayed(const Duration(seconds: 1), () => captureCheckpointThumbnail());
    } catch (e) {
      if (_cancelled) {
        term('■ fix cancelled by user');
        return;
      }
      lastError.value = '$e';
      term('✗ auto-fix failed: $e');
      step('error', 'Auto-fix failed.');
      _snapshotActivity();
      _log('Auto-fix failed', e);
    } finally {
      fixing.value = false;
      buildStatus.value = null;
      _cancelled = false; stopping.value = false;
    }
  }

  // ── Browser Auto-Test ──

  /// Manual test button: checks console errors + asks AI to review code,
  /// then auto-fixes any issues found.
  Future<void> runAutoTest() async {
    final p = project.value;
    if (p == null || generating.value || fixing.value || stopping.value) return;
    if (!_hasUsableModel()) {
      lastError.value = _noModelMessage;
      AppSnackbar.showTop('Model needed', _noModelMessage, logHistory: false);
      return;
    }
    generating.value = true;
    _cancelled = false; stopping.value = false;
    lastError.value = null;
    _say('user', '🔍 Auto-test: review project for bugs and improvements');
    _say('activity', '');
    buildStatus.value = 'Running auto-test…';
    try {
      // 1) Check existing console errors.
      final consoleErr = consoleError.value;
      if (consoleErr != null && consoleErr.isNotEmpty) {
        term('✗ console error detected: $consoleErr');
        await repairFromError();
        if (generating.value) return; // already fixing
      }
      // 2) Ask AI to review all files for issues.
      final projContext = await _projectContext(p.id, 'QA review');
      final raw = await _ask(
        prompt: 'Auto-test the "${p.name}" ${p.framework} project. '
            'Review all files for: broken links, missing images, '
            'accessibility issues (alt text, contrast), responsive bugs, '
            'SEO problems (missing title/meta), performance issues, '
            'and any other bugs.\n\n'
            'CURRENT FILES:\n$projContext\n\n'
            'If you find issues, return a files-JSON object with the '
            'corrected files (complete new contents). If everything looks '
            'good, respond with just: OK',
        system: '${webSystemPrompt(framework: p.framework, brandIdentity: brandIdentity)}\n'
            'You are a QA engineer. Be thorough but practical.',
        onProgress: (n) => _streamStatus('Testing', n),
      );
      if (_cancelled) return;
      if (raw.trim() == 'OK') {
        _say('assistant',
            'All checks passed! No issues found. The project looks good.');
        term('✓ auto-test: all checks passed');
        AppSnackbar.showTop('Auto-test passed', 'No issues found.',
            logHistory: false);
      } else {
        final truncated = <String>[];
        final parsed = _parseChecked(raw, truncated);
        await _ws.saveCheckpoint(p.id, label: 'Before auto-test fix');
        var applied = 0;
        for (final f in parsed) {
          final werr = await _ws.writeFile(p.id, f.path, f.content);
          if (werr == null) applied++;
        }
        await _ws.touch(p.id);
        await refreshFiles();
        _touch();
        if (truncated.isNotEmpty) {
          term('⚠ truncated: ${truncated.join(', ')}');
        }
        if (applied > 0) {
          step('done', 'Applied $applied fixes from auto-test.');
          _snapshotActivity();
          _say(
              'assistant',
              'Auto-test found and fixed $applied file${applied == 1 ? '' : 's'}. '
                  'Preview reloaded — check the result.');
          _markLastAssistantWithBuild();
          term('✓ auto-test: fixed $applied files');
          AppSnackbar.showTop('Auto-test fixed',
              '$applied file${applied == 1 ? '' : 's'} updated.',
              logHistory: false);
        } else {
          step('done', 'No issues found.');
          _snapshotActivity();
        }
      }
    } catch (e) {
      if (_cancelled) {
        term('■ auto-test cancelled');
        return;
      }
      lastError.value = '$e';
      term('✗ auto-test failed: $e');
      step('error', 'Auto-test failed.');
      _snapshotActivity();
      _log('Auto-test failed', e);
    } finally {
      generating.value = false;
      buildStatus.value = null;
      _cancelled = false; stopping.value = false;
      updateSuggestions();
    }
  }
}

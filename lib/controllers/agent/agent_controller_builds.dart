/// CubicWeb Builder feature file: agent_controller_builds
part of '../agent_controller.dart';
/// Template start, modify, plan/build-from-plan flows.
extension AgentControllerBuilds on AgentController {
  /// Instant starter project from a built-in template. This is real,
  /// offline-capable HTML/CSS/JS — no AI call required — so CubicWeb Builder
  /// is usable (and previewable) before a model is connected.
  Future<void> startFromTemplate(WebStarterTemplate template) async {
    if (generating.value || fixing.value || stopping.value) return;
    generating.value = true;
    _cancelled = false; stopping.value = false;
    lastError.value = null;
    consoleError.value = null;
    pendingPlan.value = null;
    pendingChanges.clear();
    reviewingChanges.value = false;
    previewIssues.clear();
    _autoRounds = 0;
    currentTraceId = newTraceId();
    transcript.clear();
    buildStatus.value = 'Creating ${template.name}…';
    _say('user', 'Start from template: ${template.name}');
    _say('activity', '');
    _beginSteps();
    step('thinking', 'Creating ${template.name} project…');
    try {
      final p = await _ws.createProject(template.name, template.framework);
      project.value = p;
      framework.value = template.framework;
      topic.value = template.prompt;
      final templateFiles = template.buildFiles(p.name);
      final err = await _ws.importFiles(p.id, templateFiles);
      if (err != null) {
        throw Exception('Could not write template files — $err');
      }
      await refreshFiles();
      await _serve();
      _touch();
      updateSuggestions();
      step('done', '${templateFiles.length} files ready — live preview.');
      _snapshotActivity();
      _say(
          'assistant',
          'Your ${template.name} starter is ready and live in the preview. '
          'Ask me to change the copy, colors, sections or add new pages.');
      term('✓ template ready — ${templateFiles.length} files');
      Future.delayed(
          const Duration(seconds: 1), () => captureCheckpointThumbnail());
      AppSnackbar.showTop(
        'Template ready',
        '${template.name} is live — start editing or ask AI for changes.',
        logHistory: false,
      );
    } catch (e) {
      lastError.value = '$e';
      term('✗ template failed: $e');
      step('error', 'Template setup failed.');
      _log('Template project failed', e);
    } finally {
      generating.value = false;
      buildStatus.value = null;
      _cancelled = false; stopping.value = false;
      updateSuggestions();
    }
  }

  /// Follow-up change ("make navbar blue"): model returns ONLY
  /// changed/new files, merged over the workspace.
  Future<void> modifyProject() async {
    final p = project.value;
    final rawTopic = topic.value.trim();
    if (p == null || rawTopic.isEmpty || generating.value || fixing.value || stopping.value) return;
    final t = expandBuilderSlashCommand(rawTopic);
    if (!_hasUsableModel()) {
      lastError.value = _noModelMessage;
      AppSnackbar.showTop('Model needed', _noModelMessage, logHistory: false);
      return;
    }
    generating.value = true;
    _cancelled = false; stopping.value = false;
    lastError.value = null;
    currentTraceId = newTraceId();
    _say('user', rawTopic);
    _say('activity', '');
    buildStatus.value = 'Applying change…';
    _beginSteps();
    step('thinking', 'Planning the change…');
    String? beforeCp;
    try {
      beforeCp = await _ws.saveCheckpoint(p.id, label: 'Before modify');
      setLastUserCheckpoint(beforeCp);
      // Snapshot pre-modify contents for the diff view. Live partial
      // writes land on disk mid-stream, so "old" must come from BEFORE
      // generation — never from post-stream disk reads.
      Map<String, String> before = {};
      try {
        before = await _projectContents(p.id);
        var total = 0;
        for (final v in before.values) {
          total += v.length;
        }
        if (total > 1000000) before = {};
      } catch (_) {}
      final projContext = await _projectContext(p.id, t);
      // One-shot visual context: user long-pressed an element in preview.
      final picked = pickedElement.value;
      pickedElement.value = null;
      final pickedCtx = (picked != null && picked.trim().isNotEmpty)
          ? 'SELECTED ELEMENT (user picked this in the live preview — focus the change here):\n$picked\n\n'
          : '';
      // AgentMode: real tool loop against this project. Falls back
      // to the classic one-shot path when the runner is unavailable
      // or produced nothing (missing/disallowed tools, local model).
      if (agentMode.value) {
        await _captureAgentBefore(p);
        final ok = await runAgentBuild(
          p: p,
          prompt: 'Modify the "${p.name}" ${p.framework} project: $t\n\n'
              '${pickedCtx}CURRENT FILES OVERVIEW:\n$projContext\n\n'
              '${_cwDiagnosticsForAi()}'
              'LOCAL DEV CLIs (on-device): ${_cliContextLine()}',
          system:
              '${webSystemPrompt(framework: p.framework, brandIdentity: brandIdentity, library: selectedLibrary.value, designSystem: selectedDesignSystem.value)}\n'
              'Agent mode: explore with list_files/read_file/search_code, '
              'edit with edit_file/write_file (smallest change), verify '
              'with run_command (e.g. npm run build / node --check). '
              'You may create new files/folders. Finish with a short '
              'summary of what changed.',
        );
        if (_cancelled) {
          try {
            await _ws.rollbackToCheckpoint(p.id, beforeCp);
            await refreshFiles();
            _touch();
          } catch (_) {}
          term('■ modify cancelled by user — rolled back');
          return;
        }
        if (ok) {
          agentBeforeFiles.clear();
          await _serve();
          _touch();
          step('done', 'Change applied — preview updated.');
          _snapshotActivity();
          _say('assistant',
              'Agent finished the change. Review the files above, or tap Review Changes if anything is staged.');
          _markLastAssistantWithBuild();
          return;
        }
        agentBeforeFiles.clear();
        step('phase', 'Agent produced no changes — falling back to classic generation');
      }
      // Classic path: live research first (framed steps), grounded
      // in real sources. Agent mode already researches via tools.
      final research = agentMode.value ? '' : await collectResearch(t);
      if (_cancelled) {
        term('■ modify cancelled by user');
        return;
      }
      final raw = await _ask(
        prompt: 'Modify the "${p.name}" ${p.framework} project: $t\n\n'
            '${pickedCtx}CURRENT FILES:\n$projContext\n\n'
            '${research.isEmpty ? '' : '$research\n\n'}'
            '${_cwDiagnosticsForAi()}'
            'LOCAL DEV CLIs (on-device): ${_cliContextLine()}\n\n'
            'Return a files-JSON object with ONLY new or fully-rewritten changed files. '
            'You may create brand-new files and folders (styles.css, js/app.js, components/, assets/) whenever the change calls for it — split code into focused files instead of cramming everything into index.html.',
        system:
            '${webSystemPrompt(
              framework: p.framework, 
              brandIdentity: brandIdentity,
              library: selectedLibrary.value,
              designSystem: selectedDesignSystem.value,
            )}\nSTRICT: output only files that change (plus any brand-new files or folders the change needs).',
        onProgress: (n) => _streamStatus('Writing change', n),
        onPartial: (buf) => unawaited(_flushPartial(buf, p.id)),
      );
      if (_cancelled) {
        // Live partial writes may already be on disk — restore the
        // pre-modify snapshot so cancel is lossless.
        try {
          await _ws.rollbackToCheckpoint(p.id, beforeCp);
          await refreshFiles();
          _touch();
        } catch (_) {}
        term('■ modify cancelled by user — rolled back');
        return;
      }
      lastInsertions.value = 0;
      lastDeletions.value = 0;
      final truncated = <String>[];
      final parsed = _parseChecked(raw, truncated);
      step('thinking',
          'Model returned ${parsed.length} changed/new file(s) — preparing the review diff');

      pendingChanges.clear();
      for (final f in parsed) {
        final old = before[f.path] ?? await _ws.readFile(p.id, f.path);
        _calculateDiffStats(old ?? '', f.content);
        pendingChanges[f.path] = {'old': old ?? '', 'new': f.content};
        // Activity timeline: streaming already announced live writes;
        // non-streaming providers never fire onPartial, so announce
        // here (deduped via _announcedPaths) — otherwise the chat
        // shows thinking → done with no file steps at all.
        if (_announcedPaths.add(f.path)) {
          step('file',
              '${old == null ? 'Created' : 'Modified'} ${f.path}',
              path: f.path,
              diff: fileDiffBody(old ?? '', f.content),
              ins: '${f.content.split('\n').where((l) => !(old ?? '').split('\n').contains(l)).length}',
              del: '${(old ?? '').split('\n').where((l) => !f.content.split('\n').contains(l)).length}');
        }
      }
      
      if (pendingChanges.isNotEmpty) {
        reviewingChanges.value = true;
        term('✓ change ready for review');
        step('done', 'Change ready for review.');
      } else {
        term('! no changes generated');
        step('error', 'No changes generated.');
      }
      
      _snapshotActivity();
      final summary = buildTaskCompletionSummary(
        userPrompt: rawTopic,
        files: parsed,
        diffs: pendingChanges,
        thinkingText: _thinkingFull,
      );
      _say('assistant', summary, model: currentModelDisplayName());
      _markLastAssistantWithBuild();

    } catch (e) {
      if (_cancelled) {
        term('■ modify cancelled by user');
        return;
      }
      // Same guard as cancel: a mid-stream failure must not leave
      // live partial writes behind.
      final cp = beforeCp;
      if (cp != null) {
        try {
          await _ws.rollbackToCheckpoint(p.id, cp);
          await refreshFiles();
          _touch();
        } catch (_) {}
      }
      lastError.value = '$e';
      term('✗ modify failed: $e');
      step('error', 'Change failed — rolled back.');
      _snapshotActivity();
      _log('Project modify failed', e);
    } finally {
      _clearStreaming();
      generating.value = false;
      buildStatus.value = null;
      _cancelled = false; stopping.value = false;
      updateSuggestions();
    }
  }

  // ── Plan Mode ──

  /// Generate a structured plan (no code yet). User reviews, then approves.
  Future<void> generatePlan() async {
    final t = topic.value.trim();
    if (t.isEmpty || generating.value) return;
    if (!_hasUsableModel()) {
      lastError.value = _noModelMessage;
      AppSnackbar.showTop('Model needed', _noModelMessage, logHistory: false);
      return;
    }
    generating.value = true;
    _cancelled = false; stopping.value = false;
    lastError.value = null;
    transcript.clear();
    _say('user', t);
    buildStatus.value = 'Thinking through the plan…';
    try {
      final raw = await _ask(
        prompt: 'Plan this ${framework.value} project based on: $t\n\n'
            'Output a structured plan in this EXACT format inside a ```plan fenced block:\n\n'
            '```plan\n'
            'PROJECT: <short project name>\n'
            'FRAMEWORK: ${framework.value}\n'
            'DESCRIPTION: <1-2 sentence description>\n'
            'FILES:\n'
            '- index.html: <what this file does>\n'
            '- styles.css: <what this file does>\n'
            '- app.js: <what this file does>\n'
            'FEATURES:\n'
            '- <feature 1>\n'
            '- <feature 2>\n'
            'DESIGN:\n'
            '- <color scheme, layout style, typography>\n'
            '```\n\n'
            'Be specific about each file\'s purpose and the design decisions. '
            'Do NOT write any code yet — just the plan.',
        system: _planSystemPrompt(),
        onProgress: (n) => _streamStatus('Planning', n),
      );
      if (_cancelled) return;
      // Extract plan text from response
      final planText = _extractPlan(raw);
      pendingPlan.value = planText;
      _say('assistant', 'Here\'s my plan:\n\n$planText');
      term('✓ plan ready — review and tap Build to proceed');
      buildStatus.value = null;
    } catch (e) {
      if (_cancelled) {
        term('■ plan cancelled by user');
        return;
      }
      lastError.value = '$e';
      term('✗ plan failed: $e');
      _log('Plan generation failed', e);
    } finally {
      generating.value = false;
      buildStatus.value = null;
      _cancelled = false; stopping.value = false;
      updateSuggestions();
    }
  }

  /// Build from an approved plan (plan must be in pendingPlan).
  Future<void> buildFromPlan() async {
    final plan = pendingPlan.value;
    final t = topic.value.trim();
    if (plan == null || t.isEmpty || generating.value) return;
    if (!_hasUsableModel()) {
      lastError.value = _noModelMessage;
      AppSnackbar.showTop('Model needed', _noModelMessage, logHistory: false);
      return;
    }
    pendingPlan.value = null; // consume the plan
    generating.value = true;
    _cancelled = false; stopping.value = false;
    lastError.value = null;
    consoleError.value = null;
    _autoRounds = 0;
    _say('user', '✓ Build it');
    _say('activity', '');
    buildStatus.value = 'Building from plan…';
    try {
      final name = t.length > 40 ? '${t.substring(0, 40)}…' : t;
      final p = await _ws.createProject(name, framework.value);
      project.value = p;
      // Preload framework bones; the build modifies them from the plan.
      await initializeSkeleton(p.id, framework.value, p.name);
      final skeletonCtx = await _projectContext(p.id, t);
      final raw = await _ask(
        prompt:
            'Build this ${framework.value} project NOW based on this APPROVED plan:\n\n'
            '$plan\n\n'
            'ORIGINAL REQUEST: $t\n\n'
            'A ${framework.value} skeleton is already preloaded (see CURRENT '
            'SKELETON FILES below). Build ON it: every file listed in the '
            'plan MUST exist complete and working in the final project — '
            'return complete contents for every plan file you change or add; '
            'untouched skeleton files (config, README) need not be returned. '
            'Create new files/folders where the plan needs them. Never output '
            'node_modules/ or lockfiles. No placeholders.\n\n'
            'CURRENT SKELETON FILES:\n$skeletonCtx\n\n'
            'Output EXACTLY one ```files fenced block.',
        system: webSystemPrompt(
          framework: framework.value, 
          brandIdentity: brandIdentity,
          library: selectedLibrary.value,
          designSystem: selectedDesignSystem.value,
        ),
        onProgress: (n) => _streamStatus('Writing project', n),
      );
      if (_cancelled) return;
      buildStatus.value = 'Saving files…';
      final truncated = <String>[];
      final parsed = _parseChecked(raw, truncated);
      // Activity timeline file steps (this flow has no onPartial
      // streaming, so announce each parsed file explicitly).
      for (final f in parsed) {
        if (_announcedPaths.add(f.path)) {
          step('file', 'Writing ${f.path}…',
              path: f.path,
              diff: fileDiffBody('', f.content),
              ins: '${f.content.split('\n').length}');
        }
      }
      final err = await _ws
          .importFiles(p.id, {for (final f in parsed) f.path: f.content});
      if (err != null) {
        lastError.value = 'Some files failed: $err';
      }
      await refreshFiles();
      await _serve();
      if (truncated.isNotEmpty) {
        term('⚠ truncated: ${truncated.join(', ')}');
        _say('assistant',
            'Heads-up — ${truncated.length} file(s) were cut to fit size limits (${truncated.take(3).join(', ')}). Ask me to regenerate them smaller if anything looks off.');
      }
      _touch();
      buildStatus.value = null;
      step('done', 'Built ${parsed.length} files from plan.');
      _snapshotActivity();
      final summary = buildTaskCompletionSummary(
        userPrompt: 'Build project from plan',
        files: parsed,
        thinkingText: _thinkingFull,
      );
      _say('assistant', summary);
      _markLastAssistantWithBuild();
      term('✓ build done — ${files.length} files, preview live');
      Future.delayed(const Duration(seconds: 1), () => captureCheckpointThumbnail());
    } catch (e) {
      if (_cancelled) {
        term('■ build cancelled by user');
        return;
      }
      lastError.value = '$e';
      term('✗ build from plan failed: $e');
      step('error', 'Build from plan failed.');
      _snapshotActivity();
      _log('Build from plan failed', e);
      final p = project.value;
      if (p != null && files.isEmpty) {
        try {
          await deleteProject(p.id);
        } catch (_) {}
      }
    } finally {
      generating.value = false;
      buildStatus.value = null;
      _cancelled = false; stopping.value = false;
      updateSuggestions();
    }
  }

  String _planSystemPrompt() {
    return 'You are a senior web architect. When asked to plan a project, '
        'output a structured plan — NOT code. Use the exact format requested. '
        'Be specific about file purposes, features, and design decisions. '
        'Keep the plan concise but actionable.';
  }

  String _extractPlan(String raw) {
    final planuence = RegExp(r'```plan\n([\s\S]*?)```');
    final m = planuence.firstMatch(raw);
    if (m != null) return m.group(1)!.trim();
    // Fallback: return everything after "PLAN:" or the full response
    final planIdx = raw.indexOf('PLAN:');
    if (planIdx >= 0) return raw.substring(planIdx).trim();
    return raw.trim();
  }
}

/// Project generation, planning, repair, and context building.
///
/// Split from `agent_controller.dart` - behavior is unchanged.
/// Contains: modifyProject(), generatePlan(), buildFromPlan(), _planSystemPrompt(), _extractPlan()
///   onConsoleError(), _shouldRewriteForError(), repairFromError(), runAutoTest(), _projectContext()
///   openProject(), updateSuggestions()
part of 'agent_controller.dart';

/// Contextual quick-action chips for the chat composer. Pure so the
/// rules are unit-testable: suggestions derive from the project topic,
/// name, framework, file inventory, error state, and what the user last
/// asked — never a fixed demo list.
List<String> suggestionChipsFor({
  required String topic,
  required String projectName,
  required String framework,
  required int fileCount,
  required List<String> filePaths,
  required bool hasError,
  required String lastUserText,
  bool hasProject = true,
}) {
  if (!hasProject) {
    return const [
      'Build a modern landing page',
      'Create a crypto dashboard',
      'Build a developer portfolio',
      'Create a minimalist blog',
    ];
  }
  final list = <String>[];
  void add(String s) {
    if (s.trim().isEmpty || list.contains(s)) return;
    list.add(s);
  }

  final hay = '$topic $projectName'.toLowerCase();
  final last = lastUserText.toLowerCase();
  final paths = filePaths.join(' ').toLowerCase();
  bool hasPath(String needle) => paths.contains(needle);

  // 1) Broken preview beats everything.
  if (hasError) add('Fix all console and preview errors');

  // 2) Topic-aware suggestions (first matching category wins).
  const topicRules = <(List<String>, List<(String, String)>)>[
    (
      ['coffee', 'cafe', 'restaurant', 'bakery', 'pizza', 'food', 'recipe', 'menu'],
      [
        ('Add a menu section with prices and photos', 'menu'),
        ('Show opening hours and location with a map', 'location'),
      ],
    ),
    (
      ['shop', 'store', 'ecommerce', 'e-commerce', 'cart', 'fashion', 'clothing'],
      [
        ('Add a product grid with prices and ratings', 'product'),
        ('Add a sliding shopping cart drawer', 'cart'),
      ],
    ),
    (
      ['portfolio', 'photographer', 'designer', 'freelancer', 'photography'],
      [
        ('Add a projects showcase grid with filters', 'project'),
        ('Add a services section with packages', 'service'),
      ],
    ),
    (
      ['blog', 'news', 'magazine', 'article', 'journal'],
      [
        ('Add a newsletter signup section', 'newsletter'),
        ('Add a popular posts sidebar', 'sidebar'),
      ],
    ),
    (
      ['dashboard', 'admin', 'analytics', 'crm', 'saas metrics'],
      [
        ('Add stat cards with trend indicators', 'stat'),
        ('Add a notifications panel', 'notification'),
      ],
    ),
    (
      ['gym', 'fitness', 'yoga', 'health', 'clinic', 'doctor', 'medical'],
      [
        ('Add a class schedule table', 'schedule'),
        ('Add trainer or doctor profiles', 'profile'),
      ],
    ),
    (
      ['travel', 'hotel', 'tour', 'booking', 'vacation'],
      [
        ('Add destination cards with prices', 'destination'),
        ('Add a booking form with date picker', 'booking'),
      ],
    ),
    (
      ['music', 'podcast', 'audio', 'band'],
      [
        ('Add an audio player section', 'player'),
        ('Add an episodes or tracks list', 'episode'),
      ],
    ),
    (
      ['real estate', 'property', 'realtor'],
      [
        ('Add property listings with prices', 'listing'),
        ('Add a mortgage calculator', 'mortgage'),
      ],
    ),
    (
      ['education', 'course', 'school', 'academy', 'learn'],
      [
        ('Add course cards with levels and prices', 'course'),
        ('Add instructor profiles', 'instructor'),
      ],
    ),
    (
      ['landing', 'startup', 'saas', 'business', 'agency', 'company', 'productivity'],
      [
        ('Add a pricing section with 3 tiers', 'pric'),
        ('Add customer testimonials', 'testimon'),
      ],
    ),
  ];
  for (final (keywords, suggestions) in topicRules) {
    if (keywords.any(hay.contains)) {
      for (final (text, pathNeedle) in suggestions) {
        if (!hasPath(pathNeedle)) add(text);
      }
      break;
    }
  }

  // 2b) One-file projects should graduate to separate files.
  if (paths.contains('index.html') && !hasPath('.css') && !hasPath('.js')) {
    add('Split CSS and JS into separate files');
  }

  // 3) Chat-aware: don't re-suggest what the user just asked for.
  final askedDark = last.contains('dark');
  final askedResponsive = last.contains('responsive') || last.contains('mobile');
  if (askedDark) {
    add('Switch back to a light theme');
  } else if (!hay.contains('dark mode')) {
    add('Add a dark mode toggle');
  }
  if (!askedResponsive) add('Make it fully responsive');
  if (!last.contains('ui') && !last.contains('design') && !last.contains('style')) {
    add('Improve the UI styling');
  }

  // 4) Small projects get foundational sections first.
  if (fileCount < 5 && !hasPath('contact')) {
    add('Add a contact section');
  }

  // 5) Framework-shaped suggestions.
  final f = framework.toLowerCase();
  if (f.contains('react') || f.contains('next')) {
    add('Add scroll-triggered animations');
    add('Extract repeating sections into components');
  } else {
    if (!hasPath('nav') && !hasPath('header')) {
      add('Add a sticky navigation bar');
    }
    if (!hasPath('footer')) add('Add a footer with social links');
  }

  // 6) Finishing touches.
  add('Polish the typography');
  if (!last.contains('error') && !last.contains('fix')) {
    add('Add subtle glassmorphism styles');
  }

  return list.take(8).toList();
}

/// Parses a Browser Automation verdict reply into a list of visual
/// issues (empty = page OK). Tolerates prose around the JSON object.
List<String> parseVerifyVerdict(String raw) {
  try {
    final s = raw.indexOf('{');
    final e = raw.lastIndexOf('}');
    if (s >= 0 && e > s) {
      final j = jsonDecode(raw.substring(s, e + 1));
      if (j is Map) {
        final issues = j['issues'];
        if (issues is List && issues.isNotEmpty) {
          return issues.map((x) => x.toString()).take(5).toList();
        }
        if (j['ok'] == true) return const [];
      }
    }
  } catch (_) {}
  final lower = raw.toLowerCase();
  if (lower.contains('"ok"') && lower.contains('false')) {
    return const ['Visual issues detected in the preview screenshot'];
  }
  return const [];
}

extension AgentControllerGeneration on AgentController {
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
    final t = topic.value.trim();
    if (p == null || t.isEmpty || generating.value || fixing.value || stopping.value) return;
    if (!_hasUsableModel()) {
      lastError.value = _noModelMessage;
      AppSnackbar.showTop('Model needed', _noModelMessage, logHistory: false);
      return;
    }
    generating.value = true;
    _cancelled = false; stopping.value = false;
    lastError.value = null;
    currentTraceId = newTraceId();
    _say('user', t);
    _say('activity', '');
    buildStatus.value = 'Applying change…';
    _beginSteps();
    step('thinking', 'Planning the change…');
    String? beforeCp;
    try {
      beforeCp = await _ws.saveCheckpoint(p.id, label: 'Before modify');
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
      final raw = await _ask(
        prompt: 'Modify the "${p.name}" ${p.framework} project: $t\n\n'
            '${pickedCtx}CURRENT FILES:\n$projContext\n\n'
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
        userPrompt: t,
        files: parsed,
        diffs: pendingChanges,
        thinkingText: _thinkingFull,
      );
      _say('assistant', summary);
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

  /// Context Management (Mini-RAG): Build a relevant context for the prompt.
  /// Prioritizes files mentioned in the prompt or symbol names.
  Future<String> _projectContext(String projectId, [String? userPrompt]) async {
    final buf = StringBuffer();
    final allFiles = await _ws.listFiles(projectId);
    final sortedFiles = List<String>.from(allFiles);

    // Prioritization logic
    if (userPrompt != null && userPrompt.isNotEmpty) {
      final promptLower = userPrompt.toLowerCase();
      
      // 1. Check for explicit file mentions
      final mentioned = sortedFiles.where((f) => promptLower.contains(f.toLowerCase())).toList();
      
      // 2. Check for symbol mentions (functions, components)
      final symbols = await scanProjectSymbols();
      final mentionedBySymbol = <String>{};
      for (final s in symbols) {
        final name = s['name']?.toString().toLowerCase();
        if (name != null && promptLower.contains(name)) {
          mentionedBySymbol.add(s['file']);
        }
      }

      // Re-sort: Mentioned files first, then by symbol, then others.
      sortedFiles.sort((a, b) {
        final aMentioned = mentioned.contains(a) || mentionedBySymbol.contains(a);
        final bMentioned = mentioned.contains(b) || mentionedBySymbol.contains(b);
        if (aMentioned && !bMentioned) return -1;
        if (!aMentioned && bMentioned) return 1;
        return a.compareTo(b);
      });
    }

    var used = 0;
    for (final path in sortedFiles) {
      final content = await _ws.readFile(projectId, path) ?? '';
      
      // If we're getting close to the limit, start truncating less relevant files
      int maxFileChars = 8000;
      if (used > AgentController.maxContextChars * 0.7) maxFileChars = 2000;

      if (content.length > maxFileChars) {
        buf.writeln('--- $path (first ${maxFileChars ~/ 1024}KB of ${content.length}) ---');
        final head = content.substring(0, maxFileChars);
        if (used + head.length > AgentController.maxContextChars) break;
        buf.writeln(head);
        used += head.length;
      } else {
        if (used + content.length > AgentController.maxContextChars) break;
        buf.writeln('--- $path ---');
        buf.writeln(content);
        used += content.length;
      }
    }
    return buf.toString();
  }

  /// Browser Automation: capture the live preview, review the
  /// screenshot with the model, and (once) auto-fix visual issues by
  /// routing them through the normal modify flow. Screenshots land in
  /// the chat transcript as role 'screenshot'.
  Future<String?> _capturePreviewShot() async {
    final web = previewWebController;
    if (web == null) return null;
    try {
      // Let the preview finish rendering before capturing.
      await Future.delayed(const Duration(milliseconds: 900));
      if (_cancelled) return null;
      final bytes = await web.takeScreenshot();
      if (bytes == null || bytes.isEmpty) return null;
      try {
        final decoded = img.decodeImage(bytes);
        if (decoded == null) return base64Encode(bytes);
        final resized = img.copyResize(decoded, width: 720);
        return base64Encode(img.encodeJpg(resized, quality: 72));
      } catch (_) {
        return base64Encode(bytes);
      }
    } catch (_) {
      return null;
    }
  }

  Future<String> _previewDomSnapshot() async {
    final web = previewWebController;
    if (web == null) return '';
    try {
      final r = await web.evaluateJavascript(source: '''
(function(){try{var t=(document.body?document.body.innerText:'').replace(/\\s+/g,' ').slice(0,700);
var broken=0; for(var i=0;i<document.images.length;i++){if(document.images[i].complete&&document.images[i].naturalWidth===0)broken++;}
return JSON.stringify({title:document.title,h1:(document.querySelector('h1')||{}).innerText||'',text:t,images:document.images.length,brokenImages:broken,links:document.links.length});}catch(e){return '{}';}})()
''');
      if (r is String) return r;
      if (r != null) return r.toString();
    } catch (_) {}
    return '';
  }

  /// Stitches per-device screenshots side by side (desktop | phone |
  /// tablet) into one image the vision model can judge at once.
  String? _montageShots(List<String> shotsB64) {
    try {
      final imgs = <img.Image>[];
      for (final s in shotsB64) {
        final d = img.decodeImage(base64Decode(s));
        if (d == null) continue;
        imgs.add(img.copyResize(d, height: 560));
      }
      if (imgs.isEmpty) return null;
      if (imgs.length == 1) return shotsB64.first;
      const gap = 12;
      var totalW = gap;
      var maxH = 0;
      for (final i in imgs) {
        totalW += i.width + gap;
        if (i.height > maxH) maxH = i.height;
      }
      final out = img.Image(width: totalW, height: maxH);
      img.fill(out, color: img.ColorRgb8(20, 20, 24));
      var x = gap;
      for (final i in imgs) {
        img.compositeImage(out, i, dstX: x, dstY: 0);
        x += i.width + gap;
      }
      return base64Encode(img.encodeJpg(out, quality: 72));
    } catch (_) {
      return shotsB64.isNotEmpty ? shotsB64.first : null;
    }
  }

  Future<List<String>> _reviewScreenshot(String shotB64,
      [String devicesLabel = 'Desktop']) async {
    final prev = attachedImage.value;
    attachedImage.value = shotB64;
    generating.value = true;
    buildStatus.value = 'Browser Automation reviewing preview…';
    try {
      final dom = await _previewDomSnapshot();
      final consoleErr = consoleError.value ?? '';
      final raw = await _ask(
        system:
            'You are a meticulous visual QA reviewer for a website you just built. '
            'You are given a screenshot of the live preview and a DOM summary. '
            'Judge ONLY what is visible: layout, spacing, alignment, contrast, '
            'broken images, overflow, missing content, unreadable text. '
            'Reply with ONLY a JSON object: {"ok": true, "issues": []} when the '
            'page renders correctly, otherwise {"ok": false, "issues": ["specific visual problem", ...]}. '
            'Max 5 issues, each very specific and actionable.',
        prompt: 'Review this preview screenshot(s).\n'
            'Devices shown left to right: $devicesLabel. Judge EACH device '
            'size separately (desktop / phone / tablet layouts, overflow, '
            'tap targets, readability) and prefix device-specific issues '
            'with [phone]/[tablet]/[desktop].\n'
            'DOM summary: $dom\n'
            'Console error: ${consoleErr.isEmpty ? 'none' : consoleErr}\n'
            'What the user asked for in this build: ${topic.value}',
        // Vision/reasoning models can trickle chunks indefinitely;
        // bound the review so automation never hangs the builder.
      ).timeout(const Duration(seconds: 150));
      return parseVerifyVerdict(raw);
    } finally {
      attachedImage.value = prev;
      generating.value = false;
      buildStatus.value = null;
    }
  }

  /// Post-build visual verification (Browser Automation setting).
  /// Captures preview screenshots into the chat, asks the model to
  /// review them, and routes any visual issues through one auto-fix
  /// modify round. No-op unless enabled, a project is open, a model is
  /// ready, and the preview is actually serving.
  Future<void> verifyPreviewWithAi() async {
    if (_verifyRunning || !browserAutomation.value) return;
    if (generating.value || fixing.value || stopping.value) return;
    final p = project.value;
    if (p == null || !_hasUsableModel()) return;
    final url = previewUrl.value;
    if (previewWebController == null || url == null || url.isEmpty) return;
    _verifyRunning = true;
    try {
      for (var round = 0; round <= 1; round++) {
        if (_cancelled) break;
        // Multi-device capture (Grid parity): flip the preview
        // emulator through desktop → phone → tablet so the model
        // judges responsive layout at each real viewport size.
        final shots = <String>[];
        final labels = <String>[];
        try {
          _say('assistant',
              'Browser Automation: capturing desktop, phone and tablet previews…');
          for (final d in [0, 2, 1]) {
            if (_cancelled) break;
            previewDevice.value = d;
            await Future.delayed(
                Duration(milliseconds: d == 0 ? 900 : 1900));
            final shot = await _capturePreviewShot();
            if (shot != null) {
              _say('screenshot', shot);
              shots.add(shot);
              labels.add(kPreviewDevices[d].label);
            }
          }
        } finally {
          previewDevice.value = 0;
        }
        if (shots.isEmpty || _cancelled) {
          if (round == 0 && !_cancelled) {
            _say('assistant',
                'Browser Automation could not capture the preview screenshot — is the preview loaded?');
          }
          break;
        }
        final montage = _montageShots(shots) ?? shots.first;
        final issues =
            await _reviewScreenshot(montage, labels.join(' | '));
        if (_cancelled) break;
        if (issues.isEmpty) {
          _say(
              'assistant',
              round == 0
                  ? '✓ Browser Automation verified the preview — the page renders correctly.'
                  : '✓ Browser Automation re-checked the preview — the fixes landed correctly.');
          break;
        }
        _say(
            'assistant',
            '🔍 Browser Automation spotted ${issues.length} visual issue(s):\n'
            '${issues.map((i) => '• $i').join('\n')}');
        if (round == 1) break;
        _say('assistant', 'Fixing them now…');
        topic.value =
            'Fix these visual issues found in the preview screenshot: ${issues.join('; ')}';
        await modifyProject();
      }
    } catch (e) {
      _say('assistant', 'Browser Automation check failed: $e');
    } finally {
      _verifyRunning = false;
      generating.value = false;
      buildStatus.value = null;
    }
  }

  Future<void> openProject(AgentProject p) async {
    // Switching projects mid-run: stop the current run first. Its
    // flow unwinds against ITS captured project and discards results
    // (stopping serialization), so nothing leaks into this project —
    // neither the prompt, nor the reply, nor file writes.
    final current = project.value;
    if ((generating.value || fixing.value || stopping.value) &&
        current != null &&
        current.id != p.id) {
      cancelWork();
    }
    project.value = p;
    consoleError.value = null;
    lastError.value = null;
    _autoRounds = 0;
    buildSteps.clear();
    pendingChanges.clear();
    reviewingChanges.value = false;
    // Per-project transcript: restore THIS project's saved chat
    // instead of leaking the previous project's conversation.
    await _loadTranscriptFor(p.id);
    await refreshFiles();
    await _serve();
    _touch();
    updateSuggestions();
  }

  /// Update smart suggestions based on the project state.
  void updateSuggestions() {
    final p = project.value;
    if (p == null) {
      suggestions.assignAll(suggestionChipsFor(
        topic: topic.value,
        projectName: '',
        framework: '',
        fileCount: 0,
        filePaths: const [],
        hasError: false,
        lastUserText: '',
        hasProject: false,
      ));
      return;
    }

    var lastUser = '';
    for (final m in transcript.reversed) {
      if (m['role'] == 'user') {
        lastUser = (m['text'] ?? '').toString();
        break;
      }
    }

    suggestions.assignAll(suggestionChipsFor(
      topic: topic.value,
      projectName: p.name,
      framework: p.framework,
      fileCount: files.length,
      filePaths: files.toList(),
      hasError: (consoleError.value?.isNotEmpty ?? false) ||
          previewIssues.any((i) => i.blocksPreview),
      lastUserText: lastUser,
    ));
  }
}

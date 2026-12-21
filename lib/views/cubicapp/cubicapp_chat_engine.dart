part of '../cubicapp_builder_view.dart';

extension _CubicAppChatEngine on _CubicAppBuilderViewState {
  void _stopGeneration() {
    _cancelRequested = true;
    _paused.value = false;
  }

  /// Holds the stream at the next chunk while paused (cloud path;
  /// on-device generation cannot be paused mid-token).
  Future<void> _waitIfPaused() async {
    while (_paused.value && !_cancelRequested) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
  }

  /// Live web grounding before generation (best-effort): search
  /// snippets + top page, appended to the system prompt. Returns
  /// '' when offline/empty or for build-fix prompts (error dumps
  /// don't benefit from research and would only slow the fix).
  Future<String> _collectResearch(String prompt) async {
    if (prompt.startsWith('The last Gradle build failed')) return '';
    try {
      final result = await WebSearchService.search(prompt, maxResults: 5);
      if (!result.ok) return '';
      final buf = StringBuffer('\n\n${result.buildContextBlock()}');
      final page = await WebFetchService.fetchAsText(result.hits.first.url)
          .timeout(const Duration(seconds: 10), onTimeout: () => null);
      if (page != null && page.trim().isNotEmpty) {
        final clipped = page.length > 3000 ? page.substring(0, 3000) : page;
        buf.writeln('\nTop source ${result.hits.first.url}:\n$clipped');
      }
      if (mounted) {
        _chatMsgs.add(_ChatMsg(
            role: 'assistant',
            text:
                'Researched live sources: ${result.hits.take(2).map((h) => h.title).join(' · ')}'));
      }
      return buf.toString();
    } catch (_) {
      return '';
    }
  }

  /// Send entry point: queues while a generation is running
  /// (drained in order afterwards), mirroring CubicWeb Builder.
  Future<void> _generate() async {
    final prompt = _promptCtrl.text.trim();
    if (prompt.isEmpty) return;
    if (_generating.value) {
      _queue.add(prompt);
      _promptCtrl.clear();
      return;
    }
    await _generateNow(prompt);
    while (mounted && _queue.isNotEmpty) {
      final next = _queue.removeAt(0);
      _promptCtrl.text = next;
      await _generateNow(next);
    }
  }

  Future<bool> _generateNow(String prompt) async {

    // No project yet → start from the blank/AI starter, then keep going.
    if (_project.value == null) {
      await _createFromTemplate(
        cubicAppTemplates().firstWhere((t) => t.id == 'ai_generate'),
        announce: false,
      );
    }
    final template = _selectedTemplate.value;
    final project = _project.value;
    if (template == null || project == null) return false;

    // Preflight BEFORE clearing the field, so a missing key never eats the
    // prompt the user just typed.
    final problem = _modelProblem();
    if (problem != null) {
      _lastError.value = problem;
      AppSnackbar.showTop('Model needed', problem, type: 'error');
      if (!mounted) return false;
      showModelSwitcherSheet(context);
      return false;
    }

    _lastPrompt = prompt;
    _promptCtrl.clear();
    _lastError.value = null;

    String userMsgText = prompt;
    if (_attachedFiles.isNotEmpty) {
      userMsgText += '\n\n📁 **Attached Files:** ${_attachedFiles.join(', ')}';
      _attachedFiles.clear();
    }

    _chatMsgs.add(_ChatMsg(role: 'user', text: userMsgText));
    _generating.value = true;
    _cancelRequested = false;
    _paused.value = false;
    _streamChars.value = 0;
    _streamingText.value = '';
    _genStartTime = DateTime.now();
    _tab.value = 'chat';

    try {
      final research = await _collectResearch(prompt);
      final sysBase = project.mainActivityPath == null
          ? _buildSystemPrompt(template, prompt)
          : _buildModifyPrompt(project, prompt);
      final sys = '$sysBase$research';
      final settings = Get.find<SettingsController>();
      final buf = StringBuffer();

      if (settings.inferenceMode.value == 'cloud') {
        final cloud = Get.find<CloudService>();
        await for (final chunk in cloud.streamMessage([
          {'role': 'system', 'content': sys},
          {'role': 'user', 'content': prompt},
        ],
            temperature: settings.temperature.value,
            maxTokens: settings.autoTuneParams.value
                ? null
                : settings.maxTokens.value,
            // Chat-driven edits are not an agent loop: never offer tools.
            includeTools: false)) {
          if (_cancelRequested) break;
          await _waitIfPaused();
          if (_cancelRequested) break;
          buf.write(chunk);
          _streamChars.value = buf.length;
          _streamingText.value = buf.toString();
        }
      } else {
        final inference = Get.find<InferenceService>();
        await inference.generate(
          prompt: prompt,
          systemPrompt: sys,
          source: 'cubicapp',
          onToken: (t) {
            if (_cancelRequested) return;
            buf.write(t);
            _streamChars.value = buf.length;
            _streamingText.value = buf.toString();
          },
        );
      }

      if (_cancelRequested) {
        _chatMsgs.add(_ChatMsg(
            role: 'assistant',
            text: 'Generation stopped — your project was left unchanged.'));
        return false;
      }

      final raw = buf.toString().trim();
      if (raw.isEmpty) {
        throw Exception(
            'The model returned nothing. Try again or pick another model.');
      }

      final aiFiles = parseAiGeneratedFiles(raw);
      if (aiFiles.isEmpty) {
        throw Exception(
            'No usable files found in the AI reply, so nothing was changed. '
            'Retry, or use a model that follows JSON output better.');
      }
      // Toolchain files stay canonical — the on-device build pins them.
      aiFiles.removeWhere((path, _) =>
          path == 'settings.gradle.kts' || path == 'local.properties');

      _previousFilesBackup = Map<String, String>.from(project.files);
      final allFiles = <String, String>{...project.files, ...aiFiles};
      _generatedFiles.assignAll(allFiles);
      project.files = Map<String, String>.from(allFiles);

      // "AI Generate" projects get a real name once we know the idea.
      if (project.templateId == 'ai_generate' &&
          project.name == 'Untitled App') {
        _renameProject(cubicAppNameFromPrompt(prompt));
      }
      await _persist();
      unawaited(_loadRecent());

      final changed = aiFiles.keys.toList()..sort();
      final summary = StringBuffer(
          'Updated ${changed.length} file(s) — ${allFiles.length} total.\n\n');
      for (final f in changed) {
        summary.writeln('  $f');
      }
      summary.write('\nTap the hammer icon to build the APK on this device.');
      _chatMsgs.add(_ChatMsg(
        role: 'assistant',
        text: summary.toString(),
        updatedFiles: changed,
      ));
      _tab.value = 'preview';
      if (_pendingBuildRetry) {
        _pendingBuildRetry = false;
        await _buildOnDevice(manual: false);
      }
      return true;
    } catch (e) {
      final message = _friendlyError(e);
      _lastError.value = message;
      _chatMsgs.add(_ChatMsg(role: 'assistant', text: 'Error: $message'));
      AppSnackbar.showTop('Generation failed', message, type: 'error');
      return false;
    } finally {
      _generating.value = false;
      _streamChars.value = 0;
      _streamingText.value = '';
      _scrollChat();
    }
  }

  String _friendlyError(Object error) {
    final raw = error.toString().replaceFirst('Exception: ', '');
    final lower = raw.toLowerCase();
    if (lower.contains('429') || lower.contains('rate limit')) {
      return 'Rate limited — wait a moment and try again.';
    }
    if (lower.contains('timeout') || lower.contains('timed out')) {
      return 'The model stopped responding — check your connection and retry.';
    }
    if (lower.contains('401') ||
        lower.contains('403') ||
        lower.contains('unauthorized')) {
      return 'API key issue — check your provider settings.';
    }
    if (lower.contains('socket') || lower.contains('network')) {
      return 'Network error — check your internet connection.';
    }
    return raw.length > 220 ? '${raw.substring(0, 220)}…' : raw;
  }

  /// Updates the display name plus the user-visible label in the manifest.
  String _buildModifyPrompt(CubicAppProject project, String userPrompt) {
    final buffer = StringBuffer()
      ..writeln('You are CubicApp Builder, an Android (Kotlin) app editor.')
      ..writeln('App name: ${project.name}')
      ..writeln('applicationId / Kotlin package: ${project.appId}')
      ..writeln('The project builds with Gradle on-device (API 34, AndroidX, '
          'Material 3, Jetpack Compose and RecyclerView available).')
      ..writeln('\nCURRENT PROJECT FILES:');
    final paths = project.files.keys.toList()..sort();
    var budget = 42000;
    for (final path in paths) {
      if (budget <= 0) break;
      // Skip CI/metadata; the model only needs sources and resources.
      if (path.startsWith('.github/') ||
          path == 'README.md' ||
          path == '.gitignore' ||
          path.endsWith('proguard-rules.pro')) {
        continue;
      }
      final content = project.files[path] ?? '';
      final clipped = content.length > 14000
          ? '${content.substring(0, 14000)}\n// …truncated…'
          : content;
      buffer.writeln('\n=== $path ===\n$clipped');
      budget -= clipped.length;
    }
    buffer
      ..writeln('\nUSER REQUEST: $userPrompt')
      ..writeln('\nRULES:')
      ..writeln('1. Reply with ONLY {"files":[{"path":"…","content":"…"}]}.')
      ..writeln('2. Include the COMPLETE content of every file you add or '
          'change; unchanged files are kept automatically.')
      ..writeln('3. Keep the Kotlin package ${project.appId} and the existing '
          'file paths. New Kotlin files go under '
          'app/src/main/java/${project.appId.replaceAll('.', '/')}/.')
      ..writeln('4. Every R.layout / R.id you reference must exist in a layout '
          'XML you also return. Code must compile with Kotlin 1.9 / API 34.')
      ..writeln('5. Do not return build.gradle.kts or settings.gradle.kts.');
    return buffer.toString();
  }

  String _buildSystemPrompt(CubicAppTemplate template, String userPrompt) {
    final appId = _project.value?.appId ?? 'com.cubicapp.generated';
    final pkgPath = appId.replaceAll('.', '/');
    return '''You are CubicApp Builder, an Android project generator.

TEMPLATE: ${template.name}
${template.systemPrompt}

USER REQUEST: $userPrompt

RULES:
1. Generate ALL project files in JSON format:
{"files":[{"path":"relative/path","content":"file content"}]}

2. Include complete, buildable Kotlin/Android code with package $appId.
3. Files MUST include at least:
   - app/src/main/java/$pkgPath/MainActivity.kt
   - app/src/main/res/layout/activity_main.xml (if needed)
4. Use Material Design 3 components (Compose, RecyclerView and AndroidX are available).
5. Every R.layout / R.id you reference must exist in a layout XML you also return.
6. Do NOT include build system files (build.gradle, etc.) — those are provided.

Output ONLY the JSON block. No explanation needed.''';
  }

  void _scrollChat() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_chatScroll.hasClients) {
        _chatScroll.animateTo(_chatScroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut);
      }
    });
  }

  // ─── Export as ZIP ──────────────────────────────────────────────────

}

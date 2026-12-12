part of '../cubicapp_builder_view.dart';

extension _CubicAppChat on _CubicAppBuilderViewState {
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

  /// Prominent, dismissible generation error (mirrors CubicWeb Builder) so a
  /// failed build request is never just another chat bubble.
  Widget _errorBanner(BuildContext context, bool isDark) {
    return Obx(() {
      final error = _lastError.value;
      final buildError = _lastBuildError.value;
      if ((error == null || error.isEmpty) && buildError == null) {
        return const SizedBox.shrink();
      }
      return Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.red.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.red.withValues(alpha: 0.35)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.error_outline_rounded,
                size: 18, color: Colors.redAccent),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                  error ??
                      'Build failed — ask AI to fix it, or check the Console log.',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 12, height: 1.4)),
            ),
            if (buildError != null && !_generating.value)
              TextButton(
                onPressed: _fixBuildWithAi,
                child: const Text('Ask AI to fix'),
              ),
            if (_lastPrompt.isNotEmpty && !_generating.value)
              TextButton(
                onPressed: () {
                  _promptCtrl.text = _lastPrompt;
                  _generate();
                },
                child: const Text('Retry'),
              ),
            IconButton(
              icon: const Icon(Icons.close_rounded, size: 16),
              onPressed: () {
                _lastError.value = null;
                _lastBuildError.value = null;
              },
            ),
          ],
        ),
      );
    });
  }

  // ─── Console pane (Gradle output + APK actions) ───────────────────────
  void _applySuggestion(String suggestion) {
    final cleanText = suggestion.replaceAll(RegExp(r'^[^\w\s]+\s*'), '');
    _promptCtrl.text = cleanText;
    _generate();
  }

  Future<void> _pickAttachment() async {
    try {
      final result = await FilePicker.pickFiles(allowMultiple: true);
      if (result != null && result.files.isNotEmpty) {
        for (final f in result.files) {
          if (f.name.isNotEmpty && !_attachedFiles.contains(f.name)) {
            _attachedFiles.add(f.name);
          }
        }
        AppSnackbar.showTop(
            'Attached', '${result.files.length} file(s) attached',
            type: 'info');
      }
    } catch (e) {
      AppSnackbar.showTop('Attachment failed', e.toString(), type: 'error');
    }
  }

  Widget _chatPane(BuildContext context, bool isDark) {
    return Obx(() {
      if (_chatMsgs.isEmpty) {
        return _emptyChatPane(context, isDark);
      }
      final streaming = _streamingText.value;
      final showStream = _generating.value && streaming.isNotEmpty;
      return ListView.builder(
        controller: _chatScroll,
        padding: const EdgeInsets.all(16),
        itemCount: _chatMsgs.length + (showStream ? 1 : 0) + (_generating.value && !showStream ? 1 : 0),
        itemBuilder: (context, i) {
          if (i == _chatMsgs.length) {
            if (showStream) {
              return _chatBubble(context, isDark, _ChatMsg(role: 'assistant', text: streaming));
            }
            return _typingIndicator(isDark);
          }
          if (i == _chatMsgs.length + 1 && showStream) {
            return _typingIndicator(isDark);
          }
          final msg = _chatMsgs[i];
          return _chatBubble(context, isDark, msg);
        },
      );
    });
  }

  Widget _emptyChatPane(BuildContext context, bool isDark) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(height: 24),
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: Dt.accent.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: const Icon(LucideIcons.sparkles, size: 26, color: Dt.accent),
          ),
          const SizedBox(height: 16),
          Text(
            'CubicApp AI Builder',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: isDark ? AppColors.textPrimary : Colors.black87,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Describe changes and AI will update the Android project files.\nYour current files are kept unless replaced.',
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 13,
              height: 1.5,
              color: Theme.of(context).hintColor,
            ),
          ),
          const SizedBox(height: 28),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Quick Prompts:',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).hintColor,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _suggestions.map((s) {
              return InkWell(
                onTap: () => _applySuggestion(s),
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.05)
                        : Colors.grey.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.1)
                          : Dt.hairline,
                    ),
                  ),
                  child: Text(
                    s,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: isDark ? AppColors.textPrimary : Colors.black87,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _chatBubble(BuildContext context, bool isDark, _ChatMsg msg) {
    final isUser = msg.role == 'user';
    final timeStr =
        '${msg.timestamp.hour.toString().padLeft(2, '0')}:${msg.timestamp.minute.toString().padLeft(2, '0')}';

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment:
            isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        children: [
          if (!isUser) ...[
            Container(
              width: 32,
              height: 32,
              margin: const EdgeInsets.only(right: 8, top: 2),
              decoration: BoxDecoration(
                color: isDark
                    ? Dt.accent.withValues(alpha: 0.2)
                    : Dt.accent.withValues(alpha: 0.1),
                shape: BoxShape.circle,
                border: Border.all(
                  color: Dt.accent.withValues(alpha: 0.3),
                ),
              ),
              child: const Icon(LucideIcons.sparkles, size: 16, color: Dt.accent),
            ),
          ],
          Flexible(
            child: Container(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.82,
              ),
              decoration: BoxDecoration(
                color: isUser
                    ? Dt.accent
                    : (isDark ? AppColors.surface : Colors.white),
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(16),
                  topRight: const Radius.circular(16),
                  bottomLeft: Radius.circular(isUser ? 16 : 4),
                  bottomRight: Radius.circular(isUser ? 4 : 16),
                ),
                border: isUser
                    ? null
                    : Border.all(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.08)
                            : Dt.hairline),
                boxShadow: !isUser
                    ? [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        )
                      ]
                    : null,
              ),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Content
                    if (isUser)
                      SelectableText(
                        msg.text,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 13.5,
                          height: 1.5,
                          color: Colors.white,
                        ),
                      )
                    else
                      MarkdownBody(
                        data: msg.text,
                        selectable: true,
                        styleSheet: MarkdownStyleSheet(
                          p: GoogleFonts.plusJakartaSans(
                            fontSize: 13.5,
                            height: 1.5,
                            color: isDark ? AppColors.textPrimary : Colors.black87,
                          ),
                          code: GoogleFonts.firaCode(
                            fontSize: 12,
                            backgroundColor: isDark
                                ? Colors.black26
                                : Colors.black.withValues(alpha: 0.05),
                          ),
                          codeblockDecoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF1E1E2E)
                                : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.1)
                                  : Colors.black.withValues(alpha: 0.08),
                            ),
                          ),
                          codeblockPadding: const EdgeInsets.all(12),
                        ),
                      ),

                    // File Changes Card (if updatedFiles present)
                    if (!isUser &&
                        msg.updatedFiles != null &&
                        msg.updatedFiles!.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _fileChangesCard(context, isDark, msg.updatedFiles!),
                    ],

                    const SizedBox(height: 8),

                    // Bubble footer: Time + Copy + Regenerate/Edit
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          timeStr,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 10,
                            color: isUser
                                ? Colors.white.withValues(alpha: 0.7)
                                : Theme.of(context).hintColor,
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            InkWell(
                              onTap: () {
                                Clipboard.setData(
                                    ClipboardData(text: msg.text));
                                AppSnackbar.showTop('Copied',
                                    'Message copied to clipboard',
                                    type: 'info');
                              },
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 4),
                                child: Icon(
                                  LucideIcons.copy,
                                  size: 13,
                                  color: isUser
                                      ? Colors.white70
                                      : Theme.of(context).hintColor,
                                ),
                              ),
                            ),
                            if (isUser) ...[
                              const SizedBox(width: 6),
                              InkWell(
                                onTap: () {
                                  _promptCtrl.text = msg.text;
                                },
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(
                                      horizontal: 4),
                                  child: Icon(
                                    LucideIcons.edit3,
                                    size: 13,
                                    color: Colors.white70,
                                  ),
                                ),
                              ),
                            ] else if (_lastPrompt.isNotEmpty) ...[
                              const SizedBox(width: 6),
                              InkWell(
                                onTap: () {
                                  _promptCtrl.text = _lastPrompt;
                                  _generate();
                                },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 4),
                                  child: Icon(
                                    LucideIcons.rotateCcw,
                                    size: 13,
                                    color: Theme.of(context).hintColor,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (isUser) ...[
            Container(
              width: 32,
              height: 32,
              margin: const EdgeInsets.only(left: 8, top: 2),
              decoration: const BoxDecoration(
                color: Dt.accent,
                shape: BoxShape.circle,
              ),
              child: const Icon(LucideIcons.user, size: 16, color: Colors.white),
            ),
          ],
        ],
      ),
    );
  }

  Widget _fileChangesCard(
      BuildContext context, bool isDark, List<String> files) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.black.withValues(alpha: 0.3)
            : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : Dt.hairline,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(LucideIcons.checkCircle2, size: 14, color: Colors.greenAccent),
              const SizedBox(width: 6),
              Text(
                'Modified Files (${files.length})',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: isDark ? AppColors.textPrimary : Colors.black87,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...files.take(4).map((f) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    Icon(_iconForFile(f), size: 12, color: Dt.accent),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        f,
                        style: GoogleFonts.firaCode(
                          fontSize: 11,
                          color: isDark ? Colors.white70 : Colors.black87,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    InkWell(
                      onTap: () {
                        _openFile = f;
                        _tab.value = 'files';
                      },
                      child: Text(
                        'View',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Dt.accent,
                        ),
                      ),
                    ),
                  ],
                ),
              )),
          if (files.length > 4)
            Text(
              '+ ${files.length - 4} more files',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11,
                fontStyle: FontStyle.italic,
                color: Theme.of(context).hintColor,
              ),
            ),
          const SizedBox(height: 8),
          Row(
            children: [
              _chatActionButton(context, isDark, LucideIcons.eye, 'Preview', () {
                _tab.value = 'preview';
              }),
              const SizedBox(width: 8),
              _chatActionButton(context, isDark, LucideIcons.folderOpen, 'Files', () {
                _tab.value = 'files';
              }),
              const SizedBox(width: 8),
              _chatActionButton(context, isDark, LucideIcons.hammer, 'Build APK', () {
                _showBuildSheet();
              }),
            ],
          ),
        ],
      ),
    );
  }

  Widget _chatActionButton(
      BuildContext context, bool isDark, IconData icon, String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Dt.accent.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 11, color: Dt.accent),
            const SizedBox(width: 4),
            Text(
              label,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Dt.accent,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _typingIndicator(bool isDark) {

    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 14, left: 40),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isDark ? AppColors.surface : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : Dt.hairline),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
              blurRadius: 6,
              offset: const Offset(0, 2),
            )
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                  strokeWidth: 2, color: Dt.accent.withValues(alpha: 0.8)),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Obx(() {
                final chars = _streamChars.value;
                final secs = _genStartTime != null
                    ? DateTime.now()
                            .difference(_genStartTime!)
                            .inMilliseconds /
                        1000.0
                    : 0.0;
                final spd =
                    secs > 0.5 ? (chars / secs).toStringAsFixed(0) : '0';
                return Text(
                  _paused.value
                      ? 'Paused…'
                      : chars > 0
                          ? 'Writing code… ${(chars / 1000).toStringAsFixed(1)}k chars · $spd c/s · ${secs.toStringAsFixed(0)}s'
                          : 'Thinking…',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      color: Theme.of(context).hintColor,
                      fontWeight: FontWeight.w500),
                );
              }),
            ),
            const SizedBox(width: 12),
            Obx(() => InkWell(
                  onTap: () => _paused.value = !_paused.value,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Dt.accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      children: [
                        Icon(
                            _paused.value
                                ? Icons.play_arrow_rounded
                                : Icons.pause_rounded,
                            size: 12,
                            color: Dt.accent),
                        const SizedBox(width: 4),
                        Text(
                          _paused.value ? 'Resume' : 'Pause',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Dt.accent,
                          ),
                        ),
                      ],
                    ),
                  ),
                )),
            const SizedBox(width: 8),
            InkWell(
              onTap: _stopGeneration,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.redAccent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.stop_rounded, size: 12, color: Colors.redAccent),
                    const SizedBox(width: 4),
                    Text(
                      'Stop',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: Colors.redAccent,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── Input bar ──────────────────────────────────────────────────────

  Widget _inputBar(BuildContext context, bool isDark) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surface : Colors.white,
        border: Border(
          top: BorderSide(
              color: isDark ? Colors.white.withValues(alpha: 0.07) : Dt.hairline),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Suggestion chips row above input box when in Chat tab
            Obx(() {
              if (_tab.value != 'chat' || _chatMsgs.isEmpty) {
                return const SizedBox.shrink();
              }
              return Container(
                height: 32,
                margin: const EdgeInsets.only(bottom: 8),
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _suggestions.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 6),
                  itemBuilder: (context, index) {
                    final s = _suggestions[index];
                    return InkWell(
                      onTap: () => _applySuggestion(s),
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.06)
                              : Colors.grey.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.08)
                                : Dt.hairline,
                          ),
                        ),
                        child: Text(
                          s,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11,
                            color: isDark ? Colors.white70 : Colors.black87,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              );
            }),

            // Queued prompts (sent while generating).
            Obx(() {
              if (_queue.isEmpty) return const SizedBox.shrink();
              return Container(
                margin: const EdgeInsets.only(bottom: 6),
                child: Row(children: [
                  const Icon(Icons.queue_rounded,
                      size: 14, color: Dt.accent),
                  const SizedBox(width: 6),
                  Text('${_queue.length} queued — will run next',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Dt.accent)),
                  const Spacer(),
                  InkWell(
                    onTap: () => _queue.clear(),
                    child: Icon(LucideIcons.x,
                        size: 14, color: Theme.of(context).hintColor),
                  ),
                ]),
              );
            }),

            // Attached files badges
            Obx(() {
              if (_attachedFiles.isEmpty) return const SizedBox.shrink();
              return Container(
                margin: const EdgeInsets.only(bottom: 6),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: _attachedFiles.map((f) {
                    return Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Dt.accent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Dt.accent.withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(LucideIcons.paperclip,
                              size: 11, color: Dt.accent),
                          const SizedBox(width: 4),
                          Text(
                            f,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Dt.accent,
                            ),
                          ),
                          const SizedBox(width: 4),
                          InkWell(
                            onTap: () => _attachedFiles.remove(f),
                            child: const Icon(LucideIcons.x,
                                size: 12, color: Colors.grey),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              );
            }),

            // Composer card — mirrors CubicWeb Builder's ask bar: text on
            // top, then attach + model pill + context chip + CTA below.
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: isDark ? AppColors.surface : Dt.card,
                borderRadius: BorderRadius.circular(Dt.rComposer),
                border: isDark
                    ? Border.all(color: Colors.white.withValues(alpha: 0.08))
                    : null,
                boxShadow: [
                  BoxShadow(
                    color:
                        Colors.black.withValues(alpha: isDark ? 0.2 : 0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 2, 8, 0),
                    child: TextField(
                      controller: _promptCtrl,
                      minLines: 1,
                      maxLines: 6,
                      textInputAction: TextInputAction.newline,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 16,
                        height: 1.35,
                        fontWeight: FontWeight.w500,
                        color:
                            isDark ? AppColors.textPrimary : Dt.textPrimary,
                      ),
                      decoration: InputDecoration(
                        hintText: _project.value == null
                            ? 'Describe what to build…'
                            : 'Ask AI to change anything…',
                        hintStyle: GoogleFonts.plusJakartaSans(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: Dt.textPlaceholder,
                        ),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        filled: false,
                        fillColor: Colors.transparent,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 4, vertical: 10),
                      ),
                      onSubmitted: (_) => _generate(),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      AppCircleButton(
                        icon: LucideIcons.plus,
                        tooltip: 'Add attachment or tools',
                        onTap: () => showAddToChatSheet(
                          context,
                          isDark: isDark,
                          onCamera: () {},
                          onImage: () {},
                          onFile: _pickAttachment,
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Model switcher — same pill as CubicWeb Builder/chat.
                      Flexible(
                        child: Obx(() => AppModelPill(
                              label: _modelLabel(),
                              onTap: () => showModelSwitcherSheet(context),
                            )),
                      ),
                      const SizedBox(width: 6),
                      // Context chip: current starter + file count.
                      Obx(() {
                        final t = _selectedTemplate.value;
                        final label = t == null
                            ? 'Android · Kotlin'
                            : '${t.name} · ${_generatedFiles.length} files';
                        return Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 9, vertical: 7),
                          decoration: BoxDecoration(
                            color: Dt.accent.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                                color: Dt.accent.withValues(alpha: 0.3)),
                          ),
                          child: Text(
                            label,
                            style: GoogleFonts.plusJakartaSans(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: Dt.accent),
                          ),
                        );
                      }),
                      const Spacer(),
                      AppCircleButton(
                        icon: _isListening ? LucideIcons.mic : LucideIcons.micOff,
                        tooltip: _isListening ? 'Listening…' : 'Voice input',
                        iconColor: _isListening ? AppColors.error : null,
                        onTap: _toggleVoice,
                      ),
                      const SizedBox(width: 6),
                      Obx(() {
                        final busy = _generating.value;
                        final hasContent =
                            _promptCtrl.text.trim().isNotEmpty;
                        // Busy + typed text = queue (CubicWeb parity);
                        // busy + empty = Stop.
                        final queueing = busy && hasContent;
                        return Tooltip(
                          message: queueing
                              ? 'Queue — runs after current generation'
                              : busy
                                  ? 'Stop'
                                  : (hasContent
                                      ? 'Generate'
                                      : 'Describe your app first'),
                          child: AppCtaButton(
                            icon: queueing
                                ? Icons.queue_rounded
                                : busy
                                    ? LucideIcons.square
                                    : LucideIcons.arrowUp,
                            onTap: queueing
                                ? _generate
                                : busy
                                    ? _stopGeneration
                                    : (hasContent ? _generate : null),
                          ),
                        );
                      }),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── Helpers ────────────────────────────────────────────────────────

  IconData _iconForTemplate(String name) {
    switch (name) {
      case 'globe':
        return LucideIcons.globe;
      case 'watch':
        return LucideIcons.watch;
      case 'layout':
        return LucideIcons.layoutTemplate;
      case 'smartphone':
        return LucideIcons.smartphone;
      case 'file':
        return LucideIcons.file;
      case 'stickyNote':
        return LucideIcons.stickyNote;
      case 'checkSquare':
        return LucideIcons.checkSquare;
      case 'calculator':
        return LucideIcons.calculator;
      case 'brainCircuit':
        return LucideIcons.brainCircuit;
      case 'sparkles':
        return LucideIcons.sparkles;
      default:
        return LucideIcons.fileCode2;
    }
  }

  IconData _iconForFile(String path) {
    final p = path.toLowerCase();
    if (p.endsWith('.kt')) return LucideIcons.fileCode2;
    if (p.endsWith('.xml')) return LucideIcons.fileCode2;
    if (p.endsWith('.gradle') || p.endsWith('.gradle.kts')) {
      return LucideIcons.settings;
    }
    if (p.endsWith('.json')) return LucideIcons.braces;
    if (p.endsWith('.md')) return LucideIcons.fileText;
    if (p.endsWith('.yml') || p.endsWith('.yaml')) return LucideIcons.fileCode2;
    if (p.endsWith('.gitignore')) return LucideIcons.gitBranch;
    return LucideIcons.file;
  }
}

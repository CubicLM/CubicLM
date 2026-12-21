part of '../cubicapp_builder_view.dart';

extension _CubicAppChatWidgets on _CubicAppBuilderViewState {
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

}

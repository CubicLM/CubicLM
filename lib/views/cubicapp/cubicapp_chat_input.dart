part of '../cubicapp_builder_view.dart';

extension _CubicAppChatInput on _CubicAppBuilderViewState {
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

part of 'agent_workspace_view.dart';

extension _AgentWorkspaceComposer on _AgentWorkspaceViewState {
  Widget _composer(BuildContext context, bool isDark) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF16161E) : const Color(0xFFF7F7FA),
        border: Border(
          top: BorderSide(color: isDark ? Colors.white10 : Dt.hairline),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _mentionSuggestions(context, isDark),
          // Attachment preview (chat-composer parity).
          Obx(() {
            final name = controller.selectedFileName.value;
            if (name == null) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AttachmentPreview(
                fileName: name,
                fileType: controller.selectedFileType.value,
                fileSize: controller.selectedFileSize.value > 0
                    ? controller.selectedFileSize.value
                    : null,
                imagePath: controller.selectedImagePath.value,
                imageBase64: controller.selectedImageBase64.value,
                onRemove: () {
                  controller.clearImage();
                  controller.clearFile();
                },
              ),
            );
          }),
          // STT listening indicator (chat-composer parity).
          Obx(() {
            if (!controller.isListening.value) {
              return const SizedBox.shrink();
            }
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.error.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                      color: AppColors.error.withValues(alpha: 0.3)),
                ),
                child: Text('Listening… speak now',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        color: AppColors.error,
                        fontWeight: FontWeight.w700)),
              ),
            );
          }),
          // Quick Slash Commands Bar
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                _quickChip(context, '/plan', isDark, onTap: () {
                  controller.planMode.value = !controller.planMode.value;
                }, active: controller.planMode.value),
                const SizedBox(width: 6),
                _quickChip(context, '/undo', isDark, onTap: () => _submitCommand('/undo')),
                const SizedBox(width: 6),
                _quickChip(context, '/test', isDark, onTap: () => _submitCommand('/test')),
                const SizedBox(width: 6),
                _quickChip(context, '/lint', isDark, onTap: () => _submitCommand('/lint')),
                const SizedBox(width: 6),
                _quickChip(context, '/help', isDark, onTap: () => _submitCommand('/help')),
              ],
            ),
          ),
          const SizedBox(height: 2),
          // Composer Card matching Main Chat Page input_bar.dart EXACTLY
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
                  color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                )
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
                    focusNode: _promptFocus,
                    minLines: 1,
                    maxLines: 6,
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 16,
                        height: 1.35,
                        color: isDark ? AppColors.textPrimary : Dt.textPrimary,
                        fontWeight: FontWeight.w500),
                    onSubmitted: (_) => _submitPrompt(),
                    decoration: InputDecoration(
                      hintText:
                          'Describe a task — e.g. "add a settings screen". @ files, '
                          '/ commands, ! shell…',
                      hintStyle: GoogleFonts.plusJakartaSans(
                          fontSize: 16,
                          color: Dt.textPlaceholder,
                          fontWeight: FontWeight.w500),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 4, vertical: 10),
                      isDense: true,
                      fillColor: Colors.transparent,
                    ),
                  ),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    AppCircleButton(
                      icon: LucideIcons.plus,
                      tooltip: 'Add to prompt',
                      onTap: () {
                        if (!controller.running.value) {
                          showAddToChatSheet(
                            context,
                            isDark: isDark,
                            onCamera: controller.takePhoto,
                            onImage: controller.pickImage,
                            onFile: controller.pickFile,
                          );
                        }
                      },
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Obx(() {
                        controller.running.value;
                        return AppModelPill(
                          label: _agentModelLabel(),
                          onTap: () {
                            if (!controller.running.value) {
                              showModelSwitcherSheet(context);
                            }
                          },
                        );
                      }),
                    ),
                    const SizedBox(width: 4),
                    Obx(() => _modeChip(
                          context,
                          icon: LucideIcons.listOrdered,
                          label: controller.planMode.value ? 'Plan' : 'Build',
                          active: controller.planMode.value,
                          onTap: controller.running.value
                              ? null
                              : () => controller.planMode.value =
                                  !controller.planMode.value,
                        )),
                    const Spacer(),
                    Obx(() {
                      final micAvailable = controller.sttAvailable.value ||
                          controller.isListening.value;
                      final loading = controller.running.value;
                      return Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          if (micAvailable && !loading) ...[
                            AppCircleButton(
                              icon: LucideIcons.mic,
                              tooltip: 'Voice input',
                              iconColor: controller.isListening.value
                                  ? AppColors.error
                                  : null,
                              onTap: () => controller.toggleListening(),
                            ),
                            const SizedBox(width: 8),
                          ],
                          AppCtaButton(
                            icon: loading
                                ? LucideIcons.square
                                : LucideIcons.arrowUp,
                            onTap: () {
                              if (loading) {
                                controller.cancel();
                              } else {
                                _submitPrompt();
                              }
                            },
                          ),
                        ],
                      );
                    }),
                  ],
                ),
              ],
            ),
          ),
          Obx(() => controller.error.value == null
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    controller.error.value!,
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 11.5, color: AppColors.error),
                  ),
                )),
        ],
      ),
    );
  }

  /// One entry point for every composer submission: plain prompts go to
  /// the agent, `!cmd` goes to the live project terminal, `/cmd` runs a
  /// workspace command (Claude-Code / OpenCode parity).
  Future<void> _submitPrompt() async {
    final text = _promptCtrl.text.trim();
    if (text.isEmpty || controller.running.value) return;

    if (text.startsWith('!')) {
      final cmd = text.substring(1).trim();
      _promptCtrl.clear();
      controller.prompt.value = '';
      if (cmd.isEmpty) return;
      controller.events.add(AgentEvent.user(text));
      _runInTerminal(cmd);
      return;
    }

    if (text.startsWith('/')) {
      final lower = text.toLowerCase();
      if (lower.startsWith('/model')) {
        _promptCtrl.clear();
        controller.prompt.value = '';
        showModelSwitcherSheet(context);
        return;
      }
      if (lower.startsWith('/terminal ')) {
        final cmd = text.substring('/terminal '.length).trim();
        _promptCtrl.clear();
        controller.prompt.value = '';
        if (cmd.isNotEmpty) {
          controller.events.add(AgentEvent.user(text));
          _runInTerminal(cmd);
        }
        return;
      }
      final handled = await controller.handleSlashCommand(text);
      if (handled) {
        _promptCtrl.clear();
        controller.prompt.value = '';
        _scrollToBottom();
      }
      return;
    }

    controller.prompt.value = text;
    await controller.run();
  }

  Future<void> _submitCommand(String cmd) async {
    _promptCtrl.text = cmd;
    await _submitPrompt();
  }

  Widget _quickChip(
    BuildContext context,
    String label,
    bool isDark, {
    required VoidCallback onTap,
    bool active = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: active
              ? Dt.accent.withValues(alpha: 0.18)
              : (isDark ? Colors.white.withValues(alpha: 0.06) : Colors.black.withValues(alpha: 0.05)),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: active
                ? Dt.accent
                : (isDark ? Colors.white12 : Colors.grey.withValues(alpha: 0.2)),
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.firaCode(
            fontSize: 11,
            fontWeight: active ? FontWeight.bold : FontWeight.w500,
            color: active ? Dt.accent : (isDark ? Colors.white70 : Colors.black87),
          ),
        ),
      ),
    );
  }

  /// Label for the workspace model pill (same shape as the chat
  /// composer's label, without the chat-pin logic).
  String _agentModelLabel() {
    String mode = 'cloud';
    try {
      if (Get.isRegistered<SettingsController>()) {
        mode = Get.find<SettingsController>().inferenceMode.value;
      }
    } catch (_) {}
    if (mode == 'cloud') {
      String m = '';
      try {
        final s = Get.find<SettingsController>();
        m = s.selectedCloudModelName;
      } catch (_) {}
      if (m.isEmpty) return 'Cloud';
      final short = m.contains('/') ? m.split('/').last : m;
      return short.length > 18 ? '${short.substring(0, 18)}…' : short;
    }
    String name = '';
    try {
      final inf = Get.find<InferenceService>();
      name = inf.isModelLoaded.value ? inf.loadedModelName.value : '';
    } catch (_) {}
    if (name.isEmpty) return 'Local';
    final stripped = name.replaceAll(
        RegExp(r'\.(gguf|litertlm|safetensors)$', caseSensitive: false), '');
    return stripped.length > 14 ? '${stripped.substring(0, 14)}…' : stripped;
  }

  Widget _modeChip(BuildContext context,
      {required IconData icon,
      required String label,
      required bool active,
      VoidCallback? onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: active
              ? Dt.accent.withValues(alpha: 0.14)
              : Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active ? Dt.accent : Dt.hairline,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon,
                size: 13,
                color: active ? Dt.accent : Theme.of(context).hintColor),
            const SizedBox(width: 5),
            Text(label,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: active
                        ? Dt.accent
                        : Theme.of(context).hintColor)),
          ],
        ),
      ),
    );
  }

  // ── @-mentions ───────────────────────────────────────────────────

  /// Suggestions shown while the token after the last `@` matches files.
  String? _mentionTokenFrom(String text) {
    final at = text.lastIndexOf('@');
    if (at < 0) return null;
    final token = text.substring(at + 1);
    if (token.contains(' ') || token.contains('\n')) return null;
    if (at > 0 && text[at - 1] != ' ' && text[at - 1] != '\n') return null;
    return token.toLowerCase();
  }

  Widget _mentionSuggestions(BuildContext context, bool isDark) {
    // TextEditingController is not reactive — listen to the editing value
    // so suggestions track typing; Obx handles the files list.
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: _promptCtrl,
      builder: (context, value, _) => Obx(() {
        // Read the observable unconditionally first: when there is no
        // `@` token yet the guard below would short-circuit before
        // touching any Rx, and GetX then throws its improper-use error.
        final hasFiles = controller.files.isNotEmpty;
        final token = _mentionTokenFrom(value.text);
        if (token == null || !hasFiles) {
          return const SizedBox.shrink();
        }
        final matches = controller.files
            .where((f) => f.toLowerCase().contains(token))
            .take(6)
            .toList();
        if (matches.isEmpty) return const SizedBox.shrink();
      return Container(
        margin: const EdgeInsets.only(bottom: 6),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.1)
                : Colors.grey.withValues(alpha: 0.3),
          ),
        ),
        child: Column(
          children: [
            for (final f in matches)
              InkWell(
                onTap: () {
                  final text = _promptCtrl.text;
                  final at = text.lastIndexOf('@');
                  final mention = AgentRunnerController.sanitizeForMention(f);
                  _promptCtrl.text =
                      '${text.substring(0, at)}@$mention ';
                  _promptFocus.requestFocus();
                },
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  child: Row(
                    children: [
                      Icon(_fileIconFor(f),
                          size: 13, color: Theme.of(context).hintColor),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          f,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.firaCode(fontSize: 11),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      );
      }),
    );
  }

  // ── Chat switcher ────────────────────────────────────────────────

}

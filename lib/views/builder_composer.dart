/// CubicWeb Builder — Composer (smart suggestion chips + ask bar
/// with send/queue/stop, voice, attach, mentions hook).
part of 'agent_ide_view.dart';

extension _AgentIdeComposer on _AgentIdeViewState {
  Widget _smartSuggestions(BuildContext context, bool isDark) {
    return Obx(() {
      if (c.suggestions.isEmpty) return const SizedBox.shrink();
      
      return Container(
        height: 36,
        margin: const EdgeInsets.only(bottom: 4),
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: c.suggestions.length,
          itemBuilder: (context, i) {
            final s = c.suggestions[i];
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ActionChip(
                // Explicit label color: the inherited chip label color
                // rendered near-invisible on the light background.
                label: Text(s,
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: isDark
                            ? Colors.white
                            : const Color(0xFF1F2430))),
                backgroundColor: isDark
                    ? Colors.white.withValues(alpha: 0.09)
                    : Colors.white.withValues(alpha: 0.85),
                elevation: 0,
                side: BorderSide(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.22)
                        : Colors.black.withValues(alpha: 0.18)),
                onPressed: (c.generating.value || c.fixing.value)
                    ? null
                    : () {
                        // Functional chips: tap = send as the prompt.
                        _askCtrl.text = s;
                        _sendFromAskBar();
                      },
              ),
            );
          },
        ),
      );
    });
  }

  Widget _askBar(BuildContext context, bool isDark) {
    final isDesktop = !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.windows ||
            defaultTargetPlatform == TargetPlatform.macOS ||
            defaultTargetPlatform == TargetPlatform.linux);
    return SafeArea(
      top: false,
      child: DropTarget(
        onDragDone: (details) async {
          if (details.files.isEmpty) return;
          final f = details.files.first;
          final lower = f.name.toLowerCase();
          if (lower.endsWith('.png') ||
              lower.endsWith('.jpg') ||
              lower.endsWith('.jpeg') ||
              lower.endsWith('.webp') ||
              lower.endsWith('.gif')) {
            try {
              final bytes = await f.readAsBytes();
              if (bytes.isNotEmpty) {
                c.attachedImage.value = base64Encode(bytes);
                AppSnackbar.showTop('Image attached', f.name, logHistory: false);
              }
            } catch (_) {}
          } else {
            AppSnackbar.showTop(
                'Unsupported drop', 'Drop a PNG/JPG/WEBP screenshot to attach.',
                type: 'error', logHistory: false);
          }
        },
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          color: Colors.transparent,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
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
                      child: CompositedTransformTarget(
                        link: _askLayer,
                        child: Focus(
                          onKeyEvent: (_, event) {
                            if (event is! KeyDownEvent &&
                                event is! KeyRepeatEvent) {
                              return KeyEventResult.ignored;
                            }
                            if (_mentionOverlay != null) {
                              if (event.logicalKey ==
                                  LogicalKeyboardKey.escape) {
                                _hideMentionOverlay();
                                return KeyEventResult.handled;
                              }
                              if (event.logicalKey ==
                                  LogicalKeyboardKey.arrowDown) {
                                _moveMentionHighlight(1);
                                return KeyEventResult.handled;
                              }
                              if (event.logicalKey ==
                                  LogicalKeyboardKey.arrowUp) {
                                _moveMentionHighlight(-1);
                                return KeyEventResult.handled;
                              }
                              if (event.logicalKey == LogicalKeyboardKey.tab ||
                                  (event.logicalKey ==
                                          LogicalKeyboardKey.enter &&
                                      !HardwareKeyboard.instance
                                          .isShiftPressed)) {
                                if (_confirmMentionHighlight()) {
                                  return KeyEventResult.handled;
                                }
                              }
                            }
                            if (event is KeyDownEvent &&
                                isDesktop &&
                                event.logicalKey == LogicalKeyboardKey.enter &&
                                !HardwareKeyboard.instance.isShiftPressed &&
                                !HardwareKeyboard.instance.isControlPressed &&
                                !HardwareKeyboard.instance.isMetaPressed) {
                              final hasContent =
                                  _askCtrl.text.trim().isNotEmpty ||
                                      c.attachedImage.value != null;
                              if (hasContent && _mentionOverlay == null) {
                                _sendFromAskBar();
                                return KeyEventResult.handled;
                              }
                            }
                            return KeyEventResult.ignored;
                          },
                          child: Obx(() {
                            final hasProj = c.project.value != null;
                            return TextField(
                              controller: _askCtrl,
                              focusNode: _askFocus,
                              minLines: 1,
                              maxLines: 6,
                              style: GoogleFonts.plusJakartaSans(
                                  fontSize: 16,
                                  height: 1.35,
                                  color: isDark
                                      ? AppColors.textPrimary
                                      : Dt.textPrimary,
                                  fontWeight: FontWeight.w500),
                              decoration: InputDecoration(
                                hintText: hasProj
                                    ? 'Ask AI to change anything… (@ files, / commands)'
                                    : 'Describe what to build… (@ files, / commands)',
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
                            );
                          }),
                        ),
                      ),
                    ),
                    Obx(() {
                      final imgB64 = c.attachedImage.value;
                      if (imgB64 == null) return const SizedBox.shrink();
                      Uint8List? bytes;
                      try {
                        bytes = base64Decode(imgB64);
                      } catch (_) {}
                      return GestureDetector(
                        onTap: bytes == null
                            ? null
                            : () => showDialog<void>(
                                  context: context,
                                  builder: (_) => Dialog(
                                    backgroundColor: Colors.transparent,
                                    insetPadding: const EdgeInsets.all(16),
                                    child: InteractiveViewer(
                                      child: Image.memory(bytes!,
                                          fit: BoxFit.contain),
                                    ),
                                  ),
                                ),
                        child: Container(
                          margin: const EdgeInsets.fromLTRB(8, 4, 8, 4),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: Dt.accent.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                                color: Dt.accent.withValues(alpha: 0.3)),
                          ),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: bytes != null
                                  ? Image.memory(
                                      bytes,
                                      width: 30,
                                      height: 30,
                                      fit: BoxFit.cover,
                                      gaplessPlayback: true,
                                    )
                                  : const Icon(LucideIcons.image,
                                      size: 13, color: Dt.accent),
                            ),
                            const SizedBox(width: 6),
                            Text('Screenshot attached · tap to preview',
                                style: GoogleFonts.plusJakartaSans(
                                    fontSize: 11, color: Dt.accent)),
                            const SizedBox(width: 6),
                            GestureDetector(
                              onTap: () => c.clearAttachment(),
                              child: const Icon(LucideIcons.x,
                                  size: 12, color: Dt.accent),
                            ),
                          ]),
                        ),
                      );
                    }),
                    Obx(() => c.pickedElement.value != null
                        ? Container(
                            margin: const EdgeInsets.fromLTRB(8, 4, 8, 4),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: Dt.accent.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                  color: Dt.accent.withValues(alpha: 0.3)),
                            ),
                            child:
                                Row(mainAxisSize: MainAxisSize.min, children: [
                              const Icon(LucideIcons.crosshair,
                                  size: 13, color: Dt.accent),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  _pickedLabel(c.pickedElement.value!),
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.plusJakartaSans(
                                      fontSize: 11, color: Dt.accent),
                                ),
                              ),
                              const SizedBox(width: 6),
                              GestureDetector(
                                onTap: () => c.clearPickedElement(),
                                child: const Icon(LucideIcons.x,
                                    size: 12, color: Dt.accent),
                              ),
                            ]),
                          )
                        : const SizedBox.shrink()),
                    Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          AppCircleButton(
                            icon: _isListening
                                ? LucideIcons.mic
                                : LucideIcons.micOff,
                            tooltip: _isListening
                                ? 'builder_voice_listening'.tr
                                : 'builder_voice_hint'.tr,
                            iconColor: _isListening ? AppColors.error : null,
                            onTap: _toggleVoice,
                          ),
                          const SizedBox(width: 8),
                          Obx(() {
                            final hasProj = c.project.value != null;
                            return AppCircleButton(
                              icon: LucideIcons.plus,
                              tooltip: 'Builder tools',
                              onTap: () => showBuilderToolsSheet(
                                  context, isDark, hasProj,
                                  askCtrl: _askCtrl,
                                  onInserted: () => _askFocus.requestFocus()),
                            );
                          }),
                          const SizedBox(width: 8),
                          ConstrainedBox(
                            constraints: const BoxConstraints(
                                minWidth: 76, maxWidth: 168),
                            child: Obx(() => AppModelPill(
                                  label: builderModelLabel(),
                                  onTap: () => showModelSwitcherSheet(context),
                                )),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Obx(() {
                                final hasProj = c.project.value != null;
                                final busyNow = c.generating.value ||
                                    c.fixing.value ||
                                    c.stopping.value;
                                return Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (!hasProj)
                                        GestureDetector(
                                          onTap: () =>
                                              showFrameworkSheet(context),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 9, vertical: 7),
                                            decoration: BoxDecoration(
                                              color: Dt.accent
                                                  .withValues(alpha: 0.12),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              border: Border.all(
                                                  color: Dt.accent
                                                      .withValues(alpha: 0.3)),
                                            ),
                                            child: Text(
                                              '${frameworkShort(c.framework.value)} · ${c.selectedLibrary.value} · ${c.selectedDesignSystem.value}',
                                              style: GoogleFonts.plusJakartaSans(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: Dt.accent),
                                            ),
                                          ),
                                        ),
                                      if (!hasProj && c.planMode.value)
                                        const SizedBox(width: 6),
                                      if (!hasProj && c.planMode.value)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 7),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFF59E0B)
                                                .withValues(alpha: 0.15),
                                            borderRadius:
                                                BorderRadius.circular(8),
                                            border: Border.all(
                                                color: const Color(0xFFF59E0B)
                                                    .withValues(alpha: 0.4)),
                                          ),
                                          child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const Icon(LucideIcons.map,
                                                    size: 12,
                                                    color: Color(0xFFF59E0B)),
                                                const SizedBox(width: 4),
                                                Text(
                                                  'Plan',
                                                  style: GoogleFonts
                                                      .plusJakartaSans(
                                                          fontSize: 11,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                          color: const Color(
                                                              0xFFF59E0B)),
                                                ),
                                              ]),
                                        ),
                                      if (!hasProj) const SizedBox(width: 6),
                                      AppCircleButton(
                                        icon: LucideIcons.brain,
                                        tooltip: 'Extended thinking',
                                        iconColor: c.extendedThinking.value
                                            ? const Color(0xFF8B5CF6)
                                            : null,
                                        onTap: () => c.extendedThinking.value =
                                            !c.extendedThinking.value,
                                      ),
                                      const SizedBox(width: 6),
                                      AppCircleButton(
                                        icon: LucideIcons.globe,
                                        tooltip: 'Web search',
                                        iconColor: c.webSearch.value
                                            ? const Color(0xFF10B981)
                                            : null,
                                        onTap: () => c.webSearch.value =
                                            !c.webSearch.value,
                                      ),
                                      const SizedBox(width: 6),
                                      AppCircleButton(
                                        icon: LucideIcons.bot,
                                        tooltip: c.agentMode.value
                                            ? 'Agent mode on — tools run step by step'
                                            : 'Agent mode — AI uses tools (read/edit/run)',
                                        iconColor: c.agentMode.value
                                            ? Dt.accent
                                            : null,
                                        onTap: () => c.agentMode.value =
                                            !c.agentMode.value,
                                      ),
                                      const SizedBox(width: 6),
                                      if (c.generating.value ||
                                          c.fixing.value ||
                                          c.paused.value) ...[
                                        AppCircleButton(
                                          icon: c.paused.value
                                              ? LucideIcons.play
                                              : LucideIcons.pause,
                                          tooltip: c.paused.value
                                              ? 'Resume'
                                              : 'Pause',
                                          iconColor: c.paused.value
                                              ? Dt.accent
                                              : null,
                                          onTap: c.paused.value
                                              ? c.resumeWork
                                              : c.pauseWork,
                                        ),
                                        const SizedBox(width: 6),
                                      ],
                                      Opacity(
                                        opacity: hasProj ? 1.0 : 0.35,
                                        child: AppCircleButton(
                                          icon: LucideIcons.shieldCheck,
                                          tooltip: hasProj
                                              ? 'Auto-test project'
                                              : 'Auto-test (needs a project)',
                                          onTap: (!hasProj || busyNow)
                                              ? null
                                              : () => c.runAutoTest(),
                                        ),
                                      ),
                                    ]);
                              }),
                            ),
                          ),
                          ValueListenableBuilder<TextEditingValue>(
                            valueListenable: _askCtrl,
                            builder: (_, value, __) => Obx(() {
                              final hasProj = c.project.value != null;
                              final busyNow = c.generating.value ||
                                  c.fixing.value ||
                                  c.stopping.value;
                              final hasContent = value.text.trim().isNotEmpty ||
                                  c.attachedImage.value != null;
                              return Tooltip(
                                message: busyNow
                                    ? (hasContent ? 'Queue message' : 'Stop')
                                    : (hasProj
                                        ? 'Apply change'
                                        : 'Build project'),
                                child: AppCtaButton(
                                  icon: busyNow && !hasContent
                                      ? LucideIcons.square
                                      : LucideIcons.arrowUp,
                                  onTap: busyNow
                                      ? (hasContent
                                          ? _sendFromAskBar
                                          : c.cancelWork)
                                      : (hasContent ? _sendFromAskBar : null),
                                ),
                              );
                            }),
                          ),
                        ]),
                  ]),
            ),
          ]),
        ),
      ),
    );
  }

}

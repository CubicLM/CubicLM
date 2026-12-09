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
    final hasProject = c.project.value != null;
    final busy =
        c.generating.value || c.fixing.value || c.stopping.value;
    final hasContent =
        _askCtrl.text.trim().isNotEmpty || c.attachedImage.value != null;
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        color: Colors.transparent,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (c.consoleError.value != null && c.consoleError.value!.isNotEmpty)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.error.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(children: [
                Expanded(
                  child: Text(c.consoleError.value!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 11.5, color: AppColors.error)),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: c.fixing.value ? null : () => c.repairFromError(),
                  child: Text(c.fixing.value ? 'Fixing…' : 'Fix'),
                ),
              ]),
            ),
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
                      child: TextField(
                        controller: _askCtrl,
                        focusNode: _askFocus,
                        minLines: 1,
                        maxLines: 6,
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 16,
                            height: 1.35,
                            color:
                                isDark ? AppColors.textPrimary : Dt.textPrimary,
                            fontWeight: FontWeight.w500),
                        decoration: InputDecoration(
                          hintText: hasProject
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
                      ),
                    ),
                  ),
                  Obx(() => c.attachedImage.value != null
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
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: Image.memory(
                                base64Decode(c.attachedImage.value!),
                                width: 30,
                                height: 30,
                                fit: BoxFit.cover,
                                gaplessPlayback: true,
                                errorBuilder: (_, __, ___) => const Icon(
                                    LucideIcons.image,
                                    size: 13,
                                    color: Dt.accent),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text('Screenshot attached',
                                style: GoogleFonts.plusJakartaSans(
                                    fontSize: 11, color: Dt.accent)),
                            const SizedBox(width: 6),
                            GestureDetector(
                              onTap: () => c.clearAttachment(),
                              child: const Icon(LucideIcons.x,
                                  size: 12, color: Dt.accent),
                            ),
                          ]),
                        )
                      : const SizedBox.shrink()),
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
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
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
                  Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                    AppCircleButton(
                      icon: _isListening ? LucideIcons.mic : LucideIcons.micOff,
                      tooltip: _isListening ? 'builder_voice_listening'.tr : 'builder_voice_hint'.tr,
                      iconColor: _isListening ? AppColors.error : null,
                      onTap: _toggleVoice,
                    ),
                    const SizedBox(width: 8),
                    AppCircleButton(
                      icon: LucideIcons.plus,
                      tooltip: 'Builder tools',
                      onTap: () => showBuilderToolsSheet(
                          context, isDark, hasProject,
                          askCtrl: _askCtrl,
                          onInserted: () => _askFocus.requestFocus()),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 125,
                      child: Obx(() => AppModelPill(
                            label: builderModelLabel(),
                            onTap: () => showModelSwitcherSheet(context),
                          )),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          if (!hasProject)
                            Obx(() => GestureDetector(
                                  onTap: () => showFrameworkSheet(context),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 9, vertical: 7),
                                    decoration: BoxDecoration(
                                      color:
                                          Dt.accent.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(8),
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
                                )),
                          if (!hasProject && c.planMode.value)
                            const SizedBox(width: 6),
                          if (!hasProject && c.planMode.value)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 7),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF59E0B)
                                    .withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                    color: const Color(0xFFF59E0B)
                                        .withValues(alpha: 0.4)),
                              ),
                              child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(LucideIcons.map,
                                        size: 12, color: Color(0xFFF59E0B)),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Plan',
                                      style: GoogleFonts.plusJakartaSans(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: const Color(0xFFF59E0B)),
                                    ),
                                  ]),
                            ),
                          if (!hasProject) const SizedBox(width: 6),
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
                            onTap: () => c.webSearch.value = !c.webSearch.value,
                          ),
                          const SizedBox(width: 6),
                          Obx(() => AppCircleButton(
                                icon: LucideIcons.bot,
                                tooltip: c.agentMode.value
                                    ? 'Agent mode on — tools run step by step'
                                    : 'Agent mode — AI uses tools (read/edit/run)',
                                iconColor: c.agentMode.value
                                    ? Dt.accent
                                    : null,
                                onTap: () =>
                                    c.agentMode.value = !c.agentMode.value,
                              )),
                          const SizedBox(width: 6),
                          Obx(() {
                            final pausedNow = c.paused.value;
                            final busyNow = c.generating.value ||
                                c.fixing.value ||
                                pausedNow;
                            if (!busyNow) return const SizedBox.shrink();
                            return AppCircleButton(
                              icon: pausedNow
                                  ? LucideIcons.play
                                  : LucideIcons.pause,
                              tooltip: pausedNow ? 'Resume' : 'Pause',
                              iconColor: pausedNow ? Dt.accent : null,
                              onTap: pausedNow
                                  ? c.resumeWork
                                  : c.pauseWork,
                            );
                          }),
                          const SizedBox(width: 6),
                          Opacity(
                            opacity: hasProject ? 1.0 : 0.35,
                            child: AppCircleButton(
                              icon: LucideIcons.shieldCheck,
                              tooltip: hasProject
                                  ? 'Auto-test project'
                                  : 'Auto-test (needs a project)',
                              onTap: (!hasProject || busy)
                                  ? null
                                  : () => c.runAutoTest(),
                            ),
                          ),
                        ]),
                      ),
                    ),
                    Tooltip(
                      message: busy
                          ? (hasContent ? 'Queue message' : 'Stop')
                          : (hasProject ? 'Apply change' : 'Build project'),
                      child: AppCtaButton(
                        icon: busy && !hasContent
                            ? LucideIcons.square
                            : LucideIcons.arrowUp,
                        onTap: busy
                            ? (hasContent ? _sendFromAskBar : c.cancelWork)
                            : (hasContent ? _sendFromAskBar : null),
                      ),
                    ),
                  ]),
                ]),
          ),
        ]),
      ),
    );
  }

}

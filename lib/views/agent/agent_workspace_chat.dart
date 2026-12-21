/// Agent Workspace — Chat tab: transcript + composer.
///
/// Chat-style rendering of the [AgentEvent] stream (OpenCode/Claude-Code
/// parity): user task bubble, assistant markdown, collapsed reasoning,
/// expandable tool cards with output, checkpoint chips, todo plan, and a
/// composer with @-file mentions, plan/local toggles and Run/Stop.
part of 'agent_workspace_view.dart';

extension _AgentWorkspaceChat on _AgentWorkspaceViewState {
  Widget _chatPane(BuildContext context, bool isDark) {
    final showHeaderCard = !isWide || splitActive;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Obx(() {
            // Touch an always-present observable first: the todos getter
            // returns without touching any Rx when ToolRegistry has not
            // registered yet, and an Obx with zero observables throws
            // GetX's "improper use" error (seen on first launch).
            controller.events.length;
            final todos = controller.todos;
            final headerCount = showHeaderCard ? 1 : 0;
            return ListView.builder(
              controller: _chatScroll,
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
              itemCount: headerCount + todos.length + controller.events.length + 1,
              itemBuilder: (context, i) {
                if (showHeaderCard && i == 0) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _projectCard(context, isDark),
                  );
                }
                final listIdx = i - headerCount;
                if (listIdx < todos.length) {
                  return _todoRow(context, todos[listIdx], listIdx, isDark);
                }
                final idx = listIdx - todos.length;
                if (idx == controller.events.length) {
                  return controller.running.value
                      ? Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Row(
                            children: [
                              const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2)),
                              const SizedBox(width: 10),
                              Obx(() => Text(
                                    'Working… ${controller.elapsed.value}',
                                    style: GoogleFonts.plusJakartaSans(
                                        fontSize: 12,
                                        color: Theme.of(context).hintColor),
                                  )),
                            ],
                          ),
                        )
                      : const SizedBox(height: 8);
                }
                return _eventBlock(context, idx, controller.events[idx],
                    todos.length, isDark);
              },
            );
          }),
        ),
        if (!isWide || splitActive) _changedFilesStrip(context, isDark),
        _universalActions(context, isDark),
        _composer(context, isDark),
      ],
    );
  }

  /// Universal one-tap actions above the composer.
  ///
  /// No project → start cards (Website / Android APK / Blank).
  /// Project open → kind-aware chips (Build APK, Verify & fix,
  /// Debug with AI, Preview, Run…) driven by
  /// [workspaceActionsFor]; prompt actions run through the agent
  /// loop so tool cards + verify/fix iterations stay visible.
  Widget _universalActions(BuildContext context, bool isDark) {
    return Obx(() {
      final busy = controller.running.value || controller.importing.value;
      final pid = controller.projectId.value;
      final border = Border(
        top: BorderSide(color: isDark ? Colors.white10 : Dt.hairline),
      );
      if (pid == null) {
        Widget startCard(IconData icon, String label, String template) {
          return Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: busy
                  ? null
                  : () => controller.createTemplateProject('', template),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 3),
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: Dt.accent.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                  border:
                      Border.all(color: Dt.accent.withValues(alpha: 0.25)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 18, color: Dt.accent),
                    const SizedBox(height: 4),
                    Text(label,
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 11.5, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
            ),
          );
        }

        return Container(
          decoration: BoxDecoration(border: border),
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 6),
                child: Text('Start something new',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: Theme.of(context).hintColor)),
              ),
              Row(children: [
                startCard(LucideIcons.globe, 'Website', 'Static HTML'),
                startCard(
                    LucideIcons.smartphone, 'Android APK', 'Android App'),
                startCard(LucideIcons.plus, 'Blank', 'Blank'),
              ]),
            ],
          ),
        );
      }

      final kind = detectWorkspaceKind(controller.files.toList());
      final actions = workspaceActionsFor(kind);
      IconData iconFor(String id) => switch (id) {
            'buildApk' => LucideIcons.hammer,
            'verify' => LucideIcons.shieldCheck,
            'debug' => LucideIcons.bug,
            'preview' => LucideIcons.eye,
            'run' => LucideIcons.play,
            'report' => LucideIcons.fileText,
            'summarize' => LucideIcons.scrollText,
            _ => LucideIcons.zap,
          };
      return Container(
        decoration: BoxDecoration(border: border),
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              Chip(
                visualDensity: VisualDensity.compact,
                avatar: const Icon(LucideIcons.layoutGrid, size: 13),
                label: Text(workspaceKindLabel(kind),
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 11.5, fontWeight: FontWeight.w700)),
                backgroundColor: Dt.accent.withValues(alpha: 0.12),
                side: BorderSide(color: Dt.accent.withValues(alpha: 0.3)),
              ),
              const SizedBox(width: 6),
              for (final a in actions) ...[
                ActionChip(
                  visualDensity: VisualDensity.compact,
                  avatar: Icon(iconFor(a.id), size: 13, color: Dt.accent),
                  label: Text(a.label,
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 11.5, fontWeight: FontWeight.w600)),
                  onPressed: busy
                      ? null
                      : () {
                          if (a.tabIndex != null) {
                            _tabs.animateTo(a.tabIndex!);
                          } else if (a.prompt != null) {
                            controller.runWithPrompt(a.prompt!);
                          }
                        },
                ),
                const SizedBox(width: 6),
              ],
            ],
          ),
        ),
      );
    });
  }

  // ── Transcript blocks ────────────────────────────────────────────

}

part of 'terminal_view.dart';

extension _TerminalSessions on _TerminalViewState {
  /// Terminal drawer.
  ///
  /// Layout contract: the Sessions list lives in its OWN bounded scroll
  /// area (capped at ~36% of screen height). Quick commands, History
  /// (also bounded) and the bottom actions (Appearance / Restart /
  /// Export) always sit directly below it — no matter how many
  /// projects or sessions exist, they never push the quick commands
  /// and bottom options down a long list.
  Widget _sessionsDrawer(TerminalPalette theme) {
    final hasWs = Get.isRegistered<AgentWorkspaceService>();
    return Drawer(
      backgroundColor: const Color(0xFF0A0A0A),
      child: SafeArea(
        child: Obx(() {
          final projects = hasWs
              ? Get.find<AgentWorkspaceService>().projects.toList()
              : const [];
          final active = term.activeSessionId.value;
          final screenH = MediaQuery.sizeOf(context).height;
          final histItems = (term.bashHistory.isNotEmpty
                  ? term.bashHistory
                  : term.history)
              .take(15)
              .toList();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
                child: Row(
                  children: [
                    Icon(Icons.terminal_rounded,
                        color: theme.colors[2], size: 20),
                    const SizedBox(width: 8),
                    Text(
                      'Terminal',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  term.sessionBackendLabel.value.isEmpty
                      ? 'One-shot mode'
                      : term.sessionBackendLabel.value,
                  style: GoogleFonts.firaCode(
                      fontSize: 10.5, color: const Color(0xFF8E949E)),
                ),
              ),
              const SizedBox(height: 8),
              const Divider(height: 1, color: Color(0xFF1C1C1C)),

              // ── Sessions: bounded, independently scrollable area ──
              _sectionLabel('Sessions'),
              Flexible(
                fit: FlexFit.loose,
                child: ConstrainedBox(
                  constraints:
                      BoxConstraints(maxHeight: screenH * 0.36),
                  child: ListView(
                    padding: EdgeInsets.zero,
                    shrinkWrap: true,
                    children: [
                      _sessionTile(
                        theme,
                        id: TerminalService.defaultSessionId,
                        name: 'Default shell',
                        subtitle: 'App workspace',
                        active: active == TerminalService.defaultSessionId,
                      ),
                      for (final p in projects)
                        _sessionTile(
                          theme,
                          id: p.id,
                          name: p.name,
                          subtitle: p.framework,
                          active: active == p.id,
                        ),
                      for (final id in term.customSessionIds)
                        _sessionTile(
                          theme,
                          id: id,
                          name: 'Session ${id.split('-').last}',
                          subtitle: 'Custom shell',
                          active: active == id,
                          onDelete: () async {
                            await term.closeCustomSession(id);
                            if (mounted) _applyState(() {});
                          },
                        ),
                      ListTile(
                        dense: true,
                        leading: Icon(Icons.add_circle_outline_rounded,
                            size: 19, color: theme.colors[2]),
                        title: Text('New session',
                            style: GoogleFonts.plusJakartaSans(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: theme.colors[2])),
                        subtitle: Text('Fresh shell, own transcript + history',
                            style: GoogleFonts.firaCode(
                                fontSize: 10,
                                color: const Color(0xFF8E949E))),
                        onTap: () async {
                          final id = await term.createCustomSession();
                          if (!mounted) return;
                          // _switchSession closes the drawer itself.
                          await _switchSession(id);
                        },
                      ),
                    ],
                  ),
                ),
              ),

              // ── Quick commands: fixed right below the sessions area ──
              const Divider(height: 1, color: Color(0xFF1C1C1C)),
              _sectionLabel('Quick commands'),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final cmd in _quickCommands)
                      GestureDetector(
                        onTap: () => _runQuick(cmd, fromDrawer: true),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 9, vertical: 6),
                          decoration: BoxDecoration(
                            color: const Color(0xFF141414),
                            borderRadius: BorderRadius.circular(7),
                            border: Border.all(color: const Color(0xFF262626)),
                          ),
                          child: Text(
                            cmd,
                            style: GoogleFonts.firaCode(
                              fontSize: 10.5,
                              color: const Color(0xFFC8C8C8),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // ── History: its own bounded scroll area ──
              if (histItems.isNotEmpty) ...[
                const Divider(height: 1, color: Color(0xFF1C1C1C)),
                _sectionLabel('History'),
                Flexible(
                  fit: FlexFit.loose,
                  child: ConstrainedBox(
                    constraints:
                        BoxConstraints(maxHeight: screenH * 0.16),
                    child: ListView(
                      padding: EdgeInsets.zero,
                      shrinkWrap: true,
                      children: [
                        for (final cmd in histItems)
                          ListTile(
                            dense: true,
                            leading: const Icon(Icons.history_rounded,
                                size: 16, color: Color(0xFF9AA0A6)),
                            title: Text(cmd,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.firaCode(
                                    fontSize: 11.5,
                                    color: const Color(0xFFC8C8C8))),
                            onTap: () => _runQuick(cmd, fromDrawer: true),
                          ),
                      ],
                    ),
                  ),
                ),
              ],

              // ── Bottom actions: always reachable ──
              const Divider(height: 1, color: Color(0xFF1C1C1C)),
              ListTile(
                dense: true,
                leading: Icon(Icons.palette_outlined,
                    size: 19, color: theme.colors[2]),
                title: Text('Appearance',
                    style: GoogleFonts.plusJakartaSans(fontSize: 13)),
                subtitle: Text(
                  '${theme.name} · ${_fontSize.toStringAsFixed(1)}pt',
                  style: GoogleFonts.firaCode(
                      fontSize: 10, color: const Color(0xFF8E949E)),
                ),
                onTap: () {
                  Navigator.of(context).maybePop();
                  _openSettings();
                },
              ),
              ListTile(
                dense: true,
                leading: const Icon(Icons.restart_alt_rounded,
                    size: 19, color: Color(0xFF9AA0A6)),
                title: Text('Restart shell',
                    style: GoogleFonts.plusJakartaSans(fontSize: 13)),
                onTap: () {
                  Navigator.of(context).maybePop();
                  unawaited(_restartShell());
                },
              ),
              ListTile(
                dense: true,
                leading: const Icon(Icons.save_alt_rounded,
                    size: 19, color: Color(0xFF9AA0A6)),
                title: Text('Export transcript',
                    style: GoogleFonts.plusJakartaSans(fontSize: 13)),
                onTap: () {
                  Navigator.of(context).maybePop();
                  _export();
                },
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                child: Text(
                  'Long-press the console to select and copy. '
                  'CTRL/ALT stay armed for one key.',
                  style: GoogleFonts.firaCode(
                      fontSize: 9.5, color: const Color(0xFF6E7681)),
                ),
              ),
            ],
          );
        }),
      ),
    );
  }

  Widget _sectionLabel(String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Text(
        text.toUpperCase(),
        style: GoogleFonts.plusJakartaSans(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.8,
          color: const Color(0xFF8E949E),
        ),
      ),
    );
  }

  Widget _sessionTile(
    TerminalPalette theme, {
    required String id,
    required String name,
    required String subtitle,
    required bool active,
    VoidCallback? onDelete,
  }) {
    return ListTile(
      dense: true,
      selected: active,
      selectedTileColor: theme.colors[2].withValues(alpha: 0.08),
      leading: Icon(
        active ? Icons.radio_button_checked : Icons.radio_button_off,
        size: 17,
        color: active ? theme.colors[2] : const Color(0xFF5A5A5A),
      ),
      trailing: onDelete == null
          ? null
          : IconButton(
              tooltip: 'Close session',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.delete_outline_rounded,
                  size: 16, color: Color(0xFF8E8B85)),
              onPressed: onDelete,
            ),
      title: Text(
        name,
        style: GoogleFonts.plusJakartaSans(
          fontSize: 13,
          fontWeight: active ? FontWeight.w700 : FontWeight.w500,
          color: active ? Colors.white : const Color(0xFFC8C8C8),
        ),
      ),
      subtitle: subtitle.isEmpty
          ? null
          : Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.firaCode(
                  fontSize: 9.5, color: const Color(0xFF5A5A5A)),
            ),
      onTap: () => _switchSession(id),
    );
  }

  // ── Appearance sheet ─────────────────────────────────────────────

}

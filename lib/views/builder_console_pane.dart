/// CubicWeb Builder — Console tab (console + terminal dev-tools
/// pane). Feature file: console/terminal-pane bugs live here.
part of 'agent_ide_view.dart';

extension _AgentIdeConsolePane on _AgentIdeViewState {
  /// Full-height Console|Terminal host for the Console tab.
  Widget _consoleTabPane(BuildContext context, bool isDark) {
    return LayoutBuilder(builder: (_, cons) {
      final h = cons.maxHeight.isFinite ? cons.maxHeight - 28 : 400.0;
      return _devToolsPane(context, isDark, height: h < 200 ? 200 : h);
    });
  }

  Widget _devToolsPane(BuildContext context, bool isDark, {double height = 240}) {
    return Container(
      height: height,
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      decoration: BoxDecoration(
        color: const Color(0xFF0D0D12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isDark ? Colors.white10 : Dt.hairline),
        boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 10)],
      ),
      child: Column(
        children: [
          // DevTools Header/Tabs
          Container(
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              color: isDark ? Colors.white.withValues(alpha: 0.03) : Colors.black.withValues(alpha: 0.03),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
            ),
            child: Row(
              children: [
                _devTabBtn('console', LucideIcons.terminal, 'Console'),
                _devTabBtn('terminal', LucideIcons.command, 'Terminal'),
                const Spacer(),
                if (_devTab == 'console')
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(LucideIcons.trash2, size: 14, color: Colors.grey),
                    onPressed: () => c.clearConsole(),
                  ),
                if (_devTab == 'terminal')
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(LucideIcons.trash2, size: 14, color: Colors.grey),
                    onPressed: () => c.clearTerminal(),
                  ),
              ],
            ),
          ),
          Expanded(
            child: _devTab == 'console' ? _consolePane(context, isDark) : _terminalPane(context, isDark),
          ),
        ],
      ),
    );
  }

  Widget _devTabBtn(String id, IconData icon, String label) {
    final active = _devTab == id;
    return InkWell(
      onTap: () => _refresh(() => _devTab = id),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: active ? Dt.accent : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Row(
          children: [
            Icon(icon, size: 12, color: active ? Dt.accent : Colors.grey),
            const SizedBox(width: 6),
            Text(
              label,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11,
                fontWeight: active ? FontWeight.bold : FontWeight.w500,
                color: active ? Colors.white : Colors.grey,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _terminalPane(BuildContext context, bool isDark) {
    return Column(
      children: [
        Expanded(
          child: Obx(() {
            final lines = c.terminal.toList();
            return ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: lines.length,
              itemBuilder: (context, i) {
                return Text(
                  lines[i],
                  style: GoogleFonts.firaCode(fontSize: 11, color: _termColor(lines[i])),
                );
              },
            );
          }),
        ),
        // Terminal Input
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.02),
            border: const Border(top: BorderSide(color: Colors.white10)),
          ),
          child: Row(
            children: [
              Obx(() {
                final symbol = c.activeCliId.value != null ? '›' : r'$';
                return Text(
                  symbol,
                  style: const TextStyle(color: Dt.accent, fontWeight: FontWeight.bold),
                );
              }),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _termCtrl,
                  style: GoogleFonts.firaCode(fontSize: 12, color: Colors.white70),
                  decoration: const InputDecoration(
                    hintText: 'Type command or response...',
                    hintStyle: TextStyle(color: Colors.white24, fontSize: 11),
                    border: InputBorder.none,
                    filled: false,
                    isDense: true,
                  ),
                  onSubmitted: (val) {
                    if (val.trim().isNotEmpty) {
                      c.sendStdin(val);
                      _termCtrl.clear();
                    }
                  },
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

}

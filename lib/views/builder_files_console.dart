/// CubicWeb Builder — console log list (formerly inside the
/// files extension; now its own feature file next to Console tab).
part of 'agent_ide_view.dart';

extension _AgentIdeFilesConsole on _AgentIdeViewState {
  Widget _consolePane(BuildContext context, bool isDark) {
    return Obx(() {
      if (c.consoleBuffer.isEmpty) {
        return Center(
          child: Text('No logs captured yet.', style: TextStyle(color: Theme.of(context).hintColor, fontSize: 11)),
        );
      }
      return ListView.builder(
        padding: const EdgeInsets.symmetric(vertical: 8),
        itemCount: c.consoleBuffer.length,
        itemBuilder: (context, i) {
          final log = c.consoleBuffer[i];
          final level = log['level'].toString().toLowerCase();
          final color = _logColor(level);
          final isError = level == 'error';

          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: Colors.white.withValues(alpha: 0.05))),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '[$level]',
                  style: GoogleFonts.firaCode(fontSize: 10, fontWeight: FontWeight.bold, color: color),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SelectableText(
                    log['message'],
                    style: GoogleFonts.firaCode(fontSize: 11, color: isDark ? Colors.white70 : Colors.black87),
                  ),
                ),
                if (isError)
                  Tooltip(
                    message: 'Fix this error with AI',
                    child: InkWell(
                      onTap: () {
                        c.consoleError.value = log['message'];
                        c.repairFromError();
                      },
                      child: const Icon(LucideIcons.sparkles, size: 14, color: Dt.accent),
                    ),
                  ),
              ],
            ),
          );
        },
      );
    });
  }

  Color _logColor(String level) {
    switch (level.toLowerCase()) {
      case 'error':
        return Colors.redAccent;
      case 'warning':
        return Colors.orangeAccent;
      case 'debug':
        return Colors.blueAccent;
      default:
        return Colors.grey;
    }
  }

  Widget _fileSkeleton(bool isDark) {
    return Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Container(width: 14, height: 14, decoration: BoxDecoration(color: isDark ? Colors.white10 : Colors.black12, shape: BoxShape.circle)),
          const SizedBox(width: 12),
          Container(width: 120, height: 12, decoration: BoxDecoration(color: isDark ? Colors.white10 : Colors.black12, borderRadius: BorderRadius.circular(4))),
        ],
      ),
    );
  }

  IconData _iconFor(String path) {
    final p = path.toLowerCase();
    if (p.endsWith('.html') || p.endsWith('.htm')) {
      return LucideIcons.globe;
    }
    if (p.endsWith('.css')) return LucideIcons.palette;
    if (p.endsWith('.js') || p.endsWith('.jsx') || p.endsWith('.ts')) {
      return LucideIcons.fileCode2;
    }
    if (p.endsWith('.json')) return LucideIcons.braces;
    if (p.endsWith('.md')) return LucideIcons.fileText;
    if (p.endsWith('.png') || p.endsWith('.jpg') || p.endsWith('.svg')) {
      return LucideIcons.image;
    }
    return LucideIcons.file;
  }

  /// Real brand icon (Simple Icons) or letter badge per language /
  /// framework, like VS Code's file-icon themes.
}

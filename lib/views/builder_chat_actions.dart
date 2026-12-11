/// CubicWeb Builder — Chat actions (error card, copy/run/insert
/// code block, export, split preview).
part of 'agent_ide_view.dart';

extension _AgentIdeChatActions on _AgentIdeViewState {
  /// Interactive error card: console/validation errors as a tappable chat
  /// item — open the offending file or fix with AI in one tap.
  Widget _errorCard(
      BuildContext context, bool isDark, List<dynamic> blockers) {
    final issue = blockers.isNotEmpty ? blockers.first : null;
    final message = (c.consoleError.value?.isNotEmpty ?? false)
        ? c.consoleError.value!
        : (issue?.message ?? 'Preview error');
    final good = c.generating.value || c.fixing.value;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(LucideIcons.alertTriangle,
                size: 16, color: AppColors.error),
            const SizedBox(width: 8),
            Expanded(
              child: Text('Preview error',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.error)),
            ),
            if (blockers.length > 1)
              Text('+${blockers.length - 1} more',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 11, color: Theme.of(context).hintColor)),
            IconButton(
              tooltip: 'Copy error',
              visualDensity: VisualDensity.compact,
              icon: Icon(LucideIcons.copy,
                  size: 13, color: Theme.of(context).hintColor),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: message));
                AppSnackbar.showTop('Copied', 'Error copied to clipboard.',
                    logHistory: false);
              },
            ),
            IconButton(
              tooltip: 'Dismiss',
              visualDensity: VisualDensity.compact,
              icon: Icon(LucideIcons.x,
                  size: 14, color: Theme.of(context).hintColor),
              onPressed: () {
                c.consoleError.value = null;
                c.previewIssues.removeWhere((i) => i.blocksPreview);
              },
            ),
          ]),
          const SizedBox(height: 6),
          SelectableText(message,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 12.5,
                  height: 1.4,
                  color: isDark ? AppColors.textPrimary : Dt.textPrimary)),
          if (issue?.path != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(issue!.path!,
                  style: GoogleFonts.firaCode(
                      fontSize: 11, color: Theme.of(context).hintColor)),
            ),
          const SizedBox(height: 8),
          Row(children: [
            FilledButton.icon(
              style: FilledButton.styleFrom(
                  backgroundColor: AppColors.error,
                  visualDensity: VisualDensity.compact),
              icon: const Icon(LucideIcons.wrench, size: 13),
              label: Text(good ? 'Fixing…' : 'Fix with AI'),
              onPressed: good ? null : () => c.repairFromError(),
            ),
            if (issue?.path != null) ...[
              const SizedBox(width: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact),
                icon: const Icon(LucideIcons.fileCode, size: 13),
                label: const Text('Open file'),
                onPressed: () => _openFileTab(issue!.path!),
              ),
            ],
          ]),
        ],
      ),
    );
  }

  void _copyCode(String code) {
    Clipboard.setData(ClipboardData(text: code));
    AppSnackbar.showTop('Copied', 'Code block copied to clipboard.',
        logHistory: false);
  }

  /// Runs a shell-ish code block in the builder terminal (confirms multi-line scripts).
  Future<void> _runCode(String code) async {
    final lines = code
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty && !l.startsWith('#'))
        .toList();
    if (lines.isEmpty) return;
    if (lines.length > 1) {
      final ok = await Get.dialog<bool>(
        AlertDialog(
          title: const Text('Run commands in terminal?'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 220),
            child: SingleChildScrollView(
              child: Text(
                lines.join('\n'),
                style: GoogleFonts.firaCode(fontSize: 11.5, height: 1.45),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Get.back(result: false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Dt.accent),
              onPressed: () => Get.back(result: true),
              child: Text('Run ${lines.length} lines'),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    for (final line in lines) {
      c.sendStdin(line);
    }
    _refresh(() => _tab = 'console');
    AppSnackbar.showTop('Sent to terminal', '${lines.length} line(s) running.',
        logHistory: false);
  }

  /// "Insert to file": pick an existing project file or name a new one,
  /// then write the code block there and open it.
  Future<void> _insertCodeSheet(
      BuildContext context, bool isDark, String code) async {
    if (c.project.value == null) {
      AppSnackbar.showTop('No project open', 'Build or open a project first.',
          type: 'error');
      return;
    }
    final files = c.files.toList()..sort();
    final target = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Insert code into…',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 15, fontWeight: FontWeight.w800)),
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final f in files)
                    ListTile(
                      dense: true,
                      leading: const Icon(LucideIcons.fileCode, size: 16),
                      title: Text(f,
                          style: GoogleFonts.firaCode(fontSize: 12)),
                      onTap: () => Navigator.pop(ctx, f),
                    ),
                ],
              ),
            ),
            ListTile(
              leading: const Icon(LucideIcons.filePlus, size: 16),
              title: const Text('New file…'),
              onTap: () async {
                final ctrl = TextEditingController(text: 'snippet.js');
                final name = await showDialog<String>(
                  context: ctx,
                  builder: (dctx) => AlertDialog(
                    title: const Text('New file name'),
                    content: TextField(
                      controller: ctrl,
                      autofocus: true,
                      decoration: const InputDecoration(isDense: true),
                    ),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(dctx),
                          child: const Text('Cancel')),
                      FilledButton(
                          onPressed: () =>
                              Navigator.pop(dctx, ctrl.text.trim()),
                          child: const Text('Create')),
                    ],
                  ),
                );
                if (ctx.mounted) Navigator.pop(ctx, name);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (target == null || target.trim().isEmpty) return;
    final ok = await c.insertIntoFile(target, code);
    if (!mounted) return;
    if (ok) {
      AppSnackbar.showTop('Inserted', '$target updated.', logHistory: false);
      _openFileTab(target);
      _refresh(() => _tab = 'files');
    } else {
      AppSnackbar.showTop('Insert failed', 'Could not write $target.',
          type: 'error');
    }
  }

  /// Exports the whole conversation as Markdown or standalone HTML.
  Future<void> _exportConversation(String format) async {
    final mdText = transcriptToMarkdown(c.transcript.toList());
    try {
      if (format == 'html') {
        final htmlBody = md.markdownToHtml(mdText);
        final html = '<!DOCTYPE html>\n<html><head><meta charset="utf-8">'
            '<meta name="viewport" content="width=device-width,initial-scale=1">'
            '<title>CubicWeb Builder chat</title>'
            '<style>body{font-family:system-ui,sans-serif;max-width:820px;margin:24px auto;padding:0 16px;line-height:1.55}pre{background:#111827;color:#e5e7eb;padding:12px;border-radius:8px;overflow-x:auto}code{font-family:ui-monospace,monospace}</style>'
            '</head><body>$htmlBody</body></html>';
        final saved = await ExportFile.quickExport(
          text: html,
          fileName:
              'cubicweb_chat_${DateTime.now().millisecondsSinceEpoch}.html',
          mimeType: 'text/html',
          category: 'web',
        );
        if (saved != null) {
          AppSnackbar.showTop('Chat exported', saved, logHistory: false);
        }
      } else if (format == 'pdf') {
        final bytes = await PromptExport.buildPdfBytes(mdText);
        final saved = await ExportFile.quickExport(
          bytes: bytes,
          shareText: mdText,
          shareSubject: 'CubicWeb Builder conversation',
          fileName:
              'cubicweb_chat_${DateTime.now().millisecondsSinceEpoch}.pdf',
          mimeType: 'application/pdf',
          category: 'web',
        );
        if (saved != null) {
          AppSnackbar.showTop('Chat exported', saved, logHistory: false);
        }
      } else {
        final saved = await ExportFile.quickExport(
          text: mdText,
          fileName:
              'cubicweb_chat_${DateTime.now().millisecondsSinceEpoch}.md',
          mimeType: 'text/markdown',
          category: 'web',
        );
        if (saved != null) {
          AppSnackbar.showTop('Chat exported', saved, logHistory: false);
        }
      }
    } catch (e) {
      AppSnackbar.showTop('Export failed', '$e', type: 'error');
    }
  }

  Widget _actionButton(BuildContext context, bool isDark, IconData icon, String label, VoidCallback onTap) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            border: Border.all(
              color: isDark ? Colors.white.withValues(alpha: 0.1) : Dt.hairline,
            ),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: Dt.accent),
              const SizedBox(width: 6),
              Text(
                label,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: isDark ? AppColors.textPrimary : Dt.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _splitOrPreview(BuildContext context, bool isDark) {
    final mqSize = MediaQuery.sizeOf(context);
    final isLandscape = mqSize.width > mqSize.height;
    if (!isLandscape) {
      return _previewPane(context, isDark, c.revision.value);
    }
    return Row(children: [
      Expanded(
        flex: 3,
        child: _previewPane(context, isDark, c.revision.value),
      ),
      Container(
        width: 1,
        color: isDark ? Colors.white.withValues(alpha: 0.07) : Dt.hairline,
      ),
      Expanded(
        flex: 2,
        child: _filesPane(context, isDark),
      ),
    ]);
  }

  Color _termColor(String line) {
    if (line.contains('✗')) return const Color(0xFFF48771);
    if (line.contains('✓')) return const Color(0xFFA6E3A1);
    if (line.contains('⚙')) return const Color(0xFFCBA6F7);
    if (line.contains('■')) return const Color(0xFFFAB387);
    if (line.startsWith('[') && line.contains('> ')) {
      return const Color(0xFF89DCEB);
    }
    // Real command output: errors/failures red, warnings amber,
    // success green (shared with every other log surface) instead
    // of one pale default for everything.
    return logLineColor(line, base: const Color(0xFFCDD6F4));
  }
}

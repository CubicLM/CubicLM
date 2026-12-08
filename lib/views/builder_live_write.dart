/// CubicWeb Builder — Live code-writing card (per-file streamed
/// previews above the composer).
/// Bounded by design: header collapse + a fixed-height scrollable
/// file list (max ~240px) + per-file drag-resizable code panes, so a
/// 30-file build never takes over the chat screen.
part of 'agent_ide_view.dart';

extension _AgentIdeLiveWrite on _AgentIdeViewState {
  /// Live code-writing card pinned above the composer: shows each
  /// file the AI is writing right now (path, line count, expandable
  /// highlighted tail) so the code stream is visible in Chat itself.
  ///
  /// Layout guardrails:
  ///  - Header tap collapses/expands the whole card.
  ///  - File rows live in a height-capped scroll area (scrollbar
  ///    thumb shown while scrolling) — many files stay compact.
  ///  - Each expanded code pane scrolls vertically AND horizontally
  ///    and can be drag-resized from its bottom handle (60–420px).
  Widget _liveWriteCard(BuildContext context, bool isDark) {
    return Obx(() {
      final busy = c.generating.value || c.fixing.value;
      final files = c.streamingFiles;
      if (!busy || files.isEmpty) return const SizedBox.shrink();
      final entries = files.entries.toList();
      final spec = editorThemeById(c.codeTheme.value);
      // Collapsed only when the user tapped the header this run.
      final collapsed = _liveCardCollapsed ?? false;
      return Container(
        margin: const EdgeInsets.fromLTRB(12, 4, 12, 6),
        decoration: BoxDecoration(
          color: isDark ? AppColors.surface : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Dt.accent.withValues(alpha: 0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            InkWell(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
              onTap: () => _refresh(() => _liveCardCollapsed = !collapsed),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
                child: Row(children: [
                  const SizedBox(
                    width: 12,
                    height: 12,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 8),
                  Text('Writing code…',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Dt.accent)),
                  const Spacer(),
                  Text(
                      '${entries.length} file${entries.length == 1 ? '' : 's'}',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 10.5,
                          color: Theme.of(context).hintColor)),
                  const SizedBox(width: 6),
                  Icon(collapsed ? LucideIcons.chevronDown : LucideIcons.chevronUp,
                      size: 15, color: Theme.of(context).hintColor),
                ]),
              ),
            ),
            if (!collapsed) ...[
              Obx(() {
                final t = c.liveThinking.value;
                if (t.isEmpty) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.fromLTRB(12, 2, 12, 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(LucideIcons.brain,
                          size: 13,
                          color: Dt.accent.withValues(alpha: 0.8)),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(t,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.plusJakartaSans(
                                fontSize: 11,
                                fontStyle: FontStyle.italic,
                                color: Theme.of(context).hintColor)),
                      ),
                    ],
                  ),
                );
              }),
              // Bounded scroll area: the card can never grow past
              // ~240px no matter how many files stream in. A fading
              // Scrollbar thumb appears only after scrolling.
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 240),
                child: Scrollbar(
                  thumbVisibility: false,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final e in entries)
                          _liveFileRow(context, isDark, e.key, e.value, spec),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 2),
            ],
          ],
        ),
      );
    });
  }

  Widget _liveFileRow(BuildContext context, bool isDark, String path,
      String content, EditorThemeSpec? spec) {
    final open = _liveCardOpenPath == path;
    final lines = content.split('\n');
    final tail =
        lines.length > 14 ? lines.sublist(lines.length - 14).join('\n') : content;
    final paneH = (_liveFileHeights[path] ?? 190).clamp(60.0, 420.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          onTap: () =>
              _refresh(() => _liveCardOpenPath = open ? null : path),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            child: Row(children: [
              _fileBadge(path, size: 15),
              const SizedBox(width: 8),
              Expanded(
                child: Text(path,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.firaCode(
                        fontSize: 11.5, fontWeight: FontWeight.w600)),
              ),
              Text('${lines.length} lines',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 10,
                      color: Theme.of(context).hintColor)),
              const SizedBox(width: 6),
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: open
                      ? Dt.accent.withValues(alpha: 0.15)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                      color: open
                          ? Dt.accent.withValues(alpha: 0.45)
                          : Theme.of(context).dividerColor
                              .withValues(alpha: 0.5)),
                ),
                child: Icon(
                    open
                        ? LucideIcons.chevronDown
                        : LucideIcons.chevronRight,
                    size: 16,
                    color: open
                        ? Dt.accent
                        : Theme.of(context).hintColor),
              ),
            ]),
          ),
        ),
        if (open)
          Container(
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 4),
            height: paneH,
            width: double.infinity,
            decoration: BoxDecoration(
              color: spec?.bg ??
                  (isDark ? const Color(0xFF0D0D12) : const Color(0xFFF8F9FB)),
              borderRadius: BorderRadius.circular(10),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(children: [
              // Code viewport: vertical + horizontal scroll, thin
              // fading scrollbar. Long lines scroll sideways instead
              // of wrapping away the structure.
              Expanded(
                child: Scrollbar(
                  thumbVisibility: false,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SingleChildScrollView(
                      child: LineNumberWrapper(
                        content: tail,
                        startLine: lines.length - tail.split('\n').length + 1,
                        isDark: spec?.isDark ?? isDark,
                        fontSize: 11,
                        child: SelectableText.rich(
                          buildHighlightedSpan(highlight(tail, path,
                              isDark: spec?.isDark ?? isDark,
                              palette: SyntaxPalette(isDark, spec: spec))),
                          style: GoogleFonts.firaCode(fontSize: 11, height: 1.5),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              // Drag handle: pull down/up to resize this pane
              // (60–420px, remembered per path for the run).
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onVerticalDragUpdate: (d) {
                  final next =
                      (paneH + d.delta.dy).clamp(60.0, 420.0);
                  _refresh(() => _liveFileHeights[path] = next);
                },
                child: Container(
                  height: 18,
                  width: double.infinity,
                  alignment: Alignment.center,
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Theme.of(context)
                          .hintColor
                          .withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
              ),
            ]),
          ),
      ],
    );
  }
}

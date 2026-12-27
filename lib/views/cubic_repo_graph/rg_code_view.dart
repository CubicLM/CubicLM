part of '../cubic_repo_graph_view.dart';

// ── Code inspector ───────────────────────────────────────────────────────

class RgCodeViewSheet extends StatefulWidget {
  final RgProjectData project;
  final String initialPath;
  final int? initialLine;
  final RgTheme theme;
  final void Function(String path, {int? line}) onOpenPath;

  const RgCodeViewSheet({
    super.key,
    required this.project,
    required this.initialPath,
    this.initialLine,
    required this.theme,
    required this.onOpenPath,
  });

  @override
  State<RgCodeViewSheet> createState() => _RgCodeViewSheetState();
}

class _RgCodeViewSheetState extends State<RgCodeViewSheet> {
  late String _path;
  int? _line;
  final List<String> _history = [];
  int _historyIndex = -1;
  int _issueIndex = 0;
  bool _wrap = true;

  @override
  void initState() {
    super.initState();
    _path = widget.initialPath;
    _line = widget.initialLine;
    _pushHistory(_path);
    final issues = _issuesFor(_path);
    if (issues.isNotEmpty && _line != null) {
      final idx = issues.indexWhere((i) => i.line == _line);
      if (idx >= 0) _issueIndex = idx;
    }
  }

  void _pushHistory(String path) {
    if (_historyIndex < _history.length - 1) {
      _history.removeRange(_historyIndex + 1, _history.length);
    }
    _history.add(path);
    _historyIndex = _history.length - 1;
  }

  void _historyStep(int delta) {
    final next = _historyIndex + delta;
    if (next < 0 || next >= _history.length) return;
    setState(() {
      _historyIndex = next;
      _path = _history[next];
      _line = null;
      _issueIndex = 0;
    });
  }

  List<RgSecurityIssue> _issuesFor(String path) =>
      RgSecurity.scan(widget.project.files)
          .where((i) => i.file == path)
          .toList();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final file = widget.project.fileByPath(_path);
    final issues = _issuesFor(_path);
    final notes = file == null
        ? <RgCodeNote>[]
        : RgParser.extractNotes(file);
    final lines = file?.content.split('\n') ?? const <String>[];
    final displayLines = lines.length > 3000 ? lines.sublist(0, 3000) : lines;
    final issueLines = <int, List<RgSecurityIssue>>{};
    for (final i in issues) {
      if (i.line > 0) (issueLines[i.line] ??= []).add(i);
    }
    final noteLines = <int, List<RgCodeNote>>{};
    for (final n in notes) {
      (noteLines[n.line] ??= []).add(n);
    }
    final color = file == null
        ? Dt.accent
        : Color(RgFileTypes.colorOf(file.extension));

    return Container(
      height: MediaQuery.of(context).size.height * 0.92,
      decoration: BoxDecoration(
        color: isDark ? Dt.cardDark : Dt.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        border: Border.all(color: Dt.hairline),
      ),
      child: Column(
        children: [
          const SizedBox(height: 8),
          Container(
            width: 42,
            height: 4,
            decoration: BoxDecoration(
              color: Dt.hairline,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 6, 6),
            child: Row(
              children: [
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Back',
                  icon: Icon(LucideIcons.arrowLeft,
                      size: 18,
                      color: _historyIndex > 0
                          ? Dt.accent
                          : Dt.textPlaceholder),
                  onPressed:
                      _historyIndex > 0 ? () => _historyStep(-1) : null,
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Forward',
                  icon: Icon(LucideIcons.arrowRight,
                      size: 18,
                      color: _historyIndex < _history.length - 1
                          ? Dt.accent
                          : Dt.textPlaceholder),
                  onPressed: _historyIndex < _history.length - 1
                      ? () => _historyStep(1)
                      : null,
                ),
                Container(
                  width: 30,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    RgFileTypes.badgeOf(file?.extension ?? ''),
                    style: appFont(
                        fontSize: 8.5,
                        fontWeight: FontWeight.w800,
                        color: color),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(file?.name ?? _path,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: appFont(
                              fontWeight: FontWeight.w700, fontSize: 13.5)),
                      Text(_path,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: appFont(
                              fontSize: 10, color: Dt.textPlaceholder)),
                    ],
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Explain with AI',
                  icon: Icon(LucideIcons.sparkles,
                      size: 17, color: Dt.accent),
                  onPressed: () => rgOpenAiSheet(
                    context,
                    project: widget.project,
                    filePath: _path,
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: _wrap ? 'Disable wrapping' : 'Enable wrapping',
                  icon: Icon(
                      _wrap ? LucideIcons.wrapText : LucideIcons.alignLeft,
                      size: 17),
                  onPressed: () => setState(() => _wrap = !_wrap),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Copy code',
                  icon: const Icon(LucideIcons.copy, size: 17),
                  onPressed: () async {
                    await Clipboard.setData(
                        ClipboardData(text: file?.content ?? ''));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Code copied.')));
                    }
                  },
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Open in another sheet',
                  icon: const Icon(LucideIcons.externalLink, size: 16),
                  onPressed: () => widget.onOpenPath(_path, line: _line),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(LucideIcons.x, size: 18),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          // Tag row (language, lines, notes count).
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${file?.language ?? 'Unknown'} · ${file?.lineCount ?? 0} lines · ${_rgFormatSize(file?.size ?? 0)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: appFont(fontSize: 11, color: Dt.textSecondary),
                  ),
                ),
                if (file?.isEntryPoint == true)
                  _miniTag('Entry point', Dt.accent),
                if (notes.isNotEmpty)
                  _miniTag('${notes.length} note${notes.length == 1 ? '' : 's'}',
                      const Color(0xFFEAB308)),
                if (issues.isNotEmpty)
                  _miniTag('${issues.length} issue${issues.length == 1 ? '' : 's'}',
                      const Color(0xFFEF4444)),
              ],
            ),
          ),
          if (issues.isNotEmpty)
            Container(
              width: double.infinity,
              color: const Color(0xFFEF4444).withValues(alpha: 0.12),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              child: Row(
                children: [
                  const Icon(LucideIcons.alertTriangle,
                      size: 14, color: Color(0xFFEF4444)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${issues.length} security issue${issues.length == 1 ? '' : 's'} found in this file'
                      '${_line != null ? ' · line $_line' : ''}',
                      style: appFont(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFFEF4444)),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(LucideIcons.chevronLeft, size: 17),
                    onPressed: issues.isEmpty
                        ? null
                        : () {
                            setState(() {
                              _issueIndex =
                                  (_issueIndex - 1 + issues.length) %
                                      issues.length;
                              _line = issues[_issueIndex].line;
                            });
                            _showIssue(issues[_issueIndex]);
                          },
                  ),
                  Text('${_issueIndex + 1}/${issues.length}',
                      style: appFont(
                          fontSize: 11, fontWeight: FontWeight.w700)),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(LucideIcons.chevronRight, size: 17),
                    onPressed: issues.isEmpty
                        ? null
                        : () {
                            setState(() {
                              _issueIndex = (_issueIndex + 1) % issues.length;
                              _line = issues[_issueIndex].line;
                            });
                            _showIssue(issues[_issueIndex]);
                          },
                  ),
                ],
              ),
            ),
          if (file == null || file.isBinary)
            Expanded(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(LucideIcons.file,
                        size: 40, color: Dt.textPlaceholder),
                    const SizedBox(height: 8),
                    Text(
                      file == null
                          ? 'File not found in project.'
                          : 'Binary file — no text preview available.',
                      style: appFont(color: Dt.textSecondary),
                    ),
                  ],
                ),
              ),
            )
          else if (file.content.isEmpty)
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    file.size > 500 * 1024
                        ? 'File is larger than 500 KB and was not read.'
                        : 'File content was not fetched (empty or unreadable).',
                    style: appFont(color: Dt.textSecondary),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            )
          else
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.only(bottom: 24),
                itemCount: displayLines.length +
                    (lines.length > displayLines.length ? 1 : 0),
                itemBuilder: (context, idx) {
                  if (idx >= displayLines.length) {
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                      child: Text(
                        '… ${lines.length - displayLines.length} more lines (preview limited to 3000 lines). Copy copies the full file.',
                        style: appFont(
                            fontSize: 11, color: Dt.textPlaceholder),
                      ),
                    );
                  }
                  final lineNum = idx + 1;
                  final text = displayLines[idx];
                  final lineIssues = issueLines[lineNum];
                  final lineNotes = noteLines[lineNum];
                  final isSecurity = lineIssues != null && lineIssues.isNotEmpty;
                  final isNote = lineNotes != null && lineNotes.isNotEmpty;
                  final isTarget = _line == lineNum;
                  final bg = isTarget
                      ? widget.theme.accent.withValues(alpha: 0.18)
                      : isSecurity
                          ? const Color(0xFFEF4444).withValues(alpha: 0.14)
                          : isNote
                              ? const Color(0xFFEAB308).withValues(alpha: 0.10)
                              : Colors.transparent;
                  return InkWell(
                    onTap: () {
                      if (isSecurity) {
                        final issue = lineIssues.first;
                        final i = issues.indexOf(issue);
                        if (i >= 0) setState(() => _issueIndex = i);
                        setState(() => _line = lineNum);
                        _showIssue(issue);
                      } else if (isTarget) {
                        setState(() => _line = null);
                      }
                    },
                    child: Container(
                      decoration: BoxDecoration(
                        color: bg,
                        border: Border(
                          left: BorderSide(
                            color: isSecurity
                                ? const Color(0xFFEF4444)
                                : isTarget
                                    ? widget.theme.accent
                                    : isNote
                                        ? const Color(0xFFEAB308)
                                        : Colors.transparent,
                            width: (isSecurity || isTarget) ? 3 : 0,
                          ),
                        ),
                      ),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 1.5),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 38,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                if (isSecurity)
                                  const Padding(
                                    padding: EdgeInsets.only(right: 4, top: 3),
                                    child: Icon(LucideIcons.circle,
                                        size: 6, color: Color(0xFFEF4444)),
                                  ),
                                Text('$lineNum',
                                    style: appFont(
                                        fontSize: 11,
                                        color: isSecurity
                                            ? const Color(0xFFEF4444)
                                            : Dt.textPlaceholder,
                                        fontWeight: isTarget
                                            ? FontWeight.w800
                                            : FontWeight.w500)),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              text.isEmpty ? ' ' : text,
                              softWrap: _wrap,
                              style: rgMono(
                                fontSize: 12,
                                height: 1.45,
                                color: isDark
                                    ? const Color(0xFFE7E7E7)
                                    : const Color(0xFF1F1F1F),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _miniTag(String label, Color color) => Container(
        margin: const EdgeInsets.only(left: 6),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(label,
            style: appFont(
                fontSize: 9.5, fontWeight: FontWeight.w700, color: color)),
      );

  void _showIssue(RgSecurityIssue issue) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => RgSecurityIssueSheet(
        issue: issue,
        project: widget.project,
      ),
    );
  }
}

// ── Security issue detail (AI prompt + manual guide) ─────────────────────

class RgSecurityIssueSheet extends StatefulWidget {
  final RgSecurityIssue issue;
  final RgProjectData project;
  const RgSecurityIssueSheet({
    super.key,
    required this.issue,
    required this.project,
  });

  @override
  State<RgSecurityIssueSheet> createState() => _RgSecurityIssueSheetState();
}

class _RgSecurityIssueSheetState extends State<RgSecurityIssueSheet> {
  int _tab = 0; // 0 manual guide, 1 AI prompt

  Color get _sevColor => switch (widget.issue.severity) {
        RgSeverity.critical => const Color(0xFFEF4444),
        RgSeverity.high => const Color(0xFFF97316),
        RgSeverity.warning => const Color(0xFFEAB308),
        RgSeverity.info => const Color(0xFF38BDF8),
      };

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final issue = widget.issue;
    final prompt = RgSecurity.aiFixPrompt(issue);
    final guide = RgSecurity.manualFixGuide(issue);
    final text = _tab == 0 ? guide : prompt;
    return Container(
      constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.78),
      decoration: BoxDecoration(
        color: isDark ? Dt.cardDark : Dt.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        border: Border.all(color: Dt.hairline),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: _sevColor.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(issue.severity.label.toUpperCase(),
                        style: appFont(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            color: _sevColor)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(issue.secretType,
                        style: appFont(
                            fontWeight: FontWeight.w800, fontSize: 15)),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(LucideIcons.x, size: 18),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                issue.line > 0
                    ? '${issue.file}:${issue.line}'
                    : '${issue.file} (whole file)',
                style: appFont(fontSize: 12, color: Dt.textSecondary),
              ),
              if (issue.maskedMatch.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text('Matched (masked): ${issue.maskedMatch}',
                    style: rgMono(
                        fontSize: 11, color: Dt.textSecondary)),
              ],
              if (issue.contentLine.isNotEmpty && issue.line > 0) ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEF4444).withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                        color: const Color(0xFFEF4444).withValues(alpha: 0.3)),
                  ),
                  child: Text(
                    _maskLine(issue.contentLine, issue.match),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: rgMono(fontSize: 11.5, height: 1.35),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _segButton(
                        'Manual Guide', LucideIcons.bookOpen, _tab == 0, () {
                      setState(() => _tab = 0);
                    }),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _segButton(
                        'AI Fix Prompt', LucideIcons.terminal, _tab == 1, () {
                      setState(() => _tab = 1);
                    }),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Flexible(
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark ? Dt.pillMutedDark : Dt.pillMuted,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Dt.hairline),
                  ),
                  child: SingleChildScrollView(
                    child: SelectableText(
                      text,
                      style: appFont(fontSize: 12, height: 1.45),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: text));
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                              content: Text(_tab == 0
                                  ? 'Manual guide copied.'
                                  : 'AI fix prompt copied.')));
                        }
                      },
                      icon: const Icon(LucideIcons.copy, size: 15),
                      label: Text(_tab == 0
                          ? 'Copy manual guide'
                          : 'Copy AI fix prompt'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Dt.accent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 11),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () => rgOpenAiSheet(
                      context,
                      project: widget.project,
                      issue: issue,
                    ),
                    icon: const Icon(LucideIcons.sparkles, size: 15),
                    label: const Text('Ask AI to fix'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 11),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _segButton(String label, IconData icon, bool selected, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: selected ? Dt.accent.withValues(alpha: 0.14) : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: selected ? Dt.accent : Dt.hairline),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 13, color: selected ? Dt.accent : Dt.textSecondary),
            const SizedBox(width: 5),
            Text(label,
                style: appFont(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: selected ? Dt.accent : Dt.textSecondary)),
          ],
        ),
      ),
    );
  }

  String _maskLine(String line, String match) {
    if (match.isEmpty) return line;
    return line.replaceAll(match, RgSecurity.maskSecret(match));
  }
}

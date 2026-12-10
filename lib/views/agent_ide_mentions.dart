/// Mention overlay: detection, cached symbol lookup, keyboard nav, insertion.
///
/// Split from `agent_ide_view.dart` - behavior is preserved and enhanced.
/// Contains: _checkMentions(), _showMentionOverlay(), _insertMention(),
///   _hideMentionOverlay(), _moveMentionHighlight(), _confirmMentionHighlight()
part of 'agent_ide_view.dart';

extension _AgentIdeMentions on _AgentIdeViewState {
  static final _mentionTokenRe = RegExp(r'(?:^|\s)([@#$/][^\s]*)$');

  ({String trigger, String query, int tokenStart})? _currentMentionToken() {
    final text = _askCtrl.text;
    final selection = _askCtrl.selection;
    if (!selection.isValid || !selection.isCollapsed || selection.baseOffset <= 0) {
      return null;
    }
    final before = text.substring(0, selection.baseOffset);
    final m = _mentionTokenRe.firstMatch(before);
    if (m == null) return null;
    final token = m.group(1)!;
    final trigger = token[0];
    final query = token.substring(1).toLowerCase();
    final tokenStart = selection.baseOffset - token.length;
    return (trigger: trigger, query: query, tokenStart: tokenStart);
  }

  void _checkMentions() {
    _mentionDebounce?.cancel();
    final tok = _currentMentionToken();
    if (tok == null) {
      _mentionSeq++;
      _hideMentionOverlay();
      return;
    }
    final type = switch (tok.trigger) {
      '@' => 'file',
      '#' => 'icon',
      r'$' => 'font',
      '/' => 'command',
      _ => null,
    };
    if (type == null) {
      _hideMentionOverlay();
      return;
    }
    if (type == 'file') {
      _mentionDebounce = Timer(const Duration(milliseconds: 80), () {
        if (mounted) _showMentionOverlay(type, tok.query);
      });
    } else {
      _showMentionOverlay(type, tok.query);
    }
  }

  Future<List<Map<String, dynamic>>> _cachedSymbols() async {
    final p = c.project.value;
    if (p == null) return const [];
    final key = '${p.id}|${c.revision.value}|${c.files.length}';
    if (_symbolCacheKey == key) return _symbolCache;
    final symbols = await c.scanProjectSymbols();
    _symbolCacheKey = key;
    _symbolCache = symbols;
    return symbols;
  }

  void _moveMentionHighlight(int delta) {
    if (_mentionOverlay == null || _mentionSelectActions.isEmpty) return;
    final len = _mentionSelectActions.length;
    _mentionHighlight = (_mentionHighlight + delta) % len;
    if (_mentionHighlight < 0) _mentionHighlight += len;
    _mentionOverlay?.markNeedsBuild();
  }

  bool _confirmMentionHighlight() {
    if (_mentionOverlay == null || _mentionSelectActions.isEmpty) return false;
    final idx = _mentionHighlight.clamp(0, _mentionSelectActions.length - 1);
    _mentionSelectActions[idx]();
    return true;
  }

  Future<void> _showMentionOverlay(String type, String query) async {
    final seq = ++_mentionSeq;
    if (!mounted) return;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final entries = <({
      IconData icon,
      Color iconColor,
      String title,
      String? subtitle,
      bool monoTitle,
      VoidCallback onSelect,
    })>[];
    var title = 'REFERENCE';

    if (type == 'file') {
      title = 'REFERENCE FILE OR SYMBOL';
      final files = c.files
          .where((f) => query.isEmpty || f.toLowerCase().contains(query))
          .take(25)
          .toList();
      final symbols = await _cachedSymbols();
      if (!mounted || seq != _mentionSeq) return;
      final filteredSyms = symbols.where((s) {
        if (query.isEmpty) return true;
        final n = (s['name'] ?? '').toString().toLowerCase();
        final f = (s['file'] ?? '').toString().toLowerCase();
        return n.contains(query) || f.contains(query);
      }).take(25);
      for (final f in files) {
        entries.add((
          icon: _iconFor(f),
          iconColor: Dt.accent,
          title: f,
          subtitle: null,
          monoTitle: false,
          onSelect: () => _insertMention(f, '@'),
        ));
      }
      for (final s in filteredSyms) {
        final name = (s['name'] ?? '').toString();
        entries.add((
          icon: s['type'] == 'component'
              ? LucideIcons.component
              : LucideIcons.functionSquare,
          iconColor: Colors.blueAccent,
          title: name,
          subtitle: '${s['file']} (L${s['line']})',
          monoTitle: false,
          onSelect: () => _insertMention(name, '@'),
        ));
      }
    } else if (type == 'command') {
      title = 'QUICK SLASH COMMANDS';
      const commands = [
        (cmd: 'darkmode', desc: 'Add dark mode toggle & CSS palette', icon: LucideIcons.moon),
        (cmd: 'responsive', desc: 'Make layout responsive for mobile & desktop', icon: LucideIcons.smartphone),
        (cmd: 'refactor', desc: 'Clean code and extract reusable components', icon: LucideIcons.wand2),
        (cmd: 'fix-errors', desc: 'Audit HTML/CSS/JS errors and fix them', icon: LucideIcons.wrench),
        (cmd: 'animations', desc: 'Add smooth scroll & hover animations', icon: LucideIcons.sparkles),
        (cmd: 'seo', desc: 'Add Meta tags, OpenGraph data & A11y', icon: LucideIcons.search),
      ];
      for (final cm in commands) {
        if (query.isEmpty ||
            cm.cmd.toLowerCase().contains(query) ||
            cm.desc.toLowerCase().contains(query)) {
          entries.add((
            icon: cm.icon,
            iconColor: Dt.accent,
            title: '/${cm.cmd}',
            subtitle: cm.desc,
            monoTitle: true,
            onSelect: () => _insertMention(cm.cmd, '/'),
          ));
        }
      }
    } else if (type == 'icon') {
      title = 'LUCIDE ICONS';
      for (final icon in AssetsData.lucideIcons
          .where((icon) => query.isEmpty || icon.toLowerCase().contains(query))
          .take(40)) {
        entries.add((
          icon: LucideIcons.sparkles,
          iconColor: Colors.amber,
          title: icon,
          subtitle: null,
          monoTitle: false,
          onSelect: () => _insertMention(icon, '#'),
        ));
      }
    } else if (type == 'font') {
      title = 'GOOGLE FONTS';
      for (final font in AssetsData.googleFonts
          .where((font) => query.isEmpty || font.toLowerCase().contains(query))
          .take(30)) {
        entries.add((
          icon: LucideIcons.type,
          iconColor: Colors.teal,
          title: font,
          subtitle: null,
          monoTitle: false,
          onSelect: () => _insertMention(font, r'$'),
        ));
      }
    }

    if (!mounted || seq != _mentionSeq) return;
    if (entries.isEmpty) {
      _hideMentionOverlay();
      return;
    }

    _mentionHighlight = 0;
    _mentionSelectActions = [for (final e in entries) e.onSelect];

    // Tear down any prior entry only after the async check succeeds so the
    // popup updates smoothly without flashing blank frames.
    _mentionOverlay?.remove();
    _mentionOverlay = null;

    final maxW = (MediaQuery.sizeOf(context).width - 32).clamp(220.0, 340.0);
    _mentionOverlay = OverlayEntry(
      builder: (overlayCtx) => Positioned(
        width: maxW,
        child: CompositedTransformFollower(
          link: _askLayer,
          showWhenUnlinked: false,
          targetAnchor: Alignment.topLeft,
          followerAnchor: Alignment.bottomLeft,
          offset: const Offset(0, -8),
          child: Material(
            elevation: 8,
            borderRadius: BorderRadius.circular(12),
            color: isDark ? const Color(0xFF1E1E2E) : Colors.white,
            child: Container(
              constraints: const BoxConstraints(maxHeight: 230),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border:
                    Border.all(color: isDark ? Colors.white10 : Dt.hairline),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 8, 8, 6),
                    child: Row(children: [
                      Expanded(
                        child: Text(title,
                            style: GoogleFonts.plusJakartaSans(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: Colors.grey)),
                      ),
                      Text('↑↓ · Enter',
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 9.5, color: Colors.grey)),
                      const SizedBox(width: 6),
                      InkWell(
                        onTap: _hideMentionOverlay,
                        child: const Icon(LucideIcons.x,
                            size: 13, color: Colors.grey),
                      ),
                    ]),
                  ),
                  const Divider(height: 1),
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      padding: EdgeInsets.zero,
                      itemCount: entries.length,
                      itemBuilder: (_, idx) {
                        final e = entries[idx];
                        final selected = idx == _mentionHighlight;
                        return ListTile(
                          dense: true,
                          selected: selected,
                          selectedTileColor: Dt.accent.withValues(alpha: 0.12),
                          leading: Icon(e.icon, size: 14, color: e.iconColor),
                          title: Text(
                            e.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: e.monoTitle
                                ? GoogleFonts.firaCode(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: Dt.accent)
                                : GoogleFonts.plusJakartaSans(
                                    fontSize: 12,
                                    fontWeight: selected
                                        ? FontWeight.w700
                                        : FontWeight.w500),
                          ),
                          subtitle: e.subtitle == null
                              ? null
                              : Text(e.subtitle!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 10)),
                          onTap: e.onSelect,
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    Overlay.of(context).insert(_mentionOverlay!);
  }

  void _insertMention(String value, String trigger) {
    final text = _askCtrl.text;
    final selection = _askCtrl.selection;
    final tok = _currentMentionToken();
    final start = tok?.tokenStart ??
        (selection.baseOffset > 0 ? selection.baseOffset - 1 : 0);
    final end = selection.isValid ? selection.baseOffset : text.length;
    final before = text.substring(0, start);
    final after = text.substring(end);

    String prefix = '';
    if (trigger == '@') prefix = '@';
    if (trigger == '#') prefix = 'icon:';
    if (trigger == r'$') prefix = 'font:';
    if (trigger == '/') prefix = '/';

    final space = after.startsWith(' ') || after.startsWith('\n') ? '' : ' ';
    final inserted = '$prefix$value$space';
    final newText = '$before$inserted$after';
    _mentionSeq++;
    _hideMentionOverlay();
    _askCtrl.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: before.length + inserted.length),
    );
  }

  void _hideMentionOverlay() {
    _mentionOverlay?.remove();
    _mentionOverlay = null;
    _mentionSelectActions = const [];
    _mentionHighlight = 0;
  }
}

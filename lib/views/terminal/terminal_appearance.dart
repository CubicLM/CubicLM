part of 'terminal_view.dart';

extension _TerminalAppearance on _TerminalViewState {
  void _openSettings() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF0C0C0C),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) {
        return StatefulBuilder(builder: (ctx, setSheet) {
          final theme = _theme;
          return SafeArea(
            top: false,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(ctx).height * 0.82,
              ),
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 14),
                      decoration: BoxDecoration(
                        color: const Color(0xFF333333),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Text(
                    'Terminal appearance',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Palettes recolor ANSI output (ls, git, errors, dev servers). Plain text uses the palette foreground. All themes keep a pure-black console.',
                    style: GoogleFonts.firaCode(
                        fontSize: 10, color: const Color(0xFF9AA0A6)),
                  ),
                  const SizedBox(height: 10),
                  _palettePreview(theme),
                  const SizedBox(height: 16),
                  Text('Palette',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFFC8C8C8))),
                  const SizedBox(height: 8),
                  for (final t in TerminalTheme.all)
                    _themeRow(t, theme, setSheet),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Text('Font size',
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFFC8C8C8))),
                      const Spacer(),
                      Text('${_fontSize.toStringAsFixed(1)} pt',
                          style: GoogleFonts.firaCode(
                              fontSize: 11, color: _accent)),
                    ],
                  ),
                  Slider(
                    value: _fontSize,
                    min: 9,
                    max: 22,
                    divisions: 26,
                    activeColor: _accent,
                    onChanged: (v) {
                      _applyState(() => _fontSize = v);
                      _hive?.setSetting('terminal_font_size', v);
                      setSheet(() {});
                    },
                  ),
                  const SizedBox(height: 6),
                  Text('Cursor',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFFC8C8C8))),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final entry in const {
                        TerminalCursorStyle.block: 'Block',
                        TerminalCursorStyle.underline: 'Underline',
                        TerminalCursorStyle.bar: 'Bar',
                      }.entries)
                        ChoiceChip(
                          label: Text(entry.value),
                          selected: _cursorStyle == entry.key,
                          selectedColor: _accent.withValues(alpha: 0.2),
                          side: BorderSide(
                            color: _cursorStyle == entry.key
                                ? _accent
                                : const Color(0xFF2A2A2A),
                          ),
                          backgroundColor: const Color(0xFF141414),
                          labelStyle: GoogleFonts.plusJakartaSans(
                            fontSize: 11.5,
                            color: _cursorStyle == entry.key
                                ? _accent
                                : const Color(0xFFC8C8C8),
                          ),
                          onSelected: (_) {
                            _applyState(() => _cursorStyle = entry.key);
                            term.emulator?.setCursorStyle(entry.key);
                            _hive?.setSetting(
                                'terminal_cursor', entry.key.name);
                            setSheet(() {});
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Text('Scrollback',
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFFC8C8C8))),
                      const Spacer(),
                      Text('$_scrollback lines',
                          style: GoogleFonts.firaCode(
                              fontSize: 11, color: _accent)),
                    ],
                  ),
                  Slider(
                    value: _scrollback.toDouble(),
                    min: 1000,
                    max: 20000,
                    divisions: 19,
                    activeColor: _accent,
                    onChanged: (v) {
                      final n = (v / 1000).round() * 1000;
                      _applyState(() => _scrollback = n);
                      term.emulator?.maxScrollback = n;
                      _hive?.setSetting('terminal_scrollback', n);
                      setSheet(() {});
                    },
                  ),
                  const SizedBox(height: 10),
                  TextButton.icon(
                    onPressed: () {
                      _applyState(() {
                        _themeId = 'termux';
                        _fontSize = 12.5;
                        _cursorStyle = TerminalCursorStyle.block;
                        _scrollback = 5000;
                      });
                      term.emulator?.maxScrollback = 5000;
                      term.emulator?.setCursorStyle(TerminalCursorStyle.block);
                      _palette.setBase(TerminalTheme.termux);
                      _hive?.setSetting('terminal_theme', 'termux');
                      _hive?.setSetting('terminal_font_size', 12.5);
                      _hive?.setSetting('terminal_cursor', 'block');
                      _hive?.setSetting('terminal_scrollback', 5000);
                      setSheet(() {});
                    },
                    icon: const Icon(Icons.restore_rounded, size: 16),
                    label: const Text('Reset to Termux defaults'),
                  ),
                ],
              ),
            ),
          );
        });
      },
    );
  }

  /// Live sample of typical colored CLI output in the ACTIVE palette,
  /// so switching palettes shows the difference immediately.
  Widget _palettePreview(TerminalPalette theme) {
    final c = theme.colors;
    TextSpan span(String text, Color color, {FontWeight? weight}) =>
        TextSpan(
          text: text,
          style: GoogleFonts.firaCode(
              fontSize: 11, color: color, fontWeight: weight),
        );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: theme.background,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: const Color(0xFF262626)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(TextSpan(children: [
            span('\$ ', c[2], weight: FontWeight.w700),
            span('flutter run --release', theme.foreground),
          ])),
          const SizedBox(height: 3),
          Text.rich(TextSpan(children: [
            span('warning', c[11], weight: FontWeight.w700),
            span(': unused import in ', theme.foreground),
            span('lib/main.dart:12', c[14]),
          ])),
          const SizedBox(height: 3),
          Text.rich(TextSpan(children: [
            span('error[E0308]', c[9], weight: FontWeight.w700),
            span(': expected integer, found ', theme.foreground),
            span('String', c[13]),
          ])),
          const SizedBox(height: 3),
          Text.rich(TextSpan(children: [
            span('✓ ', c[10], weight: FontWeight.w700),
            span('Built in 12.4s · ', c[2]),
            span('http://localhost:5173', c[12]),
          ])),
        ],
      ),
    );
  }

  Widget _themeRow(
      TerminalTheme t, TerminalPalette active, StateSetter setSheet) {
    final selected = t.id == active.id;
    return GestureDetector(
      onTap: () {
        _applyState(() => _themeId = t.id);
        _palette.setBase(t);
        _hive?.setSetting('terminal_theme', t.id);
        setSheet(() {});
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? t.colors[2].withValues(alpha: 0.1)
              : const Color(0xFF131313),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: selected ? t.colors[2] : const Color(0xFF242424),
          ),
        ),
        child: Row(
          children: [
            // 16-color strip.
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: Row(
                children: [
                  for (final c in t.colors)
                    Container(width: 9, height: 16, color: c),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                t.name,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? Colors.white : const Color(0xFFC8C8C8),
                ),
              ),
            ),
            if (selected)
              Icon(Icons.check_circle_rounded, size: 16, color: t.colors[2]),
          ],
        ),
      ),
    );
  }

}

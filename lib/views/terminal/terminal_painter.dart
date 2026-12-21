part of 'terminal_console.dart';

class _RowPainter extends CustomPainter {
  _RowPainter({
    required this.row,
    required this.cols,
    required this.theme,
    required this.base,
    required this.cellW,
    required this.rowH,
    required this.cursorCol,
    required this.cursorStyle,
    required this.reverseVideo,
    required this.selStart,
    required this.selEnd,
    required this.search,
    required this.activeSearch,
  });

  final List<TerminalCell> row;
  final int cols;
  final TerminalPalette theme;
  final TextStyle base;
  final double cellW;
  final double rowH;
  final int cursorCol;
  final TerminalCursorStyle cursorStyle;
  final bool reverseVideo;
  final int selStart;
  final int selEnd;
  final List<TerminalMatch>? search;
  final TerminalMatch? activeSearch;

  @override
  void paint(Canvas canvas, Size size) {
    final n = cols;
    // DECSCNM (?5) inverts the whole screen; a cell's own SGR 7 still
    // flips its individual colors on top of that.
    final baseFg = reverseVideo ? theme.background : theme.foreground;
    final baseBg = reverseVideo ? theme.foreground : theme.background;
    final fgs = List<Color>.filled(n, baseFg);
    final bgs = List<Color>.filled(n, baseBg);
    final hidden = List<bool>.filled(n, false);
    final bold = List<bool>.filled(n, false);
    final italic = List<bool>.filled(n, false);
    final underline = List<bool>.filled(n, false);
    final strike = List<bool>.filled(n, false);
    final overline = List<bool>.filled(n, false);

    for (var c = 0; c < n; c++) {
      final cell = c < row.length ? row[c] : TerminalCell.blank;
      if (cell.width == 0) {
        if (c > 0) {
          fgs[c] = fgs[c - 1];
          bgs[c] = bgs[c - 1];
          hidden[c] = hidden[c - 1];
          bold[c] = bold[c - 1];
          italic[c] = italic[c - 1];
          underline[c] = underline[c - 1];
          strike[c] = strike[c - 1];
          overline[c] = overline[c - 1];
        }
        continue;
      }
      var fg =
          theme.resolve(cell.style.fg, foreground: true, bold: cell.style.bold);
      var bg = theme.resolve(cell.style.bg, foreground: false);
      if (cell.style.reverse) {
        final t = fg;
        fg = bg;
        bg = t;
      }
      if (cell.style.faint) fg = Color.lerp(fg, bg, 0.55) ?? fg;
      fgs[c] = fg;
      bgs[c] = bg;
      hidden[c] = cell.style.hidden;
      bold[c] = cell.style.bold;
      italic[c] = cell.style.italic;
      // OSC 8 hyperlinks are underlined and tappable (beyond Termux).
      underline[c] = cell.style.underline || cell.style.link != null;
      strike[c] = cell.style.strikethrough;
      overline[c] = cell.style.overline;
    }

    // Backgrounds (grouped runs).
    final bgPaint = Paint()..style = PaintingStyle.fill;
    var c = 0;
    while (c < n) {
      final color = bgs[c];
      var end = c + 1;
      while (end < n && bgs[end] == color) {
        end++;
      }
      if (color != baseBg) {
        bgPaint.color = color;
        canvas.drawRect(
            Rect.fromLTWH(c * cellW, 0, (end - c) * cellW, rowH), bgPaint);
      }
      c = end;
    }

    // Selection.
    if (selStart >= 0) {
      final from = selStart.clamp(0, n);
      final to = selEnd.clamp(0, n);
      if (to > from) {
        bgPaint.color = theme.selection;
        canvas.drawRect(
            Rect.fromLTWH(from * cellW, 0, (to - from) * cellW, rowH), bgPaint);
      }
    }

    // Search hits.
    if (search != null && search!.isNotEmpty) {
      for (final m in search!) {
        final active = activeSearch != null &&
            m.line == activeSearch!.line &&
            m.start == activeSearch!.start;
        bgPaint.color =
            active ? const Color(0x99FFB300) : const Color(0x55FFB300);
        final from = m.start.clamp(0, n);
        final to = m.end.clamp(0, n);
        if (to > from) {
          canvas.drawRect(
              Rect.fromLTWH(from * cellW, 0, (to - from) * cellW, rowH),
              bgPaint);
        }
      }
    }

    // Block cursor background (text is drawn on top in the bg color).
    var cursorCell = cursorCol;
    if (cursorCell > 0 &&
        cursorCell < row.length &&
        row[cursorCell].width == 0) {
      cursorCell -= 1;
    }
    final cursorFg = List<Color>.filled(n, baseBg);
    if (cursorCell >= 0 && cursorCell < n) {
      final wide = cursorCell < row.length && row[cursorCell].width == 2;
      final width = (wide ? 2 : 1) * cellW;
      if (cursorStyle == TerminalCursorStyle.block) {
        bgPaint.color = theme.cursor;
        canvas.drawRect(
            Rect.fromLTWH(cursorCell * cellW, 0, width, rowH), bgPaint);
      }
    }

    // Text runs.
    var i = 0;
    while (i < n) {
      final cell = i < row.length ? row[i] : TerminalCell.blank;
      if (cell.width == 0) {
        i++;
        continue;
      }
      if (hidden[i]) {
        i += cell.width == 2 ? 2 : 1;
        continue;
      }
      if (cell.width == 2) {
        _drawWide(canvas, i, cell, cursorCell, cursorFg, fgs);
        i += 2;
        continue;
      }
      // A run of single-width cells with identical styling. A block
      // cursor paints the glyph in the background color; bar and
      // underline cursors keep the text readable.
      final invert = cursorStyle == TerminalCursorStyle.block;
      final runFg = i == cursorCell && invert ? cursorFg[i] : fgs[i];
      final runBold = bold[i];
      final runItalic = italic[i];
      final runUnderline = underline[i];
      final runStrike = strike[i];
      final runOverline = overline[i];
      var end = i + 1;
      final buf = StringBuffer(_charOf(cell));
      while (end < n) {
        final next = end < row.length ? row[end] : TerminalCell.blank;
        if (next.width != 1) break;
        if (hidden[end]) break;
        final nextFg = end == cursorCell && invert ? cursorFg[end] : fgs[end];
        if (nextFg != runFg ||
            bold[end] != runBold ||
            italic[end] != runItalic ||
            underline[end] != runUnderline ||
            strike[end] != runStrike ||
            overline[end] != runOverline) {
          break;
        }
        buf.write(_charOf(next));
        end++;
      }
      final style = base.copyWith(
        color: runFg,
        fontWeight: runBold ? FontWeight.w700 : FontWeight.w400,
        fontStyle: runItalic ? FontStyle.italic : FontStyle.normal,
        decoration: _decoration(runUnderline, runStrike),
      );
      final tp = TextPainter(
        text: TextSpan(text: buf.toString(), style: style),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      final y = (rowH - tp.height) / 2;
      tp.paint(canvas, Offset(i * cellW, y));
      if (runOverline) {
        final linePaint = Paint()
          ..color = runFg
          ..strokeWidth = 1;
        canvas.drawLine(
          Offset(i * cellW, 1),
          Offset(end * cellW, 1),
          linePaint,
        );
      }
      i = end;
    }

    // Underline/bar cursor on top of the text.
    if (cursorCell >= 0 && cursorCell < n) {
      final wide = cursorCell < row.length && row[cursorCell].width == 2;
      final width = (wide ? 2 : 1) * cellW;
      final paint = Paint()..color = theme.cursor;
      if (cursorStyle == TerminalCursorStyle.underline) {
        canvas.drawRect(
            Rect.fromLTWH(cursorCell * cellW, rowH - 2, width, 2), paint);
      } else if (cursorStyle == TerminalCursorStyle.bar) {
        canvas.drawRect(Rect.fromLTWH(cursorCell * cellW, 0, 2, rowH), paint);
      }
    }
  }

  void _drawWide(
    Canvas canvas,
    int col,
    TerminalCell cell,
    int cursorCell,
    List<Color> cursorFg,
    List<Color> fgs,
  ) {
    final invert = cursorStyle == TerminalCursorStyle.block;
    final style = base.copyWith(
      color: col == cursorCell && invert ? cursorFg[col] : fgs[col],
      fontWeight: cell.style.bold ? FontWeight.w700 : FontWeight.w400,
      fontStyle: cell.style.italic ? FontStyle.italic : FontStyle.normal,
      decoration: _decoration(cell.style.underline, cell.style.strikethrough),
    );
    final tp = TextPainter(
      text: TextSpan(text: cell.text, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final y = (rowH - tp.height) / 2;
    final x = col * cellW + (2 * cellW - tp.width) / 2;
    tp.paint(canvas, Offset(x, y));
  }

  static String _charOf(TerminalCell cell) =>
      cell.text.isEmpty ? ' ' : cell.text;

  static TextDecoration _decoration(bool underline, bool strike) {
    if (underline && strike) {
      return TextDecoration.combine(
          [TextDecoration.underline, TextDecoration.lineThrough]);
    }
    if (underline) return TextDecoration.underline;
    if (strike) return TextDecoration.lineThrough;
    return TextDecoration.none;
  }

  @override
  bool shouldRepaint(covariant _RowPainter old) => true;
}


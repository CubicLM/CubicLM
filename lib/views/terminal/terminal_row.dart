part of 'terminal_console.dart';

/// One grid row, painted in a repaint boundary.
class _TerminalRow extends StatelessWidget {
  const _TerminalRow({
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
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(cols * cellW, rowH),
      painter: _RowPainter(
        row: row,
        cols: cols,
        theme: theme,
        base: base,
        cellW: cellW,
        rowH: rowH,
        cursorCol: cursorCol,
        cursorStyle: cursorStyle,
        reverseVideo: reverseVideo,
        selStart: selStart,
        selEnd: selEnd,
        search: search,
        activeSearch: activeSearch,
      ),
    );
  }
}


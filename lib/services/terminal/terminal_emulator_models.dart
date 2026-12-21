part of 'terminal_emulator.dart';

/// One styled terminal cell. [width] is 0 for the second half of a wide
/// character, 1 for normal characters and 2 for CJK/emoji.
class TerminalCell {
  final String text;
  final int width;
  final TerminalStyle style;

  const TerminalCell(
    this.text, {
    this.width = 1,
    this.style = TerminalStyle.empty,
  });

  static const TerminalCell blank = TerminalCell(' ');

  bool get isContinuation => width == 0;
}

/// Cumulative SGR attributes for a cell.
class TerminalStyle {
  /// -1 = default, 0..255 = indexed, 0x1000000 | RGB = 24-bit.
  final int fg;
  final int bg;
  final bool bold;
  final bool faint;
  final bool italic;
  final bool underline;
  final bool blink;
  final bool reverse;
  final bool hidden;
  final bool strikethrough;
  final bool overline;

  /// OSC 8 hyperlink target. `null` outside a hyperlink. Termux does not
  /// support OSC 8; CubicLM renders these links and makes them tappable.
  final String? link;

  const TerminalStyle({
    this.fg = -1,
    this.bg = -1,
    this.bold = false,
    this.faint = false,
    this.italic = false,
    this.underline = false,
    this.blink = false,
    this.reverse = false,
    this.hidden = false,
    this.strikethrough = false,
    this.overline = false,
    this.link,
  });

  static const TerminalStyle empty = TerminalStyle();

  TerminalStyle copyWith({
    int? fg,
    int? bg,
    bool? bold,
    bool? faint,
    bool? italic,
    bool? underline,
    bool? blink,
    bool? reverse,
    bool? hidden,
    bool? strikethrough,
    bool? overline,
    String? link,
    bool clearLink = false,
  }) =>
      TerminalStyle(
        fg: fg ?? this.fg,
        bg: bg ?? this.bg,
        bold: bold ?? this.bold,
        faint: faint ?? this.faint,
        italic: italic ?? this.italic,
        underline: underline ?? this.underline,
        blink: blink ?? this.blink,
        reverse: reverse ?? this.reverse,
        hidden: hidden ?? this.hidden,
        strikethrough: strikethrough ?? this.strikethrough,
        overline: overline ?? this.overline,
        link: clearLink ? null : (link ?? this.link),
      );

  /// Set (or clear, with `null`) the OSC 8 hyperlink while keeping every
  /// other SGR attribute intact.
  TerminalStyle withLink(String? value) => TerminalStyle(
        fg: fg,
        bg: bg,
        bold: bold,
        faint: faint,
        italic: italic,
        underline: underline,
        blink: blink,
        reverse: reverse,
        hidden: hidden,
        strikethrough: strikethrough,
        overline: overline,
        link: value,
      );

  @override
  bool operator ==(Object other) =>
      other is TerminalStyle &&
      other.fg == fg &&
      other.bg == bg &&
      other.bold == bold &&
      other.faint == faint &&
      other.italic == italic &&
      other.underline == underline &&
      other.blink == blink &&
      other.reverse == reverse &&
      other.hidden == hidden &&
      other.strikethrough == strikethrough &&
      other.overline == overline &&
      other.link == link;

  @override
  int get hashCode => Object.hash(fg, bg, bold, faint, italic, underline, blink,
      reverse, hidden, strikethrough, overline, link);
}

/// DECSCUSR cursor shapes.
enum TerminalCursorStyle { block, underline, bar }


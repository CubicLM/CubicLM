part of 'terminal_emulator.dart';

/// Keyboard protocol — a direct port of Termux's
/// `KeyHandler.getCode` / `transformForModifiers`.
///
/// Keeping this with the emulator (instead of inside the view) means the
/// same escape sequences can be unit-tested and reused by hardware keys,
/// the extra-keys bar and any future remote session.
class TermuxKeys {
  const TermuxKeys._();

  /// xterm's modifier parameter for `CSI 1;<mod>X`.
  /// Termux mapping: shift=2, alt=3, shift+alt=4, ctrl=5,
  /// shift+ctrl=6, alt+ctrl=7, all three=8.
  static int modifier({
    bool shift = false,
    bool alt = false,
    bool ctrl = false,
    bool meta = false,
  }) {
    var mod = 1;
    if (shift) mod += 1;
    if (alt) mod += 2;
    if (ctrl) mod += 4;
    if (meta) mod += 8;
    // Exact Termux table for the seven combinations it defines.
    if (!meta) {
      if (shift && alt && ctrl) return 8;
      if (alt && ctrl) return 7;
      if (shift && ctrl) return 6;
      if (ctrl) return 5;
      if (shift && alt) return 4;
      if (alt) return 3;
      if (shift) return 2;
      return 1;
    }
    return mod;
  }

  static bool _any({
    required bool shift,
    required bool alt,
    required bool ctrl,
    required bool meta,
  }) =>
      shift || alt || ctrl || meta;

  static String transform(
    String start,
    String last, {
    bool shift = false,
    bool alt = false,
    bool ctrl = false,
    bool meta = false,
  }) {
    final mod = modifier(shift: shift, alt: alt, ctrl: ctrl, meta: meta);
    return mod == 1 ? '$start$last' : '$start;$mod$last';
  }

  static String arrow(
    String letter, {
    required bool cursorApp,
    bool shift = false,
    bool alt = false,
    bool ctrl = false,
    bool meta = false,
  }) {
    if (!_any(shift: shift, alt: alt, ctrl: ctrl, meta: meta)) {
      return cursorApp ? '\x1bO$letter' : '\x1b[$letter';
    }
    return transform('\x1b[1', letter,
        shift: shift, alt: alt, ctrl: ctrl, meta: meta);
  }

  /// HOME/END: `H` / `F` in cursor-key sequences, `~` codes differ from
  /// their `CSI 1;mod` letters exactly as Termux sends them.
  static String homeEnd(
    String letter, {
    required bool cursorApp,
    bool shift = false,
    bool alt = false,
    bool ctrl = false,
    bool meta = false,
  }) =>
      arrow(letter,
          cursorApp: cursorApp, shift: shift, alt: alt, ctrl: ctrl, meta: meta);

  static String tilde(
    int n, {
    bool shift = false,
    bool alt = false,
    bool ctrl = false,
    bool meta = false,
  }) =>
      transform('\x1b[$n', '~', shift: shift, alt: alt, ctrl: ctrl, meta: meta);

  static String functionKey(
    int n, {
    bool shift = false,
    bool alt = false,
    bool ctrl = false,
    bool meta = false,
  }) {
    final any = _any(shift: shift, alt: alt, ctrl: ctrl, meta: meta);
    if (n >= 1 && n <= 4) {
      const letters = ['P', 'Q', 'R', 'S'];
      final l = letters[n - 1];
      if (!any) return '\x1bO$l';
      return transform('\x1b[1', l,
          shift: shift, alt: alt, ctrl: ctrl, meta: meta);
    }
    const codes = {
      5: 15,
      6: 17,
      7: 18,
      8: 19,
      9: 20,
      10: 21,
      11: 23,
      12: 24,
    };
    final code = codes[n];
    if (code == null) return '';
    return tilde(code, shift: shift, alt: alt, ctrl: ctrl, meta: meta);
  }

  /// `KEYCODE_DEL`: xterm sends DEL, CTRL+DEL sends BS, ALT prefixes ESC.
  static String backspace({bool alt = false, bool ctrl = false}) =>
      (alt ? '\x1b' : '') + (ctrl ? '\x08' : '\x7f');

  static String enter({
    bool alt = false,
    bool keypadApp = false,
    bool numpad = false,
  }) {
    if (numpad && keypadApp) return '\x1bOM';
    return '${alt ? '\x1b' : ''}\r';
  }

  static String tab({bool shift = false}) => shift ? '\x1b[Z' : '\t';

  /// CTRL + character → control code (Termux sticky-CTRL parity).
  static String ctrl(String ch) {
    if (ch.isEmpty) return '';
    if (ch == ' ') return '\x00';
    final code = ch.toUpperCase().codeUnitAt(0);
    if (code >= 64 && code <= 95) return String.fromCharCode(code - 64);
    return ch;
  }

  /// Application keypad (DECNKM / ?66) sequences, per KeyHandler.
  static const Map<String, String> keypadApplication = {
    '0': '\x1bOp',
    '1': '\x1bOq',
    '2': '\x1bOr',
    '3': '\x1bOs',
    '4': '\x1bOt',
    '5': '\x1bOu',
    '6': '\x1bOv',
    '7': '\x1bOw',
    '8': '\x1bOx',
    '9': '\x1bOy',
    '.': '\x1bOn',
    '+': '\x1bOk',
    '-': '\x1bOm',
    '*': '\x1bOj',
    '/': '\x1bOo',
    '=': '\x1bOX',
  };
}

bool _isWide(int r) =>
    (r >= 0x1100 && r <= 0x115F) ||
    (r >= 0x2E80 && r <= 0x303E) ||
    (r >= 0x3041 && r <= 0x33FF) ||
    (r >= 0x3400 && r <= 0x4DBF) ||
    (r >= 0x4E00 && r <= 0x9FFF) ||
    (r >= 0xA000 && r <= 0xA4CF) ||
    (r >= 0xA960 && r <= 0xA97F) ||
    (r >= 0xAC00 && r <= 0xD7A3) ||
    (r >= 0xF900 && r <= 0xFAFF) ||
    (r >= 0xFE10 && r <= 0xFE19) ||
    (r >= 0xFE30 && r <= 0xFE6F) ||
    (r >= 0xFF00 && r <= 0xFF60) ||
    (r >= 0xFFE0 && r <= 0xFFE6) ||
    (r >= 0x1F000 && r <= 0x1F02F) ||
    (r >= 0x1F0A0 && r <= 0x1F0FF) ||
    (r >= 0x1F100 && r <= 0x1F1AD) ||
    (r >= 0x1F300 && r <= 0x1F64F) ||
    (r >= 0x1F680 && r <= 0x1F6FF) ||
    (r >= 0x1F900 && r <= 0x1F9FF) ||
    (r >= 0x1FA70 && r <= 0x1FAFF) ||
    (r >= 0x20000 && r <= 0x3FFFD);

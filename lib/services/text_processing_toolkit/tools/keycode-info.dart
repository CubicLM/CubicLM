part of '../../text_processing_toolkit_service.dart';

/// Keycode Info — tool implementation (keycode-info).

class _TptKeyInfo {
  final String key;
  final String code;
  final int keyCode;
  final int location;
  const _TptKeyInfo(this.key, this.code, this.keyCode, [this.location = 0]);
}

_TptKeyInfo _tptResolveKey(String raw, bool shift, bool ctrl, bool alt) {
  const named = <String, _TptKeyInfo>{
    'enter': _TptKeyInfo('Enter', 'Enter', 13),
    'return': _TptKeyInfo('Enter', 'Enter', 13),
    'escape': _TptKeyInfo('Escape', 'Escape', 27),
    'esc': _TptKeyInfo('Escape', 'Escape', 27),
    'tab': _TptKeyInfo('Tab', 'Tab', 9),
    'backspace': _TptKeyInfo('Backspace', 'Backspace', 8),
    'delete': _TptKeyInfo('Delete', 'Delete', 46),
    'del': _TptKeyInfo('Delete', 'Delete', 46),
    'insert': _TptKeyInfo('Insert', 'Insert', 45),
    'home': _TptKeyInfo('Home', 'Home', 36),
    'end': _TptKeyInfo('End', 'End', 35),
    'pageup': _TptKeyInfo('PageUp', 'PageUp', 33),
    'pagedown': _TptKeyInfo('PageDown', 'PageDown', 34),
    'arrowup': _TptKeyInfo('ArrowUp', 'ArrowUp', 38),
    'up': _TptKeyInfo('ArrowUp', 'ArrowUp', 38),
    'arrowdown': _TptKeyInfo('ArrowDown', 'ArrowDown', 40),
    'down': _TptKeyInfo('ArrowDown', 'ArrowDown', 40),
    'arrowleft': _TptKeyInfo('ArrowLeft', 'ArrowLeft', 37),
    'left': _TptKeyInfo('ArrowLeft', 'ArrowLeft', 37),
    'arrowright': _TptKeyInfo('ArrowRight', 'ArrowRight', 39),
    'right': _TptKeyInfo('ArrowRight', 'ArrowRight', 39),
    'shift': _TptKeyInfo('Shift', 'ShiftLeft', 16, 1),
    'control': _TptKeyInfo('Control', 'ControlLeft', 17, 1),
    'ctrl': _TptKeyInfo('Control', 'ControlLeft', 17, 1),
    'alt': _TptKeyInfo('Alt', 'AltLeft', 18, 1),
    'option': _TptKeyInfo('Alt', 'AltLeft', 18, 1),
    'meta': _TptKeyInfo('Meta', 'MetaLeft', 91, 1),
    'os': _TptKeyInfo('OS', 'OSLeft', 91, 1),
    'cmd': _TptKeyInfo('Meta', 'MetaLeft', 91, 1),
    'command': _TptKeyInfo('Meta', 'MetaLeft', 91, 1),
    'capslock': _TptKeyInfo('CapsLock', 'CapsLock', 20),
    'space': _TptKeyInfo(' ', 'Space', 32),
    'spacebar': _TptKeyInfo(' ', 'Space', 32),
    'contextmenu': _TptKeyInfo('ContextMenu', 'ContextMenu', 93),
    'numlock': _TptKeyInfo('NumLock', 'NumLock', 144),
    'scrolllock': _TptKeyInfo('ScrollLock', 'ScrollLock', 145),
    'pause': _TptKeyInfo('Pause', 'Pause', 19),
    'printscreen': _TptKeyInfo('PrintScreen', 'PrintScreen', 44),
    'clear': _TptKeyInfo('Clear', 'NumpadClear', 12),
    'plus': _TptKeyInfo('+', 'NumpadAdd', 107, 3),
    'minus': _TptKeyInfo('-', 'NumpadSubtract', 109, 3),
  };
  final lower = raw.toLowerCase();
  if (named.containsKey(lower)) return named[lower]!;
  if (RegExp(r'^f([1-9]|1[0-2])$').hasMatch(lower)) {
    final n = int.parse(lower.substring(1));
    return _TptKeyInfo('F$n', 'F$n', 111 + n);
  }
  if (RegExp(r'^numpad([0-9])$').hasMatch(lower)) {
    final d = lower.substring(6);
    return _TptKeyInfo(d, 'Numpad$d', 96 + int.parse(d), 3);
  }
  if (raw == ' ') return named['space']!;
  if (raw.runes.length == 1) {
    final r = raw.runes.first;
    final ch = String.fromCharCode(r);
    final up = ch.toUpperCase();
    if (RegExp(r'^[A-Z]$').hasMatch(up)) {
      final effective = shift ? up : ch.toLowerCase();
      return _TptKeyInfo(effective, 'Key$up', up.codeUnitAt(0));
    }
    if (RegExp(r'^[0-9]$').hasMatch(ch)) {
      return _TptKeyInfo(ch, 'Digit$ch', ch.codeUnitAt(0));
    }
    const punct = <String, List<Object>>{
      ';': [186, 'Semicolon'], ':': [186, 'Semicolon'],
      '=': [187, 'Equal'], '+': [187, 'Equal'],
      ',': [188, 'Comma'], '<': [188, 'Comma'],
      '-': [189, 'Minus'], '_': [189, 'Minus'],
      '.': [190, 'Period'], '>': [190, 'Period'],
      '/': [191, 'Slash'], '?': [191, 'Slash'],
      '`': [192, 'Backquote'], '~': [192, 'Backquote'],
      '[': [219, 'BracketLeft'], '{': [219, 'BracketLeft'],
      '\\': [220, 'Backslash'], '|': [220, 'Backslash'],
      ']': [221, 'BracketRight'], '}': [221, 'BracketRight'],
      "'": [222, 'Quote'], '"': [222, 'Quote'],
    };
    final p = punct[ch];
    if (p != null) {
      return _TptKeyInfo(ch, p[1] as String, p[0] as int);
    }
  }
  throw ArgumentError('Unknown key: "$raw". Use a single character or key name like Enter, Escape, F1, ArrowUp.');
}

TptResult _tptKeycodeInfo(Map<String, dynamic> v) {
  final raw = _s(v, 'key', 'a');
  final ctrl = _b(v, 'ctrlKey');
  final shift = _b(v, 'shiftKey');
  final alt = _b(v, 'altKey');
  final meta = _b(v, 'metaKey');
  final info = _tptResolveKey(raw, shift, ctrl, alt);
  final cp = info.key.isNotEmpty ? info.key.runes.first : 0;
  final rows = <List<String>>[
    ['key', info.key],
    ['code', info.code],
    ['keyCode', info.keyCode.toString()],
    ['which', info.keyCode.toString()],
    ['charCode', info.key == info.key.toUpperCase() || shift ? '0' : cp.toString()],
    ['altKey', alt.toString()],
    ['ctrlKey', ctrl.toString()],
    ['shiftKey', shift.toString()],
    ['metaKey', meta.toString()],
    ['location', info.location.toString()],
  ];
  final sb = StringBuffer();
  sb.writeln('KEYCODE INFO');
  for (final r in rows) {
    sb.writeln('${r[0].padRight(10)} ${r[1]}');
  }
  final modifiers = <String>[
    if (ctrl) 'Ctrl',
    if (shift) 'Shift',
    if (alt) 'Alt',
    if (meta) 'Meta',
  ];
  sb.writeln('');
  sb.writeln(
    'Key: ${info.key.isEmpty ? '(none)' : info.key}   Code: ${info.code}   '
    'KeyCode: ${info.keyCode}${modifiers.isEmpty ? '' : '   Modifiers: ${modifiers.join('+')}'}',
  );
  return TptResult(
    output: sb.toString().trimRight(),
    detail: '${info.code} (keyCode ${info.keyCode})${modifiers.isEmpty ? '' : ' with ${modifiers.join('+')}'}.',
    meta: {for (final r in rows) r[0]: r[1]},
  );
}

// ── User-Agent parser ────────────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsKeycodeInfo() => [
        _txt('key', 'Key (single character or key name)', def: 'a'),
        _bool('ctrlKey', 'Ctrl pressed'),
        _bool('shiftKey', 'Shift pressed'),
        _bool('altKey', 'Alt pressed'),
        _bool('metaKey', 'Meta pressed'),
      ];

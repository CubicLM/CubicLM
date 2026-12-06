enum RegexKind { epsilon, symbol, set, concat, alt, star, plus, optional }

class RegexNode {
  final RegexKind kind;
  final String symbol;
  final Set<String> symbols;
  final List<RegexNode> children;
  const RegexNode(
    this.kind, {
    this.symbol = '',
    this.symbols = const {},
    this.children = const [],
  });
}

/// Recursive-descent regex parser: `|`, concatenation, `* + ?`, groups,
/// character classes and the common `\d \w \s` shorthands.
class RegexParser {
  final String src;
  final Set<String> alphabet;
  final String eps;
  int _i = 0;

  RegexParser(String regex, this.alphabet, this.eps) : src = regex;

  RegexNode parse() {
    if (src.trim().isEmpty) {
      return const RegexNode(RegexKind.epsilon);
    }
    final node = _alternation();
    if (_i < src.length) {
      throw FormatException('Unexpected "${src[_i]}" at position $_i');
    }
    return node;
  }

  String get _peek => _i < src.length ? src[_i] : '';

  RegexNode _alternation() {
    final branches = <RegexNode>[_concat()];
    while (_peek == '|') {
      _i++;
      branches.add(_concat());
    }
    return branches.length == 1
        ? branches.first
        : RegexNode(RegexKind.alt, children: branches);
  }

  RegexNode _concat() {
    final parts = <RegexNode>[];
    while (_i < src.length && _peek != '|' && _peek != ')') {
      parts.add(_postfix());
    }
    if (parts.isEmpty) return const RegexNode(RegexKind.epsilon);
    return parts.length == 1
        ? parts.first
        : RegexNode(RegexKind.concat, children: parts);
  }

  RegexNode _postfix() {
    var node = _atom();
    while (_i < src.length) {
      if (_peek == '*' || _peek == '+' || _peek == '?') {
        final op = src[_i++];
        node = RegexNode(
          op == '*'
              ? RegexKind.star
              : op == '+'
                  ? RegexKind.plus
                  : RegexKind.optional,
          children: [node],
        );
        continue;
      }
      if (_peek != '{') break;
      _i++;
      final start = _i;
      while (_i < src.length && _isDigit(src[_i])) {
        _i++;
      }
      if (start == _i) {
        throw FormatException('Missing repeat count at $_i');
      }
      final min = int.parse(src.substring(start, _i));
      int? max = min;
      if (_peek == ',') {
        _i++;
        final maxStart = _i;
        while (_i < src.length && _isDigit(src[_i])) {
        _i++;
      }
        max = maxStart == _i ? null : int.parse(src.substring(maxStart, _i));
      }
      if (_peek != '}') {
        throw FormatException('Unclosed repeat at $_i');
      }
      _i++;
      if (max != null && max < min) {
        throw const FormatException('Repeat maximum is smaller than minimum');
      }
      final parts = <RegexNode>[];
      for (var i = 0; i < min; i++) {
        parts.add(node);
      }
      if (max != null) {
        for (var i = min; i < max; i++) {
          parts.add(RegexNode(RegexKind.optional, children: [node]));
        }
      } else if (min == 0) {
        parts.add(node);
        parts.last = RegexNode(RegexKind.star, children: [node]);
      }
      node = parts.isEmpty
          ? const RegexNode(RegexKind.epsilon)
          : parts.length == 1
              ? parts.first
              : RegexNode(RegexKind.concat, children: parts);
    }
    return node;
  }

  bool _isDigit(String ch) => ch.codeUnitAt(0) >= 48 && ch.codeUnitAt(0) <= 57;

  RegexNode _atom() {
    if (_i >= src.length) return const RegexNode(RegexKind.epsilon);
    final ch = src[_i++];
    switch (ch) {
      case '(':
        final inner = _alternation();
        if (_peek != ')') {
          throw FormatException('Missing ")" for group at ${_i - 1}');
        }
        _i++;
        return inner;
      case ')':
        _i--;
        return const RegexNode(RegexKind.epsilon);
      case '[':
        return _class();
      case '.':
        if (alphabet.isEmpty) alphabet.addAll('abc'.split(''));
        return RegexNode(RegexKind.set, symbols: Set.of(alphabet));
      case '\\':
        return _escape();
      case '^':
      case '\$':
        // Anchors are no-ops: automata matching is always full-string.
        return const RegexNode(RegexKind.epsilon);
      case '*':
      case '+':
      case '?':
        throw FormatException('Nothing to repeat before "$ch" at ${_i - 1}');
      default:
        alphabet.add(ch);
        return RegexNode(RegexKind.symbol, symbol: ch);
    }
  }

  RegexNode _escape() {
    if (_i >= src.length) {
      return const RegexNode(RegexKind.symbol, symbol: '\\');
    }
    final ch = src[_i++];
    switch (ch) {
      case 'd':
        return _setFrom('0123456789');
      case 'w':
        return _setFrom(
            'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_');
      case 's':
        return _setFrom(' \t\n');
      case 'D':
        return _complement('0123456789');
      case 'W':
        return _complement(
            'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_');
      case 'S':
        return _complement(' \t\n');
      case 'n':
        alphabet.add('\n');
        return const RegexNode(RegexKind.symbol, symbol: '\n');
      case 't':
        alphabet.add('\t');
        return const RegexNode(RegexKind.symbol, symbol: '\t');
      default:
        alphabet.add(ch);
        return RegexNode(RegexKind.symbol, symbol: ch);
    }
  }

  RegexNode _setFrom(String chars) {
    final set = <String>{};
    for (final c in chars.split('')) {
      if (alphabet.contains(c)) set.add(c);
    }
    if (set.isEmpty) set.addAll(chars.split('').take(10));
    alphabet.addAll(set);
    return RegexNode(RegexKind.set, symbols: set);
  }

  /// Complement of [chars] over the current alphabet. When no alphabet was
  /// supplied, seed a small mixed universe so `\D`, `\W` and `\S` stay useful.
  RegexNode _complement(String chars) {
    final excluded = chars.split('').toSet();
    if (alphabet.isEmpty) alphabet.addAll('abc'.split(''));
    final universe = <String>{...alphabet, ...excluded};
    alphabet.addAll(universe);
    return RegexNode(RegexKind.set,
        symbols: universe.where((c) => !excluded.contains(c)).toSet());
  }

  RegexNode _class() {
    final set = <String>{};
    var negate = false;
    if (_peek == '^') {
      negate = true;
      _i++;
    }
    while (_i < src.length && _peek != ']') {
      var a = src[_i++];
      if (a == '\\' && _i < src.length) a = src[_i++];
      if (_i + 1 < src.length && src[_i] == '-' && src[_i + 1] != ']') {
        _i++;
        var b = src[_i++];
        if (b == '\\' && _i < src.length) b = src[_i++];
        final from = a.codeUnitAt(0);
        final to = b.codeUnitAt(0);
        final step = to >= from ? 1 : -1;
        for (var k = from; k != to + step; k += step) {
          if (k >= 0 && k <= 0x10ffff) {
            set.add(String.fromCharCode(k));
          }
          if ((to - from).abs() > 200) break;
        }
      } else {
        set.add(a);
      }
    }
    if (_peek == ']') _i++;
    if (negate) {
      final out = alphabet.difference(set);
      set
        ..clear()
        ..addAll(out);
    }
    alphabet.addAll(set);
    if (set.isEmpty) throw const FormatException('Empty character class.');
    return RegexNode(RegexKind.set, symbols: set);
  }
}

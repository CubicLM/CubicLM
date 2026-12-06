/// Finite automaton data model used by the solver.
class Automaton {
  final Set<String> states;
  final Set<String> alphabet;
  final String start;
  final Set<String> accepting;

  /// state → symbol → target states (one target for DFA, many for NFA).
  final Map<String, Map<String, Set<String>>> transitions;
  final bool isDfa;

  const Automaton({
    required this.states,
    required this.alphabet,
    required this.start,
    required this.accepting,
    required this.transitions,
    required this.isDfa,
  });

  Set<String> targets(String state, String symbol) =>
      transitions[state]?[symbol] ?? const <String>{};

  Automaton copy() => Automaton(
        states: Set.of(states),
        alphabet: Set.of(alphabet),
        start: start,
        accepting: Set.of(accepting),
        transitions: {
          for (final e in transitions.entries)
            e.key: {for (final t in e.value.entries) t.key: Set.of(t.value)}
        },
        isDfa: isDfa,
      );

  /// Serializable text format shown/edited in the UI.
  String toText() {
    final sb = StringBuffer()
      ..writeln('# kind: ${isDfa ? 'dfa' : 'nfa'}')
      ..writeln('states: ${(states.toList()..sort()).join(',')}')
      ..writeln(
          'alphabet: ${(alphabet.where((s) => s != '\u0000').toList()..sort()).join(',')}')
      ..writeln('start: $start')
      ..writeln('accept: ${(accepting.toList()..sort()).join(',')}');
    final keys = transitions.keys.toList()..sort();
    for (final s in keys) {
      final row = transitions[s]!;
      for (final symbol in row.keys.toList()..sort()) {
        final label = symbol == '\u0000' ? 'ε' : symbol;
        sb.writeln('$s,$label -> ${(row[symbol]!.toList()..sort()).join(',')}');
      }
    }
    return sb.toString();
  }

  /// Generates Graphviz DOT format representation.
  String toDot() {
    final sb = StringBuffer()
      ..writeln('digraph finite_state_machine {')
      ..writeln('  rankdir=LR;')
      ..writeln('  size="8,5";')
      ..writeln('  node [shape = point]; __start;')
      ..writeln('  node [shape = doublecircle]; ${accepting.join(' ')};')
      ..writeln('  node [shape = circle];');
    sb.writeln('  __start -> $start;');
    for (final from in transitions.keys) {
      final row = transitions[from]!;
      for (final sym in row.keys) {
        final label = sym == '\u0000' ? 'ε' : sym;
        for (final to in row[sym]!) {
          sb.writeln('  $from -> $to [label = "$label"];');
        }
      }
    }
    sb.writeln('}');
    return sb.toString();
  }

  /// Generates LaTeX TikZ / Automata package representation.
  String toTikz() {
    final sb = StringBuffer()
      ..writeln(r'\begin{tikzpicture}[shorten >=1pt, node distance=2cm, on grid, auto]')
      ..writeln('  \\node[state, initial${accepting.contains(start) ? ', accepting' : ''}] (s_$start) {\$$start\$};');
    for (final s in states.where((st) => st != start)) {
      final acceptStr = accepting.contains(s) ? ', accepting' : '';
      sb.writeln('  \\node[state$acceptStr] (s_$s) [right of=s_$start] {\$$s\$};');
    }
    sb.writeln(r'  \path[->, thick]');
    for (final from in transitions.keys) {
      final row = transitions[from]!;
      for (final sym in row.keys) {
        final label = sym == '\u0000' ? r'\varepsilon' : sym;
        for (final to in row[sym]!) {
          sb.writeln('    (s_$from) edge [above] node {\$$label\$} (s_$to)');
        }
      }
    }
    sb.writeln(';');
    sb.writeln(r'\end{tikzpicture}');
    return sb.toString();
  }

  /// Parses the exact format emitted by [toText]. Commas separate symbols
  /// inside list fields; a line `q0,0 -> q1 q2` adds two transitions.
  static Automaton fromText(String text, {bool forceDfa = false}) {
    final states = <String>{};
    final alphabet = <String>{};
    var start = '';
    final accepting = <String>{};
    final transitions = <String, Map<String, Set<String>>>{};
    var isDfa = forceDfa;
    for (final raw in text.split('\n')) {
      final line = raw.trim();
      if (line.isEmpty) continue;
      if (line.startsWith('#')) {
        final kind = RegExp(r'^#\s*kind\s*:\s*(\S+)').firstMatch(line)?[1];
        if (kind != null && !forceDfa) {
          isDfa = kind.toLowerCase() == 'dfa' || kind == 'true';
        }
        continue;
      }
      if (line.contains('->')) {
        final parts = line.split('->');
        final left = parts[0].trim();
        final targets = parts.sublist(1).join('->').trim();
        final comma = left.indexOf(',');
        if (comma < 0) continue;
        final from = left.substring(0, comma).trim();
        var symbol = left.substring(comma + 1).trim();
        if (symbol == 'ε' || symbol == 'e' || symbol == 'eps') {
          symbol = '\u0000';
        }
        if (symbol.isEmpty) continue;
        final tos = targets
            .replaceAll(RegExp(r'[\[\]{}()]'), ' ')
            .split(RegExp(r'[,\s]+'))
            .where((s) => s.isNotEmpty)
            .toList();
        if (tos.isEmpty) continue;
        states.add(from);
        states.addAll(tos);
        if (symbol != '\u0000') alphabet.add(symbol);
        final row =
            transitions.putIfAbsent(from, () => <String, Set<String>>{});
        row.putIfAbsent(symbol, () => <String>{}).addAll(tos);
        if (tos.length > 1) isDfa = false;
        continue;
      }
      final colon = line.indexOf(':');
      if (colon < 0) continue;
      final key = line.substring(0, colon).trim().toLowerCase();
      final values = line
          .substring(colon + 1)
          .trim()
          .split(',')
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList();
      switch (key) {
        case 'kind':
          isDfa = values.first == 'dfa' || values.first == 'true';
        case 'states':
          states.addAll(values);
        case 'alphabet':
          alphabet.addAll(values);
        case 'start':
          if (values.isNotEmpty) start = values.first;
        case 'accept':
        case 'accepting':
          accepting.addAll(values);
      }
    }
    if (states.isEmpty) throw const FormatException('No states were defined.');
    if (start.isEmpty || !states.contains(start)) {
      throw const FormatException('Set a valid start state.');
    }
    final a = Automaton(
      states: states,
      alphabet: alphabet,
      start: start,
      accepting: accepting.intersection(states),
      transitions: transitions,
      isDfa: forceDfa || isDfa,
    );
    if (a.isDfa) {
      for (final row in transitions.values) {
        for (final t in row.values) {
          if (t.length > 1) {
            return Automaton(
              states: states,
              alphabet: alphabet,
              start: start,
              accepting: a.accepting,
              transitions: transitions,
              isDfa: false,
            );
          }
        }
      }
    }
    return a;
  }

  static Automaton sampleDfa() => const Automaton(
        states: {'q0', 'q1', 'q2'},
        alphabet: {'0', '1'},
        start: 'q0',
        accepting: {'q2'},
        transitions: {
          'q0': {
            '0': {'q0'},
            '1': {'q1'}
          },
          'q1': {
            '0': {'q0'},
            '1': {'q2'}
          },
          'q2': {
            '0': {'q2'},
            '1': {'q2'}
          },
        },
        isDfa: true,
      );

  static Automaton sampleNfa() => const Automaton(
        states: {'q0', 'q1', 'q2'},
        alphabet: {'0', '1'},
        start: 'q0',
        accepting: {'q2'},
        transitions: {
          'q0': {
            '0': {'q0', 'q1'},
            '1': {'q1'}
          },
          'q1': {
            '0': {'q2'},
            '\u0000': {'q2'}
          },
          'q2': {
            '1': {'q2'}
          },
        },
        isDfa: false,
      );
}

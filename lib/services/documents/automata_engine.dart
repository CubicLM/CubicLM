import 'automata_types.dart';
import 'regex_parser.dart';

/// DFA/NFA algorithms: subset construction, minimization and simulation.
class AutomataEngine {
  AutomataEngine._();

  static const eps = '\u0000';

  static Set<String> eClosure(Automaton a, Iterable<String> states) {
    final seen = <String>{...states};
    final stack = [...states];
    while (stack.isNotEmpty) {
      final s = stack.removeLast();
      for (final t in a.targets(s, eps)) {
        if (seen.add(t)) stack.add(t);
      }
    }
    return seen;
  }

  /// NFA → DFA via subset construction.
  static Automaton toDfa(Automaton nfa) {
    final start = eClosure(nfa, {nfa.start});
    final subsets = <String, Set<String>>{};
    final queue = <Set<String>>[start];
    final nameOf = <String, String>{};
    subsets[_key(start)] = start;
    nameOf[_key(start)] = 'A';

    final transitions = <String, Map<String, Set<String>>>{};
    while (queue.isNotEmpty) {
      final set = queue.removeAt(0);
      final from = nameOf[_key(set)]!;
      final row = <String, Set<String>>{};
      for (final symbol in nfa.alphabet) {
        if (symbol == eps) continue;
        final moved = <String>{};
        for (final s in set) {
          moved.addAll(nfa.targets(s, symbol));
        }
        if (moved.isEmpty) continue;
        final next = eClosure(nfa, moved);
        final key = _key(next);
        if (!subsets.containsKey(key)) {
          subsets[key] = next;
          nameOf[key] = _stateName(subsets.length - 1);
          queue.add(next);
        }
        row[symbol] = {nameOf[key]!};
      }
      transitions[from] = row;
    }
    final accepting = <String>{};
    for (final entry in subsets.entries) {
      if (entry.value.any(nfa.accepting.contains)) {
        accepting.add(nameOf[entry.key]!);
      }
    }
    return Automaton(
      states: nameOf.values.toSet(),
      alphabet: nfa.alphabet.where((s) => s != eps).toSet(),
      start: 'A',
      accepting: accepting,
      transitions: transitions,
      isDfa: true,
    );
  }

  static String _key(Set<String> s) => (s.toList()..sort()).join(',');

  static String _stateName(int i) {
    var n = i;
    final chars = <String>[];
    do {
      chars.insert(0, String.fromCharCode(0x41 + (n % 26)));
      n = n ~/ 26 - 1;
    } while (n >= 0);
    return chars.join();
  }

  /// Moore-style partition refinement (reachable states only).
  static Automaton minimize(Automaton dfa) {
    // 1. Drop unreachable states.
    final reachable = <String>{dfa.start};
    final stack = [dfa.start];
    while (stack.isNotEmpty) {
      final s = stack.removeLast();
      for (final targets in dfa.transitions[s]?.values ?? <Set<String>>[]) {
        for (final t in targets) {
          if (reachable.add(t)) stack.add(t);
        }
      }
    }
    final states = reachable.toList()..sort();
    // 2. Initial partition: accept / reject.
    var groups = <String, int>{};
    for (final s in states) {
      groups[s] = dfa.accepting.contains(s) ? 1 : 0;
    }
    while (true) {
      final keys = <String, String>{};
      for (final s in states) {
        final sig = StringBuffer('${groups[s]}|');
        for (final symbol in dfa.alphabet) {
          final t = dfa.targets(s, symbol);
          if (t.isEmpty) {
            sig.write('$symbol:-;');
          } else {
            sig.write('$symbol:${groups[t.first]};');
          }
        }
        keys[s] = sig.toString();
      }
      final distinct = keys.values.toSet().toList()..sort();
      final next = <String, int>{
        for (final s in states) s: distinct.indexOf(keys[s]!)
      };
      if (_samePartition(groups, next)) break;
      groups = next;
    }
    // 3. Rebuild with one state per final group.
    final classes = <int, List<String>>{};
    for (final s in states) {
      (classes[groups[s]!] ??= <String>[]).add(s);
    }
    final sorted = classes.keys.toList()..sort();
    final newName = <int, String>{
      for (var i = 0; i < sorted.length; i++) sorted[i]: 'S$i'
    };
    final transitions = <String, Map<String, Set<String>>>{};
    final accepting = <String>{};
    for (final cls in sorted) {
      final name = newName[cls]!;
      final members = classes[cls]!;
      if (members.any(dfa.accepting.contains)) accepting.add(name);
      final row = <String, Set<String>>{};
      for (final symbol in dfa.alphabet) {
        final target = dfa.targets(members.first, symbol);
        if (target.isEmpty) continue;
        final tcls = groups[target.first]!;
        row[symbol] = {newName[tcls]!};
      }
      transitions[name] = row;
    }
    return Automaton(
      states: newName.values.toSet(),
      alphabet: dfa.alphabet,
      start: newName[groups[dfa.start]]!,
      accepting: accepting,
      transitions: transitions,
      isDfa: true,
    );
  }

  static bool _samePartition(Map<String, int> a, Map<String, int> b) {
    final keys = a.keys.toList();
    for (final x in keys) {
      for (final y in keys) {
        if ((a[x] == a[y]) != (b[x] == b[y])) return false;
      }
    }
    return true;
  }

  /// Step-by-step simulation. Returns the final state and every visited set.
  static ({bool accepted, List<String> trace}) run(
    Automaton a,
    String input, {
    bool detectEpsilonCycles = true,
  }) {
    final trace = <String>[];
    var current = a.isDfa ? {a.start} : eClosure(a, {a.start});
    trace.add((current.toList()..sort()).join(','));
    for (final ch in input.split('')) {
      if (ch == eps) continue;
      final moved = <String>{};
      for (final s in current) {
        moved.addAll(a.targets(s, ch));
      }
      current = a.isDfa ? moved : eClosure(a, moved);
      trace.add(current.isEmpty ? '∅' : (current.toList()..sort()).join(','));
      if (current.isEmpty) break;
    }
    final accepted = current.any(a.accepting.contains);
    return (accepted: accepted, trace: trace);
  }

  /// Regex → ε-NFA (Thompson construction).
  static Automaton fromRegex(String regex, Set<String> alphabet) {
    final parser = RegexParser(regex, alphabet, eps);
    final ast = parser.parse();
    var counter = 0;
    String fresh() => 'q${counter++}';
    final trans = <String, Map<String, Set<String>>>{};
    final states = <String>{};

    void add(String from, String sym, String to) {
      states.add(from);
      states.add(to);
      ((trans[from] ??= <String, Set<String>>{})[sym] ??= <String>{}).add(to);
    }

    // Thompson construction with explicit fragment ends: each build returns
    // a fragment (start, end) pair stored here.
    final ends = <String, String>{};
    String buildF(RegexNode node) {
      String linkEnd(String start, String end) {
        ends[start] = end;
        return start;
      }

      switch (node.kind) {
        case RegexKind.epsilon:
          final a = fresh();
          final b = fresh();
          add(a, eps, b);
          return linkEnd(a, b);
        case RegexKind.symbol:
        case RegexKind.set:
          final a = fresh();
          final b = fresh();
          for (final sym
              in node.kind == RegexKind.symbol ? [node.symbol] : node.symbols) {
            add(a, sym, b);
          }
          return linkEnd(a, b);
        case RegexKind.concat:
          String? first;
          String? lastEnd;
          for (final child in node.children) {
            final s = buildF(child);
            if (first == null) {
              first = s;
            } else {
              add(lastEnd!, eps, s);
            }
            lastEnd = ends[s]!;
          }
          if (first == null) {
            final a = fresh();
            final b = fresh();
            add(a, eps, b);
            return linkEnd(a, b);
          }
          return linkEnd(first, lastEnd!);
        case RegexKind.alt:
          final a = fresh();
          final b = fresh();
          for (final child in node.children) {
            final s = buildF(child);
            add(a, eps, s);
            add(ends[s]!, eps, b);
          }
          return linkEnd(a, b);
        case RegexKind.star:
          final a = fresh();
          final b = fresh();
          final s = buildF(node.children.first);
          add(a, eps, s);
          add(a, eps, b);
          add(ends[s]!, eps, s);
          add(ends[s]!, eps, b);
          return linkEnd(a, b);
        case RegexKind.plus:
          final a = fresh();
          final s = buildF(node.children.first);
          add(a, eps, s);
          add(ends[s]!, eps, s);
          return linkEnd(a, ends[s]!);
        case RegexKind.optional:
          final a = fresh();
          final b = fresh();
          final s = buildF(node.children.first);
          add(a, eps, s);
          add(a, eps, b);
          add(ends[s]!, eps, b);
          return linkEnd(a, b);
      }
    }

    final start = buildF(ast);
    final accept = ends[start]!;
    return Automaton(
      states: states,
      alphabet: alphabet..add(eps),
      start: start,
      accepting: {accept},
      transitions: trans,
      isDfa: false,
    );
  }

  /// Simple layered graph layout for the visualizer.
  static Map<String, ({double x, double y})> layout(Automaton a) {
    final depth = <String, int>{a.start: 0};
    final queue = <String>[a.start];
    while (queue.isNotEmpty) {
      final s = queue.removeAt(0);
      final d = depth[s] ?? 0;
      for (final targets in a.transitions[s]?.values ?? <Set<String>>[]) {
        for (final t in targets) {
          if (!depth.containsKey(t)) {
            depth[t] = d + 1;
            queue.add(t);
          }
        }
      }
    }
    for (final s in a.states) {
      depth.putIfAbsent(s, () => 0);
    }
    final byDepth = <int, List<String>>{};
    for (final e in depth.entries) {
      (byDepth[e.value] ??= <String>[]).add(e.key);
    }
    final out = <String, ({double x, double y})>{};
    for (final e in byDepth.entries) {
      final names = e.value..sort();
      for (var i = 0; i < names.length; i++) {
        out[names[i]] = (
          x: 80.0 + e.key * 170.0,
          y: 90.0 + (i - (names.length - 1) / 2.0) * 110.0
        );
      }
    }
    return out;
  }
}

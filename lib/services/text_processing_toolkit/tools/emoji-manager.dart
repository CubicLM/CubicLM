part of '../../text_processing_toolkit_service.dart';

/// Emoji Manager — tool implementation (emoji-manager).

TptResult _advEmojiManager(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final mode = _s(v, 'mode', 'detect');
  final replacement = _s(v, 'replacement');
  final target = _s(v, 'targetEmoji').trim();
  final clusters = _advEmojiClusters(input);
  switch (mode) {
    case 'remove':
      var out = input;
      for (final c in clusters.toSet()) {
        out = out.replaceAll(c, '');
      }
      return TptResult(
        output: out,
        detail: 'Removed ${clusters.length} emoji occurrence${clusters.length == 1 ? '' : 's'}.',
        meta: {'count': clusters.length},
      );
    case 'replace':
      var out = target.isEmpty ? input : input.split(target).join(replacement);
      if (target.isEmpty) {
        for (final c in clusters.toSet()) {
          out = out.replaceAll(c, replacement);
        }
      }
      return TptResult(
        output: out,
        detail: target.isEmpty
            ? 'Replaced emojis with "${replacement.isEmpty ? '(nothing)' : replacement}".'
            : 'Replaced "$target" with "${replacement.isEmpty ? '(nothing)' : replacement}".',
        meta: {'count': clusters.length},
      );
    case 'extract':
      final seen = <String>{};
      final unique = <String>[];
      for (final c in clusters) {
        if (seen.add(c)) unique.add(c);
      }
      return TptResult(
        output: unique.join(' '),
        detail: 'Extracted ${unique.length} unique emoji${unique.length == 1 ? '' : 's'} (${clusters.length} total occurrences).',
        meta: {'count': clusters.length, 'unique': unique.length, 'emojis': unique},
      );
    default:
      final counts = <String, int>{};
      for (final c in clusters) {
        counts[c] = (counts[c] ?? 0) + 1;
      }
      final sb = StringBuffer();
      if (counts.isEmpty) {
        sb.writeln('No emojis detected in the text.');
      } else {
        sb.writeln('EMOJI DETECTION — ${clusters.length} emoji occurrence${clusters.length == 1 ? '' : 's'}, ${counts.length} unique:');
        sb.writeln('─' * 56);
        final entries = counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
        for (final e in entries) {
          sb.writeln('${e.key.padRight(8)} ×${e.value}');
        }
      }
      return TptResult(
        output: sb.toString().trimRight(),
        detail: counts.isEmpty
            ? 'No emojis found.'
            : '${clusters.length} emoji occurrence${clusters.length == 1 ? '' : 's'} (${counts.length} unique).',
        meta: {'count': clusters.length, 'unique': counts.length, 'emojis': counts},
      );
  }
}

// ── ASCII banner ─────────────────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsEmojiManager() => [
        _mult('input', 'Input', def: 'Hello 👋 world 🌍! Coding 😀 is fun 🎉🎉'),
        _choice('mode', 'Mode', 'detect|remove|extract|replace', def: 'detect'),
        _txt('replacement', 'Replace emoji with', def: ''),
        _txt('targetEmoji', 'Specific emoji (optional)'),
      ];

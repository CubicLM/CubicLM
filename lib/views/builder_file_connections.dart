/// CubicWeb Builder — file badges + Connected-files bar
/// (outgoing/incoming reference resolution).
part of 'agent_ide_view.dart';

extension _AgentIdeFileConnections on _AgentIdeViewState {
  Widget _fileBadge(String path, {double size = 16}) {
    final p = path.toLowerCase();
    FrameworkIcon? brand;
    String? letters;
    Color? badgeColor;
    if (p.endsWith('package-lock.json') || p.endsWith('package.json')) {
      brand = const FrameworkIcon(SimpleIcons.npm, Color(0xFFCB3837));
    } else if (p.endsWith('.vue')) {
      brand = frameworkIcons['Vue 3'];
    } else if (p.endsWith('.svelte')) {
      brand = frameworkIcons['SvelteKit'];
    } else if (p.endsWith('.astro')) {
      brand = frameworkIcons['Astro'];
    } else if (p.endsWith('.php')) {
      brand = frameworkIcons['PHP'];
    } else if (p.endsWith('.py')) {
      brand = frameworkIcons['Python (Flask)'];
    } else if (p.endsWith('.jsx') || p.endsWith('.tsx')) {
      brand = const FrameworkIcon(SimpleIcons.react, Color(0xFF61DAFB));
    } else if (p.endsWith('.html') || p.endsWith('.htm') || p.endsWith('.xhtml')) {
      brand = frameworkIcons['Single HTML'];
    } else if (p.endsWith('.css') || p.endsWith('.scss')) {
      brand = const FrameworkIcon(SimpleIcons.css, Color(0xFF1572B6));
    } else if (p.endsWith('.js') || p.endsWith('.mjs') || p.endsWith('.cjs')) {
      brand = frameworkIcons['HTML + CSS + JS'];
    } else if (p.endsWith('.ts') || p.endsWith('.mts') || p.endsWith('.cts')) {
      letters = 'TS';
      badgeColor = const Color(0xFF3178C6);
    } else if (p.endsWith('.json')) {
      letters = '{}';
      badgeColor = const Color(0xFFCB9206);
    } else if (p.endsWith('.md') || p.endsWith('.markdown')) {
      letters = 'M↓';
      badgeColor = const Color(0xFF6B7280);
    } else if (p.endsWith('.dart')) {
      brand = const FrameworkIcon(SimpleIcons.dart, Color(0xFF0175C2));
    }
    if (brand != null) {
      return Icon(brand.icon, size: size, color: brand.color);
    }
    if (letters != null) {
      return Container(
        width: size + 2,
        height: size + 2,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: badgeColor,
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(letters,
            style: TextStyle(
                color: Colors.white,
                fontSize: size * 0.52,
                fontWeight: FontWeight.w800,
                height: 1)),
      );
    }
    return Icon(_iconFor(path), size: size, color: Dt.accent);
  }

  List<String> _allFilePaths() {
    final out = [...c.files];
    for (final k in c.streamingFiles.keys) {
      if (!out.contains(k)) out.add(k);
    }
    return out;
  }

  /// Local files referenced from [fromPath]'s content (imports,
  /// src/href, css url()). Resolution mirrors the template audit.
  List<String> _refsIn(String fromPath, String content, List<String> all) {
    final refs = <String>{};
    final dir = fromPath.contains('/')
        ? fromPath.substring(0, fromPath.lastIndexOf('/'))
        : '';
    void consider(String raw) {
      var r = raw.split('?').first.split('#').first.trim();
      if (r.isEmpty ||
          r.startsWith('http') ||
          r.startsWith('data:') ||
          r.startsWith('#')) {
        return;
      }
      if (r.startsWith('/')) r = r.substring(1);
      final parts = <String>[];
      for (final seg in (dir.isEmpty ? r : '$dir/$r').split('/')) {
        if (seg.isEmpty || seg == '.') continue;
        if (seg == '..') {
          if (parts.isNotEmpty) parts.removeLast();
          continue;
        }
        parts.add(seg);
      }
      final base = parts.join('/');
      const exts = ['', '.js', '.jsx', '.ts', '.tsx', '.vue', '.svelte', '.css', '.json'];
      for (final e in exts) {
        final cand = '$base$e';
        if (cand != fromPath && all.contains(cand)) {
          refs.add(cand);
          return;
        }
      }
      for (final e in exts) {
        final cand = '$base/index$e';
        if (all.contains(cand)) {
          refs.add(cand);
          return;
        }
      }
    }

    for (final m in RegExp(r'''(?:from\s+|import\s+|require\()['"]([^'"]+)['"]''')
        .allMatches(content)) {
      consider(m.group(1)!);
    }
    for (final m in RegExp(r'''(?:src|href)=["']([^"']+)["']''')
        .allMatches(content)) {
      consider(m.group(1)!);
    }
    for (final m in RegExp(r'''url\(([^)]+)\)''').allMatches(content)) {
      consider(m.group(1)!.replaceAll("'", '').replaceAll('"', '').trim());
    }
    return refs.toList();
  }

  Future<List<String>> _incomingRefs(String target, List<String> all) async {
    final out = <String>[];
    var scanned = 0;
    for (final p in all) {
      if (p == target || scanned++ > 40) continue;
      if (p.endsWith('package-lock.json')) continue;
      try {
        final content = await c.readFile(p);
        if (content != null && _refsIn(p, content, all).contains(target)) {
          out.add(p);
        }
      } catch (_) {}
    }
    return out;
  }

  /// "Connected files" strip under the editor: outgoing references
  /// (accent chips) and incoming references (grey chips). Tap to open.
  Widget _connectionsBar(
      BuildContext context, bool isDark, String path, String content) {
    final all = _allFilePaths();
    final outgoing = _refsIn(path, content, all);
    return FutureBuilder<List<String>>(
      key: ValueKey('conn-$path-${c.revision.value}'),
      future: _incomingRefs(path, all),
      builder: (_, snap) {
        final incoming = snap.data ?? const <String>[];
        if (outgoing.isEmpty && incoming.isEmpty) {
          return const SizedBox.shrink();
        }
        Widget chip(String p, bool isOut) {
          final dir = p.contains('/')
              ? p.substring(0, p.lastIndexOf('/'))
              : '';
          return InkWell(
            onTap: () => _openFileTab(p),
            borderRadius: BorderRadius.circular(999),
            child: Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: isOut
                    ? Dt.accent.withValues(alpha: 0.12)
                    : (isDark ? Colors.white.withValues(alpha: 0.05) : const Color(0xFFF3F4F6)),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                    color: isOut
                        ? Dt.accent.withValues(alpha: 0.45)
                        : (isDark ? Colors.white10 : Dt.hairline)),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                _fileBadge(p, size: 14),
                const SizedBox(width: 6),
                Text(p.split('/').last,
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 11.5, fontWeight: FontWeight.w700)),
                if (dir.isNotEmpty)
                  Text(' · $dir',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 10,
                          color: Theme.of(context).hintColor)),
              ]),
            ),
          );
        }

        return Container(
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: isDark ? AppColors.surface : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
                color: isDark ? Colors.white10 : Dt.hairline),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 5, right: 10),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(LucideIcons.link2,
                      size: 13, color: Dt.accent.withValues(alpha: 0.8)),
                  const SizedBox(width: 5),
                  Text('Connected',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Theme.of(context).hintColor)),
                ]),
              ),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: [
                    for (final p in outgoing) chip(p, true),
                    for (final p in incoming) chip(p, false),
                  ]),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

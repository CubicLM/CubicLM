/// CubicWeb Builder — Chat widgets (_CodeBlockBuilder, thinking
/// dots). Shared markdown helpers for chat messages.
part of 'agent_ide_view.dart';

/// Code-block renderer with inline actions: Copy / Insert to file / Run
/// (Run only for shell-ish languages, where pasting into the terminal
/// actually makes sense).
class _CodeBlockBuilder extends MarkdownElementBuilder {
  final bool isDark;
  final void Function(String code) onCopy;
  final void Function(String code) onInsert;
  final void Function(String code) onRun;
  _CodeBlockBuilder({
    required this.isDark,
    required this.onCopy,
    required this.onInsert,
    required this.onRun,
  });

  @override
  Widget visitElementAfter(md.Element element, TextStyle? preferredStyle) {
    final code = element.textContent.trim();
    String? lang;
    for (final child in element.children ?? const <md.Node>[]) {
      if (child is md.Element) {
        final cls = child.attributes['class'] ?? '';
        if (cls.startsWith('language-')) {
          lang = cls.substring('language-'.length);
        }
        break;
      }
    }
    const runnableLangs = {
      'shell',
      'bash',
      'sh',
      'zsh',
      'terminal',
      'console',
      'powershell',
      'pwsh',
      'cmd',
      'bat',
    };
    final runnable =
        lang != null && runnableLangs.contains(lang.toLowerCase());
    final extHint = (lang != null && lang.isNotEmpty) ? 'snippet.$lang' : 'snippet.txt';
    final tokens = highlight(
      code,
      extHint,
      isDark: true,
      palette: const SyntaxPalette(true),
    );
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.black.withValues(alpha: 0.38)
            : const Color(0xFF1E1E2E),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Text(lang?.isNotEmpty == true ? lang! : 'code',
                  style: GoogleFonts.firaCode(
                      fontSize: 10, color: Colors.white54)),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    _btn(LucideIcons.copy, 'Copy', () => onCopy(code)),
                    _btn(LucideIcons.filePlus, 'Insert', () => onInsert(code)),
                    if (runnable)
                      _btn(LucideIcons.terminal, 'Run', () => onRun(code)),
                  ]),
                ),
              ),
            ),
          ]),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 2, 12, 12),
              child: SelectableText.rich(
                buildHighlightedSpan(tokens, fontSize: 12),
                style: GoogleFonts.firaCode(
                  fontSize: 12,
                  height: 1.45,
                  color: const Color(0xFFE2E8F0),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _btn(IconData icon, String label, VoidCallback onTap) {
    return TextButton.icon(
      style: TextButton.styleFrom(
        visualDensity: VisualDensity.compact,
        foregroundColor: Colors.white70,
        padding: const EdgeInsets.symmetric(horizontal: 6),
      ),
      icon: Icon(icon, size: 13),
      label: Text(label,
          style: GoogleFonts.plusJakartaSans(
              fontSize: 11, color: Colors.white70)),
      onPressed: onTap,
    );
  }
}

/// Animated thinking dots for the live progress pill — pulses while the
/// model plans/streams so the wait reads as alive, not frozen.
class _ThinkingDots extends StatefulWidget {
  const _ThinkingDots();

  @override
  State<_ThinkingDots> createState() => _ThinkingDotsState();
}

class _ThinkingDotsState extends State<_ThinkingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl.view,
      builder: (_, __) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++) ...[
              if (i > 0) const SizedBox(width: 3),
              Opacity(
                opacity: _pulse(i),
                child: Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: Dt.accent,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  double _pulse(int i) {
    // Triangular wave travelling across the three dots.
    final phase = (_ctrl.value * 3 - i) % 3;
    final tri = phase < 1.5 ? phase / 1.5 : (3 - phase) / 1.5;
    return 0.25 + 0.75 * tri.clamp(0.0, 1.0);
  }
}

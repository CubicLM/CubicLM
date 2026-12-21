part of 'thinking_orb.dart';

class _ShimmerLabel extends StatefulWidget {
  const _ShimmerLabel({super.key, required this.text, required this.isDark});

  final String text;
  final bool isDark;

  @override
  State<_ShimmerLabel> createState() => _ShimmerLabelState();
}

class _ShimmerLabelState extends State<_ShimmerLabel>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 2000))
      ..repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 280),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, anim) => FadeTransition(
        opacity: anim,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.92, end: 1.0).animate(
            CurvedAnimation(parent: anim, curve: Curves.easeOutCubic),
          ),
          child: child,
        ),
      ),
      child: _shimmerText(),
    );
  }

  Widget _shimmerText() {
    // Crisp, always-visible base — no blur, just a subtle highlight sweep.
    final base = widget.isDark
        ? Colors.white.withValues(alpha: 0.88)
        : const Color(0xFF2D2520).withValues(alpha: 0.82);
    final highlight =
        widget.isDark ? Colors.white : const Color(0xFF2D2520);

    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        final t = _c.value;
        return ShaderMask(
          shaderCallback: (bounds) {
            final dx = 1.6 - 3.2 * t;
            return LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                base,
                base,
                highlight,
                base,
                base,
              ],
              stops: [
                (dx - 0.35).clamp(0.0, 1.0),
                (dx - 0.12).clamp(0.0, 1.0),
                dx.clamp(0.0, 1.0),
                (dx + 0.12).clamp(0.0, 1.0),
                (dx + 0.35).clamp(0.0, 1.0),
              ],
            ).createShader(bounds);
          },
          blendMode: BlendMode.srcIn,
          child: child,
        );
      },
      child: Text(widget.text,
          key: ValueKey(widget.text),
          style: GoogleFonts.plusJakartaSans(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
              color: base)),
    );
  }
}

// ── States ──

enum OrbState {
  working,
  searching,
  solving,
  listening,
  connecting,
  weaving,
  composing,
  breathing,
  shaping,
  coding,
  summarizing,
}

extension OrbStateLabel on OrbState {
  String get label => switch (this) {
        OrbState.working => 'Working',
        OrbState.searching => 'Searching',
        OrbState.solving => 'Solving',
        OrbState.listening => 'Listening',
        OrbState.connecting => 'Connecting',
        OrbState.weaving => 'Weaving',
        OrbState.composing => 'Composing',
        OrbState.breathing => 'Thinking',
        OrbState.shaping => 'Shaping',
        OrbState.coding => 'Coding',
        OrbState.summarizing => 'Summarizing',
      };

  String get description => switch (this) {
        OrbState.working => 'Orbit rings with bright movers',
        OrbState.searching => 'Globe with a scanning belt',
        OrbState.solving => 'Rubik-style layer scramble',
        OrbState.listening => 'Sine wave ripples',
        OrbState.connecting => 'Node network signal hops',
        OrbState.weaving => 'Three pole-to-pole strands',
        OrbState.composing => 'Flowing ribbon bands',
        OrbState.breathing => 'Concentric ripples',
        OrbState.shaping => 'Circle, triangle, square morph',
        OrbState.coding => 'Digital orbit rings',
        OrbState.summarizing => 'Weaving strands',
      };
}

/// Parses a stored selection ('random' | OrbState name) → fixed state,
/// or null for the random shuffle.
OrbState? orbStateFromName(String? value) {
  if (value == null || value.isEmpty || value == 'random') return null;
  for (final s in OrbState.values) {
    if (s.name == value) return s;
  }
  return null;
}

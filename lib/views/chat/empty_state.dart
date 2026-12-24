import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../controllers/chat_controller.dart';
import '../../controllers/home_controller.dart';
import '../../controllers/model_controller.dart';
import '../../controllers/profile_controller.dart';
import '../../controllers/settings_controller.dart';
import '../../core/colors.dart';
import '../../theme/design_tokens.dart';
import '../../utils/greetings.dart';
import '../settings/chat_anims/chat_cube_animation.dart';
import '../settings/chat_anims/chat_liquid_animation.dart';
import '../settings/chat_anims/chat_shimmer_animation.dart';
import 'demo_prompts.dart';

/// Empty state + suggestion cards.
/// Extracted from views/chat_view.dart.

ChatController get _c => Get.find<ChatController>();

Widget emptyState(BuildContext context, bool isDark) {
  return Center(
      child: SingleChildScrollView(
    padding: const EdgeInsets.all(32),
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      // Branding animation picked in Personalize → Chat animation.
      // Each option lives in its own file under settings/chat_anims/.
      Obx(() {
        final sel = Get.find<SettingsController>().chatAnimation.value;
        switch (sel) {
          case 'cube3d':
            return const ChatCubeAnimation();
          case 'liquid_wave':
            return const ChatLiquidAnimation();
          case 'shimmer':
          default:
            return ChatShimmerAnimation(isDark: isDark);
        }
      }),
      const SizedBox(height: 20),
      Obx(() {
        String name = '';
        try {
          name = Get.find<ProfileController>().name.value;
        } catch (_) {}
        final now = DateTime.now();
        final seg = segmentFor(now);
        final lines = greetingsNow(name, now);
        final label = seg.name;
        // Stable key per (name, segment): parent rebuilds must never
        // recreate this state, or the typewriter restarts every frame.
        final greetingStyle = appFont(
            fontSize: 30,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.7,
            height: 1.18,
            color: Colors.white);
        return TypedGreeting(
          key: ValueKey('$name-$label'),
          lines: lines,
          debugLabel: label,
          style: greetingStyle,
        );
      }),
      const SizedBox(height: 8),
      Text('chat_empty_subtitle'.tr,
          textAlign: TextAlign.center,
          style: appFont(
              fontSize: 15,
              color: isDark
                  ? const Color(0xFF9AA0A6)
                  : const Color(0xFF5F6368),
              fontWeight: FontWeight.w400)),
      const SizedBox(height: 36),
      Obx(() {
        final settings = Get.find<SettingsController>();
        final models = Get.find<ModelController>();
        final isLocal = settings.inferenceMode.value == 'local';
        if (isLocal && models.downloadedCount == 0) {
          // Compact banner — same card language as suggestionCard
          // (paper surface, hairline border, icon chip) so it sits
          // quietly in the empty state instead of dominating it.
          return Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.05)
                    : Colors.black.withValues(alpha: 0.05),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                )
              ],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.warning.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.cloud_download_rounded,
                      color: AppColors.warning, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('chat_no_local_models_title'.tr,
                          style: appFont(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              height: 1.3,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurface)),
                      const SizedBox(height: 4),
                      Text('chat_no_local_models_desc'.tr,
                          style: appFont(
                              fontSize: 12.5,
                              color: Theme.of(context).hintColor,
                              height: 1.45)),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: () =>
                            Get.find<HomeController>().changeTab(1),
                        icon: const Icon(Icons.arrow_right_alt_rounded,
                            size: 16),
                        label: Text('chat_go_to_hub'.tr,
                            style: appFont(
                                fontSize: 13,
                                fontWeight: FontWeight.w700)),
                        style: FilledButton.styleFrom(
                            backgroundColor: Dt.accent,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 10),
                            minimumSize: Size.zero,
                            tapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                            shape: RoundedRectangleBorder(
                                borderRadius:
                                    BorderRadius.circular(14))),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }
        return _RotatingPromptChips(isDark: isDark);
      }),
    ]),
  ));
}

/// Displays 4 chips picked randomly from the 200-prompt pool. Every 10 seconds
/// a single randomly chosen slot (never the same slot twice in a row, never
/// serial) smoothly fades out and fades back in with an unused prompt.
class _RotatingPromptChips extends StatefulWidget {
  final bool isDark;
  const _RotatingPromptChips({required this.isDark});

  @override
  State<_RotatingPromptChips> createState() => _RotatingPromptChipsState();
}

class _RotatingPromptChipsState extends State<_RotatingPromptChips> {
  static const int _visibleCount = 4;
  static const Duration _swapInterval = Duration(seconds: 10);

  final Random _rng = Random();
  late final List<int> _slotIndices;
  final List<int> _recentHistory = <int>[];
  Timer? _timer;
  int _lastSlot = -1;

  @override
  void initState() {
    super.initState();
    _slotIndices = _pickInitialIndices();
    _recentHistory.addAll(_slotIndices);
    _timer = Timer.periodic(_swapInterval, (_) => _swapOneRandomSlot());
  }

  List<int> _pickInitialIndices() {
    // ignore: prefer_const_declarations
    final total = kDemoPrompts.length;
    final picked = <int>[];
    while (picked.length < _visibleCount && picked.length < total) {
      final idx = _rng.nextInt(total);
      if (!picked.contains(idx)) picked.add(idx);
    }
    return picked;
  }

  int _pickNextPromptIndex() {
    // ignore: prefer_const_declarations
    final total = kDemoPrompts.length;
    // Try to pick a prompt that is neither currently shown nor recently shown.
    for (var attempt = 0; attempt < 24; attempt++) {
      final idx = _rng.nextInt(total);
      if (!_slotIndices.contains(idx) && !_recentHistory.contains(idx)) {
        return idx;
      }
    }
    // Fallback: any prompt not currently visible.
    for (var attempt = 0; attempt < 50; attempt++) {
      final idx = _rng.nextInt(total);
      if (!_slotIndices.contains(idx)) return idx;
    }
    return _rng.nextInt(total);
  }

  void _swapOneRandomSlot() {
    if (!mounted || kDemoPrompts.length <= _visibleCount) return;
    if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) return;

    // Choose a random slot different from the previously swapped one.
    int slot = _rng.nextInt(_slotIndices.length);
    if (_slotIndices.length > 1 && slot == _lastSlot) {
      slot = (slot + 1 + _rng.nextInt(_slotIndices.length - 1)) %
          _slotIndices.length;
    }
    _lastSlot = slot;

    final nextIdx = _pickNextPromptIndex();
    setState(() {
      _slotIndices[slot] = nextIdx;
      _recentHistory.add(nextIdx);
      if (_recentHistory.length > 40) {
        _recentHistory.removeAt(0);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 10,
      runSpacing: 10,
      children: [
        for (var i = 0; i < _slotIndices.length; i++)
          _AnimatedPromptChip(
            prompt: kDemoPrompts[_slotIndices[i]],
            isDark: widget.isDark,
            animateOnMount: i == _lastSlot,
          ),
      ],
    );
  }
}

/// Renders a single suggestion chip that smoothly fades out the old text and
/// writes in the new prompt word-by-word with per-word fade-in.
class _AnimatedPromptChip extends StatefulWidget {
  final DemoPrompt prompt;
  final bool isDark;
  final bool animateOnMount;

  const _AnimatedPromptChip({
    required this.prompt,
    required this.isDark,
    this.animateOnMount = false,
  });

  @override
  State<_AnimatedPromptChip> createState() => _AnimatedPromptChipState();
}

class _AnimatedPromptChipState extends State<_AnimatedPromptChip>
    with SingleTickerProviderStateMixin {
  late DemoPrompt _displayed;
  late final AnimationController _writeCtrl;
  bool _fadingOut = false;

  @override
  void initState() {
    super.initState();
    _displayed = widget.prompt;
    _writeCtrl = AnimationController(
      vsync: this,
      duration: _durationFor(_displayed.text),
      value: widget.animateOnMount ? 0.0 : 1.0,
    );
    if (widget.animateOnMount) {
      _writeCtrl.forward();
    }
  }

  Duration _durationFor(String text) {
    final words = text.trim().split(RegExp(r'\s+')).length;
    return Duration(milliseconds: (words * 160).clamp(550, 1800));
  }

  @override
  void didUpdateWidget(covariant _AnimatedPromptChip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.prompt.text == widget.prompt.text) return;
    final reduced = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduced) {
      setState(() {
        _displayed = widget.prompt;
        _fadingOut = false;
      });
      _writeCtrl.value = 1.0;
      return;
    }
    _transitionTo(widget.prompt);
  }

  Future<void> _transitionTo(DemoPrompt next) async {
    setState(() => _fadingOut = true);
    await Future<void>.delayed(const Duration(milliseconds: 280));
    if (!mounted || widget.prompt.text != next.text) return;
    setState(() {
      _displayed = next;
      _fadingOut = false;
    });
    _writeCtrl.duration = _durationFor(next.text);
    _writeCtrl.forward(from: 0.0);
  }

  @override
  void dispose() {
    _writeCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = _displayed;
    final bg = widget.isDark ? const Color(0xFF1E1F20) : const Color(0xFFF0F4F9);
    final textColor =
        widget.isDark ? const Color(0xFFE3E3E3) : const Color(0xFF1F1F1F);
    final textStyle = appFont(
      fontSize: 13,
      color: textColor,
      fontWeight: FontWeight.w500,
      height: 1.25,
    );

    return AnimatedOpacity(
      opacity: _fadingOut ? 0.0 : 1.0,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeInOutCubic,
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          onTap: () {
            _c.createNewChat();
            _c.textController.text = p.text;
            _c.inputText.value = p.text;
            _c.sendMessage();
          },
          borderRadius: BorderRadius.circular(24),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(p.icon, color: p.color, size: 16),
                const SizedBox(width: 8),
                Flexible(
                  child: AnimatedBuilder(
                    animation: _writeCtrl,
                    builder: (context, _) => _WordFadeText(
                      text: p.text,
                      progress: _writeCtrl.value,
                      style: textStyle,
                      baseColor: textColor,
                      maxLines: 1,
                      textAlign: TextAlign.left,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Widget suggestionCard(BuildContext context, String text, IconData icon,
    Color color, bool isDark) {
  final bg = isDark ? const Color(0xFF1E1F20) : const Color(0xFFF0F4F9);
  return Material(
    color: bg,
    borderRadius: BorderRadius.circular(24),
    child: InkWell(
      onTap: () {
        _c.createNewChat();
        _c.textController.text = text;
        _c.inputText.value = text;
        _c.sendMessage();
      },
      borderRadius: BorderRadius.circular(24),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 16),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                text,
                style: appFont(
                    fontSize: 13,
                    color: isDark
                        ? const Color(0xFFE3E3E3)
                        : const Color(0xFF1F1F1F),
                    fontWeight: FontWeight.w500,
                    height: 1.25),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Renders [text] with every word laid out up front (zero horizontal jump)
/// while fading each word smoothly from opacity 0 → 1 as [progress] goes 0 → 1.
class _WordFadeText extends StatelessWidget {
  final String text;
  final double progress;
  final TextStyle style;
  final Color baseColor;
  final int maxLines;
  final TextAlign textAlign;

  const _WordFadeText({
    required this.text,
    required this.progress,
    required this.style,
    required this.baseColor,
    this.maxLines = 2,
    this.textAlign = TextAlign.center,
  });

  @override
  Widget build(BuildContext context) {
    final words = text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return const SizedBox.shrink();

    final count = words.length;
    // Overlapping fade window so consecutive words blend fluently.
    const overlap = 0.55;
    final step = count == 1 ? 1.0 : (1.0 - overlap) / (count - 1);
    final window = count == 1 ? 1.0 : overlap + step;

    return Text.rich(
      TextSpan(
        children: [
          for (var i = 0; i < count; i++) ...[
            TextSpan(
              text: words[i],
              style: style.copyWith(
                color: baseColor.withValues(
                  alpha: Curves.easeOutCubic.transform(
                    ((progress - i * step) / window).clamp(0.0, 1.0),
                  ),
                ),
              ),
            ),
            if (i < count - 1) TextSpan(text: ' ', style: style),
          ],
        ],
      ),
      textAlign: textAlign,
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
    );
  }
}

/// Word-by-word writing greeting with smooth per-word fade-in, a continuous
/// in-text flowing color gradient (no glow), 5-second hold after finishing,
/// and smooth fade-out before the next sentence starts.
class TypedGreeting extends StatefulWidget {
  final List<String> lines;
  final TextStyle? style;
  final String debugLabel;

  const TypedGreeting(
      {super.key, required this.lines, this.style, this.debugLabel = ''});

  @override
  State<TypedGreeting> createState() => _TypedGreetingState();
}

class _TypedGreetingState extends State<TypedGreeting>
    with TickerProviderStateMixin {
  late final List<String> _frozen;
  late final AnimationController _colorFlow;
  late final AnimationController _writeCtrl;
  late final AnimationController _fadeOutCtrl;
  int _lineIndex = 0;
  Timer? _holdTimer;
  int _token = 0;

  @override
  void initState() {
    super.initState();
    _frozen = List<String>.of(widget.lines);

    _colorFlow = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 6500),
    )..repeat();

    _writeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );

    _fadeOutCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
      value: 1.0,
    );

    _writeCtrl.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _onSentenceCompleted();
      }
    });

    _fadeOutCtrl.addStatusListener((status) {
      if (status == AnimationStatus.dismissed) {
        _advanceToNextSentence();
      }
    });

    if (_frozen.isNotEmpty) {
      _startSentence();
    }
  }

  void _startSentence() {
    if (!mounted || _frozen.isEmpty) return;
    _token++;
    _holdTimer?.cancel();

    final text = _frozen[_lineIndex % _frozen.length];
    final words = text.trim().split(RegExp(r'\s+')).length;
    // Comfortable fluent pace: ~320ms per word.
    final ms = (words * 320).clamp(900, 3200);
    _writeCtrl.duration = Duration(milliseconds: ms);

    _fadeOutCtrl.value = 1.0;
    _writeCtrl.forward(from: 0.0);
  }

  void _onSentenceCompleted() {
    if (!mounted || _frozen.length <= 1) return;
    final token = _token;
    _holdTimer?.cancel();
    // Hold completed sentence for 5 seconds before fading out.
    _holdTimer = Timer(const Duration(seconds: 5), () {
      if (!mounted || token != _token) return;
      _fadeOutCtrl.reverse();
    });
  }

  void _advanceToNextSentence() {
    if (!mounted || _frozen.isEmpty) return;
    setState(() {
      _lineIndex = (_lineIndex + 1) % _frozen.length;
    });
    _startSentence();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduced && _colorFlow.isAnimating) {
      _colorFlow.stop();
    } else if (!reduced && !_colorFlow.isAnimating) {
      _colorFlow.repeat();
    }
  }

  @override
  void dispose() {
    _token++;
    _holdTimer?.cancel();
    _colorFlow.dispose();
    _writeCtrl.dispose();
    _fadeOutCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_frozen.isEmpty) {
      return const SizedBox.shrink();
    }

    final baseStyle = (widget.style ??
            appFont(
              fontSize: 28,
              fontWeight: FontWeight.w600,
              height: 1.2,
            ))
        .copyWith(color: Colors.white);

    final text = _frozen[_lineIndex % _frozen.length];

    return SizedBox(
      height: 76, // Fixed height reserved for up to 2 lines to prevent layout jump.
      child: Center(
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: Listenable.merge([_colorFlow, _writeCtrl, _fadeOutCtrl]),
            builder: (context, _) {
              final t = _colorFlow.value;
              return Opacity(
                opacity: _fadeOutCtrl.value,
                child: ShaderMask(
                  blendMode: BlendMode.srcIn,
                  shaderCallback: (bounds) {
                    final hsl = HSLColor.fromColor(Dt.accent);
                    final c2 =
                        hsl.withHue((hsl.hue + 45) % 360).toColor();
                    final c3 =
                        hsl.withHue((hsl.hue + 90) % 360).toColor();
                    return LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [Dt.accent, c2, c3, Dt.accent, c2],
                      transform: _SlidingGradientTransform(percent: t),
                    ).createShader(bounds);
                  },
                  child: _WordFadeText(
                    text: text,
                    progress: _writeCtrl.value,
                    style: baseStyle,
                    baseColor: Colors.white,
                    maxLines: 2,
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _SlidingGradientTransform extends GradientTransform {
  final double percent;
  const _SlidingGradientTransform({required this.percent});

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) {
    // Seamless horizontal translation across one full gradient width.
    return Matrix4.translationValues(bounds.width * (percent - 0.5) * 2.0, 0, 0);
  }
}

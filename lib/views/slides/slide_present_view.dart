/// Present mode: fullscreen slideshow over the shared [SlideCanvas].
///
/// - Swipe / tap zones / keyboard & D-pad arrows move, Esc closes.
/// - Speaker-notes toggle overlays presenter notes (never exported).
/// - Presenter HUD / timer / next-slide preview mode.
/// - Read-only: free-layout boxes render statically ([SlideCanvas]
///   interactive:false), so presenting can never corrupt the deck.
/// - Slides + theme are snapshots taken at entry.
library;

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../utils/slide_deck.dart';
import '../../utils/slide_palette.dart';
import 'slide_canvas.dart';

class SlidePresentView extends StatefulWidget {
  final List<Slide> slides;
  final SlideDeckTheme theme;
  final int initialIndex;

  const SlidePresentView({
    super.key,
    required this.slides,
    required this.theme,
    this.initialIndex = 0,
  });

  /// Pure navigation helper (test seam): next index for [dir] (+1/-1).
  static int stepIndex(int current, int total, int dir) {
    if (total <= 0) return 0;
    return (current + dir).clamp(0, total - 1);
  }

  @override
  State<SlidePresentView> createState() => _SlidePresentViewState();
}

class _SlidePresentViewState extends State<SlidePresentView> {
  late final PageController _pageCtrl;
  late int _page;
  late final SlidePalette _pal;
  bool _showNotes = false;
  bool _showChrome = true;
  bool _presenterPanel = false;
  late final Stopwatch _stopwatch;
  Timer? _timer;
  final FlutterTts _tts = FlutterTts();
  bool _ttsOn = false;
  bool _laserOn = false;
  bool _fadeMode = false;
  final List<Offset> _laserTrail = [];
  bool _penOn = false;
  final Map<int, List<List<Offset>>> _strokes = {};

  @override
  void initState() {
    super.initState();
    _page = widget.initialIndex.clamp(0, widget.slides.length - 1);
    _pageCtrl = PageController(initialPage: _page);
    _pal = SlidePalette.fromTheme(widget.theme);
    _stopwatch = Stopwatch()..start();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _stopwatch.stop();
    _tts.stop();
    _pageCtrl.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  /// AI voiceover: speak this slide's script (notes → points fallback).
  Future<void> _toggleTts() async {
    if (_ttsOn) {
      await _tts.stop();
      if (mounted) setState(() => _ttsOn = false);
      return;
    }
    final s = widget.slides[_page];
    final script = s.speakerNotes.trim().isNotEmpty
        ? s.speakerNotes.trim()
        : s.notes.trim().isNotEmpty
            ? s.notes.trim()
            : '${s.title}. ${s.points.join('. ')}';
    if (script.isEmpty) return;
    final bangla = RegExp(r'[\u0980-\u09FF]').hasMatch(script);
    await _tts.setLanguage(bangla ? 'bn-BD' : 'en-US');
    await _tts.setSpeechRate(0.95);
    if (mounted) setState(() => _ttsOn = true);
    await _tts.speak(script);
    if (mounted) setState(() => _ttsOn = false);
  }

  Future<void> _stopTts() async {
    if (!_ttsOn) return;
    await _tts.stop();
    if (mounted) setState(() => _ttsOn = false);
  }

  String get _elapsedTime {
    final elapsed = _stopwatch.elapsed;
    final m = elapsed.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = elapsed.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  void _go(int dir) {
    final next = SlidePresentView.stepIndex(_page, widget.slides.length, dir);
    if (next == _page) return;
    _stopTts();
    _laserTrail.clear();
    if (_fadeMode) {
      setState(() {
        _page = next;
        _showNotes = false;
      });
      return;
    }
    _pageCtrl.animateToPage(
      next,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  Widget _slideAt(int i, bool isLandscape) => Center(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: SlideCanvas(
            slide: widget.slides[i],
            index: i,
            pal: _pal,
            logoBytes: widget.theme.logoBytes,
            aspect: isLandscape ? 16 / 9 : 4 / 3,
            interactive: false,
          ),
        ),
      );

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.arrowRight ||
        event.logicalKey == LogicalKeyboardKey.space ||
        event.logicalKey == LogicalKeyboardKey.enter) {
      _go(1);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
      _go(-1);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      Get.back();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.slides.length;
    final isLandscape =
        MediaQuery.of(context).orientation == Orientation.landscape;
    return Focus(
      autofocus: true,
      onKeyEvent: _onKey,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: GestureDetector(
          onTap: () => setState(() => _showChrome = !_showChrome),
          child: Stack(children: [
            if (_fadeMode)
              Stack(children: [
                for (var i = 0; i < total; i++)
                  AnimatedOpacity(
                    opacity: i == _page ? 1 : 0,
                    duration: const Duration(milliseconds: 320),
                    curve: Curves.easeInOut,
                    child: IgnorePointer(
                      ignoring: i != _page,
                      child: _slideAt(i, isLandscape),
                    ),
                  ),
              ])
            else
              PageView.builder(
                controller: _pageCtrl,
                itemCount: total,
                onPageChanged: (i) {
                  _stopTts();
                  setState(() {
                    _page = i;
                    _showNotes = false;
                    _laserTrail.clear();
                  });
                },
                itemBuilder: (_, i) => _slideAt(i, isLandscape),
              ),
            if (_laserOn)
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onPanStart: (d) => setState(() {
                    _laserTrail.clear();
                    _laserTrail.add(d.localPosition);
                  }),
                  onPanUpdate: (d) => setState(() {
                    _laserTrail.add(d.localPosition);
                    if (_laserTrail.length > 30) {
                      _laserTrail.removeAt(0);
                    }
                  }),
                  onPanEnd: (_) => setState(() => _laserTrail.clear()),
                  child: CustomPaint(painter: _LaserPainter(_laserTrail)),
                ),
              ),
            // Live ink (per-slide strokes survive page changes).
            if ((_strokes[_page] ?? const []).isNotEmpty)
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                      painter: _PenPainter(_strokes[_page] ?? const [])),
                ),
              ),
            if (_penOn)
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onPanStart: (d) => setState(() {
                    (_strokes[_page] ??= []).add([d.localPosition]);
                  }),
                  onPanUpdate: (d) => setState(() {
                    final list = _strokes[_page];
                    if (list != null && list.isNotEmpty) {
                      list.last.add(d.localPosition);
                    }
                  }),
                  child: const SizedBox.expand(),
                ),
              ),
            // Edge tap zones (swipe also works).
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: 56,
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: () => _go(-1),
              ),
            ),
            Positioned(
              right: 0,
              top: 0,
              bottom: 0,
              width: 56,
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: () => _go(1),
              ),
            ),
            if (_showChrome) ...[
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Container(
                  padding: EdgeInsets.only(
                    top: MediaQuery.of(context).padding.top + 8,
                    left: 12,
                    right: 12,
                    bottom: 12,
                  ),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.6),
                        Colors.transparent,
                      ],
                    ),
                  ),
                  child: Row(children: [
                    IconButton(
                      tooltip: 'Close',
                      icon: const Icon(LucideIcons.x,
                          size: 20, color: Colors.white),
                      onPressed: () => Get.back(),
                    ),
                    const SizedBox(width: 4),
                    Text('${_page + 1} / $total',
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Colors.white)),
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        _elapsedTime,
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: LinearProgressIndicator(
                          value: total <= 1 ? 1 : _page / (total - 1),
                          minHeight: 3,
                          backgroundColor:
                              Colors.white.withValues(alpha: 0.2),
                          valueColor: AlwaysStoppedAnimation<Color>(
                              _pal.accent),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    IconButton(
                      tooltip: _presenterPanel ? 'Hide Presenter HUD' : 'Show Presenter HUD',
                      icon: Icon(
                        LucideIcons.layoutPanelLeft,
                        size: 20,
                        color: _presenterPanel ? _pal.accent : Colors.white,
                      ),
                      onPressed: () => setState(() => _presenterPanel = !_presenterPanel),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      tooltip: _showNotes
                          ? 'Hide speaker notes'
                          : 'Show speaker notes',
                      icon: Icon(
                          _showNotes
                              ? LucideIcons.micOff
                              : LucideIcons.mic,
                          size: 20,
                          color: _showNotes ? _pal.accent : Colors.white),
                      onPressed: () =>
                          setState(() => _showNotes = !_showNotes),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      tooltip: _laserOn
                          ? 'Laser pointer on'
                          : 'Laser pointer (drag to point)',
                      icon: Icon(LucideIcons.crosshair,
                          size: 20,
                          color: _laserOn ? _pal.accent : Colors.white),
                      onPressed: () => setState(() {
                        _laserOn = !_laserOn;
                        if (_laserOn) _penOn = false;
                        _laserTrail.clear();
                      }),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      tooltip: _penOn
                          ? 'Pen on — drag to draw on the slide'
                          : 'Draw on slide (pen)',
                      icon: Icon(LucideIcons.penTool,
                          size: 20,
                          color: _penOn ? _pal.accent : Colors.white),
                      onPressed: () => setState(() {
                        _penOn = !_penOn;
                        if (_penOn) _laserOn = false;
                      }),
                    ),
                    if (_penOn &&
                        (_strokes[_page] ?? const []).isNotEmpty) ...[
                      const SizedBox(width: 4),
                      IconButton(
                        tooltip: 'Clear ink on this slide',
                        icon: const Icon(LucideIcons.eraser,
                            size: 18, color: Colors.white),
                        onPressed: () => setState(() {
                          _strokes[_page] = [];
                        }),
                      ),
                    ],
                    const SizedBox(width: 4),
                    IconButton(
                      tooltip: _fadeMode
                          ? 'Fade transition on'
                          : 'Fade transition (off = slide)',
                      icon: Icon(LucideIcons.layers,
                          size: 20,
                          color: _fadeMode ? _pal.accent : Colors.white),
                      onPressed: () => setState(() => _fadeMode = !_fadeMode),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      tooltip: _ttsOn
                          ? 'Stop voice-over'
                          : 'Speak this slide (voice-over)',
                      icon: Icon(
                          _ttsOn ? LucideIcons.volumeX : LucideIcons.volume2,
                          size: 20,
                          color: _ttsOn ? _pal.accent : Colors.white),
                      onPressed: _toggleTts,
                    ),
                  ]),
                ),
              ),
              if (_showNotes && !_presenterPanel) _notesPanel(),
              if (_presenterPanel) _hudPanel(total),
            ],
          ]),
        ),
      ),
    );
  }

  Widget _notesPanel() {
    final s = widget.slides[_page];
    final notes = [
      if (s.speakerNotes.trim().isNotEmpty) s.speakerNotes.trim(),
      if (s.notes.trim().isNotEmpty) s.notes.trim(),
    ].join('\n\n');
    return Positioned(
      left: 12,
      right: 12,
      bottom: MediaQuery.of(context).padding.bottom + 12,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.78),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: Colors.white.withValues(alpha: 0.14)),
        ),
        child: Text(
          notes.isEmpty ? 'No notes for this slide.' : notes,
          style: GoogleFonts.plusJakartaSans(
              fontSize: 13, height: 1.5, color: Colors.white),
        ),
      ),
    );
  }

  Widget _hudPanel(int total) {
    final currentSlide = widget.slides[_page];
    final nextSlide = _page < total - 1 ? widget.slides[_page + 1] : null;
    return Positioned(
      left: 12,
      right: 12,
      bottom: MediaQuery.of(context).padding.bottom + 12,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.88),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('SPEAKER NOTES',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 10, fontWeight: FontWeight.w800, color: _pal.accent, letterSpacing: 1.2)),
                  const SizedBox(height: 6),
                  Text(
                    currentSlide.speakerNotes.isNotEmpty
                        ? currentSlide.speakerNotes
                        : (currentSlide.notes.isNotEmpty ? currentSlide.notes : 'No notes available.'),
                    style: GoogleFonts.plusJakartaSans(fontSize: 12, height: 1.4, color: Colors.white),
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Container(width: 1, height: 80, color: Colors.white.withValues(alpha: 0.2)),
            const SizedBox(width: 16),
            Expanded(
              flex: 2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('NEXT SLIDE',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 10, fontWeight: FontWeight.w800, color: Colors.white60, letterSpacing: 1.2)),
                  const SizedBox(height: 6),
                  if (nextSlide != null)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: SizedBox(
                        width: 118,
                        child: AspectRatio(
                          aspectRatio: 16 / 9,
                          child: SlideCanvas(
                            slide: nextSlide,
                            index: _page + 1,
                            pal: _pal,
                            logoBytes: widget.theme.logoBytes,
                            interactive: false,
                          ),
                        ),
                      ),
                    ),
                  if (nextSlide != null) const SizedBox(height: 6),
                  Text(
                    nextSlide != null ? nextSlide.title : 'End of presentation',
                    style: GoogleFonts.plusJakartaSans(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Live ink strokes for the current slide.
class _PenPainter extends CustomPainter {
  final List<List<Offset>> strokes;
  _PenPainter(this.strokes);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFFF3B30)
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    for (final stroke in strokes) {
      if (stroke.length < 2) {
        if (stroke.isNotEmpty) {
          canvas.drawCircle(stroke.first, 1.8, paint);
        }
        continue;
      }
      final path = Path()..moveTo(stroke.first.dx, stroke.first.dy);
      for (final p in stroke.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _PenPainter oldDelegate) =>
      oldDelegate.strokes != strokes;
}

/// Laser-pointer trail: glowing red dot + fading polyline.
class _LaserPainter extends CustomPainter {
  final List<Offset> trail;
  _LaserPainter(this.trail);

  @override
  void paint(Canvas canvas, Size size) {
    if (trail.isEmpty) return;
    final linePaint = Paint()
      ..color = const Color(0xFFFF3B30).withValues(alpha: 0.55)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (var i = 1; i < trail.length; i++) {
      canvas.drawLine(trail[i - 1], trail[i], linePaint);
    }
    final head = trail.last;
    canvas.drawCircle(
        head, 11, Paint()..color = const Color(0xFFFF3B30).withValues(alpha: 0.25));
    canvas.drawCircle(head, 5, Paint()..color = const Color(0xFFFF3B30));
    canvas.drawCircle(
        head,
        2,
        Paint()..color = Colors.white.withValues(alpha: 0.9));
  }

  @override
  bool shouldRepaint(covariant _LaserPainter oldDelegate) =>
      oldDelegate.trail != trail;
}

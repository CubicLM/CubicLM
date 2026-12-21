part of 'slide_canvas.dart';

extension SlideCanvasHero on SlideCanvas {
  Widget _heroCover(Slide s, _VariantColors v) {
    return LayoutBuilder(builder: (_, cons) {
      final h = cons.maxHeight;
      final hasImg = _hasImage(s);
      final titleSize = (h * 0.098).clamp(22.0, 64.0);
      return Stack(
        fit: StackFit.expand,
        children: [
          if (hasImg)
            // Scrim so text stays readable over the photo.
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    v.bg.withValues(alpha: 0.92),
                  ],
                  stops: const [0.35, 1.0],
                ),
              ),
            ),
          Positioned(
            left: h * 0.075,
            right: h * 0.075,
            bottom: h * 0.085,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (hasImg)
                  Container(
                    width: h * 0.09,
                    height: 3.5,
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: v.accent,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                TypingText(
                  text: _heading(s.title.isEmpty ? 'Untitled' : s.title),
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: _st(pal, true,
                      size: titleSize,
                      weight: FontWeight.w800,
                      height: 1.12,
                      color: hasImg ? Colors.white : v.title),
                ),
                if (s.subtitle.isNotEmpty || s.points.isNotEmpty) ...[
                  SizedBox(height: h * 0.024),
                  TypingText(
                    text: s.subtitle.isNotEmpty
                        ? s.subtitle
                        : s.points.first,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: _st(pal, false,
                        size: titleSize * 0.36,
                        weight: FontWeight.w500,
                        height: 1.3,
                        color: hasImg
                            ? Colors.white.withValues(alpha: 0.85)
                            : v.body),
                  ),
                ],
              ],
            ),
          ),
          // Accent corner bar — the cover's signature mark.
          Positioned(
            top: 0,
            left: 0,
            child: Container(
              width: h * 0.16,
              height: h * 0.045,
              color: v.accent,
            ),
          ),
        ],
      );
    });
  }


  Widget _heroSection(Slide s, _VariantColors v) {
    return LayoutBuilder(builder: (_, cons) {
      final h = cons.maxHeight;
      final num = (s.sectionNo > 0 ? s.sectionNo : 1).toString().padLeft(2, '0');
      return Stack(
        fit: StackFit.expand,
        children: [
          // Oversized ghost number behind the title.
          Positioned(
            right: h * 0.05,
            bottom: -h * 0.05,
            child: Text(
              num,
              style: _st(pal, true,
                  size: h * 0.42,
                  weight: FontWeight.w900,
                  height: 1.0,
                  color: Colors.white.withValues(alpha: 0.10)),
            ),
          ),
          Positioned(
            left: h * 0.075,
            right: h * 0.075,
            bottom: h * 0.10,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'SECTION $num',
                  style: _st(pal, true,
                      size: (h * 0.026).clamp(9.0, 16.0),
                      weight: FontWeight.w800,
                      letterSpacing: 2.4,
                      color: Colors.white.withValues(alpha: 0.75)),
                ),
                SizedBox(height: h * 0.018),
                TypingText(
                  text: _heading(s.title.isEmpty ? 'Untitled' : s.title),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: _st(pal, true,
                      size: (h * 0.072).clamp(18.0, 46.0),
                      weight: FontWeight.w800,
                      height: 1.15,
                      color: Colors.white),
                ),
                if (s.subtitle.isNotEmpty) ...[
                  SizedBox(height: h * 0.016),
                  TypingText(
                    text: s.subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: _st(pal, false,
                        size: (h * 0.032).clamp(11.0, 20.0),
                        height: 1.3,
                        color: Colors.white.withValues(alpha: 0.82)),
                  ),
                ],
              ],
            ),
          ),
        ],
      );
    });
  }


  Widget _heroFullImage(Slide s, _VariantColors v) {
    return LayoutBuilder(builder: (_, cons) {
      final h = cons.maxHeight;
      return Stack(
        fit: StackFit.expand,
        children: [
          // Scrim: stronger at the bottom for text legibility.
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.18),
                  Colors.black.withValues(alpha: 0.72),
                ],
              ),
            ),
          ),
          Positioned(
            left: h * 0.075,
            right: h * 0.075,
            bottom: h * 0.10,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                TypingText(
                  text: _heading(s.title.isEmpty ? 'Untitled' : s.title),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: _st(pal, true,
                      size: (h * 0.078).clamp(20.0, 52.0),
                      weight: FontWeight.w800,
                      height: 1.15,
                      color: Colors.white),
                ),
                if (s.subtitle.isNotEmpty) ...[
                  SizedBox(height: h * 0.014),
                  TypingText(
                    text: s.subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: _st(pal, false,
                        size: (h * 0.032).clamp(11.0, 20.0),
                        height: 1.3,
                        color: Colors.white.withValues(alpha: 0.88)),
                  ),
                ],
              ],
            ),
          ),
        ],
      );
    });
  }

  // ── Two-zone layouts ──────────────────────────────────────────────

  /// Text left, image right (40%) in a rounded panel. No image → designed
  /// gradient placeholder, never a dashed "IMAGE" box.

  Widget _heroShowcase(Slide s, _VariantColors v) {
    return LayoutBuilder(builder: (_, cons) {
      final h = cons.maxHeight;
      final hasImg = _hasImage(s);
      return Stack(
        fit: StackFit.expand,
        children: [
          Row(
            children: [
              Expanded(
                flex: 5,
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: v.accent.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          'FEATURE HIGHLIGHT',
                          style: _st(pal, true, size: 9, weight: FontWeight.w800, color: v.accent, letterSpacing: 1.2),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        s.title,
                        style: _st(pal, true, size: (h * 0.07).clamp(16.0, 32.0), weight: FontWeight.w800, color: v.title),
                        maxLines: 2,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        s.subtitle.isNotEmpty ? s.subtitle : (s.points.isNotEmpty ? s.points.first : ''),
                        style: _st(pal, false, size: 10.5, color: v.body),
                        maxLines: 3,
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                flex: 5,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(pal.cardRadius),
                      border: Border.all(color: v.border),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: hasImg
                        ? _image(s, fit: BoxFit.cover)
                        : Container(
                            color: v.card,
                            child: Center(
                              child: Icon(LucideIcons.sparkles, size: 36, color: v.accent),
                            ),
                          ),
                  ),
                ),
              ),
            ],
          ),
        ],
      );
    });
  }

  /// Theme-aware slide text: heading/body family from the active preset,
  /// whitelisted + guarded so model-invented or offline-missing families
  /// fall back instead of breaking the canvas.

}

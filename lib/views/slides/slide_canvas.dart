/// Shared slide renderer: the exact canvas the editor previews,
/// reused by Present mode and the PDF export (RepaintBoundary capture).
/// Pure params in (slide, palette, logo) — no controllers, so it stays
/// widget-testable.
///
/// v2 — Gamma-class design system:
/// - 15 layouts, each a dedicated composition (cover/section hero cards,
///   icon grids, split image panels, horizontal process steps, ...).
/// - Card variants (plain | soft | accent | dark) resolved per theme.
/// - Deck-wide background styles (gradient/blob/grid) + decor (rings,
///   dots, waves) painted behind every card.
/// - 16:9 default stage with fraction-based hero typography.
library;

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../theme/design_tokens.dart';
import '../../utils/lucide_catalog.dart';
import '../../utils/slide_deck.dart';
import '../../utils/slide_palette.dart';
import '../../widgets/typing_text.dart';
import 'slide_charts.dart';
import 'slide_painters.dart';

class SlideCanvas extends StatelessWidget {
  final Slide slide;
  final int index;
  final SlidePalette pal;
  final List<int>? logoBytes;
  final double aspect;
  final bool interactive;

  /// Opens the editor for this slide (tap on a free-layout box, or
  /// double-tap anywhere on a normal-layout preview).
  final VoidCallback? onEditTap;

  const SlideCanvas({
    super.key,
    required this.slide,
    required this.index,
    required this.pal,
    this.logoBytes,
    this.aspect = 16 / 9,
    this.interactive = true,
    this.onEditTap,
  });

  @override
  Widget build(BuildContext context) {
    final Slide s = slide;
    final v = _VariantColors.of(pal, s);

    return AspectRatio(
      aspectRatio: aspect,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(pal.cardRadius),
        ),
        clipBehavior: Clip.antiAlias,
        child: s.freeLayout
            ? LayoutBuilder(
                builder: (_, cons) => Container(
                  color: v.bg,
                  child: freeStack(
                    context,
                    s,
                    cons.maxWidth,
                    cons.maxHeight,
                    titleColor: v.title,
                    bodyColor: v.body,
                    titleBase: 17,
                    bodyBase: 11.5,
                    accent: v.accent,
                    interactive: interactive,
                    onBoxTap: onEditTap,
                  ),
                ),
              )
            : GestureDetector(
                behavior: HitTestBehavior.translucent,
                onDoubleTap:
                    interactive ? onEditTap : null,
                child: Stack(
                fit: StackFit.expand,
                children: [
                  // ── Background: image (fullimage) or painted theme bg ──
                  if (s.layout == 'fullimage' && _hasImage(s))
                    Positioned.fill(child: _image(s, fit: BoxFit.cover))
                  else if (s.layout == 'fullimage')
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [pal.accent, pal.bgDeep],
                          ),
                        ),
                      ),
                    )
                  else
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _BackgroundPainter(pal, v, slide: s),
                      ),
                    ),

                  // ── Content per layout (entry animation in Present) ──
                  Entrance(
                    anim: s.bodyAnim != 'none' ? s.bodyAnim : s.titleAnim,
                    enabled: !interactive,
                    child: _content(s, v),
                  ),
                  _shapeRow(s),

                  // ── Footer: page number + stock-photo credit + logo ──
                  Align(
                    alignment: Alignment.bottomRight,
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Text(
                        '${index + 1}',
                        style: _st(pal, false,
                            size: 10,
                            weight: FontWeight.w800,
                            color: v.muted),
                      ),
                    ),
                  ),
                  if (s.imageCredit != null && s.imageCredit!.trim().isNotEmpty)
                    // CC licenses require attribution — rendered on the
                    // card itself so every export (PDF capture, sorter,
                    // present mode) carries it.
                    Positioned(
                      left: 10,
                      right: 34,
                      bottom: 6,
                      child: Text(
                        s.imageCredit!.trim(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _st(pal, false,
                            size: 7.5,
                            height: 1.2,
                            color: _creditColor(s, v)),
                      ),
                    ),
                  if (logoBytes != null)
                    Positioned(
                      top: 10,
                      right: 10,
                      child: Image.memory(
                        Uint8List.fromList(logoBytes!),
                        height: 20,
                        fit: BoxFit.contain,
                      ),
                    ),
                ],
                ),
              ),
      ),
    );
  }

  // ── Content dispatcher ────────────────────────────────────────────

  Widget _content(Slide s, _VariantColors v) {
    switch (s.layout) {
      case 'cover':
      case 'title':
        return _heroCover(s, v);
      case 'section':
        return _heroSection(s, v);
      case 'fullimage':
        return _heroFullImage(s, v);
      case 'split':
      case 'image':
        return _splitLayout(s, v);
      case 'icongrid':
        return _grid(s, v, s.points.length <= 4 ? 2 : 3);
      case 'bignumber':
        return _bigNumber(s, v);
      case 'process':
        if ((s.diagram ?? '').trim().isNotEmpty) {
          return _fitted(Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _headerBlock(s, v),
              const SizedBox(height: 10),
              Expanded(
                child: MermaidChart(
                    source: s.diagram!, isDark: pal.isDark),
              ),
            ],
          ));
        }
        return _process(s, v);
      case 'timeline':
        return _timeline(s, v);
      case 'stats':
        return _stats(s, v);
      case 'comparison':
        return _comparison(s, v);
      case 'quote':
        return _quote(s, v);
      case 'table':
        return _fitted(_table(s, v));
      case 'chart':
        return _chart(s, v);
      case 'summary':
        return _summary(s, v);
      case 'team':
        return _fitted(_teamLayout(s, v));
      case 'pricing':
        return _fitted(_pricingLayout(s, v));
      case 'faq':
        return _fitted(_faqLayout(s, v));
      case 'showcase':
        return _heroShowcase(s, v);
      default:
        return _fitted(_bullets(s, v));
    }
  }

  /// Chart needs bounded loose constraints (Expanded bars) — no FittedBox.
  Widget _chart(Slide s, _VariantColors v) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 22),
        child: chartContent(s, pal),
      ),
    );
  }

  /// Standard sized content: scale down to fit instead of overflowing.
  Widget _fitted(Widget child) {
    return Positioned.fill(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 26),
        child: LayoutBuilder(
          builder: (_, cons) => FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: SizedBox(
              width: cons.maxWidth,
              child: child,
            ),
          ),
        ),
      ),
    );
  }

  // ── Hero layouts (fraction-based, full-bleed) ─────────────────────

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
  Widget _splitLayout(Slide s, _VariantColors v) {
    return Positioned.fill(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 26),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  TypingText(
                    text: _heading(s.title.isEmpty ? 'Untitled' : s.title),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: _st(pal, true,
                        size: 26,
                        weight: FontWeight.w800,
                        height: 1.15,
                        color: v.title),
                  ),
                  const SizedBox(height: 14),
                  for (final p in s.points.take(6))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: TypingText(
                        text: p,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: _st(pal, false,
                            size: 13.5, height: 1.45, color: v.body),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              flex: 2,
              child: _masked(
                s,
                ClipRRect(
                  borderRadius: BorderRadius.circular(pal.cardRadius),
                  child: _hasImage(s)
                      ? _image(s, fit: BoxFit.cover)
                      : Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                pal.accent,
                                Color.lerp(pal.accent, pal.secondary, 0.55) ??
                                    pal.secondary,
                              ],
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            LucideIcons.image,
                            size: 30,
                            color: Colors.white.withValues(alpha: 0.75),
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _grid(Slide s, _VariantColors v, int columns) {
    final icons = s.icons ?? const [];
    final rows = (s.points.length / columns).ceil().clamp(1, 3);
    return _fitted(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          TypingText(
            text: _heading(s.title.isEmpty ? 'Untitled' : s.title),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _st(pal, true,
                size: 26, weight: FontWeight.w800, color: v.title),
          ),
          const SizedBox(height: 16),
          for (var r = 0; r < rows; r++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var c = 0; c < columns; c++)
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                            right: c < columns - 1 ? 10 : 0),
                        child: _gridTile(
                          s,
                          v,
                          r * columns + c,
                          icons,
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _gridTile(Slide s, _VariantColors v, int i, List<String> icons) {
    if (i >= s.points.length) return const SizedBox.shrink();
    final icon = _iconOf(i < icons.length ? icons[i] : 'zap', v.accent);
    // Fixed tile height: FittedBox's unbounded height forbids stretch,
    // and a consistent height keeps the grid rows level.
    return Container(
      height: 78,
      padding: const EdgeInsets.all(10),
      decoration: _cardBox(v),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          icon,
          const SizedBox(height: 6),
          TypingText(
            text: s.points[i],
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: _st(pal, false,
                size: 12, height: 1.3, weight: FontWeight.w600,
                color: v.body),
          ),
        ],
      ),
    );
  }

  Widget _bigNumber(Slide s, _VariantColors v) {
    final stat = s.stats.isNotEmpty
        ? s.stats.first
        : {'value': '', 'label': s.title};
    final value = (stat['value'] ?? '').toString();
    final label = (stat['label'] ?? '').toString();
    return LayoutBuilder(builder: (_, cons) {
      final h = cons.maxHeight;
      return Padding(
        padding: EdgeInsets.fromLTRB(h * 0.075, h * 0.09, h * 0.075, h * 0.12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _heading(s.title.isEmpty ? label : s.title),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: _st(pal, true,
                  size: (h * 0.036).clamp(12.0, 22.0),
                  weight: FontWeight.w700,
                  letterSpacing: 1.2,
                  color: v.muted),
            ),
            SizedBox(height: h * 0.02),
            TypingText(
              text: value.isEmpty ? '—' : value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _st(pal, true,
                  size: (h * 0.19).clamp(30.0, 96.0),
                  weight: FontWeight.w900,
                  height: 1.0,
                  color: v.accent),
            ),
            SizedBox(height: h * 0.015),
            TypingText(
              text: label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: _st(pal, false,
                  size: (h * 0.036).clamp(12.0, 22.0),
                  height: 1.3,
                  color: v.body),
            ),
            if (s.points.isNotEmpty) ...[
              SizedBox(height: h * 0.02),
              TypingText(
                text: s.points.first,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: _st(pal, false,
                    size: (h * 0.03).clamp(10.0, 17.0),
                    style: FontStyle.italic,
                    color: v.muted),
              ),
            ],
          ],
        ),
      );
    });
  }

  // ── Sequence layouts ──────────────────────────────────────────────

  Widget _timeline(Slide s, _VariantColors v) {
    final steps = s.steps.isNotEmpty
        ? [for (final st in s.steps) {'label': st['label'] ?? '', 'sub': st['sub'] ?? ''}]
        : [for (final p in s.points) {'label': '', 'sub': p}];
    return _fitted(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          TypingText(
            text: _heading(s.title.isEmpty ? 'Timeline' : s.title),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _st(pal, true,
                size: 26, weight: FontWeight.w800, color: v.title),
          ),
          const SizedBox(height: 14),
          for (var i = 0; i < steps.length; i++)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Column(
                    children: [
                      Container(
                        width: 20,
                        height: 20,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: i == 0 ? v.accent : v.accent.withValues(alpha: 0.35),
                          shape: BoxShape.circle,
                        ),
                        child: Text('${i + 1}',
                            style: _st(pal, true,
                                size: 10,
                                weight: FontWeight.w800,
                                color: v.onAccent)),
                      ),
                      if (i < steps.length - 1)
                        Expanded(
                          child: Container(
                            width: 2,
                            margin: const EdgeInsets.symmetric(vertical: 2),
                            color: v.accent.withValues(alpha: 0.25),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if ((steps[i]['label'] ?? '').isNotEmpty)
                            TypingText(
                              text: steps[i]['label']!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: _st(pal, true,
                                  size: 13.5,
                                  weight: FontWeight.w800,
                                  color: v.accent),
                            ),
                          TypingText(
                            text: steps[i]['sub'] ?? '',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: _st(pal, false,
                                size: 12, height: 1.35, color: v.body),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// Horizontal numbered steps (Gamma-style process flow).
  Widget _process(Slide s, _VariantColors v) {
    final steps = s.steps.isNotEmpty
        ? [for (final st in s.steps) {'label': st['label'] ?? '', 'sub': st['sub'] ?? ''}]
        : [for (final p in s.points) {'label': p, 'sub': ''}];
    final show = steps.take(5).toList();
    return _fitted(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          TypingText(
            text: _heading(s.title.isEmpty ? 'How it works' : s.title),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _st(pal, true,
                size: 26, weight: FontWeight.w800, color: v.title),
          ),
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < show.length; i++) ...[
                if (i > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: Container(
                      width: 18,
                      height: 2,
                      color: v.accent.withValues(alpha: 0.3),
                    ),
                  ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: v.accent.withValues(alpha: 0.14),
                          shape: BoxShape.circle,
                          border: Border.all(color: v.accent, width: 1.4),
                        ),
                        child: Text('${i + 1}',
                            style: _st(pal, true,
                                size: 13,
                                weight: FontWeight.w800,
                                color: v.accent)),
                      ),
                      const SizedBox(height: 8),
                      TypingText(
                        text: show[i]['label'] ?? '',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: _st(pal, true,
                            size: 12.5,
                            weight: FontWeight.w700,
                            height: 1.25,
                            color: v.title),
                      ),
                      if ((show[i]['sub'] ?? '').isNotEmpty) ...[
                        const SizedBox(height: 3),
                        TypingText(
                          text: show[i]['sub']!,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: _st(pal, false,
                              size: 10.5, height: 1.3, color: v.muted),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  // ── Data layouts ──────────────────────────────────────────────────

  Widget _stats(Slide s, _VariantColors v) {
    final items = s.stats.isNotEmpty
        ? s.stats
        : [
            for (final p in s.points.take(3))
              {'value': '', 'label': p}
          ];
    return _fitted(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          TypingText(
            text: _heading(s.title.isEmpty ? 'Key Numbers' : s.title),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _st(pal, true,
                size: 26, weight: FontWeight.w800, color: v.title),
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final item in items.take(4))
                Expanded(
                  child: Container(
                    height: 96,
                    margin: const EdgeInsets.symmetric(horizontal: 5),
                    padding: const EdgeInsets.all(10),
                    decoration: _cardBox(v),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TypingText(
                          text: (item['value'] ?? '').isEmpty
                              ? '—'
                              : item['value']!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _st(pal, true,
                              size: 26,
                              weight: FontWeight.w900,
                              color: v.accent),
                        ),
                        const SizedBox(height: 4),
                        TypingText(
                          text: item['label'] ?? '',
                          maxLines: 3,
                          textAlign: TextAlign.center,
                          overflow: TextOverflow.ellipsis,
                          style: _st(pal, false,
                              size: 10.5, height: 1.3, color: v.body),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _comparison(Slide s, _VariantColors v) {
    final col1 = s.columns.isNotEmpty
        ? s.columns[0]
        : s.points.take((s.points.length / 2).ceil()).toList();
    final col2 = s.columns.length > 1
        ? s.columns[1]
        : s.points.skip((s.points.length / 2).ceil()).toList();
    final h1 = s.columnsHeading.isNotEmpty ? s.columnsHeading[0] : 'Before';
    final h2 = s.columnsHeading.length > 1 ? s.columnsHeading[1] : 'After';
    return _fitted(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          TypingText(
            text: _heading(s.title.isEmpty ? 'Comparison' : s.title),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _st(pal, true,
                size: 26, weight: FontWeight.w800, color: v.title),
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var side = 0; side < 2; side++) ...[
                if (side > 0) const SizedBox(width: 12),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: side == 1
                          ? v.accent.withValues(alpha: 0.10)
                          : v.card,
                      borderRadius: BorderRadius.circular(pal.cardRadius),
                      border: Border.all(
                        color: side == 1 ? v.accent : v.border,
                        width: side == 1 ? 1.4 : 1,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          side == 0 ? h1 : h2,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _st(pal, true,
                              size: 13,
                              weight: FontWeight.w800,
                              letterSpacing: 1.0,
                              color: side == 1 ? v.accent : v.title),
                        ),
                        const SizedBox(height: 8),
                        for (final p in (side == 0 ? col1 : col2).take(4))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 5),
                            child: TypingText(
                              text: '${side == 1 ? '✓' : '•'} $p',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: _st(pal, false,
                                  size: 12, height: 1.35, color: v.body),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _table(Slide s, _VariantColors v) {
    if (s.tableData.isEmpty) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TypingText(
            text: _heading(s.title.isEmpty ? 'Data Table' : s.title),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _st(pal, true, size: 26, weight: FontWeight.w800, color: v.title),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        TypingText(
          text: _heading(s.title.isEmpty ? 'Data Table' : s.title),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: _st(pal, true, size: 26, weight: FontWeight.w800, color: v.title),
        ),
        const SizedBox(height: 12),
        Container(
          decoration: _cardBox(v),
          child: Table(
            border: TableBorder.symmetric(
                inside: BorderSide(color: v.border, width: 0.6)),
            children: [
              for (var i = 0; i < s.tableData.length; i++)
                TableRow(
                  decoration: BoxDecoration(
                    color: i == 0
                        ? v.accent.withValues(alpha: 0.10)
                        : Colors.transparent,
                  ),
                  children: [
                    for (final cell in s.tableData[i])
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: TypingText(
                          text: cell,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: _st(pal, i == 0,
                              size: 11,
                              weight: i == 0 ? FontWeight.w800 : FontWeight.w400,
                              color: i == 0 ? v.accent : v.body),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }

  // ── Simple text layouts ───────────────────────────────────────────

  Widget _bullets(Slide s, _VariantColors v) {
    final icons = s.icons ?? const [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        TypingText(
          text: _heading(s.title.isEmpty ? 'Untitled' : s.title),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: _st(pal, true,
              size: 26, weight: FontWeight.w800, height: 1.2, color: v.title),
        ),
        const SizedBox(height: 12),
        for (var j = 0; j < s.points.length; j++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1, right: 9),
                  child: j < icons.length
                      ? _iconOf(icons[j], v.accent)
                      : Text('▸',
                          style: TextStyle(
                              color: v.accent,
                              fontWeight: FontWeight.w800,
                              fontSize: 14)),
                ),
                Expanded(
                  child: TypingText(
                    text: s.points[j],
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: _st(pal, false,
                        size: 13.5, height: 1.4, color: v.body),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _quote(Slide s, _VariantColors v) {
    final quoteText = s.points.isNotEmpty ? s.points.first : s.title;
    final author = s.quoteAuthor.isNotEmpty
        ? s.quoteAuthor
        : (s.points.length > 1 ? s.points[1] : '');
    return _fitted(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(LucideIcons.quote, size: 28, color: v.accent),
          const SizedBox(height: 10),
          TypingText(
            text: '"$quoteText"',
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: _st(pal, true,
                size: 19,
                style: FontStyle.italic,
                weight: FontWeight.w600,
                height: 1.4,
                color: v.title),
          ),
          if (author.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: 32,
              height: 2.5,
              decoration: BoxDecoration(
                  color: v.accent, borderRadius: BorderRadius.circular(2)),
            ),
            const SizedBox(height: 8),
            TypingText(
              text: '— $author',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _st(pal, false,
                  size: 13, weight: FontWeight.w700, color: v.accent),
            ),
          ],
        ],
      ),
    );
  }

  Widget _summary(Slide s, _VariantColors v) {
    return _fitted(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(LucideIcons.checkCircle2, size: 22, color: v.accent),
              const SizedBox(width: 9),
              Expanded(
                child: TypingText(
                  text: _heading(s.title.isEmpty ? 'Key Takeaways' : s.title),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _st(pal, true,
                      size: 26, weight: FontWeight.w800, color: v.title),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          for (final p in s.points)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 1, right: 9),
                    child: Icon(LucideIcons.check,
                        size: 15, color: v.accent),
                  ),
                  Expanded(
                    child: TypingText(
                      text: p,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: _st(pal, false,
                          size: 14, height: 1.4, color: v.body),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // ── Shared helpers ────────────────────────────────────────────────

  bool _hasImage(Slide s) =>
      (s.imageBytes != null && s.imageBytes!.isNotEmpty) ||
      (s.imageUrl != null && s.imageUrl!.isNotEmpty);

  /// Credit legibility: light themes have dark muted text, which vanishes
  /// on the dark scrim photo cards sit behind.
  Color _creditColor(Slide s, _VariantColors v) {
    final onPhoto =
        s.layout == 'fullimage' || (s.layout == 'cover' && _hasImage(s));
    return onPhoto
        ? Colors.white.withValues(alpha: 0.78)
        : v.muted.withValues(alpha: 0.85);
  }

  /// Applies the model-chosen image mask (circle | hexagon | squircle).
  Widget _masked(Slide s, Widget child) {
    switch (s.imageMask) {
      case 'circle':
        return ClipOval(child: child);
      case 'hexagon':
        return ClipPath(
          clipper: _HexagonClipper(),
          child: child,
        );
      case 'squircle':
        return ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: child,
        );
      default:
        return child;
    }
  }

  Widget _image(Slide s, {BoxFit fit = BoxFit.cover}) {
    if (s.imageBytes != null && s.imageBytes!.isNotEmpty) {
      return Image.memory(
        Uint8List.fromList(s.imageBytes!),
        fit: fit,
        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
      );
    }
    return Image.network(
      s.imageUrl!,
      fit: fit,
      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
    );
  }

  /// Applies theme headingCase to hero headings.
  String _heading(String t) =>
      pal.headingCase == 'upper' ? t.toUpperCase() : t;

  /// Card container per theme cardStyle + variant.
  BoxDecoration _cardBox(_VariantColors v) {
    final radius = BorderRadius.circular(pal.cardRadius * 0.8);
    switch (pal.cardStyle) {
      case 'flat':
        return BoxDecoration(color: v.card, borderRadius: radius);
      case 'filled':
        return BoxDecoration(
          color: v.accent.withValues(alpha: pal.isDark ? 0.12 : 0.08),
          borderRadius: radius,
        );
      case 'shadow':
        return BoxDecoration(
          color: v.card,
          borderRadius: radius,
          border: Border.all(color: v.border),
          boxShadow: [
            BoxShadow(
              color: pal.isDark
                  ? Colors.black.withValues(alpha: 0.3)
                  : Colors.black.withValues(alpha: 0.08),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        );
      default: // outlined
        return BoxDecoration(
          color: v.card,
          borderRadius: radius,
          border: Border.all(color: v.border),
        );
    }
  }

  /// Shared title/subtitle header for the specialized layouts.
  Widget _headerBlock(Slide s, _VariantColors v) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TypingText(
          text: _heading(s.title.isEmpty ? 'Untitled' : s.title),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: _st(pal, true,
              size: 20, weight: FontWeight.w800, height: 1.15, color: v.title),
        ),
        if (s.subtitle.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(s.subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: _st(pal, false, size: 12, color: v.muted)),
        ],
      ],
    );
  }

  Widget _teamLayout(Slide s, _VariantColors v) {
    final members = s.steps.isNotEmpty
        ? s.steps
        : s.points.map((p) {
            final parts = p.split(':');
            return {
              'label': parts[0].trim(),
              'sub': parts.length > 1 ? parts.sublist(1).join(':').trim() : '',
            };
          }).toList();
    final count = members.isEmpty ? 3 : members.length.clamp(1, 4);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _headerBlock(s, v),
        const SizedBox(height: 12),
        Row(
          children: [
            for (int i = 0; i < count; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: v.card,
                    borderRadius: BorderRadius.circular(pal.cardRadius),
                    border: Border.all(color: v.border),
                  ),
                  child: Column(
                    children: [
                      CircleAvatar(
                        radius: 20,
                        backgroundColor: v.accent.withValues(alpha: 0.18),
                        child: Icon(
                          _iconData(s.icons != null && i < s.icons!.length ? s.icons![i] : 'users'),
                          size: 20,
                          color: v.accent,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        i < members.length ? (members[i]['label'] ?? '') : 'Member ${i + 1}',
                        style: _st(pal, true, size: 12, weight: FontWeight.w700, color: v.title),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        i < members.length ? (members[i]['sub'] ?? '') : 'Role / Bio',
                        style: _st(pal, false, size: 9.5, color: v.muted),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _pricingLayout(Slide s, _VariantColors v) {
    final cols = s.columns.isNotEmpty
        ? s.columns
        : s.points.map((p) => [p]).toList();
    final headings = s.columnsHeading.isNotEmpty
        ? s.columnsHeading
        : ['Basic', 'Pro', 'Enterprise'];
    final count = headings.length.clamp(1, 3);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _headerBlock(s, v),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (int i = 0; i < count; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: i == 1 ? v.accent.withValues(alpha: 0.12) : v.card,
                    borderRadius: BorderRadius.circular(pal.cardRadius),
                    border: Border.all(
                      color: i == 1 ? v.accent : v.border,
                      width: i == 1 ? 1.5 : 1.0,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        headings[i],
                        style: _st(pal, true, size: 13, weight: FontWeight.w800, color: v.title),
                      ),
                      const SizedBox(height: 4),
                      Container(height: 1, color: v.border),
                      const SizedBox(height: 8),
                      if (i < cols.length)
                        for (final item in cols[i].take(4)) ...[
                          Row(
                            children: [
                              Icon(LucideIcons.check, size: 12, color: v.accent),
                              const SizedBox(width: 5),
                              Expanded(
                                child: Text(
                                  item,
                                  style: _st(pal, false, size: 9.5, color: v.body),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                        ],
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _faqLayout(Slide s, _VariantColors v) {
    final items = s.steps.isNotEmpty
        ? s.steps
        : s.points.map((p) {
            final parts = p.split('?');
            return {
              'label': parts[0].endsWith('?') ? parts[0] : '${parts[0]}?',
              'sub': parts.length > 1 ? parts.sublist(1).join('?').trim() : '',
            };
          }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _headerBlock(s, v),
        const SizedBox(height: 10),
        for (int i = 0; i < items.length.clamp(1, 3); i++) ...[
          if (i > 0) const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: v.card,
              borderRadius: BorderRadius.circular(pal.cardRadius),
              border: Border.all(color: v.border),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(LucideIcons.helpCircle, size: 14, color: v.accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        items[i]['label'] ?? '',
                        style: _st(pal, true, size: 11, weight: FontWeight.w700, color: v.title),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        items[i]['sub'] ?? '',
                        style: _st(pal, false, size: 9.5, color: v.body),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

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
  TextStyle _st(SlidePalette pal, bool heading,
      {double? size,
      FontWeight? weight,
      double? height,
      Color? color,
      FontStyle? style,
      double? letterSpacing}) {
    final fam = heading ? pal.headingFont : pal.bodyFont;
    try {
      return GoogleFonts.getFont(fam,
          fontSize: size,
          fontWeight: weight,
          height: height,
          color: color,
          fontStyle: style,
          letterSpacing: letterSpacing);
    } catch (_) {
      return GoogleFonts.plusJakartaSans(
          fontSize: size,
          fontWeight: weight,
          height: height,
          color: color,
          fontStyle: style,
          letterSpacing: letterSpacing);
    }
  }

  IconData _iconData(String name) {
    switch (name.toLowerCase()) {
      case 'check': return LucideIcons.check;
      case 'star': return LucideIcons.star;
      case 'bolt':
      case 'zap': return LucideIcons.zap;
      case 'heart': return LucideIcons.heart;
      case 'lightbulb': return LucideIcons.lightbulb;
      case 'target': return LucideIcons.target;
      case 'rocket': return LucideIcons.rocket;
      case 'shield': return LucideIcons.shield;
      case 'chart':
      case 'bar-chart': return LucideIcons.barChart;
      case 'clock': return LucideIcons.clock;
      case 'flag': return LucideIcons.flag;
      case 'globe': return LucideIcons.globe;
      case 'key': return LucideIcons.key;
      case 'lock': return LucideIcons.lock;
      case 'users': return LucideIcons.users;
      case 'code': return LucideIcons.code2;
      case 'file': return LucideIcons.fileText;
      case 'image': return LucideIcons.image;
      case 'link': return LucideIcons.link;
      case 'play': return LucideIcons.play;
      case 'settings': return LucideIcons.settings;
      case 'thumbs-up': return LucideIcons.thumbsUp;
      case 'trending':
      case 'trending-up': return LucideIcons.trendingUp;
      case 'award': return LucideIcons.award;
      case 'bookmark': return LucideIcons.bookmark;
      case 'calendar': return LucideIcons.calendar;
      case 'layers': return LucideIcons.layers;
      case 'layout': return LucideIcons.layout;
      case 'list': return LucideIcons.list;
      case 'map': return LucideIcons.map;
      case 'phone': return LucideIcons.phone;
      case 'pie-chart': return LucideIcons.pieChart;
      case 'search': return LucideIcons.search;
      case 'send': return LucideIcons.send;
      case 'tag': return LucideIcons.tag;
      case 'tool': return LucideIcons.wrench;
      case 'wifi': return LucideIcons.wifi;
      case 'brain': return LucideIcons.brain;
      case 'database': return LucideIcons.database;
      case 'cloud': return LucideIcons.cloud;
      case 'dollar':
      case 'dollar-sign': return LucideIcons.dollarSign;
      default: return lucideIconByName(name) ?? LucideIcons.circle;
    }
  }

  Widget _iconOf(String name, Color color) =>
      Icon(_iconData(name), size: 17, color: color);

  /// Free-layout stack shared by PPT canvas, PDF canvas and Present mode:
  /// title / body / image boxes positioned by fractional offsets.
  /// [interactive] false renders statically (Present mode).
  static Widget freeStack(
    BuildContext context,
    Slide s,
    double w,
    double h, {
    required Color titleColor,
    required Color bodyColor,
    required double titleBase,
    required double bodyBase,
    Color? accent,
    bool interactive = true,
    VoidCallback? onBoxTap,
  }) {
    final ac = accent ?? Dt.accent;
    final hasImage = s.imageBytes != null && s.imageBytes!.isNotEmpty;
    // Per-element entry animations (Present mode only; editor stays calm).
    Widget ent(String anim, int delay, Widget child) => Entrance(
          anim: anim,
          delayMs: delay,
          enabled: !interactive,
          child: child,
        );
    return Stack(children: [
      FreeBox(enabled: interactive, onTap: onBoxTap,
        dx: s.tDx,
        dy: s.tDy,
        scale: s.tS,
        canvasW: w,
        canvasH: h,
        onCommit: (dx, dy, sc) {
          s.tDx = dx;
          s.tDy = dy;
          s.tS = sc;
        },
        builder: (_, sc) => ent(
          s.titleAnim,
          0,
          TypingText(
            text: s.title.isEmpty ? 'Untitled' : s.title,
            style: GoogleFonts.plusJakartaSans(
                fontSize: titleBase * sc,
                fontWeight: FontWeight.w800,
                height: 1.2,
                color: titleColor),
          ),
        ),
      ),
      FreeBox(enabled: interactive, onTap: onBoxTap,
        dx: s.bDx,
        dy: s.bDy,
        scale: s.bS,
        canvasW: w,
        canvasH: h,
        onCommit: (dx, dy, sc) {
          s.bDx = dx;
          s.bDy = dy;
          s.bS = sc;
        },
        builder: (_, sc) => ent(
          s.bodyAnim,
          s.animStaggerMs,
          Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final p in s.points.take(4))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: TypingText(text: '▸ $p',
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: bodyBase * sc,
                            height: 1.35,
                            color: bodyColor)),
                  ),
              ]),
        ),
      ),
      if (hasImage || s.wantsImage)
        FreeBox(enabled: interactive, onTap: onBoxTap,
          dx: s.iDx,
          dy: s.iDy,
          scale: s.iS,
          canvasW: w,
          canvasH: h,
          boxH: 84,
          onCommit: (dx, dy, sc) {
            s.iDx = dx;
            s.iDy = dy;
            s.iS = sc;
          },
          builder: (_, sc) => ent(s.imageAnim, s.animStaggerMs * 2, hasImage
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.memory(
                    Uint8List.fromList(s.imageBytes!),
                    height: 84 * sc,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                )
              : Container(
                  height: 52 * sc,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: ac, width: 1),
                    color: ac.withValues(alpha: 0.1),
                  ),
                  child: Text('IMAGE',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 10 * sc,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                          color: ac)),
                ),
          ),
        ),
    ]);
  }

  /// Decorative shape badges (picker-inserted widgets) along the bottom.
  Widget _shapeRow(Slide s) {
    final shapes = s.widgets.where((w) => w['type'] == 'shape').toList();
    if (shapes.isEmpty) return const SizedBox.shrink();
    Color parseColor(dynamic v) {
      final hex = (v ?? '#d97757').toString().replaceAll('#', '');
      final n = int.tryParse(hex, radix: 16) ?? 0xd97757;
      return Color(0xFF000000 | n);
    }

    return Positioned(
      left: 14,
      bottom: 30,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final w in shapes) ...[
            ShapeBadge(
              kind: (w['kind'] ?? 'rect').toString(),
              color: parseColor(w['color']),
              size: 20,
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }
}

/// Per-variant resolved colors. Filled variants (accent/dark) flip the
/// surface and text colors so every layout renders legibly without
/// knowing about variants itself.
class _VariantColors {
  final Color bg;
  final Color card;
  final Color border;
  final Color title;
  final Color body;
  final Color muted;
  final Color accent;
  final Color onAccent;

  const _VariantColors({
    required this.bg,
    required this.card,
    required this.border,
    required this.title,
    required this.body,
    required this.muted,
    required this.accent,
    required this.onAccent,
  });

  factory _VariantColors.of(SlidePalette pal, Slide s) {
    switch (s.variant) {
      case 'accent':
        return _VariantColors(
          bg: pal.accent,
          card: Colors.white.withValues(alpha: 0.14),
          border: Colors.white.withValues(alpha: 0.24),
          title: pal.onAccent,
          body: pal.onAccent.withValues(alpha: 0.88),
          muted: pal.onAccent.withValues(alpha: 0.62),
          accent: pal.onAccent,
          onAccent: pal.onAccent,
        );
      case 'dark':
        final deep = SlidePalette.shade(pal.bg, -0.4);
        return _VariantColors(
          bg: deep,
          card: Colors.white.withValues(alpha: 0.06),
          border: Colors.white.withValues(alpha: 0.14),
          title: pal.title,
          body: pal.title.withValues(alpha: 0.84),
          muted: pal.title.withValues(alpha: 0.55),
          accent: pal.accent,
          onAccent: pal.onAccent,
        );
      case 'soft':
        return _VariantColors(
          bg: Color.lerp(pal.bg, pal.accent, pal.isDark ? 0.10 : 0.06)!,
          card: pal.accent.withValues(alpha: pal.isDark ? 0.14 : 0.10),
          border: pal.accentBorder,
          title: pal.title,
          body: pal.body,
          muted: pal.muted,
          accent: pal.accent,
          onAccent: pal.onAccent,
        );
      default:
        return _VariantColors(
          bg: pal.bg,
          card: pal.card,
          border: pal.cardBorder,
          title: pal.title,
          body: pal.body,
          muted: pal.muted,
          accent: pal.accent,
          onAccent: pal.onAccent,
        );
    }
  }
}

/// Paints the deck-wide background (backgroundStyle) + decorative layer
/// (decorStyle) behind every non-fullimage card.
class _BackgroundPainter extends CustomPainter {
  final SlidePalette pal;
  final _VariantColors v;
  final Slide? slide;
  _BackgroundPainter(this.pal, this.v, {this.slide});

  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()..color = v.bg;
    canvas.drawPaint(bgPaint);

    final filled = v.bg == pal.accent;

    if (slide?.backgroundOverlay == 'gradient' || (!filled && pal.backgroundStyle == 'gradient')) {
      canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [v.bg, SlidePalette.shade(v.bg, -0.12)],
          ).createShader(Offset.zero & size),
      );
    } else if (slide?.backgroundOverlay == 'glass' && !filled) {
      canvas.drawRect(
        Offset.zero & size,
        Paint()..color = Colors.white.withValues(alpha: pal.isDark ? 0.05 : 0.15),
      );
    }

    // backgroundStyle layer (plain/soft variants only — filled variants
    // keep a clean surface).
    if (!filled && slide?.backgroundOverlay != 'gradient') {
      switch (pal.backgroundStyle) {
        case 'blob':
          canvas.drawRect(
            Offset.zero & size,
            Paint()
              ..shader = RadialGradient(
                center: const Alignment(-0.9, -0.9),
                radius: 1.2,
                colors: [
                  pal.accent.withValues(alpha: 0.16),
                  v.bg.withValues(alpha: 0),
                ],
              ).createShader(Offset.zero & size),
          );
          canvas.drawRect(
            Offset.zero & size,
            Paint()
              ..shader = RadialGradient(
                center: const Alignment(1.1, 1.1),
                radius: 1.1,
                colors: [
                  pal.secondary.withValues(alpha: 0.12),
                  v.bg.withValues(alpha: 0),
                ],
              ).createShader(Offset.zero & size),
          );
          break;
        case 'grid':
        case 'mesh':
          final line = Paint()
            ..color = pal.isDark
                ? Colors.white.withValues(alpha: 0.045)
                : Colors.black.withValues(alpha: 0.045)
            ..strokeWidth = 1;
          const gap = 44.0;
          for (double x = 0; x < size.width; x += gap) {
            canvas.drawLine(Offset(x, 0), Offset(x, size.height), line);
          }
          for (double y = 0; y < size.height; y += gap) {
            canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
          }
          if (slide?.patternStyle == 'mesh' || pal.backgroundStyle == 'mesh') {
            for (double d = -size.height; d < size.width + size.height; d += gap * 1.5) {
              canvas.drawLine(Offset(d, 0), Offset(d + size.height, size.height), line);
            }
          }
          break;
        default: // solid — flat bg already painted
          break;
      }
    }

    if (slide?.patternStyle == 'dots' || pal.decorStyle == 'dots') {
      final decColor = filled
          ? Colors.white.withValues(alpha: 0.10)
          : pal.accent.withValues(alpha: pal.isDark ? 0.10 : 0.08);
      final paint = Paint()..color = decColor;
      const gap = 18.0;
      for (double x = size.width * 0.62; x < size.width - 12; x += gap) {
        for (double y = 10; y < size.height * 0.3; y += gap) {
          canvas.drawCircle(Offset(x, y), 1.6, paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BackgroundPainter old) =>
      old.pal != pal || old.v != v || old.slide != slide;
}

class _HexagonClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path();
    path.moveTo(size.width * 0.5, 0);
    path.lineTo(size.width, size.height * 0.25);
    path.lineTo(size.width, size.height * 0.75);
    path.lineTo(size.width * 0.5, size.height);
    path.lineTo(0, size.height * 0.75);
    path.lineTo(0, size.height * 0.25);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(CustomClipper<Path> oldClipper) => false;
}

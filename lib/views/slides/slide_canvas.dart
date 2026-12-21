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

part 'slide_canvas_hero.dart';
part 'slide_canvas_layouts.dart';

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
              // Natural height (MermaidChart sizes itself by line count):
              // _fitted's FittedBox scales the whole column down to fit.
              // An Expanded here would receive unbounded height inside
              // FittedBox and throw a RenderFlex flex error.
              MermaidChart(source: s.diagram!, isDark: pal.isDark),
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

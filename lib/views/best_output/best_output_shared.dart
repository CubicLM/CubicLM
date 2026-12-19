import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/colors.dart';
import '../../theme/design_tokens.dart';

/// Shared card shell for Best Artificial Output cards.
Widget boCard(
  BuildContext context, {
  required List<Widget> children,
  EdgeInsetsGeometry padding = const EdgeInsets.all(14),
}) {
  return Container(
    padding: padding,
    decoration: BoxDecoration(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(
        color: Theme.of(context).dividerColor.withValues(alpha: 0.55),
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    ),
  );
}

/// Standard card header with a tinted icon tile, title + subtitle and an
/// optional trailing widget.
Widget boHeader(
  BuildContext context, {
  required IconData icon,
  required String title,
  String? subtitle,
  Widget? trailing,
  Color color = Dt.accent,
}) {
  return Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(9),
        ),
        child: Icon(icon, size: 17, color: color),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
            if (subtitle != null && subtitle.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  subtitle,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11.5,
                    height: 1.35,
                    color: Theme.of(context).hintColor,
                  ),
                ),
              ),
          ],
        ),
      ),
      if (trailing != null) ...[
        const SizedBox(width: 8),
        trailing,
      ],
    ],
  );
}

/// Colour used for each flow/event kind (wire + activity log).
Color boKindColor(String kind) {
  switch (kind) {
    case 'reading':
    case 'critique':
      return const Color(0xFF38BDF8); // sky
    case 'rating':
    case 'helper':
      return const Color(0xFFF59E0B); // amber
    case 'reply':
      return const Color(0xFFEC4899); // pink
    case 'vote':
      return const Color(0xFF10B981); // emerald
    case 'writing':
      return const Color(0xFF8B5CF6); // violet
    case 'synthesis':
    case 'final':
    case 'answer':
      return Dt.accent; // Claude orange
    case 'error':
      return AppColors.error;
    default:
      return AppColors.info;
  }
}

IconData boKindIcon(String kind) {
  switch (kind) {
    case 'reading':
      return LucideIcons.eye;
    case 'critique':
      return LucideIcons.scale;
    case 'rating':
      return LucideIcons.star;
    case 'helper':
      return LucideIcons.shieldCheck;
    case 'reply':
      return LucideIcons.messageSquare;
    case 'vote':
      return LucideIcons.vote;
    case 'writing':
      return LucideIcons.pencil;
    case 'answer':
      return LucideIcons.fileText;
    case 'synthesis':
    case 'final':
      return LucideIcons.sparkles;
    case 'error':
      return LucideIcons.alertCircle;
    default:
      return LucideIcons.info;
  }
}

String boStatusLabel(String status) {
  switch (status) {
    case 'idle':
      return 'waiting';
    case 'writing':
      return 'writing';
    case 'reading':
      return 'reading';
    case 'thinking':
      return 'thinking';
    case 'voting':
      return 'voting';
    case 'ready':
      return 'ready';
    case 'error':
      return 'offline';
    case 'stopped':
      return 'stopped';
    default:
      return status;
  }
}

IconData boStatusIcon(String status) {
  switch (status) {
    case 'writing':
      return LucideIcons.pencil;
    case 'reading':
      return LucideIcons.eye;
    case 'thinking':
      return LucideIcons.brain;
    case 'voting':
      return LucideIcons.vote;
    case 'ready':
      return LucideIcons.checkCircle2;
    case 'error':
      return LucideIcons.alertCircle;
    case 'stopped':
      return LucideIcons.square;
    default:
      return LucideIcons.circleDashed;
  }
}

/// Red (0) → amber (5) → green (10) score colour.
Color boScoreColor(double score) {
  final s = score.clamp(0.0, 10.0);
  if (s <= 5) {
    return Color.lerp(AppColors.error, AppColors.warning, s / 5)!;
  }
  return Color.lerp(AppColors.warning, AppColors.success, (s - 5) / 5)!;
}

Color boScoreForeground(double score, bool isDark) {
  final c = boScoreColor(score);
  return isDark
      ? Color.lerp(c, Colors.white, 0.35)!
      : Color.lerp(c, Colors.black, 0.35)!;
}

String boInitial(String name) {
  final t = name.trim();
  if (t.isEmpty) return '?';
  return t[0].toUpperCase();
}

String boStanceLabel(String stance) {
  switch (stance) {
    case 'agree':
      return 'Agrees';
    case 'partial':
      return 'Partially agrees';
    case 'disagree':
      return 'Disagrees';
    default:
      return '';
  }
}

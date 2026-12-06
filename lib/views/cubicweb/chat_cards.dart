import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../controllers/agent_controller.dart';
import '../../core/colors.dart';
import '../../theme/design_tokens.dart';

/// Live build activity timeline card (v0-style).
/// Extracted from views/agent_ide_view.dart.
IconData stepIcon(String? kind) {
  switch (kind) {
    case 'thinking':
      return LucideIcons.brain;
    case 'file':
      return LucideIcons.fileCode2;
    case 'error':
      return LucideIcons.alertTriangle;
    case 'fix':
      return LucideIcons.wrench;
    case 'done':
      return LucideIcons.checkCircle2;
    default:
      return LucideIcons.info;
  }
}

Color stepColor(String? kind, BuildContext context) {
  switch (kind) {
    case 'error':
      return AppColors.error;
    case 'fix':
      return Dt.accent;
    case 'done':
      return AppColors.success;
    case 'file':
      return AppColors.info;
    default:
      return Theme.of(context).hintColor;
  }
}

/// Live build activity timeline (v0-style): thinking → files → fixes.
Widget activityCard(BuildContext context, bool isDark,
    {List<Map<String, String>>? steps}) {
  final c = Get.find<AgentController>();
  final activeSteps = steps ?? c.buildSteps.toList();
  final shown =
      activeSteps.length > 12 ? activeSteps.sublist(activeSteps.length - 12) : activeSteps;
  final live = steps == null && (c.generating.value || c.fixing.value);
  // Completed builds collapse by default (last step stays visible) so
  // long chats don't jam the screen; live builds stay expanded.
  var expanded = live;

  return StatefulBuilder(builder: (context, setState) {
  return Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
    decoration: BoxDecoration(
      color: isDark ? Colors.white.withValues(alpha: 0.03) : Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : Dt.hairline),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: live ? null : () => setState(() => expanded = !expanded),
          child: Row(children: [
          if (live) ...[
            const SizedBox(
              width: 12,
              height: 12,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 8),
          ] else
            const Icon(LucideIcons.terminal, size: 14, color: Dt.accent),
          const SizedBox(width: 6),
          Text(live ? 'BUILDING...' : 'BUILD ACTIVITY',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: live ? Dt.accent : Theme.of(context).hintColor)),
          if (!live && (c.lastInsertions.value > 0 || c.lastDeletions.value > 0)) ...[
            const SizedBox(width: 12),
            Text('+${c.lastInsertions.value}', style: GoogleFonts.plusJakartaSans(fontSize: 10, color: const Color(0xFF4ADE80), fontWeight: FontWeight.w900)),
            const SizedBox(width: 6),
            Text('-${c.lastDeletions.value}', style: GoogleFonts.plusJakartaSans(fontSize: 10, color: AppColors.error, fontWeight: FontWeight.w900)),
          ],
          const Spacer(),
          if (activeSteps.length > 12)
            Text('+${activeSteps.length - 12} earlier',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 10, color: Theme.of(context).hintColor)),
          if (!live)
            Icon(expanded ? LucideIcons.chevronDown : LucideIcons.chevronRight,
                size: 14, color: Theme.of(context).hintColor),
        ]),
        ),
        if (expanded) const SizedBox(height: 10),
        if (!expanded && shown.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(shown.last['text'] ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    color: Theme.of(context).hintColor)),
          ),
        if (expanded)
        for (final s in shown)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(stepIcon(s['kind']),
                      size: 13, color: stepColor(s['kind'], context)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(s['text'] ?? '',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 12,
                          height: 1.4,
                          color: isDark
                              ? AppColors.textPrimary.withValues(alpha: 0.85)
                              : Dt.textPrimary.withValues(alpha: 0.85))),
                ),
              ],
            ),
          ),
        if (c.pendingChanges.isNotEmpty && !live)
          Padding(
            padding: const EdgeInsets.only(top: 8.0),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: Dt.accent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                onPressed: () => c.reviewingChanges.value = true,
                icon: const Icon(LucideIcons.gitCompare, size: 14),
                label: const Text('Review Changes', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              ),
            ),
          ),
      ],
    ),
  );
  });
}

/// Serializes the builder transcript to Markdown (chat export). Pure —
/// unit-tested. Activity entries become a compact step list.
String transcriptToMarkdown(List<Map<String, dynamic>> transcript) {
  final buf = StringBuffer('# CubicWeb Builder conversation\n');
  for (final m in transcript) {
    final role = (m['role'] ?? '').toString();
    final text = (m['text'] ?? '').toString().trim();
    if (role == 'activity') {
      buf.writeln('\n## Activity\n');
      final steps = m['steps'];
      if (steps is List) {
        for (final s in steps.whereType<Map>()) {
          buf.writeln('- ${s['text'] ?? ''}');
        }
      }
      continue;
    }
    if (role == 'screenshot') {
      buf.writeln('\n## 🤖 Assistant\n');
      buf.writeln('![Preview screenshot](browser-automation-screenshot)');
      continue;
    }
    if (text.isEmpty) continue;
    buf.writeln(role == 'user' ? '\n## 🧑 You\n' : '\n## 🤖 Assistant\n');
    buf.writeln(text);
  }
  return buf.toString();
}

Widget planCard(BuildContext context, bool isDark) {
  final c = Get.find<AgentController>();
  return Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: const Color(0xFFF59E0B).withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.3)),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Icon(LucideIcons.map, size: 15, color: Color(0xFFF59E0B)),
        const SizedBox(width: 7),
        Expanded(
          child: Text('Plan Ready',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFFF59E0B))),
        ),
      ]),
      const SizedBox(height: 10),
      // Plan content — scrollable, max height
      Container(
        constraints: const BoxConstraints(maxHeight: 260),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
          borderRadius: BorderRadius.circular(10),
        ),
        child: SingleChildScrollView(
          child: Text(
            c.pendingPlan.value ?? '',
            style: GoogleFonts.firaCode(fontSize: 11.5, height: 1.5),
          ),
        ),
      ),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(
          child: FilledButton.icon(
            onPressed: () => c.buildFromPlan(),
            icon: const Icon(LucideIcons.hammer, size: 15),
            label: Text('Build',
                style:
                    GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700)),
            style: FilledButton.styleFrom(backgroundColor: Dt.accent),
          ),
        ),
        const SizedBox(width: 8),
        OutlinedButton(
          onPressed: () => c.pendingPlan.value = null,
          child: Text('Dismiss',
              style: GoogleFonts.plusJakartaSans(fontSize: 12.5)),
        ),
      ]),
    ]),
  );
}

/// Diff card — shows file-by-file changes (added/removed lines).
Widget diffCard(BuildContext context, bool isDark) {
  final c = Get.find<AgentController>();
  final diffs = c.lastDiffs;
  return Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: isDark
          ? Colors.white.withValues(alpha: 0.04)
          : const Color(0xFFF8F9FA),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(
          color: isDark ? Colors.white.withValues(alpha: 0.07) : Dt.hairline),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Icon(LucideIcons.gitCompare,
            size: 15, color: Theme.of(context).hintColor),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
              '${diffs.length} file${diffs.length == 1 ? '' : 's'} changed',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 13, fontWeight: FontWeight.w800)),
        ),
        GestureDetector(
          onTap: () => c.lastDiffs.clear(),
          child:
              Icon(LucideIcons.x, size: 14, color: Theme.of(context).hintColor),
        ),
      ]),
      const SizedBox(height: 8),
      for (final entry in diffs.entries) ...[
        Text(entry.key,
            style: GoogleFonts.firaCode(
                fontSize: 11, fontWeight: FontWeight.w700, color: Dt.accent)),
        const SizedBox(height: 4),
        Container(
          constraints: const BoxConstraints(maxHeight: 160),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: const Color(0xFF1E1E2E),
            borderRadius: BorderRadius.circular(8),
          ),
          child: SingleChildScrollView(
            child:
                diffLines(entry.value['old'] ?? '', entry.value['new'] ?? ''),
          ),
        ),
        const SizedBox(height: 8),
      ],
    ]),
  );
}

/// Build colored diff lines (green = added, red = removed).
Widget diffLines(String oldText, String newText) {
  final oldLines = oldText.split('\n');
  final newLines = newText.split('\n');
  final spans = <TextSpan>[];

  // Simple line-by-line diff ( LCS would be better but this is fast).
  final oldSet = oldLines.toSet();
  final newSet = newLines.toSet();
  final removed = oldLines.where((l) => !newSet.contains(l)).toList();
  final added = newLines.where((l) => !oldSet.contains(l)).toList();

  for (final line in removed.take(30)) {
    spans.add(TextSpan(
      text: '- $line\n',
      style: const TextStyle(
          color: Color(0xFFF48771),
          fontFamily: 'FiraCode',
          fontSize: 11,
          height: 1.5),
    ));
  }
  for (final line in added.take(30)) {
    spans.add(TextSpan(
      text: '+ $line\n',
      style: const TextStyle(
          color: Color(0xFFA6E3A1),
          fontFamily: 'FiraCode',
          fontSize: 11,
          height: 1.5),
    ));
  }
  if (spans.isEmpty) {
    spans.add(const TextSpan(
      text: '(no line changes)',
      style: TextStyle(
          color: Color(0xFF6C7086), fontFamily: 'FiraCode', fontSize: 11),
    ));
  }
  return RichText(text: TextSpan(children: spans));
}

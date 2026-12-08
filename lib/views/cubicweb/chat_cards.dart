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
    case 'working':
      return LucideIcons.loader2;
    case 'file':
      return LucideIcons.fileCode2;
    case 'terminal':
    case 'command':
      return LucideIcons.terminal;
    case 'phase':
      return LucideIcons.layers;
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

/// Total wall-clock span of a step list (first → last stamp) as
/// M:SS / H:MM:SS. Empty with fewer than 2 stamps. Pure — tested.
String formatStepSpan(List<Map<String, String>> steps) {
  int? first;
  int? last;
  for (final s in steps) {
    final v = int.tryParse((s['ms'] ?? '').trim());
    if (v == null) continue;
    first ??= v;
    last = v;
  }
  if (first == null || last == null || last <= first) return '';
  final secs = ((last - first) / 1000).round();
  final h = secs ~/ 3600;
  String two(int n) => n.toString().padLeft(2, '0');
  if (h > 0) return '$h:${two((secs % 3600) ~/ 60)}:${two(secs % 60)}';
  return '${secs ~/ 60}:${two(secs % 60)}';
}

/// Formats a step's epoch-ms stamp as HH:MM:SS (local). Empty on
/// unparseable input. Pure — unit-tested.
String formatStepTime(String? ms) {
  final v = int.tryParse((ms ?? '').trim());
  if (v == null) return '';
  final d = DateTime.fromMillisecondsSinceEpoch(v);
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.hour)}:${two(d.minute)}:${two(d.second)}';
}

Color stepColor(String? kind, BuildContext context) {
  switch (kind) {
    case 'error':
      return AppColors.error;
    case 'fix':
      return Dt.accent;
    case 'done':
      return AppColors.success;
    case 'working':
      return Dt.accent;
    case 'file':
      return AppColors.info;
    case 'phase':
      return Dt.accent;
    default:
      return Theme.of(context).hintColor;
  }
}

/// Colored +/- body for a framed file step (bounded upstream).
Widget _stepDiffBody(String diff) {
  final spans = <TextSpan>[];
  for (final line in diff.split('\n')) {
    final color = line.startsWith('+')
        ? const Color(0xFFA6E3A1)
        : line.startsWith('-')
            ? const Color(0xFFF48771)
            : const Color(0xFFCDD6F4);
    spans.add(TextSpan(
      text: '$line\n',
      style: TextStyle(
          color: color,
          fontFamily: 'FiraCode',
          fontSize: 10.5,
          height: 1.5),
    ));
  }
  return RichText(text: TextSpan(children: spans));
}

/// Live build activity timeline (v0-style): thinking → files → fixes.
///
/// [liveOverride] marks the CURRENT run's card (the last activity
/// entry while generating/fixing). Snapshot steps are always present
/// on past entries, so "steps == null" alone can never detect a live
/// run — the caller passes liveOverride for the latest entry.
Widget activityCard(BuildContext context, bool isDark,
    {List<Map<String, String>>? steps,
    bool liveOverride = false,
    void Function(String path)? onOpenFile}) {
  final c = Get.find<AgentController>();
  final live = liveOverride && (c.generating.value || c.fixing.value);
  final activeSteps = live ? c.buildSteps.toList() : (steps ?? const []);
  // Legacy heartbeat spam ("Still working… Ns — waiting on the model")
  // persisted by older builds: never re-render those filler rows.
  final cleaned = activeSteps
      .where((s) => !(s['text'] ?? '').contains('waiting on the model'))
      .toList();
  final shown =
      cleaned.length > 12 ? cleaned.sublist(cleaned.length - 12) : cleaned;
  // Deep details by default: completed runs stay EXPANDED so the
  // full thinking → files → commands → fixes story remains readable
  // in the chat (users can collapse via the header chevron).
  var expanded = true;
  final openDetails = <int>{};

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
          if (cleaned.length > 1) ...[
            const SizedBox(width: 8),
            Text(
                '${cleaned.length} steps'
                '${formatStepSpan(cleaned).isEmpty ? '' : ' · ${formatStepSpan(cleaned)}'}',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 10, color: Theme.of(context).hintColor)),
          ],
          if (!live && (c.lastInsertions.value > 0 || c.lastDeletions.value > 0)) ...[
            const SizedBox(width: 12),
            Text('+${c.lastInsertions.value}', style: GoogleFonts.plusJakartaSans(fontSize: 10, color: const Color(0xFF4ADE80), fontWeight: FontWeight.w900)),
            const SizedBox(width: 6),
            Text('-${c.lastDeletions.value}', style: GoogleFonts.plusJakartaSans(fontSize: 10, color: AppColors.error, fontWeight: FontWeight.w900)),
          ],
          const Spacer(),
          if (cleaned.length > 12)
            Text('+${cleaned.length - 12} earlier',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 10, color: Theme.of(context).hintColor)),
          if (!live)
            Icon(expanded ? LucideIcons.chevronDown : LucideIcons.chevronRight,
                size: 14, color: Theme.of(context).hintColor),
        ]),
        ),
        // Framed live-thinking box — ONLY on the current run's live
        // card. Past cards are never rewritten by a new run (the old
        // bug: every card re-rendered the newest liveThinking).
        if (live)
          Obx(() {
            final t = c.liveThinking.value;
            if (t.isEmpty) return const SizedBox.shrink();
            return Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.black.withValues(alpha: 0.25)
                    : Colors.black.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : Dt.hairline),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Icon(LucideIcons.brain,
                        size: 13, color: Dt.accent.withValues(alpha: 0.85)),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(t,
                        maxLines: 10,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 11.5,
                            height: 1.5,
                            fontStyle: FontStyle.italic,
                            color: Theme.of(context).hintColor)),
                  ),
                ],
              ),
            );
          }),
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
        for (var si = 0; si < shown.length; si++)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
              InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: ((shown[si]['detail'] ?? '').isEmpty &&
                        (shown[si]['diff'] ?? '').isEmpty)
                    ? null
                    : () => setState(() {
                          if (openDetails.contains(si)) {
                            openDetails.remove(si);
                          } else {
                            openDetails.add(si);
                          }
                        }),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Icon(stepIcon(shown[si]['kind']),
                          size: 13,
                          color: stepColor(shown[si]['kind'], context)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text((shown[si]['kind'] == 'working'
                              ? 'Working'
                              : shown[si]['text'] ?? ''),
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              height: 1.4,
                              color: isDark
                                  ? AppColors.textPrimary
                                      .withValues(alpha: 0.85)
                                  : Dt.textPrimary
                                      .withValues(alpha: 0.85))),
                    ),
                    if ((shown[si]['ins'] ?? '').isNotEmpty ||
                        (shown[si]['del'] ?? '').isNotEmpty) ...[
                      const SizedBox(width: 6),
                      Text('+${shown[si]['ins'] ?? '0'}',
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF4ADE80))),
                      const SizedBox(width: 4),
                      Text('-${shown[si]['del'] ?? '0'}',
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: AppColors.error)),
                    ],
                    if ((shown[si]['detail'] ?? '').isNotEmpty ||
                        (shown[si]['diff'] ?? '').isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(left: 6, top: 2),
                        child: Icon(
                            openDetails.contains(si)
                                ? LucideIcons.chevronDown
                                : LucideIcons.chevronRight,
                            size: 13,
                            color: Theme.of(context).hintColor),
                      ),
                    if ((shown[si]['ms'] ?? '').isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(left: 8, top: 2),
                        child: Text(formatStepTime(shown[si]['ms']),
                            style: GoogleFonts.firaCode(
                                fontSize: 9.5,
                                color: Theme.of(context)
                                    .hintColor
                                    .withValues(alpha: 0.7))),
                      ),
                  ],
                ),
              ),
              // Framed deep detail for THIS step (its own text/diff —
              // never borrowed from another run): model thinking,
              // long errors, or the file's +/- diff. File steps also
              // get an Open affordance into the Files tab.
              if (openDetails.contains(si) &&
                  ((shown[si]['detail'] ?? '').isNotEmpty ||
                      (shown[si]['diff'] ?? '').isNotEmpty))
                Container(
                  margin: const EdgeInsets.only(left: 23, top: 6),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E1E2E),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                        color: Colors.white.withValues(alpha: 0.08)),
                  ),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if ((shown[si]['path'] ?? '').isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(children: [
                              const Icon(LucideIcons.fileCode2,
                                  size: 12, color: Colors.white60),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(shown[si]['path'] ?? '',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.firaCode(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: const Color(0xFFA6E3A1))),
                              ),
                              if (onOpenFile != null &&
                                  (shown[si]['path'] ?? '').isNotEmpty)
                                TextButton(
                                  style: TextButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                      foregroundColor: Dt.accent,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 6)),
                                  onPressed: () =>
                                      onOpenFile(shown[si]['path'] ?? ''),
                                  child: Text('Open',
                                      style: GoogleFonts.plusJakartaSans(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: Dt.accent)),
                                ),
                              if ((shown[si]['path'] ?? '').isNotEmpty &&
                                  c.pendingChanges.containsKey(shown[si]['path']))
                                TextButton.icon(
                                  style: TextButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                      foregroundColor: AppColors.error,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 6)),
                                  icon: const Icon(LucideIcons.undo2, size: 11),
                                  onPressed: () =>
                                      c.revertSingleFile(shown[si]['path'] ?? ''),
                                  label: Text('Revert',
                                      style: GoogleFonts.plusJakartaSans(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.error)),
                                ),
                            ]),
                          ),
                        if ((shown[si]['detail'] ?? '').isNotEmpty)
                          SelectableText(shown[si]['detail'] ?? '',
                              style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11.5,
                                  height: 1.55,
                                  color: Colors.white.withValues(alpha: 0.9))),
                        if ((shown[si]['diff'] ?? '').isNotEmpty) ...[
                          if ((shown[si]['detail'] ?? '').isNotEmpty)
                            const SizedBox(height: 8),
                          _stepDiffBody(shown[si]['diff'] ?? ''),
                        ],
                      ]),
                ),
            ]),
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
        Row(children: [
          Expanded(
            child: Text(entry.key,
                style: GoogleFonts.firaCode(
                    fontSize: 11, fontWeight: FontWeight.w700, color: Dt.accent)),
          ),
          TextButton.icon(
            style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 4)),
            icon: const Icon(LucideIcons.undo2, size: 11, color: AppColors.error),
            label: Text('Revert',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    color: AppColors.error,
                    fontWeight: FontWeight.w700)),
            onPressed: () => c.revertSingleFile(entry.key),
          ),
        ]),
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

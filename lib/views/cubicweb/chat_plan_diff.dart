import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../controllers/agent_controller.dart';
import '../../core/colors.dart';
import '../../services/diff/lcs_diff.dart';
import '../../theme/design_tokens.dart';
import 'diff_view.dart';

/// Plan card + diff card for chat (pending review state).
Widget planCard(BuildContext context, bool isDark,
    {VoidCallback? onRevise}) {
  final c = Get.find<AgentController>();
  final busy = c.generating.value || c.fixing.value;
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
        constraints: const BoxConstraints(maxHeight: 280),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
          borderRadius: BorderRadius.circular(10),
        ),
        child: SingleChildScrollView(
          child: MarkdownBody(
            data: c.pendingPlan.value ?? '',
            selectable: true,
            styleSheet: MarkdownStyleSheet(
              p: GoogleFonts.plusJakartaSans(fontSize: 12.5, height: 1.5),
              code: GoogleFonts.firaCode(fontSize: 11.5),
              codeblockDecoration: BoxDecoration(
                color: isDark ? Colors.black38 : const Color(0xFFF3F4F6),
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ),
      ),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(
          child: FilledButton.icon(
            onPressed: busy ? null : () => c.buildFromPlan(),
            icon: const Icon(LucideIcons.hammer, size: 15),
            label: Text(busy ? 'Building…' : 'Build',
                style:
                    GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700)),
            style: FilledButton.styleFrom(backgroundColor: Dt.accent),
          ),
        ),
        if (onRevise != null) ...[
          const SizedBox(width: 8),
          OutlinedButton.icon(
            onPressed: busy ? null : onRevise,
            icon: const Icon(LucideIcons.pencil, size: 13),
            label: Text('Revise',
                style: GoogleFonts.plusJakartaSans(fontSize: 12.5)),
          ),
        ],
        const SizedBox(width: 8),
        OutlinedButton(
          onPressed: busy ? null : () => c.pendingPlan.value = null,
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
        TextButton(
          style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 6)),
          onPressed: () => Get.to(() => DiffView(isDark: isDark, fullPage: true)),
          child: Text('Full diff',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 11, fontWeight: FontWeight.w700, color: Dt.accent)),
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
            onPressed: () async {
              final ok = await Get.dialog<bool>(
                AlertDialog(
                  title: const Text('Revert file?'),
                  content: Text(
                      'Restore "${entry.key}" to its previous state before this change?'),
                  actions: [
                    TextButton(
                        onPressed: () => Get.back(result: false),
                        child: const Text('Cancel')),
                    FilledButton(
                      style: FilledButton.styleFrom(
                          backgroundColor: AppColors.error),
                      onPressed: () => Get.back(result: true),
                      child: const Text('Revert'),
                    ),
                  ],
                ),
              );
              if (ok == true) await c.revertSingleFile(entry.key);
            },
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

/// Build colored diff lines using LCS diff (green = added, red = removed).
Widget diffLines(String oldText, String newText) {
  String capLines(String s) {
    final l = s.split('\n');
    return l.length > 350 ? l.sublist(0, 350).join('\n') : s;
  }

  final lines = buildDiffLines(capLines(oldText), capLines(newText),
      contextLines: 2);
  final spans = <TextSpan>[];
  const maxLines = 120;
  var rendered = 0;

  for (final line in lines) {
    if (rendered >= maxLines) {
      spans.add(TextSpan(
        text: '… (${lines.length - maxLines} more diff lines)\n',
        style: const TextStyle(
            color: Color(0xFF6C7086), fontFamily: 'FiraCode', fontSize: 11),
      ));
      break;
    }
    if (line is CollapsedMarker) {
      spans.add(TextSpan(
        text: '${line.content}\n',
        style: const TextStyle(
            color: Color(0xFF6C7086),
            fontFamily: 'FiraCode',
            fontSize: 10.5,
            height: 1.5),
      ));
    } else {
      final prefix = switch (line.type) {
        DiffLineType.addition => '+ ',
        DiffLineType.deletion => '- ',
        DiffLineType.context => '  ',
      };
      final color = switch (line.type) {
        DiffLineType.addition => const Color(0xFFA6E3A1),
        DiffLineType.deletion => const Color(0xFFF48771),
        DiffLineType.context => const Color(0xFF9399B2),
      };
      spans.add(TextSpan(
        text: '$prefix${line.content}\n',
        style: TextStyle(
            color: color, fontFamily: 'FiraCode', fontSize: 11, height: 1.5),
      ));
    }
    rendered++;
  }
  if (spans.isEmpty || !lines.any((l) => l.isChange)) {
    spans
      ..clear()
      ..add(const TextSpan(
        text: '(no line changes)',
        style: TextStyle(
            color: Color(0xFF6C7086), fontFamily: 'FiraCode', fontSize: 11),
      ));
  }
  return RichText(text: TextSpan(children: spans));
}

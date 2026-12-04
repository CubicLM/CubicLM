/// CubicLM Diff Viewer — renders LCS-based diffs with syntax colouring.
///
/// Used in the agent workspace to show per-file changes with line numbers,
/// add/delete highlighting, collapsible unchanged regions, and a
/// side-by-side mode for Cursor/Windsurf-style review.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/colors.dart';
import '../../services/diff/lcs_diff.dart';

/// One row of a side-by-side diff: the old (left) and new (right) line.
class PairedDiffLine {
  final DiffLine? oldLine;
  final DiffLine? newLine;

  const PairedDiffLine({this.oldLine, this.newLine});

  bool get isMarker =>
      oldLine is CollapsedMarker || newLine is CollapsedMarker;
}

/// Pair deletions with the additions that replace them so a modified line
/// appears on one row instead of two. Pure Dart (unit-testable).
List<PairedDiffLine> pairDiffLines(List<DiffLine> lines) {
  final rows = <PairedDiffLine>[];
  var i = 0;
  while (i < lines.length) {
    final line = lines[i];
    if (line is CollapsedMarker) {
      rows.add(PairedDiffLine(oldLine: line, newLine: line));
      i++;
      continue;
    }
    if (line.type == DiffLineType.deletion) {
      final deletions = <DiffLine>[];
      while (i < lines.length && lines[i].type == DiffLineType.deletion) {
        deletions.add(lines[i]);
        i++;
      }
      final additions = <DiffLine>[];
      while (i < lines.length && lines[i].type == DiffLineType.addition) {
        additions.add(lines[i]);
        i++;
      }
      final count = math.max(deletions.length, additions.length);
      for (var k = 0; k < count; k++) {
        rows.add(PairedDiffLine(
          oldLine: k < deletions.length ? deletions[k] : null,
          newLine: k < additions.length ? additions[k] : null,
        ));
      }
      continue;
    }
    if (line.type == DiffLineType.addition) {
      rows.add(PairedDiffLine(newLine: line));
      i++;
      continue;
    }
    rows.add(PairedDiffLine(oldLine: line, newLine: line));
    i++;
  }
  return rows;
}

/// A single-file diff viewer widget.
class DiffViewer extends StatefulWidget {
  final String filePath;
  final List<DiffLine> lines;
  final int? additions;
  final int? deletions;

  /// Start in side-by-side mode (desktop default via [showDiffDialog]).
  final bool initialSideBySide;

  const DiffViewer({
    super.key,
    required this.filePath,
    required this.lines,
    this.additions,
    this.deletions,
    this.initialSideBySide = false,
  });

  @override
  State<DiffViewer> createState() => _DiffViewerState();
}

class _DiffViewerState extends State<DiffViewer> {
  late bool _sideBySide = widget.initialSideBySide;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final adds = widget.additions ??
        widget.lines.where((l) => l.type == DiffLineType.addition).length;
    final dels = widget.deletions ??
        widget.lines.where((l) => l.type == DiffLineType.deletion).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Header
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: isDark
                ? Colors.white.withValues(alpha: 0.04)
                : Colors.grey.withValues(alpha: 0.08),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
          ),
          child: Row(
            children: [
              Icon(Icons.compare_arrows_rounded,
                  size: 14, color: Theme.of(context).hintColor),
              const SizedBox(width: 6),
              Expanded(
                child: Text(widget.filePath,
                    style: GoogleFonts.firaCode(fontSize: 11),
                    overflow: TextOverflow.ellipsis),
              ),
              if (adds > 0)
                Text('+$adds',
                    style: GoogleFonts.firaCode(
                        fontSize: 11,
                        color: Colors.green,
                        fontWeight: FontWeight.w600)),
              if (adds > 0 && dels > 0) const SizedBox(width: 6),
              if (dels > 0)
                Text('-$dels',
                    style: GoogleFonts.firaCode(
                        fontSize: 11,
                        color: AppColors.error,
                        fontWeight: FontWeight.w600)),
              IconButton(
                tooltip: _sideBySide ? 'Unified diff' : 'Side-by-side diff',
                icon: Icon(
                  _sideBySide
                      ? Icons.view_agenda_outlined
                      : Icons.vertical_split_rounded,
                  size: 16,
                ),
                visualDensity: VisualDensity.compact,
                onPressed: () =>
                    setState(() => _sideBySide = !_sideBySide),
              ),
            ],
          ),
        ),
        // Diff lines
        Container(
          constraints: const BoxConstraints(maxHeight: 400),
          decoration: BoxDecoration(
            border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : Colors.grey.withValues(alpha: 0.2),
            ),
            borderRadius:
                const BorderRadius.vertical(bottom: Radius.circular(8)),
          ),
          child: _sideBySide
              ? _sideBySideList(context, isDark)
              : _unifiedList(context, isDark),
        ),
      ],
    );
  }

  Widget _unifiedList(BuildContext context, bool isDark) {
    return ListView.builder(
      shrinkWrap: true,
      itemCount: widget.lines.length,
      itemBuilder: (_, i) => _diffLine(context, widget.lines[i], isDark),
    );
  }

  Widget _sideBySideList(BuildContext context, bool isDark) {
    final rows = pairDiffLines(widget.lines);
    return ListView.builder(
      shrinkWrap: true,
      itemCount: rows.length,
      itemBuilder: (_, i) {
        final row = rows[i];
        if (row.isMarker) {
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            color: isDark
                ? Colors.white.withValues(alpha: 0.03)
                : Colors.grey.withValues(alpha: 0.06),
            child: Text(
              row.oldLine?.content ?? '',
              style: GoogleFonts.firaCode(
                fontSize: 10,
                color: Theme.of(context).hintColor,
                fontStyle: FontStyle.italic,
              ),
            ),
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                  child: _sideCell(context, row.oldLine, true, isDark)),
              Container(
                width: 1,
                color: isDark ? Colors.white10 : Colors.black12,
              ),
              Expanded(
                  child: _sideCell(context, row.newLine, false, isDark)),
            ],
          ),
        );
      },
    );
  }

  Widget _sideCell(
      BuildContext context, DiffLine? line, bool isOld, bool isDark) {
    final isChange =
        line != null && line.type != DiffLineType.context;
    final bg = line == null
        ? (isDark
            ? Colors.white.withValues(alpha: 0.015)
            : Colors.grey.withValues(alpha: 0.03))
        : isOld && line.type == DiffLineType.deletion
            ? AppColors.error.withValues(alpha: 0.10)
            : !isOld && line.type == DiffLineType.addition
                ? Colors.green.withValues(alpha: 0.12)
                : Colors.transparent;
    final number = line == null
        ? ''
        : '${isOld ? line.oldLine : line.newLine ?? ''}';
    return Container(
      color: bg,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 30,
            child: Text(
              number,
              textAlign: TextAlign.right,
              style: GoogleFonts.firaCode(
                fontSize: 10,
                color: Theme.of(context).hintColor.withValues(alpha: 0.5),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              line?.content ?? '',
              style: GoogleFonts.firaCode(
                fontSize: 11,
                color: isChange
                    ? (isOld
                        ? AppColors.error.withValues(alpha: 0.9)
                        : Colors.green.shade300)
                    : null,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _diffLine(BuildContext context, DiffLine line, bool isDark) {
    Color bg;
    String prefix;
    switch (line.type) {
      case DiffLineType.addition:
        bg = Colors.green.withValues(alpha: 0.12);
        prefix = '+';
      case DiffLineType.deletion:
        bg = AppColors.error.withValues(alpha: 0.10);
        prefix = '-';
      case DiffLineType.context:
        bg = Colors.transparent;
        prefix = ' ';
    }

    final lineNum = line.oldLine ?? line.newLine ?? 0;
    final isCollapsed = line is CollapsedMarker;

    return Container(
      color: bg,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Line number
          SizedBox(
            width: 36,
            child: Text(
              isCollapsed ? '' : '$lineNum',
              style: GoogleFonts.firaCode(
                fontSize: 10,
                color: Theme.of(context).hintColor.withValues(alpha: 0.5),
              ),
              textAlign: TextAlign.right,
            ),
          ),
          const SizedBox(width: 4),
          // Prefix
          SizedBox(
            width: 14,
            child: Text(
              isCollapsed ? '' : prefix,
              style: GoogleFonts.firaCode(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: line.type == DiffLineType.addition
                    ? Colors.green
                    : line.type == DiffLineType.deletion
                        ? AppColors.error
                        : Theme.of(context).hintColor,
              ),
            ),
          ),
          const SizedBox(width: 4),
          // Content
          Expanded(
            child: isCollapsed
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      line.content,
                      style: GoogleFonts.firaCode(
                        fontSize: 10,
                        color: Theme.of(context).hintColor,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  )
                : Text(
                    line.content,
                    style: GoogleFonts.firaCode(
                      fontSize: 11,
                      color: line.type == DiffLineType.addition
                          ? Colors.green.shade300
                          : line.type == DiffLineType.deletion
                              ? AppColors.error.withValues(alpha: 0.9)
                              : null,
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Show full modal diff dialog for a changed file.
Future<void> showDiffDialog(
  BuildContext context, {
  required String filePath,
  required List<DiffLine> lines,
  bool? sideBySide,
}) async {
  final wide = MediaQuery.of(context).size.width >= 900;
  await showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Diff: $filePath', style: GoogleFonts.firaCode(fontSize: 14)),
      content: SizedBox(
        width: wide ? 900 : 600,
        child: SingleChildScrollView(
          child: DiffViewer(
            filePath: filePath,
            lines: lines,
            initialSideBySide: sideBySide ?? wide,
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

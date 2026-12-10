import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../controllers/agent_controller.dart';
import '../../core/colors.dart';
import '../../theme/design_tokens.dart';
import 'browser_view.dart';

/// Live build activity timeline card (v0-style).
/// Extracted from chat_cards.dart — activity/step formatting
/// and the framed per-step detail live here.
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

/// Sum of per-step ins/del stamps in [steps] (this activity card's
/// own files — never the controller's last-run globals, which made
/// every old card show the newest run's +N/-N). Pure — tested.
({int ins, int del}) sumStepDiffs(List<Map<String, String>> steps) {
  var ins = 0, del = 0;
  for (final s in steps) {
    ins += int.tryParse((s['ins'] ?? '').trim()) ?? 0;
    del += int.tryParse((s['del'] ?? '').trim()) ?? 0;
  }
  return (ins: ins, del: del);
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

/// First http(s) URL in a step's text/detail (research source tap).
/// Pure — unit-tested.
String? firstUrlInStep(Map<String, String> s) {
  for (final v in [(s['text'] ?? ''), (s['detail'] ?? '')]) {
    final m = RegExp(r'https?://[^\s)]+').firstMatch(v);
    if (m != null) return m.group(0);
  }
  return null;
}

/// All http(s) URLs in a step (research sources strip).
/// Pure — unit-tested.
List<String> allUrlsInStep(Map<String, String> s) {
  final out = <String>{};
  for (final v in [(s['text'] ?? ''), (s['detail'] ?? '')]) {
    for (final m in RegExp(r'https?://[^\s)]+').allMatches(v)) {
      final u = m.group(0)!;
      if (!out.contains(u)) out.add(u);
    }
  }
  return out.toList();
}

/// Display host for a URL (www. stripped). Pure — unit-tested.
String hostOfUrl(String url) {
  try {
    var h = Uri.parse(url).host.toLowerCase();
    if (h.startsWith('www.')) h = h.substring(4);
    return h.isEmpty ? url : h;
  } catch (_) {
    return url;
  }
}

/// Google favicon service URL for [url] (sz=64). Pure — tested.
String faviconUrlOf(String url) =>
    'https://www.google.com/s2/favicons?domain=${Uri.tryParse(url)?.host ?? ''}&sz=64';

/// One fetched/searched source: favicon chip + host + Open.
/// Tap opens the built-in Browser at [url]. Favicon falls back to
/// a globe icon while loading / on error (no crash, no layout jump).
Widget _sourceChip(String url) {
  final host = hostOfUrl(url);
  return Padding(
    padding: const EdgeInsets.only(top: 6),
    child: InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => Get.to(() => BrowserView(initialUrl: url)),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
        ),
        child: Row(children: [
          SizedBox(
            width: 16,
            height: 16,
            child: Image.network(
              faviconUrlOf(url),
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const Icon(LucideIcons.globe,
                  size: 14, color: Colors.white54),
              loadingBuilder: (_, child, progress) => progress == null
                  ? child
                  : const SizedBox(
                      width: 14,
                      height: 14,
                      child: Icon(LucideIcons.globe,
                          size: 14, color: Colors.white54)),
            ),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(host,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.firaCode(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFFA6E3A1))),
          ),
          const Icon(LucideIcons.externalLink, size: 12, color: Colors.white54),
        ]),
      ),
    ),
  );
}

/// Sources strip for a research step: one favicon chip per URL,
/// capped at 5, each tap opens the source in the built-in Browser.
Widget _sourcesStrip(Map<String, String> step) {
  final urls = allUrlsInStep(step).take(5).toList();
  if (urls.isEmpty) return const SizedBox.shrink();
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final u in urls) _sourceChip(u),
    ],
  );
}

/// Live build activity timeline (v0-style): thinking → files → fixes.
///
/// [liveOverride] marks the CURRENT run's card (the last activity
/// entry while generating/fixing). Snapshot steps are always present
/// on past entries, so "steps == null" alone can never detect a live
/// run — the caller passes liveOverride for the latest entry.
Widget activityCard(BuildContext context, bool isDark,
    {Key? key,
    List<Map<String, String>>? steps,
    bool liveOverride = false,
    void Function(String path)? onOpenFile}) {
  return _ActivityCard(
    key: key,
    isDark: isDark,
    steps: steps,
    liveOverride: liveOverride,
    onOpenFile: onOpenFile,
  );
}

class _ActivityCard extends StatefulWidget {
  final bool isDark;
  final List<Map<String, String>>? steps;
  final bool liveOverride;
  final void Function(String path)? onOpenFile;

  const _ActivityCard({
    super.key,
    required this.isDark,
    this.steps,
    this.liveOverride = false,
    this.onOpenFile,
  });

  @override
  State<_ActivityCard> createState() => _ActivityCardState();
}

class _ActivityCardState extends State<_ActivityCard> {
  // Deep details by default: completed runs stay EXPANDED so the
  // full thinking → files → commands → fixes story remains readable
  // in the chat (users can collapse via the header chevron).
  bool _expanded = true;
  bool _showAll = false;
  final Set<int> _openDetails = <int>{};

  @override
  Widget build(BuildContext context) {
    final c = Get.find<AgentController>();
    final isDark = widget.isDark;
    final live = widget.liveOverride && (c.generating.value || c.fixing.value);
    final activeSteps =
        live ? c.buildSteps.toList() : (widget.steps ?? const []);
    // Legacy heartbeat spam ("Still working… Ns — waiting on the model")
    // persisted by older builds: never re-render those filler rows.
    final cleaned = activeSteps
        .where((s) => !(s['text'] ?? '').contains('waiting on the model'))
        .toList();
    final hiddenCount = cleaned.length > 12 ? cleaned.length - 12 : 0;
    final startOffset = (!_showAll && hiddenCount > 0) ? hiddenCount : 0;
    final shown = startOffset > 0 ? cleaned.sublist(startOffset) : cleaned;
    final d = sumStepDiffs(cleaned);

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
            onTap: live ? null : () => setState(() => _expanded = !_expanded),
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
                Flexible(
                  child: Text(
                      '${cleaned.length} steps'
                      '${formatStepSpan(cleaned).isEmpty ? '' : ' · ${formatStepSpan(cleaned)}'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 10, color: Theme.of(context).hintColor)),
                ),
              ],
              // Per-card totals from THIS card's own file steps.
              if (!live && (d.ins > 0 || d.del > 0)) ...[
                const SizedBox(width: 10),
                Text('+${d.ins}',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 10,
                        color: const Color(0xFF4ADE80),
                        fontWeight: FontWeight.w900)),
                const SizedBox(width: 5),
                Text('-${d.del}',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 10,
                        color: AppColors.error,
                        fontWeight: FontWeight.w900)),
              ],
              const Spacer(),
              if (hiddenCount > 0)
                InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: () => setState(() => _showAll = !_showAll),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    child: Text(
                        _showAll ? 'Show recent' : '+$hiddenCount earlier',
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: Dt.accent)),
                  ),
                ),
              if (!live)
                Icon(
                    _expanded
                        ? LucideIcons.chevronDown
                        : LucideIcons.chevronRight,
                    size: 14,
                    color: Theme.of(context).hintColor),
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
          if (_expanded) const SizedBox(height: 10),
          if (!_expanded && shown.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(shown.last['text'] ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 12, color: Theme.of(context).hintColor)),
            ),
          if (_expanded)
            for (var si = 0; si < shown.length; si++)
              _buildStepRow(context, isDark, c, shown[si], startOffset + si),
          if (c.pendingChanges.isNotEmpty && !live)
            Padding(
              padding: const EdgeInsets.only(top: 8.0),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                      backgroundColor: Dt.accent,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8))),
                  onPressed: () => c.reviewingChanges.value = true,
                  icon: const Icon(LucideIcons.gitCompare, size: 14),
                  label: const Text('Review Changes',
                      style:
                          TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildStepRow(BuildContext context, bool isDark, AgentController c,
      Map<String, String> step, int stepKey) {
    final hasDetail = (step['detail'] ?? '').isNotEmpty ||
        (step['diff'] ?? '').isNotEmpty ||
        firstUrlInStep(step) != null;
    final isOpen = _openDetails.contains(stepKey);
    final url = firstUrlInStep(step);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(6),
            onTap: !hasDetail
                ? null
                : () => setState(() {
                      if (isOpen) {
                        _openDetails.remove(stepKey);
                      } else {
                        _openDetails.add(stepKey);
                      }
                    }),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (url != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: SizedBox(
                      width: 14,
                      height: 14,
                      child: Image.network(
                        faviconUrlOf(url),
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => Icon(
                            stepIcon(step['kind']),
                            size: 13,
                            color: stepColor(step['kind'], context)),
                      ),
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(stepIcon(step['kind']),
                        size: 13, color: stepColor(step['kind'], context)),
                  ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                      (step['kind'] == 'working'
                          ? 'Working'
                          : step['text'] ?? ''),
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 12,
                          height: 1.4,
                          color: isDark
                              ? AppColors.textPrimary.withValues(alpha: 0.85)
                              : Dt.textPrimary.withValues(alpha: 0.85))),
                ),
                if ((step['ins'] ?? '').isNotEmpty ||
                    (step['del'] ?? '').isNotEmpty) ...[
                  const SizedBox(width: 6),
                  Text('+${step['ins'] ?? '0'}',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF4ADE80))),
                  const SizedBox(width: 4),
                  Text('-${step['del'] ?? '0'}',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: AppColors.error)),
                ],
                if (hasDetail)
                  Padding(
                    padding: const EdgeInsets.only(left: 6, top: 2),
                    child: Icon(
                        isOpen
                            ? LucideIcons.chevronDown
                            : LucideIcons.chevronRight,
                        size: 13,
                        color: Theme.of(context).hintColor),
                  ),
                if ((step['ms'] ?? '').isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(left: 8, top: 2),
                    child: Text(formatStepTime(step['ms']),
                        style: GoogleFonts.firaCode(
                            fontSize: 9.5,
                            color: Theme.of(context)
                                .hintColor
                                .withValues(alpha: 0.7))),
                  ),
              ],
            ),
          ),
          if (isOpen && hasDetail)
            Container(
              margin: const EdgeInsets.only(left: 23, top: 6),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1E2E),
                borderRadius: BorderRadius.circular(10),
                border:
                    Border.all(color: Colors.white.withValues(alpha: 0.08)),
              ),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if ((step['path'] ?? '').isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(children: [
                          const Icon(LucideIcons.fileCode2,
                              size: 12, color: Colors.white60),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(step['path'] ?? '',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.firaCode(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFFA6E3A1))),
                          ),
                          if (widget.onOpenFile != null &&
                              (step['path'] ?? '').isNotEmpty)
                            TextButton(
                              style: TextButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  foregroundColor: Dt.accent,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 6)),
                              onPressed: () =>
                                  widget.onOpenFile!(step['path'] ?? ''),
                              child: Text('Open',
                                  style: GoogleFonts.plusJakartaSans(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: Dt.accent)),
                            ),
                          if ((step['path'] ?? '').isNotEmpty &&
                              c.pendingChanges.containsKey(step['path']))
                            TextButton.icon(
                              style: TextButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  foregroundColor: AppColors.error,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 6)),
                              icon: const Icon(LucideIcons.undo2, size: 11),
                              onPressed: () =>
                                  c.revertSingleFile(step['path'] ?? ''),
                              label: Text('Revert',
                                  style: GoogleFonts.plusJakartaSans(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.error)),
                            ),
                        ]),
                      ),
                    if ((step['detail'] ?? '').isNotEmpty)
                      SelectableText(step['detail'] ?? '',
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 11.5,
                              height: 1.55,
                              color: Colors.white.withValues(alpha: 0.9))),
                    _sourcesStrip(step),
                    if ((step['diff'] ?? '').isNotEmpty) ...[
                      if ((step['detail'] ?? '').isNotEmpty)
                        const SizedBox(height: 8),
                      _stepDiffBody(step['diff'] ?? ''),
                    ],
                  ]),
            ),
        ],
      ),
    );
  }
}

/// CubicWeb Builder — Building state for Preview (feature file).
///
/// While the AI builds, Preview shows a BLURRED skeleton of the site
/// with a small center status card (short status line, elapsed time,
/// percent) — like other AI website builders. Raw terminal output
/// never fills the main preview; it lives in the framed mini-terminal
/// box pinned at the bottom (collapsible, Console tab for full view).
part of 'agent_ide_view.dart';

extension _AgentIdeBuildingPane on _AgentIdeViewState {
  /// Building-state preview body: blurred skeleton + status card +
  /// mini terminal box at the bottom.
  Widget _buildingPreviewPane(
      BuildContext context, bool isDark, String? status) {
    final projectName = c.project.value?.name ?? 'Your website';
    return Column(children: [
      Expanded(
        child: Stack(fit: StackFit.expand, children: [
          // Blurred skeleton "site under construction" backdrop.
          ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
            child: _BuildingSkeleton(isDark: isDark, title: projectName),
          ),
          // Soft wash so the skeleton reads as a blur, not content.
          ColoredBox(
              color: (isDark ? const Color(0xFF0B0B10) : const Color(0xFFF4F2ED))
                  .withValues(alpha: 0.45)),
          Center(
            child: _BuildingStatusCard(isDark: isDark, status: status),
          ),
        ]),
      ),
      _PreviewMiniTerminal(
        isDark: isDark,
        colorFor: _termColor,
        onConsole: () => _refresh(() => _tab = 'console'),
      ),
    ]);
  }
}

/// Overall build progress 0–99 (100 only once a `done` step lands).
/// Derived from the step kinds/text observed so far — monotonic by
/// construction because steps only accumulate during a run. Pure —
/// unit-tested.
int buildingPercent(List<Map<String, String>> steps, String? status) {
  var p = 8;
  var fileSteps = 0;
  var done = false;
  final buf = StringBuffer(status ?? '');
  for (final s in steps) {
    final kind = s['kind'] ?? '';
    buf.write(' ${s['text'] ?? ''}');
    if (kind == 'file') fileSteps++;
    if (kind == 'thinking') p = p < 15 ? 15 : p;
    if (kind == 'done') done = true;
  }
  if (fileSteps > 0) {
    final fromFiles = 15 + fileSteps * 7;
    if (fromFiles > p) p = fromFiles > 62 ? 62 : fromFiles;
  }
  final text = buf.toString().toLowerCase();
  bool hasAny(List<String> words) => words.any(text.contains);
  if (hasAny(['install', 'npm', 'pip', 'dependencies', 'downloading'])) {
    if (p < 70) p = 70;
  }
  if (hasAny(['compil', 'bundl', 'building', 'generating'])) {
    if (p < 80) p = 80;
  }
  if (hasAny(['preview', 'serving', 'live', 'localhost', 'ready'])) {
    if (p < 90) p = 90;
  }
  if (hasAny(['fix', 'repair', 'error', 'diagnos'])) {
    if (p < 55) p = 55;
  }
  if (done) return 100;
  return p > 99 ? 99 : p;
}

/// Formats an elapsed [Duration] as M:SS (or H:MM:SS). Pure — tested.
String formatElapsed(Duration d) {
  final s = d.inSeconds < 0 ? 0 : d.inSeconds;
  final h = s ~/ 3600;
  String two(int n) => n.toString().padLeft(2, '0');
  if (h > 0) return '$h:${two((s % 3600) ~/ 60)}:${two(s % 60)}';
  return '${s ~/ 60}:${two(s % 60)}';
}

/// Blurred fake-site skeleton used behind the building overlay.
class _BuildingSkeleton extends StatelessWidget {
  const _BuildingSkeleton({required this.isDark, required this.title});
  final bool isDark;
  final String title;

  @override
  Widget build(BuildContext context) {
    final bar = isDark ? Colors.white.withValues(alpha: 0.10) : Colors.black.withValues(alpha: 0.08);
    final accentBar = Dt.accent.withValues(alpha: 0.35);
    Widget rowBar(double w, double h, [Color? c]) => Container(
          width: w,
          height: h,
          decoration: BoxDecoration(
              color: c ?? bar, borderRadius: BorderRadius.circular(6)),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 36, 28, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
              width: 26, height: 26,
              decoration: BoxDecoration(color: accentBar, borderRadius: BorderRadius.circular(8))),
          const SizedBox(width: 12),
          rowBar(90, 12),
          const Spacer(),
          rowBar(52, 10), const SizedBox(width: 14),
          rowBar(52, 10), const SizedBox(width: 14),
          rowBar(64, 22, Dt.accent.withValues(alpha: 0.5)),
        ]),
        const SizedBox(height: 52),
        Center(child: rowBar(230, 26)),
        const SizedBox(height: 14),
        Center(child: rowBar(300, 13)),
        const SizedBox(height: 10),
        Center(child: rowBar(200, 13)),
        const SizedBox(height: 22),
        Center(child: rowBar(140, 36, Dt.accent.withValues(alpha: 0.55))),
        const SizedBox(height: 40),
        Expanded(
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (var i = 0; i < 3; i++) ...[
              Expanded(
                child: Column(children: [
                  Container(
                      height: 84,
                      decoration: BoxDecoration(
                          color: bar, borderRadius: BorderRadius.circular(12))),
                  const SizedBox(height: 10),
                  rowBar(120, 11),
                  const SizedBox(height: 6),
                  rowBar(90, 10),
                ]),
              ),
              if (i < 2) const SizedBox(width: 16),
            ],
          ]),
        ),
        Center(
          child: Text(title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: (isDark ? Colors.white : Dt.textPrimary)
                      .withValues(alpha: 0.35))),
        ),
      ]),
    );
  }
}

/// Small center status card: spinner, SHORT status line, percent bar,
/// elapsed timer. Ticks itself so the timer advances even when the
/// parent build is quiet.
class _BuildingStatusCard extends StatefulWidget {
  const _BuildingStatusCard({required this.isDark, required this.status});
  final bool isDark;
  final String? status;

  @override
  State<_BuildingStatusCard> createState() => _BuildingStatusCardState();
}

class _BuildingStatusCardState extends State<_BuildingStatusCard> {
  Timer? _timer;
  final DateTime _startedAt = DateTime.now();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Get.find<AgentController>();
    final steps = c.buildSteps.toList();
    // Elapsed since the run's first step (falls back to card mount).
    var start = _startedAt;
    for (final s in steps) {
      final ms = int.tryParse(s['ms'] ?? '');
      if (ms != null) {
        start = DateTime.fromMillisecondsSinceEpoch(ms);
        break;
      }
    }
    final elapsed = DateTime.now().difference(start);
    final status = widget.status;
    final lastStep = steps.isEmpty ? null : steps.last['text'];
    final headline = (status != null && status.isNotEmpty)
        ? status
        : (lastStep != null && lastStep.isNotEmpty ? lastStep : 'Building your website…');
    final percent = buildingPercent(steps, status);

    return Container(
      constraints: const BoxConstraints(maxWidth: 340),
      margin: const EdgeInsets.symmetric(horizontal: 24),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      decoration: BoxDecoration(
        color: (widget.isDark ? const Color(0xFF141419) : Colors.white)
            .withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: widget.isDark
                ? Colors.white.withValues(alpha: 0.10)
                : Dt.hairline),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: widget.isDark ? 0.45 : 0.10),
              blurRadius: 24,
              offset: const Offset(0, 10)),
        ],
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
                color: Dt.accent.withValues(alpha: 0.14),
                shape: BoxShape.circle),
            child: const Padding(
              padding: EdgeInsets.all(9),
              child: CircularProgressIndicator(strokeWidth: 2.4),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(headline,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    height: 1.35,
                    color: widget.isDark ? Colors.white : Dt.textPrimary)),
          ),
        ]),
        const SizedBox(height: 14),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: percent / 100,
            minHeight: 6,
            backgroundColor: widget.isDark
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.black.withValues(alpha: 0.07),
            valueColor: const AlwaysStoppedAnimation<Color>(Dt.accent),
          ),
        ),
        const SizedBox(height: 9),
        Row(children: [
          Text('$percent%',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: Dt.accent)),
          const SizedBox(width: 10),
          Icon(LucideIcons.clock, size: 12, color: Theme.of(context).hintColor),
          const SizedBox(width: 4),
          Text(formatElapsed(elapsed),
              style: GoogleFonts.firaCode(
                  fontSize: 11.5, color: Theme.of(context).hintColor)),
          const Spacer(),
          Text('Live preview soon…',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 11, color: Theme.of(context).hintColor)),
        ]),
      ]),
    );
  }
}

/// Framed mini-terminal box pinned under the building preview:
/// header (last line + Console shortcut + collapse) and the latest
/// terminal lines. Full output stays in the Console tab.
class _PreviewMiniTerminal extends StatefulWidget {
  const _PreviewMiniTerminal({
    required this.isDark,
    required this.colorFor,
    required this.onConsole,
  });
  final bool isDark;
  final Color Function(String line) colorFor;
  final VoidCallback onConsole;

  @override
  State<_PreviewMiniTerminal> createState() => _PreviewMiniTerminalState();
}

class _PreviewMiniTerminalState extends State<_PreviewMiniTerminal> {
  bool _open = true;

  @override
  Widget build(BuildContext context) {
    final c = Get.find<AgentController>();
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      decoration: BoxDecoration(
        color: const Color(0xFF101014),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => setState(() => _open = !_open),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(children: [
              const Icon(LucideIcons.terminal, size: 14, color: Dt.accent),
              const SizedBox(width: 8),
              const Text('Terminal',
                  style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: Colors.white)),
              const SizedBox(width: 10),
              Expanded(
                child: Obx(() {
                  final lines = c.terminal.toList();
                  final last = lines.isEmpty ? 'Waiting for output…' : lines.last;
                  return Text(last,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.firaCode(
                          fontSize: 10.5, color: Colors.white54));
                }),
              ),
              TextButton(
                style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    foregroundColor: Dt.accent,
                    padding: const EdgeInsets.symmetric(horizontal: 6)),
                onPressed: widget.onConsole,
                child: Text('Console',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Dt.accent)),
              ),
              Icon(_open ? LucideIcons.chevronDown : LucideIcons.chevronRight,
                  size: 15, color: Colors.white54),
            ]),
          ),
        ),
        if (_open) ...[
          const Divider(height: 1, color: Colors.white10),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 118),
            child: Obx(() {
              final all = c.terminal.toList();
              final shown = all.length > 6 ? all.sublist(all.length - 6) : all;
              if (shown.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.fromLTRB(12, 10, 12, 12),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text('No terminal output yet.',
                        style: TextStyle(fontSize: 11, color: Colors.white38)),
                  ),
                );
              }
              return ListView.builder(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                itemCount: shown.length,
                itemBuilder: (_, i) {
                  final line = shown[i];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(line,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.firaCode(
                            fontSize: 10.5,
                            height: 1.45,
                            color: widget.colorFor(line))),
                  );
                },
              );
            }),
          ),
        ],
      ]),
    );
  }
}

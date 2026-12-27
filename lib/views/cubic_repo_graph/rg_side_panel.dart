part of '../cubic_repo_graph_view.dart';

// ── Intelligence panel (Architecture + Security) ─────────────────────────

class RgIntelligenceSheet extends StatefulWidget {
  final RgProjectData project;
  final RgDerived derived;
  final void Function(String path, {int? line}) onOpenCode;
  final void Function(String path) onSelectNode;

  const RgIntelligenceSheet({
    super.key,
    required this.project,
    required this.derived,
    required this.onOpenCode,
    required this.onSelectNode,
  });

  @override
  State<RgIntelligenceSheet> createState() => _RgIntelligenceSheetState();
}

class _RgIntelligenceSheetState extends State<RgIntelligenceSheet> {
  int _tab = 0; // 0 architecture, 1 security
  String _securityFilter = 'All';

  RgProjectData get project => widget.project;
  RgDerived get derived => widget.derived;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return DraggableScrollableSheet(
      initialChildSize: 0.88,
      minChildSize: 0.5,
      maxChildSize: 0.96,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: isDark ? Dt.cardDark : Dt.card,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            border: Border.all(color: Dt.hairline),
          ),
          child: Column(
            children: [
              const SizedBox(height: 8),
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: Dt.hairline,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 8, 6),
                child: Row(
                  children: [
                    Icon(LucideIcons.network, size: 18, color: Dt.accent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Intelligence',
                              style: appFont(
                                  fontWeight: FontWeight.w800, fontSize: 16)),
                          Text(project.name,
                              style: appFont(
                                  fontSize: 11, color: Dt.textSecondary)),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(LucideIcons.x, size: 18),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: _tabButton('Architecture', LucideIcons.layers, 0),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _tabButton(
                        'Security${derived.issues.isEmpty ? '' : ' (${derived.issues.length})'}',
                        LucideIcons.shieldAlert,
                        1,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Expanded(
                child: _tab == 0
                    ? _buildArchitecture(context)
                    : _buildSecurity(context),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _tabButton(String label, IconData icon, int index) {
    final selected = _tab == index;
    return InkWell(
      onTap: () => setState(() => _tab = index),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: selected
              ? Dt.accent.withValues(alpha: 0.14)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
              color: selected ? Dt.accent : Dt.hairline, width: 1.2),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 14, color: selected ? Dt.accent : Dt.textSecondary),
            const SizedBox(width: 6),
            Text(label,
                style: appFont(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: selected ? Dt.accent : Dt.textSecondary)),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String title, IconData icon, {String? badge}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 16, 0, 8),
      child: Row(
        children: [
          Icon(icon, size: 14, color: Dt.accent),
          const SizedBox(width: 6),
          Text(title.toUpperCase(),
              style: appFont(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: Dt.textSecondary)),
          if (badge != null) ...[
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: Dt.pillMuted,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(badge,
                  style: appFont(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      color: Dt.textSecondary)),
            ),
          ],
        ],
      ),
    );
  }

  // ── Architecture tab ────────────────────────────────────────────────
  Widget _buildArchitecture(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final stats = <(String, String, Color)>[
      ('${project.files.where((f) => !f.isBinary).length}', 'Files', Dt.accent),
      ('${project.dependencies.length}', 'Links', const Color(0xFF8B5CF6)),
      ('${derived.orphans.length}', 'Orphans', const Color(0xFF9CA3AF)),
      ('${derived.cycles.length}', 'Cycles', const Color(0xFFF59E0B)),
      ('${project.totalLines}', 'Lines', const Color(0xFF22C55E)),
      ('${derived.notes.length}', 'Notes', const Color(0xFFEAB308)),
    ];
    final templateNotes = derived.notes;
    final folders = <String, List<RgFileNode>>{};
    for (final f in project.files) {
      final folder = f.folderPath.isEmpty ? '/' : f.folderPath;
      (folders[folder] ??= []).add(f);
    }
    final sortedFolders = folders.keys.toList()..sort();
    final topConnected = derived.connections.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return ListView(
      controller: PrimaryScrollController.maybeOf(context),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        _sectionTitle('Architecture assessment', LucideIcons.activity),
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 1.55,
          children: [
            for (final s in stats)
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: isDark ? Dt.pillMutedDark : Dt.pillMuted,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Dt.hairline),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(s.$1,
                        style: appFont(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: s.$3)),
                    Text(s.$2,
                        style: appFont(
                            fontSize: 10.5, color: Dt.textSecondary)),
                  ],
                ),
              ),
          ],
        ),
        if (project.entryPoints.isNotEmpty) ...[
          _sectionTitle('Entry points', LucideIcons.zap,
              badge: '${project.entryPoints.length}'),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final p in project.entryPoints)
                ActionChip(
                  visualDensity: VisualDensity.compact,
                  backgroundColor:
                      isDark ? Dt.pillMutedDark : Dt.pillMuted,
                  labelStyle: appFont(fontSize: 10.5, color: Dt.textPrimary),
                  label: Text(p),
                  onPressed: () => widget.onOpenCode(p),
                ),
            ],
          ),
        ],
        if (derived.cycles.isNotEmpty) ...[
          _sectionTitle('Circular reference warning', LucideIcons.refreshCw,
              badge: '${derived.cycles.length}'),
          for (final cycle in derived.cycles.take(8))
            Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFF59E0B).withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                    color: const Color(0xFFF59E0B).withValues(alpha: 0.4)),
              ),
              child: Text(cycle.join(' → '),
                  style: appFont(fontSize: 11.5, height: 1.35)),
            ),
        ],
        _sectionTitle('Files', LucideIcons.folderTree,
            badge: '${project.files.length}'),
        for (final folder in sortedFolders)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Material(
              color: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: const BorderSide(color: Dt.hairline),
              ),
              clipBehavior: Clip.antiAlias,
              child: ExpansionTile(
              initiallyExpanded: folder == '/' || sortedFolders.length <= 4,
              tilePadding: const EdgeInsets.symmetric(horizontal: 10),
              childrenPadding: const EdgeInsets.only(bottom: 4),
              dense: true,
              title: Row(
                children: [
                  Icon(LucideIcons.folder, size: 14, color: Dt.accent),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(folder,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: appFont(
                            fontSize: 12.5, fontWeight: FontWeight.w700)),
                  ),
                  Text('${folders[folder]!.length}',
                      style: appFont(fontSize: 11, color: Dt.textPlaceholder)),
                ],
              ),
              children: [
                for (final f in folders[folder]!)
                  _fileTreeRow(context, f, isDark),
              ],
              ),
            ),
          ),
        if (topConnected.isNotEmpty) ...[
          _sectionTitle('High concentration clusters', LucideIcons.flame),
          for (final c in derived.clusters.take(6))
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(c.folder,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: appFont(fontSize: 12)),
                  ),
                  Text('${c.files} files · ${c.connections} links',
                      style: appFont(
                          fontSize: 11, color: Dt.textSecondary)),
                ],
              ),
            ),
          const SizedBox(height: 6),
          for (final e in topConnected.take(6))
            InkWell(
              onTap: () => widget.onOpenCode(e.key),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    const Icon(LucideIcons.gitCommit,
                        size: 13, color: Dt.textPlaceholder),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(e.key,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: appFont(fontSize: 11.5)),
                    ),
                    Text('${e.value}',
                        style: appFont(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Dt.accent)),
                  ],
                ),
              ),
            ),
        ],
        const SizedBox(height: 8),
        _sectionTitle('Complexity vectors', LucideIcons.gauge,
            badge: derived.complexity.isEmpty
                ? null
                : '${derived.complexity.length}'),
        if (derived.complexity.isEmpty)
          Text('No complexity data for this language set.',
              style: appFont(fontSize: 12, color: Dt.textPlaceholder))
        else
          for (final entry in derived.complexity.entries.take(8))
            _complexityRow(entry.value),
        const SizedBox(height: 8),
        _sectionTitle('Code notes', LucideIcons.messageSquare,
            badge: templateNotes.isEmpty ? null : '${templateNotes.length}'),
        if (templateNotes.isEmpty)
          Text('No TODO/FIXME notes found.',
              style: appFont(fontSize: 12, color: Dt.textPlaceholder))
        else
          for (final n in templateNotes.take(20))
            InkWell(
              onTap: () => widget.onOpenCode(n.file, line: n.line),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 5, vertical: 1),
                      decoration: BoxDecoration(
                        color: n.type == 'FIXME'
                            ? const Color(0xFFEF4444).withValues(alpha: 0.15)
                            : Dt.accent.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(n.type,
                          style: appFont(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              color: n.type == 'FIXME'
                                  ? const Color(0xFFEF4444)
                                  : Dt.accent)),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text('${n.text} — ${n.file}:${n.line}',
                          style: appFont(fontSize: 11.5, height: 1.3)),
                    ),
                  ],
                ),
              ),
            ),
        if (derived.pipelines.isNotEmpty) ...[
          _sectionTitle('CI/CD pipelines', LucideIcons.workflow,
              badge: '${derived.pipelines.length}'),
          for (final p in derived.pipelines)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                '${p.name} · ${p.file}${p.triggers.isEmpty ? '' : ' · ${p.triggers.join(', ')}'}',
                style: appFont(fontSize: 11.5),
              ),
            ),
        ],
        if (derived.envKeys.isNotEmpty) ...[
          _sectionTitle('Environment keys (values hidden)',
              LucideIcons.keyRound, badge: '${derived.envKeys.length}'),
          for (final e in derived.envKeys)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text('${e.file}: ${e.keys.join(', ')}',
                  style: appFont(fontSize: 11.5)),
            ),
        ],
        if (derived.duplicates.isNotEmpty) ...[
          _sectionTitle('Duplicate files', LucideIcons.copy,
              badge: '${derived.duplicates.length}'),
          Builder(builder: (_) {
            final seen = <String>{};
            final rows = <String>[];
            derived.duplicates.forEach((path, others) {
              final key = ([path, ...others]..sort()).join('|');
              if (seen.add(key)) rows.add([path, ...others].join('  =  '));
            });
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final r in rows.take(8))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(r, style: appFont(fontSize: 11.5)),
                  ),
              ],
            );
          }),
        ],
        const SizedBox(height: 12),
        if (derived.issues.isNotEmpty)
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => setState(() => _tab = 1),
              icon: const Icon(LucideIcons.shieldAlert, size: 16),
              label: Text(
                  'View security fractures (${derived.issues.length})'),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFEF4444),
                side: BorderSide(
                    color: const Color(0xFFEF4444).withValues(alpha: 0.5)),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
      ],
    );
  }

  Widget _fileTreeRow(BuildContext context, RgFileNode f, bool isDark) {
    final color = Color(RgFileTypes.colorOf(f.extension));
    final isOrphan = derived.orphans.contains(f.path);
    final isTest = derived.tests.contains(f.path);
    final isConfig = derived.configs.contains(f.path);
    final issues = derived.issuesByFile[f.path] ?? const [];
    return InkWell(
      onTap: () => widget.onOpenCode(f.path),
      onLongPress: () => widget.onSelectNode(f.path),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Row(
          children: [
            Container(
              width: 26,
              height: 22,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                RgFileTypes.badgeOf(f.extension),
                style: appFont(
                    fontSize: 8,
                    fontWeight: FontWeight.w800,
                    color: color),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(f.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: appFont(
                          fontSize: 12,
                          fontWeight: isOrphan ? FontWeight.w400 : FontWeight.w600,
                          fontStyle:
                              isOrphan ? FontStyle.italic : FontStyle.normal,
                          color: isOrphan
                              ? Dt.textPlaceholder
                              : (isDark ? Colors.white : Dt.textPrimary))),
                  Text('${f.language} · ${f.lineCount} lines',
                      style: appFont(
                          fontSize: 9.5, color: Dt.textPlaceholder)),
                ],
              ),
            ),
            if (f.isEntryPoint)
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Icon(LucideIcons.zap, size: 12, color: Dt.accent),
              ),
            if (isTest)
              const Padding(
                padding: EdgeInsets.only(left: 4),
                child: Icon(LucideIcons.beaker, size: 12,
                    color: Color(0xFF22C55E)),
              ),
            if (isConfig)
              const Padding(
                padding: EdgeInsets.only(left: 4),
                child: Icon(LucideIcons.settings, size: 12,
                    color: Dt.textPlaceholder),
              ),
            if (isOrphan)
              const Padding(
                padding: EdgeInsets.only(left: 4),
                child: Icon(LucideIcons.ghost, size: 12,
                    color: Dt.textPlaceholder),
              ),
            if (issues.isNotEmpty)
              const Padding(
                padding: EdgeInsets.only(left: 4),
                child: Icon(LucideIcons.shieldAlert,
                    size: 12, color: Color(0xFFEF4444)),
              ),
            if (project.fileOrder[f.path] != null)
              Padding(
                padding: const EdgeInsets.only(left: 5),
                child: Text('#${project.fileOrder[f.path]}',
                    style: appFont(
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        color: Dt.textPlaceholder)),
              ),
          ],
        ),
      ),
    );
  }

  Widget _complexityRow(RgComplexity c) {
    final color = switch (c.level) {
      'Critical' => const Color(0xFFEF4444),
      'High' => const Color(0xFFF59E0B),
      'Medium' => const Color(0xFFEAB308),
      _ => const Color(0xFF22C55E),
    };
    return InkWell(
      onTap: () => widget.onOpenCode(c.file),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(c.file,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: appFont(fontSize: 11.5)),
                ),
                Text('${c.score} · ${c.level}',
                    style: appFont(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: color)),
              ],
            ),
            const SizedBox(height: 3),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: c.score / 100,
                minHeight: 4,
                backgroundColor: Dt.hairline,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Security tab ────────────────────────────────────────────────────
  Widget _buildSecurity(BuildContext context) {
    final issues = derived.issues;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final counts = <RgSeverity, int>{
      for (final s in RgSeverity.values)
        s: issues.where((i) => i.severity == s).length,
    };
    final filters = ['All', 'Critical', 'High', 'Warning', 'Info'];
    final visible = _securityFilter == 'All'
        ? issues
        : issues.where((i) => i.severity.label == _securityFilter).toList();

    if (issues.isEmpty) {
      return ListView(
        controller: PrimaryScrollController.maybeOf(context),
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: const Color(0xFF22C55E).withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                  color: const Color(0xFF22C55E).withValues(alpha: 0.4)),
            ),
            child: Column(
              children: [
                const Icon(LucideIcons.checkCircle2,
                    size: 34, color: Color(0xFF22C55E)),
                const SizedBox(height: 8),
                Text('No security issues detected',
                    style: appFont(
                        fontWeight: FontWeight.w700, fontSize: 14)),
                const SizedBox(height: 4),
                Text('Always use .env files for sensitive data.',
                    style: appFont(
                        fontSize: 12, color: Dt.textSecondary)),
              ],
            ),
          ),
        ],
      );
    }

    // Group visible issues by severity then file.
    final grouped = <RgSeverity, Map<String, List<RgSecurityIssue>>>{};
    for (final issue in visible) {
      ((grouped[issue.severity] ??= {})[issue.file] ??= []).add(issue);
    }
    return ListView(
      controller: PrimaryScrollController.maybeOf(context),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            _severityCount('Critical', counts[RgSeverity.critical] ?? 0,
                const Color(0xFFEF4444)),
            _severityCount('High', counts[RgSeverity.high] ?? 0,
                const Color(0xFFF97316)),
            _severityCount('Warning', counts[RgSeverity.warning] ?? 0,
                const Color(0xFFEAB308)),
            _severityCount('Info', counts[RgSeverity.info] ?? 0,
                const Color(0xFF38BDF8)),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Scanned ${project.files.where((f) => !f.isBinary).length} text files. Matched values are masked — secrets never leave this screen.',
          style: appFont(fontSize: 11, color: Dt.textSecondary),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final f in filters)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(f, style: appFont(fontSize: 11)),
                    selected: _securityFilter == f,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _securityFilter = f),
                    selectedColor: Dt.accent,
                    labelStyle: appFont(
                        fontSize: 11,
                        color: _securityFilter == f
                            ? Colors.white
                            : Dt.textPrimary,
                        fontWeight: FontWeight.w600),
                  ),
                ),
            ],
          ),
        ),
        for (final severity in RgSeverity.values)
          if (grouped[severity] != null)
            ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(0, 14, 0, 6),
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: _severityColor(severity),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${severity.label.toUpperCase()} (${visible.where((i) => i.severity == severity).length})',
                      style: appFont(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                          color: _severityColor(severity)),
                    ),
                  ],
                ),
              ),
              for (final entry in grouped[severity]!.entries)
                Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  decoration: BoxDecoration(
                    color: isDark ? Dt.pillMutedDark : Dt.pillMuted,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Dt.hairline),
                  ),
                  child: Column(
                    children: [
                      InkWell(
                        onTap: () => widget.onOpenCode(entry.key,
                            line: entry.value.first.line > 0
                                ? entry.value.first.line
                                : 1),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(entry.key,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: appFont(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700)),
                              ),
                              Text(
                                  '${entry.value.length} issue${entry.value.length == 1 ? '' : 's'}',
                                  style: appFont(
                                      fontSize: 10, color: Dt.textPlaceholder)),
                            ],
                          ),
                        ),
                      ),
                      for (final issue in entry.value)
                        InkWell(
                          onTap: () => showModalBottomSheet<void>(
                            context: context,
                            isScrollControlled: true,
                            backgroundColor: Colors.transparent,
                            builder: (_) => RgSecurityIssueSheet(
                                issue: issue, project: project),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Padding(
                                  padding: EdgeInsets.only(top: 2),
                                  child: Icon(LucideIcons.cornerDownRight,
                                      size: 12, color: Dt.textPlaceholder),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${issue.secretType}${issue.line > 0 ? ' · line ${issue.line}' : ''}',
                                        style: appFont(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600),
                                      ),
                                      if (issue.maskedMatch.isNotEmpty)
                                        Text(issue.maskedMatch,
                                            style: appFont(
                                                fontSize: 10,
                                                color: Dt.textSecondary)),
                                    ],
                                  ),
                                ),
                                const Icon(LucideIcons.chevronRight,
                                    size: 14, color: Dt.textPlaceholder),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (_) => RgSecurityReportSheet(
                  project: project, issues: issues),
            ),
            icon: const Icon(LucideIcons.fileText, size: 15),
            label: const Text('View full security report'),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
          ),
        ),
      ],
    );
  }

  Widget _severityCount(String label, int count, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text('$label $count',
          style: appFont(
              fontSize: 11, fontWeight: FontWeight.w700, color: color)),
    );
  }

  Color _severityColor(RgSeverity s) => switch (s) {
        RgSeverity.critical => const Color(0xFFEF4444),
        RgSeverity.high => const Color(0xFFF97316),
        RgSeverity.warning => const Color(0xFFEAB308),
        RgSeverity.info => const Color(0xFF38BDF8),
      };
}

// ── Full security report sheet ───────────────────────────────────────────

class RgSecurityReportSheet extends StatelessWidget {
  final RgProjectData project;
  final List<RgSecurityIssue> issues;
  const RgSecurityReportSheet({
    super.key,
    required this.project,
    required this.issues,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final counts = <RgSeverity, int>{
      for (final s in RgSeverity.values)
        s: issues.where((i) => i.severity == s).length,
    };
    return DraggableScrollableSheet(
      initialChildSize: 0.86,
      minChildSize: 0.5,
      maxChildSize: 0.96,
      expand: false,
      builder: (context, controller) {
        return Container(
          decoration: BoxDecoration(
            color: isDark ? Dt.cardDark : Dt.card,
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(20)),
            border: Border.all(color: Dt.hairline),
          ),
          child: ListView(
            controller: controller,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
            children: [
              Row(
                children: [
                  Icon(LucideIcons.shieldAlert,
                      size: 18, color: Dt.accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('Security Scan Report',
                        style: appFont(
                            fontWeight: FontWeight.w800, fontSize: 16)),
                  ),
                  IconButton(
                    icon: const Icon(LucideIcons.x, size: 18),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              Text(
                'Scanned ${project.files.where((f) => !f.isBinary).length} files · Found ${issues.length} issue${issues.length == 1 ? '' : 's'}',
                style: appFont(fontSize: 12, color: Dt.textSecondary),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () async {
                      final md = RgExport.markdown(project, issues: issues);
                      final saved = await ExportFile.saveText(
                        text: md,
                        fileName: '${_safeFileName(project.name)}-security-report.md',
                        mimeType: 'text/markdown',
                      );
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                            content: Text(saved == null
                                ? 'Could not save report.'
                                : 'Saved security report.')));
                      }
                    },
                    icon: const Icon(LucideIcons.fileText, size: 14),
                    label: const Text('Export Markdown'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final bytes = await buildRgPdfReport(project, issues);
                      final saved = await ExportFile.saveBytes(
                        bytes: bytes,
                        fileName: '${_safeFileName(project.name)}-security-report.pdf',
                        mimeType: 'application/pdf',
                      );
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                            content: Text(saved == null
                                ? 'Could not save PDF.'
                                : 'Saved security PDF.')));
                      }
                    },
                    icon: const Icon(LucideIcons.fileDown, size: 14),
                    label: const Text('Export PDF'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (issues.isEmpty)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF22C55E).withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text('✅ No security issues detected',
                      style: appFont(fontWeight: FontWeight.w700)),
                )
              else ...[
                Text('SUMMARY',
                    style: appFont(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: Dt.textSecondary)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    for (final s in RgSeverity.values)
                      Expanded(
                        child: Container(
                          margin: const EdgeInsets.only(right: 6),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          decoration: BoxDecoration(
                            color: _sevColor(s).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                                color: _sevColor(s).withValues(alpha: 0.4)),
                          ),
                          child: Column(
                            children: [
                              Text('${counts[s] ?? 0}',
                                  style: appFont(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 16,
                                      color: _sevColor(s))),
                              Text(s.label,
                                  style: appFont(
                                      fontSize: 9.5,
                                      color: Dt.textSecondary)),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                for (final issue in issues)
                  Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Dt.hairline),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: _sevColor(issue.severity)
                                .withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(issue.severity.label,
                              style: appFont(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  color: _sevColor(issue.severity))),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(issue.secretType,
                                  style: appFont(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700)),
                              const SizedBox(height: 2),
                              Text(
                                '${issue.file}${issue.line > 0 ? ':${issue.line}' : ''}${issue.maskedMatch.isEmpty ? '' : ' · ${issue.maskedMatch}'}',
                                style: appFont(
                                    fontSize: 11, color: Dt.textSecondary),
                              ),
                            ],
                          ),
                        ),
                        Text('Exposed',
                            style: appFont(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: _sevColor(issue.severity))),
                      ],
                    ),
                  ),
              ],
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Dt.accent.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Dt.hairline),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('General best practices',
                        style: appFont(
                            fontWeight: FontWeight.w700, fontSize: 12.5)),
                    const SizedBox(height: 6),
                    for (final line in const [
                      'Never commit .env files — add them to .gitignore',
                      'Use environment variables for all secrets',
                      'Rotate any key that was ever committed',
                      'Enable GitHub secret scanning / push protection',
                      'Consider GitGuardian, truffleHog or gitleaks in CI',
                    ])
                      Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Text('• $line',
                            style: appFont(
                                fontSize: 11.5, color: Dt.textSecondary)),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  static Color _sevColor(RgSeverity s) => switch (s) {
        RgSeverity.critical => const Color(0xFFEF4444),
        RgSeverity.high => const Color(0xFFF97316),
        RgSeverity.warning => const Color(0xFFEAB308),
        RgSeverity.info => const Color(0xFF38BDF8),
      };
}

String _safeFileName(String name) {
  final clean = name.replaceAll(RegExp(r'[\\/:*?"<>|\s]+'), '-');
  return clean.isEmpty ? 'repo-graph' : clean;
}

Future<Uint8List> buildRgPdfReport(
    RgProjectData project, List<RgSecurityIssue>? issues) async {
  final doc = pw.Document();
  final markdown = RgExport.markdown(project, issues: issues);
  final lines = markdown.split('\n');
  doc.addPage(
    pw.MultiPage(
      pageFormat: pdf.PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      build: (context) {
        final widgets = <pw.Widget>[];
        for (final raw in lines) {
          final line = raw.trimRight();
          if (line.isEmpty) {
            widgets.add(pw.SizedBox(height: 4));
            continue;
          }
          if (line.startsWith('# ')) {
            widgets.add(pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 8),
              child: pw.Text(line.substring(2),
                  style:
                      pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
            ));
          } else if (line.startsWith('## ')) {
            widgets.add(pw.Padding(
              padding: const pw.EdgeInsets.only(top: 10, bottom: 4),
              child: pw.Text(line.substring(3),
                  style:
                      pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
            ));
          } else if (line.startsWith('### ')) {
            widgets.add(pw.Padding(
              padding: const pw.EdgeInsets.only(top: 6, bottom: 2),
              child: pw.Text(line.substring(4),
                  style:
                      pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
            ));
          } else if (line.startsWith('|')) {
            // Compact table rows as monospace lines.
            widgets.add(pw.Text(line,
                style: const pw.TextStyle(fontSize: 8)));
          } else {
            final text = line.replaceAll('**', '').replaceAll('`', '');
            widgets.add(pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 1.5),
              child: pw.Text(text, style: const pw.TextStyle(fontSize: 9.5)),
            ));
          }
        }
        return widgets;
      },
    ),
  );
  return doc.save();
}

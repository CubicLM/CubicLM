part of '../cubic_repo_graph_view.dart';

// ── Customize sheet ──────────────────────────────────────────────────────

class RgCustomizeSheet extends StatefulWidget {
  final String themeId;
  final String layoutId;
  final String shapeId;
  final String edgeStyle;
  final String bgPattern;
  final double edgeOpacity;
  final double edgeThickness;
  final String animationSpeed;
  final ValueChanged<String> onTheme;
  final ValueChanged<String> onLayout;
  final ValueChanged<String> onShape;
  final ValueChanged<String> onEdgeStyle;
  final ValueChanged<String> onBgPattern;
  final ValueChanged<double> onEdgeOpacity;
  final ValueChanged<double> onEdgeThickness;
  final ValueChanged<String> onAnimationSpeed;

  const RgCustomizeSheet({
    super.key,
    required this.themeId,
    required this.layoutId,
    required this.shapeId,
    required this.edgeStyle,
    required this.bgPattern,
    required this.edgeOpacity,
    required this.edgeThickness,
    required this.animationSpeed,
    required this.onTheme,
    required this.onLayout,
    required this.onShape,
    required this.onEdgeStyle,
    required this.onBgPattern,
    required this.onEdgeOpacity,
    required this.onEdgeThickness,
    required this.onAnimationSpeed,
  });

  @override
  State<RgCustomizeSheet> createState() => _RgCustomizeSheetState();
}

class _RgCustomizeSheetState extends State<RgCustomizeSheet> {
  int _tab = 0;

  static const _tabs = ['Theme', 'Edges', 'Shapes', 'Layout'];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return DraggableScrollableSheet(
      initialChildSize: 0.82,
      minChildSize: 0.5,
      maxChildSize: 0.94,
      expand: false,
      builder: (context, controller) {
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
                    Icon(LucideIcons.slidersHorizontal,
                        size: 18, color: Dt.accent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text('Visual Engine Parameters',
                          style: appFont(
                              fontWeight: FontWeight.w800, fontSize: 16)),
                    ),
                    IconButton(
                      icon: const Icon(LucideIcons.x, size: 18),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                controller: controller,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      height: 36,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _tabs.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 6),
                        itemBuilder: (context, i) {
                          final selected = _tab == i;
                          return ChoiceChip(
                            label: Text(_tabs[i], style: appFont(fontSize: 12)),
                            selected: selected,
                            showCheckmark: false,
                            selectedColor: Dt.accent,
                            labelStyle: appFont(
                                fontSize: 12,
                                color: selected ? Colors.white : Dt.textPrimary,
                                fontWeight: FontWeight.w600),
                            onSelected: (_) => setState(() => _tab = i),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (_tab == 0) _buildThemes(),
                    if (_tab == 1) _buildEdges(),
                    if (_tab == 2) _buildShapes(),
                    if (_tab == 3) _buildLayouts(),
                  ],
                ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildThemes() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('COLOR PROTOCOL',
            style: appFont(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
                color: Dt.textSecondary)),
        const SizedBox(height: 8),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 3.4,
          ),
          itemCount: rgThemes.length,
          itemBuilder: (context, i) {
            final t = rgThemes[i];
            final selected = widget.themeId == t.id;
            final cs = Theme.of(context).colorScheme;
            final isAppTheme = t.id == 'app';
            final swatchBg = isAppTheme
                ? Theme.of(context).scaffoldBackgroundColor
                : t.background;
            final swatchDot = isAppTheme
                ? (cs.primary == Colors.white ? Dt.accent : cs.primary)
                : t.accent;
            final swatchText = isAppTheme ? cs.onSurface : t.text;
            final swatchBorder =
                isAppTheme ? Dt.hairline : t.border;
            return InkWell(
              onTap: () => widget.onTheme(t.id),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: swatchBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                      color: selected ? Dt.accent : swatchBorder,
                      width: selected ? 2 : 1),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: swatchDot,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(t.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: appFont(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: swatchText)),
                    ),
                    if (selected)
                      Icon(LucideIcons.check,
                          size: 14, color: Dt.accent),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildEdges() {
    const styleLabels = <String, (String, String)>{
      'bezier': ('Bezier Curve', 'Fluid connections'),
      'straight': ('Straight Line', 'Direct mapping'),
      'step': ('Orchestrated', 'Clean right-angles'),
      'animated-dots': ('Pulse Flow', 'Active data packets'),
      'chain': ('Kinetic Chain', 'Interlocked units'),
    };
    const bgLabels = <String, String>{
      'none': 'Protocol 0',
      'dots': 'Protocol A',
      'lines': 'Protocol B',
      'cross': 'Protocol C',
      'hex': 'Protocol D',
      'solid': 'Protocol E',
    };
    const speeds = ['off', 'slow', 'medium', 'fast'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('CONNECTION STYLE',
            style: appFont(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
                color: Dt.textSecondary)),
        const SizedBox(height: 8),
        for (final entry in styleLabels.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: InkWell(
              onTap: () => widget.onEdgeStyle(entry.key),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 12, vertical: 9),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                      color: widget.edgeStyle == entry.key
                          ? Dt.accent
                          : Dt.hairline,
                      width: widget.edgeStyle == entry.key ? 1.6 : 1),
                  color: widget.edgeStyle == entry.key
                      ? Dt.accent.withValues(alpha: 0.08)
                      : null,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(entry.value.$1,
                          style: appFont(
                              fontSize: 12.5, fontWeight: FontWeight.w700)),
                    ),
                    Text(entry.value.$2,
                        style: appFont(
                            fontSize: 11, color: Dt.textSecondary)),
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: 10),
        Text('Edge opacity (${(widget.edgeOpacity * 100).round()}%)',
            style: appFont(fontSize: 12, fontWeight: FontWeight.w600)),
        Slider(
          value: widget.edgeOpacity.clamp(0.05, 1.0),
          min: 0.05,
          max: 1,
          divisions: 19,
          onChanged: widget.onEdgeOpacity,
        ),
        Text('Edge thickness (${widget.edgeThickness.toStringAsFixed(1)} px)',
            style: appFont(fontSize: 12, fontWeight: FontWeight.w600)),
        Slider(
          value: widget.edgeThickness.clamp(0.5, 6),
          min: 0.5,
          max: 6,
          divisions: 11,
          onChanged: widget.onEdgeThickness,
        ),
        const SizedBox(height: 6),
        Text('ANIMATION SPEED',
            style: appFont(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
                color: Dt.textSecondary)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          children: [
            for (final s in speeds)
              ChoiceChip(
                label: Text(s, style: appFont(fontSize: 11)),
                selected: widget.animationSpeed == s,
                showCheckmark: false,
                selectedColor: Dt.accent,
                labelStyle: appFont(
                    fontSize: 11,
                    color: widget.animationSpeed == s
                        ? Colors.white
                        : Dt.textPrimary),
                onSelected: (_) => widget.onAnimationSpeed(s),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Text('GRID ARCHITECTURE',
            style: appFont(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
                color: Dt.textSecondary)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final e in bgLabels.entries)
              ChoiceChip(
                label: Text(e.value, style: appFont(fontSize: 11)),
                selected: widget.bgPattern == e.key,
                showCheckmark: false,
                selectedColor: Dt.accent,
                labelStyle: appFont(
                    fontSize: 11,
                    color: widget.bgPattern == e.key
                        ? Colors.white
                        : Dt.textPrimary),
                onSelected: (_) => widget.onBgPattern(e.key),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildShapes() {
    const shapeLabels = <String, String>{
      'auto': 'Auto (follow layout)',
      'human': 'Human',
      'jet': 'Jet',
      'cat': 'Cat',
      'tree': 'Tree',
      'star': 'Star',
      'heart': 'Heart',
      'wave': 'Wave',
      'circle': 'Circle',
      'diamond': 'Diamond',
      'honeycomb': 'Hexagon',
      'pyramid': 'Pyramid',
      'spiral': 'Spiral',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('GEOMETRIC PRIMITIVES — arrange nodes as a shape',
            style: appFont(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
                color: Dt.textSecondary)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final e in shapeLabels.entries)
              ChoiceChip(
                label: Text(e.value, style: appFont(fontSize: 11.5)),
                selected: widget.shapeId == e.key,
                showCheckmark: false,
                selectedColor: Dt.accent,
                labelStyle: appFont(
                    fontSize: 11.5,
                    color: widget.shapeId == e.key
                        ? Colors.white
                        : Dt.textPrimary,
                    fontWeight: FontWeight.w600),
                onSelected: (_) => widget.onShape(e.key),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildLayouts() {
    const layouts = <String, (String, String)>{
      'force': ('Dynamic Force', 'Organic repulsion'),
      'hierarchy': ('Structural Tree', 'Parent-child order'),
      'circular': ('Radial Ring', 'Cyclical layout'),
      'grid': ('Orthogonal Matrix', 'Perfect alignment'),
      'radial': ('Expansion Halo', 'Centralized nodes'),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('MAPPING ALGORITHM',
            style: appFont(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
                color: Dt.textSecondary)),
        const SizedBox(height: 8),
        for (final entry in layouts.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: InkWell(
              onTap: () => widget.onLayout(entry.key),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                      color: widget.layoutId == entry.key &&
                              widget.shapeId == 'auto'
                          ? Dt.accent
                          : Dt.hairline,
                      width: widget.layoutId == entry.key &&
                              widget.shapeId == 'auto'
                          ? 1.6
                          : 1),
                  color: widget.layoutId == entry.key &&
                          widget.shapeId == 'auto'
                      ? Dt.accent.withValues(alpha: 0.08)
                      : null,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(entry.value.$1,
                          style: appFont(
                              fontSize: 12.5, fontWeight: FontWeight.w700)),
                    ),
                    Text(entry.value.$2,
                        style: appFont(
                            fontSize: 11, color: Dt.textSecondary)),
                  ],
                ),
              ),
            ),
          ),
        if (widget.shapeId != 'auto')
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'A shape layout is active — pick "Auto" in Shapes to use the algorithm above.',
              style: appFont(fontSize: 11, color: Dt.textPlaceholder),
            ),
          ),
      ],
    );
  }
}

// ── Export sheet ─────────────────────────────────────────────────────────

class RgExportSheet extends StatefulWidget {
  final RgProjectData project;
  final RgDerived derived;
  final Map<String, RgPoint> positions;
  final String edgeStyle;
  final double edgeOpacity;
  final double edgeThickness;
  final bool dark;
  final Future<Uint8List?> Function() capturePng;

  const RgExportSheet({
    super.key,
    required this.project,
    required this.derived,
    required this.positions,
    required this.edgeStyle,
    required this.edgeOpacity,
    required this.edgeThickness,
    required this.dark,
    required this.capturePng,
  });

  @override
  State<RgExportSheet> createState() => _RgExportSheetState();
}

class _RgExportSheetState extends State<RgExportSheet> {
  String? _busy;

  Future<void> _export(String format) async {
    if (_busy != null) return;
    setState(() => _busy = format);
    final base = _safeFileName(widget.project.name);
    String? message;
    try {
      Uint8List? bytes;
      String? fileName;
      String? mime;
      switch (format) {
        case 'png':
          bytes = await widget.capturePng();
          fileName = '$base-graph.png';
          mime = 'image/png';
          if (bytes == null) {
            message = 'Could not capture the graph canvas.';
          }
          break;
        case 'svg':
          final svg = RgExport.svg(
            widget.project,
            widget.positions,
            edgeStyle: widget.edgeStyle,
            edgeOpacity: widget.edgeOpacity,
            edgeThickness: widget.edgeThickness,
            issues: widget.derived.issues,
            dark: widget.dark,
          );
          bytes = Uint8List.fromList(utf8.encode(svg));
          fileName = '$base-graph.svg';
          mime = 'image/svg+xml';
          break;
        case 'pdf':
          bytes = await buildRgPdfReport(widget.project, widget.derived.issues);
          fileName = '$base-report.pdf';
          mime = 'application/pdf';
          break;
        case 'json':
          final json = const JsonEncoder.withIndent('  ').convert(
              RgExport.jsonData(widget.project, issues: widget.derived.issues));
          bytes = Uint8List.fromList(utf8.encode(json));
          fileName = '$base-data.json';
          mime = 'application/json';
          break;
        case 'markdown':
          final md = RgExport.markdown(widget.project,
              issues: widget.derived.issues);
          bytes = Uint8List.fromList(utf8.encode(md));
          fileName = '$base-report.md';
          mime = 'text/markdown';
          break;
      }
      if (bytes != null && fileName != null) {
        final saved = await ExportFile.saveBytes(
          bytes: bytes,
          fileName: fileName,
          mimeType: mime,
        );
        message = saved == null
            ? 'Could not save $fileName.'
            : 'Saved $fileName';
      }
    } catch (e) {
      message = 'Export failed: $e';
    }
    if (mounted) {
      setState(() => _busy = null);
      if (message != null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const options = <(String, IconData, String, String)>[
      ('png', LucideIcons.image, 'PNG Image', 'High-res transparent manifest'),
      ('svg', LucideIcons.maximize2, 'SVG Vector', 'Scalable structural schematic'),
      ('pdf', LucideIcons.fileText, 'PDF Document', 'Compressed archival format'),
      ('json', LucideIcons.fileJson, 'JSON Data', 'Raw nodal connectivity graph'),
      ('markdown', LucideIcons.fileType, 'Markdown Report', 'Auto-generated protocol docs'),
    ];
    return Container(
      decoration: BoxDecoration(
        color: isDark ? Dt.cardDark : Dt.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        border: Border.all(color: Dt.hairline),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(LucideIcons.download, size: 18, color: Dt.accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('Export Graph',
                        style: appFont(
                            fontWeight: FontWeight.w800, fontSize: 16)),
                  ),
                  IconButton(
                    icon: const Icon(LucideIcons.x, size: 18),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              Text('Select output format',
                  style: appFont(fontSize: 12, color: Dt.textSecondary)),
              const SizedBox(height: 10),
              for (final o in options)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: InkWell(
                    onTap: _busy == null ? () => _export(o.$1) : null,
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Dt.hairline),
                      ),
                      child: Row(
                        children: [
                          Icon(o.$2, size: 18, color: Dt.accent),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(o.$3,
                                    style: appFont(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700)),
                                Text(o.$4,
                                    style: appFont(
                                        fontSize: 11,
                                        color: Dt.textSecondary)),
                              ],
                            ),
                          ),
                          if (_busy == o.$1)
                            const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          else
                            const Icon(LucideIcons.chevronRight,
                                size: 16, color: Dt.textPlaceholder),
                        ],
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 4),
              Text(
                'PNG captures the current canvas; SVG/JSON/Markdown/PDF include the full analysis (secrets are masked in reports).',
                style: appFont(fontSize: 10.5, color: Dt.textPlaceholder),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Repository info sheet ────────────────────────────────────────────────

class RgRepoInfoSheet extends StatelessWidget {
  final RgProjectData project;
  const RgRepoInfoSheet({super.key, required this.project});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final meta = project.repoMeta;
    final languages = (meta?.languages ?? const <String, int>{});
    final totalLang =
        languages.values.fold<int>(0, (a, b) => a + b);
    final stack = project.techStack;
    return DraggableScrollableSheet(
      initialChildSize: 0.8,
      minChildSize: 0.45,
      maxChildSize: 0.94,
      expand: false,
      builder: (context, controller) {
        return Container(
          decoration: BoxDecoration(
            color: isDark ? Dt.cardDark : Dt.card,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            border: Border.all(color: Dt.hairline),
          ),
          child: ListView(
            controller: controller,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
            children: [
              Row(
                children: [
                  Icon(LucideIcons.info, size: 18, color: Dt.accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(project.name,
                        style: appFont(
                            fontWeight: FontWeight.w800, fontSize: 16)),
                  ),
                  IconButton(
                    icon: const Icon(LucideIcons.x, size: 18),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              if (project.description.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(project.description,
                    style: appFont(
                        fontSize: 12.5, color: Dt.textSecondary, height: 1.4)),
              ],
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _statChip(LucideIcons.files, '${project.files.length} files'),
                  _statChip(LucideIcons.link, '${project.dependencies.length} links'),
                  _statChip(LucideIcons.alignLeft, '${project.totalLines} lines'),
                  _statChip(
                      project.source == RgProjectSource.github
                          ? LucideIcons.github
                          : LucideIcons.folder,
                      project.source == RgProjectSource.github
                          ? 'GitHub'
                          : 'Local'),
                  if (project.branch.isNotEmpty)
                    _statChip(LucideIcons.gitBranch, project.branch),
                ],
              ),
              if (meta != null) ...[
                const SizedBox(height: 14),
                Row(
                  children: [
                    if (meta.ownerAvatar.isNotEmpty)
                      ClipOval(
                        child: Image.network(
                          meta.ownerAvatar,
                          width: 36,
                          height: 36,
                          errorBuilder: (_, __, ___) => const CircleAvatar(
                            radius: 18,
                            child: Icon(LucideIcons.user, size: 18),
                          ),
                        ),
                      ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(meta.fullName.isNotEmpty
                                  ? meta.fullName
                                  : '${meta.owner}/${meta.repoName}',
                              style: appFont(
                                  fontWeight: FontWeight.w700, fontSize: 13.5)),
                          Text('Default branch: ${meta.defaultBranch}',
                              style: appFont(
                                  fontSize: 11, color: Dt.textSecondary)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _statChip(LucideIcons.star, '${meta.stars} stars'),
                    _statChip(LucideIcons.gitFork, '${meta.forks} forks'),
                    _statChip(LucideIcons.eye, '${meta.watchers} watchers'),
                    _statChip(
                        LucideIcons.alertCircle, '${meta.openIssues} issues'),
                    _statChip(LucideIcons.scale, meta.license),
                    _statChip(LucideIcons.hardDrive,
                        _rgFormatSize(meta.sizeKb * 1024)),
                  ],
                ),
                if (meta.topics.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text('TOPICS',
                      style: appFont(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                          color: Dt.textSecondary)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final t in meta.topics.take(12))
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Dt.accent.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(t,
                              style: appFont(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: Dt.accent)),
                        ),
                    ],
                  ),
                ],
                if (languages.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text('LANGUAGES',
                      style: appFont(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                          color: Dt.textSecondary)),
                  const SizedBox(height: 6),
                  for (final e in languages.entries.toList()
                    ..sort((a, b) => b.value.compareTo(a.value)))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 90,
                            child: Text(e.key,
                                style: appFont(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600)),
                          ),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: totalLang == 0
                                    ? 0
                                    : e.value / totalLang,
                                minHeight: 6,
                                backgroundColor: Dt.hairline,
                                color: Dt.accent,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            width: 38,
                            child: Text(
                              totalLang == 0
                                  ? ''
                                  : '${(e.value / totalLang * 100).round()}%',
                              textAlign: TextAlign.end,
                              style: appFont(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
                if (meta.createdAt.isNotEmpty ||
                    meta.updatedAt.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Created ${meta.createdAt.split('T').first} · Updated ${meta.updatedAt.split('T').first}',
                    style: appFont(fontSize: 11, color: Dt.textPlaceholder),
                  ),
                ],
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: meta.htmlUrl.isEmpty
                          ? null
                          : () => launchUrl(Uri.parse(meta.htmlUrl),
                              mode: LaunchMode.externalApplication),
                      icon: const Icon(LucideIcons.externalLink, size: 14),
                      label: const Text('Open on GitHub'),
                    ),
                    OutlinedButton.icon(
                      onPressed: meta.owner.isEmpty
                          ? null
                          : () => showModalBottomSheet<void>(
                                context: context,
                                isScrollControlled: true,
                                backgroundColor: Colors.transparent,
                                builder: (_) =>
                                    RgDeveloperProfileSheet(username: meta.owner),
                              ),
                      icon: const Icon(LucideIcons.user, size: 14),
                      label: Text('Developer: ${meta.owner}'),
                    ),
                  ],
                ),
              ],
              if (stack.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text('TECH STACK',
                    style: appFont(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: Dt.textSecondary)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final s in stack)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: isDark ? Dt.pillMutedDark : Dt.pillMuted,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Dt.hairline),
                        ),
                        child: Text(s,
                            style: appFont(
                                fontSize: 11, fontWeight: FontWeight.w600)),
                      ),
                  ],
                ),
              ],
              if (project.entryPoints.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text('ENTRY POINTS',
                    style: appFont(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: Dt.textSecondary)),
                const SizedBox(height: 4),
                for (final e in project.entryPoints)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Text(e,
                        style: rgMono(fontSize: 11.5)),
                  ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _statChip(IconData icon, String label) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: Dt.accent.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Dt.hairline),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: Dt.accent),
            const SizedBox(width: 5),
            Text(label,
                style: appFont(fontSize: 11, fontWeight: FontWeight.w600)),
          ],
        ),
      );
}

// ── Developer profile sheet ──────────────────────────────────────────────

class RgDeveloperProfileSheet extends StatefulWidget {
  final String username;
  final http.Client? client;
  const RgDeveloperProfileSheet(
      {super.key, required this.username, this.client});

  @override
  State<RgDeveloperProfileSheet> createState() =>
      _RgDeveloperProfileSheetState();
}

class _RgDeveloperProfileSheetState extends State<RgDeveloperProfileSheet> {
  RgDeveloperProfile? _profile;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final profile = await CubicRepoGraphService.fetchDeveloperProfile(
          widget.username,
          client: widget.client);
      if (mounted) {
        setState(() {
          _profile = profile;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return DraggableScrollableSheet(
      initialChildSize: 0.82,
      minChildSize: 0.45,
      maxChildSize: 0.94,
      expand: false,
      builder: (context, controller) {
        return Container(
          decoration: BoxDecoration(
            color: isDark ? Dt.cardDark : Dt.card,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            border: Border.all(color: Dt.hairline),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 8, 4),
                child: Row(
                  children: [
                    Icon(LucideIcons.user, size: 18, color: Dt.accent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text('Developer Profile',
                          style: appFont(
                              fontWeight: FontWeight.w800, fontSize: 16)),
                    ),
                    IconButton(
                      icon: const Icon(LucideIcons.refreshCw, size: 17),
                      onPressed: _loading ? null : _load,
                    ),
                    IconButton(
                      icon: const Icon(LucideIcons.x, size: 18),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _error != null
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(LucideIcons.alertTriangle,
                                      size: 28, color: Colors.redAccent),
                                  const SizedBox(height: 8),
                                  Text(_error!,
                                      textAlign: TextAlign.center,
                                      style: appFont(
                                          fontSize: 12,
                                          color: Dt.textSecondary)),
                                  const SizedBox(height: 10),
                                  OutlinedButton(
                                    onPressed: _load,
                                    child: const Text('Retry'),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : _buildProfile(context, _profile!, controller),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildProfile(BuildContext context, RgDeveloperProfile p,
      ScrollController controller) {
    final languages = p.languageCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final maxLang = languages.isEmpty ? 1 : languages.first.value;
    return ListView(
      controller: controller,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        Row(
          children: [
            ClipOval(
              child: p.avatarUrl.isEmpty
                  ? const CircleAvatar(
                      radius: 30,
                      child: Icon(LucideIcons.user, size: 26))
                  : Image.network(
                      p.avatarUrl,
                      width: 60,
                      height: 60,
                      errorBuilder: (_, __, ___) => const CircleAvatar(
                        radius: 30,
                        child: Icon(LucideIcons.user, size: 26),
                      ),
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.name.isEmpty ? p.login : p.name,
                      style: appFont(
                          fontWeight: FontWeight.w800, fontSize: 16)),
                  Text('@${p.login}',
                      style: appFont(
                          fontSize: 12, color: Dt.textSecondary)),
                  if (p.bio.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(p.bio,
                          style: appFont(fontSize: 11.5, height: 1.35)),
                    ),
                ],
              ),
            ),
          ],
        ),
        if (p.location.isNotEmpty ||
            p.company.isNotEmpty ||
            p.blog.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 4,
            children: [
              if (p.location.isNotEmpty)
                Text('📍 ${p.location}',
                    style: appFont(fontSize: 11, color: Dt.textSecondary)),
              if (p.company.isNotEmpty)
                Text('🏢 ${p.company}',
                    style: appFont(fontSize: 11, color: Dt.textSecondary)),
              if (p.blog.isNotEmpty)
                Text('🔗 ${p.blog}',
                    style: appFont(fontSize: 11, color: Dt.textSecondary)),
            ],
          ),
        ],
        const SizedBox(height: 12),
        Row(
          children: [
            _profileStat('${p.publicRepos}', 'Repos', Dt.accent),
            _profileStat('${p.followers}', 'Followers', const Color(0xFFF43F5E)),
            _profileStat('${p.following}', 'Following', const Color(0xFF8B5CF6)),
          ],
        ),
        if (p.htmlUrl.isNotEmpty || p.twitter.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (p.htmlUrl.isNotEmpty)
                OutlinedButton.icon(
                  onPressed: () => launchUrl(Uri.parse(p.htmlUrl),
                      mode: LaunchMode.externalApplication),
                  icon: const Icon(LucideIcons.github, size: 14),
                  label: const Text('GitHub profile'),
                ),
              if (p.twitter.isNotEmpty)
                OutlinedButton.icon(
                  onPressed: () => launchUrl(
                      Uri.parse('https://x.com/${p.twitter}'),
                      mode: LaunchMode.externalApplication),
                  icon: const Icon(LucideIcons.atSign, size: 14),
                  label: Text('@${p.twitter}'),
                ),
            ],
          ),
        ],
        if (languages.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text('LANGUAGE MIX',
              style: appFont(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: Dt.textSecondary)),
          const SizedBox(height: 6),
          for (final e in languages.take(8))
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Row(
                children: [
                  SizedBox(
                    width: 90,
                    child: Text(e.key,
                        style: appFont(
                            fontSize: 11.5, fontWeight: FontWeight.w600)),
                  ),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: e.value / maxLang,
                        minHeight: 6,
                        backgroundColor: Dt.hairline,
                        color: Dt.accent,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text('${e.value}',
                      style: appFont(
                          fontSize: 10.5, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
        ],
        if (p.recentRepos.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text('RECENT REPOSITORIES',
              style: appFont(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: Dt.textSecondary)),
          const SizedBox(height: 4),
          for (final r in p.recentRepos.take(10))
            InkWell(
              onTap: r.htmlUrl.isEmpty
                  ? null
                  : () => launchUrl(Uri.parse(r.htmlUrl),
                      mode: LaunchMode.externalApplication),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(r.name,
                              style: appFont(
                                  fontSize: 12.5, fontWeight: FontWeight.w700)),
                        ),
                        if (r.language.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 1),
                            decoration: BoxDecoration(
                              color: Dt.pillMuted,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(r.language,
                                style: appFont(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w600)),
                          ),
                        const SizedBox(width: 6),
                        const Icon(LucideIcons.star,
                            size: 11, color: Color(0xFFEAB308)),
                        const SizedBox(width: 2),
                        Text('${r.stars}',
                            style: appFont(fontSize: 10.5)),
                      ],
                    ),
                    if (r.description.isNotEmpty)
                      Text(r.description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: appFont(
                              fontSize: 11, color: Dt.textSecondary)),
                  ],
                ),
              ),
            ),
        ],
        if (p.recentEvents.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text('RECENT ACTIVITY',
              style: appFont(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: Dt.textSecondary)),
          const SizedBox(height: 4),
          for (final e in p.recentEvents.take(10))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  const Icon(LucideIcons.activity,
                      size: 12, color: Dt.textPlaceholder),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text('${e.type} · ${e.repo}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: appFont(fontSize: 11.5)),
                  ),
                  Text(e.createdAt.split('T').first,
                      style: appFont(
                          fontSize: 10, color: Dt.textPlaceholder)),
                ],
              ),
            ),
        ],
      ],
    );
  }

  Widget _profileStat(String value, String label, Color color) => Expanded(
        child: Container(
          margin: const EdgeInsets.only(right: 8),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: color.withValues(alpha: 0.35)),
          ),
          child: Column(
            children: [
              Text(value,
                  style: appFont(
                      fontWeight: FontWeight.w800, fontSize: 17, color: color)),
              Text(label,
                  style: appFont(fontSize: 10.5, color: Dt.textSecondary)),
            ],
          ),
        ),
      );
}

// ── Node context / details sheet ─────────────────────────────────────────

class RgNodeContextSheet extends StatelessWidget {
  final RgFileNode file;
  final RgProjectData project;
  final RgDerived derived;
  final VoidCallback onOpenCode;
  final VoidCallback onSelect;
  final void Function(String path) onOpenPath;
  final VoidCallback? onExplainAi;

  const RgNodeContextSheet({
    super.key,
    required this.file,
    required this.project,
    required this.derived,
    required this.onOpenCode,
    required this.onSelect,
    required this.onOpenPath,
    this.onExplainAi,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final outgoing = project.depsFrom(file.path);
    final incoming = project.depsTo(file.path);
    final internalOut =
        outgoing.where((d) => d.resolved && !d.isExternal).toList();
    final externalOut = outgoing.where((d) => d.isExternal).toList();
    final issues = derived.issuesByFile[file.path] ?? const [];
    final meta = project.repoMeta;
    final url = meta != null
        ? '${meta.htmlUrl}/blob/${project.branch.isEmpty ? meta.defaultBranch : project.branch}/${file.path}'
        : '';
    return Container(
      constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.72),
      decoration: BoxDecoration(
        color: isDark ? Dt.cardDark : Dt.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        border: Border.all(color: Dt.hairline),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Color(RgFileTypes.colorOf(file.extension))
                          .withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Text(RgFileTypes.badgeOf(file.extension),
                        style: appFont(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: Color(
                                RgFileTypes.colorOf(file.extension)))),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(file.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: appFont(
                                fontWeight: FontWeight.w800, fontSize: 14.5)),
                        Text(
                          '${file.path} · ${file.language} · ${file.lineCount} lines',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: appFont(
                              fontSize: 10.5, color: Dt.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (file.isEntryPoint) _tag('Entry point', Dt.accent),
                  if (derived.orphans.contains(file.path))
                    _tag('Orphan', const Color(0xFF9CA3AF)),
                  if (derived.tests.contains(file.path))
                    _tag('Test file', const Color(0xFF22C55E)),
                  if (derived.configs.contains(file.path))
                    _tag('Config file', const Color(0xFF9CA3AF)),
                  if (issues.isNotEmpty)
                    _tag('${issues.length} security issue${issues.length == 1 ? '' : 's'}',
                        const Color(0xFFEF4444)),
                  if (derived.complexity[file.path] != null)
                    _tag(
                        'Complexity ${derived.complexity[file.path]!.score} (${derived.complexity[file.path]!.level})',
                        const Color(0xFFF59E0B)),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: onOpenCode,
                    icon: const Icon(LucideIcons.code2, size: 15),
                    label: const Text('Open code'),
                    style: FilledButton.styleFrom(
                        backgroundColor: Dt.accent),
                  ),
                  OutlinedButton.icon(
                    onPressed: onSelect,
                    icon: const Icon(LucideIcons.focus, size: 15),
                    label: const Text('Select on graph'),
                  ),
                  if (onExplainAi != null)
                    OutlinedButton.icon(
                      onPressed: onExplainAi,
                      icon: Icon(LucideIcons.sparkles,
                          size: 15, color: Dt.accent),
                      label: const Text('Explain with AI'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Dt.accent,
                        side: BorderSide(
                            color: Dt.accent.withValues(alpha: 0.5)),
                      ),
                    ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: file.path));
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Path copied.')));
                      }
                    },
                    icon: const Icon(LucideIcons.copy, size: 15),
                    label: const Text('Copy path'),
                  ),
                  if (url.isNotEmpty)
                    OutlinedButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: url));
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                  content: Text('GitHub URL copied.')));
                        }
                      },
                      icon: const Icon(LucideIcons.link, size: 15),
                      label: const Text('Copy GitHub URL'),
                    ),
                ],
              ),
              if (issues.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text('SECURITY ISSUES IN THIS FILE',
                    style: appFont(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: const Color(0xFFEF4444))),
                const SizedBox(height: 4),
                for (final i in issues)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Text(
                      '• ${i.secretType}${i.line > 0 ? ' (line ${i.line})' : ''}',
                      style: appFont(fontSize: 11.5),
                    ),
                  ),
              ],
              const SizedBox(height: 12),
              Text('IMPORTS (${outgoing.length})',
                  style: appFont(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                      color: Dt.textSecondary)),
              const SizedBox(height: 4),
              if (outgoing.isEmpty)
                Text('No imports parsed.',
                    style: appFont(fontSize: 11.5, color: Dt.textPlaceholder))
              else ...[
                for (final d in internalOut.take(25))
                  InkWell(
                    onTap: () => onOpenPath(d.target),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Text('→ ${d.target}  (line ${d.line})',
                          style: rgMono(fontSize: 11.5, color: Dt.accent)),
                    ),
                  ),
                if (externalOut.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      'External: ${externalOut.map((d) => d.target).toSet().take(12).join(', ')}',
                      style: appFont(
                          fontSize: 11, color: Dt.textSecondary),
                    ),
                  ),
              ],
              const SizedBox(height: 10),
              Text('USED BY (${incoming.length})',
                  style: appFont(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                      color: Dt.textSecondary)),
              const SizedBox(height: 4),
              if (incoming.isEmpty)
                Text('Not imported by any parsed file.',
                    style: appFont(fontSize: 11.5, color: Dt.textPlaceholder))
              else
                for (final d in incoming.take(25))
                  InkWell(
                    onTap: () => onOpenPath(d.source),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Text('← ${d.source}',
                          style: rgMono(fontSize: 11.5, color: Dt.accent)),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tag(String label, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(label,
            style: appFont(
                fontSize: 10, fontWeight: FontWeight.w700, color: color)),
      );
}


// ── Guide sheet (system deep dive) ───────────────────────────────────────

class RgGuideSheet extends StatelessWidget {
  const RgGuideSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const stages = <(String, String)>[
      ('Ingestion & virtualization',
          'GitHub URLs load the repository tree (recursive) and fetch up to 200 text files (≤500 KB each); binaries are listed without download. Local folder/file import stays on-device.'),
      ('Trie / tree layout',
          'Files are grouped into folders for the architecture file tree, and BFS from entry points assigns a 1-based reading order badge to every file.'),
      ('Dependency parsing',
          'A regex resolver extracts ES imports, require/import(), export-from, HTML src/href, CSS @import/url, Python imports (stdlib skipped), PHP include/require, Go local imports, Rust mod/use and Dart imports (relative + package:).'),
      ('Graph theory',
          'BFS/DFS computes depth levels, circular dependency chains, orphan files (no imports and never imported), connection counts and clusters.'),
      ('Layout & rendering',
          'The graph is drawn with CustomPaint inside an InteractiveViewer: 5 layouts (force, hierarchy, circular, grid, radial) and 13 shape arrangements, 5 edge styles with animated packets, and 17 colour themes.'),
      ('Code analysis',
          'Complexity scores count branch keywords, ternaries and callback bodies (max 100 → Low/Medium/High/Critical). TODO/FIXME/HACK/NOTE markers are indexed per line.'),
      ('Security scan',
          'Rules detect exposed API keys, tokens, webhooks, DB URLs, hardcoded credentials, private keys and sensitive files. Placeholders and node_modules/vendor/.git are skipped; secrets are masked in reports.'),
      ('Export & mobility',
          'PNG captures the canvas; SVG/JSON/Markdown/PDF bundle the full graph, analysis and masked findings for sharing or archiving.'),
    ];
    const gestures = <(IconData, String)>[
      (LucideIcons.hand, 'Drag to pan · pinch/scroll or buttons to zoom'),
      (LucideIcons.mousePointerClick, 'Tap a node to select and dim unrelated files'),
      (LucideIcons.code2, 'Double-tap a node to open the code inspector'),
      (LucideIcons.moreHorizontal, 'Long-press a node for details, imports & used-by'),
      (LucideIcons.scan, 'Fit button or menu → Fit graph to view'),
      (LucideIcons.maximize2, 'Presentation mode hides every overlay'),
    ];
    return DraggableScrollableSheet(
      initialChildSize: 0.84,
      minChildSize: 0.45,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, controller) {
        return Container(
          decoration: BoxDecoration(
            color: isDark ? Dt.cardDark : Dt.card,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            border: Border.all(color: Dt.hairline),
          ),
          child: ListView(
            controller: controller,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
            children: [
              Row(
                children: [
                  Icon(LucideIcons.bookOpen, size: 18, color: Dt.accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('System Deep Dive — Guide',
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
                'A native Dart reimplementation of the RepoGraph codebase mapping engine (git2hub.vercel.app) — logic re-created from its behaviour, no web code copied.',
                style: appFont(fontSize: 12, color: Dt.textSecondary, height: 1.4),
              ),
              const SizedBox(height: 12),
              Text('PIPELINE STAGES',
                  style: appFont(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                      color: Dt.textSecondary)),
              const SizedBox(height: 6),
              for (var i = 0; i < stages.length; i++)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Dt.hairline),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 22,
                        height: 22,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Dt.accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text('${i + 1}',
                            style: appFont(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: Dt.accent)),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(stages[i].$1,
                                style: appFont(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700)),
                            const SizedBox(height: 2),
                            Text(stages[i].$2,
                                style: appFont(
                                    fontSize: 11.5,
                                    color: Dt.textSecondary,
                                    height: 1.4)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 6),
              Text('GRAPH CONTROLS',
                  style: appFont(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                      color: Dt.textSecondary)),
              const SizedBox(height: 6),
              for (final g in gestures)
                Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: Row(
                    children: [
                      Icon(g.$1, size: 14, color: Dt.accent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(g.$2,
                            style: appFont(fontSize: 11.5)),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 10),
              Text('PANELS & EXPORTS',
                  style: appFont(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                      color: Dt.textSecondary)),
              const SizedBox(height: 6),
              for (final line in const [
                'Intelligence → Architecture: assessment, entry points, circular warning, folder tree, clusters, complexity vectors, code notes, CI pipelines, env keys, duplicate files.',
                'Intelligence → Security: findings grouped by severity and file with masked matches; tap an issue for a manual fix guide or a ready-to-copy AI fix prompt; full report exports to Markdown/PDF.',
                'Code inspector: line numbers, highlighted security/note lines, security issue navigation, history back/forward, copy code and raw Markdown preview.',
                'Customise: 17 themes, 5 layouts, 13 node shapes (incl. auto), 5 edge styles, 6 background protocols, opacity/thickness sliders and animation speed.',
                'Export: PNG (canvas capture), SVG vector, PDF report, JSON graph data and Markdown report. Reports only include masked secrets.',
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: Text('• $line',
                      style: appFont(
                          fontSize: 11.5,
                          color: Dt.textSecondary,
                          height: 1.4)),
                ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Dt.accent.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Dt.hairline),
                ),
                child: Text(
                  'Privacy & limits: local imports and all analysis run on-device. GitHub loading uses the public REST API (60 unauthenticated requests/hour) and raw.githubusercontent.com; private repositories need local import. Very large repositories are capped at 200 text files and ~500 KB per file.',
                  style: appFont(
                      fontSize: 11.5, color: Dt.textSecondary, height: 1.4),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

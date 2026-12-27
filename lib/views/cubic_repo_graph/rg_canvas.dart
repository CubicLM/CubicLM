part of '../cubic_repo_graph_view.dart';

extension _CubicRepoGraphCanvasX on _CubicRepoGraphViewState {
  Widget _buildGraphScreen(BuildContext context) {
    final project = _project!;
    final derived = _derived!;
    final theme = _effectiveTheme();
    final files = _visibleFiles();
    final positions = _positionsFor(files);
    final idSet = positions.keys.toSet();
    final edges = project.dependencies
        .where((d) =>
            d.resolved &&
            !d.isExternal &&
            idSet.contains(d.source) &&
            idSet.contains(d.target))
        .toList();
    final connected = _selectedNode == null
        ? const <String>{}
        : _connectedTo(_selectedNode!);

    // Canvas bounds.
    var minX = double.infinity, minY = double.infinity;
    var maxX = -double.infinity, maxY = -double.infinity;
    for (final p in positions.values) {
      minX = math.min(minX, p.x);
      minY = math.min(minY, p.y);
      maxX = math.max(maxX, p.x + rgNodeWidth);
      maxY = math.max(maxY, p.y + rgNodeHeight);
    }
    if (positions.isEmpty) {
      minX = 0;
      minY = 0;
      maxX = 400;
      maxY = 200;
    }
    const margin = 160.0;
    final canvasW = math.max(600.0, maxX - minX + margin * 2);
    final canvasH = math.max(400.0, maxY - minY + margin * 2);
    final offset = Offset(margin - minX, margin - minY);
    final canvasPositions = {
      for (final e in positions.entries)
        e.key: RgPoint(e.value.x + offset.dx, e.value.y + offset.dy),
    };

    RgFileNode? hitTest(Offset local) {
      for (final entry in positions.entries) {
        final r = Rect.fromLTWH(entry.value.x, entry.value.y,
            rgNodeWidth, rgNodeHeight).shift(offset);
        if (r.contains(local)) {
          return derived.fileByPath[entry.key];
        }
      }
      return null;
    }

    final graph = LayoutBuilder(
      builder: (context, constraints) {
        _viewport = Size(constraints.maxWidth, constraints.maxHeight);
        if (_pendingFit) {
          _pendingFit = false;
          WidgetsBinding.instance
              .addPostFrameCallback((_) => _fitView());
        }
        return Stack(
          children: [
            Positioned.fill(
              child: InteractiveViewer(
                transformationController: _transformController,
                alignment: Alignment.topLeft,
                constrained: false,
                minScale: 0.12,
                maxScale: 2.5,
                boundaryMargin: const EdgeInsets.all(800),
                child: RepaintBoundary(
                  key: _graphKey,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (details) {
                      final file = hitTest(details.localPosition);
                      if (file == null) {
                        _lastTapPath = null;
                        _lastTapAt = null;
                        if (_selectedNode != null) {
                          _rebuild(() => _selectedNode = null);
                        }
                        return;
                      }
                      // Manual double-tap detection: InteractiveViewer's
                      // scale arena can swallow onDoubleTap callbacks.
                      final now = DateTime.now();
                      final lastAt = _lastTapAt;
                      final isDouble = _lastTapPath == file.path &&
                          lastAt != null &&
                          now.difference(lastAt) <
                              const Duration(milliseconds: 700);
                      _lastTapPath = file.path;
                      _lastTapAt = now;
                      if (isDouble) {
                        _lastTapAt = null;
                        _openCode(file.path);
                      } else {
                        _updateSelection(file.path);
                      }
                    },
                    onLongPressStart: (details) {
                      final file = hitTest(details.localPosition);
                      if (file != null) _openNodeContext(file);
                    },
                    child: SizedBox(
                      width: canvasW,
                      height: canvasH,
                      child: ClipRect(
                        child: AnimatedBuilder(
                          animation: _anim,
                          builder: (_, __) => CustomPaint(
                            size: Size(canvasW, canvasH),
                            painter: _RepoGraphPainter(
                              project: project,
                              derived: derived,
                              positions: canvasPositions,
                              edges: edges,
                              theme: theme,
                              colorBy: _colorBy,
                              edgeStyle: _edgeStyle,
                              edgeOpacity: _edgeOpacity,
                              edgeThickness: _edgeThickness,
                              bgPattern: _bgPattern,
                              selectedNode: _selectedNode,
                              connected: connected,
                              phase: _anim.value,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (!_presentation) _buildStatsBar(context, project, derived),
            if (!_presentation && _searchOpen)
              Positioned(
                top: 54,
                left: 12,
                right: 12,
                child: _buildSearchField(theme),
              ),
            if (!_presentation)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: _buildBottomControls(context, theme, derived),
              ),
            if (!_presentation && _selectedNode != null)
              Positioned(
                left: 12,
                right: 12,
                bottom: 108,
                child: _buildSelectionBar(context, theme, derived),
              ),
            if (!_presentation && _selectedNode == null)
              Positioned(
                right: 12,
                bottom: 112,
                child: _buildMiniMap(theme, canvasPositions, canvasW, canvasH),
              ),
            if (_presentation)
              Positioned(
                top: 12,
                right: 12,
                child: SafeArea(
                  child: Row(
                    children: [
                      _glassButton(
                        icon: LucideIcons.minimize2,
                        tooltip: 'Exit presentation',
                        theme: theme,
                        onTap: () => _rebuild(() => _presentation = false),
                      ),
                      const SizedBox(width: 8),
                      _glassButton(
                        icon: LucideIcons.search,
                        tooltip: 'Search',
                        theme: theme,
                        onTap: () => _rebuild(() => _searchOpen = !_searchOpen),
                      ),
                    ],
                  ),
                ),
              ),
            Positioned(
              right: 12,
              bottom: _presentation ? 16 : 236,
              child: SafeArea(
                child: Column(
                  children: [
                    _glassButton(
                      icon: LucideIcons.scan,
                      tooltip: 'Fit view',
                      theme: theme,
                      onTap: _fitView,
                    ),
                    const SizedBox(height: 8),
                    if (!_presentation)
                      _glassButton(
                        icon: LucideIcons.network,
                        tooltip: 'Intelligence panel',
                        theme: theme,
                        onTap: _openIntelligence,
                      ),
                  ],
                ),
              ),
            ),
            if (_loading)
              Positioned.fill(
                child: Container(
                  color: Colors.black54,
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(color: theme.accent),
                        const SizedBox(height: 12),
                        Text(_loadingMsg, style: appFont(color: Colors.white)),
                      ],
                    ),
                  ),
                ),
              ),
            if (positions.isEmpty)
              Positioned.fill(
                child: IgnorePointer(
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 10),
                      decoration: BoxDecoration(
                        color: theme.background.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: theme.border),
                      ),
                      child: Text(
                        _searchOpen && _searchQuery.trim().isNotEmpty
                            ? 'No files match "${_searchQuery.trim()}".'
                            : 'No files match this filter.',
                        style: appFont(color: theme.text, fontSize: 13),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
    return graph;
  }

  Widget _glassButton({
    required IconData icon,
    required String tooltip,
    required RgTheme theme,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: theme.surface.withValues(alpha: 0.88),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: theme.border),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(9),
            child: Icon(icon, size: 18, color: theme.text),
          ),
        ),
      ),
    );
  }

  void _centerOnGraphPoint(Offset point) {
    final scale = _transformController.value.getMaxScaleOnAxis();
    if (scale <= 0) return;
    final tx = _viewport.width / 2 - point.dx * scale;
    final ty = _viewport.height / 2 - point.dy * scale;
    _transformController.value = Matrix4.diagonal3Values(scale, scale, 1)
      ..setTranslationRaw(tx, ty, 0);
  }

  Widget _buildMiniMap(RgTheme theme, Map<String, RgPoint> canvasPositions,
      double canvasWidth, double canvasHeight) {
    const mmW = 132.0;
    const mmH = 92.0;
    return GestureDetector(
      key: const ValueKey('rg-minimap'),
      onTapDown: (details) {
        final scale =
            math.min(mmW / canvasWidth, mmH / canvasHeight);
        final offX = (mmW - canvasWidth * scale) / 2;
        final offY = (mmH - canvasHeight * scale) / 2;
        final gx = (details.localPosition.dx - offX) / scale;
        final gy = (details.localPosition.dy - offY) / scale;
        _centerOnGraphPoint(Offset(gx, gy));
      },
      child: Container(
        width: mmW,
        height: mmH,
        decoration: BoxDecoration(
          color: theme.surface.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: theme.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: ValueListenableBuilder<Matrix4>(
          valueListenable: _transformController,
          builder: (context, matrix, _) => CustomPaint(
            painter: _RgMiniMapPainter(
              project: _project!,
              positions: canvasPositions,
              canvasWidth: canvasWidth,
              canvasHeight: canvasHeight,
              transform: matrix,
              viewport: _viewport,
              theme: theme,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatsBar(
      BuildContext context, RgProjectData project, RgDerived derived) {
    final theme = _effectiveTheme();
    final items = <(IconData, String)>[
      (LucideIcons.files, '${project.files.length} files'),
      (LucideIcons.link, '${project.dependencies.length} links'),
      (LucideIcons.alignLeft, '${project.totalLines} lines'),
      (LucideIcons.messageSquare, '${derived.notes.length} notes'),
      (LucideIcons.alertTriangle, '${derived.issues.length} security'),
      (LucideIcons.refreshCw, '${derived.cycles.length} cycles'),
      (LucideIcons.ghost, '${derived.orphans.length} orphans'),
    ];
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: theme.background.withValues(alpha: 0.82),
          border: Border(
              bottom: BorderSide(color: theme.border.withValues(alpha: 0.6))),
        ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final item in items)
                Padding(
                  padding: const EdgeInsets.only(right: 14),
                  child: Row(
                    children: [
                      Icon(item.$1, size: 13, color: theme.muted),
                      const SizedBox(width: 4),
                      Text(item.$2,
                          style: appFont(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: theme.text)),
                    ],
                  ),
                ),
              if (derived.issues.isNotEmpty)
                GestureDetector(
                  onTap: _openIntelligence,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEF4444).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                          color: const Color(0xFFEF4444).withValues(alpha: 0.5)),
                    ),
                    child: Text('View security report',
                        style: appFont(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFFEF4444))),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchField(RgTheme theme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: theme.surface.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: theme.border),
      ),
      child: Row(
        children: [
          Icon(LucideIcons.search, size: 16, color: theme.muted),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              autofocus: true,
              style: appFont(fontSize: 13, color: theme.text),
              decoration: InputDecoration(
                border: InputBorder.none,
                isDense: true,
                hintText: 'Search file name, path or language…',
                hintStyle: appFont(fontSize: 12, color: theme.muted),
              ),
              onChanged: (v) => _rebuild(() => _searchQuery = v),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: Icon(LucideIcons.x, size: 16, color: theme.muted),
            onPressed: () => _rebuild(() {
              _searchOpen = false;
              _searchQuery = '';
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomControls(
      BuildContext context, RgTheme theme, RgDerived derived) {
    const filters = <(String, String)>[
      ('all', 'All'),
      ('js', 'Code'),
      ('css', 'CSS'),
      ('html', 'HTML'),
      ('config', 'Config'),
      ('tests', 'Tests'),
      ('orphans', 'Orphans'),
      ('entry', 'Entry'),
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
      decoration: BoxDecoration(
        color: theme.background.withValues(alpha: 0.88),
        border: Border(
            top: BorderSide(color: theme.border.withValues(alpha: 0.6))),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 30,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final f in filters)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: _chip(
                        label: f.$2,
                        selected: _filter == f.$1,
                        theme: theme,
                        onTap: () {
                          _rebuild(() => _filter = f.$1);
                          _fitViewLater();
                        },
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Text('COLOR BY',
                    style: appFont(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                        color: theme.muted)),
                const SizedBox(width: 8),
                Expanded(
                  child: SizedBox(
                    height: 28,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        for (final mode in RgLayouts.colorByModes)
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: _chip(
                              label: mode,
                              selected: _colorBy == mode,
                              theme: theme,
                              onTap: () => _rebuild(() => _colorBy = mode),
                              small: true,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip({
    required String label,
    required bool selected,
    required RgTheme theme,
    required VoidCallback onTap,
    bool small = false,
  }) {
    final accent = theme.accent;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: EdgeInsets.symmetric(
            horizontal: small ? 8 : 10, vertical: small ? 3 : 5),
        decoration: BoxDecoration(
          color: selected
              ? accent.withValues(alpha: 0.2)
              : theme.surface.withValues(alpha: 0.8),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color: selected ? accent : theme.border,
              width: selected ? 1.4 : 1),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: appFont(
            fontSize: small ? 10 : 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? accent : theme.text,
          ),
        ),
      ),
    );
  }

  Widget _buildSelectionBar(
      BuildContext context, RgTheme theme, RgDerived derived) {
    final file = derived.fileByPath[_selectedNode];
    if (file == null) return const SizedBox.shrink();
    final issues = derived.issuesByFile[file.path] ?? const [];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: theme.surface.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.border),
      ),
      child: Row(
        children: [
          Icon(LucideIcons.fileCode,
              size: 16, color: Color(RgFileTypes.colorOf(file.extension))),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(file.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: appFont(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: theme.text)),
                Text(
                  '${file.path} · ${file.lineCount} lines'
                  '${issues.isNotEmpty ? ' · ${issues.length} issue${issues.length == 1 ? '' : 's'}' : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: appFont(fontSize: 10, color: theme.muted),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => _openCode(file.path),
            child: Text('Code',
                style: appFont(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: theme.accent)),
          ),
          TextButton(
            onPressed: () => _openNodeContext(file),
            child: Text('More',
                style: appFont(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: theme.accent)),
          ),
        ],
      ),
    );
  }
}

part of 'slide_canvas.dart';

extension SlideCanvasLayouts on SlideCanvas {
  Widget _splitLayout(Slide s, _VariantColors v) {
    return Positioned.fill(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 26),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  TypingText(
                    text: _heading(s.title.isEmpty ? 'Untitled' : s.title),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: _st(pal, true,
                        size: 26,
                        weight: FontWeight.w800,
                        height: 1.15,
                        color: v.title),
                  ),
                  const SizedBox(height: 14),
                  for (final p in s.points.take(6))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: TypingText(
                        text: p,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: _st(pal, false,
                            size: 13.5, height: 1.45, color: v.body),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              flex: 2,
              child: _masked(
                s,
                ClipRRect(
                  borderRadius: BorderRadius.circular(pal.cardRadius),
                  child: _hasImage(s)
                      ? _image(s, fit: BoxFit.cover)
                      : Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                pal.accent,
                                Color.lerp(pal.accent, pal.secondary, 0.55) ??
                                    pal.secondary,
                              ],
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            LucideIcons.image,
                            size: 30,
                            color: Colors.white.withValues(alpha: 0.75),
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _grid(Slide s, _VariantColors v, int columns) {
    final icons = s.icons ?? const [];
    final rows = (s.points.length / columns).ceil().clamp(1, 3);
    return _fitted(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          TypingText(
            text: _heading(s.title.isEmpty ? 'Untitled' : s.title),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _st(pal, true,
                size: 26, weight: FontWeight.w800, color: v.title),
          ),
          const SizedBox(height: 16),
          for (var r = 0; r < rows; r++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var c = 0; c < columns; c++)
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                            right: c < columns - 1 ? 10 : 0),
                        child: _gridTile(
                          s,
                          v,
                          r * columns + c,
                          icons,
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _gridTile(Slide s, _VariantColors v, int i, List<String> icons) {
    if (i >= s.points.length) return const SizedBox.shrink();
    final icon = _iconOf(i < icons.length ? icons[i] : 'zap', v.accent);
    // Fixed tile height: FittedBox's unbounded height forbids stretch,
    // and a consistent height keeps the grid rows level.
    return Container(
      height: 78,
      padding: const EdgeInsets.all(10),
      decoration: _cardBox(v),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          icon,
          const SizedBox(height: 6),
          TypingText(
            text: s.points[i],
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: _st(pal, false,
                size: 12, height: 1.3, weight: FontWeight.w600,
                color: v.body),
          ),
        ],
      ),
    );
  }

  Widget _bigNumber(Slide s, _VariantColors v) {
    final stat = s.stats.isNotEmpty
        ? s.stats.first
        : {'value': '', 'label': s.title};
    final value = (stat['value'] ?? '').toString();
    final label = (stat['label'] ?? '').toString();
    return LayoutBuilder(builder: (_, cons) {
      final h = cons.maxHeight;
      return Padding(
        padding: EdgeInsets.fromLTRB(h * 0.075, h * 0.09, h * 0.075, h * 0.12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _heading(s.title.isEmpty ? label : s.title),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: _st(pal, true,
                  size: (h * 0.036).clamp(12.0, 22.0),
                  weight: FontWeight.w700,
                  letterSpacing: 1.2,
                  color: v.muted),
            ),
            SizedBox(height: h * 0.02),
            TypingText(
              text: value.isEmpty ? '—' : value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _st(pal, true,
                  size: (h * 0.19).clamp(30.0, 96.0),
                  weight: FontWeight.w900,
                  height: 1.0,
                  color: v.accent),
            ),
            SizedBox(height: h * 0.015),
            TypingText(
              text: label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: _st(pal, false,
                  size: (h * 0.036).clamp(12.0, 22.0),
                  height: 1.3,
                  color: v.body),
            ),
            if (s.points.isNotEmpty) ...[
              SizedBox(height: h * 0.02),
              TypingText(
                text: s.points.first,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: _st(pal, false,
                    size: (h * 0.03).clamp(10.0, 17.0),
                    style: FontStyle.italic,
                    color: v.muted),
              ),
            ],
          ],
        ),
      );
    });
  }

  // ── Sequence layouts ──────────────────────────────────────────────

  Widget _timeline(Slide s, _VariantColors v) {
    final steps = s.steps.isNotEmpty
        ? [for (final st in s.steps) {'label': st['label'] ?? '', 'sub': st['sub'] ?? ''}]
        : [for (final p in s.points) {'label': '', 'sub': p}];
    return _fitted(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          TypingText(
            text: _heading(s.title.isEmpty ? 'Timeline' : s.title),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _st(pal, true,
                size: 26, weight: FontWeight.w800, color: v.title),
          ),
          const SizedBox(height: 14),
          for (var i = 0; i < steps.length; i++)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Column(
                    children: [
                      Container(
                        width: 20,
                        height: 20,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: i == 0 ? v.accent : v.accent.withValues(alpha: 0.35),
                          shape: BoxShape.circle,
                        ),
                        child: Text('${i + 1}',
                            style: _st(pal, true,
                                size: 10,
                                weight: FontWeight.w800,
                                color: v.onAccent)),
                      ),
                      if (i < steps.length - 1)
                        Expanded(
                          child: Container(
                            width: 2,
                            margin: const EdgeInsets.symmetric(vertical: 2),
                            color: v.accent.withValues(alpha: 0.25),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if ((steps[i]['label'] ?? '').isNotEmpty)
                            TypingText(
                              text: steps[i]['label']!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: _st(pal, true,
                                  size: 13.5,
                                  weight: FontWeight.w800,
                                  color: v.accent),
                            ),
                          TypingText(
                            text: steps[i]['sub'] ?? '',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: _st(pal, false,
                                size: 12, height: 1.35, color: v.body),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// Horizontal numbered steps (Gamma-style process flow).
  Widget _process(Slide s, _VariantColors v) {
    final steps = s.steps.isNotEmpty
        ? [for (final st in s.steps) {'label': st['label'] ?? '', 'sub': st['sub'] ?? ''}]
        : [for (final p in s.points) {'label': p, 'sub': ''}];
    final show = steps.take(5).toList();
    return _fitted(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          TypingText(
            text: _heading(s.title.isEmpty ? 'How it works' : s.title),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _st(pal, true,
                size: 26, weight: FontWeight.w800, color: v.title),
          ),
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < show.length; i++) ...[
                if (i > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: Container(
                      width: 18,
                      height: 2,
                      color: v.accent.withValues(alpha: 0.3),
                    ),
                  ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: v.accent.withValues(alpha: 0.14),
                          shape: BoxShape.circle,
                          border: Border.all(color: v.accent, width: 1.4),
                        ),
                        child: Text('${i + 1}',
                            style: _st(pal, true,
                                size: 13,
                                weight: FontWeight.w800,
                                color: v.accent)),
                      ),
                      const SizedBox(height: 8),
                      TypingText(
                        text: show[i]['label'] ?? '',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: _st(pal, true,
                            size: 12.5,
                            weight: FontWeight.w700,
                            height: 1.25,
                            color: v.title),
                      ),
                      if ((show[i]['sub'] ?? '').isNotEmpty) ...[
                        const SizedBox(height: 3),
                        TypingText(
                          text: show[i]['sub']!,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: _st(pal, false,
                              size: 10.5, height: 1.3, color: v.muted),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  // ── Data layouts ──────────────────────────────────────────────────

  Widget _stats(Slide s, _VariantColors v) {
    final items = s.stats.isNotEmpty
        ? s.stats
        : [
            for (final p in s.points.take(3))
              {'value': '', 'label': p}
          ];
    return _fitted(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          TypingText(
            text: _heading(s.title.isEmpty ? 'Key Numbers' : s.title),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _st(pal, true,
                size: 26, weight: FontWeight.w800, color: v.title),
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final item in items.take(4))
                Expanded(
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 96),
                    margin: const EdgeInsets.symmetric(horizontal: 5),
                    padding: const EdgeInsets.all(10),
                    decoration: _cardBox(v),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TypingText(
                          text: (item['value'] ?? '').isEmpty
                              ? '—'
                              : item['value']!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _st(pal, true,
                              size: 26,
                              weight: FontWeight.w900,
                              color: v.accent),
                        ),
                        const SizedBox(height: 4),
                        TypingText(
                          text: item['label'] ?? '',
                          maxLines: 3,
                          textAlign: TextAlign.center,
                          overflow: TextOverflow.ellipsis,
                          style: _st(pal, false,
                              size: 10.5, height: 1.3, color: v.body),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _comparison(Slide s, _VariantColors v) {
    final col1 = s.columns.isNotEmpty
        ? s.columns[0]
        : s.points.take((s.points.length / 2).ceil()).toList();
    final col2 = s.columns.length > 1
        ? s.columns[1]
        : s.points.skip((s.points.length / 2).ceil()).toList();
    final h1 = s.columnsHeading.isNotEmpty ? s.columnsHeading[0] : 'Before';
    final h2 = s.columnsHeading.length > 1 ? s.columnsHeading[1] : 'After';
    return _fitted(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          TypingText(
            text: _heading(s.title.isEmpty ? 'Comparison' : s.title),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _st(pal, true,
                size: 26, weight: FontWeight.w800, color: v.title),
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var side = 0; side < 2; side++) ...[
                if (side > 0) const SizedBox(width: 12),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: side == 1
                          ? v.accent.withValues(alpha: 0.10)
                          : v.card,
                      borderRadius: BorderRadius.circular(pal.cardRadius),
                      border: Border.all(
                        color: side == 1 ? v.accent : v.border,
                        width: side == 1 ? 1.4 : 1,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          side == 0 ? h1 : h2,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _st(pal, true,
                              size: 13,
                              weight: FontWeight.w800,
                              letterSpacing: 1.0,
                              color: side == 1 ? v.accent : v.title),
                        ),
                        const SizedBox(height: 8),
                        for (final p in (side == 0 ? col1 : col2).take(4))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 5),
                            child: TypingText(
                              text: '${side == 1 ? '✓' : '•'} $p',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: _st(pal, false,
                                  size: 12, height: 1.35, color: v.body),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _table(Slide s, _VariantColors v) {
    if (s.tableData.isEmpty) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TypingText(
            text: _heading(s.title.isEmpty ? 'Data Table' : s.title),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _st(pal, true, size: 26, weight: FontWeight.w800, color: v.title),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        TypingText(
          text: _heading(s.title.isEmpty ? 'Data Table' : s.title),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: _st(pal, true, size: 26, weight: FontWeight.w800, color: v.title),
        ),
        const SizedBox(height: 12),
        Container(
          decoration: _cardBox(v),
          child: Table(
            border: TableBorder.symmetric(
                inside: BorderSide(color: v.border, width: 0.6)),
            children: [
              for (var i = 0; i < s.tableData.length; i++)
                TableRow(
                  decoration: BoxDecoration(
                    color: i == 0
                        ? v.accent.withValues(alpha: 0.10)
                        : Colors.transparent,
                  ),
                  children: [
                    for (final cell in s.tableData[i])
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: TypingText(
                          text: cell,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: _st(pal, i == 0,
                              size: 11,
                              weight: i == 0 ? FontWeight.w800 : FontWeight.w400,
                              color: i == 0 ? v.accent : v.body),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }

  // ── Simple text layouts ───────────────────────────────────────────

  Widget _bullets(Slide s, _VariantColors v) {
    final icons = s.icons ?? const [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        TypingText(
          text: _heading(s.title.isEmpty ? 'Untitled' : s.title),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: _st(pal, true,
              size: 26, weight: FontWeight.w800, height: 1.2, color: v.title),
        ),
        const SizedBox(height: 12),
        for (var j = 0; j < s.points.length; j++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1, right: 9),
                  child: j < icons.length
                      ? _iconOf(icons[j], v.accent)
                      : Text('▸',
                          style: TextStyle(
                              color: v.accent,
                              fontWeight: FontWeight.w800,
                              fontSize: 14)),
                ),
                Expanded(
                  child: TypingText(
                    text: s.points[j],
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: _st(pal, false,
                        size: 13.5, height: 1.4, color: v.body),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _quote(Slide s, _VariantColors v) {
    final quoteText = s.points.isNotEmpty ? s.points.first : s.title;
    final author = s.quoteAuthor.isNotEmpty
        ? s.quoteAuthor
        : (s.points.length > 1 ? s.points[1] : '');
    return _fitted(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(LucideIcons.quote, size: 28, color: v.accent),
          const SizedBox(height: 10),
          TypingText(
            text: '"$quoteText"',
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: _st(pal, true,
                size: 19,
                style: FontStyle.italic,
                weight: FontWeight.w600,
                height: 1.4,
                color: v.title),
          ),
          if (author.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: 32,
              height: 2.5,
              decoration: BoxDecoration(
                  color: v.accent, borderRadius: BorderRadius.circular(2)),
            ),
            const SizedBox(height: 8),
            TypingText(
              text: '— $author',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _st(pal, false,
                  size: 13, weight: FontWeight.w700, color: v.accent),
            ),
          ],
        ],
      ),
    );
  }

  Widget _summary(Slide s, _VariantColors v) {
    return _fitted(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(LucideIcons.checkCircle2, size: 22, color: v.accent),
              const SizedBox(width: 9),
              Expanded(
                child: TypingText(
                  text: _heading(s.title.isEmpty ? 'Key Takeaways' : s.title),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _st(pal, true,
                      size: 26, weight: FontWeight.w800, color: v.title),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          for (final p in s.points)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 1, right: 9),
                    child: Icon(LucideIcons.check,
                        size: 15, color: v.accent),
                  ),
                  Expanded(
                    child: TypingText(
                      text: p,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: _st(pal, false,
                          size: 14, height: 1.4, color: v.body),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // ── Shared helpers ────────────────────────────────────────────────


  Widget _teamLayout(Slide s, _VariantColors v) {
    final members = s.steps.isNotEmpty
        ? s.steps
        : s.points.map((p) {
            final parts = p.split(':');
            return {
              'label': parts[0].trim(),
              'sub': parts.length > 1 ? parts.sublist(1).join(':').trim() : '',
            };
          }).toList();
    final count = members.isEmpty ? 3 : members.length.clamp(1, 4);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _headerBlock(s, v),
        const SizedBox(height: 12),
        Row(
          children: [
            for (int i = 0; i < count; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: v.card,
                    borderRadius: BorderRadius.circular(pal.cardRadius),
                    border: Border.all(color: v.border),
                  ),
                  child: Column(
                    children: [
                      CircleAvatar(
                        radius: 20,
                        backgroundColor: v.accent.withValues(alpha: 0.18),
                        child: Icon(
                          _iconData(s.icons != null && i < s.icons!.length ? s.icons![i] : 'users'),
                          size: 20,
                          color: v.accent,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        i < members.length ? (members[i]['label'] ?? '') : 'Member ${i + 1}',
                        style: _st(pal, true, size: 12, weight: FontWeight.w700, color: v.title),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        i < members.length ? (members[i]['sub'] ?? '') : 'Role / Bio',
                        style: _st(pal, false, size: 9.5, color: v.muted),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _pricingLayout(Slide s, _VariantColors v) {
    final cols = s.columns.isNotEmpty
        ? s.columns
        : s.points.map((p) => [p]).toList();
    final headings = s.columnsHeading.isNotEmpty
        ? s.columnsHeading
        : ['Basic', 'Pro', 'Enterprise'];
    final count = headings.length.clamp(1, 3);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _headerBlock(s, v),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (int i = 0; i < count; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: i == 1 ? v.accent.withValues(alpha: 0.12) : v.card,
                    borderRadius: BorderRadius.circular(pal.cardRadius),
                    border: Border.all(
                      color: i == 1 ? v.accent : v.border,
                      width: i == 1 ? 1.5 : 1.0,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        headings[i],
                        style: _st(pal, true, size: 13, weight: FontWeight.w800, color: v.title),
                      ),
                      const SizedBox(height: 4),
                      Container(height: 1, color: v.border),
                      const SizedBox(height: 8),
                      if (i < cols.length)
                        for (final item in cols[i].take(4)) ...[
                          Row(
                            children: [
                              Icon(LucideIcons.check, size: 12, color: v.accent),
                              const SizedBox(width: 5),
                              Expanded(
                                child: Text(
                                  item,
                                  style: _st(pal, false, size: 9.5, color: v.body),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                        ],
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _faqLayout(Slide s, _VariantColors v) {
    final items = s.steps.isNotEmpty
        ? s.steps
        : s.points.map((p) {
            final parts = p.split('?');
            return {
              'label': parts[0].endsWith('?') ? parts[0] : '${parts[0]}?',
              'sub': parts.length > 1 ? parts.sublist(1).join('?').trim() : '',
            };
          }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _headerBlock(s, v),
        const SizedBox(height: 10),
        for (int i = 0; i < items.length.clamp(1, 3); i++) ...[
          if (i > 0) const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: v.card,
              borderRadius: BorderRadius.circular(pal.cardRadius),
              border: Border.all(color: v.border),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(LucideIcons.helpCircle, size: 14, color: v.accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        items[i]['label'] ?? '',
                        style: _st(pal, true, size: 11, weight: FontWeight.w700, color: v.title),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        items[i]['sub'] ?? '',
                        style: _st(pal, false, size: 9.5, color: v.body),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }


}

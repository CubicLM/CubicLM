part of '../cubic_dns_benchmark_view.dart';

extension _CubicDnsHomeX on _CubicDnsBenchmarkViewState {
  Widget _buildControls(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final filtered = _filtered;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      style: appFont(fontSize: 13),
                      decoration: InputDecoration(
                        hintText: 'Filter nodes by name, org or IP…',
                        hintStyle:
                            appFont(fontSize: 12, color: Dt.textPlaceholder),
                        prefixIcon: const Icon(LucideIcons.search, size: 16),
                        filled: true,
                        fillColor: isDark ? Dt.cardDark : Dt.card,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(11),
                          borderSide: const BorderSide(color: Dt.hairline),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(11),
                          borderSide: const BorderSide(color: Dt.hairline),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                      ),
                      onChanged: (v) => _rebuild(() => _query = v),
                    ),
                    const SizedBox(height: 4),
                    Text('${filtered.length} / ${dnsProviders.length} nodes',
                        style: appFont(
                            fontSize: 11, color: Dt.textPlaceholder)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                children: [
                  OutlinedButton.icon(
                    onPressed: () =>
                        _rebuild(() => _showFilters = !_showFilters),
                    icon: const Icon(LucideIcons.slidersHorizontal, size: 15),
                    label: Text(
                      _filters.activeCount > 0
                          ? 'Filters (${_filters.activeCount})'
                          : 'Filters',
                      style: appFont(fontSize: 11.5),
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 11),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(11)),
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (_showFilters) ...[
            const SizedBox(height: 10),
            _buildFilterMatrix(context),
          ],
        ],
      ),
    );
  }

  Widget _buildFilterMatrix(BuildContext context) {
    final toggles = <(String, String, bool, void Function())>[
      ('Ad Blocking', 'Block ads & trackers', _filters.adBlocking, () {
        _rebuild(() => _filters =
            _filters.copyWith(adBlocking: !_filters.adBlocking));
      }),
      ('Malware X', 'Threat intelligence', _filters.malwareProtection, () {
        _rebuild(() => _filters = _filters.copyWith(
            malwareProtection: !_filters.malwareProtection));
      }),
      ('Secure DNS', 'Enforce DoH', _filters.doh, () {
        _rebuild(() => _filters = _filters.copyWith(doh: !_filters.doh));
      }),
      ('High Privacy', 'Zero-logging nodes', _filters.privacyHigh, () {
        _rebuild(() => _filters =
            _filters.copyWith(privacyHigh: !_filters.privacyHigh));
      }),
      ('Family Safe', 'Content filtering', _filters.familyFilter, () {
        _rebuild(() => _filters =
            _filters.copyWith(familyFilter: !_filters.familyFilter));
      }),
      ('IPv6 address', 'Next-gen addressing', _filters.ipv6, () {
        _rebuild(() => _filters = _filters.copyWith(ipv6: !_filters.ipv6));
      }),
      ('DoT host', 'TLS hostname set', _filters.dot, () {
        _rebuild(() => _filters = _filters.copyWith(dot: !_filters.dot));
      }),
    ];
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Dt.hairline),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 340),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text('Region',
                  style: appFont(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                      color: Dt.textSecondary)),
              const Spacer(),
              if (_filters.activeCount > 0 ||
                  _filters.region.isNotEmpty)
                TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 28),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () => _rebuild(
                      () => _filters =
                          _filters.copyWith(region: '', adBlocking: false, malwareProtection: false, familyFilter: false, privacyHigh: false, ipv6: false, doh: false, dot: false)),
                  child: const Text('Clear',
                      style: TextStyle(fontSize: 11)),
                ),
            ],
          ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _regionChip('All Regions', ''),
              for (final r in dnsRegions) _regionChip(r, r),
            ],
          ),
          const SizedBox(height: 10),
          Text('Capability matrix',
              style: appFont(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                  color: Dt.textSecondary)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final t in toggles)
                InkWell(
                  onTap: t.$4,
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: t.$3
                          ? Dt.accent.withValues(alpha: 0.14)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                          color: t.$3 ? Dt.accent : Dt.hairline,
                          width: t.$3 ? 1.4 : 1),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          t.$3 ? LucideIcons.check : LucideIcons.circle,
                          size: 12,
                          color: t.$3 ? Dt.accent : Dt.textPlaceholder,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(t.$1,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: appFont(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color:
                                      t.$3 ? Dt.accent : Dt.textPrimary)),
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(t.$2,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: appFont(
                                  fontSize: 9.5,
                                  color: Dt.textPlaceholder)),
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
      ),
    );
  }

  Widget _regionChip(String label, String value) {
    final selected = _filters.region == value;
    return ChoiceChip(
      label: Text(label, style: appFont(fontSize: 11)),
      selected: selected,
      showCheckmark: false,
      selectedColor: Dt.accent,
      backgroundColor: Dt.pillMuted,
      labelStyle: appFont(
          fontSize: 11,
          color: selected ? Colors.white : Dt.textPrimary,
          fontWeight: FontWeight.w600),
      onSelected: (_) =>
          _rebuild(() => _filters = _filters.copyWith(region: value)),
    );
  }

  Widget _buildProgress(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pct = _total == 0 ? 0.0 : _completed / _total;
    final leaders = DnsBenchEngine.topByLatency(_filtered, _results, count: 3);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isDark ? Dt.cardDark : Dt.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Dt.hairline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(_running ? LucideIcons.loader2 : LucideIcons.activity,
                    size: 16,
                    color: _running ? Dt.accent : Dt.textPlaceholder),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _running
                        ? 'Testing… $_completed / $_total'
                        : _doneCount > 0
                            ? '$_doneCount tested · Global avg ${_globalAvg.toStringAsFixed(1)} ms'
                            : 'Ready — run a real DoH benchmark',
                    style: appFont(
                        fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                ),
                if (_running)
                  TextButton(
                    onPressed: _stopAll,
                    child: const Text('Stop',
                        style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.redAccent)),
                  )
                else
                  FilledButton.icon(
                    onPressed: _filtered.isEmpty ? null : _runAll,
                    icon: const Icon(LucideIcons.play, size: 14),
                    label: Text(_doneCount > 0 ? 'Re-run' : 'Run benchmark',
                        style: appFont(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white)),
                    style: FilledButton.styleFrom(
                      backgroundColor: Dt.accent,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(9)),
                    ),
                  ),
              ],
            ),
            if (_running || _completed > 0) ...[
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: LinearProgressIndicator(
                  value: _running ? pct : (_total == 0 ? 0 : 1),
                  minHeight: 6,
                  backgroundColor: Dt.hairline,
                  color: Dt.accent,
                ),
              ),
            ],
            if (leaders.isNotEmpty) ...[
              const SizedBox(height: 8),
              const Divider(height: 1, color: Dt.hairline),
              const SizedBox(height: 8),
              Text('PERFORMANCE LEADERS',
                  style: appFont(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.7,
                      color: Dt.textSecondary)),
              const SizedBox(height: 6),
              for (var i = 0; i < leaders.length; i++)
                InkWell(
                  onTap: () => _openDetails(leaders[i].provider),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        Container(
                          width: 20,
                          height: 20,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: i == 0
                                ? const Color(0xFFF59E0B)
                                : Dt.pillMuted,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text('${i + 1}',
                              style: appFont(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: i == 0
                                      ? Colors.white
                                      : Dt.textSecondary)),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(leaders[i].provider.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: appFont(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600)),
                        ),
                        Text(
                          '${leaders[i].result.avgLatency.toStringAsFixed(1)} ms',
                          style: appFont(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: _speedColor(
                                  leaders[i].result.avgLatency)),
                        ),
                        const SizedBox(width: 6),
                        Text('score ${leaders[i].result.score}',
                            style: appFont(
                                fontSize: 10.5, color: Dt.textPlaceholder)),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 6),
              Row(
                children: [
                  TextButton.icon(
                    onPressed: _shareTop,
                    icon: const Icon(LucideIcons.share2, size: 13),
                    label: const Text('Share top results'),
                  ),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: _openExport,
                    icon: const Icon(LucideIcons.download, size: 13),
                    label: const Text('Export'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Color _speedColor(double avgMs) {
    final cat = dnsSpeedCategory(avgMs);
    return switch (cat) {
      DnsSpeedCategory.fast => const Color(0xFF10B981),
      DnsSpeedCategory.medium => const Color(0xFFF59E0B),
      DnsSpeedCategory.slow => const Color(0xFFF43F5E),
      DnsSpeedCategory.unknown => Dt.textPlaceholder,
    };
  }

  Widget _buildTabs(BuildContext context) {
    const tabs = <(int, String, IconData)>[
      (0, 'Grid', LucideIcons.layoutGrid),
      (1, 'Leaders', LucideIcons.trophy),
      (2, 'Charts', LucideIcons.barChart3),
      (3, 'Map', LucideIcons.globe),
      (4, 'Profile', LucideIcons.user),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: SizedBox(
        height: 36,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: tabs.length,
          separatorBuilder: (_, __) => const SizedBox(width: 6),
          itemBuilder: (context, i) {
            final t = tabs[i];
            final selected = _tab == t.$1;
            return ChoiceChip(
              avatar: Icon(t.$3,
                  size: 13,
                  color: selected ? Colors.white : Dt.textSecondary),
              label: Text(t.$2, style: appFont(fontSize: 12)),
              selected: selected,
              showCheckmark: false,
              selectedColor: Dt.accent,
              backgroundColor: Dt.pillMuted,
              labelStyle: appFont(
                  fontSize: 12,
                  color: selected ? Colors.white : Dt.textPrimary,
                  fontWeight: FontWeight.w600),
              onSelected: (_) {
                _rebuild(() => _tab = t.$1);
                if (t.$1 == 4 && _profile == null && !_profileLoading) {
                  WidgetsBinding.instance.addPostFrameCallback(
                      (_) => _refreshProfile());
                }
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    switch (_tab) {
      case 1:
        return _buildLeaderboardTab(context);
      case 2:
        return _buildChartsTab(context);
      case 3:
        return _buildMapTab(context);
      case 4:
        return _buildProfileTab(context);
      default:
        return _buildGridTab(context);
    }
  }

  // ── Grid tab ────────────────────────────────────────────────────────
  Widget _buildGridTab(BuildContext context) {
    final filtered = _filtered;
    if (filtered.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(LucideIcons.searchX,
                  size: 36, color: Dt.textPlaceholder),
              const SizedBox(height: 10),
              Text('No providers match',
                  style: appFont(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text('Try a different search or clear the filters.',
                  style: appFont(
                      fontSize: 12, color: Dt.textPlaceholder)),
            ],
          ),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        for (final p in filtered) ...[
          _DnsCard(
            provider: p,
            result: _results[p.id],
            isTesting: _testingSingle.contains(p.id) ||
                _results[p.id]?.status == DnsResultStatus.testing,
            onTap: () => _openDetails(p),
            onTest: () => _testSingle(p),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }

  // ── Leaderboard tab ─────────────────────────────────────────────────
  Widget _buildLeaderboardTab(BuildContext context) {
    final rows = DnsBenchEngine.leaderboard(
      _filtered,
      _results,
      sortKey: _sortKey,
      ascending: _sortAsc,
    );
    if (rows.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(LucideIcons.radioTower,
                  size: 36, color: Dt.textPlaceholder),
              const SizedBox(height: 10),
              Text('Awaiting System Initialization',
                  style: appFont(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text('Execute the benchmark to populate the matrix.',
                  style: appFont(
                      fontSize: 12, color: Dt.textPlaceholder)),
            ],
          ),
        ),
      );
    }
    const keys = <(String, String)>[
      ('avgLatency', 'Latency'),
      ('reliability', 'Reliability'),
      ('score', 'Score'),
      ('securityScore', 'Safety'),
      ('name', 'Name'),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        SizedBox(
          height: 34,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: keys.length,
            separatorBuilder: (_, __) => const SizedBox(width: 6),
            itemBuilder: (context, i) {
              final k = keys[i];
              final selected = _sortKey == k.$1;
              return ChoiceChip(
                label: Text(
                  selected
                      ? '${k.$2} ${_sortAsc ? '↑' : '↓'}'
                      : k.$2,
                  style: appFont(fontSize: 11.5),
                ),
                selected: selected,
                showCheckmark: false,
                selectedColor: Dt.accent,
                backgroundColor: Dt.pillMuted,
                labelStyle: appFont(
                    fontSize: 11.5,
                    color: selected ? Colors.white : Dt.textPrimary,
                    fontWeight: FontWeight.w600),
                onSelected: (_) {
                  _rebuild(() {
                    if (_sortKey == k.$1) {
                      _sortAsc = !_sortAsc;
                    } else {
                      _sortKey = k.$1;
                      _sortAsc = k.$1 == 'avgLatency' || k.$1 == 'name';
                    }
                  });
                },
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        for (var i = 0; i < rows.length; i++)
          InkWell(
            onTap: () => _openDetails(rows[i].provider),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(
                  horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Theme.of(context).brightness == Brightness.dark
                    ? Dt.cardDark
                    : Dt.card,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Dt.hairline),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 30,
                    child: Row(
                      children: [
                        Text('${i + 1}'.padLeft(2, '0'),
                            style: appFont(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: Dt.textSecondary,
                                )),
                        if (i == 0)
                          const Padding(
                            padding: EdgeInsets.only(left: 2),
                            child: Icon(LucideIcons.trophy,
                                size: 12, color: Color(0xFFF59E0B)),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(rows[i].provider.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: appFont(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700)),
                        Text(rows[i].provider.organization,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: appFont(
                                fontSize: 10,
                                color: Dt.textPlaceholder)),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${rows[i].result.avgLatency.toStringAsFixed(1)} ms',
                        style: appFont(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: _speedColor(
                                rows[i].result.avgLatency)),
                      ),
                      Text(
                        'score ${rows[i].result.score} · ${rows[i].provider.securityScore} safety',
                        style: appFont(
                            fontSize: 9.5, color: Dt.textPlaceholder),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  // ── Charts tab ──────────────────────────────────────────────────────
  Widget _buildChartsTab(BuildContext context) {
    final tested = _filtered
        .where((p) => _results[p.id]?.status == DnsResultStatus.complete)
        .toList();
    if (tested.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('Run the benchmark to see charts.',
              style: TextStyle(color: Dt.textPlaceholder)),
        ),
      );
    }
    final sorted = [...tested];
    double metric(DnsProvider p) {
      final r = _results[p.id]!;
      return switch (_chartView) {
        'reliability' => r.reliability,
        'score' => r.score.toDouble(),
        _ => r.avgLatency,
      };
    }

    sorted.sort((a, b) {
      final cmp = metric(a).compareTo(metric(b));
      return _chartView == 'latency' ? cmp : -cmp;
    });
    final top = sorted.take(20).toList();
    final maxV = top.map(metric).fold<double>(0, (a, b) => math.max(a, b));
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Row(
          children: [
            for (final t in const [
              ('latency', 'Speed', LucideIcons.activity),
              ('reliability', 'Stable', LucideIcons.shieldCheck),
              ('score', 'Index', LucideIcons.trendingUp),
            ])
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  avatar: Icon(t.$3, size: 13),
                  label: Text(t.$2, style: appFont(fontSize: 11.5)),
                  selected: _chartView == t.$1,
                  showCheckmark: false,
                  selectedColor: Dt.accent,
                  backgroundColor: Dt.pillMuted,
                  labelStyle: appFont(
                      fontSize: 11.5,
                      color: _chartView == t.$1
                          ? Colors.white
                          : Dt.textPrimary,
                      fontWeight: FontWeight.w600),
                  onSelected: (_) =>
                      _rebuild(() => _chartView = t.$1),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          _chartView == 'latency'
              ? 'Latency delta — top 20 tested nodes (lower is better)'
              : _chartView == 'reliability'
                  ? 'Reliability factor — success rate %'
                  : 'Performance index — weighted score',
          style: appFont(fontSize: 11, color: Dt.textSecondary),
        ),
        const SizedBox(height: 10),
        _DnsBarChart(
          entries: [
            for (final p in top)
              (
                label: p.name.length > 14
                    ? '${p.name.substring(0, 14)}…'
                    : p.name,
                value: metric(p),
                color: _chartBarColor(p),
              ),
          ],
          maxValue: maxV == 0 ? 1 : maxV,
          unit: _chartView == 'latency' ? 'ms' : '%',
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Dt.accent.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Dt.hairline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Scoring algorithm',
                  style: appFont(
                      fontSize: 12, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(
                'Score = 60% latency score (100 − avg/5 ms) + 30% reliability (successful DoH queries) + 10% provider security score. Providers without a DoH endpoint are not simulated and show as no-DoH.',
                style: appFont(
                    fontSize: 11.5,
                    color: Dt.textSecondary,
                    height: 1.4),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Color _chartBarColor(DnsProvider p) {
    if (_chartView == 'latency') {
      final ms = _results[p.id]?.avgLatency ?? 0;
      return switch (dnsSpeedCategory(ms)) {
        DnsSpeedCategory.fast => const Color(0xFF10B981),
        DnsSpeedCategory.medium => const Color(0xFFF59E0B),
        DnsSpeedCategory.slow => const Color(0xFFF43F5E),
        DnsSpeedCategory.unknown => Dt.textPlaceholder,
      };
    }
    return const Color(0xFF3B82F6);
  }

  // ── Map tab ─────────────────────────────────────────────────────────
  Widget _buildMapTab(BuildContext context) {
    final providers = _filtered;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Spatial node matrix',
              style: appFont(fontWeight: FontWeight.w800, fontSize: 14)),
          Text(
            'Equirectangular projection — dot size grows with tested nodes at that spot; colour follows speed category.',
            style: appFont(fontSize: 11, color: Dt.textSecondary),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _legendDot(const Color(0xFF10B981), 'Sub 100ms'),
                _legendDot(const Color(0xFFF59E0B), '100–300ms'),
                _legendDot(const Color(0xFFF43F5E), '300ms+'),
                _legendDot(Dt.textPlaceholder, 'Untested'),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Dt.hairline),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: InteractiveViewer(
                  minScale: 0.6,
                  maxScale: 6,
                  child: CustomPaint(
                    painter: _DnsWorldPainter(
                      providers: providers,
                      results: _results,
                      dark: Theme.of(context).brightness == Brightness.dark,
                    ),
                    size: const Size(720, 380),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Pinch to zoom · drag to pan. Tap a provider card in the Grid tab for full details.',
            style: appFont(fontSize: 10.5, color: Dt.textPlaceholder),
          ),
        ],
      ),
    );
  }

  Widget _legendDot(Color c, String label) => Padding(
        padding: const EdgeInsets.only(right: 12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: c, shape: BoxShape.circle),
            ),
            const SizedBox(width: 4),
            Text(label,
                style: appFont(fontSize: 10, color: Dt.textSecondary)),
          ],
        ),
      );

  // ── Profile tab ─────────────────────────────────────────────────────
  Widget _buildProfileTab(BuildContext context) {
    if (_profileLoading && _profile == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final profile = _profile;
    if (profile == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(LucideIcons.user,
                  size: 36, color: Dt.textPlaceholder),
              const SizedBox(height: 10),
              Text(_profileError ?? 'No profile data yet.',
                  textAlign: TextAlign.center,
                  style: appFont(fontSize: 12, color: Dt.textSecondary)),
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: _refreshProfile,
                icon: const Icon(LucideIcons.refreshCw, size: 14),
                label: const Text('Load network profile'),
                style: FilledButton.styleFrom(
                    backgroundColor: Dt.accent,
                    foregroundColor: Colors.white),
              ),
            ],
          ),
        ),
      );
    }
    return _DnsProfileBody(
      profile: profile,
      loading: _profileLoading,
      onRefresh: _refreshProfile,
    );
  }
}

class _DnsCard extends StatelessWidget {
  final DnsProvider provider;
  final DnsTestResult? result;
  final bool isTesting;
  final VoidCallback onTap;
  final VoidCallback onTest;

  const _DnsCard({
    required this.provider,
    required this.result,
    required this.isTesting,
    required this.onTap,
    required this.onTest,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final complete = result?.status == DnsResultStatus.complete;
    final cat = complete
        ? dnsSpeedCategory(result!.avgLatency)
        : DnsSpeedCategory.unknown;
    final speedColor = switch (cat) {
      DnsSpeedCategory.fast => const Color(0xFF10B981),
      DnsSpeedCategory.medium => const Color(0xFFF59E0B),
      DnsSpeedCategory.slow => const Color(0xFFF43F5E),
      DnsSpeedCategory.unknown => Dt.textPlaceholder,
    };
    final statusLabel = isTesting
        ? 'TESTING'
        : result?.status == DnsResultStatus.error
            ? 'ERROR'
            : result?.status == DnsResultStatus.noDoh
                ? 'NO DOH'
                : cat.name.toUpperCase();
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isDark ? Dt.cardDark : Dt.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Dt.hairline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Dt.accent.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(isTesting
                      ? LucideIcons.loader2
                      : LucideIcons.server),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(provider.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: appFont(
                              fontSize: 13.5, fontWeight: FontWeight.w800)),
                      Text(provider.organization,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: appFont(
                              fontSize: 10, color: Dt.textPlaceholder)),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: speedColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(statusLabel,
                      style: appFont(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          color: isTesting
                              ? Dt.accent
                              : complete
                                  ? speedColor
                                  : Dt.textPlaceholder)),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  complete ? '${result!.avgLatency.round()}' : '--',
                  style: appFont(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: complete ? speedColor : Dt.textPlaceholder,
                      ),
                ),
                const SizedBox(width: 4),
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Text('ms',
                      style: appFont(
                          fontSize: 10, color: Dt.textPlaceholder)),
                ),
                const Spacer(),
                _miniIcon(provider.hasDoh, LucideIcons.lock),
                _miniIcon(provider.hasDot, LucideIcons.shieldCheck),
                _miniIcon(provider.hasIpv6, LucideIcons.globe2),
              ],
            ),
            const SizedBox(height: 8),
            _ipRow(context, 'P', provider.ipv4Primary),
            if (provider.ipv4Secondary.isNotEmpty)
              _ipRow(context, 'S', provider.ipv4Secondary),
            const SizedBox(height: 8),
            Row(
              children: [
                _miniIcon(provider.adBlocking, LucideIcons.ban),
                _miniIcon(provider.malwareProtection, LucideIcons.shieldAlert),
                _miniIcon(provider.familyFilter, LucideIcons.users),
                const Spacer(),
                Text(
                  '${provider.country} · ${provider.region}',
                  style: appFont(
                      fontSize: 10, color: Dt.textPlaceholder),
                ),
                const SizedBox(width: 8),
                InkWell(
                  onTap: isTesting ? null : onTest,
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Dt.accent.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(LucideIcons.zap,
                        size: 15,
                        color: isTesting
                            ? Dt.textPlaceholder
                            : Dt.accent),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniIcon(bool active, IconData icon) => Padding(
        padding: const EdgeInsets.only(right: 6),
        child: Icon(icon,
            size: 14,
            color: active
                ? const Color(0xFF10B981)
                : Dt.textPlaceholder.withValues(alpha: 0.45)),
      );

  Widget _ipRow(BuildContext context, String label, String ip) {
    return InkWell(
      onTap: ip.isEmpty
          ? null
          : () async {
              await Clipboard.setData(ClipboardData(text: ip));
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text('${label == 'P' ? 'Primary' : 'Secondary'} IP copied.')));
              }
            },
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
        child: Row(
          children: [
            SizedBox(
              width: 14,
              child: Text(label,
                  style: appFont(
                      fontSize: 10,
                      fontStyle: FontStyle.italic,
                      color: Dt.textPlaceholder)),
            ),
            Expanded(
              child: Text(ip,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: appFont(
                      fontSize: 11.5,
                                            color: Dt.textSecondary)),
            ),
            const Icon(LucideIcons.copy,
                size: 11, color: Dt.textPlaceholder),
          ],
        ),
      ),
    );
  }
}

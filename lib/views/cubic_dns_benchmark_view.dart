import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:pdf/pdf.dart' as pdf;
import 'package:pdf/widgets.dart' as pw;
import 'package:url_launcher/url_launcher.dart';

import '../services/cubic_dns_service.dart';
import '../theme/design_tokens.dart';
import '../utils/export_file.dart';

part 'cubic_dns_benchmark/dns_home.dart';
part 'cubic_dns_benchmark/dns_painters.dart';
part 'cubic_dns_benchmark/dns_sheets.dart';
part 'cubic_dns_benchmark/dns_profile_view.dart';

/// CubicDNS Benchmark — native NETPULSE-style DNS speed lab: run real
/// DNS-over-HTTPS latency tests across 294 bundled providers, browse the
/// leaderboard/charts, inspect a provider with security metrics, check
/// your network profile and export results. Everything follows the app
/// light/dark theme.
class CubicDnsBenchmarkView extends StatefulWidget {
  const CubicDnsBenchmarkView({super.key});

  @override
  State<CubicDnsBenchmarkView> createState() => _CubicDnsBenchmarkViewState();
}

class _CubicDnsBenchmarkViewState extends State<CubicDnsBenchmarkView>
    with SingleTickerProviderStateMixin {
  int _tab = 0; // 0 grid, 1 leaderboard, 2 charts, 3 map, 4 profile
  DnsFilterState _filters = const DnsFilterState();
  bool _showFilters = false;
  final Map<String, DnsTestResult> _results = {};
  final Set<String> _testingSingle = {};
  bool _running = false;
  bool _stopRequested = false;
  int _completed = 0;
  int _total = 0;
  late final AnimationController _pulse;
  DnsNetworkProfile? _profile;
  bool _profileLoading = false;
  String? _profileError;
  String _chartView = 'latency';
  String _sortKey = 'avgLatency';
  bool _sortAsc = true;
  String _query = '';

  List<DnsProvider> get _filtered {
    final providers = dnsProviders.where(_filters.matches).toList();
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return providers;
    return providers
        .where((p) =>
            '${p.name} ${p.organization} ${p.ipv4Primary} ${p.country}'
                .toLowerCase()
                .contains(q))
        .toList();
  }

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
        vsync: this, duration: const Duration(seconds: 2))
      ..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  void _rebuild([VoidCallback? fn]) {
    setState(() {
      fn?.call();
    });
  }

  Future<void> _runAll() async {
    if (_running) return;
    final targets = _filtered;
    if (targets.isEmpty) return;
    _rebuild(() {
      _running = true;
      _stopRequested = false;
      _completed = 0;
      _total = targets.length;
      _results.clear();
      for (final p in targets) {
        _results[p.id] = DnsTestResult.testing(p.id);
      }
    });
    final results = await CubicDnsService.testAll(
      targets,
      concurrency: 8,
      shouldStop: () => _stopRequested,
      onProgress: (result, completed, total) {
        if (!mounted) return;
        _rebuild(() {
          _results[result.providerId] = result;
          _completed = completed;
          _total = total;
        });
      },
    );
    if (!mounted) return;
    _rebuild(() {
      _running = false;
      _results.addAll(results);
    });
  }

  void _stopAll() {
    _rebuild(() {
      _stopRequested = true;
      _running = false;
    });
  }

  Future<void> _testSingle(DnsProvider provider) async {
    if (_testingSingle.contains(provider.id)) return;
    _rebuild(() {
      _testingSingle.add(provider.id);
      _results[provider.id] = DnsTestResult.testing(provider.id);
    });
    try {
      final result = await CubicDnsService.testProvider(provider);
      if (mounted) {
        _rebuild(() => _results[provider.id] = result);
      }
    } catch (_) {
      if (mounted) {
        _rebuild(() => _results[provider.id] = DnsTestResult.failed(provider.id));
      }
    } finally {
      if (mounted) _rebuild(() => _testingSingle.remove(provider.id));
    }
  }

  Future<void> _refreshProfile() async {
    _rebuild(() {
      _profileLoading = true;
      _profileError = null;
    });
    try {
      final profile = await CubicDnsService.fetchProfile();
      if (!mounted) return;
      _rebuild(() {
        _profile = profile;
        _profileLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      _rebuild(() {
        _profileError = e.toString();
        _profileLoading = false;
      });
    }
  }

  void _openDetails(DnsProvider provider) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DnsDetailsSheet(
        provider: provider,
        result: _results[provider.id],
        isTesting: _testingSingle.contains(provider.id),
        onTest: () => _testSingle(provider),
      ),
    );
  }

  void _openExport() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DnsExportSheet(
        providers: _filtered,
        results: _results,
      ),
    );
  }

  void _openProfile() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DnsProfileSheet(
        profile: _profile,
        loading: _profileLoading,
        error: _profileError,
        onRefresh: _refreshProfile,
        onLoaded: (profile) {
          if (mounted) {
            _rebuild(() {
              _profile = profile;
              _profileError = null;
              _profileLoading = false;
            });
          }
        },
      ),
    );
  }

  void _shareTop() async {
    final text = DnsBenchEngine.shareText(_filtered, _results);
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Results copied to clipboard.')));
    }
  }

  double get _globalAvg {
    final done = _results.values
        .where((r) => r.status == DnsResultStatus.complete)
        .toList();
    if (done.isEmpty) return 0;
    return done.fold<double>(0, (a, r) => a + r.avgLatency) / done.length;
  }

  int get _doneCount => _results.values
      .where((r) => r.status == DnsResultStatus.complete)
      .length;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark ? Dt.canvasDark : Dt.canvas,
      appBar: AppBar(
        backgroundColor: isDark ? Dt.canvasDark : Dt.canvas,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('CubicDNS Benchmark',
                style: appFont(fontWeight: FontWeight.w800, fontSize: 17)),
            Text('Global DNS speed lab — real DoH tests',
                style: appFont(fontSize: 11, color: Dt.textSecondary)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Network profile',
            icon: const Icon(LucideIcons.user, size: 19),
            onPressed: _openProfile,
          ),
          IconButton(
            tooltip: 'Export results',
            icon: const Icon(LucideIcons.download, size: 19),
            onPressed: _doneCount == 0 ? null : _openExport,
          ),
        ],
      ),
      body: Column(
        children: [
          _buildTicker(context),
          // Header (search/filters + progress/leaders) is height-capped and
          // scrollable so it can never push the tab body off-screen — the
          // filters panel and the leaders strip each grow tall on their own.
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final headerMax = (constraints.maxHeight - 46 - 180)
                    .clamp(120.0, 10000.0);
                return Column(
                  children: [
                    ConstrainedBox(
                      constraints: BoxConstraints(maxHeight: headerMax),
                      child: SingleChildScrollView(
                        child: Column(
                          children: [
                            _buildControls(context),
                            _buildProgress(context),
                          ],
                        ),
                      ),
                    ),
                    _buildTabs(context),
                    Expanded(child: _buildBody(context)),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTicker(BuildContext context) {
    const topics = <(String, String)>[
      ('Nodes', '294 Live'),
      ('Coverage', '89 Countries'),
      ('Protocol', 'DoH'),
      ('Privacy', 'Audited'),
      ('Regions', '7 Zones'),
      ('Engine', 'Real-time'),
      ('Catalogue', 'Public resolvers'),
    ];
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      height: 26,
      color: isDark ? const Color(0xFF0E3B2E) : const Color(0xFF6ED5A6),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const NeverScrollableScrollPhysics(),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final t in topics)
            SizedBox(
              width: 150,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(t.$1.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: appFont(
                            fontSize: 8,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF12312A)
                                .withValues(alpha: 0.55))),
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(t.$2,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: appFont(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF12312A))),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

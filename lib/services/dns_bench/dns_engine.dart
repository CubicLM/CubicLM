part of '../cubic_dns_service.dart';

/// DoH benchmark engine (real queries, no simulation).
class DnsBenchmark {
  const DnsBenchmark({
    this.domains = const [
      'example.com', 'google.com', 'cloudflare.com', 'github.com',
      'wikipedia.org',
    ],
    this.timeout = const Duration(seconds: 5),
  });

  final List<String> domains;
  final Duration timeout;
}

class DnsBenchEngine {
  DnsBenchEngine._();

  static Future<DnsTestResult> testProvider(
    DnsProvider provider, {
    required http.Client client,
    Duration timeout = const Duration(seconds: 5),
    void Function(DnsTestResult)? onProgress,
  }) async {
    onProgress?.call(DnsTestResult.testing(provider.id));
    if (!provider.hasDoh) {
      final r = DnsTestResult(providerId: provider.id, status: DnsResultStatus.noDoh);
      onProgress?.call(r);
      return r;
    }
    final bench = DnsBenchmark(timeout: timeout);
    final latencies = <double>[];
    for (final domain in bench.domains) {
      final ms = await _queryOnce(client, provider.dohEndpoint, domain, bench.timeout);
      if (ms != null) latencies.add(ms);
    }
    if (latencies.isEmpty) {
      final r = DnsTestResult(providerId: provider.id, status: DnsResultStatus.error);
      onProgress?.call(r);
      return r;
    }
    return _score(provider, latencies, onProgress);
  }

  static Future<Map<String, DnsTestResult>> testAll(
    List<DnsProvider> providers, {
    required http.Client client,
    int concurrency = 8,
    Duration timeout = const Duration(seconds: 5),
    void Function(DnsTestResult result, int completed, int total)? onProgress,
    bool Function()? shouldStop,
  }) async {
    final results = <String, DnsTestResult>{};
    final total = providers.length;
    if (total == 0) return results;
    var completed = 0;
    final laneCount = math.max(1, math.min(concurrency, total));
    final queue = [...providers];
    Future<void> lane() async {
      while (queue.isNotEmpty) {
        if (shouldStop?.call() == true) return;
        final provider = queue.removeAt(0);
        DnsTestResult result;
        try {
          result = await testProvider(provider, client: client, timeout: timeout);
        } catch (_) {
          result = DnsTestResult.failed(provider.id);
        }
        results[provider.id] = result;
        completed++;
        onProgress?.call(result, completed, total);
      }
    }

    await Future.wait([for (var i = 0; i < laneCount; i++) lane()]);
    return results;
  }

  /// Single DoH JSON query; returns latency ms or null on failure.
  static Future<double?> _queryOnce(
    http.Client client,
    String endpoint,
    String domain,
    Duration timeout,
  ) async {
    final separator = endpoint.contains('?') ? '&' : '?';
    final url = '$endpoint${separator}name=${Uri.encodeComponent(domain)}&type=A';
    final sw = Stopwatch()..start();
    try {
      final res = await client.get(
        Uri.parse(url),
        headers: const {'Accept': 'application/dns-json'},
      ).timeout(timeout);
      sw.stop();
      if (res.statusCode < 200 || res.statusCode >= 300) return null;
      // Consume/parse JSON (validates the response shape like the reference).
      jsonDecode(res.body);
      return sw.elapsedMicroseconds / 1000.0;
    } catch (_) {
      return null;
    }
  }

  static DnsTestResult _score(
    DnsProvider provider,
    List<double> latencies,
    void Function(DnsTestResult)? onProgress,
  ) {
    final sorted = [...latencies]..sort();
    final minLatency = sorted.first;
    final maxLatency = sorted.last;
    final avgLatency =
        latencies.fold<double>(0, (a, b) => a + b) / latencies.length;
    final successRate = latencies.length / const DnsBenchmark().domains.length * 100;
    final reliability = successRate;
    final latencyScore = math.max(0.0, 100 - avgLatency / 5);
    final score = (latencyScore * 0.6 +
            reliability * 0.3 +
            (provider.securityScore / 100) * 10)
        .round()
        .clamp(0, 100);
    final result = DnsTestResult(
      providerId: provider.id,
      minLatency: _round2(minLatency),
      avgLatency: _round2(avgLatency),
      maxLatency: _round2(maxLatency),
      successRate: _round2(successRate),
      reliability: _round2(reliability),
      score: score,
      status: DnsResultStatus.complete,
      samples: latencies.map((e) => _round2(e)).toList(),
    );
    onProgress?.call(result);
    return result;
  }

  // ── Leaderboard / recommendation / export helpers ─────────────────────

  static List<({DnsProvider provider, DnsTestResult result})> leaderboard(
    List<DnsProvider> providers,
    Map<String, DnsTestResult> results, {
    String sortKey = 'avgLatency',
    bool ascending = true,
  }) {
    double valueOf(DnsProvider p, DnsTestResult r) => switch (sortKey) {
          'reliability' => r.reliability,
          'score' => r.score.toDouble(),
          'securityScore' => p.securityScore.toDouble(),
          _ => r.avgLatency,
        };
    final rows = <({DnsProvider provider, DnsTestResult result})>[];
    for (final p in providers) {
      final r = results[p.id];
      if (r != null && r.status == DnsResultStatus.complete) {
        rows.add((provider: p, result: r));
      }
    }
    rows.sort((a, b) {
      if (sortKey == 'name') {
        final c = a.provider.name.compareTo(b.provider.name);
        return ascending ? c : -c;
      }
      final va = valueOf(a.provider, a.result);
      final vb = valueOf(b.provider, b.result);
      final c = va.compareTo(vb);
      return ascending ? c : -c;
    });
    return rows;
  }

  static List<({DnsProvider provider, DnsTestResult result})> topByLatency(
    List<DnsProvider> providers,
    Map<String, DnsTestResult> results, {
    int count = 3,
  }) =>
      leaderboard(providers, results).take(count).toList();

  static double globalAverage(Map<String, DnsTestResult> results) {
    final complete =
        results.values.where((r) => r.status == DnsResultStatus.complete).toList();
    if (complete.isEmpty) return 0;
    return complete.fold<double>(0, (a, r) => a + r.avgLatency) /
        complete.length;
  }

  static String exportCsv(
    List<DnsProvider> providers,
    Map<String, DnsTestResult> results,
  ) {
    final tested = providers
        .where((p) => results[p.id]?.status == DnsResultStatus.complete)
        .toList();
    if (tested.isEmpty) return '';
    final headers = <String>[
      'id', 'name', 'organization', 'country', 'region',
      'ipv4Primary', 'ipv4Secondary', 'ipv6Primary', 'ipv6Secondary',
      'androidPrivateDns', 'dohEndpoint', 'dotHostname', 'website',
      'adBlocking', 'malwareProtection', 'familyFilter', 'privacyLevel',
      'securityScore', 'providerId', 'minLatency', 'avgLatency',
      'maxLatency', 'successRate', 'reliability', 'score', 'status',
    ];
    String cell(dynamic v) {
      final s = v?.toString() ?? '';
      return '"${s.replaceAll('"', '""')}"';
    }

    final lines = <String>[headers.join(',')];
    for (final p in tested) {
      final r = results[p.id]!;
      final row = <dynamic>[
        p.id, p.name, p.organization, p.country, p.region,
        p.ipv4Primary, p.ipv4Secondary, p.ipv6Primary, p.ipv6Secondary,
        p.androidPrivateDns, p.dohEndpoint, p.dotHostname, p.website,
        p.adBlocking, p.malwareProtection, p.familyFilter,
        p.privacyLevel.label.toLowerCase(), p.securityScore,
        r.providerId, r.minLatency, r.avgLatency, r.maxLatency,
        r.successRate, r.reliability, r.score, r.status.name,
      ];
      lines.add(row.map(cell).join(','));
    }
    return lines.join('\n');
  }

  static String exportJson(
    List<DnsProvider> providers,
    Map<String, DnsTestResult> results,
  ) {
    final data = [
      for (final p in providers) ...[
        if (results[p.id]?.status == DnsResultStatus.complete)
          {...p.toJson(), ...results[p.id]!.toJson()},
      ],
    ];
    return const JsonEncoder.withIndent('  ').convert(data);
  }

  static String shareText(
    List<DnsProvider> providers,
    Map<String, DnsTestResult> results,
  ) {
    final top3 = topByLatency(providers, results, count: 3)
        .map((e) =>
            '${e.provider.name}: ${e.result.avgLatency.toStringAsFixed(1)}ms')
        .join('\n');
    final tested = providers
        .where((p) => results[p.id]?.status == DnsResultStatus.complete)
        .length;
    return 'DNS Benchmark Results\n\nTop 3 Fastest:\n$top3\n\nTested $tested servers';
  }

  static String markdownReport(
    List<DnsProvider> providers,
    Map<String, DnsTestResult> results,
  ) {
    final rows = leaderboard(providers, results);
    final buf = StringBuffer('# CubicDNS Benchmark Results\n\n');
    if (rows.isEmpty) {
      buf.writeln('No completed tests yet. Run the benchmark first.');
      return buf.toString();
    }
    buf.writeln(
        'Tested ${rows.length} servers · Global average ${globalAverage(results).toStringAsFixed(1)} ms\n');
    buf.writeln('| Rank | Provider | Avg ms | Min | Max | Reliability | Security | Score |');
    buf.writeln('| ---: | :--- | ---: | ---: | ---: | ---: | ---: | ---: |');
    for (var i = 0; i < rows.length; i++) {
      final e = rows[i];
      buf.writeln(
          '| ${i + 1} | ${e.provider.name} | ${e.result.avgLatency.toStringAsFixed(1)} | ${e.result.minLatency.toStringAsFixed(1)} | ${e.result.maxLatency.toStringAsFixed(1)} | ${e.result.reliability.toStringAsFixed(0)}% | ${e.provider.securityScore} | ${e.result.score} |');
    }
    buf.writeln();
    buf.writeln('Generated by CubicDNS Benchmark (CubicLM). Secrets are never included; tests use public DoH endpoints.');
    return buf.toString().trimRight();
  }
}

/// Leaderboard columns (mirrors the reference sortable headers).
enum DnsSortKey { name, avgLatency, reliability, score, securityScore }

extension DnsSortKeyX on DnsSortKey {
  String get label => switch (this) {
        DnsSortKey.name => 'Resolver',
        DnsSortKey.avgLatency => 'Latency',
        DnsSortKey.reliability => 'Reliability',
        DnsSortKey.score => 'Score',
        DnsSortKey.securityScore => 'Safety',
      };
}

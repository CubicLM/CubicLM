import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;

part 'dns_bench/dns_models.dart';
part 'dns_bench/dns_providers_data.dart';
part 'dns_bench/dns_engine.dart';
part 'dns_bench/dns_profile.dart';

/// CubicDNS Benchmark — native port of the NETPULSE global DNS benchmark
/// behaviour: real DNS-over-HTTPS latency testing across a bundled
/// provider catalogue (302 providers / 89 countries / 7 regions), speed
/// categories, qualified scoring, leaderboard, charts data, filters,
/// detail views, exports, network profile (public IP/geo, IPv6, VPN
/// heuristics, resolver guess + diagnostics) and a world-map projection.
///
/// All logic is reimplemented in Dart from the reference behaviour; the
/// provider dataset is generated into typed Dart from NETPULSE's public
/// provider facts (IPs, endpoints, scores are public DNS metadata).
class CubicDnsService {
  CubicDnsService._();

  /// The bundled provider catalogue.
  static List<DnsProvider> get providers => dnsProviders;

  /// Test the DoH endpoint of one provider over the standard domains.
  static Future<DnsTestResult> testProvider(
    DnsProvider provider, {
    http.Client? client,
    Duration timeout = const Duration(seconds: 5),
    void Function(DnsTestResult)? onProgress,
  }) =>
      DnsBenchEngine.testProvider(
        provider,
        client: client ?? http.Client(),
        timeout: timeout,
        onProgress: onProgress,
      );

  /// Test a batch (concurrency capped). [onProgress] fires per completion.
  static Future<Map<String, DnsTestResult>> testAll(
    List<DnsProvider> providers, {
    http.Client? client,
    int concurrency = 8,
    Duration timeout = const Duration(seconds: 5),
    void Function(DnsTestResult result, int completed, int total)? onProgress,
    bool Function()? shouldStop,
  }) {
    final c = client ?? http.Client();
    return DnsBenchEngine.testAll(
      providers,
      client: c,
      concurrency: concurrency,
      timeout: timeout,
      onProgress: onProgress,
      shouldStop: shouldStop,
    ).whenComplete(() {
      if (client == null) c.close();
    });
  }

  /// Fetch the user's network profile (public IP/geo, IPv6, VPN heuristics,
  /// resolver guess + diagnostics). DNS tests reuse the engine.
  static Future<DnsNetworkProfile> fetchProfile({
    http.Client? client,
    Duration timeout = const Duration(seconds: 6),
  }) {
    final c = client ?? http.Client();
    return DnsProfileService.fetch(
      client: c,
      timeout: timeout,
    ).whenComplete(() {
      if (client == null) c.close();
    });
  }

  /// Extra latency probe targets used by the network profile (4 majors).
  static List<DnsLatencySample> get profileTargets => [
        for (final t in DnsProfileService.targets)
          DnsLatencySample(provider: t.provider, ip: t.ip),
      ];
}

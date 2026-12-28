part of '../cubic_dns_service.dart';

enum DnsPrivacy { high, medium, low }

extension DnsPrivacyX on DnsPrivacy {
  String get label => switch (this) {
        DnsPrivacy.high => 'High',
        DnsPrivacy.medium => 'Medium',
        DnsPrivacy.low => 'Low',
      };
}

/// One DNS provider (node) in the catalogue.
class DnsProvider {
  final String id;
  final String name;
  final String organization;
  final String country;
  final String region;
  final double lat;
  final double lng;
  final String ipv4Primary;
  final String ipv4Secondary;
  final String ipv6Primary;
  final String ipv6Secondary;
  final String androidPrivateDns;
  final String dohEndpoint;
  final String dotHostname;
  final String website;
  final bool adBlocking;
  final bool malwareProtection;
  final bool familyFilter;
  final DnsPrivacy privacyLevel;
  final int securityScore;
  final bool isCustom;

  const DnsProvider({
    required this.id,
    required this.name,
    this.organization = '',
    this.country = '',
    this.region = '',
    this.lat = 0,
    this.lng = 0,
    this.ipv4Primary = '',
    this.ipv4Secondary = '',
    this.ipv6Primary = '',
    this.ipv6Secondary = '',
    this.androidPrivateDns = '',
    this.dohEndpoint = '',
    this.dotHostname = '',
    this.website = '',
    this.adBlocking = false,
    this.malwareProtection = false,
    this.familyFilter = false,
    this.privacyLevel = DnsPrivacy.medium,
    this.securityScore = 80,
    this.isCustom = false,
  });

  bool get hasDoh => dohEndpoint.trim().isNotEmpty;
  bool get hasDot => dotHostname.trim().isNotEmpty;
  bool get hasIpv6 => ipv6Primary.trim().isNotEmpty;

  DnsProvider copyWith({
    String? id,
    String? name,
    String? organization,
    String? country,
    String? region,
    double? lat,
    double? lng,
    String? ipv4Primary,
    String? ipv4Secondary,
    String? ipv6Primary,
    String? ipv6Secondary,
    String? androidPrivateDns,
    String? dohEndpoint,
    String? dotHostname,
    String? website,
    bool? adBlocking,
    bool? malwareProtection,
    bool? familyFilter,
    DnsPrivacy? privacyLevel,
    int? securityScore,
    bool? isCustom,
  }) =>
      DnsProvider(
        id: id ?? this.id,
        name: name ?? this.name,
        organization: organization ?? this.organization,
        country: country ?? this.country,
        region: region ?? this.region,
        lat: lat ?? this.lat,
        lng: lng ?? this.lng,
        ipv4Primary: ipv4Primary ?? this.ipv4Primary,
        ipv4Secondary: ipv4Secondary ?? this.ipv4Secondary,
        ipv6Primary: ipv6Primary ?? this.ipv6Primary,
        ipv6Secondary: ipv6Secondary ?? this.ipv6Secondary,
        androidPrivateDns: androidPrivateDns ?? this.androidPrivateDns,
        dohEndpoint: dohEndpoint ?? this.dohEndpoint,
        dotHostname: dotHostname ?? this.dotHostname,
        website: website ?? this.website,
        adBlocking: adBlocking ?? this.adBlocking,
        malwareProtection: malwareProtection ?? this.malwareProtection,
        familyFilter: familyFilter ?? this.familyFilter,
        privacyLevel: privacyLevel ?? this.privacyLevel,
        securityScore: securityScore ?? this.securityScore,
        isCustom: isCustom ?? this.isCustom,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'organization': organization,
        'country': country,
        'region': region,
        'lat': lat,
        'lng': lng,
        'ipv4Primary': ipv4Primary,
        'ipv4Secondary': ipv4Secondary,
        'ipv6Primary': ipv6Primary,
        'ipv6Secondary': ipv6Secondary,
        'androidPrivateDns': androidPrivateDns,
        'dohEndpoint': dohEndpoint,
        'dotHostname': dotHostname,
        'website': website,
        'adBlocking': adBlocking,
        'malwareProtection': malwareProtection,
        'familyFilter': familyFilter,
        'privacyLevel': privacyLevel.label.toLowerCase(),
        'securityScore': securityScore,
        'isCustom': isCustom,
      };
}

enum DnsResultStatus { pending, testing, complete, error, noDoh }

/// Benchmark outcome for one provider per [DnsBenchEngine] rules.
class DnsTestResult {
  final String providerId;
  final double minLatency;
  final double avgLatency;
  final double maxLatency;
  final double successRate;
  final double reliability;
  final int score;
  final DnsResultStatus status;

  /// Latency samples that succeeded (for variance charts).
  final List<double> samples;

  const DnsTestResult({
    required this.providerId,
    this.minLatency = 0,
    this.avgLatency = 0,
    this.maxLatency = 0,
    this.successRate = 0,
    this.reliability = 0,
    this.score = 0,
    this.status = DnsResultStatus.pending,
    this.samples = const [],
  });

  bool get isComplete => status == DnsResultStatus.complete;
  bool get isError => status == DnsResultStatus.error;

  factory DnsTestResult.testing(String providerId) =>
      DnsTestResult(providerId: providerId, status: DnsResultStatus.testing);

  factory DnsTestResult.failed(String providerId) =>
      DnsTestResult(providerId: providerId, status: DnsResultStatus.error);

  DnsTestResult copyWith({
    double? minLatency,
    double? avgLatency,
    double? maxLatency,
    double? successRate,
    double? reliability,
    int? score,
    DnsResultStatus? status,
    List<double>? samples,
  }) =>
      DnsTestResult(
        providerId: providerId,
        minLatency: minLatency ?? this.minLatency,
        avgLatency: avgLatency ?? this.avgLatency,
        maxLatency: maxLatency ?? this.maxLatency,
        successRate: successRate ?? this.successRate,
        reliability: reliability ?? this.reliability,
        score: score ?? this.score,
        status: status ?? this.status,
        samples: samples ?? this.samples,
      );

  Map<String, dynamic> toJson() => {
        'providerId': providerId,
        'minLatency': _round2(minLatency),
        'avgLatency': _round2(avgLatency),
        'maxLatency': _round2(maxLatency),
        'successRate': _round2(successRate),
        'reliability': _round2(reliability),
        'score': score,
        'status': status.name,
        'samples': samples.map(_round2).toList(),
      };
}

enum DnsSpeedCategory { fast, medium, slow, unknown }

extension DnsbenchX on DnsSpeedCategory {
  String get label => switch (this) {
        DnsSpeedCategory.fast => 'fast',
        DnsSpeedCategory.medium => 'medium',
        DnsSpeedCategory.slow => 'slow',
        DnsSpeedCategory.unknown => 'unknown',
      };
}

DnsSpeedCategory dnsSpeedCategory(double avgLatencyMs) {
  if (avgLatencyMs <= 0) return DnsSpeedCategory.unknown;
  if (avgLatencyMs < 100) return DnsSpeedCategory.fast;
  if (avgLatencyMs < 300) return DnsSpeedCategory.medium;
  return DnsSpeedCategory.slow;
}

/// Live filter state (mirrors the reference capability matrix).
class DnsFilterState {
  final bool adBlocking;
  final bool malwareProtection;
  final bool familyFilter;
  final bool privacyHigh;
  final bool ipv6;
  final bool doh;
  final bool dot;
  final String region;
  final String search;

  const DnsFilterState({
    this.adBlocking = false,
    this.malwareProtection = false,
    this.familyFilter = false,
    this.privacyHigh = false,
    this.ipv6 = false,
    this.doh = false,
    this.dot = false,
    this.region = '',
    this.search = '',
  });

  int get activeCount => [
        adBlocking,
        malwareProtection,
        familyFilter,
        privacyHigh,
        ipv6,
        doh,
        dot,
      ].where((v) => v).length;

  DnsFilterState copyWith({
    bool? adBlocking,
    bool? malwareProtection,
    bool? familyFilter,
    bool? privacyHigh,
    bool? ipv6,
    bool? doh,
    bool? dot,
    String? region,
    String? search,
  }) =>
      DnsFilterState(
        adBlocking: adBlocking ?? this.adBlocking,
        malwareProtection: malwareProtection ?? this.malwareProtection,
        familyFilter: familyFilter ?? this.familyFilter,
        privacyHigh: privacyHigh ?? this.privacyHigh,
        ipv6: ipv6 ?? this.ipv6,
        doh: doh ?? this.doh,
        dot: dot ?? this.dot,
        region: region ?? this.region,
        search: search ?? this.search,
      );

  bool matches(DnsProvider p) {
    if (adBlocking && !p.adBlocking) return false;
    if (malwareProtection && !p.malwareProtection) return false;
    if (familyFilter && !p.familyFilter) return false;
    if (privacyHigh && p.privacyLevel != DnsPrivacy.high) return false;
    if (ipv6 && !p.hasIpv6) return false;
    if (doh && !p.hasDoh) return false;
    if (dot && !p.hasDot) return false;
    if (region.isNotEmpty && p.region != region) return false;
    final q = search.trim().toLowerCase();
    if (q.isNotEmpty) {
      final haystack =
          '${p.name} ${p.organization} ${p.ipv4Primary} ${p.ipv4Secondary} ${p.country} ${p.region}'
              .toLowerCase();
      if (!haystack.contains(q)) return false;
    }
    return true;
  }
}

double _round2(double v) => (v * 100).round() / 100;

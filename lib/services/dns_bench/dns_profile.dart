part of '../cubic_dns_service.dart';

/// Partial public-IP/geo profile (fields stay empty when a source fails).
class DnsNetworkInfo {
  final String ip;
  final String ipVersion;
  final String country;
  final String countryCode;
  final String city;
  final String region;
  final String isp;
  final String asn;
  final String timezone;
  final double lat;
  final double lng;
  final String org;
  final String postalCode;
  final String continent;
  final String currency;
  final String callingCode;
  final String languages;
  final String hostname;
  final String utcOffset;
  final String ipv6;
  final String ipv6Type; // public | link-local | none

  const DnsNetworkInfo({
    this.ip = '',
    this.ipVersion = '',
    this.country = '',
    this.countryCode = '',
    this.city = '',
    this.region = '',
    this.isp = '',
    this.asn = '',
    this.timezone = '',
    this.lat = 0,
    this.lng = 0,
    this.org = '',
    this.postalCode = '',
    this.continent = '',
    this.currency = '',
    this.callingCode = '',
    this.languages = '',
    this.hostname = '',
    this.utcOffset = '',
    this.ipv6 = '',
    this.ipv6Type = 'none',
  });

  const DnsNetworkInfo.unavailable()
      : this(ip: 'Unavailable', ipv6Type: 'none');

  String get locationLine => [
        city,
        region,
        country,
      ].where((e) => e.trim().isNotEmpty).join(', ');
}

class DnsVpnDetection {
  final bool isVpn;
  final bool isProxy;
  final bool isTor;
  final bool isDatacenter;
  final String status;

  const DnsVpnDetection({
    this.isVpn = false,
    this.isProxy = false,
    this.isTor = false,
    this.isDatacenter = false,
    this.status = 'Unknown',
  });
}

class DnsResolverGuess {
  final String name;
  final String ip;
  final double confidence;
  final String method;

  const DnsResolverGuess({
    this.name = '',
    this.ip = '',
    this.confidence = 0,
    this.method = '',
  });
}

class DnsLatencySample {
  final String provider;
  final String ip;
  final double latency; // -1 on failure
  final String status; // success | error | pending

  const DnsLatencySample({
    required this.provider,
    required this.ip,
    this.latency = 0,
    this.status = 'pending',
  });

  DnsLatencySample copyWith({double? latency, String? status}) =>
      DnsLatencySample(
        provider: provider,
        ip: ip,
        latency: latency ?? this.latency,
        status: status ?? this.status,
      );
}

class DnsDiagnostics {
  final double dnsLatency;
  final String stability; // Excellent | Good | Fair | Poor
  final int packetSuccess;

  const DnsDiagnostics({
    this.dnsLatency = 0,
    this.stability = 'Poor',
    this.packetSuccess = 0,
  });
}

class DnsNetworkProfile {
  final DnsNetworkInfo network;
  final List<DnsLatencySample> dnsLatencies;
  final DnsResolverGuess? resolverGuess;
  final String dnsType; // ISP DNS | Public DNS | Custom DNS | Unknown
  final DnsVpnDetection? vpn;
  final DnsDiagnostics? diagnostics;
  final DateTime? lastChecked;

  const DnsNetworkProfile({
    required this.network,
    this.dnsLatencies = const [],
    this.resolverGuess,
    this.dnsType = 'Unknown',
    this.vpn,
    this.diagnostics,
    this.lastChecked,
  });
}

class DnsLatencyTarget {
  final String provider;
  final String ip;
  final String endpoint;
  const DnsLatencyTarget(this.provider, this.ip, this.endpoint);
}

/// Network profile service (native equivalent of the reference hook).
class DnsProfileService {
  DnsProfileService._();

  static const List<DnsLatencyTarget> targets = [
    DnsLatencyTarget('Cloudflare', '1.1.1.1',
        'https://cloudflare-dns.com/dns-query?name=example.com&type=A'),
    DnsLatencyTarget('Google', '8.8.8.8',
        'https://dns.google/resolve?name=example.com&type=A'),
    DnsLatencyTarget('Quad9', '9.9.9.9',
        'https://dns.quad9.net:5053/dns-query?name=example.com&type=A'),
    DnsLatencyTarget('AdGuard', '94.140.14.14',
        'https://dns.adguard-dns.com/dns-query?name=example.com&type=A'),
  ];

  static const Map<String, String> knownDns = {
    '1.1.1.1': 'Cloudflare', '1.0.0.1': 'Cloudflare',
    '8.8.8.8': 'Google', '8.8.4.4': 'Google',
    '9.9.9.9': 'Quad9', '149.112.112.112': 'Quad9',
    '94.140.14.14': 'AdGuard', '94.140.15.15': 'AdGuard',
    '208.67.222.222': 'OpenDNS', '208.67.220.220': 'OpenDNS',
    '76.76.2.0': 'Control D', '76.76.10.0': 'Control D',
    '185.228.168.9': 'CleanBrowsing', '185.228.169.9': 'CleanBrowsing',
  };

  static const List<String> publicProviders = [
    'Cloudflare', 'Google', 'Quad9', 'AdGuard', 'OpenDNS', 'Control D',
    'CleanBrowsing',
  ];

  /// Runs IPv6 probes + geo lookup in parallel, then the 4 latency targets
  /// sequentially (like the reference profile refresh).
  static Future<DnsNetworkProfile> fetch({
    required http.Client client,
    Duration timeout = const Duration(seconds: 6),
  }) async {
    final ipv6Future = fetchIpv6(client, timeout: timeout);
    DnsNetworkInfo? base;
    DnsVpnDetection? vpn;

    // Strategy 1: ipapi.co (most complete).
    try {
      final res = await client
          .get(Uri.parse('https://ipapi.co/json/'))
          .timeout(timeout);
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        if (data['error'] != true) {
          final ip = data['ip']?.toString() ?? '';
          final org = data['org']?.toString() ?? '';
          final ipv6 = await ipv6Future;
          base = DnsNetworkInfo(
            ip: ip,
            ipVersion: ip.contains(':') ? 'IPv6' : 'IPv4',
            country: data['country_name']?.toString() ?? '',
            countryCode: data['country_code']?.toString() ?? '',
            city: data['city']?.toString() ?? '',
            region: data['region']?.toString() ?? '',
            isp: org,
            asn: data['asn']?.toString() ?? '',
            timezone: data['timezone']?.toString() ?? '',
            lat: _toDouble(data['latitude']),
            lng: _toDouble(data['longitude']),
            org: org,
            postalCode: data['postal']?.toString() ?? '',
            continent: data['continent_code']?.toString() ?? '',
            currency: data['currency']?.toString() ?? '',
            callingCode: data['country_calling_code']?.toString() ?? '',
            languages: data['languages']?.toString() ?? '',
            hostname: '',
            utcOffset: data['utc_offset']?.toString() ?? '',
            ipv6: ipv6.address,
            ipv6Type: ipv6.type,
          );
          vpn = vpnFromOrg(org);
        }
      }
    } catch (_) {}

    // Fallback: ipify + ipinfo.io.
    if (base == null) {
      try {
        final ipRes = await client
            .get(Uri.parse('https://api.ipify.org?format=json'))
            .timeout(timeout);
        if (ipRes.statusCode >= 200 && ipRes.statusCode < 300) {
          final ipData = jsonDecode(ipRes.body) as Map<String, dynamic>;
          final ip = ipData['ip']?.toString() ?? '';
          var lat = 0.0, lng = 0.0;
          var info = <String, dynamic>{};
          try {
            final infoRes = await client
                .get(Uri.parse('https://ipinfo.io/$ip/json'))
                .timeout(timeout);
            if (infoRes.statusCode >= 200 && infoRes.statusCode < 300) {
              info = jsonDecode(infoRes.body) as Map<String, dynamic>;
              final loc = info['loc']?.toString().split(',') ?? const [];
              if (loc.length == 2) {
                lat = double.tryParse(loc[0]) ?? 0;
                lng = double.tryParse(loc[1]) ?? 0;
              }
            }
          } catch (_) {}
          final ipv6 = await ipv6Future;
          final org = info['org']?.toString() ?? '';
          base = DnsNetworkInfo(
            ip: ip,
            ipVersion: ip.contains(':') ? 'IPv6' : 'IPv4',
            country: info['country']?.toString() ?? '',
            countryCode: info['country']?.toString() ?? '',
            city: info['city']?.toString() ?? '',
            region: info['region']?.toString() ?? '',
            isp: org,
            asn: org.isEmpty ? '' : org.split(' ').first,
            timezone: info['timezone']?.toString() ?? '',
            lat: lat,
            lng: lng,
            org: org,
            hostname: info['hostname']?.toString() ?? '',
            ipv6: ipv6.address,
            ipv6Type: ipv6.type,
          );
          vpn = const DnsVpnDetection(status: 'Residential IP');
        }
      } catch (_) {}
    }

    base ??= const DnsNetworkInfo.unavailable();
    vpn ??= const DnsVpnDetection(status: 'Unknown');

    // DNS latency targets (sequential, like the reference).
    final samples = <DnsLatencySample>[
      for (final t in targets)
        DnsLatencySample(provider: t.provider, ip: t.ip),
    ];
    for (var i = 0; i < targets.length; i++) {
      final target = targets[i];
      final ms = await _latencyOnce(client, target.endpoint, timeout);
      samples[i] = ms == null
          ? samples[i].copyWith(latency: -1, status: 'error')
          : samples[i].copyWith(latency: _round2(ms), status: 'success');
    }

    final successful =
        samples.where((s) => s.status == 'success' && s.latency > 0).toList();
    DnsResolverGuess? guess;
    var dnsType = 'Unknown';
    DnsDiagnostics? diagnostics;
    if (successful.isNotEmpty) {
      final sorted = [...successful]
        ..sort((a, b) => a.latency.compareTo(b.latency));
      final fastest = sorted.first;
      var confidence = 0.5;
      if (sorted.length > 1) {
        final gap = sorted[1].latency - fastest.latency;
        final gapRatio = fastest.latency == 0 ? 0 : gap / fastest.latency;
        if (gapRatio > 0.5) {
          confidence = 0.9;
        } else if (gapRatio > 0.3) {
          confidence = 0.75;
        } else if (gapRatio > 0.15) {
          confidence = 0.65;
        }
      }
      final providerMatch = knownDns[fastest.ip];
      if (providerMatch != null && providerMatch == fastest.provider) {
        confidence = math.min(confidence + 0.1, 0.95);
      }
      guess = DnsResolverGuess(
        name: '${fastest.provider} DNS',
        ip: fastest.ip,
        confidence: confidence,
        method: 'Latency correlation',
      );
      dnsType =
          publicProviders.contains(fastest.provider) ? 'Public DNS' : 'ISP DNS';
      final avgLatency =
          successful.fold<double>(0, (a, s) => a + s.latency) /
              successful.length;
      final successRate = successful.length / targets.length * 100;
      final stability = avgLatency > 150
          ? 'Poor'
          : avgLatency > 80
              ? 'Fair'
              : avgLatency > 40
                  ? 'Good'
                  : 'Excellent';
      diagnostics = DnsDiagnostics(
        dnsLatency: _round2(avgLatency),
        stability: stability,
        packetSuccess: successRate.round(),
      );
    }

    return DnsNetworkProfile(
      network: base,
      dnsLatencies: samples,
      resolverGuess: guess,
      dnsType: dnsType,
      vpn: vpn,
      diagnostics: diagnostics,
      lastChecked: DateTime.now(),
    );
  }

  static double _toDouble(dynamic v) {
    if (v is num) return v.toDouble();
    return double.tryParse(v?.toString() ?? '') ?? 0;
  }

  static Future<double?> _latencyOnce(
    http.Client client,
    String endpoint,
    Duration timeout,
  ) async {
    final sw = Stopwatch()..start();
    try {
      final res = await client.get(
        Uri.parse(endpoint),
        headers: const {'Accept': 'application/dns-json'},
      ).timeout(timeout);
      sw.stop();
      if (res.statusCode < 200 || res.statusCode >= 300) return null;
      jsonDecode(res.body);
      return sw.elapsedMicroseconds / 1000.0;
    } catch (_) {
      return null;
    }
  }

  static DnsVpnDetection vpnFromOrg(String org) {
    final isDatacenter = RegExp(
      r'cloud|hosting|server|data.?cent|amazon|google|microsoft|digital.?ocean|linode|vultr|ovh|hetzner',
      caseSensitive: false,
    ).hasMatch(org);
    final isTor = RegExp(r'tor', caseSensitive: false).hasMatch(org);
    return DnsVpnDetection(
      isVpn: isDatacenter && !isTor,
      isProxy: false,
      isTor: isTor,
      isDatacenter: isDatacenter,
      status: isTor
          ? 'Tor Exit Node'
          : isDatacenter
              ? 'VPN Detected'
              : 'Residential IP',
    );
  }

  /// IPv6 detection via parallel API endpoints + Cloudflare trace.
  /// (WebRTC ICE strategy is browser-only; on a phone the API endpoints
  /// cover the public case and the trace endpoint is the reliable one.)
  static Future<({String address, String type})> fetchIpv6(
    http.Client client, {
    Duration timeout = const Duration(seconds: 6),
  }) async {
    Future<String?> fromJsonIp(String url) async {
      try {
        final res = await client.get(Uri.parse(url)).timeout(timeout);
        if (res.statusCode < 200 || res.statusCode >= 300) return null;
        final decoded = jsonDecode(res.body);
        final ip = decoded is Map ? decoded['ip']?.toString() : null;
        if (ip != null && ip.contains(':')) return ip;
        return null;
      } catch (_) {
        return null;
      }
    }

    Future<String?> fromText(String url) async {
      try {
        final res = await client.get(Uri.parse(url)).timeout(timeout);
        if (res.statusCode < 200 || res.statusCode >= 300) return null;
        final text = res.body.trim();
        return text.contains(':') ? text : null;
      } catch (_) {
        return null;
      }
    }

    Future<String?> fromCfTrace() async {
      try {
        final res = await client
            .get(Uri.parse('https://[2606:4700:4700::1111]/cdn-cgi/trace'))
            .timeout(timeout);
        if (res.statusCode < 200 || res.statusCode >= 300) return null;
        final m = RegExp(r'ip=(.+)').firstMatch(res.body);
        final ip = m?.group(1)?.trim();
        if (ip != null && ip.contains(':')) return ip;
        return null;
      } catch (_) {
        return null;
      }
    }

    final results = await Future.wait<String?>([
      fromJsonIp('https://api64.ipify.org?format=json'),
      fromJsonIp('https://api6.ipify.org?format=json'),
      fromText('https://v6.ident.me/'),
      fromText('https://ifconfig.co/ip'),
      fromCfTrace(),
    ]);
    for (final r in results) {
      if (r != null && r.isNotEmpty) {
        return (address: r, type: 'public');
      }
    }
    return (address: '', type: 'none');
  }
}

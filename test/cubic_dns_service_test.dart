import 'dart:convert';

import 'package:cubiclm/services/cubic_dns_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

DnsProvider _provider({
  String id = 'test',
  String doh = 'https://dns.example.com/dns-query',
  int security = 90,
  String region = 'Europe',
}) =>
    DnsProvider(
      id: id,
      name: 'Test DNS',
      organization: 'Test Org',
      country: 'NL',
      region: region,
      lat: 52.37,
      lng: 4.90,
      ipv4Primary: '9.9.9.9',
      ipv6Primary: '2620:fe::fe',
      androidPrivateDns: 'dns.example.net',
      dohEndpoint: doh,
      dotHostname: 'dns.example.net',
      website: 'https://example.com',
      privacyLevel: DnsPrivacy.high,
      securityScore: security,
    );

void main() {
  group('catalogue', () {
    test('has 294 unique providers (302 rows deduped), 89 countries', () {
      // The reference catalogue lists 302 rows but repeats 8 ids; the
      // native catalogue keeps the first occurrence of each id.
      expect(dnsProviders.length, 294);
      expect(dnsRegions.length, 7);
      expect(dnsCountries.length, 89);
      final ids = dnsProviders.map((p) => p.id).toSet();
      expect(ids.length, 294);
      // Spot-check well-known public resolvers.
      final byId = {for (final p in dnsProviders) p.id: p};
      expect(byId['cf-std']!.ipv4Primary, '1.1.1.1');
      expect(byId['cf-std']!.dohEndpoint, 'https://cloudflare-dns.com/dns-query');
      expect(byId['cf-std']!.androidPrivateDns,
          '1dot1dot1dot1.cloudflare-dns.com');
      expect(byId['google-std']!.ipv4Primary, '8.8.8.8');
      expect(byId['quad9-std']!.ipv4Primary, '9.9.9.9');
      expect(byId['adguard-std']!.adBlocking, isTrue);
      expect(byId['cf-family']!.familyFilter, isTrue);
      expect(byId['cloudflare']?.name ?? byId['cf-std']!.name, 'Cloudflare');
      // Every row has coordinates and a name.
      for (final p in dnsProviders) {
        expect(p.name, isNotEmpty, reason: p.id);
        expect(p.lat, inInclusiveRange(-90, 90), reason: p.id);
        expect(p.lng, inInclusiveRange(-180, 180), reason: p.id);
      }
      // Providers without DoH exist (simulated in the web app; here noDoh).
      expect(dnsProviders.any((p) => !p.hasDoh), isTrue);
      // Only ~80 catalogue rows ship a DoH endpoint; the rest are
      // listed without one (the web app simulated those — we do not).
      expect(dnsProviders.where((p) => p.hasDoh).length, 80);
    });
  });

  group('speed categories', () {
    test('matches reference thresholds', () {
      expect(dnsSpeedCategory(0), DnsSpeedCategory.unknown);
      expect(dnsSpeedCategory(-5), DnsSpeedCategory.unknown);
      expect(dnsSpeedCategory(50), DnsSpeedCategory.fast);
      expect(dnsSpeedCategory(99.9), DnsSpeedCategory.fast);
      expect(dnsSpeedCategory(100), DnsSpeedCategory.medium);
      expect(dnsSpeedCategory(299), DnsSpeedCategory.medium);
      expect(dnsSpeedCategory(300), DnsSpeedCategory.slow);
      expect(dnsSpeedCategory(900), DnsSpeedCategory.slow);
    });
  });

  group('filters', () {
    test('capability, region, ipv6/doh/dot and search filtering', () {
      const all = dnsProviders;
      expect(const DnsFilterState().activeCount, 0);
      const fAd = DnsFilterState(adBlocking: true);
      expect(fAd.activeCount, 1);
      final ad = all.where(fAd.matches).toList();
      expect(ad, isNotEmpty);
      expect(ad.every((p) => p.adBlocking), isTrue);

      const fHigh = DnsFilterState(privacyHigh: true);
      expect(all.where(fHigh.matches).every((p) => p.privacyLevel == DnsPrivacy.high), isTrue);

      const fAddr = DnsFilterState(doh: true, dot: true, ipv6: true);
      expect(fAddr.activeCount, 3);
      expect(
          all.where(fAddr.matches).every((p) => p.hasDoh && p.hasDot && p.hasIpv6),
          isTrue);

      const fRegion = DnsFilterState(region: 'Asia');
      expect(all.where(fRegion.matches).every((p) => p.region == 'Asia'), isTrue);

      const fSearch = DnsFilterState(search: 'cloudflare');
      final hits = all.where(fSearch.matches).toList();
      expect(hits.map((p) => p.id), containsAll(['cf-std', 'cf-malware', 'cf-family']));

      const fIp = DnsFilterState(search: '1.1.1.1');
      expect(all.where(fIp.matches).map((p) => p.id), contains('cf-std'));
    });
  });

  group('engine (mocked DoH)', () {
    test('scores with the reference formula and returns samples', () async {
      var calls = 0;
      final client = MockClient((request) async {
        calls++;
        final q = request.url.queryParameters;
        expect(q['type'], 'A');
        expect(q['name'], isNotNull);
        return http.Response(
          jsonEncode({
            'Status': 0,
            'Answer': [
              {'name': q['name'], 'type': 1, 'data': '93.184.216.34'}
            ],
          }),
          200,
          headers: const {'content-type': 'application/dns-json'},
        );
      });
      final result = await DnsBenchEngine.testProvider(
        _provider(security: 95),
        client: client,
        timeout: const Duration(seconds: 2),
      );
      expect(result.status, DnsResultStatus.complete);
      expect(result.samples.length, 5);
      expect(result.successRate, 100);
      expect(result.reliability, 100);
      expect(result.avgLatency, greaterThanOrEqualTo(result.minLatency));
      expect(result.maxLatency, greaterThanOrEqualTo(result.avgLatency));
      // latencyScore = max(0, 100 - avg/5); score = round(ls*.6 + 100*.3 + 9.5)
      final ls = (100 - result.avgLatency / 5).clamp(0, 100);
      expect(result.score, (ls * 0.6 + 100 * 0.3 + 9.5).round());
      expect(result.score, inInclusiveRange(39, 100));
      expect(calls, 5);
    });

    test('partial failures reduce success rate and reliability', () async {
      var n = 0;
      final client = MockClient((request) async {
        n++;
        if (n <= 2) return http.Response('boom', 500);
        return http.Response(jsonEncode({'Status': 0}), 200);
      });
      final result = await DnsBenchEngine.testProvider(
        _provider(security: 80),
        client: client,
        timeout: const Duration(seconds: 2),
      );
      expect(result.status, DnsResultStatus.complete);
      expect(result.successRate, 60);
      expect(result.reliability, 60);
      expect(result.samples.length, 3);
    });

    test('all failures -> error, missing DoH -> noDoh (no simulation)', () async {
      final failing = MockClient((_) async => http.Response('no', 503));
      final err = await DnsBenchEngine.testProvider(
        _provider(),
        client: failing,
        timeout: const Duration(seconds: 2),
      );
      expect(err.status, DnsResultStatus.error);
      expect(err.avgLatency, 0);
      expect(err.score, 0);

      final noDoh = await DnsBenchEngine.testProvider(
        _provider(doh: ''),
        client: failing,
        timeout: const Duration(seconds: 2),
      );
      expect(noDoh.status, DnsResultStatus.noDoh);
    });

    test('testAll respects totals, concurrency cap and stop flag', () async {
      var inFlight = 0;
      var maxInFlight = 0;
      final client = MockClient((request) async {
        inFlight++;
        if (inFlight > maxInFlight) maxInFlight = inFlight;
        await Future<void>.delayed(const Duration(milliseconds: 30));
        inFlight--;
        return http.Response(jsonEncode({'Status': 0}), 200);
      });
      final providers = [
        for (var i = 0; i < 12; i++) _provider(id: 'p$i'),
      ];
      var progressCalls = 0;
      final results = await DnsBenchEngine.testAll(
        providers,
        client: client,
        concurrency: 3,
        timeout: const Duration(seconds: 5),
        onProgress: (r, completed, total) {
          progressCalls++;
          expect(total, 12);
          expect(completed, progressCalls);
        },
      );
      expect(results.length, 12);
      expect(progressCalls, 12);
      expect(maxInFlight, lessThanOrEqualTo(3));

      // Stop flag aborts remaining work.
      final stopped = await DnsBenchEngine.testAll(
        providers,
        client: MockClient((_) async {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          return http.Response(jsonEncode({'Status': 0}), 200);
        }),
        concurrency: 2,
        timeout: const Duration(seconds: 5),
        shouldStop: () => true,
      );
      expect(stopped.length, lessThan(12));
    });

    test('leaderboard, recommendations, average and exports', () async {
      final pFast = _provider(id: 'fast');
      final pSlow = _provider(id: 'slow', security: 70);
      final pErr = _provider(id: 'err');
      final results = {
        'fast': const DnsTestResult(
          providerId: 'fast',
          minLatency: 10,
          avgLatency: 20,
          maxLatency: 30,
          successRate: 100,
          reliability: 100,
          score: 90,
          status: DnsResultStatus.complete,
        ),
        'slow': const DnsTestResult(
          providerId: 'slow',
          minLatency: 180,
          avgLatency: 250,
          maxLatency: 320,
          successRate: 80,
          reliability: 80,
          score: 40,
          status: DnsResultStatus.complete,
        ),
        'err': DnsTestResult.failed('err'),
      };
      final providers = [pSlow, pFast, pErr];
      final board =
          DnsBenchEngine.leaderboard(providers, results);
      expect(board.map((e) => e.provider.id), ['fast', 'slow']);
      final byScore = DnsBenchEngine.leaderboard(
          providers, results,
          sortKey: 'score', ascending: false);
      expect(byScore.first.provider.id, 'fast');
      final top = DnsBenchEngine.topByLatency(providers, results, count: 1);
      expect(top.single.provider.id, 'fast');
      expect(DnsBenchEngine.globalAverage(results), 135);

      final csv = DnsBenchEngine.exportCsv(providers, results);
      expect(csv.split('\n').first, contains('avgLatency'));
      expect(csv.split('\n').length, 3); // header + 2 rows
      expect(csv, contains('fast'));
      expect(csv, isNot(contains('err')));

      final json = jsonDecode(DnsBenchEngine.exportJson(providers, results));
      expect(json, hasLength(2));
      expect(
        (json as List).firstWhere((e) => e['id'] == 'fast')['avgLatency'],
        20,
      );
      expect(
        (json).map((e) => e['id']),
        containsAll(['fast', 'slow']),
      );

      final share = DnsBenchEngine.shareText(providers, results);
      expect(share, contains('Top 3 Fastest'));
      expect(share, contains('20.0ms'));

      final md = DnsBenchEngine.markdownReport(providers, results);
      expect(md, contains('# CubicDNS Benchmark Results'));
      expect(md, contains('| 1 | Test DNS |'));
    });
  });

  group('network profile (mocked)', () {
    MockClient profileClient({bool failGeo = false}) => MockClient((request) async {
          final url = request.url.toString();
          if (url.contains('ipapi.co')) {
            if (failGeo) return http.Response('error', 500);
            return http.Response(
              jsonEncode({
                'ip': '203.0.113.7',
                'country_name': 'Bangladesh',
                'country_code': 'BD',
                'city': 'Dhaka',
                'region': 'Dhaka',
                'org': 'AS12345 Example ISP',
                'asn': 'AS12345',
                'timezone': 'Asia/Dhaka',
                'latitude': 23.81,
                'longitude': 90.41,
                'postal': '1212',
                'continent_code': 'AS',
                'currency': 'BDT',
              }),
              200,
            );
          }
          if (url.contains('api64.ipify')) {
            return http.Response(jsonEncode({'ip': '2001:db8::1'}), 200);
          }
          if (url.contains('api6.ipify')) {
            return http.Response(jsonEncode({'ip': '2001:db8::2'}), 200);
          }
          if (url.contains('v6.ident.me')) {
            return http.Response('2001:db8::3', 200);
          }
          if (url.contains('ifconfig.co/ip')) {
            return http.Response('2001:db8::4', 200);
          }
          if (url.contains('cdn-cgi/trace')) {
            return http.Response('fl=1\nip=2001:db8::5\n', 200);
          }
          // DNS latency targets.
          return http.Response(jsonEncode({'Status': 0}), 200);
        });

    test('parses geo, ipv6, resolver guess and diagnostics', () async {
      final profile = await DnsProfileService.fetch(
        client: profileClient(),
        timeout: const Duration(seconds: 2),
      );
      expect(profile.network.ip, '203.0.113.7');
      expect(profile.network.countryCode, 'BD');
      expect(profile.network.city, 'Dhaka');
      expect(profile.network.ipv6, startsWith('2001:db8::'));
      expect(profile.network.ipv6Type, 'public');
      expect(profile.dnsLatencies.length, 4);
      expect(profile.dnsLatencies.every((s) => s.status == 'success'), isTrue);
      expect(profile.resolverGuess, isNotNull);
      expect(profile.resolverGuess!.confidence,
          inInclusiveRange(0.5, 0.95));
      expect(profile.dnsType, isIn(['Public DNS', 'ISP DNS']));
      expect(profile.diagnostics, isNotNull);
      expect(profile.diagnostics!.packetSuccess, 100);
      expect(profile.vpn!.status, 'Residential IP');
    });

    test('falls back to ipify/ipinfo when ipapi fails', () async {
      final client = MockClient((request) async {
        final url = request.url.toString();
        if (url.contains('ipapi.co')) return http.Response('err', 500);
        if (url.contains('api.ipify.org')) {
          return http.Response(jsonEncode({'ip': '198.51.100.9'}), 200);
        }
        if (url.contains('ipinfo.io')) {
          return http.Response(
            jsonEncode({
              'ip': '198.51.100.9',
              'city': 'Singapore',
              'region': 'Singapore',
              'country': 'SG',
              'loc': '1.35,103.82',
              'org': 'AS123 Example',
              'timezone': 'Asia/Singapore',
              'hostname': 'host.example',
            }),
            200,
          );
        }
        if (url.contains('api64.ipify')) {
          return http.Response(jsonEncode({'ip': '2001:db8::9'}), 200);
        }
        return http.Response(jsonEncode({'Status': 0}), 200);
      });
      final profile = await DnsProfileService.fetch(
        client: client,
        timeout: const Duration(seconds: 2),
      );
      expect(profile.network.ip, '198.51.100.9');
      expect(profile.network.city, 'Singapore');
      expect(profile.network.lat, closeTo(1.35, 0.01));
      expect(profile.network.hostname, 'host.example');
    });

    test('datacenter org heuristic flags VPN', () {
      expect(DnsProfileService.vpnFromOrg('AS15169 Google LLC').status,
          'VPN Detected');
      expect(DnsProfileService.vpnFromOrg('AS12345 Example ISP').status,
          'Residential IP');
      expect(DnsProfileService.vpnFromOrg('AS9009 Tor Exit').status,
          'Tor Exit Node');
    });

    test('latency guess helpers behave', () {
      expect(CubicDnsService.profileTargets.length, 4);
      expect(CubicDnsService.profileTargets.first.provider, 'Cloudflare');
    });
  });
}

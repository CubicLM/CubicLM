part of '../cubic_dns_benchmark_view.dart';

// ── Network profile body (tab) ───────────────────────────────────────────

class _DnsProfileBody extends StatelessWidget {
  final DnsNetworkProfile profile;
  final bool loading;
  final VoidCallback onRefresh;

  const _DnsProfileBody({
    required this.profile,
    required this.loading,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final n = profile.network;
    final vpn = profile.vpn;
    final diag = profile.diagnostics;
    final guess = profile.resolverGuess;
    final sorted = [...profile.dnsLatencies]
      ..sort((a, b) {
        if (a.status == 'success' && b.status != 'success') return -1;
        if (b.status == 'success' && a.status != 'success') return 1;
        return a.latency.compareTo(b.latency);
      });
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Network identity',
                  style: appFont(fontWeight: FontWeight.w800, fontSize: 14)),
            ),
            if (profile.lastChecked != null)
              Text(
                'Checked ${profile.lastChecked!.toString().substring(11, 19)}',
                style: appFont(fontSize: 10, color: Dt.textPlaceholder),
              ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              onPressed: loading ? null : onRefresh,
              icon: loading
                  ? const SizedBox(
                      width: 13,
                      height: 13,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(LucideIcons.refreshCw, size: 13),
              label: const Text('Refresh'),
              style: OutlinedButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(9)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _sectionCard('Identity', [
          _kv('Public IP', n.ip.isEmpty ? 'Unavailable' : n.ip),
          _kv('IP version', n.ipVersion.isEmpty ? '—' : n.ipVersion),
          _kv('IPv6', n.ipv6.isEmpty ? 'Not detected' : n.ipv6),
          _kv('ISP / Org', n.org.isEmpty ? '—' : n.org),
          _kv('ASN', n.asn.isEmpty ? '—' : n.asn),
          _kv('Hostname', n.hostname.isEmpty ? '—' : n.hostname),
        ]),
        const SizedBox(height: 10),
        _sectionCard('Regional info', [
          _kv('Country', n.country.isEmpty ? '—' : '${n.country} (${n.countryCode})'),
          _kv('City / region', n.locationLine.isEmpty ? '—' : n.locationLine),
          _kv('Timezone', n.timezone.isEmpty ? '—' : n.timezone),
          _kv('Coordinates',
              '${n.lat.toStringAsFixed(2)}, ${n.lng.toStringAsFixed(2)}'),
          _kv('Postal code', n.postalCode.isEmpty ? '—' : n.postalCode),
          _kv('Continent', n.continent.isEmpty ? '—' : n.continent),
        ]),
        const SizedBox(height: 10),
        _sectionCard('Security analysis', [
          _kv('Connection type', vpn?.status ?? 'Unknown'),
          _kv('VPN-like', (vpn?.isVpn ?? false) ? 'Likely' : 'No'),
          _kv('Proxy', (vpn?.isProxy ?? false) ? 'Suspected' : 'No'),
          _kv('Tor exit', (vpn?.isTor ?? false) ? 'Yes' : 'No'),
          _kv('Datacenter IP', (vpn?.isDatacenter ?? false) ? 'Yes' : 'No'),
        ]),
        const SizedBox(height: 10),
        _sectionCard('DNS resolver', [
          _kv('Detected resolver',
              guess == null ? 'Unknown' : guess.name),
          _kv('Resolver IP', guess?.ip.isEmpty ?? true ? '—' : guess!.ip),
          _kv('Confidence',
              guess == null ? '—' : '${(guess.confidence * 100).round()}% (${guess.method})'),
          _kv('Resolver type', profile.dnsType),
        ]),
        const SizedBox(height: 10),
        _sectionCard('DNS latency test', [
          for (final s in sorted)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Expanded(
                    child: Text('${s.provider} · ${s.ip}',
                        style: appFont(fontSize: 12)),
                  ),
                  Text(
                    s.status == 'success'
                        ? '${s.latency.toStringAsFixed(1)} ms'
                        : s.status,
                    style: appFont(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                                                color: s.status == 'success'
                            ? _dnsSpeedColor(s.latency)
                            : Dt.textPlaceholder),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 6),
          _kv('Average DNS latency',
              diag == null ? '—' : '${diag.dnsLatency.toStringAsFixed(1)} ms'),
          _kv('Stability', diag?.stability ?? '—'),
          _kv('Packet success', diag == null ? '—' : '${diag.packetSuccess}%'),
        ]),
        const SizedBox(height: 10),
        _sectionCard('Diagnostics note', [
          Text(
            'Resolver detection correlates the fastest DoH endpoint with your likely resolver and reports confidence — it is a heuristic, not a guaranteed identification. VPN/datacenter flags use org-name matching on the public IP record.',
            style: appFont(
                fontSize: 11.5, color: Dt.textSecondary, height: 1.4),
          ),
        ]),
      ],
    );
  }

  Color _dnsSpeedColor(double ms) {
    return switch (dnsSpeedCategory(ms)) {
      DnsSpeedCategory.fast => const Color(0xFF10B981),
      DnsSpeedCategory.medium => const Color(0xFFF59E0B),
      DnsSpeedCategory.slow => const Color(0xFFF43F5E),
      DnsSpeedCategory.unknown => Dt.textPlaceholder,
    };
  }

  Widget _sectionCard(String title, List<Widget> children) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Dt.hairline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title.toUpperCase(),
                style: appFont(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                    color: Dt.textSecondary)),
            const SizedBox(height: 8),
            for (final c in children) c,
          ],
        ),
      );

  Widget _kv(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 118,
              child: Text(label,
                  style: appFont(fontSize: 11.5, color: Dt.textSecondary)),
            ),
            Expanded(
              child: Text(value,
                  style: appFont(
                      fontSize: 11.5, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      );
}

// ── Network profile sheet (from app bar) ─────────────────────────────────

class DnsProfileSheet extends StatefulWidget {
  final DnsNetworkProfile? profile;
  final bool loading;
  final String? error;
  final VoidCallback onRefresh;
  final ValueChanged<DnsNetworkProfile>? onLoaded;

  const DnsProfileSheet({
    super.key,
    required this.profile,
    required this.loading,
    required this.error,
    required this.onRefresh,
    this.onLoaded,
  });

  @override
  State<DnsProfileSheet> createState() => _DnsProfileSheetState();
}

class _DnsProfileSheetState extends State<DnsProfileSheet> {
  DnsNetworkProfile? _profile;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _profile = widget.profile;
    _error = widget.error;
    _loading = widget.loading;
    if (_profile == null) {
      _load();
    }
  }

  Future<void> _load() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final profile = await CubicDnsService.fetchProfile();
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _loading = false;
      });
      widget.onLoaded?.call(profile);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = _profile;
    final loading = _loading;
    final error = _error;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return DraggableScrollableSheet(
      initialChildSize: 0.85,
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
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 8, 4),
                child: Row(
                  children: [
                    Icon(LucideIcons.user,
                        size: 18, color: Dt.accent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text('Network Profile',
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
                child: loading && profile == null
                    ? const Center(child: CircularProgressIndicator())
                    : error != null && profile == null
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(LucideIcons.alertTriangle,
                                      size: 28, color: Colors.redAccent),
                                  const SizedBox(height: 8),
                                  Text(error,
                                      textAlign: TextAlign.center,
                                      style: appFont(
                                          fontSize: 12,
                                          color: Dt.textSecondary)),
                                  const SizedBox(height: 10),
                                  OutlinedButton(
                                    onPressed: () => _load(),
                                    child: const Text('Retry'),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : profile == null
                            ? const Center(
                                child: Text('No profile data yet.'))
                            : _DnsProfileBody(
                                profile: profile,
                                loading: loading,
                                onRefresh: () => _load(),
                              ),
              ),
            ],
          ),
        );
      },
    );
  }
}

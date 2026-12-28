part of '../cubic_dns_benchmark_view.dart';

// ── Provider details sheet ───────────────────────────────────────────────

class DnsDetailsSheet extends StatelessWidget {
  final DnsProvider provider;
  final DnsTestResult? result;
  final bool isTesting;
  final VoidCallback onTest;

  const DnsDetailsSheet({
    super.key,
    required this.provider,
    required this.result,
    required this.isTesting,
    required this.onTest,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final p = provider;
    final r = result;
    final complete = r?.status == DnsResultStatus.complete;
    final cat =
        complete ? dnsSpeedCategory(r!.avgLatency) : DnsSpeedCategory.unknown;
    final speedColor = switch (cat) {
      DnsSpeedCategory.fast => const Color(0xFF10B981),
      DnsSpeedCategory.medium => const Color(0xFFF59E0B),
      DnsSpeedCategory.slow => const Color(0xFFF43F5E),
      DnsSpeedCategory.unknown => Dt.textPlaceholder,
    };
    return DraggableScrollableSheet(
      initialChildSize: 0.82,
      minChildSize: 0.45,
      maxChildSize: 0.94,
      expand: false,
      builder: (context, controller) {
        return Container(
          decoration: BoxDecoration(
            color: isDark ? Dt.cardDark : Dt.card,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            border: Border.all(color: Dt.hairline),
          ),
          child: ListView(
            controller: controller,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Dt.accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(LucideIcons.server,
                        size: 20, color: Dt.accent),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.name,
                            style: appFont(
                                fontSize: 16, fontWeight: FontWeight.w800)),
                        Text('${p.organization} · ${p.country} · ${p.region}',
                            style: appFont(
                                fontSize: 11, color: Dt.textSecondary)),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(LucideIcons.x, size: 18),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // Core metrics.
              Row(
                children: [
                  _metric(
                    'Latency',
                    complete ? '${r!.avgLatency.round()} ms' : '--',
                    LucideIcons.zap,
                    complete ? speedColor : Dt.textPlaceholder,
                  ),
                  _metric(
                    'Reliability',
                    complete ? '${r!.reliability.toStringAsFixed(0)}%' : '--',
                    LucideIcons.activity,
                    Dt.accent,
                  ),
                  _metric(
                    'Security',
                    '${p.securityScore}',
                    LucideIcons.shieldCheck,
                    const Color(0xFF10B981),
                  ),
                ],
              ),
              if (r != null && complete) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Dt.hairline),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('LATENCY SAMPLES',
                          style: appFont(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.7,
                              color: Dt.textSecondary)),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final s in r.samples)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: speedColor.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text('${s.toStringAsFixed(0)} ms',
                                  style: appFont(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                                                            color: speedColor)),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'min ${r.minLatency.toStringAsFixed(1)} · avg ${r.avgLatency.toStringAsFixed(1)} · max ${r.maxLatency.toStringAsFixed(1)} ms · score ${r.score}',
                        style: appFont(
                            fontSize: 11, color: Dt.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
              if (r?.status == DnsResultStatus.error)
                _notice(
                  'Last test failed',
                  'The DoH endpoint did not answer. It may be down, slow, or blocking automated queries. Try again or pick another provider.',
                  const Color(0xFFF43F5E),
                ),
              if (r?.status == DnsResultStatus.noDoh ||
                  (r == null && !p.hasDoh))
                _notice(
                  'No DoH endpoint',
                  'This provider has no public DNS-over-HTTPS endpoint, so it cannot be benchmarked here. Its addresses are still listed below.',
                  const Color(0xFFF59E0B),
                ),
              const SizedBox(height: 12),
              _detailSection('Network infrastructure (IPv4)', [
                _techRow(context, 'Primary', p.ipv4Primary),
                _techRow(context, 'Secondary', p.ipv4Secondary),
              ]),
              const SizedBox(height: 10),
              _detailSection('Next-gen connectivity (IPv6)', [
                _techRow(context, 'Primary', p.ipv6Primary),
                _techRow(context, 'Secondary', p.ipv6Secondary),
              ]),
              const SizedBox(height: 10),
              _detailSection('Technical protocols', [
                _techRow(context, 'DNS-over-HTTPS (DoH)', p.dohEndpoint),
                _techRow(context, 'DNS-over-TLS (DoT)', p.dotHostname),
                _techRow(context, 'Android Private DNS', p.androidPrivateDns),
              ]),
              const SizedBox(height: 10),
              _detailSection('Platform intelligence', [
                _infoRow('Security score', '${p.securityScore} / 100'),
                _infoRow('Privacy profile', p.privacyLevel.label),
                _infoRow('Region', p.region),
                _infoRow('Country', p.country),
                _infoRow(
                    'Coordinates', '${p.lat.toStringAsFixed(2)}, ${p.lng.toStringAsFixed(2)}'),
              ]),
              const SizedBox(height: 10),
              _detailSection('Threat mitigation', [
                _capabilityRow('Ad blocking', p.adBlocking),
                _capabilityRow('Malware protection', p.malwareProtection),
                _capabilityRow('Family filter', p.familyFilter),
                _capabilityRow('DoH supported', p.hasDoh),
                _capabilityRow('DoT supported', p.hasDot),
              ]),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: isTesting ? null : onTest,
                    icon: isTesting
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(LucideIcons.zap, size: 15),
                    label: Text(isTesting ? 'Testing…' : 'Test now'),
                    style: FilledButton.styleFrom(
                        backgroundColor: Dt.accent,
                        foregroundColor: Colors.white),
                  ),
                  if (p.website.isNotEmpty)
                    OutlinedButton.icon(
                      onPressed: () => launchUrl(Uri.parse(p.website),
                          mode: LaunchMode.externalApplication),
                      icon: const Icon(LucideIcons.externalLink, size: 15),
                      label: const Text('Provider site'),
                    ),
                  if (p.androidPrivateDns.isNotEmpty)
                    OutlinedButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(
                            ClipboardData(text: p.androidPrivateDns));
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                  content: Text(
                                      'Android Private DNS hostname copied.')));
                        }
                      },
                      icon: const Icon(LucideIcons.copy, size: 15),
                      label: const Text('Copy Private DNS'),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Tip: on Android, set this hostname in Settings → Network → Private DNS to use encrypted DNS phone-wide.',
                style: appFont(
                    fontSize: 10.5,
                    color: Dt.textPlaceholder,
                    height: 1.35),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _metric(String label, String value, IconData icon, Color color) =>
      Expanded(
        child: Container(
          margin: const EdgeInsets.only(right: 8),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: color.withValues(alpha: 0.3)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 11, color: color),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(label.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: appFont(
                            fontSize: 8.5,
                            fontWeight: FontWeight.w800,
                            color: Dt.textSecondary)),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Text(value,
                  style: appFont(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: color,
                      )),
            ],
          ),
        ),
      );

  Widget _notice(String title, String body, Color color) => Container(
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: appFont(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: color)),
            const SizedBox(height: 3),
            Text(body,
                style: appFont(
                    fontSize: 11.5,
                    color: Dt.textSecondary,
                    height: 1.4)),
          ],
        ),
      );

  Widget _detailSection(String title, List<Widget> children) => Container(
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

  Widget _techRow(BuildContext context, String label, String value) {
    final empty = value.trim().isEmpty;
    return InkWell(
      onTap: empty
          ? null
          : () async {
              await Clipboard.setData(ClipboardData(text: value));
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('$label copied.')));
              }
            },
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            SizedBox(
              width: 130,
              child: Text(label,
                  style: appFont(
                      fontSize: 11.5, color: Dt.textSecondary)),
            ),
            Expanded(
              child: Text(empty ? '—' : value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: appFont(
                      fontSize: 11.5,
                                            color: empty
                          ? Dt.textPlaceholder
                          : Dt.textPrimary)),
            ),
            if (!empty)
              const Icon(LucideIcons.copy,
                  size: 12, color: Dt.textPlaceholder),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            SizedBox(
              width: 130,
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

  Widget _capabilityRow(String label, bool active) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Icon(
              active ? LucideIcons.checkCircle2 : LucideIcons.circle,
              size: 14,
              color: active
                  ? const Color(0xFF10B981)
                  : Dt.textPlaceholder.withValues(alpha: 0.5),
            ),
            const SizedBox(width: 8),
            Text(label,
                style: appFont(
                    fontSize: 11.5,
                    fontWeight:
                        active ? FontWeight.w600 : FontWeight.w400,
                    color: active ? Dt.textPrimary : Dt.textSecondary)),
            const Spacer(),
            Text(active ? 'ACTIVE' : '—',
                style: appFont(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    color: active
                        ? const Color(0xFF10B981)
                        : Dt.textPlaceholder)),
          ],
        ),
      );
}

// ── Export sheet ─────────────────────────────────────────────────────────

class DnsExportSheet extends StatelessWidget {
  final List<DnsProvider> providers;
  final Map<String, DnsTestResult> results;
  const DnsExportSheet({
    super.key,
    required this.providers,
    required this.results,
  });

  Future<void> _save(
      BuildContext context, String content, String fileName, String mime) async {
    final saved = await ExportFile.saveText(
      text: content,
      fileName: fileName,
      mimeType: mime,
    );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(saved == null
              ? 'Could not save $fileName.'
              : 'Saved $fileName')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tested = providers
        .where((p) => results[p.id]?.status == DnsResultStatus.complete)
        .length;
    return Container(
      decoration: BoxDecoration(
        color: isDark ? Dt.cardDark : Dt.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        border: Border.all(color: Dt.hairline),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(LucideIcons.download, size: 18, color: Dt.accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('Export Results',
                        style: appFont(
                            fontWeight: FontWeight.w800, fontSize: 16)),
                  ),
                  IconButton(
                    icon: const Icon(LucideIcons.x, size: 18),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              Text('$tested tested providers in the current view',
                  style: appFont(fontSize: 12, color: Dt.textSecondary)),
              const SizedBox(height: 12),
              if (tested == 0)
                Text('Run the benchmark first — exports need completed tests.',
                    style: appFont(
                        fontSize: 12, color: Dt.textPlaceholder))
              else ...[
                _exportRow(
                  context,
                  LucideIcons.fileJson,
                  'JSON',
                  'Full provider + result records',
                  () => _save(
                    context,
                    DnsBenchEngine.exportJson(providers, results),
                    'dns-benchmark-results.json',
                    'application/json',
                  ),
                ),
                _exportRow(
                  context,
                  LucideIcons.fileSpreadsheet,
                  'CSV',
                  'Spreadsheet-ready table',
                  () => _save(
                    context,
                    DnsBenchEngine.exportCsv(providers, results),
                    'dns-benchmark-results.csv',
                    'text/csv',
                  ),
                ),
                _exportRow(
                  context,
                  LucideIcons.fileText,
                  'Markdown report',
                  'Readable ranking report',
                  () => _save(
                    context,
                    DnsBenchEngine.markdownReport(providers, results),
                    'dns-benchmark-report.md',
                    'text/markdown',
                  ),
                ),
                _exportRow(
                  context,
                  LucideIcons.fileDown,
                  'PDF report',
                  'Print/share friendly summary',
                  () async {
                    final bytes = await _buildPdf();
                    if (!context.mounted) return;
                    final saved = await ExportFile.saveBytes(
                      bytes: bytes,
                      fileName: 'dns-benchmark-report.pdf',
                      mimeType: 'application/pdf',
                    );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                          content: Text(saved == null
                              ? 'Could not save PDF.'
                              : 'Saved dns-benchmark-report.pdf')));
                    }
                  },
                ),
                _exportRow(
                  context,
                  LucideIcons.share2,
                  'Share top 3',
                  'Copy the fastest three to clipboard',
                  () async {
                    await Clipboard.setData(ClipboardData(
                        text: DnsBenchEngine.shareText(providers, results)));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                          content: Text('Results copied to clipboard.')));
                    }
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _exportRow(BuildContext context, IconData icon, String title,
          String sub, VoidCallback onTap) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Dt.hairline),
            ),
            child: Row(
              children: [
                Icon(icon, size: 18, color: Dt.accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: appFont(
                              fontSize: 13, fontWeight: FontWeight.w700)),
                      Text(sub,
                          style: appFont(
                              fontSize: 11, color: Dt.textSecondary)),
                    ],
                  ),
                ),
                const Icon(LucideIcons.chevronRight,
                    size: 16, color: Dt.textPlaceholder),
              ],
            ),
          ),
        ),
      );

  Future<Uint8List> _buildPdf() async {
    final doc = pw.Document();
    final md = DnsBenchEngine.markdownReport(providers, results);
    final lines = md.split('\n');
    doc.addPage(
      pw.MultiPage(
        pageFormat: pdf.PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (context) {
          final widgets = <pw.Widget>[];
          for (final raw in lines) {
            final line = raw.trimRight();
            if (line.isEmpty) {
              widgets.add(pw.SizedBox(height: 4));
              continue;
            }
            if (line.startsWith('# ')) {
              widgets.add(pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 8),
                child: pw.Text(line.substring(2),
                    style: pw.TextStyle(
                        fontSize: 17, fontWeight: pw.FontWeight.bold)),
              ));
            } else if (line.startsWith('|')) {
              widgets.add(pw.Text(line,
                  style: const pw.TextStyle(fontSize: 8)));
            } else {
              widgets.add(pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 1.5),
                child: pw.Text(line,
                    style: const pw.TextStyle(fontSize: 10)),
              ));
            }
          }
          if (widgets.isEmpty) {
            widgets.add(pw.Text('No results yet.'));
          }
          return widgets;
        },
      ),
    );
    return doc.save();
  }
}

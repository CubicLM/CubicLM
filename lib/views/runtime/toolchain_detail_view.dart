/// Toolchain detail page — opened by tapping a stack card in
/// Runtime & Toolchains. Shows what the runtime is for, its
/// history and creators, license, official website, bundled
/// files, and the same install/remove actions as the list card.
library;

import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/runtime/runtime_installer.dart';
import '../../core/colors.dart';
import '../../services/runtime/toolchain_catalog.dart';
import '../../theme/design_tokens.dart';
import '../../utils/app_snackbar.dart';

class ToolchainDetailView extends StatefulWidget {
  final ToolchainStack stack;

  const ToolchainDetailView({super.key, required this.stack});

  @override
  State<ToolchainDetailView> createState() => _ToolchainDetailViewState();
}

class _ToolchainDetailViewState extends State<ToolchainDetailView> {
  RuntimeInstaller get _installer {
    if (!Get.isRegistered<RuntimeInstaller>()) {
      Get.put(RuntimeInstaller());
    }
    return Get.find<RuntimeInstaller>();
  }

  bool get _supported => !kIsWeb && Platform.isAndroid;

  ToolchainDetail get _detail =>
      ToolchainCatalog.detailOf(widget.stack.id);

  Future<void> _install() async {
    final err = await _installer.install(widget.stack.id);
    if (!mounted) return;
    final st = _installer.statuses[widget.stack.id];
    if (st?.state == ToolchainState.queued) {
      AppSnackbar.showTop(
          'Queued', '${widget.stack.title} will install after the current download.');
      setState(() {});
    } else if (err != null && err != 'Cancelled.') {
      AppSnackbar.showTop('Install failed', err);
    } else if (err == null) {
      AppSnackbar.showTop('Installed', '${widget.stack.title} is ready.');
      setState(() {});
    }
  }

  Future<void> _repairAndroid() async {
    final msg = await _installer.repairAndroidTools();
    if (!mounted) return;
    final probe = await _installer.probeAndroidAapt2();
    if (!mounted) return;
    AppSnackbar.showTop(
      'Android tools repair',
      [
        if (msg != null) msg,
        if (probe != null) 'aapt2: $probe',
      ].join('\n'),
      logHistory: false,
    );
  }

  Future<void> _openWebsite(String url) async {
    try {
      final ok = await launchUrl(Uri.parse(url),
          mode: LaunchMode.externalApplication);
      if (!ok) throw Exception('could not open');
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: url));
      if (mounted) {
        AppSnackbar.showTop('Link copied', url, logHistory: false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.stack;
    final d = _detail;
    return Scaffold(
      appBar: AppBar(
        title: Text(s.title,
            style: GoogleFonts.plusJakartaSans(
                fontSize: 17, fontWeight: FontWeight.w800)),
      ),
      body: Obx(() {
        final st = _installer.statuses[s.id] ?? const StackStatus();
        final inFlight = st.state == ToolchainState.downloading ||
            st.state == ToolchainState.verifying ||
            st.state == ToolchainState.extracting;
        final queued = st.state == ToolchainState.queued;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _brandImage(s.id, size: 72),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.title,
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 20, fontWeight: FontWeight.w900)),
                      const SizedBox(height: 4),
                      Text(s.subtitle,
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 13,
                              color: Theme.of(context).hintColor)),
                      const SizedBox(height: 8),
                      _stateChip(st.state),
                    ],
                  ),
                ),
              ],
            ),
            if (inFlight || st.fraction > 0) ...[
              const SizedBox(height: 12),
              LinearProgressIndicator(
                value: st.totalBytes > 0 ? st.fraction : null,
                minHeight: 5,
                borderRadius: BorderRadius.circular(3),
              ),
              if (st.line.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(st.line,
                    style: GoogleFonts.firaCode(
                        fontSize: 11,
                        color: Theme.of(context).hintColor)),
              ],
            ],
            if (st.state == ToolchainState.failed && st.error != null) ...[
              const SizedBox(height: 10),
              Text(st.error!,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5,
                      height: 1.45,
                      color: AppColors.error)),
            ],
            const SizedBox(height: 14),
            Wrap(spacing: 8, runSpacing: 8, children: [
              if (st.state == ToolchainState.ready) ...[
                OutlinedButton.icon(
                  icon: const Icon(Icons.delete_outline_rounded, size: 15),
                  label: const Text('Remove'),
                  onPressed: inFlight
                      ? null
                      : () => _installer.remove(s.id),
                ),
                if (s.id == ToolchainId.android)
                  OutlinedButton.icon(
                    icon: const Icon(LucideIcons.wrench, size: 15),
                    label: const Text('Repair tools'),
                    onPressed: inFlight ? null : _repairAndroid,
                  ),
              ] else if (queued)
                OutlinedButton.icon(
                  icon: const Icon(Icons.close_rounded, size: 15),
                  label: const Text('Dequeue'),
                  onPressed: () => _installer.dequeue(s.id),
                )
              else if (inFlight)
                OutlinedButton.icon(
                  icon: const Icon(Icons.close_rounded, size: 15),
                  label: const Text('Cancel'),
                  onPressed: () => _installer.cancel(),
                )
              else if (s.available && _supported)
                FilledButton.icon(
                  icon: const Icon(Icons.download_rounded, size: 15),
                  label: Text(st.state == ToolchainState.failed
                      ? 'Retry install'
                      : 'Install'),
                  onPressed: _install,
                ),
            ]),
            const SizedBox(height: 20),
            _section('What it is used for', d.description),
            _section('History & credits', d.history),
            _sectionTitle('Details'),
            _infoCard(context),
            const SizedBox(height: 16),
            if (d.websiteUrl.isNotEmpty)
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  icon: const Icon(LucideIcons.externalLink, size: 15),
                  label: Text('Official website — ${d.websiteUrl.replaceFirst('https://', '').replaceFirst('http://', '')}'),
                  onPressed: () => _openWebsite(d.websiteUrl),
                ),
              ),
          ],
        );
      }),
    );
  }

  Widget _section(String title, String body) {
    if (body.trim().isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(title),
          const SizedBox(height: 6),
          Text(body,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 13.5,
                  height: 1.55,
                  color: Theme.of(context).colorScheme.onSurface)),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Text(title,
        style: GoogleFonts.plusJakartaSans(
            fontSize: 15, fontWeight: FontWeight.w800));
  }

  Widget _infoCard(BuildContext context) {
    final d = _detail;
    final s = widget.stack;
    Widget row(String label, String value) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 96,
              child: Text(label,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).hintColor)),
            ),
            Expanded(
              child: Text(value,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: Theme.of(context)
                .hintColor
                .withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (d.creator.isNotEmpty) row('Creator', d.creator),
          if (d.license.isNotEmpty) row('License', d.license),
          if (s.bundles.isNotEmpty)
            row(
              'Bundle${s.bundles.length > 1 ? 's' : ''}',
              s.bundles
                  .map((b) => '${b.fileName} (${b.version})')
                  .join('\n'),
            ),
          if (!_supported && !kIsWeb)
            row('Platform', 'Desktop host toolchains are used instead'),
          if (kIsWeb) row('Platform', 'Web build — cloud only'),
        ],
      ),
    );
  }

  Widget _stateChip(ToolchainState state) {
    final (label, color) = switch (state) {
      ToolchainState.ready => ('Ready', Colors.green),
      ToolchainState.downloading => ('Downloading', Dt.accent),
      ToolchainState.verifying => ('Verifying', Dt.accent),
      ToolchainState.extracting => ('Extracting', Dt.accent),
      ToolchainState.failed => ('Failed', Colors.red),
      ToolchainState.queued => ('Queued', Colors.orange),
      _ => ('Not installed', Colors.grey),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: GoogleFonts.plusJakartaSans(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }

  Widget _brandImage(ToolchainId id, {double size = 40}) {
    final fallback = _monogram(id, size);
    final icon = _detail.iconAsset;
    if (icon == null) return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.28),
      child: Image.asset(
        icon,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => fallback,
      ),
    );
  }

  Widget _monogram(ToolchainId id, double size) {
    final (label, bg, fg) = switch (id) {
      ToolchainId.core => ('UB', const Color(0xFFE95420), Colors.white),
      ToolchainId.node => ('JS', const Color(0xFF339933), Colors.white),
      ToolchainId.python => ('PY', const Color(0xFF3776AB), Colors.white),
      ToolchainId.android =>
        ('A', const Color(0xFF3DDC84), const Color(0xFF14532D)),
      ToolchainId.cpp => ('C++', const Color(0xFF00599C), Colors.white),
      ToolchainId.php => ('php', const Color(0xFF777BB4), Colors.white),
      ToolchainId.go => ('Go', const Color(0xFF00ADD8), Colors.white),
      ToolchainId.rust => ('Rs', const Color(0xFFDEA584), Colors.white),
      ToolchainId.bun => ('Bun', const Color(0xFF1A1A1A), Colors.white),
      ToolchainId.ruby => ('Rb', const Color(0xFFCC342D), Colors.white),
      ToolchainId.sqlite => ('SQ', const Color(0xFF003B57), Colors.white),
      ToolchainId.ffmpeg => ('FF', const Color(0xFF007808), Colors.white),
    };
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(size * 0.28),
      ),
      child: Text(
        label,
        style: GoogleFonts.plusJakartaSans(
          fontSize: label.length > 2 ? size * 0.28 : size * 0.34,
          fontWeight: FontWeight.w800,
          color: fg,
        ),
      ),
    );
  }
}

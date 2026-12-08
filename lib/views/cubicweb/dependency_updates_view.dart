import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:lucide_icons/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../controllers/agent_controller.dart';
import '../../core/colors.dart';
import '../../services/agent_workspace.dart';
import '../../theme/design_tokens.dart';
import '../../utils/app_snackbar.dart';

/// One dependency row on the updater page.
class _DepEntry {
  final String name;
  final bool isNpm;
  final String currentLabel;
  final String? currentVersion;
  final String? latestVersion;
  final String? description;
  final int? sizeBytes;
  final String sourceUrl;
  final String? error;
  const _DepEntry({
    required this.name,
    required this.isNpm,
    required this.currentLabel,
    this.currentVersion,
    this.latestVersion,
    this.description,
    this.sizeBytes,
    required this.sourceUrl,
    this.error,
  });

  bool get outdated =>
      latestVersion != null &&
      currentVersion != null &&
      semverNewer(latestVersion!, currentVersion!);
}

/// x.y.z tuple compare (prerelease suffixes ignored). Public for
/// unit tests.
bool semverNewer(String a, String b) {
  List<int> parse(String v) => v
      .replaceFirst('v', '')
      .split('-')
      .first
      .split('+')
      .first
      .split('.')
      .map((p) => int.tryParse(p) ?? 0)
      .toList();
  final pa = parse(a);
  final pb = parse(b);
  for (var i = 0; i < 3; i++) {
    final x = i < pa.length ? pa[i] : 0;
    final y = i < pb.length ? pb[i] : 0;
    if (x != y) return x > y;
  }
  return false;
}

/// First version-looking token in a dependency spec: `^17.3.0`,
/// `>=3.0`, `==1.2.3` all parse (two-part pip specs included).
/// Public for unit tests.
String? specVersion(String? spec) {
  if (spec == null) return null;
  final m = RegExp(r'(\d+\.\d+(?:\.\d+)?)').firstMatch(spec);
  return m?.group(1);
}

/// Dependency updater: lists project dependencies (npm + pip) with
/// installed vs latest versions from the public registries, package
/// size + description, and per-package / all manual updates.
class DependencyUpdatesView extends StatefulWidget {
  const DependencyUpdatesView({super.key});

  @override
  State<DependencyUpdatesView> createState() => _DependencyUpdatesViewState();
}

class _DependencyUpdatesViewState extends State<DependencyUpdatesView> {
  List<_DepEntry> _entries = [];
  bool _loading = true;
  String? _error;
  bool _onlyUpdates = true;
  final _updating = <String>{};
  String _projectName = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final c = Get.find<AgentController>();
      final p = c.project.value;
      if (p == null) {
        setState(() {
          _loading = false;
          _error = 'No project is open.';
        });
        return;
      }
      _projectName = p.name;
      final ws = Get.find<AgentWorkspaceService>();
      final entries = <_DepEntry>[];

      // npm deps (installed version from lockfile when available).
      final pkgRaw = await ws.readFile(p.id, 'package.json');
      if (pkgRaw != null) {
        final pkg = jsonDecode(pkgRaw) as Map<String, dynamic>;
        final installed = await _installedNpmVersions(ws, p.id);
        final specs = <String, String>{};
        for (final section in ['dependencies', 'devDependencies']) {
          final m = pkg[section];
          if (m is Map) {
            m.forEach((k, v) => specs['$k'] = '$v');
          }
        }
        for (final e in specs.entries) {
          entries.add(await _fetchNpm(e.key, e.value, installed[e.key]));
        }
      }

      // pip deps.
      final reqRaw = await ws.readFile(p.id, 'requirements.txt');
      if (reqRaw != null) {
        for (final line in reqRaw.split('\n')) {
          final parsed = _parseRequirement(line);
          if (parsed == null) continue;
          entries.add(await _fetchPypi(parsed.$1, parsed.$2));
        }
      }

      if (!mounted) return;
      setState(() {
        _entries = entries;
        _loading = false;
        if (entries.isEmpty) {
          _error = 'No dependencies found (no package.json or requirements.txt).';
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not load dependencies: $e';
      });
    }
  }

  Future<Map<String, String>> _installedNpmVersions(
      AgentWorkspaceService ws, String pid) async {
    final out = <String, String>{};
    try {
      final raw = await ws.readFile(pid, 'package-lock.json');
      if (raw == null) return out;
      final lock = jsonDecode(raw) as Map<String, dynamic>;
      final packages = lock['packages'];
      if (packages is Map) {
        packages.forEach((k, v) {
          final key = '$k';
          if (!key.startsWith('node_modules/') || v is! Map) return;
          final name = key.substring('node_modules/'.length);
          // Nested deps (node_modules/a/node_modules/b) keep top name.
          final top = name.split('/node_modules/').first;
          final ver = v['version']?.toString();
          if (ver != null) out[top] = ver;
        });
      }
    } catch (_) {}
    return out;
  }

  (String, String?)? _parseRequirement(String line) {
    final t = line.trim();
    if (t.isEmpty || t.startsWith('#') || t.startsWith('-')) return null;
    final m = RegExp(r'^([A-Za-z0-9_.\-]+)\s*(==|>=|<=|~=|>|<)?\s*(.*)$')
        .firstMatch(t);
    if (m == null) return null;
    final name = m.group(1)!;
    final ver = m.group(3)?.trim();
    return (name, (ver == null || ver.isEmpty) ? null : ver);
  }

  Future<_DepEntry> _fetchNpm(
      String name, String spec, String? installed) async {
    final encoded = name.replaceAll('/', '%2F');
    final sourceUrl = 'https://registry.npmjs.org/$encoded';
    final currentLabel = installed ?? spec;
    try {
      final r = await http
          .get(Uri.parse(sourceUrl))
          .timeout(const Duration(seconds: 20));
      if (r.statusCode != 200) throw 'HTTP ${r.statusCode}';
      final j = jsonDecode(r.body) as Map<String, dynamic>;
      final latest = (j['dist-tags'] as Map?)?['latest']?.toString();
      final desc = j['description']?.toString();
      String? tarball;
      int? size;
      final versions = j['versions'];
      if (latest != null && versions is Map) {
        tarball = (versions[latest] as Map?)?['dist']?['tarball']?.toString();
      }
      if (tarball != null) {
        try {
          final head = await http
              .head(Uri.parse(tarball))
              .timeout(const Duration(seconds: 15));
          size = int.tryParse(head.headers['content-length'] ?? '');
          if (size == null) {
            // Registry CDNs often omit content-length on HEAD; a
            // 1-byte range GET exposes the total via Content-Range.
            final ranged = await http
                .get(Uri.parse(tarball),
                    headers: {'Range': 'bytes=0-0'})
                .timeout(const Duration(seconds: 15));
            final cr = ranged.headers['content-range'] ?? '';
            final total = cr.split('/').last.trim();
            size = int.tryParse(total);
          }
        } catch (_) {}
      }
      return _DepEntry(
        name: name,
        isNpm: true,
        currentLabel: currentLabel,
        currentVersion: installed ?? specVersion(spec),
        latestVersion: latest,
        description: (desc == null || desc.isEmpty) ? null : desc,
        sizeBytes: size,
        sourceUrl: sourceUrl,
      );
    } catch (e) {
      return _DepEntry(
        name: name,
        isNpm: true,
        currentLabel: currentLabel,
        currentVersion: installed ?? specVersion(spec),
        sourceUrl: sourceUrl,
        error: '$e',
      );
    }
  }

  Future<_DepEntry> _fetchPypi(String name, String? spec) async {
    final sourceUrl = 'https://pypi.org/pypi/$name/json';
    try {
      final r = await http
          .get(Uri.parse(sourceUrl))
          .timeout(const Duration(seconds: 20));
      if (r.statusCode != 200) throw 'HTTP ${r.statusCode}';
      final j = jsonDecode(r.body) as Map<String, dynamic>;
      final info = j['info'] as Map<String, dynamic>? ?? {};
      final latest = info['version']?.toString();
      int? size;
      final urls = j['urls'];
      if (urls is List) {
        for (final u in urls.whereType<Map>()) {
          final s = u['size'];
          if (s is int && (size == null || s > size)) size = s;
        }
      }
      return _DepEntry(
        name: name,
        isNpm: false,
        currentLabel: spec ?? 'any',
        currentVersion: specVersion(spec),
        latestVersion: latest,
        description: info['summary']?.toString(),
        sizeBytes: size,
        sourceUrl: 'https://pypi.org/project/$name/',
      );
    } catch (e) {
      return _DepEntry(
        name: name,
        isNpm: false,
        currentLabel: spec ?? 'any',
        currentVersion: specVersion(spec),
        sourceUrl: sourceUrl,
        error: '$e',
      );
    }
  }

  Future<void> _updateOne(_DepEntry e) async {
    if (_updating.contains(e.name)) return;
    setState(() => _updating.add(e.name));
    try {
      final c = Get.find<AgentController>();
      final code = e.isNpm
          ? await c.updateDependency(e.name)
          : await c.updateDependency(e.name, isPip: true);
      if (!mounted) return;
      if (code == 0) {
        AppSnackbar.showTop('Updated', '${e.name} is now latest.',
            logHistory: false);
        unawaited(_load());
      } else {
        AppSnackbar.showTop('Update failed',
            '${e.name} (exit $code) — see Console → Terminal.');
      }
    } finally {
      if (mounted) setState(() => _updating.remove(e.name));
    }
  }

  Future<void> _updateAll() async {
    final c = Get.find<AgentController>();
    final targets = _entries.where((e) => e.outdated).toList();
    if (targets.isEmpty) return;
    setState(() => _updating.addAll(targets.map((e) => e.name)));
    try {
      for (final e in targets) {
        await c.updateDependency(e.name, isPip: !e.isNpm);
      }
    } finally {
      if (mounted) {
        setState(() => _updating.clear());
        unawaited(_load());
      }
    }
  }

  String _sizeLabel(int? bytes) {
    if (bytes == null) return 'size n/a';
    if (bytes >= 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    if (bytes >= 1024) return '${(bytes / 1024).round()} KB';
    return '$bytes B';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final outdated = _entries.where((e) => e.outdated).toList();
    final shown = _onlyUpdates ? outdated : _entries;
    return Scaffold(
      appBar: AppBar(
        title: Text('Dependency updates',
            style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800)),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(LucideIcons.refreshCw, size: 18),
            onPressed: _loading ? null : _load,
          ),
        ],
      ),
      body: Column(
        children: [
          if (_projectName.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Row(children: [
                Expanded(
                  child: Text('$_projectName · ${_entries.length} dependencies',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: Theme.of(context).hintColor)),
                ),
                if (outdated.isNotEmpty)
                  FilledButton.icon(
                    onPressed: _updating.isEmpty ? _updateAll : null,
                    icon: const Icon(LucideIcons.arrowUpCircle, size: 15),
                    label: Text('Update all (${outdated.length})'),
                  ),
              ]),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            child: Row(children: [
              ChoiceChip(
                label: Text('Updates (${outdated.length})'),
                selected: _onlyUpdates,
                onSelected: (v) => setState(() => _onlyUpdates = v),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('All dependencies'),
                selected: !_onlyUpdates,
                onSelected: (v) => setState(() => _onlyUpdates = !v),
              ),
            ]),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null && _entries.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(mainAxisSize: MainAxisSize.min, children: [
                            Icon(LucideIcons.packageOpen,
                                size: 40,
                                color: Theme.of(context).hintColor),
                            const SizedBox(height: 12),
                            Text(_error!,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    color: Theme.of(context).hintColor)),
                            const SizedBox(height: 14),
                            OutlinedButton.icon(
                              onPressed: _load,
                              icon: const Icon(LucideIcons.refreshCw, size: 15),
                              label: const Text('Retry'),
                            ),
                          ]),
                        ),
                      )
                    : shown.isEmpty
                        ? Center(
                            child: Text(
                              _onlyUpdates
                                  ? 'All dependencies are up to date.'
                                  : 'No dependencies.',
                              style: TextStyle(
                                  color: Theme.of(context).hintColor),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                            itemCount: shown.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 10),
                            itemBuilder: (_, i) =>
                                _tile(shown[i], isDark),
                          ),
          ),
        ],
      ),
    );
  }

  Widget _tile(_DepEntry e, bool isDark) {
    final busy = _updating.contains(e.name);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surface : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: e.outdated
                ? Dt.accent.withValues(alpha: 0.45)
                : (isDark ? Colors.white10 : Dt.hairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: e.isNpm
                    ? const Color(0xFFCB3837).withValues(alpha: 0.14)
                    : const Color(0xFF3776AB).withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Text(e.isNpm ? 'npm' : 'PyPI',
                  style: GoogleFonts.firaCode(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: e.isNpm
                          ? const Color(0xFFCB3837)
                          : const Color(0xFF3776AB))),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(e.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.firaCode(
                          fontSize: 13.5, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Wrap(
                    spacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(e.currentLabel,
                          style: GoogleFonts.firaCode(
                              fontSize: 11,
                              color: Theme.of(context).hintColor)),
                      if (e.outdated) ...[
                        const Icon(LucideIcons.arrowRight,
                            size: 12, color: Dt.accent),
                        Text(e.latestVersion ?? '',
                            style: GoogleFonts.firaCode(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: Dt.accent)),
                      ] else if (e.latestVersion != null)
                        Text('· latest ${e.latestVersion}',
                            style: GoogleFonts.firaCode(
                                fontSize: 11,
                                color: Theme.of(context).hintColor)),
                      Text('· ${_sizeLabel(e.sizeBytes)}',
                          style: GoogleFonts.firaCode(
                              fontSize: 11,
                              color: Theme.of(context).hintColor)),
                    ],
                  ),
                ],
              ),
            ),
            if (e.error != null)
              const Chip(
                label: Text('Unavailable'),
                visualDensity: VisualDensity.compact,
                avatar: Icon(LucideIcons.alertTriangle, size: 13),
              )
            else if (e.outdated)
              FilledButton(
                onPressed: busy ? null : () => _updateOne(e),
                child: busy
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Update'),
              )
            else
              const Chip(
                label: Text('Up to date'),
                visualDensity: VisualDensity.compact,
                avatar: Icon(LucideIcons.check, size: 13),
              ),
          ]),
          if (e.description != null && e.description!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(e.description!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    color: Theme.of(context).hintColor)),
          ],
          const SizedBox(height: 8),
          InkWell(
            onTap: () async {
              final uri = Uri.tryParse(e.sourceUrl);
              if (uri != null) {
                await launchUrl(uri, mode: LaunchMode.externalApplication);
              }
            },
            child: Row(children: [
              Icon(LucideIcons.globe,
                  size: 12, color: Theme.of(context).hintColor),
              const SizedBox(width: 5),
              Expanded(
                child: Text(e.sourceUrl,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.firaCode(
                        fontSize: 10.5,
                        color: Theme.of(context).hintColor)),
              ),
              Icon(LucideIcons.externalLink,
                  size: 12, color: Theme.of(context).hintColor),
            ]),
          ),
        ],
      ),
    );
  }
}

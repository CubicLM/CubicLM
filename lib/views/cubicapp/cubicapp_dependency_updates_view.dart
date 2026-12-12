/// CubicApp Builder — Gradle dependency update checker.
///
/// Lists every pinned Maven coordinate in the project, resolves the
/// latest release (Google Maven / Maven Central), and rewrites
/// versions in place (per-package or update-all), mirroring
/// CubicWeb's Dependency Updater page.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../services/cubicapp/cubicapp_dependency_updates.dart';
import '../../utils/app_snackbar.dart';

class CubicAppDependencyUpdatesView extends StatefulWidget {
  /// Live project files (path → content). Reads are snapshot at
  /// open; writes go through [onFileUpdated].
  final Map<String, String> files;
  final void Function(String path, String content) onFileUpdated;

  const CubicAppDependencyUpdatesView({
    super.key,
    required this.files,
    required this.onFileUpdated,
  });

  @override
  State<CubicAppDependencyUpdatesView> createState() =>
      _CubicAppDependencyUpdatesViewState();
}

class _Row {
  final GradleDep dep;
  String? latest;
  bool checking = true;
  _Row(this.dep);
}

class _CubicAppDependencyUpdatesViewState
    extends State<CubicAppDependencyUpdatesView> {
  final _rows = <_Row>[];
  bool _loading = true;
  bool _showAll = false;

  @override
  void initState() {
    super.initState();
    _scan();
  }

  Future<void> _scan() async {
    setState(() => _loading = true);
    _rows.clear();
    for (final e in widget.files.entries) {
      final p = e.key.toLowerCase();
      if (p.endsWith('.toml')) {
        for (final dep in parseCatalogDependencies(e.value, e.key)) {
          _rows.add(_Row(dep));
        }
        continue;
      }
      if (!p.endsWith('.gradle.kts') && !p.endsWith('.gradle')) continue;
      for (final dep in parseGradleDependencies(e.value, e.key)) {
        _rows.add(_Row(dep));
      }
    }
    // Outdated candidates first is applied after checks resolve.
    await Future.wait(_rows.map((r) async {
      r.latest = await fetchLatestVersion(r.dep);
      r.checking = false;
    }));
    _rows.sort((a, b) {
      final ao = isOutdated(a.dep.currentVersion, a.latest) ? 0 : 1;
      final bo = isOutdated(b.dep.currentVersion, b.latest) ? 0 : 1;
      if (ao != bo) return ao - bo;
      return a.dep.coordinate.compareTo(b.dep.coordinate);
    });
    if (mounted) setState(() => _loading = false);
  }

  int get _outdatedCount => _rows
      .where((r) => isOutdated(r.dep.currentVersion, r.latest))
      .length;

  String _applyToContent(String content, GradleDep dep, String version) =>
      dep.catalogAlias != null
          ? applyCatalogUpdate(content, dep, version)
          : applyDependencyUpdate(content, dep, version);

  void _applyUpdate(_Row row) {
    final latest = row.latest;
    if (latest == null) return;
    final content = widget.files[row.dep.filePath];
    if (content == null) return;
    final updated = _applyToContent(content, row.dep, latest);
    if (updated == content) return;
    widget.files[row.dep.filePath] = updated;
    widget.onFileUpdated(row.dep.filePath, updated);
    row.dep.currentVersion = latest;
    AppSnackbar.showTop(
      'Updated',
      '${row.dep.coordinate} → $latest',
      logHistory: false,
    );
    setState(() {});
  }

  void _updateAll() {
    var n = 0;
    for (final row in _rows) {
      if (!isOutdated(row.dep.currentVersion, row.latest)) continue;
      final content = widget.files[row.dep.filePath];
      if (content == null) continue;
      final updated = _applyToContent(content, row.dep, row.latest!);
      if (updated != content) {
        widget.files[row.dep.filePath] = updated;
        widget.onFileUpdated(row.dep.filePath, updated);
        row.dep.currentVersion = row.latest!;
        n++;
      }
    }
    setState(() {});
    AppSnackbar.showTop(
      'Updates applied',
      n == 0 ? 'Nothing to update.' : '$n dependenc${n == 1 ? 'y' : 'ies'} updated.',
      logHistory: false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final visible = _showAll
        ? _rows
        : _rows
            .where((r) => isOutdated(r.dep.currentVersion, r.latest))
            .toList();
    return Scaffold(
      appBar: AppBar(
        title: Text('Dependency Updates',
            style: GoogleFonts.plusJakartaSans(
                fontSize: 17, fontWeight: FontWeight.w800)),
        actions: [
          IconButton(
            tooltip: 'Re-check',
            icon: const Icon(LucideIcons.refreshCw, size: 19),
            onPressed: _loading ? null : _scan,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(children: [
              Expanded(
                child: Text(
                  _loading
                      ? 'Checking latest versions…'
                      : '${_rows.length} dependencies · $_outdatedCount outdated',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: Theme.of(context).hintColor),
                ),
              ),
              TextButton(
                onPressed: () => setState(() => _showAll = !_showAll),
                child: Text(_showAll ? 'Outdated only' : 'Show all'),
              ),
            ]),
          ),
          if (!_loading && _outdatedCount > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _updateAll,
                  icon: const Icon(LucideIcons.arrowDownToLine, size: 16),
                  label: Text('Update all ($_outdatedCount)'),
                ),
              ),
            ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : visible.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            _rows.isEmpty
                                ? 'No pinned Gradle dependencies found.'
                                : 'Everything is up to date.',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.plusJakartaSans(
                                color: Theme.of(context).hintColor),
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        itemCount: visible.length,
                        itemBuilder: (_, i) => _rowTile(visible[i], isDark),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _rowTile(_Row row, bool isDark) {
    final dep = row.dep;
    final latest = row.latest;
    final outdated = isOutdated(dep.currentVersion, latest);
    // Read live content version (may have been updated above).
    final live = widget.files[dep.filePath];
    final current = currentVersionIn(live, dep) ?? dep.currentVersion;
    final isNowCurrent = latest != null && current == latest;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.06)
                : Colors.black.withValues(alpha: 0.04)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(
                child: Text(dep.coordinate,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.firaCode(
                        fontSize: 12, fontWeight: FontWeight.w700)),
              ),
              if (outdated && !isNowCurrent)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.orange.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text('UPDATE',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 9,
                          fontWeight: FontWeight.w900,
                          color: Colors.orange.shade800)),
                )
              else if (isNowCurrent)
                const Icon(LucideIcons.checkCircle2,
                    size: 16, color: Color(0xFF10B981)),
            ]),
            const SizedBox(height: 6),
            Text(
              latest == null
                  ? 'Current $current · latest unknown (offline?)'
                  : 'Current $current → Latest $latest',
              style: GoogleFonts.firaCode(
                  fontSize: 11, color: Theme.of(context).hintColor),
            ),
            Text(dep.filePath,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.firaCode(
                    fontSize: 9.5, color: Theme.of(context).hintColor)),
            if (outdated && !isNowCurrent) ...[
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.tonalIcon(
                  onPressed: () => _applyUpdate(row),
                  icon: const Icon(LucideIcons.arrowDownToLine, size: 14),
                  label: const Text('Update'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Current pinned version in the live file content (after updates).
  String? currentVersionIn(String? content, GradleDep dep) {
    if (content == null) return null;
    if (dep.catalogAlias != null) {
      for (final d in parseCatalogDependencies(content, dep.filePath)) {
        if (d.coordinate == dep.coordinate) return d.currentVersion;
      }
      return null;
    }
    for (final d in parseGradleDependencies(content, dep.filePath)) {
      if (d.coordinate == dep.coordinate) return d.currentVersion;
    }
    return null;
  }
}

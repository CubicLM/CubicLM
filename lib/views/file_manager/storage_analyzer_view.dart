/// CubicFiles — storage analyser.
///
/// Multi-layer interactive donut diagrams, treemap visualization, storage health
/// gauge, category breakdown, largest file leaderboard, and MD5 duplicate cleaner.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../controllers/file_manager_controller.dart';
import '../../services/file_manager/file_ops.dart';
import '../../services/file_manager/fs_entry.dart';
import '../../services/file_manager/media_helpers.dart';
import '../../theme/design_tokens.dart';
import '../../utils/app_snackbar.dart';
import 'fm_operation_bar.dart';
import 'fm_thumb.dart';

class StorageAnalyzerView extends StatefulWidget {
  final void Function(FsEntry entry) onOpenEntry;
  final Future<void> Function(List<String> paths)? onTrashPaths;

  const StorageAnalyzerView({
    super.key,
    required this.onOpenEntry,
    this.onTrashPaths,
  });

  @override
  State<StorageAnalyzerView> createState() => _StorageAnalyzerViewState();
}

class _StorageAnalyzerViewState extends State<StorageAnalyzerView> {
  late final FileManagerController _fm = Get.find<FileManagerController>();
  StorageAnalysis? _analysis;
  bool _loading = true;
  String? _error;
  bool _findingDuplicates = false;
  List<DuplicateGroup> _duplicates = const [];

  int? _selectedCategoryIndex;
  int _activeTab =
      0; // 0: Dashboard/Charts, 1: Categories, 2: Largest, 3: Duplicates

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _selectedCategoryIndex = null;
    });
    try {
      final analysis = await _fm.analyzeStorage();
      if (!mounted) return;
      setState(() {
        _analysis = analysis;
        _loading = false;
        _duplicates = const [];
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = '$e';
        });
      }
    }
  }

  Future<void> _findDuplicates() async {
    final analysis = _analysis;
    if (analysis == null || analysis.duplicateCandidates.isEmpty) return;
    setState(() => _findingDuplicates = true);
    try {
      final groups = await _fm.findDuplicates(analysis.duplicateCandidates);
      if (!mounted) return;
      setState(() {
        _duplicates = groups;
        _findingDuplicates = false;
      });
      if (groups.isEmpty) {
        AppSnackbar.showTop('No duplicates found',
            'Checked ${analysis.duplicateCandidates.length} same-size files.',
            logHistory: false);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _findingDuplicates = false);
        AppSnackbar.showTop('Duplicate scan failed', '$e', logHistory: false);
      }
    }
  }

  Future<void> _trashDuplicateFiles(List<FsEntry> files) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Move duplicates to Trash?'),
        content: Text(
            '${files.length} copies will move to Trash (originals are kept).'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Move to Trash')),
        ],
      ),
    );
    if (ok != true) return;
    if (widget.onTrashPaths != null) {
      await widget.onTrashPaths!(files.map((e) => e.path).toList());
    } else {
      await _fm.deletePaths(files.map((e) => e.path).toList());
    }
    if (!mounted) return;
    setState(() {
      _duplicates = _duplicates
          .map((g) => DuplicateGroup(
                sizeBytes: g.sizeBytes,
                hash: g.hash,
                files: g.files
                    .where((f) => !files.any((d) => d.path == f.path))
                    .toList(),
              ))
          .where((g) => g.files.length > 1)
          .toList();
    });
    AppSnackbar.showTop('Moved to Trash', '${files.length} file(s)',
        logHistory: false);
  }

  Color _kindColor(String key) => switch (key.toLowerCase()) {
        'image' => const Color(0xFF8B5CF6),
        'video' => const Color(0xFFEC4899),
        'audio' => const Color(0xFFF97316),
        'document' => const Color(0xFF3B82F6),
        'archive' => const Color(0xFFD97706),
        'apk' => const Color(0xFF10B981),
        'code' => const Color(0xFF6366F1),
        'other' || 'others' => const Color(0xFF64748B),
        _ => const Color(0xFF94A3B8),
      };

  IconData _kindIcon(String key) => switch (key.toLowerCase()) {
        'image' => LucideIcons.image,
        'video' => LucideIcons.video,
        'audio' => LucideIcons.music,
        'document' => LucideIcons.fileText,
        'archive' => LucideIcons.folderArchive,
        'apk' => LucideIcons.package,
        'code' => LucideIcons.fileCode2,
        'folder' => Icons.folder_rounded,
        _ => LucideIcons.file,
      };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Storage Analytics',
            style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            tooltip: 'Rescan Storage',
            icon: const Icon(LucideIcons.refreshCw, size: 19),
            onPressed: _loading ? null : _load,
          ),
        ],
      ),
      body: _body(),
    );
  }

  Widget _body() {
    if (_loading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 18),
            Text('Scanning storage breakdown…',
                style: GoogleFonts.plusJakartaSans(
                    color: Theme.of(context).hintColor,
                    fontWeight: FontWeight.w500)),
          ],
        ),
      );
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline_rounded,
                  size: 48, color: Colors.grey),
              const SizedBox(height: 12),
              Text('Scan failed\n$_error', textAlign: TextAlign.center),
              const SizedBox(height: 14),
              FilledButton(onPressed: _load, child: const Text('Retry Scan')),
            ],
          ),
        ),
      );
    }

    final analysis = _analysis!;
    final kinds = analysis.bytesByKind.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final wasted = _duplicates.fold<int>(0, (s, g) => s + g.wastedBytes);

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        FmOperationBar(controller: _fm),
        const SizedBox(height: 4),

        // ── Tab selector bar ──────────────────────────────────────────────
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _tabChip(0, LucideIcons.pieChart, 'Overview & Charts'),
              const SizedBox(width: 8),
              _tabChip(1, LucideIcons.layers, 'Categories (${kinds.length})'),
              const SizedBox(width: 8),
              _tabChip(2, LucideIcons.hardDrive,
                  'Largest (${analysis.largest.length})'),
              const SizedBox(width: 8),
              _tabChip(
                  3, LucideIcons.copy, 'Duplicates (${_duplicates.length})'),
            ],
          ),
        ),
        const SizedBox(height: 14),

        if (_activeTab == 0) ...[
          // ── Storage Donut Diagram ─────────────────────────────────────────
          _buildDonutChartCard(analysis, kinds),
          const SizedBox(height: 14),

          // ── Treemap Block Chart ───────────────────────────────────────────
          _buildTreemapCard(analysis, kinds),
          const SizedBox(height: 14),

          // ── Quick Summary Cards ───────────────────────────────────────────
          _buildSummaryCard(analysis),
        ] else if (_activeTab == 1) ...[
          // ── Categories Detailed Breakdown ──────────────────────────────────
          _buildCategoriesSection(analysis, kinds),
        ] else if (_activeTab == 2) ...[
          // ── Largest Files Leaderboard ──────────────────────────────────────
          _buildLargestFilesSection(analysis),
        ] else if (_activeTab == 3) ...[
          // ── Duplicate File Detector ────────────────────────────────────────
          _buildDuplicatesSection(analysis, wasted),
        ],

        const SizedBox(height: 32),
      ],
    );
  }

  Widget _tabChip(int index, IconData icon, String label) {
    final active = _activeTab == index;
    final theme = Theme.of(context);
    return ChoiceChip(
      showCheckmark: false,
      avatar: Icon(icon,
          size: 16,
          color: active ? theme.colorScheme.onPrimary : theme.hintColor),
      label: Text(label,
          style: GoogleFonts.plusJakartaSans(
              fontSize: 12.5,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              color: active ? theme.colorScheme.onPrimary : null)),
      selected: active,
      selectedColor: Dt.accent,
      onSelected: (_) => setState(() => _activeTab = index),
    );
  }

  // ── Donut Chart Component ─────────────────────────────────────────
  Widget _buildDonutChartCard(
      StorageAnalysis analysis, List<MapEntry<String, int>> kinds) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    MapEntry<String, int>? selectedCategory;
    if (_selectedCategoryIndex != null &&
        _selectedCategoryIndex! >= 0 &&
        _selectedCategoryIndex! < kinds.length) {
      selectedCategory = kinds[_selectedCategoryIndex!];
    }

    final totalBytes = analysis.totalBytes <= 0 ? 1 : analysis.totalBytes;

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(LucideIcons.pieChart, size: 20, color: Dt.accent),
                const SizedBox(width: 8),
                Text('Storage Distribution Diagram',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 15, fontWeight: FontWeight.w700)),
                const Spacer(),
                Text('Tap chart to inspect',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 11, color: theme.hintColor)),
              ],
            ),
            const SizedBox(height: 18),

            // Donut Canvas + Center Overlay
            Center(
              child: SizedBox(
                width: 220,
                height: 220,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    GestureDetector(
                      onTapDown: (details) {
                        final localOffset = details.localPosition;
                        const center = Offset(110, 110);
                        final dx = localOffset.dx - center.dx;
                        final dy = localOffset.dy - center.dy;

                        // Calculate angle starting from top center (-pi/2)
                        var angle = math.atan2(dy, dx) + (math.pi / 2);
                        if (angle < 0) angle += 2 * math.pi;

                        var cumulative = 0.0;
                        for (var i = 0; i < kinds.length; i++) {
                          final sweep =
                              (kinds[i].value / totalBytes) * 2 * math.pi;
                          if (angle >= cumulative &&
                              angle <= cumulative + sweep) {
                            setState(() => _selectedCategoryIndex = i);
                            return;
                          }
                          cumulative += sweep;
                        }
                      },
                      child: CustomPaint(
                        size: const Size(220, 220),
                        painter: _DonutChartPainter(
                          kinds: kinds,
                          totalBytes: totalBytes,
                          selectedIndex: _selectedCategoryIndex,
                          kindColor: _kindColor,
                          isDark: isDark,
                        ),
                      ),
                    ),
                    // Donut Center Info
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (selectedCategory != null) ...[
                          Icon(_kindIcon(selectedCategory.key),
                              size: 24,
                              color: _kindColor(selectedCategory.key)),
                          const SizedBox(height: 4),
                          Text(
                            selectedCategory.key[0].toUpperCase() +
                                selectedCategory.key.substring(1),
                            style: GoogleFonts.plusJakartaSans(
                                fontSize: 13, fontWeight: FontWeight.w700),
                          ),
                          Text(
                            formatBytes(selectedCategory.value),
                            style: GoogleFonts.plusJakartaSans(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: Dt.accent),
                          ),
                          Text(
                            '${((selectedCategory.value / totalBytes) * 100).toStringAsFixed(1)}%',
                            style: GoogleFonts.firaCode(
                                fontSize: 11, color: theme.hintColor),
                          ),
                        ] else ...[
                          const Icon(LucideIcons.hardDrive,
                              size: 24, color: Dt.accent),
                          const SizedBox(height: 4),
                          Text('Total Scanned',
                              style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11, color: theme.hintColor)),
                          Text(
                            formatBytes(analysis.totalBytes),
                            style: GoogleFonts.plusJakartaSans(
                                fontSize: 17, fontWeight: FontWeight.w800),
                          ),
                          Text(
                            '${analysis.fileCount} files',
                            style: GoogleFonts.firaCode(
                                fontSize: 11, color: theme.hintColor),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),

            // Color Legend Wrap
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                for (var i = 0; i < kinds.length; i++)
                  InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => setState(() => _selectedCategoryIndex =
                        _selectedCategoryIndex == i ? null : i),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: _selectedCategoryIndex == i
                            ? _kindColor(kinds[i].key).withValues(alpha: 0.2)
                            : theme.colorScheme.surfaceContainerHighest
                                .withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: _selectedCategoryIndex == i
                              ? _kindColor(kinds[i].key)
                              : Colors.transparent,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: _kindColor(kinds[i].key),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            kinds[i].key[0].toUpperCase() +
                                kinds[i].key.substring(1),
                            style: GoogleFonts.plusJakartaSans(
                                fontSize: 11.5,
                                fontWeight: _selectedCategoryIndex == i
                                    ? FontWeight.w700
                                    : FontWeight.w500),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${((kinds[i].value / totalBytes) * 100).toStringAsFixed(0)}%',
                            style: GoogleFonts.firaCode(
                                fontSize: 10, color: theme.hintColor),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ── Treemap Block Visualization ──────────────────────────────────
  Widget _buildTreemapCard(
      StorageAnalysis analysis, List<MapEntry<String, int>> kinds) {
    final theme = Theme.of(context);
    final totalBytes = analysis.totalBytes <= 0 ? 1 : analysis.totalBytes;
    final topKinds = kinds.take(6).toList();

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(LucideIcons.layoutGrid, size: 20, color: Dt.accent),
                const SizedBox(width: 8),
                Text('Storage Proportion Map (Treemap)',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 15, fontWeight: FontWeight.w700)),
              ],
            ),
            const SizedBox(height: 6),
            Text('Proportional visualization of memory footprint',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 11.5, color: theme.hintColor)),
            const SizedBox(height: 16),

            // Treemap Bar Container
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                height: 48,
                child: Row(
                  children: [
                    for (final entry in topKinds)
                      Expanded(
                        flex: (entry.value / totalBytes * 1000)
                            .clamp(1, 1000)
                            .toInt(),
                        child: Container(
                          color: _kindColor(entry.key),
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          alignment: Alignment.center,
                          child: (entry.value / totalBytes > 0.08)
                              ? Text(
                                  '${entry.key[0].toUpperCase()}${entry.key.substring(1)}\n${((entry.value / totalBytes) * 100).toStringAsFixed(0)}%',
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.plusJakartaSans(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      height: 1.1),
                                )
                              : const SizedBox.shrink(),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Overview Summary ────────────────────────────────────────────────
  Widget _buildSummaryCard(StorageAnalysis analysis) {
    final theme = Theme.of(context);
    return Card(
      elevation: 1.5,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Dt.accent.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child:
                  const Icon(LucideIcons.database, size: 24, color: Dt.accent),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Storage Health & Footprint',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 13, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(
                    '${formatBytes(analysis.totalBytes)} total · ${analysis.fileCount} files · ${analysis.dirCount} folders'
                    '${analysis.truncated ? ' (capped for speed)' : ''}',
                    style: GoogleFonts.firaCode(
                        fontSize: 11, color: theme.hintColor),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Categories List View ────────────────────────────────────────────
  Widget _buildCategoriesSection(
      StorageAnalysis analysis, List<MapEntry<String, int>> kinds) {
    final totalBytes = analysis.totalBytes <= 0 ? 1 : analysis.totalBytes;
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader('Storage Breakdown by Category'),
        const SizedBox(height: 8),
        for (final e in kinds)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: _kindColor(e.key).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(_kindIcon(e.key),
                            size: 20, color: _kindColor(e.key)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(e.key[0].toUpperCase() + e.key.substring(1),
                                style: GoogleFonts.plusJakartaSans(
                                    fontWeight: FontWeight.w700, fontSize: 14)),
                            Text(
                              '${analysis.countByKind[e.key] ?? 0} items',
                              style: GoogleFonts.firaCode(
                                  fontSize: 10.5, color: theme.hintColor),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(formatBytes(e.value),
                              style: GoogleFonts.firaCode(
                                  fontSize: 13, fontWeight: FontWeight.w700)),
                          Text(
                            '${((e.value / totalBytes) * 100).toStringAsFixed(1)}%',
                            style: GoogleFonts.plusJakartaSans(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Dt.accent),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: (e.value / totalBytes).clamp(0.0, 1.0),
                      minHeight: 7,
                      color: _kindColor(e.key),
                      backgroundColor:
                          _kindColor(e.key).withValues(alpha: 0.15),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  // ── Largest Files Leaderboard ───────────────────────────────────────
  Widget _buildLargestFilesSection(StorageAnalysis analysis) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader('Largest Space-Consuming Files'),
        const SizedBox(height: 8),
        if (analysis.largest.isEmpty)
          const ListTile(title: Text('No large files detected'))
        else
          for (final (i, file) in analysis.largest.take(20).indexed)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
              child: ListTile(
                dense: true,
                leading: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 26,
                      height: 26,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: i == 0
                            ? const Color(0xFFFFD700).withValues(alpha: 0.2)
                            : i == 1
                                ? const Color(0xFFC0C0C0).withValues(alpha: 0.2)
                                : i == 2
                                    ? const Color(0xFFCD7F32)
                                        .withValues(alpha: 0.2)
                                    : theme.colorScheme.surfaceContainerHighest,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '#${i + 1}',
                        style: GoogleFonts.firaCode(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: i < 3 ? Dt.accent : theme.hintColor),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FsThumb(entry: file, size: 36),
                  ],
                ),
                title: Text(file.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w600, fontSize: 13)),
                subtitle: Text(file.path,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.firaCode(fontSize: 10)),
                trailing: Text(formatBytes(file.sizeBytes),
                    style: GoogleFonts.firaCode(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: Dt.accent)),
                onTap: () => widget.onOpenEntry(file),
              ),
            ),
      ],
    );
  }

  // ── Duplicates Cleaner Section ──────────────────────────────────────
  Widget _buildDuplicatesSection(StorageAnalysis analysis, int wasted) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader('Duplicate & Space Recovery'),
        const SizedBox(height: 8),
        Card(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(LucideIcons.sparkles,
                        size: 22, color: Dt.accent),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _duplicates.isEmpty
                            ? 'Detect duplicate files (MD5 verification) & recover space safely.'
                            : '${_duplicates.length} duplicate set(s) found · ${formatBytes(wasted)} recoverable',
                        style: GoogleFonts.plusJakartaSans(
                            fontWeight: FontWeight.w700, fontSize: 13.5),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _findingDuplicates ? null : _findDuplicates,
                  icon: _findingDuplicates
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(LucideIcons.search, size: 18),
                  label: Text(_findingDuplicates
                      ? 'Hashing & Comparing…'
                      : 'Scan Duplicates'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        for (final group in _duplicates)
          Card(
            margin: const EdgeInsets.only(bottom: 10),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${group.files.length} copies × ${formatBytes(group.sizeBytes)} · Recover ${formatBytes(group.wastedBytes)}',
                          style: GoogleFonts.plusJakartaSans(
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                              color: Dt.accent),
                        ),
                      ),
                      TextButton.icon(
                        icon: const Icon(LucideIcons.trash2, size: 15),
                        onPressed: () =>
                            _trashDuplicateFiles(group.files.skip(1).toList()),
                        label: const Text('Trash Extras'),
                      ),
                    ],
                  ),
                  const Divider(height: 12),
                  for (final file in group.files)
                    ListTile(
                      dense: true,
                      leading: FsThumb(entry: file, size: 34),
                      title: Text(file.name,
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(file.path,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.firaCode(fontSize: 9.5)),
                      onTap: () => widget.onOpenEntry(file),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _sectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: Text(title,
          style: GoogleFonts.plusJakartaSans(
              fontSize: 14, fontWeight: FontWeight.w800)),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────
// Custom Donut Chart Painter
// ─────────────────────────────────────────────────────────────────────
class _DonutChartPainter extends CustomPainter {
  final List<MapEntry<String, int>> kinds;
  final int totalBytes;
  final int? selectedIndex;
  final Color Function(String key) kindColor;
  final bool isDark;

  _DonutChartPainter({
    required this.kinds,
    required this.totalBytes,
    required this.selectedIndex,
    required this.kindColor,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 14;

    if (kinds.isEmpty || totalBytes <= 0) {
      final basePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 22
        ..color = isDark ? Colors.grey.shade800 : Colors.grey.shade300;
      canvas.drawCircle(center, radius, basePaint);
      return;
    }

    var startAngle = -math.pi / 2; // Start from top center

    for (var i = 0; i < kinds.length; i++) {
      final sweepAngle = (kinds[i].value / totalBytes) * 2 * math.pi;
      final isSelected = selectedIndex == i;

      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = isSelected ? 28 : 22
        ..strokeCap = StrokeCap.butt
        ..color = kindColor(kinds[i].key);

      if (isSelected) {
        // Draw subtle glow shadow behind selected arc
        final glowPaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 34
          ..color = kindColor(kinds[i].key).withValues(alpha: 0.3)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
        canvas.drawArc(
          Rect.fromCircle(center: center, radius: radius),
          startAngle,
          sweepAngle,
          false,
          glowPaint,
        );
      }

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        sweepAngle -
            (kinds.length > 1 ? 0.03 : 0), // Small gap between segments
        false,
        paint,
      );

      startAngle += sweepAngle;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutChartPainter oldDelegate) {
    return oldDelegate.kinds != kinds ||
        oldDelegate.selectedIndex != selectedIndex ||
        oldDelegate.totalBytes != totalBytes;
  }
}

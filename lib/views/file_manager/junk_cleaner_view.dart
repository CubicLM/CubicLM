/// CubicFiles — Junk & Cache Cleaner UI Screen.
library;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../services/file_manager/fs_entry.dart';
import '../../services/file_manager/junk_cleaner_service.dart';
import '../../utils/app_snackbar.dart';

class JunkCleanerView extends StatefulWidget {
  const JunkCleanerView({super.key});

  @override
  State<JunkCleanerView> createState() => _JunkCleanerViewState();
}

class _JunkCleanerViewState extends State<JunkCleanerView> {
  final _service = JunkCleanerService();
  List<JunkCategory> _categories = [];
  bool _scanning = false;
  bool _cleaning = false;

  @override
  void initState() {
    super.initState();
    _startScan();
  }

  Future<void> _startScan() async {
    setState(() => _scanning = true);
    final results = await _service.scanJunkFiles();
    setState(() {
      _categories = results;
      _scanning = false;
    });
  }

  Future<void> _performClean() async {
    setState(() => _cleaning = true);
    final allPaths = _categories.expand((c) => c.filePaths).toList();
    final count = await _service.cleanJunk(allPaths);
    setState(() {
      _cleaning = false;
      _categories.clear();
    });
    if (mounted) {
      AppSnackbar.showTop('Storage Cleaned', 'Cleaned $count junk files.', logHistory: false);
    }
  }

  int get _totalJunkBytes => _categories.fold(0, (sum, c) => sum + c.totalBytes);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Junk & Cache Cleaner',
          style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700, fontSize: 16),
        ),
      ),
      body: _scanning
          ? _buildScanningState(theme)
          : Column(
              children: [
                _buildHeaderCard(theme),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: _categories.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final cat = _categories[index];
                      return Card(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        child: ListTile(
                          leading: Icon(LucideIcons.trash2, color: theme.primaryColor),
                          title: Text(
                            cat.title,
                            style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600, fontSize: 14),
                          ),
                          subtitle: Text(
                            '${cat.filePaths.length} items • ${cat.description}',
                            style: GoogleFonts.plusJakartaSans(fontSize: 12, color: theme.hintColor),
                          ),
                          trailing: Text(
                            cat.totalBytes > 0 ? formatBytes(cat.totalBytes) : '${cat.filePaths.length} dirs',
                            style: GoogleFonts.firaCode(fontWeight: FontWeight.w700, fontSize: 12),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                if (_categories.isNotEmpty && _totalJunkBytes > 0)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _cleaning ? null : _performClean,
                        icon: const Icon(LucideIcons.sparkles, size: 18),
                        label: Text('Clean ${formatBytes(_totalJunkBytes)} Now'),
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          backgroundColor: Colors.green.shade600,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _buildScanningState(ThemeData theme) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(strokeWidth: 3),
          const SizedBox(height: 20),
          Text(
            'Scanning storage for junk & cache files…',
            style: GoogleFonts.plusJakartaSans(fontSize: 14, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderCard(ThemeData theme) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: theme.primaryColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.primaryColor.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          Icon(LucideIcons.sparkles, size: 48, color: theme.primaryColor),
          const SizedBox(height: 12),
          Text(
            formatBytes(_totalJunkBytes),
            style: GoogleFonts.plusJakartaSans(fontSize: 28, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            'Cleanable Storage Space',
            style: GoogleFonts.plusJakartaSans(fontSize: 13, color: theme.hintColor),
          ),
        ],
      ),
    );
  }
}

/// CubicApp Logcat — Android runtime logcat console & stack trace viewer.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/colors.dart';
import '../../theme/design_tokens.dart';
import '../../utils/app_snackbar.dart';

enum LogcatLevel { verbose, debug, info, warn, error, fatal }

class LogcatEntry {
  final DateTime timestamp;
  final LogcatLevel level;
  final String tag;
  final String message;

  const LogcatEntry({
    required this.timestamp,
    required this.level,
    required this.tag,
    required this.message,
  });

  String get levelCode {
    switch (level) {
      case LogcatLevel.verbose:
        return 'V';
      case LogcatLevel.debug:
        return 'D';
      case LogcatLevel.info:
        return 'I';
      case LogcatLevel.warn:
        return 'W';
      case LogcatLevel.error:
        return 'E';
      case LogcatLevel.fatal:
        return 'F';
    }
  }

  Color get color {
    switch (level) {
      case LogcatLevel.verbose:
        return Colors.grey;
      case LogcatLevel.debug:
        return Colors.blue.shade300;
      case LogcatLevel.info:
        return Colors.green;
      case LogcatLevel.warn:
        return Colors.amber;
      case LogcatLevel.error:
      case LogcatLevel.fatal:
        return AppColors.error;
    }
  }
}

class CubicAppLogcatView extends StatefulWidget {
  final List<LogcatEntry> initialLogs;

  const CubicAppLogcatView({
    super.key,
    this.initialLogs = const [],
  });

  @override
  State<CubicAppLogcatView> createState() => _CubicAppLogcatViewState();
}

class _CubicAppLogcatViewState extends State<CubicAppLogcatView> {
  final _searchCtrl = TextEditingController();
  LogcatLevel? _selectedLevel;
  late List<LogcatEntry> _logs;

  @override
  void initState() {
    super.initState();
    _logs = List.from(widget.initialLogs.isNotEmpty
        ? widget.initialLogs
        : _generateSampleLogs());
  }

  List<LogcatEntry> _generateSampleLogs() {
    final now = DateTime.now();
    return [
      LogcatEntry(
        timestamp: now.subtract(const Duration(seconds: 15)),
        level: LogcatLevel.info,
        tag: 'ActivityManager',
        message: 'Starting activity: com.cubicapp.generated/.MainActivity',
      ),
      LogcatEntry(
        timestamp: now.subtract(const Duration(seconds: 12)),
        level: LogcatLevel.debug,
        tag: 'CubicAppRuntime',
        message: 'Initializing Compose Material 3 Theme engine',
      ),
      LogcatEntry(
        timestamp: now.subtract(const Duration(seconds: 10)),
        level: LogcatLevel.info,
        tag: 'System.out',
        message: 'CubicApp MainActivity onCreate completed in 142ms',
      ),
    ];
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<LogcatEntry> get _filteredLogs {
    return _logs.where((entry) {
      if (_selectedLevel != null && entry.level.index < _selectedLevel!.index) {
        return false;
      }
      final query = _searchCtrl.text.trim().toLowerCase();
      if (query.isNotEmpty) {
        return entry.tag.toLowerCase().contains(query) ||
            entry.message.toLowerCase().contains(query);
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final filtered = _filteredLogs;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Android Logcat Console',
          style: GoogleFonts.syne(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.copy, size: 18),
            tooltip: 'Copy Logs',
            onPressed: () {
              final text = filtered
                  .map((e) => '[${e.levelCode}] ${e.tag}: ${e.message}')
                  .join('\n');
              Clipboard.setData(ClipboardData(text: text));
              AppSnackbar.showTop('Copied', 'Logcat output copied to clipboard.');
            },
          ),
          IconButton(
            icon: const Icon(LucideIcons.trash2, size: 18),
            tooltip: 'Clear Console',
            onPressed: () => setState(() => _logs.clear()),
          ),
        ],
      ),
      body: Column(
        children: [
          // Filter Bar
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Filter by tag or message…',
                      prefixIcon: const Icon(LucideIcons.search, size: 16),
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                DropdownButton<LogcatLevel?>(
                  value: _selectedLevel,
                  hint: const Text('All Levels'),
                  onChanged: (val) => setState(() => _selectedLevel = val),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('All')),
                    ...LogcatLevel.values.map(
                      (l) => DropdownMenuItem(
                        value: l,
                        child: Text(l.name.toUpperCase()),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          // Logs List
          Expanded(
            child: filtered.isEmpty
                ? const Center(
                    child: Text(
                      'No logcat entries match filter.',
                      style: TextStyle(color: Colors.grey),
                    ),
                  )
                : ListView.builder(
                    itemCount: filtered.length,
                    itemBuilder: (ctx, idx) {
                      final log = filtered[idx];
                      return Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.05)
                                  : Colors.black.withValues(alpha: 0.05),
                            ),
                          ),
                        ),
                        child: SelectableText.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: '[${log.levelCode}] ',
                                style: GoogleFonts.firaCode(
                                  color: log.color,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              TextSpan(
                                text: '${log.tag}: ',
                                style: GoogleFonts.firaCode(
                                  fontWeight: FontWeight.w600,
                                  color: Dt.accent,
                                ),
                              ),
                              TextSpan(
                                text: log.message,
                                style: GoogleFonts.firaCode(
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

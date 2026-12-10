/// CubicFiles — Quick Look modal preview sheet.
library;

import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../services/file_manager/fs_entry.dart';
import '../../services/file_manager/media_helpers.dart';
import 'fm_thumb.dart';

class QuickLookSheet extends StatefulWidget {
  final FsEntry entry;
  final VoidCallback? onOpenFull;

  const QuickLookSheet({
    super.key,
    required this.entry,
    this.onOpenFull,
  });

  static Future<void> show(
    BuildContext context,
    FsEntry entry, {
    VoidCallback? onOpenFull,
  }) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => QuickLookSheet(
        entry: entry,
        onOpenFull: onOpenFull,
      ),
    );
  }

  @override
  State<QuickLookSheet> createState() => _QuickLookSheetState();
}

class _QuickLookSheetState extends State<QuickLookSheet> {
  String? _textPreview;
  bool _loadingText = false;

  @override
  void initState() {
    super.initState();
    if (widget.entry.kind == FsKind.document ||
        widget.entry.kind == FsKind.code) {
      _loadTextPreview();
    }
  }

  Future<void> _loadTextPreview() async {
    if (!isTextExtension(widget.entry.extension)) return;
    setState(() => _loadingText = true);
    try {
      final file = File(widget.entry.path);
      if (await file.exists()) {
        final stream = file.openRead(0, 4096);
        final bytes = await stream.reduce((a, b) => [...a, ...b]);
        final text = utf8.decode(bytes, allowMalformed: true);
        final lines = text.split('\n').take(15).join('\n');
        if (mounted) {
          setState(() {
            _textPreview = lines;
            _loadingText = false;
          });
        }
      }
    } catch (_) {
      if (mounted) setState(() => _loadingText = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.75,
      ),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E2E) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.2),
            blurRadius: 16,
            spreadRadius: 2,
          )
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Drag handle
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 10, bottom: 8),
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: theme.dividerColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          // Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: theme.primaryColor.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: Icon(
                      _kindIcon(widget.entry.kind),
                      color: theme.primaryColor,
                      size: 22,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.entry.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${widget.entry.isDir ? "Folder" : formatBytes(widget.entry.sizeBytes)} • ${widget.entry.path}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12,
                          color: theme.hintColor,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(LucideIcons.x, size: 20),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // Preview Area
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: _buildPreviewBody(theme),
            ),
          ),

          // Actions Footer
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(LucideIcons.x, size: 16),
                    label: const Text('Close'),
                    style: OutlinedButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      widget.onOpenFull?.call();
                    },
                    icon: const Icon(LucideIcons.externalLink, size: 16),
                    label: const Text('Open Full'),
                    style: ElevatedButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewBody(ThemeData theme) {
    if (widget.entry.isDir) {
      return Container(
        padding: const EdgeInsets.all(24),
        alignment: Alignment.center,
        child: Column(
          children: [
            Icon(Icons.folder_open_rounded, size: 64, color: Colors.amber.shade600),
            const SizedBox(height: 12),
            Text(
              'Directory Path',
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              widget.entry.path,
              textAlign: TextAlign.center,
              style: GoogleFonts.firaCode(fontSize: 11, color: theme.hintColor),
            ),
          ],
        ),
      );
    }

    if (widget.entry.kind == FsKind.image) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Container(
          constraints: const BoxConstraints(maxHeight: 280),
          width: double.infinity,
          color: Colors.black12,
          child: Image.file(
            File(widget.entry.path),
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => const Center(
              child: Icon(LucideIcons.image, size: 48, color: Colors.grey),
            ),
          ),
        ),
      );
    }

    if (_textPreview != null && _textPreview!.isNotEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: theme.dividerColor.withOpacity(0.5)),
        ),
        child: Text(
          _textPreview!,
          style: GoogleFonts.firaCode(
            fontSize: 12,
            height: 1.4,
            color: theme.textTheme.bodyMedium?.color,
          ),
        ),
      );
    }

    if (_loadingText) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }

    // Default metadata view for other files
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          _infoRow(theme, 'Kind', widget.entry.kind.name.toUpperCase()),
          const SizedBox(height: 8),
          _infoRow(theme, 'Size', formatBytes(widget.entry.sizeBytes)),
          const SizedBox(height: 8),
          _infoRow(theme, 'Extension', widget.entry.extension.isEmpty ? 'None' : '.${widget.entry.extension}'),
          const SizedBox(height: 8),
          _infoRow(theme, 'Modified', widget.entry.modified.toLocal().toString().split('.').first),
        ],
      ),
    );
  }

  Widget _infoRow(ThemeData theme, String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: GoogleFonts.plusJakartaSans(fontSize: 12, color: theme.hintColor)),
        Text(value, style: GoogleFonts.plusJakartaSans(fontSize: 12, fontWeight: FontWeight.w600)),
      ],
    );
  }

  IconData _kindIcon(FsKind kind) {
    switch (kind) {
      case FsKind.folder:
        return Icons.folder_rounded;
      case FsKind.image:
        return LucideIcons.image;
      case FsKind.video:
        return LucideIcons.video;
      case FsKind.audio:
        return LucideIcons.music;
      case FsKind.document:
        return LucideIcons.fileText;
      case FsKind.archive:
        return LucideIcons.folderArchive;
      case FsKind.code:
        return LucideIcons.fileCode2;
      case FsKind.apk:
        return LucideIcons.package;
      case FsKind.other:
        return LucideIcons.file;
    }
  }
}

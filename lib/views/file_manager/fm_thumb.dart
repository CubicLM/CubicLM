/// CubicFiles — file thumbnail widget.
///
/// Images render a real (downscaled) thumbnail, audio prefers sibling
/// cover art, and videos show a lazily generated frame thumbnail
/// (serialised media_kit screenshots, cached on disk) with a play badge.
/// Everything else falls back to a coloured type icon.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../services/file_manager/fs_entry.dart';
import '../../services/file_manager/media_probe_service.dart';
import '../../services/file_manager/music_player_service.dart';

IconData iconForKind(FsEntry e) => switch (e.kind) {
      FsKind.folder => Icons.folder_rounded,
      FsKind.image => LucideIcons.image,
      FsKind.video => LucideIcons.video,
      FsKind.audio => LucideIcons.music,
      FsKind.document => LucideIcons.fileText,
      FsKind.archive => LucideIcons.folderArchive,
      FsKind.code => LucideIcons.fileCode2,
      FsKind.apk => LucideIcons.package,
      FsKind.other => LucideIcons.file,
    };

Color colorForKind(FsEntry e) => switch (e.kind) {
      FsKind.folder => const Color(0xFFF59E0B),
      FsKind.image => const Color(0xFF8B5CF6),
      FsKind.video => const Color(0xFFEC4899),
      FsKind.audio => const Color(0xFFF97316),
      FsKind.document => const Color(0xFF3B82F6),
      FsKind.archive => const Color(0xFFD97706),
      FsKind.code => const Color(0xFF6366F1),
      FsKind.apk => const Color(0xFF10B981),
      FsKind.other => const Color(0xFF94A3B8),
    };

class FsThumb extends StatelessWidget {
  final FsEntry entry;

  /// Target size in logical pixels (drives thumbnail downscaling).
  final double size;

  /// Fill the available space (grid tiles) instead of a fixed square.
  final bool expand;

  const FsThumb(
      {super.key, required this.entry, this.size = 42, this.expand = false});

  Widget _iconFallback(BuildContext context) {
    final color = colorForKind(entry);
    final icon = Icon(
      iconForKind(entry),
      size: expand ? 30 : size * 0.52,
      color: color,
    );
    final inner = Stack(
      alignment: Alignment.center,
      children: [
        icon,
        if (entry.kind == FsKind.video)
          Positioned(
            right: expand ? 8 : 2,
            bottom: expand ? 8 : 2,
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: const BoxDecoration(
                color: Colors.black54,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.play_arrow_rounded,
                  size: 12, color: Colors.white),
            ),
          ),
      ],
    );
    if (expand) {
      return Container(
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
        ),
        child: inner,
      );
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: inner,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!entry.isDir && entry.kind == FsKind.video) {
      return _VideoThumb(
        entry: entry,
        size: size,
        expand: expand,
        fallback: _iconFallback(context),
      );
    }
    String? imagePath;
    if (!entry.isDir &&
        entry.kind == FsKind.image &&
        entry.extension != 'svg') {
      imagePath = entry.path;
    } else if (!entry.isDir && entry.kind == FsKind.audio) {
      imagePath = MusicPlayerService.albumArtFor(entry);
    }
    if (imagePath == null) return _iconFallback(context);

    final cacheWidth = (size * (expand ? 3 : 2.5)).round().clamp(48, 640);
    final image = Image.file(
      File(imagePath),
      fit: BoxFit.cover,
      cacheWidth: cacheWidth,
      cacheHeight: cacheWidth,
      errorBuilder: (_, __, ___) => _iconFallback(context),
      gaplessPlayback: true,
    );
    if (expand) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: SizedBox.expand(child: image),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(width: size, height: size, child: image),
    );
  }
}

/// Lazily loads a cached video frame thumbnail; the (already built)
/// icon fallback shows while loading and when extraction fails.
class _VideoThumb extends StatefulWidget {
  final FsEntry entry;
  final double size;
  final bool expand;
  final Widget fallback;

  const _VideoThumb({
    required this.entry,
    required this.size,
    required this.expand,
    required this.fallback,
  });

  @override
  State<_VideoThumb> createState() => _VideoThumbState();
}

class _VideoThumbState extends State<_VideoThumb> {
  late Future<String?> _future;

  @override
  void initState() {
    super.initState();
    _future = MediaProbeService.instance.thumbnailFor(widget.entry);
  }

  @override
  void didUpdateWidget(covariant _VideoThumb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.entry.path != widget.entry.path ||
        oldWidget.entry.modified != widget.entry.modified) {
      _future = MediaProbeService.instance.thumbnailFor(widget.entry);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      future: _future,
      builder: (context, snap) {
        final path = snap.data;
        if (path == null) return widget.fallback;
        final cacheWidth =
            (widget.size * (widget.expand ? 3 : 2.5)).round().clamp(48, 640);
        final image = Image.file(
          File(path),
          fit: BoxFit.cover,
          cacheWidth: cacheWidth,
          cacheHeight: cacheWidth,
          gaplessPlayback: true,
          errorBuilder: (_, __, ___) => widget.fallback,
        );
        final stacked = Stack(
          fit: StackFit.expand,
          children: [
            image,
            Positioned(
              right: widget.expand ? 6 : 2,
              bottom: widget.expand ? 6 : 2,
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: const BoxDecoration(
                  color: Colors.black54,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.play_arrow_rounded,
                    size: 12, color: Colors.white),
              ),
            ),
          ],
        );
        final clipped = ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: stacked,
        );
        if (widget.expand) return SizedBox.expand(child: clipped);
        return SizedBox(
            width: widget.size, height: widget.size, child: clipped);
      },
    );
  }
}

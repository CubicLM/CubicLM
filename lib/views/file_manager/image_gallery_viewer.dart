/// CubicFiles — internal gallery viewer.
///
/// Paged browsing through every image in the opened folder: swipe,
/// thumbnail strip, double-tap/pinch zoom, quarter-turn rotation,
/// slideshow, and share / move-to-trash / open-externally actions.
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:image/image.dart' as img;
import 'package:open_file/open_file.dart';
import 'package:share_plus/share_plus.dart';

import '../../controllers/file_manager_controller.dart';
import '../../services/file_manager/fs_entry.dart';
import '../../utils/app_snackbar.dart';
import '../../theme/design_tokens.dart';

class ImageGalleryViewer extends StatefulWidget {
  final List<FsEntry> images;
  final int initialIndex;
  final Future<void> Function(String path)? onDeleted;
  final Future<void> Function(String path)? onExternal;
  final Future<void> Function()? onSaved;

  const ImageGalleryViewer({
    super.key,
    required this.images,
    this.initialIndex = 0,
    this.onDeleted,
    this.onExternal,
    this.onSaved,
  });

  @override
  State<ImageGalleryViewer> createState() => _ImageGalleryViewerState();
}

class _ImageGalleryViewerState extends State<ImageGalleryViewer> {
  late final List<FsEntry> _images = List.of(widget.images);
  late final PageController _pageController = PageController(
      initialPage: widget.initialIndex.clamp(0, _images.length - 1));
  int _index = 0;
  final Map<int, int> _rotations = {};
  bool _slideshow = false;
  Timer? _slideshowTimer;
  bool _chromeVisible = true;
  bool _savingRotation = false;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, _images.length - 1);
  }

  @override
  void dispose() {
    _slideshowTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  FsEntry get _current => _images[_index];

  FileManagerController? get _fm => Get.isRegistered<FileManagerController>()
      ? Get.find<FileManagerController>()
      : null;

  void _toggleSlideshow() {
    setState(() => _slideshow = !_slideshow);
    _slideshowTimer?.cancel();
    if (_slideshow) {
      _slideshowTimer = Timer.periodic(const Duration(seconds: 3), (_) {
        if (!mounted || _images.isEmpty) return;
        final next = (_index + 1) % _images.length;
        _pageController.animateToPage(next,
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeInOut);
      });
    }
  }

  Future<void> _share() async {
    try {
      await Share.shareXFiles([XFile(_current.path)]);
    } catch (_) {
      AppSnackbar.showTop('Share failed', _current.name, logHistory: false);
    }
  }

  Future<void> _openExternal() async {
    if (widget.onExternal != null) {
      await widget.onExternal!(_current.path);
      return;
    }
    try {
      await OpenFile.open(_current.path);
    } catch (_) {
      if (mounted) {
        AppSnackbar.showTop('No app can open this file', _current.name,
            logHistory: false);
      }
    }
  }

  /// Persist the current quarter-turn rotation as a new sibling file
  /// (`name_rotated.jpg`) — the original is never overwritten.
  Future<void> _saveRotatedCopy() async {
    final entry = _current;
    final turns = _rotations[_index] ?? 0;
    if (turns == 0) {
      AppSnackbar.showTop(
          'Nothing to save', 'Rotate the image first (⟳ button).',
          logHistory: false);
      return;
    }
    if (entry.sizeBytes > 40 * 1024 * 1024) {
      AppSnackbar.showTop(
          'Image too large', 'Rotation is limited to 40 MB files.',
          logHistory: false);
      return;
    }
    if (_savingRotation) return;
    setState(() => _savingRotation = true);
    try {
      final bytes = await File(entry.path).readAsBytes();
      final ext = entry.extension;
      final encoded = await compute(
          _rotateAndEncode, (bytes: bytes, turns: turns, ext: ext));
      if (encoded == null) {
        throw Exception('Unsupported image format');
      }
      final outExt = ext == 'png' ? 'png' : 'jpg';
      final dot = entry.name.lastIndexOf('.');
      final stem = dot > 0 ? entry.name.substring(0, dot) : entry.name;
      final dir = Directory(entry.path).parent;
      var candidate =
          '${dir.path}${Platform.pathSeparator}${stem}_rotated.$outExt';
      var counter = 1;
      while (File(candidate).existsSync()) {
        candidate =
            '${dir.path}${Platform.pathSeparator}${stem}_rotated ($counter).$outExt';
        counter++;
      }
      await File(candidate).writeAsBytes(encoded, flush: true);
      if (widget.onSaved != null) {
        await widget.onSaved!();
      } else {
        await _fm?.refresh();
      }
      if (mounted) {
        AppSnackbar.showTop('Saved rotated copy', fmBasename(candidate),
            logHistory: false);
      }
    } catch (e) {
      if (mounted) {
        AppSnackbar.showTop('Rotate failed', '$e', logHistory: false);
      }
    } finally {
      if (mounted) setState(() => _savingRotation = false);
    }
  }

  Future<void> _deleteCurrent() async {
    final entry = _current;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Move to Trash?'),
        content: Text('${entry.name} will move to the CubicFiles trash.'),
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
    if (ok != true || !mounted) return;
    if (widget.onDeleted != null) {
      await widget.onDeleted!(entry.path);
    } else {
      await _fm?.deletePaths([entry.path]);
    }
    if (!mounted) return;
    setState(() {
      _rotations.remove(_index);
      _images.removeAt(_index);
      if (_index >= _images.length) {
        _index = _images.isEmpty ? 0 : _images.length - 1;
      }
    });
    if (_images.isEmpty) {
      Get.back();
      return;
    }
    _pageController.jumpToPage(_index);
    AppSnackbar.showTop('Moved to Trash', entry.name, logHistory: false);
  }

  Widget _page(FsEntry entry, int index) {
    final turns = _rotations[index] ?? 0;
    return GestureDetector(
      onTap: () => setState(() => _chromeVisible = !_chromeVisible),
      child: Container(
        color: Colors.black,
        alignment: Alignment.center,
        child: InteractiveViewer(
          minScale: 0.5,
          maxScale: 5,
          child: RotatedBox(
            quarterTurns: turns,
            child: Image.file(
              File(entry.path),
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.broken_image_rounded,
                      color: Colors.white54, size: 56),
                  const SizedBox(height: 10),
                  Text('Cannot preview this image',
                      style:
                          appFont(color: Colors.white70)),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _openExternal,
                    icon: const Icon(Icons.open_in_new_rounded),
                    label: const Text('Open in external app'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_images.isEmpty) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: Text('No images', style: TextStyle(color: Colors.white70)),
        ),
      );
    }
    final entry = _current;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          PageView.builder(
            controller: _pageController,
            itemCount: _images.length,
            onPageChanged: (i) => setState(() => _index = i),
            itemBuilder: (_, i) => _page(_images[i], i),
          ),
          if (_chromeVisible)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.75),
                        Colors.transparent,
                      ],
                    ),
                  ),
                  padding: const EdgeInsets.fromLTRB(4, 4, 4, 16),
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_back_rounded,
                            color: Colors.white),
                        onPressed: () => Get.back(),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(entry.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: appFont(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14)),
                            Text(
                              '${formatBytes(entry.sizeBytes)} · ${formatModified(entry.modified)} · ${_index + 1}/${_images.length}',
                              style: GoogleFonts.firaCode(
                                  color: Colors.white60, fontSize: 10.5),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Rotate',
                        icon: const Icon(LucideIcons.rotateCw,
                            color: Colors.white, size: 20),
                        onPressed: () => setState(() {
                          _rotations[_index] =
                              ((_rotations[_index] ?? 0) + 1) % 4;
                        }),
                      ),
                      IconButton(
                        tooltip: _slideshow ? 'Stop slideshow' : 'Slideshow',
                        icon: Icon(
                          _slideshow ? LucideIcons.pause : LucideIcons.play,
                          color: Colors.white,
                          size: 20,
                        ),
                        onPressed: _toggleSlideshow,
                      ),
                      IconButton(
                        tooltip: 'Share',
                        icon: const Icon(LucideIcons.share2,
                            color: Colors.white, size: 20),
                        onPressed: _share,
                      ),
                      PopupMenuButton<String>(
                        icon: const Icon(Icons.more_vert_rounded,
                            color: Colors.white),
                        onSelected: (value) {
                          if (value == 'external') {
                            _openExternal();
                          } else if (value == 'delete') {
                            _deleteCurrent();
                          } else if (value == 'save_rotated') {
                            _saveRotatedCopy();
                          }
                        },
                        itemBuilder: (_) => [
                          const PopupMenuItem(
                              value: 'external',
                              child: Text('Open in external app')),
                          PopupMenuItem(
                            value: 'save_rotated',
                            enabled: !_savingRotation,
                            child: Text(_savingRotation
                                ? 'Saving rotated copy…'
                                : 'Save rotated copy'),
                          ),
                          const PopupMenuItem(
                              value: 'delete',
                              child: Text('Move to Trash',
                                  style: TextStyle(color: Colors.redAccent))),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (_chromeVisible && _images.length > 1)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: SafeArea(
                child: SizedBox(
                  height: 62,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    itemCount: _images.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 6),
                    itemBuilder: (_, i) {
                      final selected = i == _index;
                      return GestureDetector(
                        onTap: () => _pageController.animateToPage(i,
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeInOut),
                        child: Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color:
                                  selected ? Colors.white : Colors.transparent,
                              width: 2,
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Image.file(
                            File(_images[i].path),
                            fit: BoxFit.cover,
                            cacheWidth: 120,
                            cacheHeight: 120,
                            errorBuilder: (_, __, ___) => const ColoredBox(
                              color: Colors.white12,
                              child: Icon(Icons.image_rounded,
                                  color: Colors.white38, size: 20),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Decodes, quarter-turn rotates and re-encodes an image off the UI
/// isolate (compute entry point). Returns null for unsupported input.
List<int>? _rotateAndEncode(({Uint8List bytes, int turns, String ext}) args) {
  final decoded = img.decodeImage(args.bytes);
  if (decoded == null) return null;
  final rotated = img.copyRotate(decoded, angle: args.turns * 90);
  return args.ext == 'png'
      ? img.encodePng(rotated)
      : img.encodeJpg(rotated, quality: 90);
}

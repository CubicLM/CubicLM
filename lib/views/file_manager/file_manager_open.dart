part of 'file_manager_view.dart';

extension _FileManagerOpen on _FileManagerViewState {
  Future<void> _openEntry(FsEntry entry) async {
    if (entry.isDir) {
      await c.openPath(entry.path);
      return;
    }
    await c.recordRecent(entry.path);
    if (c.shouldOpenInternally(entry)) {
      try {
        if (await _openInternal(entry)) return;
      } catch (_) {
        _toast('Built-in viewer failed — opening externally', entry.name);
      }
    }
    try {
      await c.openExternal(entry.path);
    } catch (_) {
      _toast('No app can open this file', entry.name);
    }
  }

  /// Same-kind siblings from the current listing (folder playlist).
  List<FsEntry> _playlistFor(FsEntry entry) {
    final list = c.visibleEntries
        .where((e) => !e.isDir && e.kind == entry.kind)
        .toList();
    if (list.any((e) => e.path == entry.path)) return list;
    return [entry, ...list.where((e) => e.path != entry.path)];
  }

  /// Open [entry] in the matching built-in viewer regardless of the
  /// per-type preference. Returns true when a viewer was opened.
  Future<bool> _openInternal(FsEntry entry) async {
    switch (entry.kind) {
      case FsKind.image:
        final list = _playlistFor(entry);
        final index = list.indexWhere((e) => e.path == entry.path);
        await Get.to(() => ImageGalleryViewer(
              images: list,
              initialIndex: index < 0 ? 0 : index,
              onDeleted: (p) async => c.deletePaths([p]),
              onExternal: (p) async => c.openExternal(p),
              onSaved: () async => c.refresh(),
            ));
        return true;
      case FsKind.video:
        final list = _playlistFor(entry);
        final index = list.indexWhere((e) => e.path == entry.path);
        await Get.to(() => VideoPlayerView(
              videos: list,
              initialIndex: index < 0 ? 0 : index,
              onExternal: (p) async => c.openExternal(p),
            ));
        return true;
      case FsKind.audio:
        final list = _playlistFor(entry);
        final index = list.indexWhere((e) => e.path == entry.path);
        final music = MusicPlayerService.ensureRegistered();
        await music.playFiles(list, index < 0 ? 0 : index);
        await Get.to(() => const MusicPlayerView());
        return true;
      case FsKind.document:
        if (entry.extension == 'pdf') {
          await Get.to(() => PdfFileViewer(entry: entry));
          return true;
        }
        if (isTextExtension(entry.extension)) {
          await Get.to(() => TextFileViewer(
                entry: entry,
                onSaved: () async => c.refresh(),
              ));
          return true;
        }
        return false;
      case FsKind.code:
        await Get.to(() => TextFileViewer(
              entry: entry,
              onSaved: () async => c.refresh(),
            ));
        return true;
      default:
        return false;
    }
  }

  Future<void> _showOpenWith(FsEntry entry) async {
    final internal = internalViewerSupported(entry);
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              dense: true,
              title: Text(entry.name,
                  maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                  '${kindLabel(entry.kind)} · ${formatBytes(entry.sizeBytes)}'),
            ),
            if (internal)
              ListTile(
                leading: const Icon(Icons.open_in_full_rounded),
                title: Text('Open in ${internalViewerName(entry)}'),
                subtitle: const Text('Built-in viewer'),
                onTap: () async {
                  Navigator.pop(ctx);
                  try {
                    if (!await _openInternal(entry)) {
                      await c.openExternal(entry.path);
                    }
                  } catch (_) {
                    _toast('Built-in viewer failed', entry.name);
                  }
                },
              ),
            ListTile(
              leading: const Icon(Icons.open_in_new_rounded),
              title: const Text('Open in external app'),
              subtitle: const Text('Let the system choose the app'),
              onTap: () async {
                Navigator.pop(ctx);
                try {
                  await c.openExternal(entry.path);
                } catch (_) {
                  _toast('No app can open this file', entry.name);
                }
              },
            ),
            ListTile(
              leading: const Icon(LucideIcons.share2, size: 20),
              title: const Text('Share'),
              onTap: () async {
                Navigator.pop(ctx);
                try {
                  await c.sharePaths([entry.path]);
                } catch (_) {
                  _toast('Path copied to clipboard', entry.path);
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _viewerSettingsDialog() async {
    Widget row(String title, String subtitle, RxBool pref,
        Future<void> Function(bool) apply) {
      return Obx(() => SwitchListTile(
            dense: true,
            title: Text(title),
            subtitle: Text(subtitle),
            value: pref.value,
            onChanged: (v) async => apply(v),
          ));
    }

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Built-in viewers'),
        content: SizedBox(
          width: 380,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Tap a file to open it here instead of jumping to another app. '
                  '“Open with…” in a file menu can still override per file.',
                ),
                row(
                    'Images',
                    'Gallery viewer with swipe + zoom',
                    c.openImagesInternally,
                    (v) => c.setOpenInternally(FsKind.image, v)),
                row(
                    'Videos',
                    'Player with playlist, speed, subtitles',
                    c.openVideosInternally,
                    (v) => c.setOpenInternally(FsKind.video, v)),
                row(
                    'Audio',
                    'Music player with queue and lyrics',
                    c.openAudioInternally,
                    (v) => c.setOpenInternally(FsKind.audio, v)),
                row('PDFs', 'Page viewer rendered inside CubicFiles',
                    c.openPdfsInternally, c.setOpenPdfInternally),
                row('Text & code', 'Reader with edit + save',
                    c.openTextInternally, c.setOpenTextInternally),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Done')),
        ],
      ),
    );
  }
}

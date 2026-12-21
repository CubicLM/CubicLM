part of 'file_manager_view.dart';

extension _FileManagerActions on _FileManagerViewState {
  Widget _entryMenu(FsEntry e) {
    return PopupMenuButton<String>(
      icon: const Icon(Icons.more_vert_rounded, size: 18),
      onSelected: (action) => _entryAction(action, e),
      itemBuilder: (_) => [
        const PopupMenuItem(value: 'open', child: Text('Open')),
        const PopupMenuItem(value: 'quicklook', child: Text('Quick look')),
        if (e.isDir)
          const PopupMenuItem(
              value: 'newtab', child: Text('Open in new tab')),
        if (!e.isDir)
          PopupMenuItem(
              value: 'openwith',
              child: Text(internalViewerSupported(e)
                  ? 'Open with…'
                  : 'Open with external app…')),
        const PopupMenuItem(value: 'share', child: Text('Share')),
        if (AiFileHelper.supports(e))
          const PopupMenuItem(
              value: 'ai_summarize', child: Text('Summarize with CubicLM')),
        if (AiFileHelper.supports(e))
          const PopupMenuItem(
              value: 'ai_translate', child: Text('Translate to English')),
        if (AiFileHelper.supportsAction(e, FileAiAction.explainCode))
          const PopupMenuItem(
              value: 'ai_explain', child: Text('Explain code with CubicLM')),
        if (e.kind == FsKind.image)
          const PopupMenuItem(
              value: 'ai_ocr', child: Text('Extract text (OCR)')),
        const PopupMenuItem(value: 'rename', child: Text('Rename')),
        const PopupMenuItem(value: 'copypath', child: Text('Copy path')),
        const PopupMenuItem(value: 'properties', child: Text('Properties')),
        if (!e.isDir && isExtractable(e.extension))
          const PopupMenuItem(value: 'extract', child: Text('Extract here')),
        if (!e.isDir && (e.extension == 'rar' || e.extension == '7z'))
          const PopupMenuItem(
              value: 'extract_anyway',
              child: Text('Extract (needs external app)')),
        const PopupMenuItem(value: 'bookmark', child: Text('Toggle bookmark')),
        const PopupMenuItem(
            value: 'delete',
            child: Text('Move to Trash',
                style: TextStyle(color: Colors.redAccent))),
      ],
    );
  }

  Future<void> _entryAction(String action, FsEntry e) async {
    switch (action) {
      case 'open':
        await _openEntry(e);
        break;
      case 'quicklook':
        await QuickLookSheet.show(context, e);
        break;
      case 'newtab':
        _openInNewTab(e.path);
        break;
      case 'openwith':
        await _showOpenWith(e);
        break;
      case 'share':
        try {
          await c.sharePaths([e.path]);
        } catch (_) {
          _toast('Path copied to clipboard', e.path);
        }
        break;
      case 'ai_summarize':
      case 'ai_translate':
      case 'ai_explain':
        final aiAction = switch (action) {
          'ai_translate' => FileAiAction.translate,
          'ai_explain' => FileAiAction.explainCode,
          _ => FileAiAction.summarize,
        };
        await Get.to(() => AiFileResultView(entry: e, action: aiAction));
        break;
      case 'ai_ocr':
        await Get.to(() => AiFileResultView(entry: e, imageOcr: true));
        break;
      case 'rename':
        await _renameDialog(e);
        break;
      case 'copypath':
        await Clipboard.setData(ClipboardData(text: e.path));
        _toast('Path copied', e.path);
        break;
      case 'properties':
        await _propertiesDialog(e);
        break;
      case 'extract':
        final err = await c.extractZip(e);
        _toast(err == null ? 'Extracted' : 'Extract failed', err ?? e.name);
        break;
      case 'extract_anyway':
        try {
          await c.openExternal(e.path);
        } catch (_) {
          _toast('No app can open this archive', e.name);
        }
        break;
      case 'bookmark':
        await c.toggleBookmark(e.path);
        break;
      case 'delete':
        await _deleteDialog([e.path]);
        break;
    }
  }

  // ── Bottom bar ────────────────────────────────────────────────────

  Widget _bottomBar(bool selecting) {
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          border: Border(
              top: BorderSide(color: Colors.grey.withValues(alpha: 0.2))),
        ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: selecting
                ? [
                    Text('${c.selected.length} selected',
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 12, fontWeight: FontWeight.w700)),
                    _barButton('Copy', Icons.copy_rounded,
                        () => c.setClipboard(false)),
                    _barButton('Move', Icons.drive_file_move_rounded,
                        () => c.setClipboard(true)),
                    _barButton('Share', LucideIcons.share2, () async {
                      try {
                        await c.sharePaths(c.selected.toList());
                      } catch (_) {
                        _toast('Paths copied to clipboard');
                      }
                    }),
                    _barButton('Zip', LucideIcons.folderArchive, _zipDialog),
                    _barButton('Rename', LucideIcons.pencil, () {
                      BatchRenameDialog.show(
                        context,
                        paths: c.selected.toList(),
                        onRenamed: () => c.refresh(),
                      );
                    }),
                    _barButton('Trash', LucideIcons.trash2,
                        () => _deleteDialog(c.selected.toList())),
                    _barButton('Select all', Icons.select_all_rounded,
                        c.selectAllVisible),
                    _barButton('Clear', Icons.close_rounded, c.selected.clear),
                  ]
                : [
                    _barButton(
                        'New folder',
                        Icons.create_new_folder_rounded,
                        () => _nameDialog('New folder', 'Folder name',
                            (name) => c.createFolder(name))),
                    _barButton(
                        'New file',
                        LucideIcons.filePlus2,
                        () => _nameDialog('New file', 'notes.txt',
                            (name) => c.createFile(name, ''))),
                    if (c.clipboard.isNotEmpty)
                      _barButton(
                          'Paste (${c.clipboard.length})', Icons.paste_rounded,
                          () async {
                        final err = await c.pasteClipboard();
                        if (err != null) _toast('Paste', err);
                      }),
                    _barButton('Select all', Icons.select_all_rounded,
                        c.selectAllVisible),
                    _barButton('Up', Icons.arrow_upward_rounded, c.goUp),
                  ],
          ),
        ),
      ),
    );
  }

  Widget _barButton(String label, IconData icon, VoidCallback onTap) {
    return TextButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 17),
      label: Text(label, style: const TextStyle(fontSize: 12)),
    );
  }
}

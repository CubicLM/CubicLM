part of 'datasheet_home_view.dart';

extension _DataSheetTree on _DataSheetHomeViewState {
  Widget _emptyState(BuildContext context, bool isDark) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Dt.accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(4),
              ),
              child:
                  const Icon(LucideIcons.tableProperties, size: 44),
            ),
            const SizedBox(height: 16),
            Text('Your personal sheets',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text(
                'Spreadsheets with formulas, cell locks and per-cell copy. '
                'Stored on this device — yours alone.',
                textAlign: TextAlign.center,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    height: 1.5,
                    color: Theme.of(context).hintColor)),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () => _newSheet(context),
              icon: const Icon(LucideIcons.plus, size: 18),
              label: const Text('New spreadsheet'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _folderNode(Folder folder, int depth, bool isDark) {
    final c = datasheetController();
    final open = _expanded.contains(folder.id);
    final kids = c.childFolders(folder.id);
    final docs = c.filesIn(folder.id);
    return Column(children: [
      InkWell(
        onTap: () => _applyState(() {
          open ? _expanded.remove(folder.id) : _expanded.add(folder.id);
        }),
        onLongPress: () => _folderMenu(folder),
        borderRadius: BorderRadius.circular(4),
        child: Padding(
          padding: EdgeInsets.fromLTRB(12.0 + depth * 16, 10, 12, 10),
          child: Row(children: [
            Icon(open ? LucideIcons.chevronDown : LucideIcons.chevronRight,
                size: 16, color: Theme.of(context).hintColor),
            const SizedBox(width: 6),
            const Icon(LucideIcons.folder, size: 18, color: Dt.accent),
            const SizedBox(width: 10),
            Expanded(
              child: Text(folder.name,
                  style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w700, fontSize: 14)),
            ),
            Text('${docs.length}',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 11, color: Theme.of(context).hintColor)),
          ]),
        ),
      ),
      if (open) ...[
        for (final k in kids) _folderNode(k, depth + 1, isDark),
        for (final d in docs)
          Padding(
            padding: EdgeInsets.only(left: 16.0 + depth * 16),
            child: _fileRow(d, isDark),
          ),
      ],
    ]);
  }

  Widget _fileRow(SmartFile file, bool isDark) {
    return InkWell(
      onTap: () => _openFile(file),
      onLongPress: () => _fileMenu(file),
      borderRadius: BorderRadius.circular(4),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: _fileColor(file.type).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Icon(_fileIcon(file.type),
                size: 18, color: _fileColor(file.type)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Flexible(
                    child: Text(file.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                            fontWeight: FontWeight.w700, fontSize: 14)),
                  ),
                  if (file.isFavorite)
                    const Padding(
                      padding: EdgeInsets.only(left: 6),
                      child: Icon(LucideIcons.star,
                          size: 13, color: Colors.amber),
                    ),
                  if (file.isPinned)
                    const Padding(
                      padding: EdgeInsets.only(left: 4),
                      child: Icon(LucideIcons.pin,
                          size: 13, color: Colors.cyan),
                    ),
                ]),
                Text(_fileSubtitle(file),
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 11,
                        color: Theme.of(context).hintColor)),
              ],
            ),
          ),
          const Icon(LucideIcons.chevronRight,
              size: 16, color: Colors.grey),
        ]),
      ),
    );
  }

  IconData _fileIcon(WorkspaceType type) {
    switch (type) {
      case WorkspaceType.spreadsheet:
        return LucideIcons.tableProperties;
      case WorkspaceType.document:
        return LucideIcons.fileText;
      case WorkspaceType.hybrid:
        return LucideIcons.layoutGrid;
    }
  }

  Color _fileColor(WorkspaceType type) {
    switch (type) {
      case WorkspaceType.spreadsheet:
        return const Color(0xFF10B981);
      case WorkspaceType.document:
        return Colors.cyan;
      case WorkspaceType.hybrid:
        return Colors.orange;
    }
  }

  String _fileSubtitle(SmartFile f) {
    switch (f.type) {
      case WorkspaceType.document:
        final n = f.docBlocks?.length ?? 0;
        return '$n block${n == 1 ? '' : 's'}';
      case WorkspaceType.hybrid:
        final n = f.hybridBlocks?.length ?? 0;
        return '$n component${n == 1 ? '' : 's'}';
      case WorkspaceType.spreadsheet:
        break;
    }
    final n = f.sheets?.length ?? 0;
    var cells = 0;
    for (final s in f.sheets ?? const <SheetData>[]) {
      cells += s.cells.length;
    }
    return '$n sheet${n == 1 ? '' : 's'} · $cells cells';
  }

}

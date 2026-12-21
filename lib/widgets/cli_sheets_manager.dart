part of 'cli_sheets.dart';

/// Entry point from the terminal strip header.
void showCliManagerSheet(BuildContext context) {
  final c = Get.find<AgentController>();
  final mgr = Get.find<CliManagerService>();
  // Refresh statuses live whenever the sheet opens (never stale Ready).
  unawaited(mgr.verifyAll());
  showAppBottomSheet(
    context,
    builder: (sheetCtx) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          AppSheetHeader(
              title: 'Installed CLI Tools',
              onClose: () => Navigator.pop(sheetCtx)),
          Flexible(
            child: Obx(() {
              // Tracked reads: rows show live install status, so the
              // scope must observe something (empty Obx throws).
              mgr.liveStatus.length;
              mgr.installed.length;
              mgr.versions.length;
              const items = kCliCatalog;
              return ListView.separated(
                shrinkWrap: true,
                itemCount: items.length + 1,
                separatorBuilder: (_, __) => const SizedBox(height: 6),
                itemBuilder: (_, i) {
                  if (i == items.length) {
                    return _storageFooter(sheetCtx, mgr);
                  }
                  return _cliRow(context, sheetCtx, c, mgr, items[i]);
                },
              );
            }),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: Dt.accent),
              icon: const Icon(LucideIcons.plus, size: 18),
              label: const Text('Install CLI'),
              onPressed: () {
                Navigator.pop(sheetCtx);
                showCliCatalogSheet(context);
              },
            ),
          ),
        ]),
      ),
    ),
  );
}

Widget _cliRow(BuildContext context, BuildContext sheetCtx,
    AgentController c, CliManagerService mgr, CliManifest m) {
  final st = mgr.statusOf(m);
  final ver = mgr.versions[m.id] ?? '';
  final launchable = cliIsLaunchable(st);
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: Theme.of(sheetCtx).cardColor,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(
          color: Theme.of(sheetCtx).brightness == Brightness.dark
              ? Colors.white.withValues(alpha: 0.07)
              : Dt.hairline),
    ),
    child: Row(children: [
      Container(
          width: 9,
          height: 9,
          decoration:
              BoxDecoration(shape: BoxShape.circle, color: _statusColor(st))),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(m.displayName,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 14, fontWeight: FontWeight.w700)),
              Text(
                  ver.isNotEmpty ? '$ver · ${cliStatusLabel(st)}' : cliStatusLabel(st),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 11.5,
                      color: Theme.of(sheetCtx).hintColor)),
            ]),
      ),
      if (launchable)
        TextButton(
          onPressed: () {
            Navigator.pop(sheetCtx);
            c.openCli(m.id);
          },
          child: const Text('Open'),
        ),
      // Unhealthy states get an inline Fix shortcut (§13) — full
      // actions stay in the detail sheet to keep cards clean (§5).
      if (!launchable &&
          (st == CliStatus.runtimeMissing ||
              st == CliStatus.binaryMissing ||
              st == CliStatus.broken ||
              st == CliStatus.error))
        TextButton(
          onPressed: () {
            Navigator.pop(sheetCtx);
            showCliDetailSheet(context, m);
          },
          child: Text('Fix',
              style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.w700, color: AppColors.error)),
        ),
      IconButton(
        tooltip: 'More actions',
        icon: const Icon(LucideIcons.moreVertical, size: 18),
        onPressed: () {
          Navigator.pop(sheetCtx);
          showCliDetailSheet(context, m);
        },
      ),
    ]),
  );
}

Widget _storageFooter(BuildContext sheetCtx, CliManagerService mgr) {
  return FutureBuilder<CliStorageInfo>(
    future: mgr.storageInfo(),
    builder: (_, snap) {
      final info = snap.data;
      final txt = info == null
          ? 'CLI storage: …'
          : 'CLI storage: ${_fmtBytes(info.cliBytes)} · cache ${_fmtBytes(info.cacheBytes)}';
      return Row(children: [
        Expanded(
          child: Text(txt,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 11.5,
                  color: Theme.of(sheetCtx).hintColor)),
        ),
        TextButton(
          onPressed: () async {
            final ok = await Get.dialog<bool>(AlertDialog(
              title: const Text('Clear npm cache?'),
              content: const Text(
                  'Only the download cache is removed. Installed CLIs and runtimes stay.'),
              actions: [
                TextButton(
                    onPressed: () => Get.back(result: false),
                    child: const Text('Cancel')),
                FilledButton(
                    onPressed: () => Get.back(result: true),
                    child: const Text('Clear')),
              ],
            ));
            if (ok != true) return;
            try {
              final msg = await mgr.clearNpmCache();
              AppSnackbar.showTop('Storage', msg, logHistory: false);
            } catch (e) {
              AppSnackbar.showTop('Cache clear failed', '$e',
                  logHistory: false);
            }
          },
          child: const Text('Clear cache'),
        ),
      ]);
    },
  );
}

String _fmtBytes(int b) {
  if (b < 1024) return '$b B';
  if (b < 1024 * 1024) return '${(b / 1024).toStringAsFixed(1)} KB';
  return '${(b / (1024 * 1024)).toStringAsFixed(1)} MB';
}

// ── Install catalog ──


part of 'cli_sheets.dart';

void showCliDetailSheet(BuildContext context, CliManifest m) {
  final c = Get.find<AgentController>();
  final mgr = Get.find<CliManagerService>();
  showAppBottomSheet(
    context,
    builder: (sheetCtx) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          AppSheetHeader(
              title: m.displayName,
              onClose: () => Navigator.pop(sheetCtx)),
          Flexible(
            child: Obx(() {
              final st = mgr.statusOf(m);
              final ver = mgr.versions[m.id] ?? '';
              final latest = mgr.latestVersions[m.id] ?? '';
              final entry = mgr.installed
                  .firstWhereOrNull((e) => e.manifestId == m.id);
              return ListView(shrinkWrap: true, children: [
                _detailRow('Version', ver.isEmpty ? '—' : ver),
                if (latest.isNotEmpty && latest != ver)
                  _detailRow('Latest', latest,
                      color: const Color(0xFF4ADE80)),
                _detailRow('Status', cliStatusLabel(st),
                    color: _statusColor(st)),
                _detailRow('Runtime', m.runtime),
                _detailRow(
                    'Location',
                    entry == null
                        ? (m.provider == CliProviderKind.system
                            ? 'System'
                            : '—')
                        : 'Managed by CubicLM'),
                if (entry != null)
                  _detailRow('Installed', _fmtDate(entry.installedAtMs)),
                if (m.platformNote.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(m.platformNote,
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 12.5,
                            color: Theme.of(sheetCtx).hintColor)),
                  ),
                if (m.authNote.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(m.authNote,
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 12.5,
                            color: Theme.of(sheetCtx).hintColor)),
                  ),
                const SizedBox(height: 12),
                if (cliIsLaunchable(st))
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                          backgroundColor: Dt.accent),
                      onPressed: () {
                        Navigator.pop(sheetCtx);
                        c.openCli(m.id);
                      },
                      child: const Text('Open'),
                    ),
                  ),
                const SizedBox(height: 8),
                _detailAction(
                  icon: LucideIcons.checkCircle2,
                  label: 'Verify installation',
                  busy: mgr.busyIds.contains(m.id),
                  onTap: () async {
                    final s = await mgr.verify(m);
                    AppSnackbar.showTop(m.displayName,
                        'Status: ${cliStatusLabel(s)}',
                        logHistory: false);
                  },
                ),
                if (m.provider == CliProviderKind.npm &&
                    mgr.isRegistered(m.id)) ...[
                  _detailAction(
                    icon: LucideIcons.arrowUpCircle,
                    label: 'Update to latest',
                    busy: mgr.busyIds.contains(m.id),
                    onTap: () {
                      Navigator.pop(sheetCtx);
                      showCliOpSheet(context, m,
                          title: 'Update ${m.displayName}',
                          runner: (onStep, onLog, isCancelled) async {
                        await mgr.update(m,
                            onStep: onStep,
                            onLog: onLog,
                            isCancelled: isCancelled);
                        return mgr.versions[m.id];
                      });
                    },
                  ),
                  _detailAction(
                    icon: LucideIcons.wrench,
                    label: 'Repair installation',
                    busy: mgr.busyIds.contains(m.id),
                    onTap: () {
                      Navigator.pop(sheetCtx);
                      showCliOpSheet(context, m,
                          title: 'Repair ${m.displayName}',
                          runner: (onStep, onLog, isCancelled) async {
                        await mgr.repair(m,
                            onStep: onStep,
                            onLog: onLog,
                            isCancelled: isCancelled);
                        return mgr.versions[m.id];
                      });
                    },
                  ),
                  _detailAction(
                    icon: LucideIcons.trash2,
                    label: 'Uninstall',
                    destructive: true,
                    busy: mgr.busyIds.contains(m.id),
                    onTap: () async {
                      final ok = await Get.dialog<bool>(AlertDialog(
                        title: Text('Uninstall ${m.displayName}?'),
                        content: const Text(
                            'This removes the CLI and its managed installation files.\n\nYour project files will NOT be deleted.'),
                        actions: [
                          TextButton(
                              onPressed: () =>
                                  Get.back(result: false),
                              child: const Text('Cancel')),
                          FilledButton(
                            style: FilledButton.styleFrom(
                                backgroundColor: AppColors.error),
                            onPressed: () =>
                                Get.back(result: true),
                            child: const Text('Uninstall'),
                          ),
                        ],
                      ));
                      if (ok != true || !sheetCtx.mounted) return;
                      Navigator.pop(sheetCtx);
                      try {
                        await mgr.uninstall(m);
                        AppSnackbar.showTop(
                            '✓ ${m.displayName} removed', '',
                            logHistory: false);
                      } catch (e) {
                        AppSnackbar.showTop(
                            'Uninstall failed', '$e',
                            logHistory: false);
                      }
                    },
                  ),
                ],
              ]);
            }),
          ),
        ]),
      ),
    ),
  );
}

Widget _detailRow(String k, String v, {Color? color}) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(children: [
      SizedBox(
        width: 90,
        child: Text(k,
            style: GoogleFonts.plusJakartaSans(
                fontSize: 12.5, color: Dt.textSecondary)),
      ),
      Expanded(
        child: Text(v,
            style: GoogleFonts.plusJakartaSans(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: color)),
      ),
    ]),
  );
}

Widget _detailAction({
  required IconData icon,
  required String label,
  required VoidCallback onTap,
  bool busy = false,
  bool destructive = false,
}) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 3),
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: busy ? null : onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding:
              const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
          child: Row(children: [
            Icon(icon,
                size: 20,
                color: destructive ? AppColors.error : Dt.textPrimary),
            const SizedBox(width: 12),
            Expanded(
              child: Text(label,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: destructive ? AppColors.error : null)),
            ),
            if (busy)
              const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2)),
          ]),
        ),
      ),
    ),
  );
}

String _fmtDate(int ms) {
  if (ms <= 0) return '—';
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

// ── Recent commands ──


part of 'cli_sheets.dart';

void showCliCatalogSheet(BuildContext context) {
  final mgr = Get.find<CliManagerService>();
  showAppBottomSheet(
    context,
    builder: (sheetCtx) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          AppSheetHeader(
              title: 'Install CLI',
              onClose: () => Navigator.pop(sheetCtx)),
          Flexible(
            child: Obx(() {
              // Tracked reads: catalog rows reflect install state
              // (empty Obx throws "improper use of GetX").
              mgr.liveStatus.length;
              mgr.installed.length;
              final groups = <String, List<CliManifest>>{};
              for (final m in kCliCatalog) {
                if (m.provider != CliProviderKind.npm) continue;
                groups.putIfAbsent(m.category, () => []).add(m);
              }
              return ListView(
                shrinkWrap: true,
                children: [
                  for (final cat in groups.keys) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
                      child: Text(cat,
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: Theme.of(sheetCtx).hintColor)),
                    ),
                    for (final m in groups[cat]!)
                      _catalogRow(context, sheetCtx, mgr, m),
                  ],
                ],
              );
            }),
          ),
        ]),
      ),
    ),
  );
}

Widget _catalogRow(BuildContext context, BuildContext sheetCtx,
    CliManagerService mgr, CliManifest m) {
  final registered = mgr.isRegistered(m.id);
  final installing = mgr.installingId.value == m.id;
  final st = mgr.statusOf(m);
  return Container(
    margin: const EdgeInsets.only(bottom: 6),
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
      Expanded(
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(m.displayName,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 14, fontWeight: FontWeight.w700)),
          Text(m.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 11.5,
                  color: Theme.of(sheetCtx).hintColor)),
          const SizedBox(height: 2),
          Text('Runtime: ${m.runtime}${m.minNodeMajor > 0 ? ' ${m.minNodeMajor}+' : ''}',
              style: GoogleFonts.firaCode(
                  fontSize: 10.5,
                  color: Theme.of(sheetCtx).hintColor)),
        ]),
      ),
      const SizedBox(width: 8),
      if (registered)
        Text(cliStatusLabel(st),
            style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: _statusColor(st)))
      else if (installing)
        const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2))
      else
        FilledButton(
          style: FilledButton.styleFrom(
              backgroundColor: Dt.accent,
              visualDensity: VisualDensity.compact),
          onPressed: () {
            Navigator.pop(sheetCtx);
            showCliOpSheet(context, m,
                title: 'Install ${m.displayName}',
                runner: (onStep, onLog, isCancelled) async {
              await mgr.install(m,
                  onStep: onStep, onLog: onLog, isCancelled: isCancelled);
              return mgr.versions[m.id];
            });
          },
          child: const Text('Install'),
        ),
    ]),
  );
}

// ── Install / update / repair flow ──

typedef CliOpRunner = Future<String?> Function(
    CliStepFn onStep, void Function(String) onLog, bool Function() isCancelled);

/// Operation sheet with REAL step progress (never faked): each step flips
/// to ✓/✗ only when the underlying operation actually finishes/fails.
void showCliOpSheet(BuildContext context, CliManifest m,
    {required String title, required CliOpRunner runner}) {
  showAppBottomSheet(
    context,
    builder: (sheetCtx) => _CliOpSheet(
      manifest: m,
      title: title,
      runner: runner,
    ),
  );
}


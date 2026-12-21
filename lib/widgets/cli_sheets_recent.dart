part of 'cli_sheets.dart';

void showRecentCommandsSheet(
    BuildContext context, void Function(String cmd) onPick) {
  final mgr = Get.find<CliManagerService>();
  showAppBottomSheet(
    context,
    builder: (sheetCtx) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          AppSheetHeader(
              title: 'Recent commands',
              onClose: () => Navigator.pop(sheetCtx)),
          Flexible(
            child: Obx(() => mgr.recentCommands.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text('No commands yet.',
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 13,
                            color:
                                Theme.of(sheetCtx).hintColor)),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    itemCount: mgr.recentCommands.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: 4),
                    itemBuilder: (_, i) {
                      final cmd = mgr.recentCommands[i];
                      return ListTile(
                        dense: true,
                        shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(10)),
                        title: Text(cmd,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.firaCode(
                                fontSize: 12.5)),
                        trailing: const Icon(
                            LucideIcons.cornerUpLeft,
                            size: 16),
                        onTap: () {
                          Navigator.pop(sheetCtx);
                          onPick(cmd);
                        },
                      );
                    },
                  )),
          ),
        ]),
      ),
    ),
  );
}

// ── Terminal-detected CLI ──

void showCliDetectedDialog(CliManifest m, String version) {
  final mgr = Get.find<CliManagerService>();
  Get.dialog(AlertDialog(
    title: const Text('New CLI detected'),
    content: Text(
        '${m.displayName}${version.isNotEmpty ? ' $version' : ''} is now available from the terminal.\n\nAdd to Installed CLI Tools?'),
    actions: [
      TextButton(
          onPressed: () => Get.back(), child: const Text('Ignore')),
      FilledButton(
        onPressed: () async {
          Get.back();
          await mgr.registerDetected();
          AppSnackbar.showTop(
              '✓ ${m.displayName} added', 'Status: Ready',
              logHistory: false);
        },
        child: const Text('Add'),
      ),
    ],
  ));
}

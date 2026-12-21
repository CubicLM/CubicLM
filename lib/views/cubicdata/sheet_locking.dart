part of 'sheet_view.dart';

extension _SheetLocking on _SheetEditorViewState {
  void _lockFlow(SmartFile f, SheetData sheet, String addr) {
    var level = LockLevel.soft;
    final pwCtrl = TextEditingController();
    Get.dialog(
      AlertDialog(
        title: Text('Lock $addr'),
        content: StatefulBuilder(
          builder: (ctx, setState) => SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                RadioGroup<LockLevel>(
                  groupValue: level,
                  onChanged: (v) =>
                      setState(() => level = v ?? LockLevel.soft),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final l in [
                        LockLevel.soft,
                        LockLevel.protected,
                        LockLevel.vault,
                        LockLevel.permanent
                      ])
                        RadioListTile<LockLevel>(
                          dense: true,
                          value: l,
                          title: Text(_lockLabel(l),
                              style:
                                  const TextStyle(fontSize: 14)),
                          subtitle: Text(_lockHint(l),
                              style:
                                  const TextStyle(fontSize: 11)),
                        ),
                    ],
                  ),
                ),
                if (level == LockLevel.vault)
                  TextField(
                    controller: pwCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                        labelText: 'Password', isDense: true),
                  ),
                if (level == LockLevel.permanent)
                  const Text(
                      'Permanent locks need the word RESTORE to ever unlock.',
                      style: TextStyle(fontSize: 12)),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Get.back(), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              if (level == LockLevel.vault && pwCtrl.text.isEmpty) {
                Get.snackbar('Password needed',
                    'Vault locks require a password.',
                    snackPosition: SnackPosition.BOTTOM);
                return;
              }
              final cell =
                  sheet.cells.putIfAbsent(addr, () => CellData());
              cell.lockLevel = level;
              cell.lockPassword =
                  level == LockLevel.vault ? pwCtrl.text : null;
              _c.saveFile(f, detail: 'Locked $addr');
              _c.log('lock', 'Locked $addr (${_lockLabel(level)})',
                  fileId: f.id, fileName: f.name);
              Get.back();
            },
            child: const Text('Lock'),
          ),
        ],
      ),
    );
  }

  void _unlockFlow(
      SmartFile f, SheetData sheet, String addr, CellData cell) {
    void doUnlock() {
      cell.lockLevel = LockLevel.none;
      cell.lockPassword = null;
      _c.saveFile(f, detail: 'Unlocked $addr');
      _c.log('unlock', 'Unlocked $addr',
          fileId: f.id, fileName: f.name);
    }

    switch (cell.lockLevel) {
      case LockLevel.none:
        return;
      case LockLevel.soft:
        doUnlock();
        return;
      case LockLevel.protected:
        Get.dialog(AlertDialog(
          title: Text('Unlock $addr?'),
          content: const Text(
              'This cell is protected. Unlocking allows edits again.'),
          actions: [
            TextButton(
                onPressed: () => Get.back(),
                child: const Text('Keep locked')),
            FilledButton(
                onPressed: () {
                  Get.back();
                  doUnlock();
                },
                child: const Text('Unlock')),
          ],
        ));
        return;
      case LockLevel.vault:
        final pwCtrl = TextEditingController();
        Get.dialog(AlertDialog(
          title: Text('Unlock $addr'),
          content: TextField(
            controller: pwCtrl,
            obscureText: true,
            autofocus: true,
            decoration:
                const InputDecoration(labelText: 'Password', isDense: true),
          ),
          actions: [
            TextButton(
                onPressed: () => Get.back(),
                child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                if (pwCtrl.text == cell.lockPassword) {
                  Get.back();
                  doUnlock();
                } else {
                  Get.snackbar('Wrong password', 'Try again.',
                      snackPosition: SnackPosition.BOTTOM);
                }
              },
              child: const Text('Unlock'),
            ),
          ],
        ));
        return;
      case LockLevel.permanent:
        final phraseCtrl = TextEditingController();
        Get.dialog(AlertDialog(
          title: Text('Unlock $addr'),
          content: const Text(
              'Permanent locks need recovery: type RESTORE to unlock.'),
          actions: [
            TextButton(
                onPressed: () => Get.back(),
                child: const Text('Cancel')),
          ],
        ));
        // Phrase input lives in the same dialog via a second step.
        Get.dialog(AlertDialog(
          title: const Text('Type RESTORE'),
          content: TextField(
            controller: phraseCtrl,
            autofocus: true,
            decoration:
                const InputDecoration(labelText: 'Recovery phrase'),
            onSubmitted: (v) {
              if (v.trim() == 'RESTORE') {
                Get.back();
                doUnlock();
              } else {
                Get.snackbar('No match', 'Type RESTORE exactly.',
                    snackPosition: SnackPosition.BOTTOM);
              }
            },
          ),
          actions: [
            FilledButton(
              onPressed: () {
                if (phraseCtrl.text.trim() == 'RESTORE') {
                  Get.back();
                  doUnlock();
                } else {
                  Get.snackbar('No match', 'Type RESTORE exactly.',
                      snackPosition: SnackPosition.BOTTOM);
                }
              },
              child: const Text('Recover'),
            ),
          ],
        ));
        return;
    }
  }

  String _lockLabel(LockLevel l) {
    switch (l) {
      case LockLevel.none:
        return 'No lock';
      case LockLevel.soft:
        return 'Soft — one tap to unlock';
      case LockLevel.protected:
        return 'Protected — confirm to unlock';
      case LockLevel.vault:
        return 'Vault — password to unlock';
      case LockLevel.permanent:
        return 'Permanent — RESTORE phrase to unlock';
    }
  }

  String _lockHint(LockLevel l) {
    switch (l) {
      case LockLevel.none:
        return 'Editable by anyone';
      case LockLevel.soft:
        return 'Prevents accidental edits';
      case LockLevel.protected:
        return 'Asks before unlocking';
      case LockLevel.vault:
        return 'Only you, with the password';
      case LockLevel.permanent:
        return 'Strongest — recovery only';
    }
  }
}

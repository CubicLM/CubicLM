part of '../file_manager_controller.dart';

extension FileManagerPrefs on FileManagerController {
  /// Persist a preference without blocking the UI action.
  void _savePref(String key, Object? value) {
    unawaited(_hive?.setSetting(key, value) ?? Future<void>.value());
  }

  /// Sort + visibility preferences (persisted across restarts,
  /// unlike the in-memory defaults above).
  void setSortField(FsSortField field) {
    sortField.value = field;
    _savePref(FileManagerController._kSortField, field.name);
  }

  void toggleSortDesc() {
    sortDesc.value = !sortDesc.value;
    _savePref(FileManagerController._kSortDesc, sortDesc.value);
  }

  void setShowHidden(bool value) {
    showHidden.value = value;
    _savePref(FileManagerController._kShowHidden, value);
  }

  Future<void> setOpenInternally(FsKind kind, bool value) async {
    switch (kind) {
      case FsKind.image:
        openImagesInternally.value = value;
        await _hive?.setSetting('$FileManagerController._kPrefPrefix${kind.name}', value);
      case FsKind.video:
        openVideosInternally.value = value;
        await _hive?.setSetting('$FileManagerController._kPrefPrefix${kind.name}', value);
      case FsKind.audio:
        openAudioInternally.value = value;
        await _hive?.setSetting('$FileManagerController._kPrefPrefix${kind.name}', value);
      case FsKind.document:
        // Documents split into PDF vs text below.
        openPdfsInternally.value = value;
        openTextInternally.value = value;
        await _hive?.setSetting('fm_open_internal_pdf', value);
        await _hive?.setSetting('fm_open_internal_text', value);
      default:
        break;
    }
  }

  Future<void> setOpenPdfInternally(bool value) async {
    openPdfsInternally.value = value;
    await _hive?.setSetting('fm_open_internal_pdf', value);
  }

  Future<void> setOpenTextInternally(bool value) async {
    openTextInternally.value = value;
    await _hive?.setSetting('fm_open_internal_text', value);
  }

  bool internalEnabledFor(FsEntry e) {
    switch (e.kind) {
      case FsKind.image:
        return openImagesInternally.value;
      case FsKind.video:
        return openVideosInternally.value;
      case FsKind.audio:
        return openAudioInternally.value;
      case FsKind.document:
        return e.extension == 'pdf'
            ? openPdfsInternally.value
            : openTextInternally.value;
      case FsKind.code:
        return openTextInternally.value;
      default:
        return false;
    }
  }

  bool shouldOpenInternally(FsEntry e) =>
      internalViewerSupported(e) && internalEnabledFor(e);

  // ── Operation progress ─────────────────────────────────────────────

  void _beginOperation(String title, {int totalBytes = 0}) {
    _opCancelled = false;
    _opTotalBytes = totalBytes;
    _opCopiedBytes = 0;
    opTitle.value = title;
    opDetail.value = totalBytes > 0 ? '0 / ${formatBytes(totalBytes)}' : '';
    opProgress.value = 0;
    opBusy.value = true;
  }

  void _endOperation() {
    opBusy.value = false;
    opProgress.value = 0;
    opDetail.value = '';
    _opTotalBytes = 0;
    _opCopiedBytes = 0;
  }

  void cancelOperation() {
    _opCancelled = true;
  }

  void reportOperationBytes(int delta) {
    if (delta <= 0) return;
    _opCopiedBytes += delta;
    if (_opTotalBytes > 0) {
      opProgress.value = (_opCopiedBytes / _opTotalBytes).clamp(0.0, 1.0);
      opDetail.value =
          '${formatBytes(_opCopiedBytes)} / ${formatBytes(_opTotalBytes)}';
    }
  }

  void reportOperationFraction(double fraction, {String? detail}) {
    opProgress.value = fraction.clamp(0.0, 1.0);
    if (detail != null) opDetail.value = detail;
  }

  // ── Roots / home ───────────────────────────────────────────────────

}

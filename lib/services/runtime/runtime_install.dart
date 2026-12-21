part of 'runtime_installer.dart';

extension RuntimeInstallQueue on RuntimeInstaller {
  /// Install [id] (all its bundles in order). When another install is
  /// running, [id] is queued FIFO and null is returned immediately —
  /// the queue drains in the background. Returns an error string only
  /// for immediate validation failures; per-stack errors land in
  /// [statuses] when their turn runs. Never throws.
  Future<String?> install(ToolchainId id) async {
    if (kIsWeb) return 'Toolchain install needs Android or desktop.';
    final stack = ToolchainCatalog.stackOf(id);
    if (!stack.available) {
      return 'This stack is not published yet — coming soon.';
    }
    final blocks = await preflight(id);
    if (blocks.isNotEmpty) return blocks.join('\n');
    if (_processing || busy.value) {
      if (!_queue.contains(id) && _current != id) {
        _queue.add(id);
        _set(id,
            state: ToolchainState.queued, line: 'Queued — waiting…');
      }
      return null;
    }
    return _runQueue(id);
  }

  Future<String?> _runQueue(ToolchainId first) async {
    _processing = true;
    busy.value = true;
    _cancelRequested = false;
    await _setKeepAlive(true);
    String? lastErr;
    try {
      ToolchainId? cur = first;
      while (cur != null) {
        _current = cur;
        lastErr = await _installOne(cur);
        cur = _queue.isEmpty ? null : _queue.removeAt(0);
        if (cur != null) _cancelRequested = false;
      }
      return lastErr;
    } finally {
      _processing = false;
      _current = null;
      busy.value = false;
      await _setKeepAlive(false);
    }
  }

  /// Remove [id] from the pending queue (no-op if not queued).
  void dequeue(ToolchainId id) {
    if (_queue.remove(id)) {
      _set(id, state: ToolchainState.notInstalled, line: 'Cancelled.');
    }
  }

  Future<String?> _installOne(ToolchainId id) async {
    final stack = ToolchainCatalog.stackOf(id);
    _cancelRequested = false;
    _rtLog('runtime install ${id.name} started');
    try {
      for (final bundle in stack.bundles) {
        final err = await _installBundle(id, bundle);
        if (err != null) {
          _set(id, state: ToolchainState.failed, error: err);
          _rtLog('runtime install ${id.name} failed', warn: true, details: err);
          return err;
        }
        if (_cancelRequested) {
          _set(id, state: ToolchainState.notInstalled, line: 'Cancelled.');
          AppLogService.trailAction('runtime install ${id.name} cancelled');
          return 'Cancelled.';
        }
      }
      await _writeMarker(id, stack.bundles.map((b) => b.version).join(','));
      if (id == ToolchainId.android) await repairAndroidTools();
      await _persistInstalled();
      _set(id, state: ToolchainState.ready, fraction: 1, line: 'Ready.');
      AppLogService.trailAction('runtime install ${id.name} ready');
      await _refreshSandbox();
      return null;
    } catch (e) {
      _set(id, state: ToolchainState.failed, error: '$e');
      return '$e';
    }
  }

  /// Cancel the in-flight install and clear the pending queue
  /// (checked between bundles/chunks).
  void cancel() {
    _cancelRequested = true;
    for (final id in _queue) {
      _set(id, state: ToolchainState.notInstalled, line: 'Cancelled.');
    }
    _queue.clear();
  }

}

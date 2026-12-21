part of 'file_manager_view.dart';

extension _FileManagerTabs on _FileManagerViewState {
  String _newTabId() =>
      'tab${DateTime.now().microsecondsSinceEpoch}${_tabs.length}';

  /// Persists tab paths + active index so an app restart reopens
  /// the same folders (category pseudo-paths are never synced in).
  void _saveTabs() {
    try {
      if (!Get.isRegistered<HiveService>()) return;
      final hive = Get.find<HiveService>();
      hive.setSetting(_FileManagerViewState._kTabs, _tabs.map((t) => t.path).toList());
      hive.setSetting(
          _FileManagerViewState._kActiveTab, _tabs.indexWhere((t) => t.id == _activeTabId));
    } catch (_) {}
  }

  void _openInNewTab(String path) {
    final tab = FmTabItem(id: _newTabId(), path: path, title: '');
    applyState(() {
      _tabs.add(tab);
      _activeTabId = tab.id;
    });
    _saveTabs();
    if (path.isEmpty) {
      c.openHome();
    } else {
      c.openPath(path);
    }
  }

  void _selectTab(String id) {
    FmTabItem? tab;
    for (final t in _tabs) {
      if (t.id == id) tab = t;
    }
    if (tab == null) return;
    applyState(() => _activeTabId = id);
    _saveTabs();
    if (tab.path.isEmpty) {
      c.openHome();
    } else {
      c.openPath(tab.path);
    }
  }

  void _closeTab(String id) {
    if (_tabs.length <= 1) return;
    final wasActive = id == _activeTabId;
    applyState(() {
      _tabs.removeWhere((t) => t.id == id);
      if (wasActive) _activeTabId = _tabs.last.id;
    });
    _saveTabs();
    if (wasActive) _selectTab(_activeTabId!);
  }
}

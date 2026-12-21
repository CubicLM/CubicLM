import 'dart:async';
import 'dart:io';

import 'package:get/get.dart';

import '../services/device_extra_service.dart';
import '../services/device_info_service.dart';
import '../services/power_info_service.dart';
import '../services/storage_info_service.dart';

/// CubicDevice Info state: tab index, RAM sparkline sampling, refresh.
class DeviceInfoController extends GetxController {
  final tab = 0.obs; // 0 Dashboard … 5 Network
  final ramHistory = <double>[].obs; // used-fraction samples, cap 40
  final battHistory = <double>[].obs; // current-mA samples, cap 40
  final cpuCoreHistory = <int, List<double>>{}.obs; // coreIdx -> freq-fraction samples, cap 25
  final battLive = Rxn<Map<String, dynamic>>();
  final wifi = Rxn<Map<String, dynamic>>();
  final net = Rxn<Map<String, dynamic>>();
  final conn = Rxn<Map<String, dynamic>>();
  final display = Rxn<Map<String, dynamic>>();
  final mem = Rxn<Map<String, int>>();
  final sysParts = Rxn<Map<String, dynamic>>();
  final cameras = Rxn<List<Map<String, dynamic>>>();
  final sensors = Rxn<List<Map<String, dynamic>>>();
  final thermal = Rxn<Map<String, dynamic>>();
  final apps = Rxn<List<Map<String, dynamic>>>();
  final loading = true.obs;
  /// Bumped on every sampling pass. History Obxs read this FIRST —
  /// RxList/RxMap element reads alone have proven unreliable as the
  /// sole subscription (blank waves until remount), so this counter
  /// guarantees repaints on fresh data.
  final paintVersion = 0.obs;
  final extras = Rxn<DeviceExtras>();
  final storage = Rxn<StorageStats>();
  final batteryLevel = (-1).obs;
  final batteryCharging = false.obs;
  final cpu = Rxn<Map<String, dynamic>>();

  Timer? _timer;
  var _tick = 0;
  bool paused = false;
  bool _extrasBusy = false;
  bool _heavyBusy = false;

  /// When the last full/extras refresh completed (stale indicator).
  final lastRefreshedAt = Rxn<DateTime>();

  int _viewCount = 0;

  /// Pause live sampling when the app is backgrounded.
  void setPaused(bool value) {
    paused = value;
  }

  /// View attach/detach refcount. The view no longer deletes this
  /// controller on dispose (a stacked second view's dispose used to
  /// kill the controller the view underneath was still using);
  /// sampling simply pauses while no view is attached.
  void attachView() {
    _viewCount++;
    paused = false;
  }

  void detachView() {
    _viewCount--;
    if (_viewCount <= 0) {
      _viewCount = 0;
      paused = true;
    }
  }

  /// True while the user is actively scrolling or swiping (set by the
  /// DeviceInfoView scroll gate, debounced). Sampling UI pauses during
  /// gestures so rebuilds never land mid-scroll and cause jank; data
  /// sampling itself (memory info) keeps running underneath.
  final userScrolling = false.obs;
  Timer? _scrollIdleTimer;

  void setUserScrolling(bool v) {
    if (v) {
      _scrollIdleTimer?.cancel();
      if (!userScrolling.value) userScrolling.value = true;
      return;
    }
    _scrollIdleTimer?.cancel();
    _scrollIdleTimer = Timer(
        const Duration(milliseconds: 350), () {
      userScrolling.value = false;
    });
  }

  @override
  void onInit() {
    super.onInit();
    // First open: core/dashboard channels only (cached values are
    // reused). Heavy static sections (camera enumeration, app list
    // icons) load lazily via ensureTabData/ensureHeavySections.
    refreshAll(force: false);
    // Live sampling while the page is open. The fast tick (2s) touches
    // only cheap live values (RAM, battery, thermal, waves); the
    // 12-channel extras bundle refreshes on the slow tick (~16s) so
    // tab switches and scrolling never wait behind native collectors.
    _timer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (paused) return;
      _tick++;
      // Wave tabs: 0 Dashboard (RAM spark + CPU waves), 3 CPU (live
      // bars), 4 Battery (current graph). Histories pause while their
      // tab is off-screen so background ticks rebuild nothing; the
      // next visit resumes sampling seamlessly.
      final wavesLive =
          tab.value == 0 || tab.value == 3 || tab.value == 4;
      // Gesture in progress: keep data fresh but freeze every UI
      // notification (histories, live maps, repaint clock) until the
      // scroll settles — this is what makes Dashboard/Battery scroll
      // and tab swipes glide instead of stutter.
      final calm = !userScrolling.value;
      try {
        final dev = Get.find<DeviceInfoService>();
        unawaited(dev.refreshMemoryInfo());
        if (wavesLive && tab.value == 0 && calm) {
          final t = dev.totalRamGB.value;
          final a = dev.availableRamGB.value;
          if (t > 0) {
            ramHistory.add(((t - a) / t).clamp(0.0, 1.0));
            if (ramHistory.length > 40) {
              ramHistory.removeRange(0, ramHistory.length - 40);
            }
          }
        }
      } catch (_) {}
      if (_tick % 8 == 0 && calm && !_extrasBusy) refreshExtras();
      if (calm) {
        refreshBattLive(record: tab.value == 4);
        unawaited(_refreshThermal());
      }
      if (wavesLive && calm) {
        _updateCpuCoreHistory();
        paintVersion.value++;
      }
    });
  }

  @override
  void onClose() {
    _timer?.cancel();
    _scrollIdleTimer?.cancel();
    super.onClose();
  }

  Future<void> refreshAll({bool force = true}) async {
    loading.value = true;
    paintVersion.value++;
    try {
      await Get.find<DeviceInfoService>().refreshMemoryInfo();
    } catch (_) {}
    await refreshExtras(force: force);
    await refreshBattLive(force: force);
    // Manual refresh also reloads the lazy heavy sections so report
    // counts and the Camera/Apps tabs are fresh; first open skips them.
    if (force) await ensureHeavySections(force: true);
    try {
      final dev = Get.find<DeviceInfoService>();
      final t = dev.totalRamGB.value;
      final a = dev.availableRamGB.value;
      if (t > 0) {
        final usage = ((t - a) / t).clamp(0.0, 1.0);
        ramHistory.add(usage);
        if (ramHistory.length > 40) {
          ramHistory.removeRange(0, ramHistory.length - 40);
        }
      }
    } catch (_) {}
    lastRefreshedAt.value = DateTime.now();
    loading.value = false;
  }

  /// /proc/meminfo is world-readable: full RAM + swap accounting
  /// with zero permissions and ~1ms cost.
  Map<String, int> _readMeminfo() {
    final m = <String, int>{};
    try {
      for (final line in File('/proc/meminfo').readAsLinesSync()) {
        final parts = line.split(RegExp(r'\s+'));
        if (parts.length >= 2) {
          m[parts[0].replaceAll(':', '')] =
              int.tryParse(parts[1]) ?? 0; // kB
        }
      }
    } catch (_) {}
    return m;
  }

  Future<void> refreshBattLive(
      {bool force = false, bool record = true}) async {
    try {
      final m = await DeviceExtraService.getBattLive(force: force);
      if (m != null) {
        if (force || !identical(m, battLive.value)) {
          battLive.value = m;
        }
        if (!record) return;
        final ua = (m['currentUa'] as num?)?.toDouble() ?? 0;
        battHistory.add(ua / 1000.0);
        if (battHistory.length > 40) {
          battHistory.removeRange(0, battHistory.length - 40);
        }
      }
    } catch (_) {}
  }

  /// Thermal zones move constantly (5s cache) but live outside the
  /// heavy extras bundle — refreshed on the fast tick.
  Future<void> _refreshThermal() async {
    try {
      _set(thermal, await DeviceExtraService.getThermalInfo(),
          force: false);
    } catch (_) {}
  }

  /// Assign-only-if-new: services return the SAME cached instance
  /// while fresh, so identical() skips the notify — without this the
  /// 2s timer rebuilds every tab (even off-screen PageView pages)
  /// and the page feels laggy.
  void _set<T>(Rxn<T> rx, T? v, {required bool force}) {
    if (v == null) return;
    if (force || !identical(v, rx.value)) rx.value = v;
  }

  /// All channel calls are independent — fetch concurrently so one
  /// slow collector (app icons, system bundle) never head-blocks the
  /// fast ones. Each fetch is individually guarded.
  Future<T?> _guard<T>(Future<T> f) async {
    try {
      // A hung native collector must not stall the whole bundle (or
      // leave `loading` stuck): time out per channel, keep the rest.
      return await f.timeout(const Duration(seconds: 10));
    } catch (_) {
      return null;
    }
  }

  Future<void> refreshExtras({bool force = false}) async {
    if (_extrasBusy) return;
    _extrasBusy = true;
    try {
      await _refreshExtrasInner(force: force);
    } finally {
      _extrasBusy = false;
    }
  }

  /// Lazy heavy static sections: Camera2 enumeration and the app
  /// list (hundreds of icon encodes) are only fetched when their tab
  /// (or the report) actually needs them.
  Future<void> ensureHeavySections({bool force = false}) async {
    if (_heavyBusy) return;
    _heavyBusy = true;
    try {
      final results = await Future.wait([
        _guard(DeviceExtraService.getCameraInfo(force: force)),
        _guard(DeviceExtraService.getAppList(force: force)),
      ]);
      final cm = results[0];
      if (cm != null && (force || cameras.value == null)) {
        cameras.value = cm;
      }
      final ap = results[1];
      if (ap != null && (force || apps.value == null)) {
        apps.value = ap;
      }
    } finally {
      _heavyBusy = false;
    }
  }

  Future<void> _ensureCameras({bool force = false}) async {
    if (!force && cameras.value != null) return;
    final cm = await _guard(DeviceExtraService.getCameraInfo(force: force));
    if (cm != null) cameras.value = cm;
  }

  Future<void> _ensureApps({bool force = false}) async {
    if (!force && apps.value != null) return;
    final ap = await _guard(DeviceExtraService.getAppList(force: force));
    if (ap != null) apps.value = ap;
  }

  /// Load only what the newly shown tab needs (called on page change).
  Future<void> ensureTabData(int tab) async {
    switch (tab) {
      case 9: // Camera
        await _ensureCameras();
      case 12: // Apps
        await _ensureApps();
      case 13: // Category reads rear-camera MP for scoring
        await _ensureCameras();
      default:
        break;
    }
  }

  Future<void> _refreshExtrasInner({bool force = false}) async {
    final results = await Future.wait([
      _guard(DeviceExtraService.get(force: force)),
      _guard(DeviceExtraService.getCpuInfo(force: force)),
      _guard(DeviceExtraService.getWifiInfo(force: force)),
      _guard(DeviceExtraService.getNetExtra(force: force)),
      _guard(DeviceExtraService.getConnInfo(force: force)),
      _guard(DeviceExtraService.getDisplayInfo(force: force)),
      _guard(DeviceExtraService.getThermalInfo(force: force)),
      _guard(DeviceExtraService.getSysParts(force: force)),
      _guard(DeviceExtraService.getSensorList(force: force)),
      _guard(StorageInfoService.getStats(force: force)),
    ]);
    _set(extras, results[0] as DeviceExtras?,
        force: force);
    _set(cpu, results[1] as Map<String, dynamic>?,
        force: force);
    _set(wifi, results[2] as Map<String, dynamic>?,
        force: force);
    _set(net, results[3] as Map<String, dynamic>?,
        force: force);
    _set(conn, results[4] as Map<String, dynamic>?,
        force: force);
    _set(display, results[5] as Map<String, dynamic>?,
        force: force);
    _set(thermal, results[6] as Map<String, dynamic>?,
        force: force);
    // Static-ish snapshots: load once, refresh on demand.
    if (force || mem.value == null) {
      try {
        mem.value = _readMeminfo();
      } catch (_) {}
    }
    final sp = results[7] as Map<String, dynamic>?;
    if (sp != null && (force || sysParts.value == null)) {
      sysParts.value = sp;
    }
    final sn = results[8] as List<Map<String, dynamic>>?;
    if (sn != null && (force || sensors.value == null)) {
      sensors.value = sn;
    }
    _set(storage, results[9] as StorageStats?, force: force);
    try {
      final b = await PowerInfoService.getBattery(force: force);
      if (b != null) {
        if (force || b.level != batteryLevel.value) {
          batteryLevel.value = b.level;
        }
        if (force || b.charging != batteryCharging.value) {
          batteryCharging.value = b.charging;
        }
      }
    } catch (_) {}
    lastRefreshedAt.value = DateTime.now();
    _updateCpuCoreHistory();
  }

  void _updateCpuCoreHistory() {
    final freqs = extras.value?.cpuFreqsMHz ?? const [];
    if (freqs.isEmpty) return;

    final maxF = (cpu.value?['maxFreqs'] as List?)
            ?.map((e) => (e as num).toInt())
            .toList() ??
        const [];

    final newHist = Map<int, List<double>>.from(cpuCoreHistory);
    // Drop stale cores if the reported core count shrank.
    newHist.removeWhere((i, _) => i >= freqs.length);
    for (var i = 0; i < freqs.length; i++) {
      final mhz = freqs[i];
      final coreMax = (i < maxF.length && maxF[i] > 0) ? maxF[i] : 0;
      // No measured max (or no live freq): no invented fraction —
      // the wave stays empty and the UI shows the raw MHz / —.
      if (coreMax <= 0) continue;
      final frac = mhz > 0 ? (mhz / coreMax).clamp(0.0, 1.0) : 0.0;

      final list = List<double>.from(newHist[i] ?? []);
      list.add(frac);
      if (list.length > 25) {
        list.removeAt(0);
      }
      newHist[i] = list;
    }
    cpuCoreHistory.value = newHist;
  }
}

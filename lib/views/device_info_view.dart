import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../controllers/device_info_controller.dart';
import '../services/device_extra_service.dart';
import '../services/device_info_service.dart';
import '../theme/design_tokens.dart';
import 'device_info_apps.dart';
import 'device_info_camera.dart';
import 'device_info_report.dart';
import 'device_info_search.dart';
import 'device_info_tab_battery.dart';
import 'device_info_tab_category.dart';
import 'device_info_tab_connectivity.dart';
import 'device_info_tab_cpu.dart';
import 'device_info_tab_dashboard.dart';
import 'device_info_tab_device.dart';
import 'device_info_tab_display.dart';
import 'device_info_tab_memory.dart';
import 'device_info_tab_network.dart';
import 'device_info_tab_sensors.dart';
import 'device_info_tab_system.dart';
import 'device_info_tabs.dart';
import 'device_info_thermal.dart';

/// CubicDevice Info — on-device hardware dashboard (Toolkit feature).
/// Thin shell: one tab widget per file under
/// views/device_info_tab_*.dart.
class DeviceInfoView extends StatefulWidget {
  /// Deep-link start tab (index into [deviceInfoTabNames]):
  /// 0 Dashboard · 4 Battery · 8 Memory · 9 Camera · 12 Apps …
  final int initialTab;

  const DeviceInfoView({super.key, this.initialTab = 0});

  @override
  State<DeviceInfoView> createState() => _DeviceInfoViewState();
}

class _DeviceInfoViewState extends State<DeviceInfoView>
    with WidgetsBindingObserver {
  late final DeviceInfoController c;
  late final PageController _pageCtrl;
  final _segCtrl = ScrollController();
  final _segKeys =
      List<GlobalKey>.generate(deviceInfoTabNames.length, (_) => GlobalKey());
  int _initialTab = 0;
  Future<AndroidDeviceInfo?>? _androidInfo;
  Future<Map<String, dynamic>?>? _sysInfo;
  bool _redactIdentifiers = false;

  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    c = Get.isRegistered<DeviceInfoController>()
        ? Get.find<DeviceInfoController>()
        : Get.put(DeviceInfoController());
    c.attachView();
    _initialTab =
        widget.initialTab.clamp(0, deviceInfoTabNames.length - 1);
    c.tab.value = _initialTab;
    _androidInfo = _isAndroid
        ? DeviceInfoPlugin().androidInfo
        : Future<AndroidDeviceInfo?>.value(null);
    _sysInfo = DeviceExtraService.getSystemInfo();
    _pageCtrl = PageController(initialPage: _initialTab);
    c.ensureTabData(_initialTab);
    WidgetsBinding.instance.addPostFrameCallback(
        (_) => _scrollSegTo(_initialTab));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    c.setPaused(state != AppLifecycleState.resumed);
  }

  void _refresh() {
    setState(() {
      _androidInfo = _isAndroid
          ? DeviceInfoPlugin().androidInfo
          : Future<AndroidDeviceInfo?>.value(null);
      _sysInfo = DeviceExtraService.getSystemInfo();
    });
    c.refreshAll();
  }

  /// Keep the selected segment visible in the horizontal tab bar
  /// (search/swipe can land on tabs far outside the viewport).
  void _scrollSegTo(int i) {
    final ctx = _segKeys[i].currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(ctx,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
        alignment: 0.5);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pageCtrl.dispose();
    _segCtrl.dispose();
    // Refcounted detach: sampling pauses when the last view closes,
    // but the controller itself survives for the next open (and for
    // any stacked view underneath this one).
    c.detachView();
    super.dispose();
  }

  void _goTab(int i) {
    c.tab.value = i;
    c.ensureTabData(i);
    _scrollSegTo(i);
    try {
      _pageCtrl.animateToPage(i,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut);
    } catch (_) {}
  }

  void _showTabGridModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).cardColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Dt.accent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(LucideIcons.layoutGrid,
                          size: 18, color: Dt.accent),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'Hardware Navigation Jump',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(LucideIcons.x, size: 20),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: deviceInfoTabNames.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    childAspectRatio: 1.5,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                  ),
                  itemBuilder: (_, i) {
                    final selected = c.tab.value == i;
                    return InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () {
                        Navigator.pop(ctx);
                        _goTab(i);
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          color: selected
                              ? Dt.accent.withValues(alpha: 0.15)
                              : Theme.of(context)
                                  .dividerColor
                                  .withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: selected
                                ? Dt.accent
                                : Theme.of(context)
                                    .dividerColor
                                    .withValues(alpha: 0.3),
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              deviceInfoTabIcons[i],
                              size: 18,
                              color: selected
                                  ? Dt.accent
                                  : Theme.of(context).hintColor,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              deviceInfoTabNames[i],
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 11,
                                fontWeight: selected
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                color: selected
                                    ? Dt.accent
                                    : Theme.of(context)
                                        .colorScheme
                                        .onSurface,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(LucideIcons.arrowLeft),
          onPressed: () => Get.back(),
        ),
        title: Text('CubicDevice Info',
            style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w800, fontSize: 20)),
        actions: [
          IconButton(
            tooltip: 'Search',
            icon: const Icon(LucideIcons.search, size: 18),
            onPressed: () async {
              final dev = Get.isRegistered<DeviceInfoService>()
                  ? Get.find<DeviceInfoService>()
                  : null;
              final st = c.storage.value;
              final hits = liveDeviceInfoHits({
                'Device': dev?.deviceLabel.value ?? '',
                'Processor': dev?.processorName.value ?? '',
                'SoC': dev?.socHardware.value ?? '',
                'GPU': dev?.gpuName.value ?? '',
                'OS': dev?.osVersion.value ?? '',
                'RAM': dev != null && dev.totalRamGB.value > 0
                    ? '${dev.totalRamGB.value.toStringAsFixed(1)} GB'
                    : '',
                'Storage': st != null && st.totalBytes > 0
                    ? '${(st.freeBytes / 1e9).round()} GB free of ${(st.totalBytes / 1e9).round()} GB'
                    : '',
                'Battery': c.batteryLevel.value >= 0
                    ? '${c.batteryLevel.value}%'
                    : '',
                'Wi-Fi': '${c.wifi.value?['ssid'] ?? ''}',
              });
              final tab = await showSearch<int?>(
                context: context,
                delegate: DeviceInfoSearchDelegate(extraHits: hits),
              );
              if (tab != null) _goTab(tab);
            },
          ),
          IconButton(
            tooltip: _redactIdentifiers
                ? 'Privacy: identifiers hidden'
                : 'Privacy: identifiers visible',
            icon: Icon(
              _redactIdentifiers ? LucideIcons.eyeOff : LucideIcons.eye,
              size: 18,
            ),
            onPressed: () =>
                setState(() => _redactIdentifiers = !_redactIdentifiers),
          ),
          IconButton(
            tooltip: 'Share report',
            icon: const Icon(LucideIcons.share2, size: 18),
            onPressed: () =>
                shareDeviceReport(redactIdentifiers: _redactIdentifiers),
          ),
          IconButton(
            tooltip: 'Quick Tab Jump',
            icon: const Icon(LucideIcons.layoutGrid, size: 18),
            onPressed: () => _showTabGridModal(context),
          ),
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(LucideIcons.refreshCw, size: 18),
            onPressed: _refresh,
          ),
        ],
      ),
      body: Column(
        children: [
          // Explore-style segmented tabs + swipeable pages.
          Obx(() => SingleChildScrollView(
                controller: _segCtrl,
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SegmentedButton<int>(
                  segments: [
                    for (var i = 0; i < deviceInfoTabNames.length; i++)
                      ButtonSegment(
                        value: i,
                        // ButtonSegment has no key param; key the label
                        // instead so _scrollSegTo can find the segment.
                        label: Text(deviceInfoTabNames[i],
                            key: _segKeys[i],
                            style: const TextStyle(fontSize: 12)),
                      ),
                  ],
                  selected: {c.tab.value},
                  onSelectionChanged: (s) => _goTab(s.first),
                  style: const ButtonStyle(
                    visualDensity: VisualDensity.compact,
                    // Keep a comfortable touch height despite the
                    // compact density (was shrink-wrapped < 40dp).
                    minimumSize:
                        WidgetStatePropertyAll(Size(64, 40)),
                  ),
                ),
              )),
          Obx(() {
            final at = c.lastRefreshedAt.value;
            if (at == null) return const SizedBox.shrink();
            final hh = at.hour.toString().padLeft(2, '0');
            final mm = at.minute.toString().padLeft(2, '0');
            final ss = at.second.toString().padLeft(2, '0');
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Updated $hh:$mm:$ss',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 10,
                        color: Theme.of(context).hintColor)),
              ),
            );
          }),
          if (!_isAndroid)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: Dt.accent.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Dt.accent.withValues(alpha: 0.35)),
              ),
              child: Text(
                'Live telemetry (battery current, sensors, thermal, apps, Wi-Fi) is Android-only. Basic device and system specs are shown here.',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).hintColor,
                ),
              ),
            ),
          const SizedBox(height: 8),
          Expanded(
            // Scroll gate: inner ListView drags AND page swipes bubble
            // their notifications up here. While a gesture is active
            // the controller freezes sampling UI (waves, live maps,
            // repaint clock) so rebuilds never land mid-scroll.
            // Centered max-width keeps cards readable on tablet/desktop.
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1100),
                child: NotificationListener<ScrollNotification>(
              onNotification: (n) {
                if (n is ScrollStartNotification ||
                    n is UserScrollNotification) {
                  c.setUserScrolling(true);
                } else if (n is ScrollEndNotification) {
                  c.setUserScrolling(false);
                }
                return false;
              },
              child: PageView(
                controller: _pageCtrl,
                onPageChanged: (i) {
                  if (c.tab.value != i) {
                    c.tab.value = i;
                  }
                  c.ensureTabData(i);
                  _scrollSegTo(i);
                },
                children: [
                  const DashboardTab(),
                  DeviceTab(androidInfo: _androidInfo),
                  SystemTab(
                      androidInfo: _androidInfo,
                      sysInfo: _sysInfo),
                  CpuTab(androidInfo: _androidInfo),
                  const BatteryTab(),
                  const NetworkTab(),
                  const ConnectivityTab(),
                  const DisplayTab(),
                  const MemoryTab(),
                  const CameraTab(),
                  const SensorsTab(),
                  const ThermalTab(),
                  const AppsTab(),
                  const CategoryTab(),
                ],
              ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

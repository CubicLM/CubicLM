import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../controllers/device_info_controller.dart';
import 'device_info_apps_detail.dart';
import 'device_info_apps_header.dart';
import 'device_info_apps_list.dart';
import 'device_info_widgets.dart';

/// Apps tab: visible installed packages with icons, versions, APK
/// sizes + a detail sheet (SDK levels, dates, installer, components,
/// Play/Extract/Launch/Data-Usage actions). No QUERY_ALL_PACKAGES —
/// only packages visible to the app are listed (count is honest).
///
/// Thin shell: the outer Obx ONLY gates [DeviceInfoController.loading]
/// and snapshots the static app list once. It never reads the 2s-ticking
/// Rxs (paintVersion, ramHistory, battLive, extras), so live sampling
/// never rebuilds this tab. Filtering state lives in [_AppsBody] via
/// plain setState; the list itself memoizes filtering and renders with
/// [ListView.builder].
class AppsTab extends StatelessWidget {
  const AppsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<DeviceInfoController>();
    return Obx(() {
      if (c.loading.value) {
        return const Center(
            child: Padding(
          padding: EdgeInsets.all(32),
          child: CircularProgressIndicator(),
        ));
      }
      final snapshot = c.apps.value ?? const [];
      return _AppsBody(apps: snapshot);
    });
  }
}

class _AppsBody extends StatefulWidget {
  final List<Map<String, dynamic>> apps;

  const _AppsBody({required this.apps});

  @override
  State<_AppsBody> createState() => _AppsBodyState();
}

class _AppsBodyState extends State<_AppsBody> {
  var _filter = 2; // 0 user, 1 system, 2 all
  var _sort = 0; // 0 original, 1 name, 2 size
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _copyApps() async {
    final rows = [
      ['label', 'package', 'version', 'apkBytes', 'isSystem'],
      for (final a in widget.apps)
        [
          '${a['label'] ?? ''}',
          '${a['package'] ?? ''}',
          '${a['version'] ?? ''}',
          '${a['apkBytes'] ?? 0}',
          '${a['isSystem'] == true}',
        ],
    ];
    final csv = rows.map((r) => r.map(_csv).join(',')).join('\n');
    await Clipboard.setData(ClipboardData(text: csv));
    Get.snackbar('Apps copied', '${widget.apps.length} apps copied as CSV.');
  }

  String _csv(String s) => '"${s.replaceAll('"', '""')}"';

  @override
  Widget build(BuildContext context) {
    // Heavy list subtree: deferred one frame so the swipe animation
    // that opened this tab never blocks on its build.
    return DeferredBuild(
        builder: (_) => Column(
              children: [
        AppsFilterHeader(
          totalCount: widget.apps.length,
          filter: _filter,
          onFilter: (v) => setState(() => _filter = v),
          onAnalyze: () =>
              showAppAnalyzeDialog(context, widget.apps),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    isDense: true,
                    prefixIcon: Icon(Icons.search, size: 18),
                    hintText: 'Search app or package',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Copy app list as CSV',
                icon: const Icon(Icons.copy_all, size: 18),
                onPressed: _copyApps,
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
          child: Wrap(
            spacing: 8,
            children: [
              for (final e in const [
                (0, 'Original'),
                (1, 'Name A-Z'),
                (2, 'Largest first'),
              ])
                ChoiceChip(
                  label: Text(e.$2,
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 11, fontWeight: FontWeight.w700)),
                  selected: _sort == e.$1,
                  onSelected: (_) => setState(() => _sort = e.$1),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: MemoizedAppList(
            apps: widget.apps,
            filter: _filter,
            query: _search.text,
            sortMode: _sort,
            onTapApp: (a) =>
                showAppDetailSheet(context, a),
          ),
        ),
      ],
    ));
  }
}

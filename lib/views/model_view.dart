import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../controllers/cloud_model_controller.dart';
import '../controllers/model_controller.dart';
import '../controllers/settings_controller.dart';
import '../core/colors.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../models/cloud_provider_info.dart';
import '../theme/design_tokens.dart';
import '../services/usage_tracker_service.dart';
import 'explore_skills_mcp_tabs.dart';
import 'explore/add_model_sheet.dart';
import 'explore/explore_dashboard.dart';
import 'explore/local_model_card.dart';
import 'explore/provider_cards.dart';
import 'explore/provider_dialogs.dart';
import 'gallery_view.dart';
import 'storage_status_bar.dart';
import '../widgets/app_ui.dart';

part 'model_view_cloud.dart';
part 'model_view_local.dart';
part 'model_view_misc.dart';
part 'model_view_usage.dart';

class ModelView extends GetView<ModelController> {
  const ModelView({super.key});

  @override
  Widget build(BuildContext context) {
    final bg = Theme.of(context).scaffoldBackgroundColor;
    final isBold = Get.isRegistered<SettingsController>() && Get.find<SettingsController>().isBoldTheme.value;
    
    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: isBold ? bg : bg.withValues(alpha: 0.85),
        flexibleSpace: isBold ? null : ClipRRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
            child: Container(color: Colors.transparent),
          ),
        ),
        title: Text('model_hub_title'.tr,
            style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w900,
                fontSize: 28,
                color: Theme.of(context).colorScheme.onSurface,
                letterSpacing: -1.0)),
        actions: [
          Obx(() {
            if (controller.modelScope.value != 'local') {
              return const SizedBox.shrink();
            }
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(LucideIcons.link),
                  tooltip: 'model_add_url_title'.tr,
                  onPressed: () => showAddModelUrlDialog(context, controller),
                ),
                IconButton(
                  icon: const Icon(Icons.file_upload_outlined),
                  tooltip: 'Import from Storage',
                  onPressed: () => controller.importModelFromStorage(),
                ),
              ],
            );
          }),
        ],
      ),
      body: MaxWidthBody(
        child: Column(
          children: [
            const SizedBox(height: 10),
            Expanded(
              child: Column(children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: _buildScopeToggle(context),
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: _buildHubList(context),
                ),
              ]),
            ),
          ],
        ),
      ),
    );
  }




}

/// Sticky Local-catalog search box (one per tab via the shared query —
/// it filters inside whichever filter tab is active). Stateful so
/// typing focus/text survive parent Obx rebuilds.
class _LocalSearchBox extends StatefulWidget {
  const _LocalSearchBox();

  @override
  State<_LocalSearchBox> createState() => _LocalSearchBoxState();
}

class _LocalSearchBoxState extends State<_LocalSearchBox> {
  late final TextEditingController _ctrl;

  ModelController get _mc {
    try {
      return Get.find<ModelController>();
    } catch (_) {
      throw StateError('ModelController not registered');
    }
  }

  @override
  void initState() {
    super.initState();
    String initial = '';
    try {
      initial = _mc.localSearchQuery.value;
    } catch (_) {}
    _ctrl = TextEditingController(text: initial);
    _ctrl.addListener(() {
      try {
        _mc.localSearchQuery.value = _ctrl.text;
      } catch (_) {}
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _ctrl,
      onChanged: (_) => setState(() {}),
      style: GoogleFonts.plusJakartaSans(fontSize: 13),
      decoration: InputDecoration(
        hintText: 'Search local models…',
        hintStyle: GoogleFonts.plusJakartaSans(fontSize: 13),
        prefixIcon: const Icon(LucideIcons.search, size: 17),
        suffixIcon: _ctrl.text.isEmpty
            ? null
            : IconButton(
                icon: const Icon(LucideIcons.x, size: 16),
                onPressed: () => _ctrl.clear(),
              ),
        border:
            OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        isDense: true,
      ),
    );
  }
}

/// Compact provider search box for the ADD API KEY header.
/// Stateful so typing focus/text survive parent Obx rebuilds; the
/// query itself lives in [CloudModelController.providerSearchQuery].
class _ProviderSearchBox extends StatefulWidget {
  final CloudModelController cloudModels;

  const _ProviderSearchBox({required this.cloudModels});

  @override
  State<_ProviderSearchBox> createState() => _ProviderSearchBoxState();
}

class _ProviderSearchBoxState extends State<_ProviderSearchBox> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(
        text: widget.cloudModels.providerSearchQuery.value);
    _ctrl.addListener(() {
      widget.cloudModels.providerSearchQuery.value = _ctrl.text;
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 150,
      child: TextField(
        controller: _ctrl,
        onChanged: (_) => setState(() {}),
        style: GoogleFonts.plusJakartaSans(fontSize: 12),
        decoration: InputDecoration(
          hintText: 'Search providers',
          hintStyle: GoogleFonts.plusJakartaSans(fontSize: 12),
          prefixIcon: const Icon(LucideIcons.search, size: 15),
          suffixIcon: _ctrl.text.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(LucideIcons.x, size: 14),
                  onPressed: () => _ctrl.clear(),
                ),
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12)),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          isDense: true,
        ),
      ),
    );
  }
}

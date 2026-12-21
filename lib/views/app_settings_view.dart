import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../controllers/settings_controller.dart';
import '../services/memory_service.dart';
import '../core/routes.dart';
import '../core/colors.dart';
import '../services/tts_service.dart';
import 'about_view.dart';
import 'language_picker_view.dart';
import 'log_view.dart';
import 'profile_view.dart';
import 'memory_view.dart';
import 'server_view.dart';
import 'settings_view.dart';
import 'setup_recommendations_view.dart';
import 'settings/dev_tools_view.dart';
import 'settings/data_view.dart';
import 'settings/chat_response_style_picker.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../theme/design_tokens.dart';
import '../widgets/app_ui.dart';
import '../widgets/thinking_orb.dart';

part 'app_settings_cards.dart';
part 'app_settings_search.dart';
part 'app_settings_tiles.dart';

/// Dedicated App Settings page — personalisation & about info.
///
/// Split out of the main Config page: appearance (theme), typography
/// scale, and app info live here; everything inference/model related
/// stays in Config.
/// One jump target in Settings search.
class _SettingSearchEntry {
  final String title;
  final String keywords;
  final int tab;
  final VoidCallback? open;

  const _SettingSearchEntry({
    required this.title,
    this.keywords = '',
    required this.tab,
    this.open,
  });

  String get hint {
    const names = [
      'General',
      'Nodes',
      'Config',
      'Parameters',
      'Dev Tools',
      'Data'
    ];
    return (tab >= 0 && tab < names.length) ? names[tab] : '';
  }

  /// Tab icon shown next to the result.
  IconData get icon {
    switch (tab) {
      case 1:
        return LucideIcons.server;
      case 2:
        return LucideIcons.slidersHorizontal;
      case 3:
        return LucideIcons.gauge;
      case 4:
        return LucideIcons.wrench;
      case 5:
        return LucideIcons.database;
      default:
        return LucideIcons.settings;
    }
  }
}

class AppSettingsView extends GetView<SettingsController> {
  AppSettingsView({super.key});

  void _showCodeEditorInfo(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Code Editor Comparison'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _infoRow('Canvas Split Editor (Recommended)',
                  'Custom TextField with dynamic line-number gutter, auto-closing brackets (), {}, [], <>, side-by-side live preview (HTML / Mermaid), AI iteration loop, and JavaScript console output without external bloat.'),
              _infoRow('Lightweight Plain Editor',
                  'Clean TextField with line numbers only. Best if you just want to edit raw text quickly without rendering previews or executing scripts.'),
              _infoRow('Dependency vs Performance',
                  'Heavy external packages (e.g. re_editor or flutter_code_editor) add extra APK size and memory overhead. CubicLM gives you high performance with zero extra dependencies so the app stays lightning-fast.'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(String title, String body) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 13, fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(body,
              style: GoogleFonts.plusJakartaSans(fontSize: 12.5, height: 1.45)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isBold = controller.isBoldTheme.value;
    final bg = Theme.of(context).scaffoldBackgroundColor;

    return DefaultTabController(
      length: 6,
      child: Scaffold(
      appBar: AppBar(
        backgroundColor: isBold ? bg : bg.withValues(alpha: 0.8),
        flexibleSpace: isBold ? null : ClipRRect(
          child: Obx(() => BackdropFilter(
            filter: ImageFilter.blur(sigmaX: AppColors.blurSigma, sigmaY: AppColors.blurSigma),
            child: Container(color: Colors.transparent),
          )),
        ),
        leading: IconButton(
          icon: const Icon(LucideIcons.arrowLeft),
          onPressed: () => Get.back(),
        ),
        title: Text('settings_title'.tr,
            style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w800, 
                fontSize: 24, 
                color: Theme.of(context).colorScheme.onSurface,
                letterSpacing: -1)),
        toolbarHeight: 70,
        centerTitle: false,
        actions: [
          Obx(() => IconButton(
                tooltip: 'Search settings',
                icon: Icon(
                    controller.settingsSearching.value
                        ? LucideIcons.x
                        : LucideIcons.search,
                    size: 20),
                onPressed: () {
                  final s = controller;
                  final on = !s.settingsSearching.value;
                  s.settingsSearching.value = on;
                  if (on) {
                    _searchCtrl.clear();
                    s.settingsSearchQuery.value = '';
                  }
                },
              )),
          IconButton(
            tooltip: 'Profile',
            icon: const Icon(LucideIcons.user, size: 20),
            onPressed: () => Get.to(() => const ProfileView()),
          ),
          IconButton(
            tooltip: 'System logs',
            icon: const Icon(LucideIcons.terminal, size: 20),
            onPressed: () => Get.to(() => const LogView()),
          ),
          const SizedBox(width: 4),
        ],
        bottom: TabBar(
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          indicatorColor: Theme.of(context).primaryColor,
          indicatorSize: TabBarIndicatorSize.label,
          labelColor: Theme.of(context).primaryColor,
          unselectedLabelColor: Theme.of(context).hintColor,
          dividerColor: Colors.transparent,
          labelStyle: GoogleFonts.plusJakartaSans(
              fontWeight: FontWeight.w800, fontSize: 13),
          unselectedLabelStyle: GoogleFonts.plusJakartaSans(
              fontWeight: FontWeight.w700, fontSize: 13),
          tabs: [
            Tab(text: 'settings_tab_general'.tr),
            Tab(text: 'nodes_node'.tr),
            Tab(text: 'nodes_config'.tr),
            Tab(text: 'settings_tab_parameters'.tr),
            Tab(text: 'settings_tab_devtools'.tr),
            Tab(text: 'settings_tab_data'.tr),
          ],
        ),
      ),
      body: Obx(() => controller.settingsSearching.value
          ? _buildSearchBody(context)
          : TabBarView(
        children: [
          Obx(() => ListView(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            children: [
              const SizedBox(height: 12),
              _sectionLabel(context, 'settings_appearance'.tr),
              _appleGroupedCard(context, isDark, children: [
                _appleListTile(
                  context,
                  isDark,
                  leading: Icon(LucideIcons.palette,
                      size: 20, color: Theme.of(context).primaryColor),
                  title: 'settings_personalize'.tr,
                  subtitle: 'settings_personalize_desc'.tr,
                  trailing: const Icon(LucideIcons.chevronRight, size: 20),
                  onTap: () => Get.toNamed(AppRoutes.personalization),
                ),
                for (final mode in [
                  ThemeMode.light,
                  ThemeMode.dark,
                  ThemeMode.system
                ])
                  _appleListTile(
                    context,
                    isDark,
                    leading: Icon(_themeModeIcon(mode),
                        size: 20, color: Theme.of(context).hintColor),
                    title: _themeModeName(mode),
                    trailing: controller.themeMode.value == mode
                        ? Icon(LucideIcons.check,
                            size: 20, color: Theme.of(context).primaryColor)
                        : null,
                    showDivider: mode != ThemeMode.system,
                    onTap: () => controller.setThemeMode(mode),
                  ),
              ]),
              const SizedBox(height: 20),
              _buildFontSizeCard(context, isDark),
              const SizedBox(height: 28),
              _sectionLabel(context, 'settings_thinking_orbs'.tr),
              _appleGroupedCard(context, isDark, children: [
                _orbTile(context, isDark,
                    icon: LucideIcons.messageSquare,
                    title: 'orb_while_chatting'.tr,
                    subtitle: 'orb_chat_subtitle'.tr,
                    slot: 'chat',
                    selection: controller.orbChatAnim),
                _orbTile(context, isDark,
                    icon: LucideIcons.image,
                    title: 'orb_image_gen'.tr,
                    subtitle: 'orb_image_subtitle'.tr,
                    slot: 'image',
                    selection: controller.orbImageAnim),
                _orbTile(context, isDark,
                    icon: LucideIcons.brain,
                    title: 'orb_analyzing'.tr,
                    subtitle: 'orb_analysis_subtitle'.tr,
                    slot: 'analysis',
                    selection: controller.orbAnalysisAnim,
                    showDivider: false),
              ]),
              const SizedBox(height: 28),
              _sectionLabel(context, 'READ ALOUD'),
              _appleGroupedCard(context, isDark, children: [
                Obx(() => _appleSwitchTile(
                      context,
                      isDark,
                      leading: Icon(LucideIcons.volume2,
                          size: 20, color: Theme.of(context).primaryColor),
                      title: 'Read aloud',
                      subtitle: controller.readAloudEnabled.value
                          ? 'Tap speaker on assistant messages to hear them'
                          : 'Text-to-speech is off',
                      value: controller.readAloudEnabled.value,
                      onChanged: (v) {
                        controller.setReadAloudEnabled(v);
                        // Stop any ongoing speech when turning off (web stub is no-op).
                        if (!v) {
                          try {
                            if (Get.isRegistered<TtsService>()) {
                              Get.find<TtsService>().stop();
                            }
                          } catch (_) {}
                        }
                      },
                    )),
              ]),
              const SizedBox(height: 28),
              _sectionLabel(context, 'MEMORY'),
              _appleGroupedCard(context, isDark, children: [
                Obx(() {
                  final mem = Get.find<MemoryService>();
                  return _appleListTile(
                    context,
                    isDark,
                    leading: Icon(LucideIcons.brain,
                        size: 20, color: Theme.of(context).primaryColor),
                    title: 'Memory',
                    subtitle: mem.isEnabled.value
                        ? '${mem.memoryCount} fact${mem.memoryCount == 1 ? '' : 's'} stored'
                        : 'Disabled — CubicLM won\'t remember facts',
                    trailing: const Icon(LucideIcons.chevronRight, size: 20),
                    onTap: () => Get.to(() => const MemoryView()),
                  );
                }),
              ]),
              const SizedBox(height: 28),
              Row(
                children: [
                  _sectionLabel(context, 'CODE EDITOR'),
                  const Spacer(),
                  IconButton(
                    icon: Icon(LucideIcons.info, size: 16, color: Theme.of(context).primaryColor),
                    tooltip: 'Editor Information',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _showCodeEditorInfo(context),
                  ),
                  const SizedBox(width: 4),
                ],
              ),
              _appleGroupedCard(context, isDark, children: [
                Obx(() => _appleListTile(
                      context,
                      isDark,
                      leading: Icon(LucideIcons.layout,
                          size: 20, color: Theme.of(context).primaryColor),
                      title: 'Canvas Split Editor',
                      subtitle: 'Side-by-side code editor + live preview with auto-close',
                      trailing: controller.codeEditorType.value == 'split'
                          ? Icon(LucideIcons.check, size: 20, color: Theme.of(context).primaryColor)
                          : null,
                      onTap: () => controller.setCodeEditorType('split'),
                    )),
                Obx(() => _appleListTile(
                      context,
                      isDark,
                      leading: Icon(LucideIcons.code,
                          size: 20, color: Theme.of(context).primaryColor),
                      title: 'Lightweight Editor',
                      subtitle: 'Plain TextField + line numbers (zero overhead)',
                      trailing: controller.codeEditorType.value == 'plain'
                          ? Icon(LucideIcons.check, size: 20, color: Theme.of(context).primaryColor)
                          : null,
                      onTap: () => controller.setCodeEditorType('plain'),
                    )),
                Obx(() => _appleSwitchTile(
                      context,
                      isDark,
                      leading: Icon(LucideIcons.clipboardPaste,
                          size: 20, color: Theme.of(context).primaryColor),
                      title: 'Long-paste to file',
                      subtitle: controller.longPasteToFile.value
                          ? 'Huge pastes attach as .md files'
                          : 'Huge pastes stay as text',
                      value: controller.longPasteToFile.value,
                      onChanged: (v) => controller.setLongPasteToFile(v),
                    )),
                Obx(() {
                  final style = controller.contextWindowStyle.value;
                  return _appleListTile(
                    context,
                    isDark,
                    leading: Icon(LucideIcons.gauge,
                        size: 20,
                        color: Theme.of(context).primaryColor),
                    title: 'Context window',
                    subtitle: style == 'ring'
                        ? 'Ring badge in the chat header'
                        : style == 'composer'
                            ? 'Bar above the send button'
                            : 'Bar below the chat header',
                    trailing:
                        const Icon(LucideIcons.chevronRight, size: 20),
                      onTap: () =>
                          _showContextWindowSheet(context, isDark),
                    );
                  }),
                ]),
              const SizedBox(height: 28),
              _sectionLabel(context, 'COMPOSER BUTTONS'),
              _appleGroupedCard(context, isDark, children: [
                Obx(() => _appleSwitchTile(
                      context,
                      isDark,
                      leading: Icon(LucideIcons.globe,
                          size: 20,
                          color: Theme.of(context).primaryColor),
                      title: 'Web access',
                      subtitle: controller.showWebAccess.value
                          ? 'Visible in the composer'
                          : 'Hidden from the composer',
                      value: controller.showWebAccess.value,
                      onChanged: (v) =>
                          controller.setShowWebAccess(v),
                    )),
                Obx(() => _appleSwitchTile(
                      context,
                      isDark,
                      leading: Icon(LucideIcons.search,
                          size: 20,
                          color: Theme.of(context).primaryColor),
                      title: 'Deep Search',
                      subtitle: controller.showDeepSearch.value
                          ? 'Visible in the composer'
                          : 'Hidden from the composer',
                      value: controller.showDeepSearch.value,
                      onChanged: (v) =>
                          controller.setShowDeepSearch(v),
                    )),
                Obx(() => _appleSwitchTile(
                      context,
                      isDark,
                      leading: Icon(LucideIcons.video,
                          size: 20,
                          color: Theme.of(context).primaryColor),
                      title: 'Live Vision',
                      subtitle: controller.showLiveVision.value
                          ? 'Visible in the composer'
                          : 'Hidden from the composer',
                      value: controller.showLiveVision.value,
                      onChanged: (v) =>
                          controller.setShowLiveVision(v),
                    )),
                Obx(() => _appleSwitchTile(
                      context,
                      isDark,
                      leading: Icon(LucideIcons.sparkles,
                          size: 20,
                          color: Theme.of(context).primaryColor),
                      title: 'Polish Prompt',
                      subtitle: controller.showPolishPrompt.value
                          ? 'Visible in the composer'
                          : 'Hidden from the composer',
                      value: controller.showPolishPrompt.value,
                      onChanged: (v) =>
                          controller.setShowPolishPrompt(v),
                    )),
              ]),
              const SizedBox(height: 28),
              _sectionLabel(context, 'settings_startup'.tr),
              _appleGroupedCard(context, isDark, children: [
                Obx(() => _appleSwitchTile(
                      context,
                      isDark,
                      leading: Icon(LucideIcons.rocket,
                          size: 20, color: Theme.of(context).primaryColor),
                      title: 'startup_auto_load'.tr,
                      subtitle: controller.autoLoadLastModel.value
                          ? 'startup_auto_load_on'.tr
                          : 'startup_auto_load_off'.tr,
                      value: controller.autoLoadLastModel.value,
                      onChanged: (v) => controller.setAutoLoadLastModel(v),
                    )),
              ]),
              const SizedBox(height: 28),
              _sectionLabel(context, 'SETUP'),
              _appleGroupedCard(context, isDark, children: [
                _appleListTile(
                  context,
                  isDark,
                  leading: Icon(LucideIcons.listChecks,
                      size: 20, color: Theme.of(context).primaryColor),
                  title: 'Recommended setup',
                  subtitle:
                      'Notifications, battery, runtime, keys — all optional',
                  trailing: const Icon(LucideIcons.chevronRight, size: 20),
                  onTap: () => Get.to(() => const SetupRecommendationsView()),
                ),
              ]),
              const SizedBox(height: 28),
              _sectionLabel(context, 'SECURITY'),
              _appleGroupedCard(context, isDark, children: [
                Obx(() => _appleSwitchTile(
                      context,
                      isDark,
                      leading: Icon(LucideIcons.fingerprint,
                          size: 20, color: Theme.of(context).primaryColor),
                      title: 'App Lock',
                      subtitle: !controller.biometricsAvailable.value
                          ? 'No biometric hardware detected on this device'
                          : !controller.hasEnrolledBiometrics.value
                              ? 'Nothing enrolled — device PIN will be used'
                              : (controller.appLockEnabled.value
                                  ? 'Biometrics or device PIN required to open the app'
                                  : 'Require biometrics or device PIN to open the app'),
                      value: controller.appLockEnabled.value,
                      onChanged: (v) => controller.setAppLockEnabled(v),
                    )),
                Obx(() {
                  if (!controller.appLockEnabled.value) {
                    return const SizedBox.shrink();
                  }
                  final t = controller.lockTimeoutMinutes.value;
                  final label = t <= 0
                      ? 'Immediately'
                      : t == 1
                          ? 'After 1 min'
                          : 'After $t min';
                  return _appleListTile(
                    context,
                    isDark,
                    leading: Icon(LucideIcons.timer,
                        size: 20, color: Theme.of(context).primaryColor),
                    title: 'Re-lock',
                    subtitle: 'Lock again $label in background',
                    onTap: () => _pickLockTimeout(context, controller),
                  );
                }),
                Obx(() {
                  if (!controller.appLockEnabled.value) {
                    return const SizedBox.shrink();
                  }
                  return _appleSwitchTile(
                    context,
                    isDark,
                    leading: Icon(LucideIcons.scanFace,
                        size: 20, color: Theme.of(context).primaryColor),
                    title: 'Biometric only',
                    subtitle: controller.lockBiometricOnly.value
                        ? 'Device PIN will NOT unlock the app'
                        : 'Allow device PIN as fallback',
                    value: controller.lockBiometricOnly.value,
                    onChanged: (v) => controller.setLockBiometricOnly(v),
                  );
                }),
              ]),
              const SizedBox(height: 28),
              _sectionLabel(context, 'settings_language'.tr),
              _appleGroupedCard(context, isDark, children: [
                _appleListTile(
                  context,
                  isDark,
                  leading:
                      Icon(LucideIcons.globe, size: 20, color: Theme.of(context).primaryColor),
                  title: 'settings_language'.tr,
                  subtitle:
                      '${controller.locale.value.flag}  ${controller.locale.value.nativeName}',
                  trailing: Icon(LucideIcons.chevronRight,
                      size: 18, color: Theme.of(context).hintColor),
                  onTap: () => Get.to(() => const LanguagePickerView()),
                ),
              ]),
              const SizedBox(height: 28),
              _sectionLabel(context, 'settings_app_info'.tr),
              _appleGroupedCard(context, isDark, children: [
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: InkWell(
                    onTap: () => Get.to(() => const AboutView()),
                    borderRadius: BorderRadius.circular(12),
                    child: Row(children: [
                      Container(
                          width: 50,
                          height: 50,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(15),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Image.asset(
                            'assets/icons/CubicLM.png',
                            fit: BoxFit.cover,
                          )),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('CubicLM',
                                  style: GoogleFonts.plusJakartaSans(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800)),
                              const SizedBox(height: 2),
                              Text(
                                  'Developed by Abir Hasan Siam (CodeCraftedStudio)',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.plusJakartaSans(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: Theme.of(context).primaryColor.withValues(alpha: 0.7))),
                              const SizedBox(height: 1),
                              Obx(() => Text(
                                  controller.appVersion.value.isEmpty
                                      ? 'Engineering Build'
                                      : 'Version ${controller.appVersion.value}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.plusJakartaSans(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: Theme.of(context).hintColor))),
                            ]),
                      ),
                    ]),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Divider(
                      height: 1,
                      thickness: 0.5,
                      color: Theme.of(context).dividerColor.withValues(alpha: 0.5)),
                ),
                _appleListTile(
                  context,
                  isDark,
                  leading: Icon(LucideIcons.arrowDownToLine,
                      size: 20, color: Theme.of(context).primaryColor),
                  title: 'View Update',
                  subtitle: 'Version, highlights & update settings',
                  trailing: Icon(LucideIcons.chevronRight,
                      size: 18, color: Theme.of(context).hintColor),
                  onTap: () => Get.toNamed(AppRoutes.update),
                  showDivider: false,
                ),
              ]),
              const SizedBox(height: 50),
            ],
          )),
          const ServerView(embedded: true),
          const SettingsView(embedded: true, hideParams: true),
          const ParametersView(),
          const DevToolsView(),
          const DataView(),
        ],
      ))));
  }

  // ── Settings search ──

  final _searchCtrl = TextEditingController();

}

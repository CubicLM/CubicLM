
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../controllers/agent_controller.dart';
import '../../core/colors.dart';
import '../../theme/design_tokens.dart';
import '../../utils/syntax_highlight.dart';
import '../../utils/web_project.dart';
import 'file_card_models.dart';
import 'framework_icons.dart';

AgentController get _c => Get.find<AgentController>();

/// Framework / component-library / builder-settings sheets.
void showComponentLibrary(BuildContext context, bool isDark,
    {required TextEditingController askCtrl,
    required VoidCallback onInserted}) {
  final components = [
    const WebComponent(
        'Navbar', LucideIcons.menu, 'Navigation bar with logo and links'),
    const WebComponent(
        'Hero Section', LucideIcons.star, 'Full-width hero with CTA'),
    const WebComponent(
        'Pricing Table', LucideIcons.creditCard, '3-tier pricing cards'),
    const WebComponent(
        'FAQ Accordion', LucideIcons.helpCircle, 'Expandable Q&A items'),
    const WebComponent(
        'Contact Form', LucideIcons.mail, 'Name, email, message fields'),
    const WebComponent('Footer', LucideIcons.arrowDown, 'Multi-column footer'),
    const WebComponent('Card Grid', LucideIcons.grid, 'Responsive card layout'),
    const WebComponent(
        'Modal/Dialog', LucideIcons.maximize2, 'Centered overlay modal'),
    const WebComponent('Tabs', LucideIcons.layout, 'Tabbed content switcher'),
    const WebComponent(
        'Testimonials', LucideIcons.quote, 'Customer review carousel'),
    const WebComponent(
        'Stats Bar', LucideIcons.barChart3, 'Animated number counters'),
    const WebComponent('Timeline', LucideIcons.clock, 'Vertical step timeline'),
  ];
  showModalBottomSheet(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Row(children: [
              Text('Component Library',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 16, fontWeight: FontWeight.w800)),
              const Spacer(),
              Text('Tap to insert',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 12, color: Theme.of(context).hintColor)),
            ]),
          ),
          Flexible(
            child: GridView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
                childAspectRatio: 1.3,
              ),
              itemCount: components.length,
              itemBuilder: (_, i) {
                final comp = components[i];
                return GestureDetector(
                  onTap: () {
                    Navigator.pop(ctx);
                    askCtrl.text += comp.prompt;
                    onInserted();
                  },
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color:
                          isDark ? AppColors.surface : const Color(0xFFF8F9FA),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.07)
                              : Dt.hairline),
                    ),
                    child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(comp.icon, size: 18, color: Dt.accent),
                          const SizedBox(height: 4),
                          Text(comp.name,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.plusJakartaSans(
                                  fontSize: 10, fontWeight: FontWeight.w600)),
                        ]),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    ),
  );
}
void showFrameworkSheet(BuildContext context) {
  const libraries = [
    'Auto',
    'shadcn/ui',
    'Tailwind CSS',
    'Lucide Icons',
    'Material UI'
  ];
  const systems = ['Modern', 'Retro', 'Enterprise', 'Minimalist', 'Playful'];
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (_) => SafeArea(
      child: DefaultTabController(
        length: 3,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Text(
                'Picking a framework preloads its starter skeleton (entry + config + README) — the AI then builds on it. Library and design shape every build.',
                style: TextStyle(fontSize: 12),
              ),
            ),
            TabBar(
              labelColor: Dt.accent,
              unselectedLabelColor: Theme.of(context).hintColor,
              indicatorColor: Dt.accent,
              labelStyle:
                  GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800),
              tabs: const [
                Tab(text: 'Framework'),
                Tab(text: 'Component'),
                Tab(text: 'Design'),
              ],
            ),
            SizedBox(
              height: 300,
              child: TabBarView(
                children: [
                  SingleChildScrollView(
                    child: Obx(() => _setupOptions(
                          options: webFrameworks,
                          selected: _c.framework.value,
                          withIcons: true,
                          onChanged: (v) {
                            // Selecting a framework preloads its skeleton
                            // bones (new project) or swaps an untouched
                            // scaffold — existing work is never overwritten.
                            if (v != null) _c.applyFrameworkSelection(v);
                          },
                        )),
                  ),
                  SingleChildScrollView(
                    child: Obx(() => _setupOptions(
                          options: libraries,
                          selected: _c.selectedLibrary.value,
                          onChanged: (v) {
                            if (v != null) _c.selectedLibrary.value = v;
                          },
                        )),
                  ),
                  SingleChildScrollView(
                    child: Obx(() => _setupOptions(
                          options: systems,
                          selected: _c.selectedDesignSystem.value,
                          onChanged: (v) {
                            if (v != null) _c.selectedDesignSystem.value = v;
                          },
                        )),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Done'),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    ),
  );
}

Widget _setupOptions({
  required List<String> options,
  required String selected,
  required ValueChanged<String?> onChanged,
  bool withIcons = false,
}) {
  return RadioGroup<String>(
    groupValue: selected,
    onChanged: onChanged,
    child: Column(
      children: [
        for (final o in options)
          RadioListTile<String>(
            dense: true,
            secondary: withIcons && frameworkIcons[o] != null
                ? Icon(frameworkIcons[o]!.icon,
                    size: 18, color: frameworkIcons[o]!.color)
                : null,
            title: Text(o,
                style: GoogleFonts.plusJakartaSans(fontSize: 14)),
            value: o,
            activeColor: Dt.accent,
          ),
      ],
    ),
  );
}

void showBuilderSettingsSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    builder: (_) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Builder Settings',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            Obx(() => SwitchListTile(
                  title: const Text('Live Preview Update'),
                  subtitle: const Text('Reload preview as AI writes'),
                  value: _c.enableLivePreview.value,
                  onChanged: (v) => _c.enableLivePreview.value = v,
                )),
            Obx(() => SwitchListTile(
                  title: const Text('Browser Automation'),
                  subtitle: const Text(
                      'After each build, AI screenshots the preview, reviews it visually, and fixes issues itself. Screenshots appear in chat.'),
                  value: _c.browserAutomation.value,
                  onChanged: (v) => _c.browserAutomation.value = v,
                )),
            Obx(() => SwitchListTile(
                  title: const Text('Word wrap'),
                  subtitle: const Text(
                      'Wrap long code lines in the editor (VS Code style). Off = horizontal scrolling.'),
                  value: _c.wordWrap.value,
                  onChanged: (v) => _c.wordWrap.value = v,
                )),
            Obx(() => SwitchListTile(
                  title: const Text('Preview diagnostics card'),
                  subtitle: const Text(
                      'Show the "project detected" steps strip below the preview (tap to expand).'),
                  value: _c.showPreviewDiagnostics.value,
                  onChanged: (v) => _c.showPreviewDiagnostics.value = v,
                )),
            Obx(() => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.fromLTRB(16, 14, 16, 6),
                      child: Text('Code editor theme',
                          style: TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w700)),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ChoiceChip(
                            label: const Text('Auto (app)'),
                            selected: _c.codeTheme.value == 'auto',
                            onSelected: (v) {
                              if (v) _c.codeTheme.value = 'auto';
                            },
                          ),
                          for (final t in kEditorThemes)
                            ChoiceChip(
                              label: Row(mainAxisSize: MainAxisSize.min, children: [
                                Container(
                                  width: 14,
                                  height: 14,
                                  decoration: BoxDecoration(
                                    color: t.bg,
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(
                                        color: Colors.grey.withValues(
                                            alpha: 0.4)),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(t.name),
                              ]),
                              selected: _c.codeTheme.value == t.id,
                              onSelected: (v) {
                                if (v) _c.codeTheme.value = t.id;
                              },
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                )),
            Obx(() => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text('Live Update Throttle: ${_c.liveFlushThrottle.value}ms',
                          style: const TextStyle(fontSize: 13)),
                    ),
                    Slider(
                      value: _c.liveFlushThrottle.value.toDouble(),
                      min: 150,
                      max: 5000,
                      divisions: 20,
                      onChanged: _c.enableLivePreview.value
                          ? (v) => _c.liveFlushThrottle.value = v.toInt()
                          : null,
                    ),
                  ],
                )),
            const SizedBox(height: 12),
          ],
          ),
        ),
      ),
    ),
  );
}

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../controllers/settings_controller.dart';
import '../../core/colors.dart';
import '../../theme/design_tokens.dart';
import '../agent/agent_workspace_view.dart';
import '../ai_text_detector_view.dart';
import '../agent_ide_view.dart';
import '../battle_arena_view.dart';
import '../best_output/best_output_view.dart';
import '../cubicapp_builder_view.dart';
import '../cubicdata/datasheet_home_view.dart';
import '../cubicweb/browser_view.dart';
import '../documents/documents_home_view.dart';
import '../file_manager/file_manager_view.dart';
import '../runtime/runtime_setup_view.dart';
import '../slide_deck_view.dart';
import '../cubic_dns_benchmark_view.dart';
import '../cubic_repo_graph_view.dart';
import '../terminal/terminal_view.dart';
import '../text_processing_toolkit_view.dart';
import '../translator_view.dart';
import '../typing_speed_view.dart';

/// Explore Toolkit tab cards with category filters & detailed info sheet.

class _ToolSpec {
  final IconData icon;
  final String title;
  final String category;
  final String shortDescription;
  final String fullDescription;
  final List<String> features;
  final bool experimental;
  final Widget Function() open;

  const _ToolSpec({
    required this.icon,
    required this.title,
    required this.category,
    required this.shortDescription,
    required this.fullDescription,
    required this.features,
    this.experimental = false,
    required this.open,
  });
}

List<_ToolSpec> _toolSpecs() => [
      _ToolSpec(
        icon: LucideIcons.languages,
        title: 'CubicTranslator',
        category: 'Utilities',
        shortDescription:
            'Google-Translate-style offline translator powered by local AI.',
        fullDescription:
            'Offline translator using your local model (Qwen2.5-0.5B recommended). Supports 20 languages with auto-detection, real-time streaming translation, and complete privacy (nothing leaves your device).',
        features: const [
          '20 Languages supported with auto-detection',
          'Streaming translation response',
          '100% On-device privacy — no data leaves phone',
          'Fast local model execution'
        ],
        open: () => const TranslatorView(),
      ),
      _ToolSpec(
        icon: LucideIcons.bot,
        title: 'CubicAgent Workspace',
        category: 'AI & Agents',
        shortDescription:
            'All-in-one agent: build websites, APKs, refactor, debug — any coding task.',
        fullDescription:
            'Universal agentic workspace for every kind of coding work: build websites, build Android APKs on-device, refactor codebases, debug failing builds with an AI fix loop, run dev servers and previews. Chat with AI tool cards (detect_project, build_apk, verify_project, rename_symbol...), real PTY terminal jailed to the project folder, file editor, @-mentions, /commands, !shell escapes, AGENTS.md rules, checkpoints and per-file undo. Works with cloud or local models.',
        features: const [
          'Website + Android APK builds from one workspace',
          'build_apk / verify_project with AI debug-fix loop',
          'Rename-symbol & move refactors across files',
          'Real PTY Terminal jailed to workspace + live preview',
          'Cloud & On-device model support'
        ],
        experimental: true,
        open: () => const AgentWorkspaceView(),
      ),
      _ToolSpec(
        icon: LucideIcons.folderOpen,
        title: 'CubicFiles Manager',
        category: 'Docs & Files',
        shortDescription:
            'Full on-device file manager with storage stats & archives.',
        fullDescription:
            'Complete file manager for Android. Browse internal storage, categories, bookmarks, recents, list/grid views, hidden files, recursive search, multi-select file ops, ZIP compress/extract, storage statistics, and system integration.',
        features: const [
          'Internal Storage & Recents navigation',
          'ZIP Compress & Extract archives',
          'Recursive Search & Multi-select operations',
          'Storage breakdown statistics & bookmarks'
        ],
        open: () => const FileManagerView(),
      ),
      _ToolSpec(
        icon: LucideIcons.terminal,
        title: 'Terminal',
        category: 'Dev Tools',
        shortDescription:
            'Sandboxed on-device shell with streaming output.',
        fullDescription:
            'Sandboxed terminal shell environment with streaming stdout/stderr, command history, and safety filters. Destructive system commands are automatically blocked.',
        features: const [
          'Sandboxed execution environment',
          'Streaming terminal output & command history',
          'Automatic safety blocks on destructive commands'
        ],
        open: () => const TerminalView(),
      ),
      _ToolSpec(
        icon: LucideIcons.package,
        title: 'Runtime & Toolchains',
        category: 'Dev Tools',
        shortDescription:
            'Ubuntu runtime plus Node, Python, JVM, C/C++ & PHP.',
        fullDescription:
            'Core Ubuntu runtime and development toolchains for Android & Desktop. Includes Node.js, Python, Java/JVM, C/C++, and PHP toolchain bundles that feed the embedded terminal and AI agent shell.',
        features: const [
          'Core PRoot Ubuntu Runtime',
          'Node.js, Python, JVM, C/C++, PHP bundles',
          'Feeds Terminal and Agent workspace shells'
        ],
        open: () => const RuntimeSetupView(),
      ),
      _ToolSpec(
        icon: LucideIcons.swords,
        title: 'Battle Arena',
        category: 'AI & Agents',
        shortDescription:
            'Race up to 4 AI models on one prompt side-by-side.',
        fullDescription:
            'Race multiple AI models on a single prompt simultaneously or sequentially. Features a live monitor that ranks finish order, response speed, and length, then declares an overall winning model.',
        features: const [
          'Side-by-side multi-model comparison',
          'Live monitor tracking finish order & speed',
          'Automatic winner declaration & performance metrics'
        ],
        open: () => const BattleArenaView(),
      ),
      _ToolSpec(
        icon: LucideIcons.sparkles,
        title: 'Best Artificial Output',
        category: 'AI & Agents',
        shortDescription:
            'Council of AI models debates, peer-rates & merges one best answer.',
        fullDescription:
            'Best Artificial Output runs a council of 2–4 cloud models on one prompt: every model answers independently, reads and critiques every other model by name, then sees the full peer marking board, debates and may revise, and finally votes on the final answers. Animated colorful flows show who is reading, replying to or rating whom. A user-chosen backup (helper) model takes over any failed model’s work and continues it through every later step. Each model shows a vote percentage (average peer score × 10, not normalized) alongside per-pair ratings, and the top-rated model merges the strongest points into a final consensus answer.',
        features: const [
          '2–4 models answer, read all peers & critique by name',
          'Animated colorful wire + live named debate feed with scores',
          'Pairwise peer rating matrix shown back to every model + vote %',
          'Backup helper continues any failed model’s work',
          'Top-rated model merges the final consensus answer'
        ],
        open: () => const BestOutputView(),
      ),
      _ToolSpec(
        icon: LucideIcons.presentation,
        title: 'CubicSlide Maker',
        category: 'AI & Agents',
        shortDescription:
            'AI slide deck designer with Markdown & PDF export.',
        fullDescription:
            'Generate presentation slide decks from any topic using AI. Features Docs/Slides/PDF preview views, freehand element moving and resizing, manual photo attachments, per-slide regeneration, and exports to Markdown, PDF, or HTML.',
        features: const [
          'AI Topic-to-Slide Generation',
          'Freehand element move, resize & photo attach',
          'Per-slide AI regeneration',
          'Export Markdown, PDF & Web slides'
        ],
        open: () => const SlideDeckView(),
      ),
      _ToolSpec(
        icon: LucideIcons.terminalSquare,
        title: 'CubicWeb Builder',
        category: 'AI & Agents',
        shortDescription:
            'Agent IDE: build websites with live preview & auto-fix.',
        fullDescription:
            'Agentic web developer IDE. Describe a website in natural language and the AI builds files live with instant preview, console error auto-fixing, file explorer, and on-device static/ESM web server.',
        features: const [
          'Natural language website creation',
          'Live preview browser with auto-reload',
          'Console error auto-fixing agent loop',
          'On-device Static & ESM server'
        ],
        experimental: true,
        open: () => const AgentIdeView(),
      ),
      _ToolSpec(
        icon: LucideIcons.smartphone,
        title: 'CubicApp Builder',
        category: 'AI & Agents',
        shortDescription:
            'Android app builder with on-device Gradle build & APK install.',
        fullDescription:
            'Build native Android applications on device. Instant offline starter templates, saved projects, AI code edits in chat, on-device Gradle builds, direct APK installation, build console, Logcat, and manifest tools.',
        features: const [
          'On-device Gradle build & direct APK install',
          'Offline starter templates & project manager',
          'AI Chat editing & code generation',
          'Built-in Build Console & Logcat'
        ],
        experimental: true,
        open: () => const CubicAppBuilderView(),
      ),
      _ToolSpec(
        icon: LucideIcons.tableProperties,
        title: 'CubicDataSheet',
        category: 'Docs & Files',
        shortDescription:
            'Personal spreadsheet & docs space stored on device.',
        fullDescription:
            'On-device spreadsheet and document workspace. Supports formulas, cell locks with unlock mode, per-cell copy, cell notes, edit history, and local file storage.',
        features: const [
          'Formula calculation engine & cell formatting',
          'Cell locks & history tracking',
          '100% On-device storage with zero cloud dependence'
        ],
        open: () => const DataSheetHomeView(),
      ),
      _ToolSpec(
        icon: LucideIcons.fileText,
        title: 'CubicDocuments Converter',
        category: 'Docs & Files',
        shortDescription:
            'Convert, edit, compress, protect & summarize PDFs & Office docs.',
        fullDescription:
            'All-in-one PDF and Office document toolbox. Merge, split, rotate, convert Word/Excel/PowerPoint/JPG, OCR text extraction, PDF compression, digital signing, AI document summarization, and Automata Theory solver.',
        features: const [
          'PDF Merge, Split, Rotate & Compress',
          'Word, Excel, PPT, JPG conversions',
          'On-device OCR & image extraction',
          'AI Document Summarizer'
        ],
        open: () => const CubicDocumentsView(),
      ),
      _ToolSpec(
        icon: LucideIcons.gauge,
        title: 'CubicAI Text Detector & Humanizer',
        category: 'AI & Agents',
        shortDescription:
            'Measure AI writing probability on a rainbow meter and humanize text.',
        fullDescription:
            'Paste any essay, report, email or assignment. A rainbow analog 0–100 meter shows AI vs Human writing probability using an ensemble of stylometric signals and your configured AI model as a second judge. Humanize rewrites the text through your local or cloud model in up to two passes, aims to preserve facts/numbers/citations/markdown, and re-checks the score after each pass. Includes a full “How this tool works” info sheet.',
        features: const [
          'Rainbow 0–100 analog meter with needle, AI% and Human%',
          'Ensemble detection: burstiness, AI phrases, transitions, model judge',
          'Two-pass Humanize loop with automatic re-detection',
          'Works with local GGUF or configured cloud model',
          'Info sheet explaining detection, limits and fair use'
        ],
        open: () => const AiTextDetectorView(),
      ),
      _ToolSpec(
        icon: LucideIcons.keyboard,
        title: 'CubicType Speed Checker',
        category: 'Utilities',
        shortDescription:
            'Typing race with engine-start warm-up, live speed stats and record cars.',
        fullDescription:
            'Type a passage to race four cars: your present run, your past record, your lowest record and your best record. The engine only starts after you type continuously through READY, 1, 2, 3 — stall inside the countdown and the test is cancelled. Live stats show words per second, per millisecond and per nanosecond, sentences typed, every wrong keyword and wrong sentence, and both mistakes visibly cut your speed and score. Presets swap the vehicle and the environment: analog meter, car, bike or plane.',
        features: const [
          'Engine warm-up: READY → 1 → 2 → 3 with silencer smoke; stopping typing stalls it',
          'Four cars: present, past, lowest and best records on one track',
          'Words per second / millisecond / nanosecond, sentences and score',
          'Wrong keywords and wrong sentences listed, and they slow the car down',
          'Analog Meter (basic), Car, Bike and Plane presets with separate environments',
          'Info sheet explaining the plan, rules and limits'
        ],
        open: () => const TypingSpeedView(),
      ),
      _ToolSpec(
        icon: LucideIcons.type,
        title: 'TextProcessing Toolkit',
        category: 'Utilities',
        shortDescription:
            'All 165 text, crypto, image, PDF & dev tools — fully on-device.',
        fullDescription:
            'Complete native port of the TextProcessing Toolkit web app: 165 tools across 14 categories (core text tools, extractors, crypto & security, dev formatters, converters, web helpers, images, PDF imposition, network, math, measurement and advanced ciphers). Everything runs with on-device Dart logic — no network, no uploads. Includes interactive chronometer, camera capture, text/HTML editors, pixel picker, emoji picker, palette collection, graph calculator and a full scientific calculator.',
        features: const [
          '165 tools in 14 categories, searchable',
          'Text, extractors, ciphers & Unicode tools',
          'CryptoJS-compatible AES/3DES/RC4/Rabbit, bcrypt, RSA, BIP39, TOTP',
          'QR/barcode, palettes, image edits, favicons & PDF imposition',
          'Network, math, algebra, graphs & unit converters'
        ],
        open: () => const TextProcessingToolkitView(),
      ),
      _ToolSpec(
        icon: LucideIcons.gitBranch,
        title: 'CubicRepository Graph',
        category: 'Dev Tools',
        shortDescription:
            'Map any GitHub repo or local folder as an interactive dependency graph.',
        fullDescription:
            'Native port of the RepoGraph codebase mapping engine: paste a public GitHub URL or import local files/folders, then explore a dependency graph with 5 layouts, 12 shape arrangements, 17 colour themes and animated edge styles. Architecture intelligence covers file trees, circular dependencies, orphans, complexity scores, duplicate files, CI pipelines, env keys and TODO/FIXME notes. A security scanner flags exposed API keys, tokens, credentials, database URLs and private keys with masked matching, AI fix prompts and manual guides. Double-tap any node to inspect the code with highlighted findings. Export as PNG, SVG, PDF report, JSON or Markdown. Local ingestion is fully on-device — nothing is uploaded.',
        features: const [
          'GitHub URL load + on-device local folder/file ingest + demo project',
          'Interactive graph: zoom/pan, select, double-tap code inspector',
          'Architecture + Security intelligence panels with masked secrets',
          'Customise themes, layouts, shapes, edge styles & backgrounds',
          'Export PNG, SVG, PDF, JSON and Markdown reports'
        ],
        open: () => const CubicRepoGraphView(),
      ),
      _ToolSpec(
        icon: LucideIcons.gauge,
        title: 'CubicDNS Benchmark',
        category: 'Utilities',
        shortDescription:
            'Benchmark 294 global DNS resolvers with real DoH latency tests.',
        fullDescription:
            'Native NETPULSE-style DNS speed lab: 294 bundled providers across 89 countries and 7 regions with real DNS-over-HTTPS queries (no simulation). Run the full benchmark or test single providers, then explore the grid, sortable leaderboard, latency/reliability/score charts and an interactive world map. Provider details show IPv4/IPv6, DoH/DoT/Android Private DNS endpoints with copy actions, security score, privacy level and capability flags. The network profile fetches your public IP/geo, IPv6, VPN/datacenter heuristics, resolver guess and diagnostics, and results export to JSON, CSV, Markdown or PDF with a shareable top-3 summary.',
        features: const [
          'Real DoH tests (5 domains/provider) with reference scoring',
          '294 providers · 89 countries · filters + search',
          'Leaderboard, charts, world map, provider details',
          'Network profile: geo/IPv6/VPN/resolver/diagnostics',
          'Export JSON, CSV, Markdown, PDF + share top 3'
        ],
        open: () => const CubicDnsBenchmarkView(),
      ),
      _ToolSpec(
        icon: LucideIcons.globe,
        title: 'CubicWeb Browser',
        category: 'Utilities',
        shortDescription:
            'Private browser with built-in ad-blocker & page extractor.',
        fullDescription:
            'Privacy-focused in-app web browser with built-in ad & tracker blocking, no history logging, and one-tap page text extraction directly into your local AI model chat.',
        features: const [
          'Built-in Ad & Tracker Blocker',
          'No browsing history logged',
          'One-tap web page text extraction to AI chat'
        ],
        open: () => const BrowserView(),
      ),
    ];

Widget buildToolkitTab(BuildContext context, {String query = ''}) {
  return ToolkitTabContent(query: query);
}

class ToolkitTabContent extends StatefulWidget {
  final String query;
  const ToolkitTabContent({super.key, this.query = ''});

  @override
  State<ToolkitTabContent> createState() => _ToolkitTabContentState();
}

class _ToolkitTabContentState extends State<ToolkitTabContent> {
  String _selectedCategory = 'All';

  final List<String> _categories = const [
    'All',
    'AI & Agents',
    'Dev Tools',
    'Docs & Files',
    'Utilities',
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final q = widget.query.trim().toLowerCase();
    final specs = _toolSpecs();

    final filtered = specs.where((t) {
      final matchesQuery = q.isEmpty ||
          t.title.toLowerCase().contains(q) ||
          t.shortDescription.toLowerCase().contains(q) ||
          t.fullDescription.toLowerCase().contains(q);
      final matchesCategory =
          _selectedCategory == 'All' || t.category == _selectedCategory;
      return matchesQuery && matchesCategory;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (q.isEmpty) ...[
          Text(
            'AI power tools — same engine as chat, focused workspaces.',
            style: appFont(
              fontSize: 12.5,
              color: Theme.of(context).hintColor,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _categories.map((cat) {
                final isSelected = _selectedCategory == cat;
                final accent = Theme.of(context).primaryColor;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Text(
                      cat,
                      style: appFont(
                        fontSize: 12,
                        fontWeight:
                            isSelected ? FontWeight.w700 : FontWeight.w500,
                        color: isSelected
                            ? Colors.white
                            : Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    selected: isSelected,
                    onSelected: (_) {
                      setState(() {
                        _selectedCategory = cat;
                      });
                    },
                    selectedColor: accent,
                    backgroundColor: isDark
                        ? Colors.white.withValues(alpha: 0.06)
                        : Colors.black.withValues(alpha: 0.04),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: BorderSide(
                        color: isSelected
                            ? accent
                            : (isDark
                                ? Colors.white.withValues(alpha: 0.1)
                                : Colors.black.withValues(alpha: 0.08)),
                      ),
                    ),
                    showCheckmark: false,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 6),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 14),
        ] else ...[
          Text(
            '${filtered.length} result${filtered.length == 1 ? '' : 's'} for "${widget.query}"',
            style: appFont(
              fontSize: 12.5,
              color: Theme.of(context).hintColor,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 12),
        ],
        for (int i = 0; i < filtered.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          _toolkitCard(
            context,
            isDark,
            tool: filtered[i],
            onTap: () => Get.to(filtered[i].open),
            onInfoTap: () => _showToolDetailsSheet(context, filtered[i]),
          ),
        ],
        if (filtered.isEmpty) ...[
          const SizedBox(height: 32),
          Center(
            child: Text(
              'No tools match your criteria.',
              style: appFont(
                fontSize: 13,
                color: Theme.of(context).hintColor,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

Widget _toolkitCard(
  BuildContext context,
  bool isDark, {
  required _ToolSpec tool,
  required VoidCallback onTap,
  required VoidCallback onInfoTap,
}) {
  final isBold = Get.isRegistered<SettingsController>() &&
      Get.find<SettingsController>().isBoldTheme.value;
  final cardBg = Theme.of(context).cardColor;
  final accent = Theme.of(context).primaryColor;
  final textColor = Theme.of(context).colorScheme.onSurface;

  return Container(
    decoration: BoxDecoration(
      color: cardBg,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(
        color: isBold
            ? Colors.white.withValues(alpha: 0.15)
            : (isDark ? Colors.white.withValues(alpha: 0.07) : Dt.hairline),
      ),
    ),
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: isBold
                      ? Colors.white.withValues(alpha: 0.15)
                      : accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  tool.icon,
                  size: 22,
                  color: isBold ? Colors.white : accent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            tool.title,
                            style: appFont(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: textColor,
                            ),
                          ),
                        ),
                        if (tool.experimental) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: isBold
                                  ? Colors.white.withValues(alpha: 0.2)
                                  : AppColors.warning.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'EXPERIMENTAL',
                              style: appFont(
                                fontSize: 8,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.5,
                                color:
                                    isBold ? Colors.white : AppColors.warning,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      tool.shortDescription,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: appFont(
                        fontSize: 12.5,
                        height: 1.35,
                        color: isBold
                            ? Colors.white.withValues(alpha: 0.8)
                            : Theme.of(context).hintColor,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.05)
                            : Colors.black.withValues(alpha: 0.04),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        tool.category,
                        style: appFont(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).hintColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    icon: Icon(
                      LucideIcons.info,
                      size: 18,
                      color: isBold
                          ? Colors.white.withValues(alpha: 0.8)
                          : accent,
                    ),
                    tooltip: 'Tool details',
                    onPressed: onInfoTap,
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(),
                    padding: const EdgeInsets.all(6),
                  ),
                  const SizedBox(height: 8),
                  Icon(
                    LucideIcons.chevronRight,
                    size: 16,
                    color: isBold
                        ? Colors.white.withValues(alpha: 0.7)
                        : Theme.of(context).hintColor,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

void _showToolDetailsSheet(BuildContext context, _ToolSpec tool) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final accent = Theme.of(context).primaryColor;
  final isBold = Get.isRegistered<SettingsController>() &&
      Get.find<SettingsController>().isBoldTheme.value;

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) {
      return Container(
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border.all(
            color: isDark ? Colors.white.withValues(alpha: 0.1) : Dt.hairline,
          ),
        ),
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 12,
          bottom: MediaQuery.of(context).padding.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: Theme.of(context).hintColor.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: isBold
                        ? Colors.white.withValues(alpha: 0.15)
                        : accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    tool.icon,
                    size: 24,
                    color: isBold ? Colors.white : accent,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              tool.title,
                              style: appFont(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          if (tool.experimental) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.warning.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'EXPERIMENTAL',
                                style: appFont(
                                  fontSize: 8,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.5,
                                  color: AppColors.warning,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        tool.category,
                        style: appFont(
                          fontSize: 12,
                          color: accent,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(LucideIcons.x, size: 20),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(height: 1),
            const SizedBox(height: 16),
            Text(
              'About Workspace',
              style: appFont(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.3,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              tool.fullDescription,
              style: appFont(
                fontSize: 13.5,
                height: 1.5,
                color: Theme.of(context)
                    .colorScheme
                    .onSurface
                    .withValues(alpha: 0.85),
              ),
            ),
            if (tool.features.isNotEmpty) ...[
              const SizedBox(height: 18),
              Text(
                'Key Capabilities',
                style: appFont(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.3,
                ),
              ),
              const SizedBox(height: 10),
              Column(
                children: tool.features.map((feat) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          LucideIcons.checkCircle2,
                          size: 16,
                          color: accent,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            feat,
                            style: appFont(
                              fontSize: 12.5,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ],
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(LucideIcons.externalLink, size: 18),
                label: Text(
                  'Launch ${tool.title}',
                  style: appFont(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onPressed: () {
                  Navigator.pop(context);
                  Get.to(tool.open);
                },
              ),
            ),
          ],
        ),
      );
    },
  );
}

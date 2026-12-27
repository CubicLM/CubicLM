import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:lucide_icons/lucide_icons.dart';
import 'package:pdf/pdf.dart' as pdf;
import 'package:pdf/widgets.dart' as pw;
import 'package:url_launcher/url_launcher.dart';

import '../controllers/cloud_model_controller.dart';
import '../controllers/settings_controller.dart';
import '../services/cloud_service.dart';
import '../services/cubic_repo_graph_service.dart';
import '../services/inference_service.dart';
import '../widgets/model_switcher_sheet.dart';
import '../services/hive_service.dart';
import '../theme/design_tokens.dart';
import '../utils/export_file.dart';

part 'cubic_repo_graph/rg_home.dart';
part 'cubic_repo_graph/rg_theme_painters.dart';
part 'cubic_repo_graph/rg_canvas.dart';
part 'cubic_repo_graph/rg_side_panel.dart';
part 'cubic_repo_graph/rg_code_view.dart';
part 'cubic_repo_graph/rg_sheets.dart';
part 'cubic_repo_graph/rg_ai_sheet.dart';

/// CubicRepository Graph — native Repository Graph inside the Toolkit:
/// load any public GitHub repo or local files, map dependencies, inspect
/// architecture/security and export the graph. Mirrors the RepoGraph web
/// app feature set (github.com/CubicLM area) in pure Flutter.
class CubicRepoGraphView extends StatefulWidget {
  /// Optional HTTP client override (used by tests / custom networking).
  final http.Client? httpClient;
  const CubicRepoGraphView({super.key, this.httpClient});

  @override
  State<CubicRepoGraphView> createState() => _CubicRepoGraphViewState();
}

class RgDerived {
  final Map<String, RgComplexity> complexity;
  final List<String> orphans;
  final List<String> tests;
  final List<String> configs;
  final List<List<String>> cycles;
  final List<RgCodeNote> notes;
  final List<RgCiPipeline> pipelines;
  final List<({String file, List<String> keys})> envKeys;
  final Map<String, List<String>> duplicates;
  final List<({String folder, int files, int connections})> clusters;
  final Map<String, int> connections;
  final Map<String, int> imports;
  final Map<String, int> usedBy;
  final List<RgSecurityIssue> issues;
  final Map<String, List<RgSecurityIssue>> issuesByFile;
  final Map<String, RgFileNode> fileByPath;

  const RgDerived({
    required this.complexity,
    required this.orphans,
    required this.tests,
    required this.configs,
    required this.cycles,
    required this.notes,
    required this.pipelines,
    required this.envKeys,
    required this.duplicates,
    required this.clusters,
    required this.connections,
    required this.imports,
    required this.usedBy,
    required this.issues,
    required this.issuesByFile,
    required this.fileByPath,
  });

  factory RgDerived.build(RgProjectData project) {
    final stats = RgAnalysis.connectionStats(project);
    final issues = RgSecurity.scan(project.files);
    return RgDerived(
      complexity: {
        for (final c in RgAnalysis.computeComplexity(project.files)) c.file: c,
      },
      orphans: RgAnalysis.detectOrphans(
          project.files, project.dependencies, project.entryPoints),
      tests: RgAnalysis.detectTestFiles(project.files),
      configs: RgAnalysis.detectConfigFiles(project.files),
      cycles: RgAnalysis.detectCircularDeps(project.dependencies),
      notes: [
        for (final f in project.files) ...RgParser.extractNotes(f),
      ],
      pipelines: RgAnalysis.detectCiPipelines(project.files),
      envKeys: RgAnalysis.extractEnvKeys(project.files),
      duplicates: RgAnalysis.detectDuplicates(project.files),
      clusters: RgAnalysis.clusters(project),
      connections: stats.connections,
      imports: stats.imports,
      usedBy: stats.usedBy,
      issues: issues,
      issuesByFile: RgSecurity.groupByFile(issues),
      fileByPath: {for (final f in project.files) f.path: f},
    );
  }
}

class _CubicRepoGraphViewState extends State<CubicRepoGraphView>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  // ── ingest state ────────────────────────────────────────────────────
  final TextEditingController _urlController = TextEditingController();
  bool _loading = false;
  String _loadingMsg = '';
  double _loadingPct = 0;
  String? _error;
  int? _rateLimitResetMs;
  Timer? _rateTimer;
  Timer? _rateTick;

  // ── project + derived analysis ──────────────────────────────────────
  RgProjectData? _project;
  RgDerived? _derived;

  // ── graph appearance ────────────────────────────────────────────────
  String _themeId = 'app';
  String _layoutId = 'force';
  String _shapeId = 'auto';
  String _edgeStyle = 'bezier';
  String _bgPattern = 'dots';
  double _edgeOpacity = 0.8;
  double _edgeThickness = 2;
  String _animationSpeed = 'medium';
  String _colorBy = 'type';
  String _filter = 'all';

  // ── interaction state ───────────────────────────────────────────────
  String? _selectedNode;
  bool _presentation = false;
  final TransformationController _transformController =
      TransformationController();
  final GlobalKey _graphKey = GlobalKey();
  Size _viewport = const Size(800, 600);
  late final AnimationController _anim;

  // ── search / code view ──────────────────────────────────────────────
  String _searchQuery = '';
  bool _searchOpen = false;
  bool _pendingFit = false;
  String? _lastTapPath;
  DateTime? _lastTapAt;

  void _rebuild([VoidCallback? fn]) {
    setState(() {
      fn?.call();
    });
  }

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
        vsync: this, duration: const Duration(seconds: 3));
    _syncAnimation();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _rateTimer?.cancel();
    _rateTick?.cancel();
    _anim.dispose();
    _urlController.dispose();
    _transformController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _anim.stop();
    } else if (state == AppLifecycleState.resumed) {
      _syncAnimation();
    }
  }

  void _syncAnimation() {
    final speed = switch (_animationSpeed) {
      'slow' => 6,
      'fast' => 1,
      'medium' => 3,
      _ => 0,
    };
    if (speed <= 0) {
      _anim.stop();
    } else {
      _anim.duration = Duration(seconds: speed);
      if (!_anim.isAnimating) _anim.repeat();
    }
  }

  /// Resolves the active graph theme. The default 'app' theme follows the
  /// application light/dark mode and personalized accent; named presets
  /// override it (as in the reference customization panel).
  RgTheme _effectiveTheme() {
    if (_themeId != 'app') return rgThemeById(_themeId);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = cs.brightness == Brightness.dark;
    final accent = cs.primary == Colors.white ? Dt.accent : cs.primary;
    return RgTheme(
      id: 'app',
      label: 'Follow App',
      background: theme.scaffoldBackgroundColor,
      surface: isDark ? Dt.cardDark : Dt.card,
      border: Dt.hairline,
      text: cs.onSurface,
      muted: cs.onSurfaceVariant,
      accent: accent,
      isDark: isDark,
    );
  }

  // ── recent sessions (best-effort Hive) ──────────────────────────────
  static const _recentKey = 'rg_recent_sessions_v1';

  List<Map<String, dynamic>> _recentSessions() {
    try {
      if (!Get.isRegistered<HiveService>()) return const [];
      final raw = Get.find<HiveService>().settingsBox.get(_recentKey);
      if (raw is String && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          return decoded
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
      }
    } catch (_) {}
    return const [];
  }

  void _rememberSession(String name, String source) {
    try {
      if (!Get.isRegistered<HiveService>()) return;
      final list = _recentSessions()
          .where((r) => r['name'] != name)
          .toList();
      list.insert(0, {
        'name': name,
        'source': source,
        'time': DateTime.now().millisecondsSinceEpoch,
      });
      final trimmed = list.take(3).toList();
      Get.find<HiveService>()
          .settingsBox
          .put(_recentKey, jsonEncode(trimmed));
    } catch (_) {}
  }

  // ── loading actions ─────────────────────────────────────────────────
  void _setProgress(String msg, double fraction) {
    if (!mounted) return;
    setState(() {
      _loadingMsg = msg;
      _loadingPct = fraction.clamp(0.0, 1.0);
    });
  }

  Future<void> _loadFromGitHub([String? urlOverride]) async {
    final url = (urlOverride ?? _urlController.text).trim();
    if (url.isEmpty) {
      setState(() => _error = 'Enter a GitHub repository URL.');
      return;
    }
    _rateTimer?.cancel();
    _rateTick?.cancel();
    setState(() {
      _loading = true;
      _loadingMsg = 'Checking repository…';
      _loadingPct = 0;
      _error = null;
      _rateLimitResetMs = null;
    });
    try {
      final project = await CubicRepoGraphService.loadFromGitHub(
        url,
        client: widget.httpClient,
        onProgress: _setProgress,
      );
      if (!mounted) return;
      setState(() {
        _applyProject(project);
        _loading = false;
      });
      _rememberSession(project.name, 'github');
      _fitViewLater();
    } on RgException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message;
        _rateLimitResetMs = e.rateLimitResetMs;
      });
      if (e.rateLimitResetMs != null) _startRateTimer();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not load repository: $e';
      });
    }
  }

  void _startRateTimer() {
    _rateTick?.cancel();
    _rateTick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final reset = _rateLimitResetMs;
      if (reset == null || DateTime.now().millisecondsSinceEpoch >= reset) {
        _rateTick?.cancel();
        if (mounted) setState(() => _rateLimitResetMs = null);
      } else {
        setState(() {});
      }
    });
  }

  void _loadDemo() {
    setState(() {
      _error = null;
      _applyProject(CubicRepoGraphService.loadDemo());
    });
    _rememberSession('demo-app (demo)', 'demo');
    _fitViewLater();
  }

  void _applyProject(RgProjectData project) {
    _project = project;
    _derived = RgDerived.build(project);
    _selectedNode = null;
    _pendingFit = true;
    _searchQuery = '';
    _searchOpen = false;
    _presentation = false;
    _filter = 'all';
    _colorBy = 'type';
    _transformController.value = Matrix4.identity();
  }

  Future<void> _loadLocalFolder() async {
    setState(() {
      _error = null;
      _loading = true;
      _loadingMsg = 'Selecting folder…';
      _loadingPct = 0;
    });
    try {
      String? dirPath;
      try {
        dirPath = await FilePicker.getDirectoryPath();
      } catch (_) {
        dirPath = null;
      }
      if (dirPath == null) {
        if (mounted) {
          setState(() {
            _loading = false;
            _error =
                'Folder picker is not available on this device. Use "Select files" instead.';
          });
        }
        return;
      }
      final root = Directory(dirPath);
      final rootName = dirPath.replaceAll('\\', '/').split('/').last;
      final inputs = <RgLocalFileInput>[];
      const ignored = {
        'node_modules', '.git', '__pycache__', '.next', '.dart_tool', 'build',
        'dist', '.cache', '.idea', 'vendor', '.gradle', 'Pods', '.venv',
      };
      const maxFiles = 3000;
      const maxFileBytes = 500 * 1024;
      if (mounted) _setProgress('Scanning folder…', 0.1);
      await for (final entity in root.list(recursive: true, followLinks: false)) {
        if (entity is! File) continue;
        final rel = entity.path
            .substring(root.path.length)
            .replaceAll('\\', '/')
            .replaceFirst(RegExp(r'^/+'), '');
        final segments = rel.split('/');
        if (segments.any(ignored.contains)) continue;
        if (inputs.length >= maxFiles) break;
        int size;
        try {
          size = await entity.length();
        } catch (_) {
          continue;
        }
        Uint8List bytes;
        try {
          if (size > maxFileBytes) {
            bytes = Uint8List(0);
          } else {
            bytes = await entity.readAsBytes();
          }
        } catch (_) {
          continue;
        }
        inputs.add(RgLocalFileInput(
          path: '$rootName/$rel',
          name: entity.path.split(Platform.pathSeparator).last,
          bytes: bytes,
        ));
        if (inputs.length % 40 == 0 && mounted) {
          _setProgress('Scanning: $rel', 0.1 + 0.5 * (inputs.length % 300) / 300);
        }
      }
      if (inputs.isEmpty) {
        if (mounted) {
          setState(() {
            _loading = false;
            _error = 'No readable files found in that folder.';
          });
        }
        return;
      }
      _setProgress('Analysing ${inputs.length} files…', 0.8);
      final project = CubicRepoGraphService.loadFromFiles(
        inputs,
        projectName: rootName,
        onProgress: _setProgress,
      );
      if (!mounted) return;
      setState(() {
        _applyProject(project);
        _loading = false;
      });
      _rememberSession(project.name, 'local');
      _fitViewLater();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Folder import failed: $e';
      });
    }
  }

  Future<void> _loadLocalFiles() async {
    setState(() {
      _error = null;
      _loading = true;
      _loadingMsg = 'Selecting files…';
      _loadingPct = 0;
    });
    try {
      final result = await FilePicker.pickFiles(
        allowMultiple: true,
        withData: false,
      );
      if (result == null || result.files.isEmpty) {
        if (mounted) setState(() => _loading = false);
        return;
      }
      final inputs = <RgLocalFileInput>[];
      for (final file in result.files) {
        final path = file.path;
        if (path == null) continue;
        final f = File(path);
        Uint8List bytes;
        try {
          if (await f.length() > 500 * 1024) {
            bytes = Uint8List(0);
          } else {
            bytes = await f.readAsBytes();
          }
        } catch (_) {
          continue;
        }
        inputs.add(RgLocalFileInput(
          path: path.replaceAll('\\', '/'),
          name: file.name,
          bytes: bytes,
        ));
      }
      if (inputs.isEmpty) {
        if (mounted) {
          setState(() {
            _loading = false;
            _error = 'No readable files were selected.';
          });
        }
        return;
      }
      _setProgress('Analysing ${inputs.length} files…', 0.7);
      final project = CubicRepoGraphService.loadFromFiles(inputs);
      if (!mounted) return;
      setState(() {
        _applyProject(project);
        _loading = false;
      });
      _rememberSession(project.name, 'local');
      _fitViewLater();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'File import failed: $e';
      });
    }
  }

  void _goHome() {
    setState(() {
      _project = null;
      _derived = null;
      _selectedNode = null;
      _error = null;
    });
  }

  // ── visible graph + fit ─────────────────────────────────────────────
  List<RgFileNode> _visibleFiles() {
    final project = _project;
    final d = _derived;
    if (project == null || d == null) return const [];
    Iterable<RgFileNode> files = project.files.where((f) => !f.isBinary);
    if (_filter != 'all') {
      files = files.where((f) {
        switch (_filter) {
          case 'js':
            return ['.ts', '.tsx', '.js', '.jsx', '.mjs', '.cjs', '.dart']
                .contains(f.extension);
          case 'css':
            return ['.css', '.scss', '.less', '.sass'].contains(f.extension);
          case 'html':
            return ['.html', '.htm'].contains(f.extension);
          case 'config':
            return d.configs.contains(f.path);
          case 'tests':
            return d.tests.contains(f.path);
          case 'orphans':
            return d.orphans.contains(f.path);
          case 'entry':
            return f.isEntryPoint;
          default:
            return true;
        }
      });
    }
    final q = _searchQuery.trim().toLowerCase();
    if (_searchOpen && q.isNotEmpty) {
      files = files.where((f) =>
          f.path.toLowerCase().contains(q) ||
          f.name.toLowerCase().contains(q) ||
          f.language.toLowerCase().contains(q));
    }
    return files.toList();
  }

  Map<String, RgPoint> _positionsFor(List<RgFileNode> files) {
    final project = _project;
    if (project == null) return const {};
    final ids = files.map((f) => f.path).toList();
    final idSet = ids.toSet();
    final edges = project.dependencies
        .where((d) =>
            d.resolved && !d.isExternal && idSet.contains(d.source) && idSet.contains(d.target))
        .toList();
    return RgLayouts.compute(ids, edges, layout: _layoutId, shape: _shapeId);
  }

  void _fitViewLater() {
    WidgetsBinding.instance.addPostFrameCallback((_) => _fitView());
  }

  void _fitView() {
    final project = _project;
    if (project == null) return;
    final files = _visibleFiles();
    final positions = _positionsFor(files);
    if (positions.isEmpty) return;
    // Painter draws nodes at layout position + margin offset (160,160);
    // fit must be computed in those canvas coordinates.
    const margin = 160.0;
    var minX = double.infinity, minY = double.infinity;
    var maxX = -double.infinity, maxY = -double.infinity;
    for (final p in positions.values) {
      final cx = p.x + margin;
      final cy = p.y + margin;
      minX = math.min(minX, cx);
      minY = math.min(minY, cy);
      maxX = math.max(maxX, cx + rgNodeWidth);
      maxY = math.max(maxY, cy + rgNodeHeight);
    }
    const pad = 40.0;
    final w = maxX - minX + pad * 2;
    final h = maxY - minY + pad * 2;
    final vw = _viewport.width;
    // Reserve space for the bottom filter/colour controls overlay.
    final vh = math.max(220.0, _viewport.height - 120);
    if (w <= 0 || h <= 0 || vw <= 0 || _viewport.height <= 0) return;
    final scale = math.min(vw / w, vh / h).clamp(0.1, 1.2).toDouble();
    final dx = (vw - w * scale) / 2 - (minX - pad) * scale;
    final dy = (vh - h * scale) / 2 - (minY - pad) * scale;
    _transformController.value = Matrix4.diagonal3Values(scale, scale, 1)
      ..setTranslationRaw(dx, dy, 0);
    if (mounted) setState(() {});
  }

  Set<String> _connectedTo(String path) {
    final project = _project;
    final out = <String>{path};
    if (project == null) return out;
    for (final d in project.dependencies) {
      if (!d.resolved || d.isExternal) continue;
      if (d.source == path) out.add(d.target);
      if (d.target == path) out.add(d.source);
    }
    return out;
  }

  // ── code view / sheets ──────────────────────────────────────────────
  void _openCode(String path, {int? line}) {
    final project = _project;
    if (project == null) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => RgCodeViewSheet(
        project: project,
        initialPath: path,
        initialLine: line,
        theme: _effectiveTheme(),
        onOpenPath: (p, {int? line}) {
          Navigator.of(context).pop();
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _openCode(p, line: line);
          });
        },
      ),
    );
  }

  void _openIntelligence() {
    if (_project == null) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => RgIntelligenceSheet(
        project: _project!,
        derived: _derived!,
        onOpenCode: (path, {line}) {
          Navigator.of(context).pop();
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _openCode(path, line: line);
          });
        },
        onSelectNode: (path) {
          Navigator.of(context).pop();
          if (mounted) setState(() => _selectedNode = path);
        },
      ),
    );
  }

  void _openCustomize() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => StatefulBuilder(
        builder: (context, setSheetState) {
          void update(VoidCallback fn) {
            setState(fn);
            setSheetState(() {});
            _syncAnimation();
          }

          return RgCustomizeSheet(
            themeId: _themeId,
            layoutId: _layoutId,
            shapeId: _shapeId,
            edgeStyle: _edgeStyle,
            bgPattern: _bgPattern,
            edgeOpacity: _edgeOpacity,
            edgeThickness: _edgeThickness,
            animationSpeed: _animationSpeed,
            onTheme: (v) => update(() => _themeId = v),
            onLayout: (v) => update(() {
              _layoutId = v;
              _shapeId = 'auto';
            }),
            onShape: (v) => update(() => _shapeId = v),
            onEdgeStyle: (v) => update(() => _edgeStyle = v),
            onBgPattern: (v) => update(() => _bgPattern = v),
            onEdgeOpacity: (v) => update(() => _edgeOpacity = v),
            onEdgeThickness: (v) => update(() => _edgeThickness = v),
            onAnimationSpeed: (v) => update(() => _animationSpeed = v),
          );
        },
      ),
    );
  }

  Future<Uint8List?> _capturePng() async {
    try {
      final boundary = _graphKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) return null;
      final image = await boundary.toImage(pixelRatio: 2.5);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data?.buffer.asUint8List();
    } catch (_) {
      return null;
    }
  }

  void _openExport() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => RgExportSheet(
        project: _project!,
        derived: _derived!,
        positions: _positionsFor(_visibleFiles()),
        edgeStyle: _edgeStyle,
        edgeOpacity: _edgeOpacity,
        edgeThickness: _edgeThickness,
        dark: _effectiveTheme().isDark,
        capturePng: _capturePng,
      ),
    );
  }

  void _openGuide() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const RgGuideSheet(),
    );
  }

  void _openRepoInfo() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => RgRepoInfoSheet(project: _project!),
    );
  }

  void _openDeveloperProfile() {
    final meta = _project?.repoMeta;
    if (meta == null || meta.owner.isEmpty) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) =>
          RgDeveloperProfileSheet(username: meta.owner, client: widget.httpClient),
    );
  }

  void _openNodeContext(RgFileNode file) {
    final project = _project!;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => RgNodeContextSheet(
        file: file,
        project: project,
        derived: _derived!,
        onOpenCode: () {
          Navigator.of(sheetContext).pop();
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _openCode(file.path);
          });
        },
        onSelect: () {
          Navigator.of(sheetContext).pop();
          if (mounted) setState(() => _selectedNode = file.path);
        },
        onOpenPath: (p) {
          Navigator.of(sheetContext).pop();
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _openCode(p);
          });
        },
        onExplainAi: () {
          Navigator.of(sheetContext).pop();
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              rgOpenAiSheet(context,
                  project: project, filePath: file.path);
            }
          });
        },
      ),
    );
  }

  void _updateSelection(String? path) {
    setState(() => _selectedNode = (path == _selectedNode) ? null : path);
  }

  // ── build ───────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final theme = _effectiveTheme();
    final project = _project;
    return Scaffold(
      backgroundColor: project == null
          ? (Theme.of(context).brightness == Brightness.dark
              ? Dt.canvasDark
              : Dt.canvas)
          : theme.background,
      appBar: (project != null && _presentation) ? null : _buildAppBar(context),
      body: project == null || _derived == null
          ? _buildHome(context)
          : _buildGraphScreen(context),
    );
  }

  PreferredSizeWidget _buildAppBar(BuildContext context) {
    final project = _project;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (project == null) {
      return AppBar(
        backgroundColor: isDark ? Dt.canvasDark : Dt.canvas,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('CubicRepository Graph',
                style: appFont(fontWeight: FontWeight.w800, fontSize: 17)),
            Text('Codebase mapping engine — on-device',
                style: appFont(fontSize: 11, color: Dt.textSecondary)),
          ],
        ),
      );
    }
    final theme = _effectiveTheme();
    final iconColor = theme.text.withValues(alpha: 0.78);
    final actions = <Widget>[
      IconButton(
        tooltip: 'Search files',
        icon: Icon(LucideIcons.search, size: 18, color: iconColor),
        onPressed: () => setState(() {
          _searchOpen = !_searchOpen;
          if (!_searchOpen) _searchQuery = '';
        }),
      ),
      IconButton(
        tooltip: 'Intelligence',
        icon: Icon(LucideIcons.network, size: 18, color: iconColor),
        onPressed: _openIntelligence,
      ),
      IconButton(
        tooltip: 'Customise',
        icon: Icon(LucideIcons.slidersHorizontal,
            size: 18, color: iconColor),
        onPressed: _openCustomize,
      ),
      PopupMenuButton<String>(
        icon: Icon(LucideIcons.moreVertical, size: 18, color: iconColor),
        onSelected: (v) {
          switch (v) {
            case 'home':
              _goHome();
            case 'dev':
              _openDeveloperProfile();
            case 'fit':
              _fitView();
            case 'export':
              _openExport();
            case 'info':
              _openRepoInfo();
            case 'present':
              setState(() => _presentation = !_presentation);
            case 'guide':
              _openGuide();
          }
        },
        itemBuilder: (_) => [
          const PopupMenuItem(
              value: 'export', child: Text('Export graph / report')),
          const PopupMenuItem(value: 'info', child: Text('Repository info')),
          PopupMenuItem(
              value: 'present',
              child: Text(_presentation
                  ? 'Exit presentation mode'
                  : 'Presentation mode')),
          const PopupMenuItem(value: 'fit', child: Text('Fit graph to view')),
          const PopupMenuItem(
              value: 'guide', child: Text('System deep dive — guide')),
          if (project.repoMeta != null && project.repoMeta!.owner.isNotEmpty)
            const PopupMenuItem(
                value: 'dev', child: Text('Developer profile')),
          const PopupMenuItem(value: 'home', child: Text('Load another repo')),
        ],
      ),
    ];
    return AppBar(
      backgroundColor: _effectiveTheme().background,
      elevation: 0,
      leading: IconButton(
        icon: Icon(LucideIcons.arrowLeft, color: iconColor),
        onPressed: _goHome,
        tooltip: 'Back to ingest',
      ),
      titleSpacing: 0,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(project.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: appFont(
                  color: theme.text, fontWeight: FontWeight.w800, fontSize: 16)),
          Text(
            '${project.branch.isEmpty ? 'local' : project.branch} · ${project.files.length} files · ${project.dependencies.length} links',
            style: appFont(fontSize: 10, color: theme.muted),
          ),
        ],
      ),
      actions: actions,
    );
  }
}

import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../controllers/chat_controller.dart';
import '../../controllers/settings_controller.dart';
import '../../services/code_interpreter_service.dart';
import '../../services/hive_service.dart';
import '../../core/colors.dart';
import '../../theme/design_tokens.dart';
import '../../utils/prompt_export.dart';
import '../../widgets/html_preview_page.dart';

part 'artifact_layouts.dart';
part 'artifact_previews.dart';

/// Claude-Canvas–style artifact renderer with split editor + live preview,
/// line numbers, "Ask AI" iteration, and persistent edits.
class ArtifactRenderer extends StatefulWidget {
  final String id;
  final List<Map<String, String>> versions;
  final VoidCallback onClose;

  const ArtifactRenderer({
    super.key,
    required this.id,
    required this.versions,
    required this.onClose,
  });

  @override
  State<ArtifactRenderer> createState() => _ArtifactRendererState();
}

class _ArtifactRendererState extends State<ArtifactRenderer> {
  late int _currentIndex;
  bool _isEditing = false;
  bool _isRunning = false;
  bool _showPreview = true;
  bool _showDiff = false;
  bool _showChart = false;
  bool _showConsole = false;
  bool _ideMode = false;
  late TextEditingController _editController;
  String _consoleOutput = '';
  Timer? _debounce;
  InAppWebViewController? _webController;

  // For the "Ask AI" feature.
  bool _showAskAi = false;
  final _askAiCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.versions.length - 1;
    _editController =
        TextEditingController(text: widget.versions[_currentIndex]['content']);
    _editController.addListener(() {
      if (mounted) setState(() {});
    });

    _showPreview = true;
  }

  @override
  void didUpdateWidget(covariant ArtifactRenderer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.versions.length != oldWidget.versions.length) {
      _currentIndex = widget.versions.length - 1;
      if (!_isEditing) {
        _editController.text = widget.versions[_currentIndex]['content'] ?? '';
      }
    }
  }

  @override
  void dispose() {
    _editController.dispose();
    _askAiCtrl.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  // ── Save with Hive persistence ──────────────────────────

  void _save() async {
    final ctrl = Get.find<ChatController>();
    
    if (_ideMode && ctrl.activeProjectFile.value != null) {
      try {
        await File(ctrl.activeProjectFile.value!).writeAsString(_editController.text);
        setState(() => _isEditing = false);
        Get.snackbar('Saved', 'File updated on disk', snackPosition: SnackPosition.BOTTOM);
        return;
      } catch (e) {
        Get.snackbar('Save Error', e.toString());
      }
    }

    ctrl.updateArtifact(widget.id, _editController.text);

    setState(() => _isEditing = false);
    HapticFeedback.lightImpact();
    Get.snackbar('Saved', 'Artifact updated',
        snackPosition: SnackPosition.BOTTOM,
        duration: const Duration(seconds: 1));
  }

  // ── Ask AI to iterate ───────────────────────────────────

  void _submitAskAi() {
    final instruction = _askAiCtrl.text.trim();
    if (instruction.isEmpty) return;

    final type = widget.versions[_currentIndex]['type'] ?? 'code';
    final content = _editController.text;
    final prompt =
        'Here is the current artifact:\n```$type\n$content\n```\n\nPlease modify it: $instruction';

    // Insert into chat composer and send.
    final ctrl = Get.find<ChatController>();
    ctrl.textController.text = prompt;
    ctrl.inputText.value = prompt;
    ctrl.sendMessage();

    setState(() {
      _showAskAi = false;
      _askAiCtrl.clear();
    });
  }

  // ── JS execution ────────────────────────────────────────

  void _runCode() async {
    final code = _editController.text;
    setState(() {
      _isRunning = true;
      _consoleOutput = '';
      _showConsole = true;
    });

    try {
      final interpreter = Get.find<CodeInterpreterService>();
      final result = await interpreter.executeJs(code);
      setState(() => _consoleOutput = result);
    } finally {
      if (mounted) setState(() => _isRunning = false);
    }
  }

  // ── Debounced live preview update ───────────────────────

  void _onCodeChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (!mounted || !_isEditing) return;
      _refreshPreview(value);
    });
  }

  void _syncToDisk() async {
    final ctrl = Get.find<ChatController>();
    final current = widget.versions[_currentIndex];
    final title = current['title'] ?? 'artifact.txt';
    final content = _editController.text;

    final projectId = ctrl.currentProjectId.value;
    if (projectId == null) {
      Get.snackbar('Project Required', 'Please select or create a project first.',
          snackPosition: SnackPosition.BOTTOM);
      return;
    }

    final project = ctrl.projects.firstWhereOrNull((p) => p.id == projectId);
    if (project == null) return;

    String? root = project.rootPath;

    if (root == null || root.isEmpty) {
      // Pick folder if not set
      final selected = await Get.find<ChatController>().pickProjectRoot(project);
      if (selected == null) return;
      root = selected;
    }

    try {
      final fileName = title.replaceAll(RegExp(r'[<>:"/\\|?*]'), '_');
      final file = File('$root${Platform.pathSeparator}$fileName');
      await file.writeAsString(content);
      
      Get.snackbar('Synced', 'Saved to $root',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: AppColors.success.withValues(alpha: 0.9),
          colorText: Colors.white);
      
      // Update project file list if new
      if (!project.filePaths.contains(file.path)) {
         final updated = project.copyWith(filePaths: [...project.filePaths, file.path]);
         ctrl.projects[ctrl.projects.indexOf(project)] = updated;
         Get.find<HiveService>().saveProject(project.id, updated.toMap());
         ctrl.invalidateProjectCache(project.id);
      }
    } catch (e) {
      Get.snackbar('Sync Failed', e.toString(),
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: AppColors.error.withValues(alpha: 0.9));
    }
  }

  void _refreshPreview(String content) {
    if (_webController == null) return;
    final type = widget.versions[_currentIndex]['type'];
    if (type == 'html') {
      _webController!.loadData(
          data: content,
          mimeType: 'text/html',
          encoding: 'utf-8',
          baseUrl: WebUri('https://localhost/'));
    } else if (type == 'mermaid') {
      final isDark = Theme.of(context).brightness == Brightness.dark;
      _webController!
          .loadData(data: _mermaidHtml(content, isDark), mimeType: 'text/html');
    }
  }

  // ── Build ───────────────────────────────────────────────

  /// Rebuild trigger for part-file extensions (setState is @protected).
  void applyState(VoidCallback fn) => setState(fn);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final current = widget.versions[_currentIndex];
    final type = current['type'];
    final title = current['title'] ?? 'Artifact';

    return Container(
      decoration: BoxDecoration(
        color: isDark ? Dt.canvasDark : Dt.canvas,
        border: Border(
          left: BorderSide(
            color: isDark
                ? Colors.white.withValues(alpha: 0.1)
                : Colors.black.withValues(alpha: 0.1),
            width: 1,
          ),
        ),
      ),
      child: Column(
        children: [
          _header(context, isDark, title, type),
          if (!_isEditing) _tabBar(isDark, type),
          if (widget.versions.length > 1) _historyBar(isDark),
          // Main content area.
          Expanded(
            child: _ideMode 
                ? _ideLayout(context, isDark)
                : (_isEditing
                    ? _editingLayout(
                        context, isDark, current['content'] ?? '', type)
                    : _body(context, isDark, current['content'] ?? '', type)),
          ),
          // Console panel.
          if (_showConsole && _consoleOutput.isNotEmpty) _consolePanel(isDark),
          // Ask AI overlay.
          if (_showAskAi) _askAiBar(isDark),
        ],
      ),
    );
  }

  void _openFullPreview(String title) {
    try {
      final code = _editController.text;
      if (code.trim().isEmpty) return;
      Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(
          builder: (_) => HtmlPreviewPage(code: code, title: title),
        ),
      );
    } catch (e) {
      Get.snackbar('Preview unavailable', '$e',
          snackPosition: SnackPosition.BOTTOM);
    }
  }

}

// ── Line Number Gutter ─────────────────────────────────────

class _LineNumberGutter extends StatefulWidget {
  final TextEditingController controller;
  final bool isDark;

  const _LineNumberGutter({required this.controller, required this.isDark});

  @override
  State<_LineNumberGutter> createState() => _LineNumberGutterState();
}

class _LineNumberGutterState extends State<_LineNumberGutter> {
  int _lineCount = 1;

  @override
  void initState() {
    super.initState();
    _lineCount = _countLines();
    widget.controller.addListener(_update);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_update);
    super.dispose();
  }

  void _update() {
    final count = _countLines();
    if (count != _lineCount) {
      setState(() => _lineCount = count);
    }
  }

  int _countLines() {
    final text = widget.controller.text;
    if (text.isEmpty) return 1;
    return '\n'.allMatches(text).length + 1;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      color: widget.isDark
          ? Colors.white.withValues(alpha: 0.02)
          : Colors.black.withValues(alpha: 0.02),
      padding: const EdgeInsets.only(top: 8, right: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: List.generate(
          _lineCount.clamp(1, 500),
          (i) => SizedBox(
            height: 19.5, // Match FiraCode fontSize:13 * lineHeight:1.5
            child: Text(
              '${i + 1}',
              style: GoogleFonts.firaCode(
                fontSize: 11,
                color: Dt.textSecondary,
              ),
              textAlign: TextAlign.right,
            ),
          ),
        ),
      ),
    );
  }
}

// ── Bracket Auto-Close Formatter ───────────────────────────

class _BracketAutoCloseFormatter extends TextInputFormatter {
  static const _pairs = {
    '(': ')',
    '{': '}',
    '[': ']',
    '<': '>',
    '"': '"',
    "'": "'",
  };

  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    if (newValue.text.length != oldValue.text.length + 1) return newValue;

    final inserted = newValue.text[newValue.selection.baseOffset - 1];
    final closing = _pairs[inserted];

    if (closing != null) {
      final before = newValue.text.substring(0, newValue.selection.baseOffset);
      final after = newValue.text.substring(newValue.selection.baseOffset);
      return TextEditingValue(
        text: '$before$closing$after',
        selection:
            TextSelection.collapsed(offset: newValue.selection.baseOffset),
      );
    }

    return newValue;
  }
}

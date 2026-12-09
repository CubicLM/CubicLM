import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../controllers/agent_controller.dart';
import '../../core/colors.dart';
import '../../services/agent_workspace.dart';
import '../../services/cloud_service.dart';
import '../../theme/design_tokens.dart';
import '../../utils/app_snackbar.dart';
import '../../utils/syntax_highlight.dart';

/// File cards + template/component models for the Files pane.
class WebComponent {
  final String name;
  final IconData icon;
  final String prompt;
  const WebComponent(this.name, this.icon, this.prompt);
}

/// Live streaming file card: read-only highlighted view of the code
/// AS the AI writes it.
class StreamingFileCard extends StatefulWidget {
  final String path;
  final bool isDark;
  final String themeId;
  const StreamingFileCard(
      {super.key,
      required this.path,
      required this.isDark,
      this.themeId = 'auto'});

  @override
  State<StreamingFileCard> createState() => StreamingFileCardState();
}

class StreamingFileCardState extends State<StreamingFileCard> {
  final _scroll = ScrollController();
  int _shown = 0;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Get.find<AgentController>();
    return Obx(() {
      final content = c.streamingFiles[widget.path] ?? '';
      if (content.length != _shown) {
        _shown = content.length;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scroll.hasClients && _scroll.position.maxScrollExtent > 0) {
            _scroll.jumpTo(_scroll.position.maxScrollExtent);
          }
        });
      }
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: editorThemeById(widget.themeId)?.bg ??
              const Color(0xFF0D0D10),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Dt.accent.withValues(alpha: 0.4)),
        ),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(children: [
                Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                        shape: BoxShape.circle, color: Dt.accent)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(widget.path,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.firaCode(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFFE0E0E6))),
                ),
                Text('${(content.length / 1024).toStringAsFixed(1)} KB',
                    style: GoogleFonts.firaCode(
                        fontSize: 10, color: const Color(0xFF707076))),
              ]),
              const SizedBox(height: 10),
              Container(
                constraints: const BoxConstraints(maxHeight: 360),
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: LineNumberWrapper(
                  content: content,
                  isDark: true,
                  scrollController: _scroll,
                  child: SelectableText.rich(
                    buildHighlightedSpan(highlight(content, widget.path,
                        isDark: true,
                        palette: SyntaxPalette(true,
                            spec: editorThemeById(widget.themeId)))),
                    style: GoogleFonts.firaCode(fontSize: 11.5, height: 1.5),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(children: [
                const SizedBox(
                  width: 10,
                  height: 10,
                  child: CircularProgressIndicator(strokeWidth: 1.5),
                ),
                const SizedBox(width: 8),
                Text('AI is writing… edits unlock when done',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF707076))),
              ]),
            ]),
      );
    });
  }
}

/// File editor card: owns its controller so parent rebuilds never wipe
/// in-progress edits. Save writes through the workspace service.
class FileEditorCard extends StatefulWidget {
  final String path;
  final String initial;
  final bool isDark;

  /// True in the full-pane editor: the code area expands to fill the
  /// available height instead of the compact 400px preview box.
  final bool fillHeight;

  /// VS Code style word wrap: long lines wrap onto visual rows.
  /// Off = single-line rows with horizontal scrolling.
  final bool wordWrap;

  /// Code theme preset id ('auto' follows the app theme).
  final String themeId;
  const FileEditorCard({
    super.key,
    required this.path,
    required this.initial,
    required this.isDark,
    this.fillHeight = false,
    this.wordWrap = true,
    this.themeId = 'auto',
  });

  @override
  State<FileEditorCard> createState() => FileEditorCardState();
}

class FileEditorCardState extends State<FileEditorCard> {
  late final SyntaxHighlightingController _ctrl;
  late String _savedText;
  bool _dirty = false;

  // ── Undo / redo ───────────────────────────────────────────────
  final _undoStack = <String>[];
  final _redoStack = <String>[];
  bool _historyOp = false;
  static const _maxHistory = 200;

  bool get _canUndo => _undoStack.isNotEmpty;
  bool get _canRedo => _redoStack.isNotEmpty;

  String? _lastText;

  /// Snapshot the PREVIOUS text before a change lands. Called from
  /// the text listener with the new text; the previous value is the
  /// undo target. (Pushing the new text itself made Undo a no-op.)
  void _pushUndo(String newText) {
    if (_historyOp) {
      _lastText = newText;
      return;
    }
    final prev = _lastText ?? _savedText;
    if (prev == newText) {
      _lastText = newText;
      return;
    }
    _undoStack.add(prev);
    if (_undoStack.length > _maxHistory) _undoStack.removeAt(0);
    _redoStack.clear();
    _lastText = newText;
  }

  void _undo() {
    if (!_canUndo) return;
    _historyOp = true;
    _redoStack.add(_ctrl.text);
    final prev = _undoStack.removeLast();
    _ctrl.value = TextEditingValue(
      text: prev,
      selection: TextSelection.collapsed(offset: prev.length),
    );
    _lastText = prev;
    _historyOp = false;
    if (mounted) setState(() {});
  }

  void _redo() {
    if (!_canRedo) return;
    _historyOp = true;
    _undoStack.add(_ctrl.text);
    final next = _redoStack.removeLast();
    _ctrl.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
    _lastText = next;
    _historyOp = false;
    if (mounted) setState(() {});
  }
  bool _viewMode = false; // false = edit, true = highlighted view
  final _aiEditCtrl = TextEditingController();
  Timer? _ghostTimer;
  bool _requestingGhost = false;

  void _onTextChanged() {
    if (!mounted) return;
    _pushUndo(_ctrl.text);
    setState(() {
      _dirty = _ctrl.text != _savedText;
    });
    
    // Ghost Autocomplete Logic
    _ghostTimer?.cancel();
    if (_ctrl.text.isNotEmpty && _ctrl.selection.isCollapsed && _ctrl.selection.baseOffset == _ctrl.text.length) {
      _ghostTimer = Timer(const Duration(milliseconds: 1200), _fetchGhostSuggestion);
    } else {
      if (_ctrl.ghostText != null) {
        setState(() => _ctrl.ghostText = null);
      }
    }
  }

  Future<void> _fetchGhostSuggestion() async {
    if (_requestingGhost || !mounted) return;
    _requestingGhost = true;
    
    try {
      final prompt = 'Complete the following code in "${widget.path}". Return ONLY the next 1-3 lines of code. No prose.\n\nCODE:\n${_ctrl.text}';
      
      final cloud = Get.find<CloudService>();
      final suggestion = await cloud.sendMessage(
        messages: [{'role': 'user', 'content': prompt}],
        maxTokens: 50,
        includeTools: false,
      );
      
      if (mounted && suggestion.trim().isNotEmpty && !suggestion.startsWith('```')) {
        setState(() => _ctrl.ghostText = suggestion);
      }
    } catch (_) {
    } finally {
      _requestingGhost = false;
    }
  }

  // Ghost-text accept (Tab) removed with CallbackShortcuts — mobile
  // keyboards have no Tab key; suggestion stays visual-only for now.
  // ignore: unused_element
  void _acceptGhost() {
    if (_ctrl.ghostText != null) {
      final text = _ctrl.text + _ctrl.ghostText!;
      _ctrl.text = text;
      _ctrl.selection = TextSelection.collapsed(offset: text.length);
      setState(() => _ctrl.ghostText = null);
    }
  }

  void _showAiEditDialog() {
    final selection = _ctrl.selection.textInside(_ctrl.text);
    if (selection.trim().isEmpty) {
      AppSnackbar.showTop('Select Text', 'Highlight some code first to use AI Edit.');
      return;
    }

    Get.dialog(
      AlertDialog(
        title: const Row(
          children: [
            Icon(LucideIcons.sparkles, size: 20, color: Dt.accent),
            SizedBox(width: 10),
            Text('AI Inline Edit'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                selection.length > 100 ? '${selection.substring(0, 100)}...' : selection,
                style: GoogleFonts.firaCode(fontSize: 10, color: Colors.grey),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _aiEditCtrl,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'e.g., refactor to arrow function, add comments...',
                border: OutlineInputBorder(),
              ),
              onSubmitted: (_) => _performAiEdit(selection),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Get.back(), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Dt.accent),
            onPressed: () => _performAiEdit(selection),
            child: const Text('Edit with AI'),
          ),
        ],
      ),
    );
  }

  void _performAiEdit(String selection) {
    final prompt = _aiEditCtrl.text.trim();
    if (prompt.isEmpty) return;
    Get.back();
    Get.find<AgentController>().inlineEdit(widget.path, selection, prompt);
    _aiEditCtrl.clear();
  }

  EditorThemeSpec? get _spec => editorThemeById(widget.themeId);

  @override
  void initState() {
    super.initState();
    _savedText = widget.initial;
    _lastText = widget.initial;
    _ctrl = SyntaxHighlightingController(text: widget.initial, path: widget.path);
    _ctrl.themeSpec = _spec;
    _ctrl.addListener(_onTextChanged);
  }

  @override
  void didUpdateWidget(FileEditorCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.themeId != widget.themeId) {
      _ctrl.themeSpec = _spec;
    }
  }

  Future<void> _save() async {
    final ws = Get.find<AgentWorkspaceService>();
    final ac = Get.find<AgentController>();
    final pid = ac.project.value?.id;
    if (pid == null) return;
    final err = await ws.writeFile(pid, widget.path, _ctrl.text);
    if (!mounted) return;
    if (err != null) {
      AppSnackbar.showTop('Save failed', err);
      return;
    }
    _savedText = _ctrl.text;
    await ac.notifyFilesChanged();
    if (mounted) setState(() => _dirty = false);
    AppSnackbar.showTop('Saved', widget.path, logHistory: false);
  }

  @override
  void dispose() {
    _ghostTimer?.cancel();
    _ctrl.removeListener(_onTextChanged);
    _ctrl.dispose();
    _aiEditCtrl.dispose();
    super.dispose();
  }

  /// Edit-mode body: ONE vertical scroller, gutter + wrapping text
  /// field side by side. (The previous horizontal-scroller layout
  /// swallowed taps — the field never gained focus, so manual edits
  /// were impossible.) Gutter cells grow with hard-wrapped lines so
  /// numbers stay aligned with their logical line.
  /// No-wrap editing: gutter + horizontally scrolling single-line
  /// rows (VS Code wordWrap off). Width follows the longest line.
  Widget _editBodyNoWrap() {
    final lines = _ctrl.text.split('\n');
    var longest = 0;
    for (final l in lines) {
      if (l.length > longest) longest = l.length;
    }
    final editWidth = (longest * 7.3 + 48).clamp(320.0, 6000.0);
    final lineDigits = lines.length.toString().length;
    final gutterWidth = lineDigits * 8.0 + 32.0;
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 32),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: gutterWidth,
            padding: const EdgeInsets.only(top: 12, right: 12),
            decoration: BoxDecoration(
              color: _spec?.gutterBg ??
                  (widget.isDark
                      ? const Color(0xFF0F0F14)
                      : Colors.black.withValues(alpha: 0.03)),
              border: Border(
                right: BorderSide(
                  color: widget.isDark
                      ? Colors.white10
                      : Colors.black.withValues(alpha: 0.05),
                ),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < lines.length; i++)
                  SizedBox(
                    height: 18.0,
                    child: Text(
                      '${i + 1}',
                      style: GoogleFonts.firaCode(
                        fontSize: 12 * 0.85,
                        fontWeight: FontWeight.w500,
                        color: _spec?.plain.withValues(alpha: 0.45) ??
                            (widget.isDark
                                ? Colors.white24
                                : Colors.black26),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: SizedBox(
                width: editWidth,
                child: TextField(
                  controller: _ctrl,
                  maxLines: null,
                  scrollPhysics: const NeverScrollableScrollPhysics(),
                  keyboardType: TextInputType.multiline,
                  style: GoogleFonts.firaCode(
                      fontSize: 12, height: 1.5, color: _spec?.plain),
                  decoration: const InputDecoration.collapsed(hintText: ''),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _editBody(BuildContext context) {
    if (!widget.wordWrap) return _editBodyNoWrap();
    final lines = _ctrl.text.split('\n');
    final lineDigits = lines.length.toString().length;
    final gutterWidth = lineDigits * 8.0 + 32.0;
    // Approximate text width from the screen (LayoutBuilder removed:
    // suspected in tap-focus failure, and an estimate suffices for
    // gutter wrap alignment).
    final availWidth = (MediaQuery.sizeOf(context).width -
            gutterWidth -
            32 -
            48)
        .clamp(80.0, 100000.0);
    final charsPerLine = (availWidth / 7.3).floor().clamp(8, 100000);
    return SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 32),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: gutterWidth,
              padding: const EdgeInsets.only(top: 12, right: 12),
              decoration: BoxDecoration(
                color: _spec?.gutterBg ??
                    (widget.isDark
                        ? const Color(0xFF0F0F14)
                        : Colors.black.withValues(alpha: 0.03)),
                border: Border(
                  right: BorderSide(
                    color: widget.isDark
                        ? Colors.white10
                        : Colors.black.withValues(alpha: 0.05),
                  ),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var i = 0; i < lines.length; i++)
                    SizedBox(
                      height: 18.0 *
                          ((lines[i].length / charsPerLine)
                              .ceil()
                              .clamp(1, 9999)),
                      child: Text(
                        '${i + 1}',
                        style: GoogleFonts.firaCode(
                          fontSize: 12 * 0.85,
                          fontWeight: FontWeight.w500,
                          color: _spec?.plain.withValues(alpha: 0.45) ??
                              (widget.isDark
                                  ? Colors.white24
                                  : Colors.black26),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: TextField(
                  controller: _ctrl,
                  maxLines: null,
                  keyboardType: TextInputType.multiline,
                  style: GoogleFonts.firaCode(
                      fontSize: 12, height: 1.5, color: _spec?.plain),
                  decoration: const InputDecoration.collapsed(hintText: ''),
                ),
              ),
            ),
          ],
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final codeBox = Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: _spec?.bg ??
            (widget.isDark
                ? const Color(0xFF16161E)
                : const Color(0xFFF8F9FB)),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: widget.isDark ? Colors.white.withValues(alpha: 0.03) : Dt.hairline,
        ),
      ),
      child: _viewMode
          ? LineNumberWrapper(
              content: _ctrl.text,
              isDark: widget.isDark,
              child: SelectableText.rich(
                buildHighlightedSpan(highlight(_ctrl.text, widget.path,
                    isDark: _spec?.isDark ?? widget.isDark,
                    palette:
                        SyntaxPalette(widget.isDark, spec: _spec))),
                style: GoogleFonts.firaCode(fontSize: 12, height: 1.5),
              ),
            )
          : _editBody(context),
    );

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: widget.isDark ? AppColors.surface : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: widget.isDark
                ? Colors.white.withValues(alpha: 0.07)
                : Dt.hairline),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: widget.isDark ? 0.2 : 0.03),
            blurRadius: 10,
            offset: const Offset(0, 2),
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize:
            widget.fillHeight ? MainAxisSize.max : MainAxisSize.min,
        children: [
        Row(children: [
          const Icon(LucideIcons.fileCode, size: 16, color: Dt.accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(widget.path,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 13, fontWeight: FontWeight.w800)),
          ),
          if (_dirty)
            Container(
              margin: const EdgeInsets.only(right: 6),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: Dt.accent.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text('Unsaved',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: Dt.accent)),
            ),
          _actionIcon(LucideIcons.undo2, 'Undo', _canUndo ? _undo : () {},
              color: _canUndo ? null : Colors.grey.withValues(alpha: 0.4)),
          _actionIcon(LucideIcons.redo2, 'Redo', _canRedo ? _redo : () {},
              color: _canRedo ? null : Colors.grey.withValues(alpha: 0.4)),
          _actionIcon(LucideIcons.copy, 'Copy', () {
            Clipboard.setData(ClipboardData(text: _ctrl.text));
            AppSnackbar.showTop('Copied', 'Code copied to clipboard', logHistory: false);
          }),
          _actionIcon(LucideIcons.sparkles, 'AI Edit', _showAiEditDialog, color: Dt.accent),
          // Icon-only view toggle: labeled button + Save overflowed
          // the toolbar by 36px once Undo/Redo joined the row.
          _actionIcon(
              _viewMode ? LucideIcons.pencil : LucideIcons.eye,
              _viewMode ? 'Edit' : 'Preview',
              () => setState(() => _viewMode = !_viewMode)),
          FilledButton.icon(
            onPressed: _dirty ? _save : null,
            icon: const Icon(LucideIcons.check, size: 14),
            label: const Text('Save'),
            style: FilledButton.styleFrom(
              backgroundColor: Dt.accent,
              foregroundColor: Colors.white,
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        if (widget.fillHeight)
          Expanded(child: codeBox)
        else
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 400),
            child: codeBox,
          ),
      ]),
    );
  }

  Widget _actionIcon(IconData icon, String tooltip, VoidCallback onTap, {Color? color}) {
    return Tooltip(
      message: tooltip,
      child: IconButton(
        visualDensity: VisualDensity.compact,
        icon: Icon(icon, size: 16, color: color),
        onPressed: onTap,
      ),
    );
  }
}

class FileNode {
  final String name;
  final String path;
  final bool isDir;
  final List<FileNode> children;
  bool isExpanded;

  FileNode({
    required this.name,
    required this.path,
    this.isDir = false,
    this.children = const [],
    this.isExpanded = false,
  });
}

class WebTemplate {
  final String name;
  final IconData icon;
  final String desc;
  final String prompt;
  final String framework;
  const WebTemplate(
      this.name, this.icon, this.desc, this.prompt, this.framework);
}

/// A wrapper that adds VS Code style line numbers to the left of its child.
class LineNumberWrapper extends StatelessWidget {
  final String content;
  final Widget child;
  final bool isDark;
  final double fontSize;
  final ScrollController? scrollController;

  /// First displayed line number (for tail previews of long files).
  final int startLine;

  const LineNumberWrapper({
    super.key,
    required this.content,
    required this.child,
    required this.isDark,
    this.fontSize = 12,
    this.scrollController,
    this.startLine = 1,
  });

  @override
  Widget build(BuildContext context) {
    final lines = content.split('\n');
    final lineCount = lines.length;
    final lineDigits = lineCount.toString().length;
    final gutterWidth = (lineDigits * 8.0) + 32.0; // More room for numbers
    
    return SingleChildScrollView(
      controller: scrollController,
      scrollDirection: Axis.vertical,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Line Numbers column (Sticky-ish)
          Container(
            width: gutterWidth,
            padding: const EdgeInsets.only(top: 12, right: 12),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF0F0F14) : Colors.black.withValues(alpha: 0.03),
              border: Border(right: BorderSide(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05))),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(lineCount, (i) {
                return SizedBox(
                  height: fontSize * 1.5, // Match line height (1.5)
                  child: Text(
                    '${startLine + i}',
                    style: GoogleFonts.firaCode(
                      fontSize: fontSize * 0.85,
                      fontWeight: FontWeight.w500,
                      color: isDark ? Colors.white24 : Colors.black26,
                    ),
                  ),
                );
              }),
            ),
          ),
          // Code content with horizontal scroll
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32), // More padding
              child: child,
            ),
          ),
        ],
      ),
    );
  }
}


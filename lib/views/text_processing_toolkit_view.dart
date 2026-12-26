import 'dart:async';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../services/text_processing_toolkit_service.dart';
import '../theme/design_tokens.dart';
import '../utils/export_file.dart';

part 'text_processing_toolkit/tpt_field_widgets.dart';
part 'text_processing_toolkit/tpt_result_preview.dart';
part 'text_processing_toolkit/tpt_special_screens.dart';
part 'text_processing_toolkit/tpt_sci_calc.dart';

/// Native TextProcessing Toolkit — all 165 reference tools reimplemented
/// in Dart. Browse by category, search, then run each tool on-device.
class TextProcessingToolkitView extends StatefulWidget {
  const TextProcessingToolkitView({super.key});

  @override
  State<TextProcessingToolkitView> createState() =>
      _TextProcessingToolkitViewState();
}

class _TextProcessingToolkitViewState
    extends State<TextProcessingToolkitView> {
  String _query = '';
  String _category = 'All';

  List<String> get _categories => ['All', ...tptCategories];

  List<TptTool> get _filtered {
    final q = _query.trim().toLowerCase();
    return tptTools.where((t) {
      if (_category != 'All' && t.category != _category) return false;
      if (q.isEmpty) return true;
      return t.name.toLowerCase().contains(q) ||
          t.slug.replaceAll('-', ' ').contains(q) ||
          t.tagline.toLowerCase().contains(q) ||
          t.keywords.any((k) => k.toLowerCase().contains(q));
    }).toList();
  }

  IconData _categoryIcon(String category) => switch (category) {
        'Core Tools' => LucideIcons.wrench,
        'Text Utilities' => LucideIcons.type,
        'Extractors' => LucideIcons.scissors,
        'Crypto & Security' => LucideIcons.lock,
        'Dev Tools' => LucideIcons.code2,
        'Converters' => LucideIcons.repeat,
        'Web' => LucideIcons.globe,
        'Images & Videos' => LucideIcons.image,
        'Development' => LucideIcons.gitBranch,
        'Network' => LucideIcons.network,
        'Math' => LucideIcons.calculator,
        'Measurement' => LucideIcons.ruler,
        'Data' => LucideIcons.database,
        'Advanced' => LucideIcons.sparkles,
        _ => LucideIcons.box,
      };

  void _openTool(TptTool tool) {
    final Widget screen = switch (tool.presentation) {
      TptPresentation.chronometer => const TptChronometerScreen(),
      TptPresentation.camera => const TptCameraScreen(),
      TptPresentation.textEditor => TptTextEditorScreen(tool: tool),
      TptPresentation.scratchpad => TptTextEditorScreen(tool: tool, scratchpad: true),
      TptPresentation.pixelPicker => const TptPixelPickerScreen(),
      TptPresentation.htmlEditor => const TptHtmlEditorScreen(),
      TptPresentation.sciCalc => const TptSciCalcScreen(),
      TptPresentation.emojiPicker => const TptEmojiPickerScreen(),
      TptPresentation.paletteCollection => const TptPaletteCollectionScreen(),
      _ => TptWorkbenchScreen(tool: tool),
    };
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final tools = _filtered;
    final grouped = <String, List<TptTool>>{};
    for (final t in tools) {
      (grouped[t.category] ??= []).add(t);
    }
    return Scaffold(
      backgroundColor: isDark ? Dt.canvasDark : Dt.canvas,
      appBar: AppBar(
        backgroundColor: isDark ? Dt.canvasDark : Dt.canvas,
        elevation: 0,
        title: Text(
          'TextProcessing Toolkit',
          style: appFont(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(104),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: Column(
              children: [
                TextField(
                  onChanged: (v) => setState(() => _query = v),
                  style: appFont(fontSize: 14),
                  decoration: InputDecoration(
                    hintText: 'Search 165 tools…',
                    hintStyle: appFont(fontSize: 14, color: Dt.textPlaceholder),
                    prefixIcon: const Icon(LucideIcons.search, size: 18),
                    filled: true,
                    fillColor: isDark ? Dt.cardDark : Dt.card,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                          color: isDark ? Dt.hairline : Dt.hairline),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 34,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _categories.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 6),
                    itemBuilder: (context, i) {
                      final cat = _categories[i];
                      final selected = cat == _category;
                      return ChoiceChip(
                        label: Text(cat, style: appFont(fontSize: 12)),
                        selected: selected,
                        onSelected: (_) => setState(() => _category = cat),
                        selectedColor: Dt.accent,
                        backgroundColor:
                            isDark ? Dt.pillMutedDark : Dt.pillMuted,
                        labelStyle: appFont(
                          fontSize: 12,
                          color: selected
                              ? Colors.white
                              : (isDark ? Colors.white70 : Dt.textPrimary),
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                        ),
                        showCheckmark: false,
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: tools.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  'No tools match your search.',
                  style: appFont(fontSize: 14, color: Dt.textSecondary),
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                for (final entry in grouped.entries) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(2, 16, 2, 8),
                    child: Row(
                      children: [
                        Icon(_categoryIcon(entry.key),
                            size: 16, color: Dt.accent),
                        const SizedBox(width: 6),
                        Text(
                          entry.key.toUpperCase(),
                          style: appFont(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                            color: Dt.textSecondary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${entry.value.length}',
                          style: appFont(fontSize: 11, color: Dt.textPlaceholder),
                        ),
                      ],
                    ),
                  ),
                  for (final tool in entry.value)
                    Card(
                      color: isDark ? Dt.cardDark : Dt.card,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: const BorderSide(color: Dt.hairline),
                      ),
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        key: ValueKey(tool.slug),
                        leading: CircleAvatar(
                          backgroundColor: Dt.accentMuted,
                          child: Icon(_categoryIcon(tool.category),
                              size: 18, color: Dt.accent),
                        ),
                        title: Text(tool.name,
                            style: appFont(
                                fontWeight: FontWeight.w600, fontSize: 14)),
                        subtitle: Text(tool.tagline,
                            style: appFont(
                                fontSize: 12, color: Dt.textSecondary),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis),
                        trailing:
                            const Icon(Icons.chevron_right, size: 18),
                        onTap: () => _openTool(tool),
                      ),
                    ),
                ],
              ],
            ),
    );
  }
}

/// Generic declarative workbench for most tools.
class TptWorkbenchScreen extends StatefulWidget {
  final TptTool tool;
  const TptWorkbenchScreen({super.key, required this.tool});

  @override
  State<TptWorkbenchScreen> createState() => _TptWorkbenchScreenState();
}

class _TptWorkbenchScreenState extends State<TptWorkbenchScreen> {
  final Map<String, TextEditingController> _controllers = {};
  final Map<String, bool> _toggles = {};
  final Map<String, String> _choices = {};
  final Map<String, String> _colors = {};
  final Map<String, List<TptFileData>> _files = {};
  bool _running = false;
  TptResult? _result;

  @override
  void initState() {
    super.initState();
    for (final field in widget.tool.fields) {
      switch (field.kind) {
        case TptFieldKind.text:
        case TptFieldKind.multiline:
        case TptFieldKind.number:
          _controllers[field.key] = TextEditingController(
              text: field.defaultValue?.toString() ?? '');
          break;
        case TptFieldKind.toggle:
          _toggles[field.key] = field.defaultValue == true ||
              field.defaultValue?.toString() == 'true';
          break;
        case TptFieldKind.choice:
          _choices[field.key] =
              field.defaultValue?.toString() ?? _firstChoice(field);
          break;
        case TptFieldKind.color:
          _colors[field.key] = field.defaultValue?.toString() ?? '#000000';
          break;
        case TptFieldKind.file:
          break;
      }
    }
  }

  String _firstChoice(TptField field) =>
      field.choices.isEmpty ? '' : field.choices.first.value;

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Map<String, dynamic> _collectInputs() {
    final inputs = <String, dynamic>{};
    for (final field in widget.tool.fields) {
      switch (field.kind) {
        case TptFieldKind.text:
        case TptFieldKind.multiline:
          inputs[field.key] = _controllers[field.key]?.text ?? '';
          break;
        case TptFieldKind.number:
          final raw = _controllers[field.key]?.text.trim() ?? '';
          inputs[field.key] = num.tryParse(raw) ?? raw;
          break;
        case TptFieldKind.toggle:
          inputs[field.key] = _toggles[field.key] ?? false;
          break;
        case TptFieldKind.choice:
          inputs[field.key] = _choices[field.key] ?? _firstChoice(field);
          break;
        case TptFieldKind.color:
          inputs[field.key] = _colors[field.key] ?? '#000000';
          break;
        case TptFieldKind.file:
          final files = _files[field.key] ?? const [];
          inputs[field.key] =
              field.multiple ? files : (files.isEmpty ? null : files.first);
          break;
      }
    }
    return inputs;
  }

  Future<void> _run() async {
    setState(() {
      _running = true;
      _result = null;
    });
    final result = await TextProcessingToolkitService.run(
        widget.tool.slug, _collectInputs());
    if (!mounted) return;
    setState(() {
      _running = false;
      _result = result;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark ? Dt.canvasDark : Dt.canvas,
      appBar: AppBar(
        backgroundColor: isDark ? Dt.canvasDark : Dt.canvas,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.tool.name,
                style: appFont(fontWeight: FontWeight.w800, fontSize: 17)),
            Text(widget.tool.category,
                style: appFont(fontSize: 11, color: Dt.textSecondary)),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Text(widget.tool.tagline,
              style: appFont(fontSize: 13, color: Dt.textSecondary)),
          const SizedBox(height: 16),
          for (final field in widget.tool.fields)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _buildField(field),
            ),
          const SizedBox(height: 4),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _running ? null : _run,
              icon: _running
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(LucideIcons.play, size: 16),
              label: Text(_running ? 'Running…' : 'Run',
                  style: appFont(
                      fontWeight: FontWeight.w700, color: Colors.white)),
              style: ElevatedButton.styleFrom(
                backgroundColor: Dt.accent,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
          if (_result != null) ...[
            const SizedBox(height: 20),
            TptResultView(result: _result!, toolName: widget.tool.name),
          ],
        ],
      ),
    );
  }

  Widget _buildField(TptField field) {
    switch (field.kind) {
      case TptFieldKind.text:
        return _textField(field, multiline: false);
      case TptFieldKind.multiline:
        return _textField(field, multiline: true);
      case TptFieldKind.number:
        return _textField(field, multiline: false, number: true);
      case TptFieldKind.toggle:
        return _toggleField(field);
      case TptFieldKind.choice:
        return _choiceField(field);
      case TptFieldKind.color:
        return _colorField(field);
      case TptFieldKind.file:
        return _fileField(field);
    }
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(text,
            style: appFont(fontWeight: FontWeight.w700, fontSize: 13)),
      );

  Widget _textField(TptField field, {required bool multiline, bool number = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label(field.label),
        TextField(
          controller: _controllers[field.key],
          minLines: multiline ? (field.rows ?? 3) : 1,
          maxLines: multiline ? (field.rows ?? 6) : 1,
          keyboardType: number
              ? const TextInputType.numberWithOptions(decimal: true)
              : TextInputType.text,
          style: appFont(fontSize: 14),
          decoration: _inputDecoration(field.hint),
        ),
      ],
    );
  }

  InputDecoration _inputDecoration(String? hint) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InputDecoration(
      hintText: hint,
      hintStyle: appFont(fontSize: 13, color: Dt.textPlaceholder),
      filled: true,
      fillColor: isDark ? Dt.cardDark : Dt.card,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Dt.hairline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Dt.hairline),
      ),
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    );
  }

  Widget _toggleField(TptField field) {
    return Row(
      children: [
        Expanded(child: _label(field.label)),
        Switch(
          value: _toggles[field.key] ?? false,
          activeThumbColor: Dt.accent,
          onChanged: (v) => setState(() => _toggles[field.key] = v),
        ),
      ],
    );
  }

  Widget _choiceField(TptField field) {
    final value = _choices[field.key] ?? _firstChoice(field);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label(field.label),
        DropdownButtonFormField<String>(
          initialValue: field.choices.any((c) => c.value == value)
              ? value
              : _firstChoice(field),
          style: appFont(fontSize: 14, color: Dt.textPrimary),
          decoration: _inputDecoration(field.hint),
          items: [
            for (final choice in field.choices)
              DropdownMenuItem(value: choice.value, child: Text(choice.label)),
          ],
          onChanged: (v) {
            if (v != null) setState(() => _choices[field.key] = v);
          },
        ),
      ],
    );
  }

  Widget _colorField(TptField field) {
    final hex = _colors[field.key] ?? '#000000';
    final color = _parseHexColor(hex);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label(field.label),
        InkWell(
          onTap: () => _pickColor(field, color),
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Dt.hairline),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(hex,
                      style: appFont(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: _readableOn(color))),
                ),
                Icon(LucideIcons.pipette,
                    size: 16, color: _readableOn(color)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Color _readableOn(Color c) {
    final lum = c.computeLuminance();
    return lum > 0.6 ? Colors.black87 : Colors.white;
  }

  Future<void> _pickColor(TptField field, Color initial) async {
    var r = (initial.r * 255).round().toDouble();
    var g = (initial.g * 255).round().toDouble();
    var b = (initial.b * 255).round().toDouble();
    final picked = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) {
          Color preview() => Color.fromARGB(255, r.round(), g.round(), b.round());
          String hexOf(Color c) {
            final cr = (c.r * 255).round().clamp(0, 255);
            final cg = (c.g * 255).round().clamp(0, 255);
            final cb = (c.b * 255).round().clamp(0, 255);
            return '#${cr.toRadixString(16).padLeft(2, '0')}${cg.toRadixString(16).padLeft(2, '0')}${cb.toRadixString(16).padLeft(2, '0')}';
          }
          return AlertDialog(
            title: Text('Pick colour', style: appFont(fontWeight: FontWeight.w700)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  height: 56,
                  decoration: BoxDecoration(
                    color: preview(),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Dt.hairline),
                  ),
                  alignment: Alignment.center,
                  child: Text(hexOf(preview()),
                      style: appFont(
                          fontWeight: FontWeight.w700,
                          color: _readableOn(preview()))),
                ),
                const SizedBox(height: 12),
                _sliderRow('R', r, Colors.red, (v) => setLocal(() => r = v)),
                _sliderRow('G', g, Colors.green, (v) => setLocal(() => g = v)),
                _sliderRow('B', b, Colors.blue, (v) => setLocal(() => b = v)),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, hexOf(preview())),
                child: const Text('Use colour'),
              ),
            ],
          );
        },
      ),
    );
    if (picked != null && mounted) {
      setState(() => _colors[field.key] = picked);
    }
  }

  Widget _sliderRow(String label, double value, Color color, ValueChanged<double> onChanged) {
    return Row(
      children: [
        SizedBox(
            width: 18,
            child: Text(label,
                style: appFont(fontWeight: FontWeight.w700, fontSize: 12))),
        Expanded(
          child: Slider(
            value: value,
            min: 0,
            max: 255,
            divisions: 255,
            activeColor: color,
            onChanged: onChanged,
          ),
        ),
        SizedBox(
            width: 34,
            child: Text(value.round().toString(),
                style: appFont(fontSize: 12), textAlign: TextAlign.end)),
      ],
    );
  }

  Widget _fileField(TptField field) {
    final files = _files[field.key] ?? const <TptFileData>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label(field.label),
        OutlinedButton.icon(
          onPressed: () => _pickFiles(field),
          icon: const Icon(LucideIcons.upload, size: 16),
          label: Text(files.isEmpty
              ? (field.multiple ? 'Choose files' : 'Choose file')
              : '${files.length} file${files.length == 1 ? '' : 's'} selected'),
          style: OutlinedButton.styleFrom(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
        if (files.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              files.map((f) => f.name).join('\n'),
              style: appFont(fontSize: 12, color: Dt.textSecondary),
            ),
          ),
      ],
    );
  }

  Future<void> _pickFiles(TptField field) async {
    final result = await FilePicker.pickFiles(
      type: field.imageOnly ? FileType.image : FileType.any,
      allowMultiple: field.multiple,
      withData: true,
    );
    if (result == null || !mounted) return;
    final picked = <TptFileData>[];
    for (final file in result.files) {
      if (file.bytes != null) {
        picked.add(TptFileData(name: file.name, bytes: file.bytes!));
      }
    }
    setState(() => _files[field.key] = picked);
  }
}

Color _parseHexColor(String raw) {
  var s = raw.trim().replaceAll('#', '');
  if (s.length == 3) {
    s = s.split('').map((c) => '$c$c').join();
  }
  if (s.length == 8) s = s.substring(2);
  final value = int.tryParse(s, radix: 16);
  if (value == null || s.length != 6) return Colors.black;
  return Color(0xFF000000 | value);
}

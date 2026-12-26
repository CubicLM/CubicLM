part of '../text_processing_toolkit_view.dart';

// Dedicated screens for tools whose reference versions are interactive
// canvases rather than plain forms.

// ── Chronometer ──────────────────────────────────────────────────────────

class TptChronometerScreen extends StatefulWidget {
  const TptChronometerScreen({super.key});

  @override
  State<TptChronometerScreen> createState() => _TptChronometerScreenState();
}

class _TptChronometerScreenState extends State<TptChronometerScreen> {
  Timer? _timer;
  Duration _elapsed = Duration.zero;
  final List<Duration> _laps = [];
  bool _running = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _toggle() {
    if (_running) {
      _timer?.cancel();
      setState(() => _running = false);
      return;
    }
    final start = DateTime.now().subtract(_elapsed);
    _timer = Timer.periodic(const Duration(milliseconds: 30), (_) {
      if (mounted) {
        setState(() => _elapsed = DateTime.now().difference(start));
      }
    });
    setState(() => _running = true);
  }

  void _reset() {
    _timer?.cancel();
    setState(() {
      _elapsed = Duration.zero;
      _laps.clear();
      _running = false;
    });
  }

  void _lap() {
    if (!_running) return;
    setState(() => _laps.insert(0, _elapsed));
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    final ms = (d.inMilliseconds % 1000).toString().padLeft(3, '0');
    final h = d.inHours;
    return h > 0
        ? '${h.toString().padLeft(2, '0')}:$m:$s.$ms'
        : '$m:$s.$ms';
  }

  Future<void> _export() async {
    final text = _laps.isEmpty
        ? 'Elapsed: ${_fmt(_elapsed)}'
        : _laps.asMap().entries.map((e) => 'Lap ${e.key + 1}: ${_fmt(e.value)}').join('\n');
    final saved = await ExportFile.saveText(
      text: text,
      fileName: 'chronometer.txt',
      mimeType: 'text/plain',
    );
    if (mounted) {
      context.tptSnack(saved == null ? 'Could not save laps.' : 'Saved chronometer.txt');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark ? Dt.canvasDark : Dt.canvas,
      appBar: tptHeader(context, 'Chronometer', 'Stopwatch with laps'),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.symmetric(vertical: 36),
            decoration: BoxDecoration(
              color: isDark ? Dt.cardDark : Dt.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Dt.hairline),
            ),
            child: Column(
              children: [
                Text(
                  _fmt(_elapsed),
                  style: appFont(fontSize: 44, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                Text(
                  _running ? 'Running' : 'Paused',
                  style: appFont(fontSize: 12, color: Dt.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: tptPrimaryButton(
                  icon: _running ? LucideIcons.pause : LucideIcons.play,
                  label: _running ? 'Pause' : 'Start',
                  onPressed: _toggle,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _running ? _lap : null,
                  icon: const Icon(LucideIcons.flag, size: 16),
                  label: const Text('Lap'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _reset,
                  icon: const Icon(LucideIcons.rotateCcw, size: 16),
                  label: const Text('Reset'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_laps.isNotEmpty)
            Row(
              children: [
                Expanded(
                  child: Text('LAPS',
                      style: appFont(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                          color: Dt.textSecondary)),
                ),
                TextButton.icon(
                  onPressed: _export,
                  icon: const Icon(LucideIcons.download, size: 15),
                  label: const Text('Export laps'),
                ),
              ],
            ),
          for (var i = 0; i < _laps.length; i++)
            ListTile(
              dense: true,
              leading: Text('Lap ${i + 1}',
                  style: appFont(fontWeight: FontWeight.w600)),
              title: Text(_fmt(_laps[i]), style: appFont()),
              trailing: Text(
                i + 1 < _laps.length
                    ? '+${_fmt(_laps[i] - _laps[i + 1])}'
                    : _fmt(_laps[i]),
                style: appFont(color: Dt.textSecondary, fontSize: 12),
              ),
            ),
          if (_laps.isEmpty)
            Text('Press Start, then Lap to record splits.',
                style: appFont(color: Dt.textSecondary, fontSize: 13)),
        ],
      ),
    );
  }
}

// ── Camera recorder ──────────────────────────────────────────────────────

class TptCameraScreen extends StatefulWidget {
  const TptCameraScreen({super.key});

  @override
  State<TptCameraScreen> createState() => _TptCameraScreenState();
}

class _TptCameraScreenState extends State<TptCameraScreen> {
  Uint8List? _bytes;
  String _name = 'capture.png';
  bool _busy = false;

  Future<void> _capture(ImageSource source) async {
    setState(() => _busy = true);
    try {
      final picked = await ImagePicker().pickImage(source: source);
      if (picked != null && mounted) {
        final bytes = await picked.readAsBytes();
        setState(() {
          _bytes = bytes;
          _name = picked.name.isEmpty ? 'capture.png' : picked.name;
        });
      }
    } catch (e) {
      if (mounted) context.tptSnack('Could not open camera: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    if (_bytes == null) return;
    final saved = await ExportFile.saveBytes(
        bytes: _bytes!, fileName: _name, mimeType: 'image/png');
    if (mounted) {
      context.tptSnack(saved == null ? 'Could not save image.' : 'Saved $_name');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark ? Dt.canvasDark : Dt.canvas,
      appBar: tptHeader(context, 'Camera Recorder', 'Capture a photo on-device'),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_bytes == null)
            Container(
              height: 280,
              decoration: BoxDecoration(
                color: isDark ? Dt.cardDark : Dt.pillMuted,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Dt.hairline),
              ),
              child: Center(
                child: Icon(LucideIcons.camera, size: 56, color: Dt.accent),
              ),
            )
          else
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.memory(_bytes!, fit: BoxFit.cover),
            ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              tptPrimaryButton(
                icon: LucideIcons.camera,
                label: _busy ? 'Opening…' : 'Take photo',
                onPressed: _busy ? null : () => _capture(ImageSource.camera),
              ),
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _capture(ImageSource.gallery),
                icon: const Icon(LucideIcons.image, size: 16),
                label: const Text('Choose from gallery'),
                style: OutlinedButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
              if (_bytes != null) ...[
                OutlinedButton.icon(
                  onPressed: _save,
                  icon: const Icon(LucideIcons.download, size: 16),
                  label: const Text('Save photo'),
                  style: OutlinedButton.styleFrom(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final ok = await ExportFile.shareBytes(
                        bytes: _bytes!, fileName: _name);
                    if (context.mounted && !ok) {
                      context.tptSnack('Could not share the photo.');
                    }
                  },
                  icon: const Icon(LucideIcons.share2, size: 16),
                  label: const Text('Share'),
                  style: OutlinedButton.styleFrom(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Photos are captured locally and never leave the device unless you explicitly save or share them.',
            style: appFont(fontSize: 12, color: Dt.textSecondary),
          ),
        ],
      ),
    );
  }
}

// ── Text editor / scratchpad ─────────────────────────────────────────────

class TptTextEditorScreen extends StatefulWidget {
  final TptTool tool;
  final bool scratchpad;
  const TptTextEditorScreen({super.key, required this.tool, this.scratchpad = false});

  @override
  State<TptTextEditorScreen> createState() => _TptTextEditorScreenState();
}

class _TptTextEditorScreenState extends State<TptTextEditorScreen> {
  final _controller = TextEditingController();
  TptResult? _stats;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['txt', 'md', 'text', 'log'],
      withData: true,
    );
    final bytes = result?.files.firstOrNull?.bytes;
    if (bytes != null && mounted) {
      setState(() {
        _controller.text = utf8.decode(bytes, allowMalformed: true);
        _stats = null;
      });
    }
  }

  Future<void> _save() async {
    final saved = await ExportFile.saveText(
      text: _controller.text,
      fileName: widget.scratchpad ? 'scratchpad.txt' : 'document.txt',
      mimeType: 'text/plain',
    );
    if (mounted) {
      context.tptSnack(saved == null ? 'Could not save file.' : 'Saved file.');
    }
  }

  Future<void> _analyze() async {
    final result = await TextProcessingToolkitService.run(
        widget.tool.slug, {'input': _controller.text});
    if (mounted) setState(() => _stats = result);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final text = _controller.text;
    final words = text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
    return Scaffold(
      backgroundColor: isDark ? Dt.canvasDark : Dt.canvas,
      appBar: tptHeader(
        context,
        widget.scratchpad ? 'Text Scratchpad' : 'Text Editor',
        widget.tool.tagline,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _controller,
            minLines: 10,
            maxLines: null,
            style: appFont(fontSize: 15, height: 1.45),
            decoration: InputDecoration(
              hintText: widget.scratchpad
                  ? 'Jot notes, lists or drafts here…'
                  : 'Write or paste text here…',
              hintStyle: appFont(color: Dt.textPlaceholder),
              filled: true,
              fillColor: isDark ? Dt.cardDark : Dt.card,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Dt.hairline),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Dt.hairline),
              ),
            ),
            onChanged: (_) => setState(() => _stats = null),
          ),
          const SizedBox(height: 8),
          Text(
            '$words words · ${text.runes.length} characters · ${text.isEmpty ? 0 : text.split('\n').length} lines',
            style: appFont(fontSize: 12, color: Dt.textSecondary),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              tptPrimaryButton(
                icon: LucideIcons.barChart3,
                label: 'Analyze',
                onPressed: _analyze,
              ),
              OutlinedButton.icon(
                onPressed: _open,
                icon: const Icon(LucideIcons.folderOpen, size: 16),
                label: const Text('Open .txt'),
                style: OutlinedButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
              OutlinedButton.icon(
                onPressed: _save,
                icon: const Icon(LucideIcons.download, size: 16),
                label: const Text('Save'),
                style: OutlinedButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => tptCopy(context, _controller.text, 'Text'),
                icon: const Icon(LucideIcons.copy, size: 16),
                label: const Text('Copy'),
                style: OutlinedButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => setState(() {
                  _controller.clear();
                  _stats = null;
                }),
                icon: const Icon(LucideIcons.trash2, size: 16),
                label: const Text('Clear'),
                style: OutlinedButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ],
          ),
          if (_stats != null) ...[
            const SizedBox(height: 16),
            TptResultView(result: _stats!, toolName: widget.tool.name),
          ],
        ],
      ),
    );
  }
}

// ── HTML WYSIWYG editor (raw + rendered text preview) ────────────────────

class TptHtmlEditorScreen extends StatefulWidget {
  const TptHtmlEditorScreen({super.key});

  @override
  State<TptHtmlEditorScreen> createState() => _TptHtmlEditorScreenState();
}

class _TptHtmlEditorScreenState extends State<TptHtmlEditorScreen> {
  final _controller = TextEditingController(
    text: '<h1>Hello</h1>\n<p>Write <strong>HTML</strong> here and preview the extracted text.</p>',
  );
  bool _preview = false;
  TptResult? _result;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final result = await TextProcessingToolkitService.run(
        'html-wysiwyg-editor', {'input': _controller.text});
    if (mounted) setState(() => _result = result);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final plain = _result?.meta['text']?.toString();
    return Scaffold(
      backgroundColor: isDark ? Dt.canvasDark : Dt.canvas,
      appBar: tptHeader(context, 'HTML Editor', 'Edit markup, preview text'),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Code'), icon: Icon(LucideIcons.code2, size: 16)),
              ButtonSegment(value: true, label: Text('Preview'), icon: Icon(LucideIcons.eye, size: 16)),
            ],
            selected: {_preview},
            onSelectionChanged: (v) {
              setState(() => _preview = v.first);
              if (v.first) _refresh();
            },
          ),
          const SizedBox(height: 12),
          if (!_preview)
            TextField(
              controller: _controller,
              minLines: 12,
              maxLines: null,
              style: appFont(fontSize: 13, height: 1.4),
              decoration: InputDecoration(
                hintText: 'Enter HTML…',
                filled: true,
                fillColor: isDark ? Dt.cardDark : Dt.card,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Dt.hairline),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Dt.hairline),
                ),
              ),
            )
          else
            tptCard(
              child: Text(
                plain == null || plain.isEmpty
                    ? '(Nothing to preview yet — switch to Code and press Preview.)'
                    : plain,
                style: appFont(fontSize: 15, height: 1.45),
              ),
            ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              tptPrimaryButton(
                icon: LucideIcons.eye,
                label: 'Preview',
                onPressed: () {
                  setState(() => _preview = true);
                  _refresh();
                },
              ),
              OutlinedButton.icon(
                onPressed: () => tptCopy(context, _controller.text, 'HTML'),
                icon: const Icon(LucideIcons.copy, size: 16),
                label: const Text('Copy HTML'),
                style: OutlinedButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  final saved = await ExportFile.saveText(
                    text: _controller.text,
                    fileName: 'page.html',
                    mimeType: 'text/html',
                  );
                  if (context.mounted) {
                    context.tptSnack(
                        saved == null ? 'Could not save HTML.' : 'Saved page.html');
                  }
                },
                icon: const Icon(LucideIcons.download, size: 16),
                label: const Text('Save .html'),
                style: OutlinedButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ],
          ),
          if (_result != null && !_preview) ...[
            const SizedBox(height: 16),
            TptResultView(result: _result!, toolName: 'HTML Editor'),
          ],
        ],
      ),
    );
  }
}

// ── Pixel picker ─────────────────────────────────────────────────────────

class TptPixelPickerScreen extends StatefulWidget {
  const TptPixelPickerScreen({super.key});

  @override
  State<TptPixelPickerScreen> createState() => _TptPixelPickerScreenState();
}

class _TptPixelPickerScreenState extends State<TptPixelPickerScreen> {
  img.Image? _image;
  Uint8List? _bytes;
  String _name = '';
  Offset? _tap;
  _RgbSample? _sample;

  Future<void> _pick() async {
    final result = await FilePicker.pickFiles(
      type: FileType.image,
      withData: true,
    );
    final file = result?.files.firstOrNull;
    if (file?.bytes == null || !mounted) return;
    final decoded = img.decodeImage(file!.bytes!);
    if (decoded == null) {
      context.tptSnack('Could not decode that image.');
      return;
    }
    setState(() {
      _image = decoded;
      _bytes = file.bytes;
      _name = file.name;
      _tap = null;
      _sample = null;
    });
  }

  void _onTap(TapDownDetails details, Size box) {
    final image = _image;
    if (image == null) return;
    // Image.memory uses BoxFit.contain by default in this screen, so map
    // the tap through the fitted rect.
    final scale = mathMinD(image.width / box.width, image.height / box.height);
    final fittedW = image.width / scale;
    final fittedH = image.height / scale;
    final dx = (box.width - fittedW) / 2;
    final dy = (box.height - fittedH) / 2;
    final local = details.localPosition;
    final px = ((local.dx - dx) * scale).floor();
    final py = ((local.dy - dy) * scale).floor();
    if (px < 0 || py < 0 || px >= image.width || py >= image.height) return;
    final pixel = image.getPixel(px, py);
    setState(() {
      _tap = local;
      _sample = _RgbSample(px, py, pixel.r.toInt(), pixel.g.toInt(), pixel.b.toInt(), pixel.a.toInt());
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sample = _sample;
    final hex = sample == null
        ? null
        : '#${sample.r.toRadixString(16).padLeft(2, '0')}${sample.g.toRadixString(16).padLeft(2, '0')}${sample.b.toRadixString(16).padLeft(2, '0')}';
    return Scaffold(
      backgroundColor: isDark ? Dt.canvasDark : Dt.canvas,
      appBar: tptHeader(context, 'Pixel Picker', 'Tap any pixel to sample it'),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          tptPrimaryButton(
            icon: LucideIcons.imagePlus,
            label: _image == null ? 'Choose an image' : 'Choose another image',
            onPressed: _pick,
          ),
          const SizedBox(height: 12),
          if (_bytes == null)
            tptCard(
              child: Text(
                'Pick an image, then tap anywhere on it. The exact pixel colour and coordinates appear below.',
                style: appFont(fontSize: 13, color: Dt.textSecondary),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final box = Size(constraints.maxWidth, 380);
                return GestureDetector(
                  onTapDown: (d) => _onTap(d, box),
                  child: Container(
                    height: 380,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Dt.hairline),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.memory(_bytes!, fit: BoxFit.contain),
                          if (_tap != null && sample != null)
                            Positioned(
                              left: _tap!.dx - 14,
                              top: _tap!.dy - 14,
                              child: Container(
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border:
                                      Border.all(color: Colors.white, width: 2),
                                  color: _parseHexColor(hex!),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          if (sample != null && hex != null) ...[
            const SizedBox(height: 14),
            InkWell(
              onTap: () => tptCopy(context, hex, 'Colour $hex'),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: _parseHexColor(hex),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Dt.hairline),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '$hex  ·  rgb(${sample.r}, ${sample.g}, ${sample.b})',
                        style: appFont(
                          fontWeight: FontWeight.w700,
                          color: _parseHexColor(hex).computeLuminance() > 0.6
                              ? Colors.black87
                              : Colors.white,
                        ),
                      ),
                    ),
                    Text(
                      '(${sample.x}, ${sample.y})',
                      style: appFont(
                        fontSize: 12,
                        color: _parseHexColor(hex).computeLuminance() > 0.6
                            ? Colors.black54
                            : Colors.white70,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Source: $_name · ${_image?.width}×${_image?.height} px · alpha ${sample.a}. Tap the colour to copy its HEX value.',
              style: appFont(fontSize: 12, color: Dt.textSecondary),
            ),
          ],
        ],
      ),
    );
  }
}

double mathMinD(double a, double b) => a < b ? a : b;

class _RgbSample {
  final int x, y, r, g, b, a;
  const _RgbSample(this.x, this.y, this.r, this.g, this.b, this.a);
}

// ── Emoji picker ─────────────────────────────────────────────────────────

class TptEmojiPickerScreen extends StatefulWidget {
  const TptEmojiPickerScreen({super.key});

  @override
  State<TptEmojiPickerScreen> createState() => _TptEmojiPickerScreenState();
}

class _TptEmojiPickerScreenState extends State<TptEmojiPickerScreen> {
  String _query = '';
  List<String> _emojis = [];
  List<String> _names = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _search('');
  }

  Future<void> _search(String query) async {
    setState(() => _loading = true);
    final result = await TextProcessingToolkitService.run(
        'emoji-picker', {'search': query});
    if (!mounted) return;
    final emojis = (result.meta['emojis'] as List?)?.cast<String>() ?? [];
    final names = (result.meta['names'] as List?)?.cast<String>() ?? [];
    setState(() {
      _emojis = emojis;
      _names = names;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark ? Dt.canvasDark : Dt.canvas,
      appBar: tptHeader(context, 'Emoji Picker', 'Tap an emoji to copy it'),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: TextField(
              onChanged: (v) {
                _query = v;
                _search(v.trim());
              },
              style: appFont(fontSize: 14),
              decoration: InputDecoration(
                hintText: 'Search emojis (heart, food, happy…)',
                hintStyle: appFont(color: Dt.textPlaceholder),
                prefixIcon: const Icon(LucideIcons.search, size: 18),
                filled: true,
                fillColor: isDark ? Dt.cardDark : Dt.card,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Dt.hairline),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Dt.hairline),
                ),
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _emojis.isEmpty
                    ? Center(
                        child: Text('No emojis match “$_query”.',
                            style: appFont(color: Dt.textSecondary)))
                    : GridView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 6,
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                          childAspectRatio: 0.78,
                        ),
                        itemCount: _emojis.length,
                        itemBuilder: (context, i) {
                          final emoji = _emojis[i];
                          final name = i < _names.length ? _names[i] : '';
                          return InkWell(
                            onTap: () => tptCopy(context, emoji, 'Emoji'),
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              decoration: BoxDecoration(
                                color: isDark ? Dt.cardDark : Dt.card,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: Dt.hairline),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(emoji,
                                      style: const TextStyle(fontSize: 26)),
                                  const SizedBox(height: 2),
                                  Padding(
                                    padding:
                                        const EdgeInsets.symmetric(horizontal: 4),
                                    child: Text(
                                      name,
                                      style: appFont(
                                          fontSize: 8,
                                          color: Dt.textSecondary),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

// ── Palette collection ───────────────────────────────────────────────────

class TptPaletteCollectionScreen extends StatefulWidget {
  const TptPaletteCollectionScreen({super.key});

  @override
  State<TptPaletteCollectionScreen> createState() =>
      _TptPaletteCollectionScreenState();
}

class _TptPaletteCollectionScreenState
    extends State<TptPaletteCollectionScreen> {
  String _category = 'all';
  String _search = '';
  TptResult? _result;
  bool _loading = true;

  static const _categories = [
    'all',
    'nature',
    'keycaps',
    'movies',
    'art',
    'design',
    'mood',
    'era',
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final result = await TextProcessingToolkitService.run(
        'palette-collection', {'category': _category, 'search': _search});
    if (mounted) {
      setState(() {
        _result = result;
        _loading = false;
      });
    }
  }

  List<({String name, String category, List<String> colors})> _parse() {
    final text = _result?.output ?? '';
    final out = <({String name, String category, List<String> colors})>[];
    final lines = text.split('\n');
    for (var i = 0; i < lines.length; i++) {
      final m = RegExp(r'^(.+?)\s*\[(.+)\]$').firstMatch(lines[i].trim());
      if (m == null) continue;
      final colors = <String>[];
      if (i + 1 < lines.length) {
        colors.addAll(
          RegExp(r'#[0-9A-Fa-f]{6}')
              .allMatches(lines[i + 1])
              .map((mm) => mm[0]!),
        );
      }
      out.add((name: m[1]!, category: m[2]!, colors: colors));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palettes = _parse();
    return Scaffold(
      backgroundColor: isDark ? Dt.canvasDark : Dt.canvas,
      appBar: tptHeader(context, 'Palette Collection', 'Curated colour palettes'),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              onChanged: (v) {
                _search = v;
                _load();
              },
              style: appFont(fontSize: 14),
              decoration: InputDecoration(
                hintText: 'Search palettes or hex codes…',
                hintStyle: appFont(color: Dt.textPlaceholder),
                prefixIcon: const Icon(LucideIcons.search, size: 18),
                filled: true,
                fillColor: isDark ? Dt.cardDark : Dt.card,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Dt.hairline),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Dt.hairline),
                ),
              ),
            ),
          ),
          SizedBox(
            height: 36,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: _categories.length,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (context, i) {
                final cat = _categories[i];
                final selected = cat == _category;
                return ChoiceChip(
                  label: Text(cat, style: appFont(fontSize: 12)),
                  selected: selected,
                  showCheckmark: false,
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
                  onSelected: (_) {
                    setState(() => _category = cat);
                    _load();
                  },
                );
              },
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : palettes.isEmpty
                    ? Center(
                        child: Text('No palettes found.',
                            style: appFont(color: Dt.textSecondary)))
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                        children: [
                          for (final palette in palettes)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${palette.name}  ·  ${palette.category}',
                                    style: appFont(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13),
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      for (final hex in palette.colors)
                                        Expanded(
                                          child: GestureDetector(
                                            onTap: () =>
                                                tptCopy(context, hex, 'Colour $hex'),
                                            child: Container(
                                              height: 52,
                                              decoration: BoxDecoration(
                                                color: _parseHexColor(hex),
                                                border: Border.all(
                                                    color: Dt.hairline),
                                              ),
                                              alignment: Alignment.bottomCenter,
                                              child: cushionLabel(hex),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
          ),
        ],
      ),
    );
  }

  Widget cushionLabel(String hex) {
    return Container(
      width: double.infinity,
      color: Colors.black.withValues(alpha: 0.35),
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Text(
        hex,
        style: appFont(
            fontSize: 8, fontWeight: FontWeight.w700, color: Colors.white),
        textAlign: TextAlign.center,
      ),
    );
  }
}

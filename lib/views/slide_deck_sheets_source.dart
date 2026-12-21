part of 'slide_deck_view.dart';

extension _SlideDeckSheetsSource on _SlideDeckViewState {
  /// Google Sheet link → linked chart slide (published/shared sheets only).
  void _showSheetUrlDialog(BuildContext context) {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Google Sheet chart'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: ctrl,
              decoration: const InputDecoration(
                hintText: 'https://docs.google.com/spreadsheets/d/…',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'The sheet must be shared by link or published to the web. First column = labels, first numeric column = values. Refresh re-reads the sheet.',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 11.5, color: Dt.textSecondary),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              final url = ctrl.text.trim();
              Navigator.pop(ctx);
              if (url.isNotEmpty) c.importSheetChart(url);
            },
            child: const Text('Import chart'),
          ),
        ],
      ),
    );
  }

  /// Gamma "Paste in text": raw notes/outline with --- slide breaks and a
  /// generate / condense / preserve choice.
  void _showPasteTextDialog(BuildContext context) {
    final ctrl = TextEditingController();
    var mode = 'generate';
    showDialog(
      context: context,
      builder: (dlgCtx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Paste in text'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: ctrl,
                  minLines: 6,
                  maxLines: 12,
                  decoration: const InputDecoration(
                    hintText:
                        'Our new strategy\n- Key point 1\n- Key point 2\n---\nKey metrics from Q1\n- Key point 1',
                    alignLabelWithHint: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Tip: put --- between sections for slide-by-slide control.',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 11.5, color: Dt.textSecondary),
                ),
                const SizedBox(height: 12),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'generate', label: Text('Generate')),
                    ButtonSegment(value: 'condense', label: Text('Condense')),
                    ButtonSegment(value: 'preserve', label: Text('Preserve')),
                  ],
                  selected: {mode},
                  onSelectionChanged: (s) =>
                      setDlg(() => mode = s.first),
                ),
                const SizedBox(height: 6),
                Text(
                  switch (mode) {
                    'condense' =>
                      'Summarize long text into a presentable deck.',
                    'preserve' =>
                      'Keep your wording exactly, one slide per --- block.',
                    _ => 'Turn rough notes into a structured outline first.',
                  },
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 11.5, color: Dt.textSecondary),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dlgCtx),
                child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                final text = ctrl.text;
                Navigator.pop(dlgCtx);
                if (text.trim().isNotEmpty) {
                  c.generateFromPastedText(text, mode: mode);
                }
              },
              child: const Text('Create slides'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickSourceFile() async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'docx', 'txt', 'md', 'pptx'],
      );
      if (result != null && result.files.single.path != null) {
        c.setSourceFile(File(result.files.single.path!));
      }
    } catch (_) {}
  }

  /// Compact slide-count stepper.
  Widget _countStepper(BuildContext context, bool isDark) {
    final disabled = c.generating.value;
    return Container(
      height: Dt.pillHeight,
      padding: const EdgeInsets.symmetric(horizontal: 2),
      decoration: BoxDecoration(
        color: Dt.pillMuted,
        borderRadius: BorderRadius.circular(Dt.pillHeight),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: disabled ? null : () => c.setCount(c.slideCount.value - 1),
            customBorder: const CircleBorder(),
            child: Padding(
              padding: const EdgeInsets.all(2),
              child: Icon(Icons.remove,
                  size: 14,
                  color: disabled ? Dt.textPlaceholder : Dt.textPrimary),
            ),
          ),
          Text('${c.slideCount.value}',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 11.5, fontWeight: FontWeight.w800)),
          InkWell(
            onTap: disabled ? null : () => c.setCount(c.slideCount.value + 1),
            customBorder: const CircleBorder(),
            child: Padding(
              padding: const EdgeInsets.all(2),
              child: Icon(Icons.add,
                  size: 14,
                  color: disabled ? Dt.textPlaceholder : Dt.textPrimary),
            ),
          ),
        ],
      ),
    );
  }

  /// Compact audience-targeting pill with common presets.
  Future<void> _pickInputImage() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(LucideIcons.image),
            title: const Text('Gallery'),
            onTap: () => Navigator.pop(ctx, ImageSource.gallery),
          ),
          ListTile(
            leading: const Icon(LucideIcons.camera),
            title: const Text('Camera'),
            onTap: () => Navigator.pop(ctx, ImageSource.camera),
          ),
        ]),
      ),
    );
    if (source == null) return;
    try {
      final file = await ImagePicker().pickImage(source: source);
      if (file != null) {
        c.inputImage.value = File(file.path);
      }
    } catch (_) {}
  }

  /// Voice-to-outline: speak the idea, the transcript becomes the topic
  /// and the outline generates automatically when speech ends.
  void _voiceOutline() async {
    if (c.generating.value) return;
    final available = await _stt.initialize();
    if (!available) {
      AppSnackbar.showTop('Speech unavailable',
          'Speech recognition is not available on this device.');
      return;
    }
    _refresh(() => _isListening = true);
    _stt.listen(onResult: (val) {
      _refresh(() {
        _topicCtrl.text = val.recognizedWords;
        c.topic.value = val.recognizedWords;
      });
      if (val.finalResult) {
        _refresh(() => _isListening = false);
        if (val.recognizedWords.trim().isNotEmpty) {
          c.generateOutline();
        }
      }
    });
  }

  void _toggleSpeech() async {
    if (!_isListening) {
      bool available = await _stt.initialize();
      if (available) {
        _refresh(() => _isListening = true);
        _stt.listen(onResult: (val) {
          _refresh(() {
            _topicCtrl.text = val.recognizedWords;
            c.topic.value = val.recognizedWords;
          });
        });
      }
    } else {
      _refresh(() => _isListening = false);
      _stt.stop();
    }
  }

}

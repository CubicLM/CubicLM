/// Style, plus, theme, translate, data, and URL sheets/dialogs.
///
/// Split from `slide_deck_view.dart` - behavior is unchanged.
/// Contains: _showStyleAudienceSheet(), _optionRow(), _showPlusSheet(), _pickSourceFile(), _countStepper()
///   _pickInputImage(), _toggleSpeech(), _showThemePicker(), _pickLogo(), _showTranslateDialog()
///   _showLiveDataDialog(), _showUrlDialog(), _updateTheme()
part of 'slide_deck_view.dart';

extension _SlideDeckSheets on _SlideDeckViewState {
  void _showStyleAudienceSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => SafeArea(
        child: DefaultTabController(
          length: 4,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TabBar(
                labelColor: Dt.accent,
                unselectedLabelColor: Theme.of(context).hintColor,
                indicatorColor: Dt.accent,
                labelStyle:
                    GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800),
                tabs: const [
                  Tab(text: 'Slide Style'),
                  Tab(text: 'Target Audience'),
                  Tab(text: 'Visual Style'),
                  Tab(text: 'Images'),
                ],
              ),
              SizedBox(
                height: 320,
                child: TabBarView(
                  children: [
                    SingleChildScrollView(
                      child: Obx(() => Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (final s in SlideDeckController.styles)
                                _optionRow(
                                  label: s,
                                  selected: c.style.value == s,
                                  onTap: () => c.style.value = s,
                                ),
                            ],
                          )),
                    ),
                    SingleChildScrollView(
                      child: Obx(() => Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (final a in _SlideDeckViewState._audiences)
                                _optionRow(
                                  label: a,
                                  selected: (c.audience.value.isEmpty
                                          ? 'General'
                                          : c.audience.value) ==
                                      a,
                                  onTap: () => c.audience.value =
                                      a == 'General' ? '' : a,
                                ),
                            ],
                          )),
                    ),
                    SingleChildScrollView(
                      child: Obx(() => Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (final vs in SlideDeckController.visualStyles)
                                _optionRow(
                                  label: vs,
                                  selected: c.visualStyle.value == vs,
                                  onTap: () => c.visualStyle.value = vs,
                                ),
                            ],
                          )),
                    ),
                    SingleChildScrollView(
                      child: Obx(() => Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (final m in SlideDeckController.imageModes)
                                _optionRow(
                                  label: switch (m) {
                                    'Auto' =>
                                      'Auto — real stock photos, then AI',
                                    'AI image' => 'AI image only (Stable Diffusion)',
                                    _ => 'None — text/design only',
                                  },
                                  selected: c.imageMode.value == m,
                                  onTap: () => c.imageMode.value = m,
                                ),
                            ],
                          )),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// One selectable row for the style/audience tabs.
  Widget _optionRow({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Row(children: [
          Expanded(
            child: Text(label,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 14,
                    fontWeight:
                        selected ? FontWeight.w800 : FontWeight.w500,
                    color: selected ? Dt.accent : Dt.textPrimary)),
          ),
          if (selected)
            const Icon(LucideIcons.check, size: 18, color: Dt.accent),
        ]),
      ),
    );
  }

  /// + sheet: file source + AI research live here now (composer stays lean).
  void _showPlusSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Obx(() {
          final file = c.sourceFile.value;
          return SingleChildScrollView(
            child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: Icon(
                  file != null ? LucideIcons.fileCheck : LucideIcons.filePlus,
                  color: file != null ? Dt.accent : Dt.textSecondary,
                ),
                title: Text(
                  file != null
                      ? file.path.split('/').last
                      : 'Add Source (PDF/Docx/Pptx)',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 14, fontWeight: FontWeight.w600),
                ),
                subtitle: file != null
                    ? const Text('.pptx imports instantly; others feed the AI')
                    : null,
                trailing: file != null
                    ? IconButton(
                        tooltip: 'Remove source',
                        icon: const Icon(LucideIcons.x,
                            size: 18, color: AppColors.error),
                        onPressed: () => c.setSourceFile(null),
                      )
                    : null,
                onTap: () => _pickSourceFile(),
              ),
              SwitchListTile(
                secondary: Icon(
                  LucideIcons.flaskConical,
                  color: c.useResearch.value
                      ? Dt.accent
                      : Dt.textSecondary,
                ),
                title: Text('AI Research',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 14, fontWeight: FontWeight.w600)),
                subtitle:
                    const Text('Fetch live sources before generating'),
                value: c.useResearch.value,
                activeThumbColor: Dt.accent,
                onChanged: (v) => c.useResearch.value = v,
              ),
              ListTile(
                leading: Obx(() => Icon(
                      c.inputImage.value != null
                          ? LucideIcons.badgeCheck
                          : LucideIcons.imagePlus,
                      color: c.inputImage.value != null
                          ? Dt.accent
                          : Dt.textSecondary,
                    )),
                title: Obx(() => Text(
                      c.inputImage.value != null
                          ? 'Sketch attached'
                          : 'Attach Sketch for Vision',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 14, fontWeight: FontWeight.w600),
                    )),
                subtitle: c.inputImage.value != null
                    ? const Text('AI will use this as visual reference')
                    : null,
                trailing: c.inputImage.value != null
                    ? IconButton(
                        tooltip: 'Remove sketch',
                        icon: const Icon(LucideIcons.x,
                            size: 18, color: AppColors.error),
                        onPressed: () => c.inputImage.value = null,
                      )
                    : null,
                onTap: () => _pickInputImage(),
              ),
              ListTile(
                leading: const Icon(LucideIcons.clipboardList,
                    color: Dt.accent),
                title: Text('Paste text…',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 14, fontWeight: FontWeight.w600)),
                subtitle: const Text(
                    'Notes or an outline — use --- between slides'),
                onTap: () {
                  Navigator.pop(ctx);
                  _showPasteTextDialog(context);
                },
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Slide size',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: Dt.textSecondary)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Wrap(
                    spacing: 8,
                    children: [
                      for (final a in SlideDeckController.aspectOptions)
                        ActionChip(
                          label: Text(switch (a) {
                            'Fluid' => 'Fluid',
                            'Tall (4:3)' => 'Tall · 4:3',
                            _ => 'Traditional · 16:9',
                          }),
                          backgroundColor: c.aspectName.value == a
                              ? Dt.accent.withValues(alpha: 0.18)
                              : Dt.pillMuted,
                          side: BorderSide(
                              color: c.aspectName.value == a
                                  ? Dt.accent
                                  : Dt.hairline),
                          onPressed: () => c.setAspect(a),
                        ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Amount of text',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: Dt.textSecondary)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Wrap(
                    spacing: 8,
                    children: [
                      for (final a in SlideDeckController.textAmounts)
                        ActionChip(
                          label: Text(a),
                          backgroundColor: c.textAmount.value == a
                              ? Dt.accent.withValues(alpha: 0.18)
                              : Dt.pillMuted,
                          side: BorderSide(
                              color: c.textAmount.value == a
                                  ? Dt.accent
                                  : Dt.hairline),
                          onPressed: () => c.textAmount.value = a,
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Done'),
                  ),
                ),
              ),
            ],
            ),
          );
        }),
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

  void _showThemePicker(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Slide Deck Theme',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text('Instant — no AI re-generate, content untouched.',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 11.5, color: Theme.of(context).hintColor)),
            const SizedBox(height: 12),
            Obx(() => Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final t in SlideThemePresets.all)
                      _themePresetCard(ctx, t,
                          selected: c.theme.value.name == t.name),
                  ],
                )),
            const Divider(height: 24),
            Text('Brand Kit',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 14, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Row(
              children: [
                Obx(() => Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: Dt.pillMuted,
                    borderRadius: BorderRadius.circular(8),
                    image: c.theme.value.logoBytes != null
                        ? DecorationImage(image: MemoryImage(Uint8List.fromList(c.theme.value.logoBytes!)))
                        : null,
                  ),
                  child: c.theme.value.logoBytes == null
                      ? const Icon(LucideIcons.image, size: 20)
                      : null,
                )),
                const SizedBox(width: 12),
                TextButton.icon(
                  onPressed: _pickLogo,
                  icon: const Icon(LucideIcons.upload, size: 16),
                  label: const Text('Upload Logo'),
                ),
                if (c.theme.value.logoBytes != null)
                  IconButton(
                    onPressed: () => _updateTheme(logo: []),
                    icon: const Icon(LucideIcons.trash2, size: 16, color: AppColors.error),
                  ),
              ],
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Future<void> _pickLogo() async {
    try {
      final file = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (file != null) {
        final bytes = await file.readAsBytes();
        _updateTheme(logo: bytes.toList());
      }
    } catch (_) {}
  }

  void _showTranslateDialog(BuildContext context) {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Translate Deck'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(hintText: 'Target language (e.g. Spanish, Bengali)'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              if (ctrl.text.isNotEmpty) {
                c.translateDeck(ctrl.text);
                Navigator.pop(ctx);
              }
            },
            child: const Text('Translate'),
          ),
        ],
      ),
    );
  }

  void _showLiveDataDialog(BuildContext context) {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Inject Live Data'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(hintText: 'What to find? (e.g. Apple stock price)'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              if (ctrl.text.isNotEmpty) {
                c.injectLiveData(ctrl.text);
                Navigator.pop(ctx);
              }
            },
            child: const Text('Inject'),
          ),
        ],
      ),
    );
  }

  void _showUrlDialog(BuildContext context) {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Generate from URL'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(hintText: 'https://example.com/article'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              if (ctrl.text.isNotEmpty) {
                c.generateFromUrl(ctrl.text);
                Navigator.pop(ctx);
              }
            },
            child: const Text('Generate'),
          ),
        ],
      ),
    );
  }

  void _updateTheme({List<int>? logo}) {
    final old = c.theme.value;
    c.theme.value = SlideDeckTheme(
      name: old.name,
      primaryColor: old.primaryColor,
      secondaryColor: old.secondaryColor,
      backgroundColor: old.backgroundColor,
      textColor: old.textColor,
      accentColor: old.accentColor,
      fontHeading: old.fontHeading,
      fontBody: old.fontBody,
      logoBytes: logo ?? old.logoBytes,
    );
  }
}

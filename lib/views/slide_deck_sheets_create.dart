part of 'slide_deck_view.dart';

extension _SlideDeckSheetsCreate on _SlideDeckViewState {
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
                leading: const Icon(LucideIcons.mic, color: Dt.accent),
                title: Text('Voice outline',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 14, fontWeight: FontWeight.w600)),
                subtitle: const Text(
                    'Speak your idea — an outline is generated from it'),
                onTap: () {
                  Navigator.pop(ctx);
                  _voiceOutline();
                },
              ),
              ListTile(
                leading: const Icon(LucideIcons.barChart2, color: Dt.accent),
                title: Text(
                    c.csvChartPath.value == null
                        ? 'CSV chart…'
                        : 'Refresh CSV chart',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 14, fontWeight: FontWeight.w600)),
                subtitle: Text(
                  c.csvChartPath.value == null
                      ? 'Turn a CSV file into a linked bar chart'
                      : 'Re-read ${c.csvChartPath.value!.split('/').last}',
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  c.importCsvChart();
                },
              ),
              ListTile(
                leading: const Icon(LucideIcons.imagePlus, color: Dt.accent),
                title: Text('Image to slide…',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 14, fontWeight: FontWeight.w600)),
                subtitle: const Text(
                    'Photo of a chart, table or flowchart becomes an editable slide'),
                onTap: () {
                  Navigator.pop(ctx);
                  c.extractSlideFromImage();
                },
              ),
              ListTile(
                leading: const Icon(LucideIcons.table2, color: Dt.accent),
                title: Text('Google Sheet chart…',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 14, fontWeight: FontWeight.w600)),
                subtitle: const Text(
                    'Paste a shared/published sheet link — chart stays linked'),
                onTap: () {
                  Navigator.pop(ctx);
                  _showSheetUrlDialog(context);
                },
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

}

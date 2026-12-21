part of 'slide_deck_view.dart';

extension _SlideDeckSheetsTheme on _SlideDeckViewState {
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
            Obx(() => c.customThemes.isEmpty
                ? const SizedBox.shrink()
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 18),
                      Text('My Brand Kits',
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 14, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Text('Tap to apply · long-press to delete',
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 11,
                              color: Theme.of(context).hintColor)),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          for (final t in c.customThemes)
                            _brandKitCard(ctx, t),
                        ],
                      ),
                    ],
                  )),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => _saveBrandKitDialog(context),
                icon: const Icon(LucideIcons.bookmarkPlus, size: 16),
                label: const Text('Save current look as Brand Kit'),
              ),
            ),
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
            Obx(() {
              const families = [
                'Plus Jakarta Sans', 'Inter', 'Montserrat',
                'Playfair Display', 'Space Grotesk', 'Lora', 'JetBrains Mono',
              ];
              String pick(String current) =>
                  families.contains(current) ? current : families.first;
              return Column(children: [
                DropdownButtonFormField<String>(
                  initialValue: pick(c.theme.value.fontHeading),
                  isDense: true,
                  decoration: const InputDecoration(
                      labelText: 'Heading font', isDense: true),
                  items: [
                    for (final f in families)
                      DropdownMenuItem(value: f, child: Text(f)),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      c.theme.value =
                          c.theme.value.copyWith(fontHeading: v);
                    }
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: pick(c.theme.value.fontBody),
                  isDense: true,
                  decoration: const InputDecoration(
                      labelText: 'Body font', isDense: true),
                  items: [
                    for (final f in families)
                      DropdownMenuItem(value: f, child: Text(f)),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      c.theme.value = c.theme.value.copyWith(fontBody: v);
                    }
                  },
                ),
              ]);
            }),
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

  /// One saved Brand Kit chip: tap applies, long-press deletes.
  Widget _brandKitCard(BuildContext sheetCtx, SlideDeckTheme t) {
    final pal = SlidePalette.fromTheme(t);
    return InkWell(
      onTap: () {
        c.applyBrandTheme(t);
        Navigator.pop(sheetCtx);
      },
      onLongPress: () async {
        final ok = await showDialog<bool>(
          context: sheetCtx,
          builder: (ctx) => AlertDialog(
            title: Text('Delete “${t.name}”?'),
            content: const Text('This Brand Kit will be removed.'),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Cancel')),
              FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Delete')),
            ],
          ),
        );
        if (ok == true) c.deleteBrandTheme(t.name);
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 96,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Dt.accent.withValues(alpha: 0.5)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 44,
              decoration: BoxDecoration(
                color: pal.bg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Theme.of(context).dividerColor),
              ),
              child: Center(
                child: Container(
                  width: 40,
                  height: 5,
                  decoration: BoxDecoration(
                    color: pal.accent,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(t.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 10.5, fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }

  void _saveBrandKitDialog(BuildContext context) {
    final ctrl = TextEditingController(text: c.theme.value.name);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Save Brand Kit'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Kit name',
            hintText: 'e.g. Acme Corp',
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              final name = ctrl.text.trim();
              Navigator.pop(ctx);
              if (name.isEmpty) return;
              await c.saveCurrentThemeAsBrandKit(name);
              AppSnackbar.showTop('Brand Kit saved', '“$name” is ready in Theme.');
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _updateTheme({List<int>? logo}) {
    // copyWith keeps the design tokens (card/background/decor styles,
    // heading case, radius) — rebuilding by hand used to reset them.
    c.theme.value = c.theme.value.copyWith(logoBytes: logo);
  }
}

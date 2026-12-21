/// Export: markdown, PDF, HTML, PPTX, browser preview, slide images.
///
/// Split from `slide_deck_controller.dart` - behavior is unchanged.
/// Contains: canGenerateImages, generateSlideImage(), _hintNoImageEngine(), _deckTitle, exportMarkdown()
///   exportPdf(), exportHtml(), previewInBrowser(), exportPptx(), templates
part of '../slide_deck_controller.dart';

extension SlideDeckControllerExport on SlideDeckController {
  bool get canGenerateImages {
    try {
      return Get.find<LocalImageService>().isModelLoaded.value;
    } catch (_) {
      return false;
    }
  }

  Future<void> generateSlideImage(int index) async {
    if (index < 0 || index >= slides.length) return;
    LocalImageService svc;
    try {
      svc = Get.find<LocalImageService>();
    } catch (_) {
      _hintNoImageEngine();
      return;
    }
    if (!svc.isModelLoaded.value) {
      _hintNoImageEngine();
      return;
    }
    final s = slides[index];
    final prompt = s.imagePrompt.trim().isEmpty
        ? '${topic.value.trim()}: ${s.title}'.trim()
        : s.imagePrompt.trim();
    imageBusyIndex.value = index;
    try {
      final bytes = await svc.generateImage(prompt: prompt);
      if (bytes != null && bytes.isNotEmpty) {
        s.imageBytes = bytes;
        s.imageSource = 'sd';
        s.imageCredit = null;
        s.imageUrl = null;
        slides.refresh();
      } else {
        AppSnackbar.showTop('Image failed', 'The image engine returned nothing.');
      }
    } catch (e) {
      AppSnackbar.showTop('Image failed', '$e');
      _log('Slide image failed', e);
    } finally {
      imageBusyIndex.value = -1;
    }
  }

  void _hintNoImageEngine() {
    AppSnackbar.showTop(
      'No image engine',
      'Load a Stable Diffusion model to render slide images.',
    );
  }

  StockImageService get _stock =>
      Get.isRegistered<StockImageService>()
          ? Get.find<StockImageService>()
          : Get.put(StockImageService());

  /// One slide's imagery source, honoring [imageMode]:
  /// Auto = real stock photo (Openverse, licensed + credited) → AI image;
  /// AI image = Stable Diffusion only; None = skip. Returns false when no
  /// source produced a usable image (the canvas then draws a designed
  /// placeholder instead of a broken box).
  Future<bool> _resolveSlideImage(Slide s) async {
    if (imageMode.value == 'None') return false;
    final query = s.imagePrompt.trim().isNotEmpty
        ? s.imagePrompt.trim()
        : '${topic.value.trim()}: ${s.title}'.trim();
    if (query.isEmpty) return false;

    if (imageMode.value != 'AI image') {
      final photo = await _stock.find(query);
      if (photo != null) {
        s.imageBytes = photo.bytes;
        s.imageCredit = photo.credit;
        s.imageSource = 'stock';
        s.imageUrl = null;
        return true;
      }
    }
    if (canGenerateImages) {
      try {
        final svc = Get.find<LocalImageService>();
        final bytes = await svc.generateImage(prompt: query);
        if (bytes != null && bytes.isNotEmpty) {
          s.imageBytes = bytes;
          s.imageCredit = null;
          s.imageSource = 'sd';
          s.imageUrl = null;
          return true;
        }
      } catch (_) {}
    }
    return false;
  }

  /// Fills every visual card that has no image yet (post-generation pass,
  /// like Gamma's media step). Sequential so local SD never runs twice at
  /// once, and the stage label narrates progress ("Card 3 of 8…").
  Future<void> _resolveDeckImages() async {
    if (imageMode.value == 'None' || slides.isEmpty) return;
    for (var i = 0; i < slides.length; i++) {
      final s = slides[i];
      if (!s.wantsImage) continue;
      if (s.imageBytes != null && s.imageBytes!.isNotEmpty) continue;
      if (s.imageUrl != null && s.imageUrl!.isNotEmpty) continue;
      genStage.value = 'Adding visuals — card ${i + 1} of ${slides.length}';
      imageBusyIndex.value = i;
      try {
        await _resolveSlideImage(s);
      } catch (_) {
        // One failed photo must not sink the deck.
      } finally {
        imageBusyIndex.value = -1;
      }
      slides.refresh();
    }
  }

  /// Deterministic post-generation QA (Gamma renders + checks every card;
  /// we run the pure-Dart auditor): budget/overflow/layout-rhythm issues
  /// become one honest summary instead of silent bad slides.
  void _reportAudit() {
    final issues = SlideDesignPass.audit(slides.toList(), amount: textAmount.value);
    if (issues.isEmpty) return;
    genStage.value = 'Quality check: ${issues.length} note(s) — see AI Audit';
    _log('Deck audit notes', issues.join(' | '));
  }

  String get _deckTitle =>
      topic.value.trim().isEmpty ? 'Untitled deck' : topic.value.trim();

  Future<void> exportMarkdown() async {
    if (slides.isEmpty) return;
    await PromptExport.shareAsMarkdown(
      deckToMarkdown(_deckTitle, slides.toList()),
      baseName: 'slides',
    );
  }

  Future<void> exportPdf() async {
    if (slides.isEmpty) return;
    try {
      // Real slide pages (16:9) with the deck theme — not a markdown dump.
      final bytes = await deckToPdf(_deckTitle, slides.toList(),
          theme: theme.value, aspect: aspect.value);
      final stamp = DateTime.now().millisecondsSinceEpoch;
      await ExportFile.quickExport(
        bytes: Uint8List.fromList(bytes),
        fileName: 'cubiclm_slides_$stamp.pdf',
        mimeType: 'application/pdf',
        category: 'slides',
      );
    } catch (e) {
      AppSnackbar.showTop('prompt_export_failed'.tr, '$e');
    }
  }

  Future<void> exportHtml() async {
    if (slides.isEmpty) return;
    try {
      final html = deckToHtml(_deckTitle, slides.toList(), theme: theme.value);
      final stamp = DateTime.now().millisecondsSinceEpoch;
      await ExportFile.quickExport(
        text: html,
        fileName: 'cubiclm_slides_$stamp.html',
        mimeType: 'text/html',
        shareText: html,
        category: 'slides',
      );
    } catch (e) {
      AppSnackbar.showTop('prompt_export_failed'.tr, '$e');
    }
  }

  Future<void> previewInBrowser() async {
    if (slides.isEmpty) return;
    try {
      final html = deckToHtml(_deckTitle, slides.toList(), theme: theme.value);
      final dir = await getTemporaryDirectory();
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final file = File('${dir.path}/cubiclm_slides_$stamp.html');
      await file.writeAsString(html, flush: true);
      final result = await OpenFile.open(file.path);
      if (result.type != ResultType.done) {
        AppSnackbar.showTop('Cannot open', 'No browser found.');
      }
    } catch (e) {
      AppSnackbar.showTop('prompt_export_failed'.tr, '$e');
    }
  }

  /// Full deck as a ZIP of high-res PNG slides (150 dpi renders of the
  /// exact PDF pages, so what exports is precisely what was designed).
  Future<void> exportPngZip() async {
    if (slides.isEmpty) return;
    try {
      final pdfBytes = await deckToPdf(_deckTitle, slides.toList(),
          theme: theme.value, aspect: aspect.value);
      final pages =
          await PdfOps.rasterPages(Uint8List.fromList(pdfBytes), dpi: 150);
      final archive = Archive();
      for (var i = 0; i < pages.length; i++) {
        final num = (i + 1).toString().padLeft(2, '0');
        archive.addFile(ArchiveFile('slide-$num.png', pages[i].length, pages[i]));
      }
      final out = ZipEncoder().encode(archive);
      if (out.isEmpty) throw Exception('ZIP encoder returned nothing.');
      final stamp = DateTime.now().millisecondsSinceEpoch;
      await ExportFile.quickExport(
        bytes: Uint8List.fromList(out),
        fileName: 'cubiclm_slides_$stamp.zip',
        mimeType: 'application/zip',
        category: 'slides',
      );
    } catch (e) {
      AppSnackbar.showTop('prompt_export_failed'.tr, '$e');
    }
  }

  Future<void> exportPptx() async {
    if (slides.isEmpty) return;
    try {
      final bytes = await deckToPptx(_deckTitle, slides.toList(),
          theme: theme.value, aspect: aspect.value);
      final stamp = DateTime.now().millisecondsSinceEpoch;
      await ExportFile.quickExport(
        bytes: Uint8List.fromList(bytes),
        fileName: 'cubiclm_slides_$stamp.pptx',
        mimeType:
            'application/vnd.openxmlformats-officedocument.presentationml.presentation',
        category: 'slides',
      );
    } catch (e) {
      AppSnackbar.showTop('prompt_export_failed'.tr, '$e');
    }
  }

  static const templates = SlideDeckControllerTemplates.templates;

}

/// Deck generation: outline, direct, import, URL, templates.
///
/// Split from `slide_deck_controller.dart` - behavior is unchanged.
/// Contains: generateOutline(), generateFromOutline(), generateDirectly(), generate(), importPptxFile()
///   generateFromUrl(), generateFromTemplate()
part of 'slide_deck_controller.dart';

extension SlideDeckControllerGenerate on SlideDeckController {
  Future<void> generateOutline() async {
    // .pptx sources skip the AI outline flow: structural import is instant
    // and exact, then Restyle/regen can redesign from real content.
    if (sourceFile.value != null &&
        sourceFile.value!.path.toLowerCase().endsWith('.pptx')) {
      await importPptxFile();
      return;
    }
    final t = topic.value.trim();
    if (t.isEmpty || generating.value) return;
    generating.value = true;
    lastError.value = null;
    try {
      String context = '';
      if (sourceFile.value != null) {
        final ext = sourceFile.value!.path.split('.').last;
        context = await DocumentExtractorService.extractText(
            sourceFile.value!.path, ext);
      }
      if (selectedDataSheetId.value != null) {
        final ds = Get.find<CubicDataController>().byId(selectedDataSheetId.value!);
        if (ds != null) {
          context += '\n--- DataSheet: ${ds.name} ---\n${_extractDataSheetText(ds)}';
        }
      }
      if (useResearch.value) {
        final result = await WebFetchService.augmentWithSources(t);
        context += result.augmentedText;
      }

      final raw = await _ask(
        prompt: 'Create an outline for a ${slideCount.value}-slide presentation about: $t\n\n'
            '${context.isNotEmpty ? "Use this context:\n$context" : ""}',
        system: outlineSystemPrompt(count: slideCount.value, topic: t, amount: textAmount.value),
        imagePath: inputImage.value?.path,
        onProgress: (fullText) {
          final parsed = parseOutline(fullText);
          if (parsed.isNotEmpty) {
            outline.assignAll(parsed);
            showingOutline.value = true;
          }
        },
      );
      final parsed = parseOutline(raw);
      if (parsed.isNotEmpty) {
        outline.assignAll(parsed);
        showingOutline.value = true;
      } else if (raw.trim().isNotEmpty) {
        lastError.value = 'Failed to parse outline JSON.';
      }
    } catch (e) {
      lastError.value = '$e';
      _log('Outline generation failed', e);
    } finally {
      generating.value = false;
    }
  }

  /// Gamma's core pipeline: one model call PER CARD with the layout locked
  /// by the (user-editable) outline. Small payloads keep even local models
  /// accurate — counts and layouts cannot drift the way a single whole-deck
  /// call does — and a card that fails parsing falls back to a deterministic
  /// card built from the outline, so the deck is always complete.
  Future<void> generateFromOutline() async {
    if (outline.isEmpty || generating.value) return;
    generating.value = true;
    lastError.value = null;
    try {
      final t = topic.value.trim();
      _deckBody = 'outline';
      final items = outline.toList();
      final built = <Slide>[];
      slides.assignAll(built);

      for (var i = 0; i < items.length; i++) {
        final item = items[i];
        final layout = Slide.normLayout(item.layout);
        genStage.value =
            'Card ${i + 1} of ${items.length} — ${item.title.isEmpty ? layout : item.title}';
        Slide card;
        try {
          final raw = await _ask(
            prompt: cardUserPrompt(
              topic: t.isEmpty ? 'Presentation' : t,
              index: i + 1,
              total: items.length,
              title: item.title,
              intent: item.intent.isNotEmpty ? item.intent : item.description,
              layout: layout,
              keyPoints: item.keyPoints,
              prevTitle: i > 0 ? items[i - 1].title : null,
              nextTitle:
                  i < items.length - 1 ? items[i + 1].title : null,
            ),
            system: cardSystemPrompt(
                layout: layout,
                style: style.value,
                visualStyle: visualStyle.value, amount: textAmount.value,
                audience: audience.value),
            imagePath: inputImage.value?.path,
          );
          final parsed = parseSlides(raw);
          card = parsed.isNotEmpty
              ? parsed.first
              : SlideDesignPass.fallbackSlideFromOutline(item);
        } catch (_) {
          card = SlideDesignPass.fallbackSlideFromOutline(item);
        }
        // The outline is the contract: layout locked, imagery intent kept.
        card.layout = layout;
        if (card.title.trim().isEmpty) card.title = item.title;
        if (card.imagePrompt.trim().isEmpty) {
          card.imagePrompt = item.imageQuery;
        }
        built.add(card);
        // Live grid: finished cards appear while later ones still write.
        slides.assignAll(built);
      }

      // The deterministic design pass is what makes the deck look
      // professionally designed: variant rhythm, budgets, icon fills,
      // stats/step/column normalization.
      SlideDesignPass.applyDeck(slides, amount: textAmount.value);
      showingOutline.value = false;
      await _resolveDeckImages();
      _reportAudit();
    } catch (e) {
      lastError.value = '$e';
      _log('Deck generation failed', e);
    } finally {
      generating.value = false;
      genStage.value = '';
    }
  }

  Future<void> generateDirectly() async {
    final t = topic.value.trim();
    if (t.isEmpty || generating.value) return;
    generating.value = true;
    _deckBody = 'direct';
    regenIndex.value = -1;
    lastError.value = null;
    try {
      String context = '';
      if (sourceFile.value != null) {
        final ext = sourceFile.value!.path.split('.').last;
        context = await DocumentExtractorService.extractText(
            sourceFile.value!.path, ext);
      }

      final raw = await _ask(
        prompt: 'Create a ${slideCount.value}-slide presentation about: $t\n\n'
            '${context.isNotEmpty ? "Use this context:\n$context" : ""}',
        system: slideSystemPrompt(
            count: slideCount.value,
            style: style.value,
            visualStyle: visualStyle.value, amount: textAmount.value,
            audience: audience.value),
        imagePath: inputImage.value?.path,
        onProgress: (fullText) {
          final parsed = parseSlides(fullText);
          if (parsed.isNotEmpty) {
            slides.assignAll(parsed);
          }
        },
      );
      final parsed = parseSlides(raw);
      slides.assignAll(parsed);
      SlideDesignPass.applyDeck(slides, amount: textAmount.value);
      await _resolveDeckImages();
      _reportAudit();
    } catch (e) {
      lastError.value = '$e';
      _log('Deck generation failed', e);
    } finally {
      generating.value = false;
      genStage.value = '';
    }
  }

  Future<void> generate() async {
    // Default to outline workflow for Gemma level
    await generateOutline();
  }

  /// Structural .pptx import: real slides in, editable deck out. No AI
  Future<void> importPptxFile() async {
    final f = sourceFile.value;
    if (f == null || generating.value) return;
    generating.value = true;
    lastError.value = null;
    try {
      _deckBody = 'import';
      final bytes = await f.readAsBytes();
      final parsed = parsePptx(bytes);
      if (parsed.isEmpty) {
        lastError.value =
            'No readable slides found in ${f.path.split('/').last}.';
        return;
      }
      slides.assignAll(parsed);
      SlideDesignPass.applyDeck(slides, keepVariant: true, amount: textAmount.value);
      outline.clear();
      showingOutline.value = false;
      final base = f.path.split('/').last.replaceAll(
          RegExp(r'\.pptx$', caseSensitive: false), '');
      topic.value = base.isEmpty ? 'Imported deck' : base;
      AppSnackbar.showTop('Imported ${parsed.length} slides',
          'Restyle or regenerate any slide to redesign.',
          logHistory: true);
    } catch (e) {
      lastError.value = '$e';
      _log('PPTX import failed', e);
    } finally {
      generating.value = false;
    }
  }

  /// Generate a deck from a website URL.
  Future<void> generateFromUrl(String url) async {
    if (generating.value || url.trim().isEmpty) return;
    generating.value = true;
    lastError.value = null;
    try {
      final content = await WebFetchService.fetchAsText(url);
      if (content == null || content.isEmpty) {
        throw Exception('Could not extract content from the provided URL.');
      }

      topic.value = 'Presentation based on $url';
      final raw = await _ask(
        prompt: 'Create a ${slideCount.value}-slide presentation outline based on this web content:\n\n$content',
        system: outlineSystemPrompt(count: slideCount.value, topic: topic.value, amount: textAmount.value),
      );
      final parsed = parseOutline(raw);
      if (parsed.isNotEmpty) {
        outline.assignAll(parsed);
        showingOutline.value = true;
      }
    } catch (e) {
      lastError.value = '$e';
      _log('URL-to-Deck failed', e);
    } finally {
      generating.value = false;
    }
  }
  Future<void> generateFromTemplate(String templateName) async {
    final skeleton = SlideDeckController.templates[templateName];
    if (skeleton == null) return;
    final t = topic.value.trim();
    if (t.isEmpty || generating.value) return;
    generating.value = true;
    lastError.value = null;
    slideCount.value = skeleton.length;
    _deckBody = 'template';
    try {
      final structureHint = skeleton
          .asMap()
          .entries
          .map((e) =>
              'Slide ${e.key + 1}: "${e.value['title']}" (layout: ${e.value['layout']})')
          .join('\n');
      final raw = await _ask(
        prompt: 'Create a ${skeleton.length}-slide presentation about: $t\n\n'
            'Follow this exact slide structure:\n$structureHint',
        system: slideSystemPrompt(
            count: skeleton.length,
            style: style.value,
            audience: audience.value),
        onProgress: (fullText) {
          final parsed = parseSlides(fullText);
          if (parsed.isNotEmpty) {
            slides.assignAll(parsed);
          }
        },
      );
      final parsed = parseSlides(raw);
      slides.assignAll(parsed);
      SlideDesignPass.applyDeck(slides, amount: textAmount.value);
      await _resolveDeckImages();
      _reportAudit();
    } catch (e) {
      lastError.value = '$e';
      _log('Template generation failed', e);
    } finally {
      generating.value = false;
      genStage.value = '';
    }
  }

  /// Gamma "Paste in text": notes / an existing outline / a document dump.
  /// - preserve: blocks (split on `---` or headings) become slides EXACTLY
  ///   as written — deterministic, no model call.
  /// - generate: AI builds an (editable) outline from the text, then the
  ///   normal per-card pipeline runs.
  /// - condense: same, but instructed to summarize faithfully.
  Future<void> generateFromPastedText(String text,
      {required String mode}) async {
    final t = text.trim();
    if (t.isEmpty || generating.value) return;
    if (mode == 'preserve') {
      await buildDeckFromPastedText(t);
      return;
    }
    generating.value = true;
    lastError.value = null;
    _deckBody = 'paste';
    try {
      final items = SlideDesignPass.outlineFromPastedText(t);
      topic.value = items.isNotEmpty && items.first.title.isNotEmpty
          ? items.first.title
          : 'Pasted presentation';
      genStage.value = 'Reading your text…';
      final raw = await _ask(
        prompt: 'Create an outline for a ${slideCount.value}-slide presentation '
            'from this ${mode == 'condense' ? 'text — condense it faithfully, keeping key facts and numbers' : 'text'}:\n\n$t',
        system: outlineSystemPrompt(
            count: slideCount.value,
            topic: topic.value,
            amount: textAmount.value),
        imagePath: inputImage.value?.path,
      );
      final parsed = parseOutline(raw);
      if (parsed.isNotEmpty) {
        outline.assignAll(parsed);
        showingOutline.value = true;
      } else {
        lastError.value = 'Could not build an outline from that text.';
      }
    } catch (e) {
      lastError.value = '$e';
      _log('Paste-text outline failed', e);
    } finally {
      generating.value = false;
      genStage.value = '';
    }
  }

  /// Preserve-exact deck: pasted blocks → slides verbatim (Gamma's
  /// "Preserve this exact text" + slide-by-slide `---` control).
  Future<void> buildDeckFromPastedText(String text) async {
    final items = SlideDesignPass.outlineFromPastedText(text);
    if (items.isEmpty) {
      lastError.value = 'Nothing to build — paste some text first.';
      return;
    }
    generating.value = true;
    lastError.value = null;
    _deckBody = 'paste-preserve';
    try {
      topic.value = items.first.title;
      slides.assignAll(items
          .map((o) => SlideDesignPass.fallbackSlideFromOutline(o,
              amount: textAmount.value))
          .toList());
      SlideDesignPass.applyDeck(slides, amount: textAmount.value);
      outline.clear();
      showingOutline.value = false;
      await _resolveDeckImages();
      _reportAudit();
    } catch (e) {
      lastError.value = '$e';
      _log('Paste-preserve build failed', e);
    } finally {
      generating.value = false;
      genStage.value = '';
    }
  }

}

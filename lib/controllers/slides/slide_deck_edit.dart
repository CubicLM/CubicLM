/// Slide editing: transform, audit, translate, polish, data, resize, TOC, images, order, theme, helpers.
///
/// Split from `slide_deck_controller.dart` - behavior is unchanged.
/// Contains: transformLayout(), auditDeck(), translateDeck(), polishDesign(), injectLiveData(), resizeDeck()
///   generateTOC(), findStockImage(), regenerateSlide(), refineSlide(), restyleDeck(), applyEdit()
///   addBlank(), deleteSlide(), duplicateSlide(), moveSlide(), clearDeck(), applyThemePreset()
///   changeSlideLayout(), _ask(), _log(), _extractDataSheetText()
part of '../slide_deck_controller.dart';

extension SlideDeckControllerEdit on SlideDeckController {
  /// Carries the previous card's resolved imagery (bytes/url/credit/source)
  /// onto a regenerated card and re-runs the single-card design pass, so a
  /// text rewrite never throws away a good photo or breaks its budget.
  Slide _preserveImageMeta(Slide next, Slide previous) {
    next.layout = previous.layout;
    if (next.imageBytes == null || next.imageBytes!.isEmpty) {
      next.imageBytes = previous.imageBytes;
    }
    if (next.imageUrl == null || next.imageUrl!.isEmpty) {
      next.imageUrl = previous.imageUrl;
    }
    next.imageCredit ??= previous.imageCredit;
    if (next.imageSource == 'none') next.imageSource = previous.imageSource;
    if (next.imagePrompt.trim().isEmpty) {
      next.imagePrompt = previous.imagePrompt;
    }
    SlideDesignPass.normalizeStructure(next);
    SlideDesignPass.enforceBudgets(next);
    SlideDesignPass.fillIcons(next);
    return next;
  }

  /// Transform a slide's layout while intelligently adapting content
  /// (Gamma's "Try new layout"): the target layout is locked by the card
  /// prompt, facts stay, and the current image/credit survive the swap.
  Future<void> transformLayout(int index, String targetLayout) async {
    if (generating.value || index < 0 || index >= slides.length) return;
    generating.value = true;
    regenIndex.value = index;
    try {
      final s = slides[index];
      final layout = Slide.normLayout(targetLayout);
      final raw = await _ask(
        prompt: 'Transform this card into layout "$layout".\n'
            'Current card JSON:\n${jsonEncode(s.toMap())}\n\n'
            'Re-express the SAME facts in the "$layout" schema — merge, split '
            'or re-label fields as that layout needs, but invent no new data.',
        system: cardSystemPrompt(
            layout: layout,
            style: style.value,
            visualStyle: visualStyle.value, amount: textAmount.value,
            audience: audience.value),
      );
      final parsed = parseSlides(raw);
      if (parsed.isNotEmpty) {
        final next = parsed.first;
        next.layout = layout;
        next.imageBytes = s.imageBytes;
        next.imageUrl = s.imageUrl;
        next.imageCredit = s.imageCredit;
        next.imageSource = s.imageSource;
        if (next.imagePrompt.trim().isEmpty) {
          next.imagePrompt = s.imagePrompt;
        }
        SlideDesignPass.normalizeStructure(next);
        SlideDesignPass.enforceBudgets(next);
        SlideDesignPass.fillIcons(next);
        slides[index] = next;
      } else {
        lastError.value = 'Layout transform returned nothing usable.';
      }
    } catch (e) {
      _log('Layout transformation failed', e);
      lastError.value = '$e';
    } finally {
      generating.value = false;
      regenIndex.value = -1;
    }
  }

  /// Gamma-style QA loop: deterministic checks first (budgets, density,
  /// layout repetition — code, not vibes), then ONE targeted AI pass that
  /// returns structured fixes only, applied via
  /// [SlideDesignPass.applyAuditFixes]. The critique must name a fix or it
  /// does not count.
  Future<void> auditDeck() async {
    if (generating.value || slides.isEmpty) return;
    generating.value = true;
    try {
      final issues = SlideDesignPass.audit(slides.toList(), amount: textAmount.value);
      final summary = slides
          .asMap()
          .entries
          .map((e) =>
              '${e.key + 1}. [${e.value.layout}] ${e.value.title} — ${e.value.points.length} points: ${e.value.points.join('; ')}')
          .join('\n');
      final raw = await _ask(
        prompt: 'Audit this presentation.\n\n'
            'Deterministic issues already found:\n${issues.isEmpty ? '(none)' : issues.map((i) => '- $i').join('\n')}\n\n'
            'Deck:\n$summary\n\n'
            'Return ONLY a JSON array of safe mechanical fixes, e.g. '
            '[{"index":2,"action":"trim","value":""},{"index":3,"action":"layout","value":"icongrid"},{"index":4,"action":"shorten_title","value":"Short Title"}]. '
            'action is trim | layout | shorten_title. index is 1-based. Empty array if nothing to fix. No prose.',
        system:
            'You are a strict presentation QA editor. Output ONLY the JSON array of fixes inside one ```slides fence.',
      );
      final fixes = _parseFixList(raw);
      final applied = SlideDesignPass.applyAuditFixes(slides, fixes);
      slides.refresh();
      final remaining = SlideDesignPass.audit(slides.toList(), amount: textAmount.value).length;
      AppSnackbar.showTop(
        'AI Audit complete',
        '${issues.length} issue(s) found • $applied fix(es) applied'
        '${remaining > 0 ? ' • $remaining note(s) left' : ' • deck clean'}.',
        type: applied > 0 ? 'success' : 'general',
      );
    } catch (e) {
      _log('Audit failed', e);
      final issues = SlideDesignPass.audit(slides.toList(), amount: textAmount.value);
      AppSnackbar.showTop(
        'Audit notes',
        issues.isEmpty
            ? 'Deterministic checks passed; AI pass unavailable ($e).'
            : issues.take(3).join('\n'),
      );
    } finally {
      generating.value = false;
    }
  }

  /// Extracts the fixes JSON array from a model reply (fence-aware, loose).
  List<dynamic> _parseFixList(String raw) {
    var text = raw.replaceAll(RegExp(r'<think>[\s\S]*?</think>'), '');
    final fence = RegExp(r'```(\w*)\n([\s\S]*?)```').firstMatch(text);
    if (fence != null) text = fence.group(2) ?? text;
    final start = text.indexOf('[');
    final end = text.lastIndexOf(']');
    if (start < 0 || end <= start) return const [];
    try {
      final decoded = jsonDecode(text.substring(start, end + 1));
      return decoded is List ? decoded : const [];
    } catch (_) {
      return const [];
    }
  }

  /// AI-powered deck translation.
  Future<void> translateDeck(String targetLang) async {
    if (generating.value || slides.isEmpty) return;
    generating.value = true;
    lastError.value = null;
    try {
      final t = topic.value.trim();
      final contentSummary = StringBuffer();
      for (var i = 0; i < slides.length; i++) {
        final s = slides[i];
        contentSummary.writeln(
            'Slide ${i + 1}: ${s.title} — ${s.points.join(", ")}');
      }

      final raw = await _ask(
        prompt: 'Translate the entire presentation about "$t" into $targetLang.\n\n'
            'Current content:\n${contentSummary.toString()}\n'
            'Maintain the same number of slides and JSON structure. Translate titles, points, notes, and speaker notes.',
        system: 'You are a translation expert. Output ONLY valid JSON in the ```slides fence.',
      );
      final parsed = parseSlides(raw);
      if (parsed.length == slides.length) {
        // Preserve images/icons
        for (var i = 0; i < parsed.length; i++) {
          parsed[i].imageBytes = slides[i].imageBytes;
          parsed[i].imageUrl = slides[i].imageUrl;
          parsed[i].icons = slides[i].icons;
        }
        slides.assignAll(parsed);
      }
    } catch (e) {
      lastError.value = '$e';
      _log('Translation failed', e);
    } finally {
      generating.value = false;
    }
  }

  /// One-click design polish: the deterministic design pass (budgets,
  /// variant rhythm, icon fills, structure normalization) + an audit
  /// verdict — no AI call, instant and predictable.
  void polishDesign() {
    if (slides.isEmpty) return;
    SlideDesignPass.applyDeck(slides, keepVariant: true, amount: textAmount.value);
    slides.refresh();
    final issues = SlideDesignPass.audit(slides.toList(), amount: textAmount.value);
    AppSnackbar.showTop(
      'Design polished',
      issues.isEmpty
          ? 'Deck is clean — budgets, icons and layout rhythm applied.'
          : '${issues.length} quality note(s) remain. Run AI Audit to auto-fix.',
      type: issues.isEmpty ? 'success' : 'general',
    );
  }

  /// Pull live data (Weather, Stocks) and inject into the deck.
  Future<void> injectLiveData(String query) async {
    if (generating.value || slides.isEmpty) return;
    generating.value = true;
    try {
      final result = await WebFetchService.augmentWithWebContent('Find current stats for: $query');
      final raw = await _ask(
        prompt: 'Update the "Stats" or "Chart" slides in the current deck with this live data:\n$result\n\n'
            'Current slides: ${jsonEncode(slides.map((s) => s.toMap()).toList())}',
        system: 'Extract specific numbers and update the JSON. Output only the ```slides block.',
      );
      final parsed = parseSlides(raw);
      if (parsed.isNotEmpty) {
        // Find a stats/chart slide to update
        final targetIdx = slides.indexWhere((s) => s.layout == 'stats' || s.layout == 'chart');
        if (targetIdx != -1 && parsed.any((s) => s.layout == 'stats' || s.layout == 'chart')) {
          final updated = parsed.firstWhere((s) => s.layout == 'stats' || s.layout == 'chart');
          slides[targetIdx] = updated;
        }
      }
    } catch (e) {
      _log('Live data injection failed', e);
    } finally {
      generating.value = false;
    }
  }

  /// AI-powered deck resizing to fit different time constraints.
  /// Merges or splits slides while maintaining logical flow.
  Future<void> resizeDeck(int targetCount) async {
    if (generating.value || slides.isEmpty || targetCount == slides.length) return;
    generating.value = true;
    lastError.value = null;
    try {
      final t = topic.value.trim();
      final contentSummary = StringBuffer();
      for (var i = 0; i < slides.length; i++) {
        final s = slides[i];
        contentSummary.writeln(
            'Slide ${i + 1} [${s.layout}]: ${s.title} — ${s.points.join(", ")}');
      }

      final raw = await _ask(
        prompt: 'Resize this presentation about "$t" from ${slides.length} slides to EXACTLY $targetCount slides.\n\n'
            'Current content:\n${contentSummary.toString()}\n'
            'Intelligently merge or split content to fit the new count while preserving all key information and logical flow.\n'
            'Output the new deck in the same JSON schema.',
        system: slideSystemPrompt(
            count: targetCount,
            style: style.value,
            visualStyle: visualStyle.value, amount: textAmount.value,
            audience: audience.value),
      );
      final parsed = parseSlides(raw);
      if (parsed.length == targetCount) {
        slides.assignAll(parsed);
      } else {
        lastError.value = 'Resize failed: model returned ${parsed.length} slides (expected $targetCount).';
      }
    } catch (e) {
      lastError.value = '$e';
      _log('Deck resize failed', e);
    } finally {
      generating.value = false;
    }
  }

  /// Auto-generate a "Table of Contents" slide based on current deck.
  void generateTOC() {
    if (slides.isEmpty) return;
    final tocPoints = slides.skip(1).take(10).map((s) => s.title).toList();
    final tocSlide = Slide(
      title: 'Table of Contents',
      points: tocPoints,
      layout: 'bullets',
      notes: 'Overview of the presentation topics.',
      speakerNotes: 'Here is what we will be covering today.',
    );
    // Insert after title slide
    slides.insert(1, tocSlide);
  }

  /// Find a real, licensed stock photo for this card (Openverse via
  /// [StockImageService]): downloads + normalizes the bytes and keeps the
  /// CC attribution with the slide so exports stay honest.
  Future<void> findStockImage(int index) async {
    if (index < 0 || index >= slides.length || generating.value) return;
    final s = slides[index];
    final q = s.imagePrompt.trim().isNotEmpty
        ? s.imagePrompt.trim()
        : '${topic.value.trim()}: ${s.title}'.trim();
    if (q.isEmpty) {
      AppSnackbar.showTop('No image prompt', 'Write an image prompt first.');
      return;
    }
    stockImageBusyIndex.value = index;
    try {
      final photo = await _stock.find(q);
      if (photo != null) {
        s.imageBytes = photo.bytes;
        s.imageCredit = photo.credit;
        s.imageSource = 'stock';
        s.imageUrl = null;
        slides.refresh();
      } else {
        AppSnackbar.showTop(
            'No stock photo found', 'Try a simpler image prompt.');
      }
    } catch (e) {
      _log('Stock image find failed', e);
      AppSnackbar.showTop('Stock lookup failed', '$e');
    } finally {
      stockImageBusyIndex.value = -1;
    }
  }

  /// Regenerate one slide in place (keeps the rest of the deck).
  Future<void> regenerateSlide(int index) async {
    if (generating.value ||
        index < 0 ||
        index >= slides.length ||
        topic.value.trim().isEmpty) {
      return;
    }
    generating.value = true;
    regenIndex.value = index;
    lastError.value = null;
    try {
      final currentSlide = slides[index];
      final raw = await _ask(
        prompt: slideRegenPrompt(
          topic: topic.value.trim(),
          index: index + 1,
          current: currentSlide,
          prevTitle: index > 0 ? slides[index - 1].title : null,
          nextTitle: index < slides.length - 1 ? slides[index + 1].title : null,
        ),
        // Locked-layout card prompt: small payload, layout cannot drift.
        system: cardSystemPrompt(
            layout: currentSlide.layout,
            style: style.value,
            visualStyle: visualStyle.value, amount: textAmount.value,
            audience: audience.value),
        onProgress: (fullText) {
          final parsed = parseSlides(fullText);
          if (parsed.isNotEmpty) {
            slides[index] = _preserveImageMeta(parsed.first, currentSlide);
          }
        },
      );
      final parsed = parseSlides(raw);
      if (parsed.isNotEmpty) {
        slides[index] = _preserveImageMeta(parsed.first, currentSlide);
      }
    } catch (e) {
      lastError.value = '$e';
      _log('Slide regen failed', e);
    } finally {
      generating.value = false;
      regenIndex.value = -1;
    }
  }

  /// AI-powered slide refinement.
  Future<void> refineSlide(int index, String instruction) async {
    if (generating.value ||
        index < 0 ||
        index >= slides.length ||
        instruction.trim().isEmpty) {
      return;
    }
    generating.value = true;
    regenIndex.value = index;
    lastError.value = null;
    try {
      final currentSlide = slides[index];
      final raw = await _ask(
        prompt: 'Rewrite card ${index + 1} of the "$topic" deck based on this instruction:\n'
            '"${instruction.trim()}"\n\n'
            'Current card JSON:\n${jsonEncode(currentSlide.toMap())}\n\n'
            'Apply the instruction, keep the same layout and facts unless the instruction says otherwise.',
        system: cardSystemPrompt(
            layout: currentSlide.layout,
            style: style.value,
            visualStyle: visualStyle.value, amount: textAmount.value,
            audience: audience.value),
        onProgress: (fullText) {
          final parsed = parseSlides(fullText);
          if (parsed.isNotEmpty) {
            slides[index] = _preserveImageMeta(parsed.first, currentSlide);
          }
        },
      );
      final parsed = parseSlides(raw);
      if (parsed.isNotEmpty) {
        slides[index] = _preserveImageMeta(parsed.first, currentSlide);
      }
    } catch (e) {
      lastError.value = '$e';
      _log('Slide refine failed', e);
    } finally {
      generating.value = false;
      regenIndex.value = -1;
    }
  }

  /// One-click restyle.
  Future<void> restyleDeck(String newStyle) async {
    if (generating.value || topic.value.trim().isEmpty || slides.isEmpty) return;
    generating.value = true;
    regenIndex.value = -1;
    lastError.value = null;
    final oldStyle = style.value;
    style.value = newStyle;
    try {
      final contentSummary = StringBuffer();
      for (var i = 0; i < slides.length; i++) {
        final s = slides[i];
        contentSummary.writeln(
            'Slide ${i + 1} [${s.layout}]: ${s.title} — ${s.points.take(3).join(", ")}');
      }
      final raw = await _ask(
        prompt: 'Restyle this ${slides.length}-slide presentation about: ${topic.value.trim()}\n\n'
            'Current content:\n${contentSummary.toString()}\n'
            'Keep the same number of slides and preserve the same information. '
            'Rewrite tone, wording, and layout choices to match "$newStyle" style.\n'
            'Do NOT change the facts or data — only change the voice, style, and layout.',
        system: slideSystemPrompt(
            count: slides.length,
            style: newStyle,
            visualStyle: visualStyle.value, amount: textAmount.value,
            audience: audience.value),
        onProgress: (fullText) {
          final parsed = parseSlides(fullText);
          if (parsed.isNotEmpty) {
            // Preserve existing images during restyle streaming
            for (var i = 0; i < parsed.length && i < slides.length; i++) {
              parsed[i].imageBytes = slides[i].imageBytes;
              parsed[i].imageUrl = slides[i].imageUrl;
            }
            slides.assignAll(parsed);
          }
        },
      );
      final parsed = parseSlides(raw);
      if (parsed.length == slides.length) {
        for (var i = 0; i < parsed.length; i++) {
          parsed[i].imageBytes = slides[i].imageBytes;
        }
        slides.assignAll(parsed);
        SlideDesignPass.applyDeck(slides, keepVariant: true, amount: textAmount.value);
      } else {
        lastError.value =
            'Restyle returned ${parsed.length} slides (expected ${slides.length}). Keeping original.';
        style.value = oldStyle;
      }
    } catch (e) {
      lastError.value = '$e';
      style.value = oldStyle;
      _log('Deck restyle failed', e);
    } finally {
      generating.value = false;
    }
  }

  void applyEdit(int index,
      {required String title,
      String subtitle = '',
      String quoteAuthor = '',
      required String pointsText,
      required String imagePrompt,
      required String notes,
      required String layout,
      Map<String, dynamic>? chartData}) {
    if (index < 0 || index >= slides.length) return;
    final s = slides[index];
    s.title = title.trim().isEmpty ? 'Untitled' : title.trim();
    s.subtitle = subtitle.trim();
    s.quoteAuthor = quoteAuthor.trim();
    final pts = pointsText
        .split('\n')
        .map((e) => e.trim().replaceFirst(RegExp(r'^[-*•]\s+'), ''))
        .where((e) => e.isNotEmpty)
        .toList();
    s.points = pts;
    s.layout = Slide.normLayout(layout);
    // Structured layouts render from their own fields — parse the same
    // lines the editor showed back into those fields, or edits would
    // silently do nothing on stats/steps/table slides.
    (String, String) splitKV(String line) {
      final idx = line.indexOf(':');
      return idx > 0
          ? (line.substring(0, idx).trim(), line.substring(idx + 1).trim())
          : (line.trim(), '');
    }

    switch (s.layout) {
      case 'stats':
      case 'bignumber':
        s.stats = [
          for (final l in pts)
            if (l.contains(':'))
              {'value': splitKV(l).$1, 'label': splitKV(l).$2}
            else
              {'value': l, 'label': ''},
        ];
        break;
      case 'timeline':
      case 'process':
        s.steps = [
          for (final l in pts) {'label': splitKV(l).$1, 'sub': splitKV(l).$2},
        ];
        break;
      case 'table':
        s.tableData = [
          for (final l in pts) l.split(',').map((c) => c.trim()).toList(),
        ];
        break;
      case 'comparison':
        final mid = pts.length ~/ 2;
        s.columns = [pts.sublist(0, mid), pts.sublist(mid)];
        break;
    }
    if (layout == 'chart' && chartData != null) {
      s.chartData = chartData;
    }
    s.imagePrompt = imagePrompt.trim();
    s.notes = notes.trim();
    SlideDesignPass.normalizeStructure(s);
    SlideDesignPass.enforceBudgets(s, textAmount.value);
    SlideDesignPass.fillIcons(s);
    slides.refresh();
  }

  void addBlank() {
    slides.add(Slide(title: 'New slide', points: []));
  }

  void deleteSlide(int index) {
    if (index < 0 || index >= slides.length) return;
    slides.removeAt(index);
  }

  void duplicateSlide(int index) {
    if (index < 0 || index >= slides.length) return;
    if (slides.length >= SlideDeckController.maxSlides) {
      lastError.value = 'Max $SlideDeckController.maxSlides slides reached.';
      return;
    }
    final src = slides[index];
    final copy = Slide.fromMap(src.toMap());
    copy.imageBytes = src.imageBytes;
    slides.insert(index + 1, copy);
  }

  void moveSlide(int index, int dir) {
    final j = index + dir;
    if (index < 0 || index >= slides.length || j < 0 || j >= slides.length) {
      return;
    }
    final s = slides.removeAt(index);
    slides.insert(j, s);
  }

  void clearDeck() {
    slides.clear();
    outline.clear();
    showingOutline.value = false;
    lastError.value = null;
    _deckId = null;
    _deckBody = 'outline';
  }

  /// Reopens a saved deck (recent list): copies slides so later edits never
  /// mutate the stored snapshot until the autosave writes them back.
  void openDeck(SavedSlideDeck d) {
    _deckId = d.id;
    _deckBody = d.body;
    topic.value = d.name;
    if (SlideDeckController.aspectOptions.contains(d.aspectName)) {
      aspectName.value = d.aspectName;
    }
    theme.value = d.theme;
    final copies = <Slide>[];
    for (final s in d.slides) {
      final c = Slide.fromMap(s.toMap());
      c.imageBytes = s.imageBytes;
      c.imageUrl = s.imageUrl;
      c.imageCredit = s.imageCredit;
      c.imageSource = s.imageSource;
      copies.add(c);
    }
    slides.assignAll(copies);
    outline.clear();
    showingOutline.value = false;
    lastError.value = null;
  }

  /// Deletes a saved deck; deleting the open one also clears the canvas.
  Future<void> deleteDeck(String id) async {
    await _deckStore.delete(id);
    recentDecks.removeWhere((e) => e.id == id);
    if (_deckId == id) clearDeck();
  }

  /// One-click theme switch: instant, no AI call, content untouched.
  /// Brand-kit logo survives the swap. Unknown names fall back to default.
  /// copyWith carries the preset's design tokens (card/background/decor
  /// styles, heading case, radius) — rebuilding by hand used to drop them.
  void applyThemePreset(String name) {
    final preset = SlideThemePresets.byName(name);
    theme.value = preset.copyWith(logoBytes: theme.value.logoBytes);
  }

  Future<void> changeSlideLayout(int index, String newLayout) async {
    if (index < 0 || index >= slides.length) return;
    slides[index].layout = newLayout;
    slides.refresh();
  }

  Future<String> _ask({required String prompt, required String system, String? imagePath, void Function(String)? onProgress}) async {
    final settings = Get.find<SettingsController>();
    final buf = StringBuffer();
    if (settings.inferenceMode.value == 'cloud') {
      final cloud = Get.find<CloudService>();
      String? imgBase64;
      if (imagePath != null && !kIsWeb) {
        try {
          imgBase64 =
              await compute(base64Encode, await File(imagePath).readAsBytes());
        } catch (_) {}
      }
      await for (final chunk in cloud.streamMessage(
        [
          {'role': 'system', 'content': system},
          {'role': 'user', 'content': prompt},
        ],
        temperature: settings.temperature.value,
        maxTokens:
            settings.autoTuneParams.value ? null : settings.maxTokens.value,
        imageBase64: imgBase64,
        includeTools: false,
      )) {
        buf.write(chunk);
        onProgress?.call(buf.toString());
      }
      return buf.toString().trim();
    }
    final inference = Get.find<InferenceService>();
    if (!inference.isModelLoaded.value) {
      throw Exception('No local model loaded.');
    }
    await inference.generate(
      prompt: prompt,
      systemPrompt: system,
      source: 'slides',
      imagePath: imagePath,
      onToken: (t) {
        buf.write(t);
        onProgress?.call(buf.toString());
      },
    );
    return buf.toString().trim();
  }

  /// AI Inline text refinement: shorten, elaborate, make_punchy, fix_grammar, rephrase.
  Future<void> refineText(int index, String field, String action) async {
    if (generating.value || index < 0 || index >= slides.length) return;
    generating.value = true;
    regenIndex.value = index;
    try {
      final s = slides[index];
      final target = field == 'title' ? s.title : (field == 'subtitle' ? s.subtitle : s.points.join('\n'));
      final raw = await _ask(
        prompt: 'Refine this slide $field with action "$action".\n'
            'Current text:\n"$target"\n\n'
            'Return ONLY the refined text without markdown explanation.',
        system: 'You are an expert presentation copywriter. Return ONLY the polished text.',
      );
      if (raw.trim().isNotEmpty) {
        if (field == 'title') {
          s.title = raw.trim();
        } else if (field == 'subtitle') {
          s.subtitle = raw.trim();
        } else {
          s.points = raw.split('\n').map((e) => e.replaceFirst(RegExp(r'^\d+\.\s*|-\s*'), '').trim()).where((e) => e.isNotEmpty).toList();
        }
        SlideDesignPass.normalizeStructure(s);
        SlideDesignPass.enforceBudgets(s);
        slides.refresh();
      }
    } catch (e) {
      _log('Text refinement failed', e);
      lastError.value = '$e';
    } finally {
      generating.value = false;
      regenIndex.value = -1;
    }
  }

  /// Assign smart icons based on points.
  void matchIcons(int index) {
    if (index < 0 || index >= slides.length) return;
    final s = slides[index];
    final defaultIcons = ['zap', 'star', 'check', 'shield', 'target', 'rocket', 'lightbulb', 'award'];
    s.icons = List.generate(s.points.length, (i) => defaultIcons[i % defaultIcons.length]);
    SlideDesignPass.fillIcons(s);
    slides.refresh();
    AppSnackbar.showTop('Icons matched', 'Assigned smart icons to card ${index + 1}.');
  }

  void _log(String message, Object e) {
    try {
      Get.find<AppLogService>().warning(
        message,
        details: '$e',
        category: LogCategory.chat,
      );
    } catch (_) {}
  }

  String _extractDataSheetText(SmartFile ds) {
    final buf = StringBuffer();
    if (ds.sheets != null) {
      for (final s in ds.sheets!) {
        buf.writeln('Sheet: ${s.name}');
        s.cells.forEach((k, v) {
          if (v.value.isNotEmpty) buf.writeln('$k: ${v.value}');
        });
      }
    }
    if (ds.hybridBlocks != null) {
      for (final b in ds.hybridBlocks!) {
        buf.writeln('Block: ${b.title} (${b.type})');
        if (b.docContent != null) buf.writeln(b.docContent);
        b.spreadsheetCells?.forEach((k, v) {
          if (v.value.isNotEmpty) buf.writeln('$k: ${v.value}');
        });
      }
    }
    return buf.toString();
  }
}

class SlideDeckControllerTemplates {
  static const templates = <String, List<Map<String, String>>>{
    '📚 Lesson Plan': [
      {'title': 'Topic & Objectives', 'layout': 'title'},
      {'title': 'Learning Objectives', 'layout': 'bullets'},
      {'title': 'Key Concepts', 'layout': 'bullets'},
      {'title': 'Visual Explanation', 'layout': 'image'},
      {'title': 'Activity / Practice', 'layout': 'bullets'},
      {'title': 'Key Takeaways', 'layout': 'summary'},
    ],
    '💼 Business Pitch': [
      {'title': 'Company & Vision', 'layout': 'title'},
      {'title': 'The Problem', 'layout': 'bullets'},
      {'title': 'Our Solution', 'layout': 'image'},
      {'title': 'Market Opportunity', 'layout': 'stats'},
      {'title': 'Before vs After', 'layout': 'comparison'},
      {'title': 'Traction & Milestones', 'layout': 'timeline'},
      {'title': 'The Ask', 'layout': 'summary'},
    ],
    '🔬 Research Report': [
      {'title': 'Research Title', 'layout': 'title'},
      {'title': 'Background & Motivation', 'layout': 'bullets'},
      {'title': 'Methodology', 'layout': 'bullets'},
      {'title': 'Key Findings', 'layout': 'stats'},
      {'title': 'Visual Results', 'layout': 'image'},
      {'title': 'Discussion', 'layout': 'bullets'},
      {'title': 'Conclusion', 'layout': 'summary'},
    ],
    '📊 Project Update': [
      {'title': 'Project Status', 'layout': 'title'},
      {'title': 'Progress Overview', 'layout': 'stats'},
      {'title': 'Completed Milestones', 'layout': 'timeline'},
      {'title': 'Blockers & Risks', 'layout': 'comparison'},
      {'title': 'Next Steps', 'layout': 'summary'},
    ],
    '📖 Story / Narrative': [
      {'title': 'Once Upon a Time…', 'layout': 'title'},
      {'title': 'The Setting', 'layout': 'image'},
      {'title': 'The Challenge', 'layout': 'bullets'},
      {'title': 'The Key Insight', 'layout': 'quote'},
      {'title': 'The Resolution', 'layout': 'bullets'},
      {'title': 'Moral / Takeaway', 'layout': 'summary'},
    ],
  };
}

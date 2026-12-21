/// Deck generation: outline, direct, import, URL, templates.
///
/// Split from `slide_deck_controller.dart` - behavior is unchanged.
/// Contains: generateOutline(), generateFromOutline(), generateDirectly(), generate(), importPptxFile()
///   generateFromUrl(), generateFromTemplate()
part of '../slide_deck_controller.dart';

extension SlideDeckControllerGenerate on SlideDeckController {
  /// Extra layout vocabulary appended to the base prompts (kept here so
  /// the shared prompt builders stay untouched): the canvas already
  /// renders team/pricing/faq/showcase/diagram — these lines teach the
  /// model their exact schemas.
  static const newLayoutGuide = '''
Extra layouts — use them when they fit better than bullets:
- team: people/profile cards. "points": ["Name: Role — one-line bio", ...] (max 4).
- pricing: plan columns. "columnsHeading": ["Basic","Pro","Enterprise"], "columns": [["\$10/mo","Feature A","Feature B"], ...] - first item of each column is the price.
- faq: "steps": [{"label":"Question?","sub":"Answer"}] (max 4 Q&A pairs).
- showcase: hero product card. "imageQuery" REQUIRED (concrete product shot), "points" = 3-4 feature lines.
- diagram: layout "process" PLUS "diagram" = Mermaid flowchart source, e.g. "flowchart TD\\n A[Start] --> B[Draft] --> C{{Review}}".''';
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
        system:
            '${outlineSystemPrompt(count: slideCount.value, topic: t, amount: textAmount.value)}\n$newLayoutGuide',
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
            system:
                '${cardSystemPrompt(layout: layout, style: style.value, visualStyle: visualStyle.value, amount: textAmount.value, audience: audience.value)}\n$newLayoutGuide',
            imagePath: inputImage.value?.path,
          );
          final parsed = parseSlides(raw);
          card = parsed.isNotEmpty
              ? parsed.first
              : SlideDesignPass.fallbackSlideFromOutline(item, amount: textAmount.value);
        } catch (_) {
          card = SlideDesignPass.fallbackSlideFromOutline(item, amount: textAmount.value);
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
        system:
            '${outlineSystemPrompt(count: slideCount.value, topic: topic.value, amount: textAmount.value)}\n$newLayoutGuide',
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
        system:
            '${outlineSystemPrompt(count: slideCount.value, topic: topic.value, amount: textAmount.value)}\n$newLayoutGuide',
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

  /// CSV → chart slide (Gamma-style live data, local files): parses the
  /// first numeric column against the label column. When a CSV is already
  /// linked, re-reading it refreshes that slide's data in place.
  Future<void> importCsvChart() async {
    if (generating.value) return;
    if (csvChartPath.value != null &&
        _csvChartIndex >= 0 &&
        _csvChartIndex < slides.length &&
        slides[_csvChartIndex].layout == 'chart') {
      await refreshCsvChart();
      return;
    }
    final res = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['csv', 'tsv'],
    );
    final file = res?.files.single;
    if (file == null) return;
    String text;
    if (file.bytes != null && file.bytes!.isNotEmpty) {
      text = utf8.decode(file.bytes!, allowMalformed: true);
    } else if (file.path != null) {
      text = await File(file.path!).readAsString();
    } else {
      return;
    }
    final data = chartDataFromCsv(text);
    if (data == null) {
      lastError.value =
          'Could not read a chart from that CSV (needs a label column and a numeric column).';
      return;
    }
    csvChartPath.value = file.path ?? file.name;
    slides.add(Slide(
      title: file.name.replaceAll(RegExp(r'\.(csv|tsv)$', caseSensitive: false), ''),
      layout: 'chart',
      chartData: data,
      notes: 'Data: ${file.name} — refresh from the + sheet to re-read.',
    ));
    _csvChartIndex = slides.length - 1;
    slides.refresh();
  }

  /// Re-reads the linked CSV and updates its chart slide in place.
  Future<void> refreshCsvChart() async {
    final path = csvChartPath.value;
    if (path == null || _csvChartIndex < 0 || _csvChartIndex >= slides.length) {
      await importCsvChart();
      return;
    }
    try {
      final text = path.startsWith('http')
          ? await _fetchText(path)
          : await File(path).readAsString();
      final data = chartDataFromCsv(text);
      if (data == null) {
        lastError.value = 'That CSV no longer parses as a chart.';
        return;
      }
      slides[_csvChartIndex].chartData = data;
      slides.refresh();
      AppSnackbar.showTop('Chart refreshed', 'Data re-read from CSV.');
    } catch (e) {
      lastError.value = 'Could not re-read the CSV: $e';
    }
  }

  /// Image → editable slide: a photo/screenshot of a chart, table,
  /// flowchart or text block becomes a native slide (chartData /
  /// tableData / Mermaid diagram / bullets) via the vision model.
  Future<void> extractSlideFromImage() async {
    if (generating.value) return;
    final res = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp'],
    );
    final picked = res?.files.single;
    if (picked == null) return;
    final path = picked.path;
    if (path == null) {
      lastError.value = 'Could not read that image file.';
      return;
    }
    generating.value = true;
    genStage.value = 'Reading image…';
    lastError.value = null;
    try {
      final raw = await _ask(
        prompt: 'Analyze this image and turn it into ONE editable slide. '
            'If it shows a chart, extract the exact labels and values as chartData. '
            'If it shows a table, extract tableData rows. '
            'If it shows a flowchart/diagram, set layout "process" and "diagram" to equivalent Mermaid flowchart source. '
            'Otherwise summarize its text as bullets.',
        system:
            'You convert images into presentation slides. Output EXACTLY one fenced ```slides JSON block with a "slides" array containing ONE slide. '
            'Layouts: chart {chartData:{type:bar|donut|line,items:[{label,value}]}}, table {tableData:[[..]]}, process {diagram:"flowchart TD\\n A[x] --> B[y]"}, bullets {points:[...]}. '
            'Title = the image\'s heading or a short derived title. Numbers must be exact as shown.',
        imagePath: path,
      );
      final parsed = parseSlides(raw);
      if (parsed.isEmpty) {
        lastError.value = 'The model could not read a slide from that image.';
        return;
      }
      final slide = parsed.first;
      // Keep the source photo on visual layouts so nothing is lost.
      if (const {'split', 'fullimage', 'showcase'}.contains(slide.layout)) {
        try {
          slide.imageBytes = await File(path).readAsBytes();
          slide.imageSource = 'manual';
        } catch (_) {}
      }
      final insertAt =
          slides.isNotEmpty && slides.last.layout == 'summary'
              ? slides.length - 1
              : slides.length;
      slides.insert(insertAt, slide);
      SlideDesignPass.applyDeck(slides,
          keepVariant: true, amount: textAmount.value);
      slides.refresh();
      AppSnackbar.showTop('Slide created',
          'Extracted from ${picked.name} as a ${slide.layout} slide.');
    } catch (e) {
      lastError.value = '$e';
      _log('Image-to-slide failed', e);
    } finally {
      generating.value = false;
      genStage.value = '';
    }
  }

  /// Published Google Sheet → chart slide (no API key needed for sheets
  /// shared/published as link). Reuses the CSV link + refresh machinery.
  Future<void> importSheetChart(String url) async {
    if (generating.value || url.trim().isEmpty) return;
    final csvUrl = googleSheetCsvUrl(url.trim());
    if (csvUrl == null) {
      lastError.value =
          'Paste a Google Sheets link (the sheet must be shared or published).';
      return;
    }
    generating.value = true;
    genStage.value = 'Fetching sheet…';
    lastError.value = null;
    try {
      final text = await _fetchText(csvUrl);
      final data = chartDataFromCsv(text);
      if (data == null) {
        lastError.value =
            'That sheet has no label + numeric columns to chart.';
        return;
      }
      csvChartPath.value = csvUrl;
      slides.add(Slide(
        title: 'Google Sheet chart',
        layout: 'chart',
        chartData: data,
        notes: 'Live-linked to the Google Sheet — tap CSV chart in + to refresh.',
      ));
      _csvChartIndex = slides.length - 1;
      slides.refresh();
      AppSnackbar.showTop('Chart linked', 'Refresh anytime via the + sheet.');
    } catch (e) {
      lastError.value = 'Could not fetch that sheet: $e';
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

/// Normalizes a Google Sheets share URL to its public CSV export URL
/// (works for sheets shared by link or published; preserves gid).
/// Returns null when no spreadsheet id is found. Pure — unit-tested.
String? googleSheetCsvUrl(String input) {
  final m = RegExp(r'/spreadsheets/d/([a-zA-Z0-9-_]+)').firstMatch(input);
  if (m == null) return null;
  final gid = RegExp(r'[#&?]gid=(\d+)').firstMatch(input)?.group(1);
  final base =
      'https://docs.google.com/spreadsheets/d/${m.group(1)}/export?format=csv';
  return gid == null ? base : '$base&gid=$gid';
}

Future<String> _fetchText(String url) async {
  final res = await http
      .get(Uri.parse(url), headers: {'User-Agent': 'CubicLM/1.0'})
      .timeout(const Duration(seconds: 20));
  if (res.statusCode != 200) {
    throw Exception('HTTP ${res.statusCode}');
  }
  return res.body;
}

/// Parses CSV text into chartData: first column = labels, first numeric
/// column = values. Returns null when no numeric series exists. Pure —
/// unit-tested. Handles quoted cells and comma/semicolon/tab delimiters.
Map<String, dynamic>? chartDataFromCsv(String text) {
  final lines = text
      .split('\n')
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty)
      .toList();
  if (lines.length < 2) return null;
  final delim = lines.first.contains(';')
      ? ';'
      : lines.first.contains('\t')
          ? '\t'
          : ',';
  List<String> splitLine(String line) {
    final cells = <String>[];
    final buf = StringBuffer();
    var inQuotes = false;
    for (var i = 0; i < line.length; i++) {
      final ch = line[i];
      if (ch == '"') {
        if (inQuotes && i + 1 < line.length && line[i + 1] == '"') {
          buf.write('"');
          i++;
        } else {
          inQuotes = !inQuotes;
        }
      } else if (ch == delim && !inQuotes) {
        cells.add(buf.toString().trim());
        buf.clear();
      } else {
        buf.write(ch);
      }
    }
    cells.add(buf.toString().trim());
    return cells;
  }

  final rows = lines.map(splitLine).toList();
  final header = rows.first;
  // Value column: first column (after labels) with mostly-numeric cells.
  var valueCol = -1;
  for (var c = 1; c < header.length; c++) {
    var numeric = 0;
    for (var r = 1; r < rows.length; r++) {
      if (c < rows[r].length &&
          double.tryParse(rows[r][c].replaceAll(',', '')) != null) {
        numeric++;
      }
    }
    if (numeric >= (rows.length - 1) * 0.6) {
      valueCol = c;
      break;
    }
  }
  if (valueCol < 0) return null;
  final items = <Map<String, dynamic>>[];
  for (var r = 1; r < rows.length; r++) {
    final row = rows[r];
    if (valueCol >= row.length) continue;
    final v = double.tryParse(row[valueCol].replaceAll(',', ''));
    if (v == null) continue;
    items.add({
      'label': row.isNotEmpty ? row[0] : 'Item $r',
      'value': v == v.roundToDouble() ? v.toInt().toString() : v.toString(),
    });
  }
  if (items.isEmpty) return null;
  return {'type': 'bar', 'items': items};
}

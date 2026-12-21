/// Translator user actions: translate/stop/swap/clipboard/navigation,
/// voice input, listen, share, image OCR and document translation.
///
/// Split from `translator_controller.dart`.
/// Contains: swap(), setSource(), setTarget(), setTone(),
///   setAutoTranslate(), scheduleAutoTranslate(), clearAll(), paste(),
///   copyOutput(), shareOutput(), speakText(), speakOutput(),
///   useOutputAsInput(), loadHistoryItem(), toggleFavoriteCurrent(),
///   toggleListening(), pickImageAndOcr(), ocrImageFile(),
///   pickDocumentAndTranslate(), openModelHub(), stop(), translate(),
///   translateText()
part of '../translator_controller.dart';

String _trErrorMessage(Object e) =>
    e.toString().replaceFirst('Exception: ', '').trim();

extension TranslatorControllerActions on TranslatorController {
  // ── Language pair ──────────────────────────────────────────────────

  void swap() {
    // Auto-detect can't be a target: fall back to the detected language.
    final eff = effectiveSourceId;
    if (eff == 'auto') return;
    final oldTarget = targetId.value;
    sourceId.value = oldTarget;
    targetId.value = eff;
    recordRecentLang(oldTarget);
    recordRecentLang(eff);
    _savePair();
    output.value = '';
    error.value = '';
    detectedId.value = detectScriptLanguageId(inputText.value) ?? '';
    scheduleAutoTranslate();
  }

  /// Sets the source, resolving a collision with the current target by
  /// swapping (picking the target language as source flips the pair,
  /// like Google Translate) instead of allowing a same-language pair.
  void setSource(String id) {
    if (id == sourceId.value) return;
    if (id == targetId.value) {
      var replacement = effectiveSourceId;
      if (replacement == 'auto' || replacement == id) {
        replacement = id == 'en' ? 'bn' : 'en';
      }
      targetId.value = replacement;
    }
    sourceId.value = id;
    recordRecentLang(id);
    _savePair();
    output.value = '';
    error.value = '';
    detectedId.value = detectScriptLanguageId(inputText.value) ?? '';
    scheduleAutoTranslate();
  }

  /// Sets the target, resolving a collision with the effective source
  /// by swapping the pair (see [setSource]).
  void setTarget(String id) {
    if (id == targetId.value) return;
    final eff = effectiveSourceId;
    if (id == eff && eff != 'auto') {
      sourceId.value = targetId.value;
    }
    targetId.value = id;
    recordRecentLang(id);
    _savePair();
    output.value = '';
    error.value = '';
    scheduleAutoTranslate();
  }

  void setTone(String tone) {
    if (tone == toneId.value || !translatorTones.contains(tone)) return;
    toneId.value = tone;
    _saveTone();
    output.value = '';
    error.value = '';
    scheduleAutoTranslate();
  }

  void setAutoTranslate(bool on) {
    autoTranslate.value = on;
    _saveAuto();
    scheduleAutoTranslate();
  }

  /// Debounced auto-translate: waits for typing to pause, and while a
  /// generation is running keeps rescheduling instead of queueing a
  /// second one against the single local engine.
  void scheduleAutoTranslate() {
    _autoTimer?.cancel();
    if (suppressAuto || !autoTranslate.value) return;
    if (inputText.value.trim().isEmpty) return;
    _autoTimer = Timer(const Duration(milliseconds: 700), () {
      if (suppressAuto || !autoTranslate.value) return;
      if (translating.value) {
        scheduleAutoTranslate();
        return;
      }
      if (inputText.value.trim().isEmpty) return;
      unawaited(translate());
    });
  }

  // ── Input / output actions ─────────────────────────────────────────

  void clearAll() {
    _autoTimer?.cancel();
    inputCtrl.clear();
    output.value = '';
    error.value = '';
  }

  Future<void> paste() async {
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final text = (data?.text ?? '').trim();
      if (text.isEmpty) {
        Get.snackbar('Clipboard is empty', 'Copy some text first, then paste.',
            snackPosition: SnackPosition.BOTTOM);
        return;
      }
      final cur = inputCtrl.text;
      // Preserve paragraph structure instead of flattening with a space.
      final combined =
          cur.isEmpty ? text : (cur.endsWith('\n') ? '$cur$text' : '$cur\n$text');
      inputCtrl.text = combined.length > TranslatorController.maxInputChars
          ? combined.substring(0, TranslatorController.maxInputChars)
          : combined;
      inputCtrl.selection =
          TextSelection.collapsed(offset: inputCtrl.text.length);
    } catch (e) {
      Get.snackbar('Paste failed', _trErrorMessage(e),
          snackPosition: SnackPosition.BOTTOM);
    }
  }

  Future<void> copyOutput() async {
    final text = output.value.trim();
    if (text.isEmpty) return;
    try {
      await Clipboard.setData(ClipboardData(text: text));
      Get.snackbar('Copied', 'Translation copied to clipboard.',
          snackPosition: SnackPosition.BOTTOM);
    } catch (e) {
      Get.snackbar('Copy failed', _trErrorMessage(e),
          snackPosition: SnackPosition.BOTTOM);
    }
  }

  Future<void> shareOutput() async {
    final text = output.value.trim();
    if (text.isEmpty) return;
    try {
      await Share.share(text);
    } catch (e) {
      Get.snackbar('Share failed', _trErrorMessage(e),
          snackPosition: SnackPosition.BOTTOM);
    }
  }

  /// Speaks [text] with a voice for [langId] (not the app locale), as an
  /// explicit Listen tap — bypasses the chat read-aloud toggle.
  Future<void> speakText(String text, String langId) async {
    if (text.trim().isEmpty) return;
    TtsService? tts;
    try {
      tts = Get.find<TtsService>();
    } catch (_) {}
    if (tts == null) {
      Get.snackbar('Listen unavailable', 'Text-to-speech is not ready yet.',
          snackPosition: SnackPosition.BOTTOM);
      return;
    }
    await tts.speak(text, languageCode: langId, force: true);
  }

  Future<void> speakOutput() =>
      speakText(output.value.trim(), targetId.value);

  /// "Use translation as input" — swaps the pair and feeds the current
  /// output back in, ready to translate the other way.
  void useOutputAsInput() {
    final out = output.value.trim();
    if (out.isEmpty) return;
    final eff = effectiveSourceId;
    suppressAuto = true;
    inputCtrl.text = out;
    sourceId.value = targetId.value;
    targetId.value = eff == 'auto' ? 'en' : eff;
    recordRecentLang(sourceId.value);
    recordRecentLang(targetId.value);
    _savePair();
    output.value = '';
    error.value = '';
    suppressAuto = false;
    scheduleAutoTranslate();
  }

  void loadHistoryItem(TranslatorHistoryItem item) {
    suppressAuto = true;
    sourceId.value = item.sourceId == 'auto' ? 'auto' : item.sourceId;
    targetId.value = item.targetId;
    if (translatorTones.contains(item.tone)) toneId.value = item.tone;
    _savePair();
    inputCtrl.text = item.sourceText;
    output.value = item.translation;
    error.value = '';
    suppressAuto = false;
  }

  void toggleFavoriteCurrent() {
    final item = currentItem();
    if (item == null) return;
    final added = toggleFavorite(item);
    Get.snackbar(
      added ? 'Added to favorites' : 'Removed from favorites',
      added ? 'Find it under Favorites below.' : 'Translation un-starred.',
      snackPosition: SnackPosition.BOTTOM,
    );
  }

  bool get currentIsFavorite {
    final item = currentItem();
    return item != null && isFavoriteKey(item.key);
  }

  // ── Voice input (speech-to-text) ───────────────────────────────────

  Future<void> toggleListening() async {
    if (isListening.value) {
      await _stopListening();
      return;
    }
    try {
      if (!kIsWeb) {
        var mic = await Permission.microphone.status;
        if (!mic.isGranted) mic = await Permission.microphone.request();
        if (mic.isPermanentlyDenied) {
          Get.snackbar(
            'Microphone blocked',
            'Allow microphone access in system settings to use voice input.',
            snackPosition: SnackPosition.BOTTOM,
            duration: const Duration(seconds: 5),
          );
          return;
        }
        if (!mic.isGranted) return;
      }
      final available = await _speech.initialize(
        onError: (e) {
          isListening.value = false;
          Get.snackbar('Voice input failed', e.toString(),
              snackPosition: SnackPosition.BOTTOM);
        },
      );
      if (!available) {
        Get.snackbar('Voice input unavailable',
            'Speech recognition is not available on this device.',
            snackPosition: SnackPosition.BOTTOM);
        return;
      }
      _voiceBaseText = inputCtrl.text;
      final eff = effectiveSourceId;
      final localeId = translatorLocaleId(
          eff == 'auto' ? (Get.locale?.languageCode ?? 'en') : eff);
      await _speech.listen(
        onResult: (result) {
          final spoken = result.recognizedWords.trim();
          final base = _voiceBaseText;
          final sep = base.isEmpty || base.endsWith(' ') || base.endsWith('\n')
              ? ''
              : ' ';
          final next = spoken.isEmpty ? base : '$base$sep$spoken';
          inputCtrl.value = TextEditingValue(
            text: next,
            selection: TextSelection.collapsed(offset: next.length),
          );
          if (result.finalResult) isListening.value = false;
        },
        listenOptions: stt.SpeechListenOptions(
          listenFor: const Duration(seconds: 60),
          pauseFor: const Duration(seconds: 4),
          localeId: localeId,
        ),
      );
      isListening.value = true;
    } catch (e) {
      isListening.value = false;
      Get.snackbar('Voice input failed', _trErrorMessage(e),
          snackPosition: SnackPosition.BOTTOM);
    }
  }

  Future<void> _stopListening() async {
    try {
      await _speech.stop();
    } catch (_) {}
    isListening.value = false;
  }

  // ── Image OCR (camera / gallery → text → translate) ────────────────

  Future<void> pickImageAndOcr(ImageSource source) async {
    try {
      final file =
          await ImagePicker().pickImage(source: source, imageQuality: 90);
      if (file == null) return;
      await ocrImageFile(file.path);
    } catch (e) {
      Get.snackbar('Image scan failed', _trErrorMessage(e),
          snackPosition: SnackPosition.BOTTOM);
    }
  }

  Future<void> ocrImageFile(String path) async {
    final platform = defaultTargetPlatform;
    if (kIsWeb ||
        (platform != TargetPlatform.android &&
            platform != TargetPlatform.iOS)) {
      Get.snackbar('Image scan unavailable',
          'On-device text recognition works on Android and iOS.',
          snackPosition: SnackPosition.BOTTOM);
      return;
    }
    final eff = effectiveSourceId;
    final script = switch (eff) {
      'zh' => TextRecognitionScript.chinese,
      'hi' => TextRecognitionScript.devanagiri, // ML Kit API spelling
      'ja' => TextRecognitionScript.japanese,
      'ko' => TextRecognitionScript.korean,
      _ => TextRecognitionScript.latin,
    };
    final recognizer = TextRecognizer(script: script);
    try {
      final result =
          await recognizer.processImage(InputImage.fromFilePath(path));
      final text = result.blocks
          .map((b) => b.lines.map((l) => l.text.trim()).join('\n'))
          .where((s) => s.isNotEmpty)
          .join('\n')
          .trim();
      if (text.isEmpty) {
        Get.snackbar('No text found',
            'No readable text in this image. Try a clearer, straight-on photo.',
            snackPosition: SnackPosition.BOTTOM);
        return;
      }
      inputCtrl.text = text;
      Get.snackbar('Text scanned', '${text.length} characters recognized.',
          snackPosition: SnackPosition.BOTTOM);
      // The input listener already scheduled auto-translate when enabled.
    } catch (e) {
      Get.snackbar('Image scan failed', _trErrorMessage(e),
          snackPosition: SnackPosition.BOTTOM);
    } finally {
      recognizer.close();
    }
  }

  // ── Document translation (txt/md/pdf/docx/pptx/csv/json) ───────────

  Future<void> pickDocumentAndTranslate() async {
    if (translating.value) return;
    FilePickerResult? picked;
    try {
      picked = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['txt', 'md', 'pdf', 'docx', 'pptx', 'csv', 'json'],
        allowMultiple: false,
      );
    } catch (e) {
      Get.snackbar('Could not open file picker', _trErrorMessage(e),
          snackPosition: SnackPosition.BOTTOM);
      return;
    }
    if (picked == null || picked.files.isEmpty) return;
    final file = picked.files.single;
    final path = file.path;
    if (path == null) {
      Get.snackbar('Could not open file',
          'Open the file from device storage to translate it.',
          snackPosition: SnackPosition.BOTTOM);
      return;
    }
    final ext = (file.extension ?? path.split('.').last).toLowerCase();
    if (isSameLanguage) {
      Get.snackbar('Same language',
          'Source and target are both ${translatorLabelOf(targetId.value)}. Pick a different target first.',
          snackPosition: SnackPosition.BOTTOM);
      return;
    }
    final mySeq = ++_generationSeq;
    translating.value = true;
    error.value = '';
    output.value = '';
    try {
      final extracted =
          await DocumentExtractorService.extractText(path, ext);
      if (extracted.trim().isEmpty) {
        error.value = 'No readable text found in this file.';
        return;
      }
      if (mySeq != _generationSeq) return;
      final result = await translateText(
        text: extracted,
        sourceId: effectiveSourceId,
        targetId: targetId.value,
        tone: toneId.value,
        isCancelled: () => mySeq != _generationSeq,
        onPartial: (p) {
          if (mySeq == _generationSeq && p.isNotEmpty) output.value = p;
        },
      );
      if (mySeq != _generationSeq) return;
      output.value = result;
      suppressAuto = true;
      inputCtrl.text = extracted.length > TranslatorController.maxInputChars
          ? extracted.substring(0, TranslatorController.maxInputChars)
          : extracted;
      suppressAuto = false;
      recordHistory(TranslatorHistoryItem(
        sourceId: effectiveSourceId,
        targetId: targetId.value,
        sourceText: extracted.length > TranslatorController.maxInputChars
            ? extracted.substring(0, TranslatorController.maxInputChars)
            : extracted,
        translation: result,
        tone: toneId.value,
        createdAtMs: DateTime.now().millisecondsSinceEpoch,
      ));
      Get.snackbar('Document translated',
          '${extracted.length} characters → ${translatorLabelOf(targetId.value)}',
          snackPosition: SnackPosition.BOTTOM);
    } catch (e) {
      if (mySeq == _generationSeq &&
          !(e is StateError && e.message == '__cancelled__')) {
        error.value = _trErrorMessage(e);
      }
    } finally {
      if (mySeq == _generationSeq) translating.value = false;
    }
  }

  // ── Navigation ─────────────────────────────────────────────────────

  void openModelHub() {
    try {
      Get.find<ModelController>().modelScope.value = 'local';
    } catch (_) {}
    try {
      // Translator opens as a pushed route on top of home — pop back
      // to home first, otherwise the tab switch happens invisibly
      // underneath and the user never reaches the marketplace.
      Get.until((route) => route.isFirst);
    } catch (_) {}
    try {
      Get.find<HomeController>().changeTab(1);
    } catch (_) {}
  }

  Future<void> stop() async {
    _generationSeq++;
    _autoTimer?.cancel();
    translating.value = false;
    if (isListening.value) await _stopListening();
    if (!isCloudMode) {
      try {
        await _inference.stopGeneration();
      } catch (_) {}
    }
    // Cloud requests have no cancel API: the bumped sequence makes the
    // in-flight loop drop its result instead of showing it.
  }

  // ── Core translation ───────────────────────────────────────────────

  /// Translates [text] from [sourceId] ('auto' allowed) to [targetId]
  /// in whichever mode is active (local model or cloud, same global
  /// switch the chat box uses). Long text is chunked; [onPartial]
  /// receives the cleaned joined output as chunks complete.
  /// Throws on missing model / transport failure; throws
  /// StateError('__cancelled__') when [isCancelled] flips.
  Future<String> translateText({
    required String text,
    required String sourceId,
    required String targetId,
    String tone = 'natural',
    void Function(String partial)? onPartial,
    bool Function()? isCancelled,
  }) async {
    bool cancelled() => isCancelled?.call() ?? false;
    if (sourceId != 'auto' && sourceId == targetId) {
      throw Exception(
          'Source and target language are the same (${translatorLabelOf(targetId)}).');
    }
    final cloud = isCloudMode;
    if (cloud && !cloudReady) {
      throw Exception(
          'Cloud model is not configured. Tap the model name above to pick a cloud provider and model.');
    }
    if (!cloud && !modelReady) {
      throw Exception(
          'No local model loaded. Tap the model name above to load one or switch to a cloud model.');
    }
    final sourceLabel = sourceId == 'auto'
        ? 'the detected source language (detect it yourself from the text)'
        : translatorLabelOf(sourceId);
    final targetLabel = translatorLabelOf(targetId);
    final chunks = chunkTextForTranslation(text);
    if (chunks.isEmpty) return '';
    final translated = <String>[];
    const systemPrompt =
        'You are a professional translator. Reply with the translation only.';
    for (var i = 0; i < chunks.length; i++) {
      if (cancelled()) throw StateError('__cancelled__');
      final chunk = chunks[i];
      final prompt = buildTranslationPrompt(
        sourceLabel: sourceLabel,
        targetLabel: targetLabel,
        text: chunk.text,
        sourceId: sourceId,
        targetId: targetId,
        tone: tone,
      );
      final maxTokens = estimateTranslationMaxTokens(chunk.text);
      final buf = StringBuffer();
      void onToken(String t) {
        if (cancelled()) return;
        buf.write(t);
        onPartial?.call(_joinTranslated(translated, chunks, i,
            cleanStreamingTranslationOutput(buf.toString(), chunk.text)));
      }

      final String raw;
      if (cloud) {
        raw = await _cloud!.sendMessage(
          messages: [
            {'role': 'system', 'content': systemPrompt},
            {'role': 'user', 'content': prompt},
          ],
          temperature: 0.1,
          maxTokens: maxTokens,
          onToken: onToken,
          includeTools: false,
        );
      } else {
        raw = await _inference.generate(
          prompt: prompt,
          systemPrompt: systemPrompt,
          source: 'translator',
          temperatureOverride: 0.1,
          maxTokensOverride: maxTokens,
          onToken: onToken,
        );
        if (raw.startsWith('ERROR')) {
          throw Exception(raw.replaceFirst('ERROR: ', '').trim());
        }
      }
      if (cancelled()) throw StateError('__cancelled__');
      final cleaned =
          cleanTranslationOutput(raw.isEmpty ? buf.toString() : raw, chunk.text);
      translated.add(cleaned);
      onPartial?.call(_joinTranslated(translated, chunks, i, null));
    }
    final result = _joinTranslated(translated, chunks, chunks.length - 1, null);
    if (result.trim().isEmpty && text.trim().isNotEmpty) {
      throw Exception('The model returned an empty translation. '
          'Try a stronger (all-language) model, or tap Switch model above.');
    }
    return result;
  }

  /// Joins completed [done] chunk translations with the in-progress
  /// streaming text ([pending]) using each chunk's original separator.
  String _joinTranslated(List<String> done, List<TranslationChunk> chunks,
      int currentIndex, String? pending) {
    final b = StringBuffer();
    for (var i = 0; i < done.length; i++) {
      b.write(done[i]);
      if (i < chunks.length - 1) b.write(chunks[i].separatorAfter);
    }
    if (pending != null && pending.isNotEmpty) {
      if (done.isNotEmpty) {
        b.write(chunks[done.length - 1].separatorAfter);
      }
      b.write(pending);
    }
    return b.toString().trim();
  }

  /// Translate the current input with the active model (streaming).
  Future<void> translate() async {
    final text = inputText.value.trim();
    if (text.isEmpty || translating.value) return;
    error.value = '';
    if (isSameLanguage) {
      error.value =
          'Source and target are both ${translatorLabelOf(targetId.value)}. Swap the languages or pick a different target.';
      return;
    }
    if (!activeModelReady) {
      error.value = isCloudMode
          ? 'Cloud model is not configured. Tap the model name above to pick a provider (API key + model).'
          : 'No local model loaded. Tap the model name above to load one or switch to a cloud model.';
      return;
    }

    final mySeq = ++_generationSeq;
    translating.value = true;
    output.value = '';
    try {
      final result = await translateText(
        text: text,
        sourceId: effectiveSourceId,
        targetId: targetId.value,
        tone: toneId.value,
        isCancelled: () => mySeq != _generationSeq,
        onPartial: (p) {
          if (mySeq == _generationSeq && p.isNotEmpty) output.value = p;
        },
      );
      if (mySeq != _generationSeq) return;
      output.value = result;
      recordHistory(TranslatorHistoryItem(
        sourceId: effectiveSourceId,
        targetId: targetId.value,
        sourceText: text,
        translation: result,
        tone: toneId.value,
        createdAtMs: DateTime.now().millisecondsSinceEpoch,
      ));
    } catch (e) {
      if (mySeq != _generationSeq) return;
      if (e is StateError && e.message == '__cancelled__') return;
      error.value = 'Translation failed: ${_trErrorMessage(e)}';
      if (output.value.trim().isEmpty) output.value = '';
    } finally {
      if (mySeq == _generationSeq) translating.value = false;
    }
  }
}

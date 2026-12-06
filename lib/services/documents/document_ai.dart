import 'package:get/get.dart';

import '../../controllers/settings_controller.dart';
import '../../services/cloud_service.dart';
import '../../services/inference_service.dart';

/// Summaries use the same model the chat uses — cloud when the app is in
/// cloud mode, otherwise the resident on-device model.
class DocumentAi {
  DocumentAi._();

  /// Removes common direct identifiers before any cloud request.
  static String _prepare(String text, bool redactPii) {
    var clean = text.trim();
    if (!redactPii) return clean;
    clean = clean.replaceAllMapped(
        RegExp(r'\b[\w.+-]+@[\w-]+\.[\w.-]+\b'), (_) => '[EMAIL]');
    clean = clean.replaceAllMapped(
        RegExp(r'\b(?:\+?\d[\d\s().-]{7,}\d)\b'), (_) => '[PHONE]');
    clean = clean.replaceAllMapped(
        RegExp(r'\b(?:\d[ -]?){13,19}\b'), (_) => '[NUMBER]');
    return clean;
  }

  static Future<String> summarize(
    String text, {
    String focus = 'Give a clear, structured summary',
    bool localOnly = false,
    bool redactPii = false,
    void Function(String stage)? onProgress,
  }) async {
    final clean = _prepare(text, redactPii);
    if (clean.isEmpty) {
      throw const FormatException('There is no text to summarize.');
    }
    final settings = Get.find<SettingsController>();
    final cloud = !localOnly && settings.inferenceMode.value == 'cloud';
    final inference = Get.find<InferenceService>();
    if (!cloud && !inference.isModelLoaded.value) {
      throw const FormatException(
          'No model is loaded. Load a local model in Settings, or switch to cloud mode.');
    }

    const chunkSize = 6000;
    Future<String> ask(String prompt, {int maxTokens = 500}) async {
      onProgress?.call(cloud ? 'Asking cloud model…' : 'Asking local model…');
      if (cloud) {
        final r = await Get.find<CloudService>().sendMessage(
          messages: [
            {'role': 'user', 'content': prompt}
          ],
          maxTokens: maxTokens,
          includeTools: false,
        );
        final out = r.trim();
        if (out.isEmpty) {
          throw const FormatException('The model returned nothing.');
        }
        return out;
      }
      final r = await inference.generate(
        prompt: prompt,
        source: 'documents',
        systemPrompt:
            'You summarize documents accurately. Never invent facts. Use markdown headings and short bullet points.',
      );
      final out = r.trim();
      if (out.isEmpty || out.startsWith('ERROR:')) {
        throw const FormatException(
            'The local model could not summarize this text.');
      }
      return out;
    }

    if (clean.length <= chunkSize) {
      return ask(
          '$focus. Write in the language of the document.\n\n---\n$clean');
    }
    final parts = <String>[];
    for (var i = 0; i < clean.length; i += chunkSize) {
      final end = (i + chunkSize < clean.length) ? i + chunkSize : clean.length;
      onProgress?.call('Summarizing section ${parts.length + 1}…');
      parts.add(await ask(
        'Summarize this section faithfully in a few bullet points:\n\n${clean.substring(i, end)}',
        maxTokens: 350,
      ));
    }
    if (parts.length == 1) return parts.first;
    return ask(
      'These are summaries of the sections of one document. $focus.\n'
      'Merge them into one coherent markdown summary without repetition.\n\n'
      '${parts.asMap().entries.map((e) => '### Section ${e.key + 1}\n${e.value}').join('\n\n')}',
      maxTokens: 800,
    );
  }

  /// Picks the ~4 most question-relevant chunks of a long document
  /// (word-overlap scoring, stable order) so Q&A works beyond one prompt
  /// window. Short documents pass through untouched.
  static String _relevantContext(String clean, String question) {
    const limit = 12000;
    if (clean.length <= limit) return clean;
    const chunk = 1800;
    const overlap = 200;
    final sections = <String>[];
    for (var i = 0; i < clean.length; i += chunk - overlap) {
      final end = i + chunk < clean.length ? i + chunk : clean.length;
      sections.add(clean.substring(i, end));
      if (end >= clean.length) break;
    }
    const stop = {
      'the', 'and', 'for', 'with', 'what', 'does', 'this', 'that', 'from',
      'are', 'was', 'were', 'has', 'have', 'had', 'will', 'would', 'about',
      'into', 'your', 'you', 'question', 'document',
    };
    final words = RegExp(r'[a-z0-9]+')
        .allMatches(question.toLowerCase())
        .map((m) => m.group(0)!)
        .where((w) => w.length > 2 && !stop.contains(w))
        .toSet();
    int score(String s) {
      final lower = s.toLowerCase();
      var n = 0;
      for (final w in words) {
        if (lower.contains(w)) n++;
      }
      return n;
    }

    final ranked = sections.asMap().entries.toList()
      ..sort((a, b) {
        final byScore = score(b.value).compareTo(score(a.value));
        return byScore != 0 ? byScore : a.key.compareTo(b.key);
      });
    final picked = <int>{0, ...ranked.take(4).map((e) => e.key)}.toList()
      ..sort();
    return picked
        .map((i) => '--- Section ${i + 1} ---\n${sections[i]}')
        .join('\n\n');
  }

  /// Answers a question based on document content with page/section citations.
  static Future<String> chatWithDoc(
    String text, {
    required String question,
    bool localOnly = false,
    bool redactPii = false,
    void Function(String stage)? onProgress,
  }) async {
    final clean = _prepare(text, redactPii);
    if (clean.isEmpty) {
      throw const FormatException('There is no document text to query.');
    }
    final settings = Get.find<SettingsController>();
    final cloud = !localOnly && settings.inferenceMode.value == 'cloud';
    final inference = Get.find<InferenceService>();
    if (!cloud && !inference.isModelLoaded.value) {
      throw const FormatException(
          'No model is loaded. Load a local model in Settings, or switch to cloud mode.');
    }

    onProgress?.call(cloud ? 'Querying cloud model…' : 'Querying local model…');
    // Long documents don't fit one prompt: retrieve the sections whose
    // vocabulary overlaps the question (plus the opening) instead of
    // truncating the tail away.
    final context = _relevantContext(clean, question);
    final prompt = 'Document Context:\n$context\n\nQuestion: $question\n\nAnswer accurately using the document context above. Include section or page references if applicable.';

    if (cloud) {
      return await Get.find<CloudService>().sendMessage(
        messages: [
          {'role': 'user', 'content': prompt}
        ],
        maxTokens: 800,
        includeTools: false,
      );
    }
    return await inference.generate(
      prompt: prompt,
      source: 'documents',
      systemPrompt: 'You are an expert document assistant. Answer questions truthfully and precisely based on the provided document text.',
    );
  }

  /// Translates document text into a target language.
  static Future<String> translateDoc(
    String text, {
    required String targetLanguage,
    bool localOnly = false,
    bool redactPii = false,
    void Function(String stage)? onProgress,
  }) async {
    final clean = _prepare(text, redactPii);
    if (clean.isEmpty) {
      throw const FormatException('There is no document text to translate.');
    }
    final settings = Get.find<SettingsController>();
    final cloud = !localOnly && settings.inferenceMode.value == 'cloud';
    final inference = Get.find<InferenceService>();
    if (!cloud && !inference.isModelLoaded.value) {
      throw const FormatException(
          'No model is loaded. Load a local model in Settings, or switch to cloud mode.');
    }

    onProgress?.call('Translating document to $targetLanguage…');
    const chunkSize = 5000;
    if (clean.length <= chunkSize) {
      final prompt = 'Translate the following document into $targetLanguage. Preserve markdown formatting, headings, and structure:\n\n$clean';
      if (cloud) {
        return await Get.find<CloudService>().sendMessage(
          messages: [
            {'role': 'user', 'content': prompt}
          ],
          maxTokens: 1000,
          includeTools: false,
        );
      }
      return await inference.generate(
        prompt: prompt,
        source: 'documents',
        systemPrompt: 'You are a professional document translator. Translate faithfully into $targetLanguage while preserving layout.',
      );
    }

    final translatedParts = <String>[];
    for (var i = 0; i < clean.length; i += chunkSize) {
      final end = (i + chunkSize < clean.length) ? i + chunkSize : clean.length;
      onProgress?.call('Translating part ${translatedParts.length + 1}…');
      final part = clean.substring(i, end);
      final prompt = 'Translate this section into $targetLanguage, preserving markdown format:\n\n$part';
      final res = cloud
          ? await Get.find<CloudService>().sendMessage(
              messages: [{'role': 'user', 'content': prompt}],
              maxTokens: 800,
              includeTools: false,
            )
          : await inference.generate(
              prompt: prompt,
              source: 'documents',
              systemPrompt: 'Translate accurately into $targetLanguage.',
            );
      translatedParts.add(res.trim());
    }
    return translatedParts.join('\n\n');
  }

  /// Extracts structured key entities (Invoices, Receipts, Contracts) into JSON/CSV.
  static Future<String> extractEntities(
    String text, {
    bool localOnly = false,
    bool redactPii = false,
    void Function(String stage)? onProgress,
  }) async {
    final clean = _prepare(text, redactPii);
    if (clean.isEmpty) {
      throw const FormatException('There is no document text to extract entities from.');
    }
    final settings = Get.find<SettingsController>();
    final cloud = !localOnly && settings.inferenceMode.value == 'cloud';
    final inference = Get.find<InferenceService>();
    if (!cloud && !inference.isModelLoaded.value) {
      throw const FormatException('No model is loaded.');
    }
    onProgress?.call('Extracting structured entities…');
    final prompt = 'Extract structured key entities (e.g., Invoice Number, Total Amount, Due Date, Vendor, Parties) from the following document text into a clean JSON format:\n\n$clean';
    if (cloud) {
      return await Get.find<CloudService>().sendMessage(
        messages: [{'role': 'user', 'content': prompt}],
        maxTokens: 800,
        includeTools: false,
      );
    }
    return await inference.generate(
      prompt: prompt,
      source: 'documents',
      systemPrompt: 'You extract structured entity data from documents into valid JSON.',
    );
  }
}

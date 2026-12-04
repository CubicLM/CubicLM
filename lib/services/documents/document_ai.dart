import 'package:get/get.dart';

import '../../controllers/settings_controller.dart';
import '../../services/cloud_service.dart';
import '../../services/inference_service.dart';

/// Summaries use the same model the chat uses — cloud when the app is in
/// cloud mode, otherwise the resident on-device model.
class DocumentAi {
  DocumentAi._();

  static Future<String> summarize(
    String text, {
    String focus = 'Give a clear, structured summary',
    void Function(String stage)? onProgress,
  }) async {
    final clean = text.trim();
    if (clean.isEmpty) {
      throw const FormatException('There is no text to summarize.');
    }
    final settings = Get.find<SettingsController>();
    final cloud = settings.inferenceMode.value == 'cloud';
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
}

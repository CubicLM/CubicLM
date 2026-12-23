part of '../text_detector_service.dart';

  Future<String?> _askModel({
    required String system,
    required String prompt,
    required double temperature,
    required int maxTokens,
  }) async {
    final settings = Get.find<SettingsController>();
    final cloud = settings.inferenceMode.value == 'cloud';
    if (cloud) {
      final cs = Get.find<CloudService>();
      if (!cs.isConfigured) {
        throw Exception('Cloud mode is on but no provider is configured.');
      }
      return cs.sendMessage(
        messages: [
          {'role': 'system', 'content': system},
          {'role': 'user', 'content': prompt},
        ],
        maxTokens: maxTokens,
        temperature: temperature,
        includeTools: false,
      );
    }
    final inf = Get.find<InferenceService>();
    if (!inf.isModelLoaded.value) {
      throw Exception('No local model is loaded. Load one in Models or switch to cloud mode.');
    }
    final out = await inf.generate(
      prompt: prompt,
      systemPrompt: system,
      source: 'text_detector',
      temperatureOverride: temperature,
      maxTokensOverride: maxTokens,
    );
    if (out.trim().isEmpty || out.trim().startsWith('ERROR:')) {
      throw Exception(out.trim().isEmpty ? 'The model returned nothing.' : out.trim());
    }
    return out;
  }


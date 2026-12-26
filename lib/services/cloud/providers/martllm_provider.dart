import 'package:flutter/material.dart';

import 'openai_compatible_provider.dart';

/// MartLLM: OpenAI-compatible API for text, image, video, music and speech
/// models.
///
/// One key at https://api.martllm.com/v1 (keys from
/// martllm.com/dashboard/keys). `maker/model` IDs like
/// 'deepseek/deepseek-v4-flash'; the model list is public.
class MartLlmProvider extends OpenAICompatibleProvider {
  @override
  String get id => 'martllm';

  @override
  String get name => 'MartLLM';

  @override
  String get description => 'Text, image and video models · one key';

  @override
  IconData get icon => Icons.hub_outlined;

  @override
  String get endpoint => 'https://api.martllm.com/v1/chat/completions';

  @override
  String? get modelListEndpoint => 'https://api.martllm.com/v1/models';

  @override
  List<String> getModelListCandidates(String apiKey) => [
        'https://api.martllm.com/v1/models',
      ];
}

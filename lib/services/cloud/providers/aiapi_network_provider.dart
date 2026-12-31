import 'package:flutter/material.dart';

import 'openai_compatible_provider.dart';

/// AI API (aiapi.network): OpenAI-compatible API for models from several labs.
///
/// One key at https://api.aiapi.network/v1 (keys from aiapi.network/keys).
/// Bare model IDs like 'deepseek-v4.1-flash'; the model list needs the key.
class AiapiNetworkProvider extends OpenAICompatibleProvider {
  @override
  String get id => 'aiapi-network';

  @override
  String get name => 'AI API (aiapi.network)';

  @override
  String get description => 'Models from several labs · one key';

  @override
  IconData get icon => Icons.hub_outlined;

  @override
  String get endpoint => 'https://api.aiapi.network/v1/chat/completions';

  @override
  String? get modelListEndpoint => 'https://api.aiapi.network/v1/models';

  @override
  List<String> getModelListCandidates(String apiKey) => [
        'https://api.aiapi.network/v1/models',
      ];
}

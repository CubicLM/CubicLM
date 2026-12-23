import 'package:flutter/material.dart';

import 'openai_compatible_provider.dart';

/// Hopscotch: OpenAI-compatible LLM router.
///
/// One key at https://api.hopscotchlabs.ai/v1 (keys from
/// platform.hopscotchlabs.ai/keys). Pinned provider/model IDs like 'z-ai/glm-5.3';
/// a bare ID is rejected.
class HopscotchProvider extends OpenAICompatibleProvider {
  @override
  String get id => 'hopscotch';

  @override
  String get name => 'Hopscotch';

  @override
  String get description => 'LLM router · 500+ models';

  @override
  IconData get icon => Icons.hub_outlined;

  @override
  String get endpoint => 'https://api.hopscotchlabs.ai/v1/chat/completions';

  @override
  String? get modelListEndpoint => 'https://api.hopscotchlabs.ai/v1/models';

  @override
  List<String> getModelListCandidates(String apiKey) => [
        'https://api.hopscotchlabs.ai/v1/models',
      ];
}

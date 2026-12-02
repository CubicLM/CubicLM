import 'package:flutter/material.dart';

import 'openai_compatible_provider.dart';

/// Opper: European AI gateway (OpenAI-compatible).
///
/// One key at https://api.opper.ai/v3/compat (keys from
/// platform.opper.ai). Bare pool IDs like 'claude-sonnet-4-6',
/// 'gpt-5.5'; Opper picks the route per request.
class OpperProvider extends OpenAICompatibleProvider {
  @override
  String get id => 'opper';

  @override
  String get name => 'Opper';

  @override
  String get description => 'European AI gateway · 700+ models';

  @override
  IconData get icon => Icons.public_outlined;

  @override
  String get endpoint => 'https://api.opper.ai/v3/compat/chat/completions';

  @override
  String? get modelListEndpoint => 'https://api.opper.ai/v3/compat/models';

  @override
  List<String> getModelListCandidates(String apiKey) => [
        'https://api.opper.ai/v3/compat/models',
      ];
}

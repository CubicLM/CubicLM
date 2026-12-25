import 'package:flutter/material.dart';

import 'openai_compatible_provider.dart';

/// TrustedRouter: OpenAI-compatible LLM router.
///
/// One key at https://api.trustedrouter.com/v1 (keys from
/// trustedrouter.com/console/api-keys). `vendor/model` IDs like
/// 'deepseek/deepseek-v4-flash'; the model list is public.
class TrustedRouterProvider extends OpenAICompatibleProvider {
  @override
  String get id => 'trustedrouter';

  @override
  String get name => 'TrustedRouter';

  @override
  String get description => 'Encrypted LLM router · one key';

  @override
  IconData get icon => Icons.hub_outlined;

  @override
  String get endpoint => 'https://api.trustedrouter.com/v1/chat/completions';

  @override
  String? get modelListEndpoint => 'https://api.trustedrouter.com/v1/models';

  @override
  Map<String, String> buildAuthHeaders(String apiKey) {
    return {
      'Authorization': 'Bearer $apiKey',
      'HTTP-Referer': 'https://cubiclm.app',
      'X-Title': 'CubicLM',
    };
  }

  @override
  List<String> getModelListCandidates(String apiKey) => [
        'https://api.trustedrouter.com/v1/models',
      ];
}

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../agent/agent_types.dart';

/// Clamp sampling temperature to the 0.0–1.0 range every cloud API accepts.
///
/// The in-app temperature slider goes to 2.0 (valid for local llama
/// sampling), but cloud gateways such as TokenRouter reject anything above
/// 1.0 with HTTP 400 ("Temperature must be between 0 and 1"). Clamp at the
/// provider boundary so a high local setting can never fail a cloud call.
double? clampCloudTemperature(double? temperature) =>
    temperature?.clamp(0.0, 1.0).toDouble();

/// Abstract base class for all cloud AI providers.
///
/// Each provider implements this interface to handle:
/// - Provider metadata (name, icon, description)
/// - API communication (send messages)
/// - Model list fetching
/// - Endpoint configuration
abstract class CloudProvider {
  /// Unique identifier for this provider (e.g., 'openai', 'anthropic').
  String get id;

  /// Display name (e.g., 'OpenAI', 'Anthropic').
  String get name;

  /// Short description for the UI.
  String get description;

  /// Material icon for the provider.
  IconData get icon;

  /// Whether this provider requires an API key for model list fetching.
  bool get requiresKeyForList => true;

  /// Whether this provider supports fetching model lists from API.
  bool get supportsFetch => true;

  /// The base endpoint URL for API calls.
  String get endpoint;

  /// The model list endpoint URL (may be null if not supported).
  String? get modelListEndpoint => null;

  /// Whether this provider supports streaming responses.
  bool get supportsStreaming => false;

  /// The protocol type used by this provider.
  ProviderProtocol get protocol => ProviderProtocol.openAICompatible;

  /// Send a chat completion request.
  ///
  /// [messages] - List of message maps with 'role' and 'content' keys.
  /// [apiKey] - The API key for authentication.
  /// [model] - The model ID to use.
  /// [imageBase64] - Optional base64-encoded image for multimodal requests.
  /// [temperature] - Sampling temperature (0.0-1.0).
  /// [maxTokens] - Maximum tokens in the response.
  ///
  /// Returns the assistant's response text.
  Future<String> sendMessage({
    required List<Map<String, String>> messages,
    required String apiKey,
    required String model,
    String? imageBase64,
    double? temperature,
    int? maxTokens,
    bool includeTools = true,
  });

  /// Whether this provider supports native function/tool calling.
  bool get supportsToolCalling => false;

  /// One tool-calling turn for the agent loop.
  ///
  /// [messages] use the OpenAI chat-completions shape. [tools] are
  /// OpenAI-format function schemas. Implementations must NOT execute
  /// tools — return the requested calls and let the agent loop dispatch
  /// them (approval, tracing, checkpoints live there).
  ///
  /// Default: plain text turn for providers without native tool support.
  Future<AgentLlmResponse> sendAgentMessage({
    required List<Map<String, dynamic>> messages,
    required String apiKey,
    required String model,
    List<Map<String, dynamic>>? tools,
    String? imageBase64,
    double? temperature,
    int? maxTokens,
  }) async {
    final text = await sendMessage(
      messages: [
        for (final m in messages)
          {
            'role': m['role']?.toString() ?? 'user',
            'content': m['content']?.toString() ?? '',
          }
      ],
      apiKey: apiKey,
      model: model,
      imageBase64: imageBase64,
      temperature: temperature,
      maxTokens: maxTokens,
    );
    return AgentLlmResponse(text: text);
  }

  /// Send a streaming chat completion request.
  ///
  /// Default fallback: run non-streaming [sendMessage] and yield the full
  /// text once — callers that request streaming never crash with
  /// [UnimplementedError] when a provider has no native SSE path.
  Stream<String> streamMessage({
    required List<Map<String, String>> messages,
    required String apiKey,
    required String model,
    String? imageBase64,
    double? temperature,
    int? maxTokens,
    bool includeTools = true,
  }) async* {
    if (!supportsStreaming) {
      final out = await sendMessage(
        messages: messages,
        apiKey: apiKey,
        model: model,
        imageBase64: imageBase64,
        temperature: temperature,
        maxTokens: maxTokens,
        includeTools: includeTools,
      );
      if (out.isNotEmpty) yield out;
      return;
    }
    throw UnimplementedError(
        'Streaming not implemented for ${runtimeType.toString()}');
  }

  /// Fetch the list of available models from the provider's API.
  ///
  /// Returns a list of model ID strings.
  /// Throws an exception if the fetch fails.
  Future<List<String>> fetchModels({
    required String apiKey,
  }) async {
    if (modelListEndpoint == null) {
      throw UnsupportedError(
          'Model list not supported for ${runtimeType.toString()}');
    }

    final response = await http
        .get(
          Uri.parse(modelListEndpoint!),
          headers: {'Authorization': 'Bearer $apiKey'},
        )
        .timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      throw Exception('Failed to fetch models: ${response.statusCode}');
    }

    return parseModelIds(response.body);
  }

  /// Parse model IDs from API response body.
  ///
  /// Default implementation handles OpenAI-compatible format (data[].id)
  /// plus common alternates. Override for provider-specific formats.
  List<String> parseModelIds(String body) {
    try {
      final data = jsonDecode(body);

      List<String> fromList(List raw) {
        return raw
            .map((m) {
              if (m is! Map) return null;
              return m['id']?.toString() ??
                  m['name']?.toString() ??
                  m['model']?.toString();
            })
            .whereType<String>()
            .where((s) => s.isNotEmpty)
            .toSet()
            .toList();
      }

      if (data is Map<String, dynamic>) {
        for (final key in ['data', 'models', 'results', 'items', 'model_list']) {
          final raw = data[key];
          if (raw is List && raw.isNotEmpty) {
            final ids = fromList(raw);
            if (ids.isNotEmpty) return ids;
          }
        }
        return const [];
      }

      if (data is List) {
        return fromList(data);
      }

      return const [];
    } catch (_) {
      return const [];
    }
  }

  /// Parse model tags from API response body.
  ///
  /// Returns a map of model ID to list of tags (e.g., 'FREE', '128K').
  Map<String, List<String>> parseModelTags(String body) {
    return const {};
  }

  /// Get candidate URLs for model list fetching.
  ///
  /// Providers can override this to try multiple endpoints.
  List<String> getModelListCandidates(String apiKey) {
    if (modelListEndpoint != null) {
      return [modelListEndpoint!];
    }
    return [];
  }

  /// Build the authorization headers for API requests.
  Map<String, String> buildAuthHeaders(String apiKey) {
    return {'Authorization': 'Bearer $apiKey'};
  }

  /// Whether this provider can drive MCP tools (native function calling).
  bool get supportsMcpTools => protocol == ProviderProtocol.openAICompatible;

  /// Build the request body for chat completions.
  ///
  /// Default implementation builds OpenAI-compatible format.
  /// Override for providers with different request formats.
  Map<String, dynamic> buildRequestBody({
    required List<Map<String, String>> messages,
    required String model,
    String? imageBase64,
    double? temperature,
    int? maxTokens,
    bool stream = false,
    List<Map<String, dynamic>>? mcpTools,
  }) {
    final apiMessages = <Map<String, dynamic>>[];

    for (final msg in messages) {
      if (msg['role'] == 'user' &&
          imageBase64 != null &&
          msg == messages.last) {
        apiMessages.add({
          'role': 'user',
          'content': [
            {'type': 'text', 'text': msg['content']},
            {
              'type': 'image_url',
              'image_url': {'url': 'data:image/jpeg;base64,$imageBase64'}
            },
          ],
        });
      } else {
        apiMessages.add({'role': msg['role'], 'content': msg['content']});
      }
    }

    final body = <String, dynamic>{
      'model': model,
      'messages': apiMessages,
    };

    final cloudTemp = clampCloudTemperature(temperature);
    if (cloudTemp != null) body['temperature'] = cloudTemp;
    if (maxTokens != null) body['max_tokens'] = maxTokens;
    if (stream) body['stream'] = true;
    if (mcpTools != null && mcpTools.isNotEmpty) {
      body['tools'] = mcpTools;
      body['tool_choice'] = 'auto';
    }

    return body;
  }
}

/// Protocol types supported by cloud providers.
enum ProviderProtocol {
  /// Standard OpenAI-compatible API format.
  openAICompatible,

  /// Anthropic's native Messages API format.
  anthropic,

  /// Google Gemini's native generateContent format.
  gemini,

  /// Custom protocol (e.g., multipart form-data for image generation).
  custom,
}

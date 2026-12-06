import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../cloud_provider.dart';
import '../../agent/agent_types.dart';

/// Google Gemini provider implementation.
///
/// Uses Google's native generateContent API format.
class GoogleProvider extends CloudProvider {
  @override
  String get id => 'google';

  @override
  String get name => 'Google Gemini';

  @override
  String get description => 'Gemini 2.5 Flash, Gemini Pro';

  @override
  IconData get icon => Icons.diamond_outlined;

  @override
  ProviderProtocol get protocol => ProviderProtocol.gemini;

  @override
  bool get supportsStreaming => true;

  @override
  String get endpoint =>
      'https://generativelanguage.googleapis.com/v1beta/models';

  @override
  String? get modelListEndpoint =>
      'https://generativelanguage.googleapis.com/v1beta/models';

  @override
  Map<String, String> buildAuthHeaders(String apiKey) {
    return {}; // Google uses query parameter for auth
  }

  @override
  bool get supportsToolCalling => true;

  static Map<String, dynamic> _parseArgs(dynamic raw) {
    if (raw is Map) return Map<String, dynamic>.from(raw);
    final text = raw?.toString().trim() ?? '';
    if (text.isEmpty) return {};
    try {
      final decoded = jsonDecode(text);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {}
    return {};
  }

  /// OpenAI-protocol messages → Gemini `contents`. Consecutive same-role
  /// turns are merged; tool results become `functionResponse` parts keyed
  /// by the name recorded from the assistant's `functionCall`. Pure.
  static ({List<Map<String, dynamic>> contents, String? system})
      toGeminiContents(
    List<Map<String, dynamic>> messages,
    String? imageBase64,
  ) {
    final contents = <Map<String, dynamic>>[];
    final systemParts = <String>[];
    final toolNames = <String, String>{};

    void add(String role, List<Map<String, dynamic>> parts) {
      if (parts.isEmpty) return;
      if (contents.isNotEmpty && contents.last['role'] == role) {
        (contents.last['parts'] as List).addAll(parts);
      } else {
        contents.add({'role': role, 'parts': parts});
      }
    }

    for (var i = 0; i < messages.length; i++) {
      final m = messages[i];
      final role = m['role']?.toString() ?? 'user';
      if (role == 'system') {
        final text = m['content']?.toString() ?? '';
        if (text.trim().isNotEmpty) systemParts.add(text);
        continue;
      }
      if (role == 'tool') {
        final id = m['tool_call_id']?.toString() ?? '';
        final name = toolNames[id] ?? 'tool';
        add('user', [
          {
            'functionResponse': {
              'name': name,
              'response': {'result': m['content']?.toString() ?? ''},
            }
          }
        ]);
        continue;
      }
      if (role == 'assistant') {
        final parts = <Map<String, dynamic>>[];
        final text = m['content']?.toString() ?? '';
        if (text.isNotEmpty) parts.add({'text': text});
        final calls = m['tool_calls'];
        if (calls is List) {
          for (final c in calls) {
            if (c is! Map) continue;
            final fn = c['function'] is Map ? c['function'] as Map : const {};
            final name = fn['name']?.toString() ?? '';
            final id = c['id']?.toString() ?? '';
            if (id.isNotEmpty) toolNames[id] = name;
            parts.add({
              'functionCall': {
                'name': name,
                'args': _parseArgs(fn['arguments']),
              }
            });
          }
        }
        if (parts.isEmpty) parts.add({'text': ''});
        add('model', parts);
        continue;
      }

      final parts = <Map<String, dynamic>>[];
      final image = imageBase64?.trim() ?? '';
      if (image.isNotEmpty && i == messages.length - 1) {
        parts.add({
          'inline_data': {'mime_type': 'image/jpeg', 'data': image}
        });
      }
      parts.add({'text': m['content']?.toString() ?? ''});
      add('user', parts);
    }
    return (
      contents: contents,
      system: systemParts.isEmpty ? null : systemParts.join('\n\n'),
    );
  }

  /// OpenAI function schemas → Gemini function declarations. Pure.
  static List<Map<String, dynamic>> toGeminiTools(
      List<Map<String, dynamic>> tools) {
    final declarations = <Map<String, dynamic>>[];
    for (final t in tools) {
      final fn = t['function'];
      if (fn is! Map) continue;
      final name = fn['name']?.toString() ?? '';
      if (name.isEmpty) continue;
      declarations.add({
        'name': name,
        'description': fn['description']?.toString() ?? '',
        'parameters': fn['parameters'] ??
            {
              'type': 'object',
              'properties': <String, dynamic>{},
            },
      });
    }
    return declarations.isEmpty
        ? const []
        : [
            {'functionDeclarations': declarations}
          ];
  }

  @override
  Future<AgentLlmResponse> sendAgentMessage({
    required List<Map<String, dynamic>> messages,
    required String apiKey,
    required String model,
    List<Map<String, dynamic>>? tools,
    String? imageBase64,
    double? temperature,
    int? maxTokens,
  }) async {
    final converted = toGeminiContents(messages, imageBase64);
    final cloudTemp = clampCloudTemperature(temperature);
    final geminiTools =
        tools == null ? const <Map<String, dynamic>>[] : toGeminiTools(tools);
    final body = <String, dynamic>{
      'contents': converted.contents,
      'generationConfig': <String, dynamic>{
        if (cloudTemp != null) 'temperature': cloudTemp,
        if (maxTokens != null) 'maxOutputTokens': maxTokens,
      },
      if (converted.system != null)
        'systemInstruction': {
          'parts': [
            {'text': converted.system}
          ]
        },
      if (geminiTools.isNotEmpty) 'tools': geminiTools,
    };

    final url = '$endpoint/$model:generateContent?key=$apiKey';
    final response = await http
        .post(
          Uri.parse(url),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(body),
        )
        .timeout(const Duration(minutes: 3));

    if (response.statusCode != 200) {
      throw Exception(
          'Google Gemini agent API error: ${response.statusCode} ${response.body}');
    }

    final data = jsonDecode(response.body);
    final candidates = data['candidates'] as List? ?? const [];
    if (candidates.isEmpty) return const AgentLlmResponse();
    final content = candidates[0]['content'] as Map?;
    final parts = content?['parts'] as List? ?? const [];
    final textParts = <String>[];
    final calls = <AgentToolCall>[];
    for (final p in parts) {
      if (p is! Map) continue;
      if (p['text'] != null) textParts.add(p['text'].toString());
      final fc = p['functionCall'];
      if (fc is Map) {
        calls.add(AgentToolCall(
          id: 'call_${DateTime.now().microsecondsSinceEpoch}_${calls.length}',
          name: fc['name']?.toString() ?? '',
          args: _parseArgs(fc['args']),
        ));
      }
    }
    return AgentLlmResponse(text: textParts.join('\n'), toolCalls: calls);
  }

  @override
  Future<String> sendMessage({
    required List<Map<String, String>> messages,
    required String apiKey,
    required String model,
    String? imageBase64,
    double? temperature,
    int? maxTokens,
    bool includeTools = true,
  }) async {
    final contents = <Map<String, dynamic>>[];

    for (final msg in messages) {
      if (msg['role'] == 'system') continue; // Gemini handles system differently

      final parts = <Map<String, dynamic>>[];

      if (msg['role'] == 'user' &&
          imageBase64 != null &&
          msg == messages.last) {
        parts.add({
          'inline_data': {
            'mime_type': 'image/jpeg',
            'data': imageBase64,
          },
        });
      }

      parts.add({'text': msg['content']});

      contents.add({
        'role': msg['role'] == 'assistant' ? 'model' : 'user',
        'parts': parts,
      });
    }

    final cloudTemp = clampCloudTemperature(temperature);
    final body = <String, dynamic>{
      'contents': contents,
      'generationConfig': <String, dynamic>{
        if (cloudTemp != null) 'temperature': cloudTemp,
        if (maxTokens != null) 'maxOutputTokens': maxTokens,
      },
    };

    // Add system instruction if present
    final systemMsg = messages.firstWhere(
      (m) => m['role'] == 'system',
      orElse: () => {'role': '', 'content': ''},
    );
    if (systemMsg['content']!.isNotEmpty) {
      body['systemInstruction'] = {
        'parts': [{'text': systemMsg['content']}]
      };
    }

    final url = '$endpoint/$model:generateContent?key=$apiKey';
    final response = await http
        .post(
          Uri.parse(url),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(body),
        )
        .timeout(const Duration(minutes: 3));

    if (response.statusCode != 200) {
      throw Exception(
          'Google Gemini API error: ${response.statusCode} ${response.body}');
    }

    final data = jsonDecode(response.body);
    final candidates = data['candidates'] as List? ?? [];
    if (candidates.isEmpty) return '';

    final content = candidates[0]['content'] as Map<String, dynamic>?;
    final parts = content?['parts'] as List? ?? [];
    return parts.map((p) => p['text']?.toString() ?? '').join('\n');
  }

  @override
  Stream<String> streamMessage({
    required List<Map<String, String>> messages,
    required String apiKey,
    required String model,
    String? imageBase64,
    double? temperature,
    int? maxTokens,
    bool includeTools = true,
  }) async* {
    final contents = <Map<String, dynamic>>[];

    for (final msg in messages) {
      if (msg['role'] == 'system') continue;

      final parts = <Map<String, dynamic>>[];

      if (msg['role'] == 'user' &&
          imageBase64 != null &&
          msg == messages.last) {
        parts.add({
          'inline_data': {
            'mime_type': 'image/jpeg',
            'data': imageBase64,
          },
        });
      }

      parts.add({'text': msg['content']});

      contents.add({
        'role': msg['role'] == 'assistant' ? 'model' : 'user',
        'parts': parts,
      });
    }

    final cloudTemp = clampCloudTemperature(temperature);
    final body = <String, dynamic>{
      'contents': contents,
      'generationConfig': <String, dynamic>{
        if (cloudTemp != null) 'temperature': cloudTemp,
        if (maxTokens != null) 'maxOutputTokens': maxTokens,
      },
    };

    final systemMsg = messages.firstWhere(
      (m) => m['role'] == 'system',
      orElse: () => {'role': '', 'content': ''},
    );
    if (systemMsg['content']!.isNotEmpty) {
      body['systemInstruction'] = {
        'parts': [{'text': systemMsg['content']}]
      };
    }

    final url = '$endpoint/$model:streamGenerateContent?alt=sse&key=$apiKey';
    final request = http.Request('POST', Uri.parse(url));
    request.headers['Content-Type'] = 'application/json';
    request.body = jsonEncode(body);

    final streamedResponse = await request.send().timeout(
          const Duration(minutes: 3),
        );

    if (streamedResponse.statusCode != 200) {
      final errorBody = await streamedResponse.stream.bytesToString();
      throw Exception(
          'Google Gemini streaming error: ${streamedResponse.statusCode} $errorBody');
    }

    String buffer = '';
    await for (final chunk
        in streamedResponse.stream.transform(utf8.decoder)) {
      buffer += chunk;
      final lines = buffer.split('\n');
      buffer = lines.removeLast();

      for (final line in lines) {
        final trimmed = line.trim();
        if (trimmed.isEmpty || !trimmed.startsWith('data: ')) continue;
        final jsonStr = trimmed.substring(6);

        try {
          final data = jsonDecode(jsonStr);
          final candidates = data['candidates'] as List? ?? [];
          if (candidates.isEmpty) continue;
          final parts =
              candidates[0]['content']?['parts'] as List? ?? [];
          for (final part in parts) {
            final text = part['text']?.toString();
            if (text != null) yield text;
          }
        } catch (_) {}
      }
    }
  }

  @override
  List<String> getModelListCandidates(String apiKey) => [
        'https://generativelanguage.googleapis.com/v1beta/models?key=$apiKey',
      ];

  @override
  List<String> parseModelIds(String body) {
    final data = jsonDecode(body);
    final raw = data['models'] as List? ?? [];
    return raw
        .map((model) => model is Map ? model['name']?.toString() : null)
        .whereType<String>()
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList();
  }
}

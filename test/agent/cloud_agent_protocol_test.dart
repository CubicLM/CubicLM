import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/services/cloud/providers/anthropic_provider.dart';
import 'package:cubiclm/services/cloud/providers/google_provider.dart';
import 'package:cubiclm/services/cloud/providers/openai_compatible_provider.dart';

/// Pure protocol conversions used by the cloud agent loop. No network.
void main() {
  group('OpenAI-compatible agent protocol', () {
    test('parseToolArguments tolerates bad/empty JSON', () {
      expect(OpenAICompatibleProvider.parseToolArguments('{"path":"a"}'),
          {'path': 'a'});
      expect(OpenAICompatibleProvider.parseToolArguments(''), isEmpty);
      expect(OpenAICompatibleProvider.parseToolArguments('{oops'), isEmpty);
      expect(OpenAICompatibleProvider.parseToolArguments('[1,2]'), isEmpty);
    });

    test('image is attached to the last user turn only', () {
      final out = OpenAICompatibleProvider.agentMessagesWithImage([
        {'role': 'system', 'content': 'sys'},
        {'role': 'user', 'content': 'first'},
        {'role': 'assistant', 'content': 'ok'},
        {'role': 'user', 'content': 'second'},
      ], 'abc');
      expect(out[1]['content'], 'first');
      final parts = (out.last['content'] as List).cast<Map>();
      expect(parts.first['type'], 'text');
      expect(parts.last['type'], 'image_url');
      expect((parts.last['image_url'] as Map)['url'],
          'data:image/jpeg;base64,abc');
    });

    test('no image leaves messages unchanged', () {
      final out = OpenAICompatibleProvider.agentMessagesWithImage([
        {'role': 'user', 'content': 'hi'},
      ], null);
      expect(out.single['content'], 'hi');
    });
  });

  group('Anthropic agent protocol', () {
    test('tool calls + results become content blocks', () {
      final converted = AnthropicProvider.toAnthropicMessages([
        {'role': 'system', 'content': 'be careful'},
        {'role': 'user', 'content': 'edit it'},
        {
          'role': 'assistant',
          'content': 'working',
          'tool_calls': [
            {
              'id': 'call_1',
              'type': 'function',
              'function': {
                'name': 'edit_file',
                'arguments': '{"path":"a.dart"}',
              },
            }
          ],
        },
        {
          'role': 'tool',
          'tool_call_id': 'call_1',
          'content': 'edited',
        },
      ], null);

      expect(converted.system, 'be careful');
      expect(converted.messages.map((m) => m['role']),
          ['user', 'assistant', 'user']);
      final assistant = converted.messages[1]['content'] as List;
      expect(assistant.any((b) => b is Map && b['type'] == 'text'), isTrue);
      final toolUse = assistant.firstWhere(
          (b) => b is Map && b['type'] == 'tool_use') as Map;
      expect(toolUse['id'], 'call_1');
      expect(toolUse['name'], 'edit_file');
      expect(toolUse['input'], {'path': 'a.dart'});
      final toolResult = (converted.messages[2]['content'] as List).single;
      expect(toolResult['type'], 'tool_result');
      expect(toolResult['tool_use_id'], 'call_1');
      expect(toolResult['content'], 'edited');
    });

    test('consecutive tool results share one user turn', () {
      final converted = AnthropicProvider.toAnthropicMessages([
        {'role': 'user', 'content': 'go'},
        {
          'role': 'assistant',
          'content': '',
          'tool_calls': [
            {
              'id': 'a',
              'function': {'name': 'read_file', 'arguments': '{}'}
            },
            {
              'id': 'b',
              'function': {'name': 'list_files', 'arguments': '{}'}
            },
          ],
        },
        {'role': 'tool', 'tool_call_id': 'a', 'content': 'A'},
        {'role': 'tool', 'tool_call_id': 'b', 'content': 'B'},
      ], null);
      expect(converted.messages, hasLength(3));
      final results = converted.messages.last['content'] as List;
      expect(results, hasLength(2));
      expect(results.map((r) => r['tool_use_id']), ['a', 'b']);
    });

    test('tools convert to input_schema definitions', () {
      final tools = AnthropicProvider.toAnthropicTools([
        {
          'type': 'function',
          'function': {
            'name': 'read_file',
            'description': 'Read a file',
            'parameters': {'type': 'object', 'properties': {}},
          },
        }
      ]);
      expect(tools.single['name'], 'read_file');
      expect(tools.single['input_schema'], isA<Map>());
    });
  });

  group('Gemini agent protocol', () {
    test('functionCall + functionResponse are paired by call id', () {
      final converted = GoogleProvider.toGeminiContents([
        {'role': 'system', 'content': 'be nice'},
        {'role': 'user', 'content': 'edit it'},
        {
          'role': 'assistant',
          'content': '',
          'tool_calls': [
            {
              'id': 'call_7',
              'function': {
                'name': 'edit_file',
                'arguments': '{"path":"a.dart"}',
              },
            }
          ],
        },
        {
          'role': 'tool',
          'tool_call_id': 'call_7',
          'content': 'edited',
        },
      ], null);

      expect(converted.system, 'be nice');
      expect(converted.contents.map((c) => c['role']), ['user', 'model', 'user']);
      final modelParts = converted.contents[1]['parts'] as List;
      final call = modelParts.firstWhere(
          (p) => p is Map && p['functionCall'] != null) as Map;
      expect(call['functionCall']['name'], 'edit_file');
      final userParts = converted.contents[2]['parts'] as List;
      final response = userParts.firstWhere(
          (p) => p is Map && p['functionResponse'] != null) as Map;
      expect(response['functionResponse']['name'], 'edit_file');
    });

    test('consecutive tool results merge into one user content', () {
      final converted = GoogleProvider.toGeminiContents([
        {'role': 'user', 'content': 'go'},
        {
          'role': 'assistant',
          'content': '',
          'tool_calls': [
            {
              'id': 'a',
              'function': {'name': 'read_file', 'arguments': '{}'}
            },
            {
              'id': 'b',
              'function': {'name': 'list_files', 'arguments': '{}'}
            },
          ],
        },
        {'role': 'tool', 'tool_call_id': 'a', 'content': 'A'},
        {'role': 'tool', 'tool_call_id': 'b', 'content': 'B'},
      ], null);
      expect(converted.contents, hasLength(3));
      final parts = converted.contents.last['parts'] as List;
      expect(parts, hasLength(2));
      expect(parts.map((p) => p['functionResponse']['name']),
          ['read_file', 'list_files']);
    });

    test('tools convert to functionDeclarations', () {
      final tools = GoogleProvider.toGeminiTools([
        {
          'type': 'function',
          'function': {
            'name': 'read_file',
            'description': 'Read a file',
            'parameters': {'type': 'object', 'properties': {}},
          },
        }
      ]);
      final declarations =
          (tools.single['functionDeclarations'] as List).cast<Map>();
      expect(declarations.single['name'], 'read_file');
    });
  });
}

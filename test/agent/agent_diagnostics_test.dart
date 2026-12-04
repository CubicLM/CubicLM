import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/services/agent/agent_diagnostics.dart';

void main() {
  group('AgentDiagnostics.isEnvironmentIssue', () {
    test('workspace/environment failures are detected', () {
      const samples = [
        'PRoot runtime not installed yet — enable it in setup.',
        'node: command not found',
        'ToolRegistry is not running.',
        'Unknown tool: deploy_site',
        'No local model loaded. Go to Models tab.',
        'SocketException: Connection refused',
        'HTTP 401 unauthorized',
        'Permission denied',
      ];
      for (final s in samples) {
        expect(AgentDiagnostics.isEnvironmentIssue(s), isTrue, reason: s);
      }
    });

    test('model-fixable failures are not flagged as environment', () {
      const samples = [
        'SyntaxError: Unexpected token',
        'FormatException: unexpected character',
        'old_text not found in lib/main.dart',
        'Tests failed: 2 of 10',
        'Tool call denied by user.',
      ];
      for (final s in samples) {
        expect(AgentDiagnostics.isEnvironmentIssue(s), isFalse, reason: s);
      }
    });
  });

  group('AgentDiagnostics formatting', () {
    test('argsPreview keeps the path, never file contents', () {
      final preview = AgentDiagnostics.argsPreview(const {
        'path': 'lib/main.dart',
        'content': 'super secret source',
      });
      expect(preview, 'lib/main.dart');
      expect(preview.contains('secret'), isFalse);
    });

    test('clip bounds long output', () {
      final clipped = AgentDiagnostics.clip('x' * 5000);
      expect(clipped.length, lessThan(700));
      expect(clipped.endsWith('…'), isTrue);
    });
  });
}

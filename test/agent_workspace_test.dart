import 'package:flutter_test/flutter_test.dart';

import 'package:cubiclm/services/agent_workspace.dart';

void main() {
  group('AgentWorkspaceService.sanitize', () {
    test('keeps normal relative paths', () {
      expect(AgentWorkspaceService.sanitize('src/App.jsx'),
          'src/App.jsx');
      expect(AgentWorkspaceService.sanitize('index.html'),
          'index.html');
    });

    test('strips absolute roots, dots and traversal', () {
      expect(AgentWorkspaceService.sanitize('/etc/passwd'),
          'etc/passwd');
      expect(AgentWorkspaceService.sanitize('../../a.html'), 'a.html');
      expect(
          AgentWorkspaceService.sanitize('src/./x.js'), 'src/x.js');
      expect(AgentWorkspaceService.sanitize('a\\b\\c.css'),
          'a/b/c.css');
    });

    test('rejects empty and overlong paths', () {
      expect(AgentWorkspaceService.sanitize('   '), '');
      expect(AgentWorkspaceService.sanitize('..'), '');
      expect(AgentWorkspaceService.sanitize('a' * 200), '');
    });
  });

  group('AgentChat history', () {
    test('round-trips prior turns through toMap/fromMap', () {
      final chat = AgentChat(
        id: 'c1',
        title: 'Fix bug',
        prompt: 'now add tests',
        answer: 'Added tests.',
        updatedMs: 1,
        history: [
          {'role': 'user', 'content': 'fix bug'},
          {'role': 'assistant', 'content': 'Fixed it.'},
          {'role': 'user', 'content': 'now add tests'},
          {'role': 'assistant', 'content': 'Added tests.'},
        ],
      );
      final back = AgentChat.fromMap(chat.toMap());
      expect(back.history, hasLength(4));
      expect(back.history.first['role'], 'user');
      expect(back.history.last['content'], 'Added tests.');
    });

    test('capHistory drops a trailing unanswered user turn', () {
      final capped = AgentChat.capHistory([
        {'role': 'assistant', 'content': 'orphan'},
        {'role': 'user', 'content': 'one'},
        {'role': 'assistant', 'content': 'two'},
        {'role': 'user', 'content': 'failed run'},
      ]);
      expect(capped.map((m) => m['content']), ['one', 'two']);
    });

    test('capHistory keeps the newest turns within the budget', () {
      final capped = AgentChat.capHistory([
        for (var i = 0; i < 60; i++)
          {'role': i.isEven ? 'user' : 'assistant', 'content': 'm$i'},
      ]);
      expect(capped.length, lessThanOrEqualTo(AgentChat.maxHistoryMessages));
      expect(capped.first['role'], 'user');
      expect(capped.last['content'], 'm59');
    });
  });
}

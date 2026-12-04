import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:cubiclm/controllers/agent_runner_controller.dart';

/// Slash commands are the Claude-Code/OpenCode surface of the composer:
/// they must never be forwarded to the model, and unknown ones must
/// answer instead of silently doing nothing.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    Get.reset();
    Get.put(AgentRunnerController());
  });

  tearDown(Get.reset);

  test('plain prompts are not commands', () async {
    final c = Get.find<AgentRunnerController>();
    expect(await c.handleSlashCommand('add a login screen'), isFalse);
    expect(c.events, isEmpty);
  });

  test('/help lists every command and the !shell escape', () async {
    final c = Get.find<AgentRunnerController>();
    expect(await c.handleSlashCommand('/help'), isTrue);
    final text = c.events.last.text;
    for (final cmd in AgentRunnerController.slashCommands.keys) {
      expect(text, contains(cmd));
    }
    expect(text, contains('!'));
  });

  test('unknown commands answer instead of running the agent', () async {
    final c = Get.find<AgentRunnerController>();
    expect(await c.handleSlashCommand('/nope'), isTrue);
    expect(c.events.last.text.toLowerCase(), contains('unknown command'));
  });

  test('rules files are looked up in Claude/OpenCode order', () {
    expect(AgentRunnerController.rulesFiles.first, 'AGENTS.md');
    expect(AgentRunnerController.rulesFiles, contains('CLAUDE.md'));
  });

  test('/new, /clear, and /undo are handled cleanly without unknown-command errors',
      () async {
    final c = Get.find<AgentRunnerController>();
    for (final cmd in ['/new', '/clear', '/undo']) {
      expect(await c.handleSlashCommand(cmd), isTrue, reason: cmd);
      if (c.events.isNotEmpty) {
        expect(c.events.last.text.toLowerCase(),
            isNot(contains('unknown command')),
            reason: cmd);
      }
    }
  });
}

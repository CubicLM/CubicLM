/// CubicLM Agentic Workspace — agent loop orchestrator.
///
/// Wires the pure [AgentLoop] to real services:
/// - Cloud path: [CloudService.sendMessage] (providers execute built-in +
///   MCP tools internally); per-tool progress is surfaced by subscribing to
///   [ToolRegistry.executions] during the call.
/// - Local path: [InferenceService.generate] with tool schemas injected
///   into the system prompt; replies parsed by [LocalToolParser] and
///   executed via [ToolRegistry.callTool] (with approval gate).
///
/// File tools are jailed to the run's project directory (resolved via
/// [AgentWorkspaceService]). A checkpoint is saved before each project run
/// so the UI can offer rollback.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../agent_workspace.dart';
import '../cloud_service.dart';
import '../hive_service.dart';
import '../inference_service.dart';
import '../mcp/mcp_registry_service.dart';
import '../sandbox/host_backend.dart';
import '../sandbox/sandbox_manager.dart';
import '../tools/local_tool_parser.dart';
import '../tools/tool_interface.dart';
import '../tools/tool_registry.dart';
import 'agent_diagnostics.dart';
import 'agent_loop.dart';
import 'agent_memory.dart';
import 'agent_types.dart';
import 'edit_verifier.dart';
import 'workspace_capabilities.dart';

/// System instructions for plan-mode: numbered plan only, no tools.
const String _kPlanSystemPrompt = '''
You are a senior engineer scoping a task. Reply with ONLY a short numbered plan (5-10 concrete steps): what to explore, what to change, how to verify. No code, no tool calls, no JSON, no commentary outside the plan.
''';

/// Default system instructions for the general agent.
const String kAgentSystemPrompt = '''
You are CubicLM's coding agent running on-device. Work step by step:
1. Explore first (list_files, read_file, search_code) before changing anything.
2. Make the smallest change that solves the task (edit_file over write_file).
3. Verify after every meaningful change: use verify_project for an
   end-to-end check, build_apk for Android projects (long-running,
   returns root-cause errors), and run_command for tests/scripts.
   If verification fails, fix the first root cause and re-verify —
   iterate until it passes instead of stopping at the first error.
4. For build/run/debug tasks, call detect_project first to classify
   the workspace, then follow its recommended action.
5. For refactors prefer dedicated tools: rename_symbol (whole-word
   rename across files), move_file (rename/move), batch_edit_files.
6. For document tasks (user attaches or mentions PDF/Word/Excel
   files, or asks for a report): read documents with read_document
   (page through with start_offset until you have the full text —
   never invent contents of parts you did not read), do the work,
   and deliver finished files with make_document (PDF + DOCX) or
   write_file for markdown. If a document has no text layer
   (scanned images), say so honestly.
7. Summarize what you changed and how you verified it. Never invent
   file contents you have not read.
''';

/// Orchestrator facade (registered in main deferred init).
class AgentRunner extends GetxService {
  final AgentMemory memory = AgentMemory();
  bool _cancelled = false;

  Future<AgentRunner> init() async => this;

  /// Cancel the in-flight run (checked between loop steps).
  void cancel() {
    _cancelled = true;
  }

  /// Run the agent for [prompt] with [config], yielding trace events.
  /// [history] is the prior conversation (user/assistant turns) so a
  /// follow-up in the same chat keeps its thread.
  Stream<AgentEvent> run(
    String prompt, {
    AgentConfig? config,
    List<Map<String, dynamic>>? history,
  }) async* {
    final cfg = config ?? const AgentConfig();
    _cancelled = false;
    final workspacePath = await _workspacePathFor(cfg.projectId);

    // Plan mode: agree on the plan with the user before any tool runs.
    var effectivePrompt = prompt;
    if (cfg.planMode) {
      final plan = await _requestPlanApproval(prompt, cfg);
      if (plan == null || _cancelled) {
        yield AgentEvent.cancelled();
        return;
      }
      yield AgentEvent.reasoning(plan);
      effectivePrompt = 'Approved plan:\n$plan\n\nOriginal task: $prompt';
    }

    // Pre-run checkpoint for project runs (rollback safety net).
    if (cfg.projectId != null && cfg.projectId!.isNotEmpty) {
      final cpId = await _saveCheckpoint(cfg.projectId!);
      if (cpId != null) yield AgentEvent.checkpoint(cpId);
    }

    if (cfg.useLocal) {
      yield* _runLocal(effectivePrompt, cfg, workspacePath, history,
          turnCheck: _turnCheckFor(workspacePath));
    } else {
      yield* _runCloud(effectivePrompt, cfg, workspacePath, history,
          turnCheck: _turnCheckFor(workspacePath));
    }
  }

  /// Post-edit syntax verification wired to the active sandbox. Returns
  /// null when no project is open (Q&A runs never touch files).
  AgentTurnCheck? _turnCheckFor(String workspacePath) {
    if (workspacePath.isEmpty) return null;
    final verifier = EditVerifier(
      run: (command, {required workDir, required timeout}) async {
        final result = Get.isRegistered<SandboxManager>()
            ? await Get.find<SandboxManager>()
                .run(command, workDir: workDir, timeout: timeout)
            : await HostBackend()
                .run(command, workDir: workDir, timeout: timeout);
        return VerifyRunResult(
          stdout: result.stdout,
          stderr: result.stderr,
          exitCode: result.exitCode,
          timedOut: result.timedOut,
        );
      },
    );
    return (modifiedFiles) async {
      final finding = await verifier.verify(modifiedFiles, workspacePath);
      if (finding == null) return null;
      return AgentTurnCheckResult(output: finding.output, success: false);
    };
  }

  /// Ask the LLM for a numbered plan, then the user to approve it.
  /// Returns the approved plan text, or null on reject/failure.
  Future<String?> _requestPlanApproval(
      String prompt, AgentConfig config) async {
    String? plan;
    try {
      if (config.useLocal) {
        if (!Get.isRegistered<InferenceService>()) return null;
        final inference = Get.find<InferenceService>();
        if (!inference.isModelLoaded.value) return null;
        final raw = await inference.generate(
          prompt: prompt,
          systemPrompt: _kPlanSystemPrompt,
          source: 'agent-plan',
        );
        if (raw.startsWith('ERROR:')) return null;
        plan = raw;
      } else {
        if (!Get.isRegistered<CloudService>()) return null;
        // Tools stay OFF for planning: a plan must never touch the project
        // before the user approves it.
        final turn = await Get.find<CloudService>().sendAgentTurn(
          messages: [
            {'role': 'system', 'content': _kPlanSystemPrompt},
            {'role': 'user', 'content': prompt},
          ],
        );
        plan = turn.text;
      }
    } catch (_) {
      return null;
    }
    var text = plan.trim();
    if (text.isEmpty) return null;
    text = LocalToolParser.stripToolBlocks(text).trim();
    if (text.isEmpty) return null;
    if (text.length > 4000) text = '${text.substring(0, 4000)}…';
    final approved = await _showPlanDialog(text);
    return approved == true ? text : null;
  }

  Future<bool?> _showPlanDialog(String plan) async {
    try {
      return await Get.dialog<bool>(
        AlertDialog(
          title: const Text('Approve agent plan?'),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: SelectableText(plan),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Get.back(result: false),
              child: const Text('Reject'),
            ),
            FilledButton(
              onPressed: () => Get.back(result: true),
              child: const Text('Approve & run'),
            ),
          ],
        ),
        barrierDismissible: false,
      );
    } catch (_) {
      return false;
    }
  }

  // ── Cloud path ───────────────────────────────────────────────────

  Stream<AgentEvent> _runCloud(
    String prompt,
    AgentConfig config,
    String workspacePath,
    List<Map<String, dynamic>>? history, {
    AgentTurnCheck? turnCheck,
  }) async* {
    if (!Get.isRegistered<CloudService>()) {
      yield AgentEvent.error('CloudService is not running.');
      return;
    }
    if (!Get.isRegistered<ToolRegistry>()) {
      yield AgentEvent.error('ToolRegistry is not running.');
      return;
    }

    final registry = Get.find<ToolRegistry>();
    final cloud = Get.find<CloudService>();
    final schemas = _agentToolSchemas(registry, workspacePath);

    final loop = AgentLoop(
      memory: memory,
      isCancelled: () => _cancelled,
      llmCall: (messages, system) async {
        final g = pauseGate;
        if (g != null) await g();
        final withSystem = <Map<String, dynamic>>[
          if (system != null && system.trim().isNotEmpty)
            {'role': 'system', 'content': system},
          ...messages,
        ];
        return cloud.sendAgentTurn(
          messages: withSystem,
          tools: schemas.isEmpty ? null : schemas,
          imageBase64: config.imageBase64,
        );
      },
      execTool: (name, args) => _execTool(name, args, workspacePath),
      turnCheck: turnCheck,
    );

    yield* loop.run(
      prompt,
      config: config,
      systemPrompt: await _agentSystemPrompt(workspacePath),
      history: history,
    );
  }

  /// Tools the agent may see for this run. With no project open, only
  /// workspace-independent tools are exposed — file/shell/git tools must
  /// never run against an empty (root) path.
  List<Map<String, dynamic>> _agentToolSchemas(
    ToolRegistry registry,
    String workspacePath,
  ) {
    const qaTools = {'fetch_url', 'web_search', 'todo_write', 'todo_list'};
    final out = <Map<String, dynamic>>[];
    for (final schema in registry.getOpenAITools()) {
      final fn = schema['function'];
      final name = fn is Map ? fn['name']?.toString() ?? '' : '';
      if (workspacePath.isEmpty && !qaTools.contains(name)) continue;
      out.add(schema);
    }

    // MCP tools ride along when a server is connected. Built-in names win.
    try {
      if (Get.isRegistered<McpRegistryService>()) {
        final mcp = Get.find<McpRegistryService>();
        final cfg = mcp.config.value;
        if (cfg != null && cfg.enabled && mcp.tools.isNotEmpty) {
          final names = <String>{
            for (final s in out)
              if (s['function'] is Map)
                (s['function'] as Map)['name']?.toString() ?? '',
          };
          for (final tool in mcp.tools) {
            if (names.contains(tool.name)) continue;
            out.add(tool.toOpenAITool());
          }
        }
      }
    } catch (_) {}

    return out;
  }

  /// Gate callback injected by the host controller (CubicWeb pause).
  /// Awaited before every tool execution and LLM turn so Pause holds
  /// at the tool seam, not just between streamed events. Null = off.
  Future<void> Function()? pauseGate;

  /// Execute one agent tool call. Built-ins go through [ToolRegistry]
  /// (which owns the risk-based approval gate); MCP tools get the same
  /// approval semantics before dispatch.
  Future<AgentToolOutcome> _execTool(
    String name,
    Map<String, dynamic> args,
    String workspacePath,
  ) async {
    // Pause gate: hold here (before side effects) while paused.
    final gate = pauseGate;
    if (gate != null) {
      try {
        await gate();
      } catch (_) {}
      if (_cancelled) {
        return const AgentToolOutcome(
            output: 'Stopped while paused.', success: false);
      }
    }
    try {
      final registry = Get.find<ToolRegistry>();
      if (registry.getTool(name) != null) {
        final result = await registry.callTool(
          name,
          args,
          ToolContext(
            workspacePath: workspacePath,
            // Registry owns the risk-based approval dialog; this callback
            // is only a fallback for tools that ask explicitly.
            approve: (_, __) async => true,
          ),
        );
        if (!result.success) {
          AgentDiagnostics.toolFailed(name, args, result.output);
        }
        return AgentToolOutcome(
          output: result.output,
          success: result.success,
          modifiedFiles: result.modifiedFiles,
        );
      }

      if (Get.isRegistered<McpRegistryService>()) {
        final mcp = Get.find<McpRegistryService>();
        final known = mcp.tools.any((t) => t.name == name);
        if (known) {
          if (!await _approveMcpTool(name, args)) {
            return const AgentToolOutcome(
              output: 'Tool call denied by user.',
              success: false,
            );
          }
          final raw = await mcp.callTool(name, args);
          final text = _mcpResultText(raw);
          if (raw['isError'] == true) {
            AgentDiagnostics.toolFailed(name, args, text);
          }
          return AgentToolOutcome(
            output: text,
            success: raw['isError'] != true,
          );
        }
      }
      AgentDiagnostics.toolFailed(name, args, 'Unknown tool: $name');
      return AgentToolOutcome(output: 'Unknown tool: $name', success: false);
    } catch (e) {
      AgentDiagnostics.toolFailed(name, args, 'Tool $name failed: $e');
      return AgentToolOutcome(output: 'Tool $name failed: $e', success: false);
    }
  }

  static String _mcpResultText(Map<String, dynamic> result) {
    final content = result['content'];
    if (content is List) {
      return content
          .map((c) => c is Map
              ? c['text']?.toString() ?? jsonEncode(c)
              : c.toString())
          .join('\n');
    }
    try {
      return jsonEncode(result);
    } catch (_) {
      return result.toString();
    }
  }

  /// Approval gate for MCP tools (same settings keys as the chat path).
  Future<bool> _approveMcpTool(
      String name, Map<String, dynamic> args) async {
    try {
      HiveService? hive;
      if (Get.isRegistered<HiveService>()) hive = Get.find<HiveService>();
      final always = (hive?.getSetting<List>('mcp_always_allow_tools') ??
              const [])
          .map((e) => e.toString())
          .toSet();
      if (always.contains(name)) return true;
      final require = hive?.getSetting<bool>('mcp_require_approval',
              defaultValue: true) ??
          true;
      if (!require) return true;

      String argsText;
      try {
        final s = const JsonEncoder.withIndent('  ').convert(args);
        argsText = s.length > 800 ? '${s.substring(0, 800)}…' : s;
      } catch (_) {
        argsText = args.toString();
      }
      final decision = await Get.dialog<String>(
        AlertDialog(
          title: const Text('Allow MCP tool call?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SelectableText(name,
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Container(
                width: double.maxFinite,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: SelectableText(argsText,
                    style: const TextStyle(
                        fontFamily: 'monospace', fontSize: 12)),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Get.back(result: 'deny'),
                child: const Text('Deny')),
            TextButton(
                onPressed: () => Get.back(result: 'always'),
                child: const Text('Always allow')),
            FilledButton(
                onPressed: () => Get.back(result: 'once'),
                child: const Text('Allow once')),
          ],
        ),
        barrierDismissible: false,
      );
      if (decision == 'always') {
        try {
          await hive?.setSetting(
              'mcp_always_allow_tools', [...always, name].toList());
        } catch (_) {}
        return true;
      }
      return decision == 'once';
    } catch (_) {
      return false; // fail closed
    }
  }

  String _agentSystemPromptBase(String workspacePath) {
    final platform = Platform.isAndroid
        ? 'Android'
        : Platform.isWindows
            ? 'Windows'
            : Platform.isMacOS
                ? 'macOS'
                : Platform.isLinux
                    ? 'Linux'
                    : 'unknown';
    var backend = 'host shell';
    try {
      if (Get.isRegistered<SandboxManager>()) {
        backend = Get.find<SandboxManager>().activeBackendName.value;
      }
    } catch (_) {}
    final ws = workspacePath.isEmpty
        ? 'No project is open. File, git and shell tools are disabled; '
            'use web/todo tools only.'
        : workspacePath;
    return '${kAgentSystemPrompt.trim()}\n\n'
        'Environment:\n'
        '- Workspace root: $ws\n'
        '- Platform: $platform\n'
        '- Command backend: $backend\n'
        '- All paths passed to tools MUST be relative to the workspace root.\n'
        '- Never claim a file was changed unless a tool confirmed it.';
  }

  /// Rules files the agent obeys (Claude-Code `CLAUDE.md` / OpenCode
  /// `AGENTS.md` parity), first non-empty wins, capped so a giant file
  /// cannot blow the context window.
  static const rulesFileNames = [
    'AGENTS.md',
    'CLAUDE.md',
    '.cubiclm/rules.md',
    '.cursorrules',
  ];

  /// Full system prompt: base instructions + environment + detected
  /// project capabilities + project rules.
  Future<String> _agentSystemPrompt(String workspacePath) async {
    var base = _agentSystemPromptBase(workspacePath);
    if (workspacePath.isNotEmpty) {
      try {
        final paths = <String>[];
        final rootNorm =
            workspacePath.replaceAll('\\', '/').replaceAll(RegExp(r'/+$'), '');
        await for (final e in Directory(workspacePath)
            .list(recursive: true, followLinks: false)) {
          if (e is File) {
            final rel = e.path
                .replaceAll('\\', '/')
                .replaceFirst('$rootNorm/', '');
            paths.add(rel);
            if (paths.length >= 2000) break;
          }
          if (paths.length >= 2000) break;
        }
        final kind = detectWorkspaceKind(paths);
        base = '$base\n\n${workspaceCapabilitySummary(kind)}';
      } catch (_) {}
    }
    final rules = await _loadRules(workspacePath);
    if (rules.isEmpty) return base;
    return '$base\n\n'
        'Project rules (follow these exactly):\n'
        '---\n$rules\n---';
  }

  Future<String> _loadRules(String workspacePath) async {
    if (workspacePath.isEmpty) return '';
    for (final name in rulesFileNames) {
      try {
        final file = File('$workspacePath/$name');
        if (!await file.exists()) continue;
        final text = await file.readAsString();
        if (text.trim().isEmpty) continue;
        return text.length > 8000 ? '${text.substring(0, 8000)}…' : text;
      } catch (_) {}
    }
    return '';
  }

  // ── Local path ───────────────────────────────────────────────────

  Stream<AgentEvent> _runLocal(
    String prompt,
    AgentConfig config,
    String workspacePath,
    List<Map<String, dynamic>>? history, {
    AgentTurnCheck? turnCheck,
  }) async* {
    if (!Get.isRegistered<InferenceService>()) {
      yield AgentEvent.error('InferenceService is not running.');
      return;
    }
    if (!Get.isRegistered<ToolRegistry>()) {
      yield AgentEvent.error('ToolRegistry is not running.');
      return;
    }
    final inference = Get.find<InferenceService>();
    if (!inference.isModelLoaded.value) {
      yield AgentEvent.error(
          'No local model loaded. Go to Models tab to download and load one.');
      return;
    }
    final registry = Get.find<ToolRegistry>();
    final schemas = _agentToolSchemas(registry, workspacePath);

    final loop = AgentLoop(
      memory: memory,
      isCancelled: () => _cancelled,
      llmCall: (messages, system) async {
        final g = pauseGate;
        if (g != null) await g();
        final toolPrompt = schemas.isEmpty
            ? (system ?? '')
            : '${LocalToolParser.buildToolSystemPrompt(schemas)}\n\n${system ?? ''}';
        final last = messages.isNotEmpty ? messages.last : {'content': prompt};
        final history = messages.length > 1
            ? [
                for (final m in messages.sublist(0, messages.length - 1))
                  {
                    'role': m['role'] == 'assistant' ? 'assistant' : 'user',
                    'content': _localHistoryContent(m),
                  }
              ]
            : null;
        final raw = await inference.generate(
          prompt: _localHistoryContent(last),
          conversationHistory: history,
          systemPrompt: toolPrompt.isEmpty ? null : toolPrompt,
          source: 'agent',
        );
        if (raw.startsWith('ERROR:')) {
          throw Exception(raw);
        }
        final parsed = LocalToolParser.parseWithReasoning(raw);
        final toolCalls = [
          for (final c in parsed.calls)
            AgentToolCall(id: c.id, name: c.name, args: c.args),
        ];
        // Thinking-aloud beside tool calls renders as reasoning; without
        // calls it is the final answer.
        if (toolCalls.isNotEmpty) {
          return AgentLlmResponse(
              reasoning: parsed.reasoning, toolCalls: toolCalls);
        }
        return AgentLlmResponse(text: parsed.reasoning);
      },
      execTool: (name, args) => _execTool(name, args, workspacePath),
      turnCheck: turnCheck,
    );

    yield* loop.run(
      prompt,
      config: config,
      systemPrompt: await _agentSystemPrompt(workspacePath),
      history: history,
    );
  }

  /// Flattens an OpenAI-protocol message into text for the on-device
  /// model, which has no tool role. Tool calls/results stay legible.
  static String _localHistoryContent(Map<String, dynamic> m) {
    final content = (m['content'] ?? '').toString();
    if (m['role'] == 'tool') return '[tool result]\n$content';
    final calls = m['tool_calls'];
    if (m['role'] == 'assistant' && calls is List && calls.isNotEmpty) {
      final names = <String>[];
      for (final c in calls) {
        if (c is Map && c['function'] is Map) {
          final name = (c['function'] as Map)['name']?.toString() ?? '';
          if (name.isNotEmpty) names.add(name);
        }
      }
      final suffix = names.isEmpty ? '' : '(called tools: ${names.join(', ')})';
      return content.isEmpty ? suffix : '$content\n$suffix';
    }
    return content;
  }

  // ── Helpers ──────────────────────────────────────────────────────

  Future<String> _workspacePathFor(String? projectId) async {
    try {
      if (projectId == null ||
          projectId.isEmpty ||
          !Get.isRegistered<AgentWorkspaceService>()) {
        return '';
      }
      final dir =
          await Get.find<AgentWorkspaceService>().dirFor(projectId);
      return dir.path;
    } catch (_) {
      return '';
    }
  }

  Future<String?> _saveCheckpoint(String projectId) async {
    try {
      if (!Get.isRegistered<AgentWorkspaceService>()) return null;
      return await Get.find<AgentWorkspaceService>()
          .saveCheckpoint(projectId, label: 'Agent run');
    } catch (_) {
      return null;
    }
  }
}

/// System Logs — animated feature-monitoring tree.
///
/// Shows which parts of CubicLM report into System Logs, as an expandable
/// GitHub-style tree with connectors that draw themselves on first open.
library;

import 'package:flutter/material.dart';

/// One feature node in the monitoring map.
class LogMonitorNode {
  final String name;
  final String detail;
  final IconData icon;
  final List<LogMonitorNode> children;

  const LogMonitorNode(
    this.name,
    this.detail,
    this.icon, [
    this.children = const [],
  ]);
}

/// The features System Logs watches, grouped the way the log lanes work.
LogMonitorNode buildLogMonitoringTree() {
  return const LogMonitorNode(
    'System Logs',
    'CubicLM diagnostics console',
    Icons.monitor_heart_outlined,
    [
      LogMonitorNode(
        'CubicAgent Workspace',
        'Agent lane · run + tool failures',
        Icons.smart_toy_outlined,
        [
          LogMonitorNode('Tool execution',
              'Environment issues the model cannot fix', Icons.build_outlined),
          LogMonitorNode('Project import / export',
              'SAF copy, caps, ZIP errors', Icons.folder_open_outlined),
          LogMonitorNode('Preview & file watcher',
              'Loopback server, hot reload', Icons.preview_outlined),
        ],
      ),
      LogMonitorNode('Terminal & Sandbox',
          'Terminal lane · PTY, PRoot, run_command', Icons.terminal_outlined),
      LogMonitorNode('Runtime & Toolchains',
          'Runtime lane · installs, extraction, usrmerge', Icons.handyman_outlined),
      LogMonitorNode('Chat & Cloud',
          'Cloud lane · providers, MCP, attachments', Icons.cloud_outlined),
      LogMonitorNode('Models & Inference',
          'Model lane · GGUF / LiteRT, OOM, loading', Icons.memory_outlined),
      LogMonitorNode('Documents',
          'System lane · PDF, OCR, conversion', Icons.description_outlined),
      LogMonitorNode('App & System',
          'System lane · crashes, ANR, updates, exports', Icons.phone_android_outlined),
    ],
  );
}

class _FlatNode {
  final LogMonitorNode node;
  final int depth;
  final bool isLast;
  const _FlatNode(this.node, this.depth, this.isLast);
}

/// Expandable, animated tree. Self-contained (no GetX) for easy testing.
class LogMonitoringTree extends StatefulWidget {
  const LogMonitoringTree({super.key});

  @override
  State<LogMonitoringTree> createState() => _LogMonitoringTreeState();
}

class _LogMonitoringTreeState extends State<LogMonitoringTree>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  )..forward();

  final Set<String> _expanded = {'System Logs'};

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<_FlatNode> _visibleNodes() {
    final flat = <_FlatNode>[];
    void walk(LogMonitorNode node, int depth, bool isLast) {
      flat.add(_FlatNode(node, depth, isLast));
      if (node.children.isEmpty) return;
      if (depth == 0 || _expanded.contains(node.name)) {
        for (var i = 0; i < node.children.length; i++) {
          walk(node.children[i], depth + 1, i == node.children.length - 1);
        }
      }
    }

    walk(buildLogMonitoringTree(), 0, true);
    return flat;
  }

  @override
  Widget build(BuildContext context) {
    final nodes = _visibleNodes();
    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: nodes.length,
      itemBuilder: (context, index) {
        final flat = nodes[index];
        final node = flat.node;
        final start = (index * 0.06).clamp(0.0, 0.55);
        final animation = CurvedAnimation(
          parent: _controller,
          curve: Interval(start, (start + 0.45).clamp(0.0, 1.0),
              curve: Curves.easeOutCubic),
        );
        final isRoot = flat.depth == 0;
        final expandable = node.children.isNotEmpty;
        final expanded = _expanded.contains(node.name);

        final row = InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: expandable && !isRoot
              ? () => setState(() {
                    expanded
                        ? _expanded.remove(node.name)
                        : _expanded.add(node.name);
                  })
              : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SizedBox(width: flat.depth * 14.0),
                if (flat.depth > 0)
                  CustomPaint(
                    size: const Size(18, 26),
                    painter: _TreeLinePainter(
                      isLast: flat.isLast,
                      color: Theme.of(context)
                          .hintColor
                          .withValues(alpha: 0.45),
                    ),
                  ),
                Icon(node.icon,
                    size: isRoot ? 20 : 16,
                    color: isRoot
                        ? Theme.of(context).colorScheme.primary
                        : Theme.of(context).hintColor),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        node.name,
                        style: TextStyle(
                          fontSize: isRoot ? 14 : 12.5,
                          fontWeight:
                              isRoot ? FontWeight.w800 : FontWeight.w600,
                        ),
                      ),
                      Text(
                        node.detail,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: Theme.of(context).hintColor,
                        ),
                      ),
                    ],
                  ),
                ),
                if (expandable && !isRoot)
                  Icon(
                    expanded
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    size: 18,
                    color: Theme.of(context).hintColor,
                  ),
              ],
            ),
          ),
        );

        return FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(-0.06, 0),
              end: Offset.zero,
            ).animate(animation),
            child: row,
          ),
        );
      },
    );
  }
}

/// Vertical + elbow connector, GitHub file-tree style.
class _TreeLinePainter extends CustomPainter {
  final bool isLast;
  final Color color;

  const _TreeLinePainter({required this.isLast, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;
    const x = 7.0;
    final midY = size.height / 2;
    canvas.drawLine(
        const Offset(x, 0), Offset(x, isLast ? midY : size.height), paint);
    canvas.drawLine(Offset(x, midY), Offset(size.width - 2, midY), paint);
  }

  @override
  bool shouldRepaint(_TreeLinePainter oldDelegate) =>
      oldDelegate.isLast != isLast || oldDelegate.color != color;
}

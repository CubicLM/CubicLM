import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:lucide_icons/lucide_icons.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../controllers/agent_controller.dart';
import '../../services/agent_workspace.dart';
import '../../services/deploy_service.dart';
import '../../theme/design_tokens.dart';

AgentController get _c => Get.find<AgentController>();

/// Deploy / share / GitHub export sheets.
void showDeploySheet(BuildContext context) {
  final p = _c.project.value;
  if (p == null) return;
  final files = _c.files;
  if (files.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
          content: Text('Build the project first before deploying.')),
    );
    return;
  }
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (ctx) {
      final tokenCtrl = TextEditingController();
      String provider = 'vercel';
      bool deploying = false;
      return StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Deploy "${p.name}"',
                    style: appFont(
                        fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                Row(children: [
                  ChoiceChip(
                    label: const Text('Vercel'),
                    selected: provider == 'vercel',
                    onSelected: (_) => setSheet(() => provider = 'vercel'),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Netlify'),
                    selected: provider == 'netlify',
                    onSelected: (_) => setSheet(() => provider = 'netlify'),
                  ),
                ]),
                const SizedBox(height: 12),
                TextField(
                  controller: tokenCtrl,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: provider == 'vercel'
                        ? 'Vercel API Token'
                        : 'Netlify Personal Access Token',
                    isDense: true,
                    prefixIcon: const Icon(LucideIcons.key, size: 18),
                  ),
                ),
                const SizedBox(height: 16),
                if (deploying) const LinearProgressIndicator(minHeight: 2),
                const SizedBox(height: 12),
                Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: deploying
                        ? null
                        : () async {
                            if (tokenCtrl.text.trim().isEmpty) return;
                            setSheet(() => deploying = true);
                            try {
                              // Read file contents from workspace.
                              final ws = Get.find<AgentWorkspaceService>();
                              final fileMap = <String, String>{};
                              for (final f in files) {
                                final content = await ws.readFile(p.id, f);
                                if (content != null) fileMap[f] = content;
                              }
                              if (fileMap.isEmpty) {
                                throw Exception(
                                    'No files to deploy. Build the project first.');
                              }
                              final result =
                                  await Get.find<DeployService>().deploy(
                                provider: provider,
                                token: tokenCtrl.text.trim(),
                                projectName: p.name,
                                files: fileMap,
                              );
                              if (ctx.mounted) Navigator.pop(ctx);
                              // Show success URL.
                              Get.dialog(AlertDialog(
                                title: Text('Deployed to $provider!'),
                                content: SelectableText(result.url,
                                    style: GoogleFonts.firaCode(fontSize: 13)),
                                actions: [
                                  FilledButton(
                                    onPressed: () => Get.back(),
                                    child: const Text('OK'),
                                  ),
                                ],
                              ));
                            } catch (e) {
                              setSheet(() => deploying = false);
                              if (ctx.mounted) {
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  SnackBar(content: Text('Deploy failed: $e')),
                                );
                              }
                            }
                          },
                    icon: const Icon(LucideIcons.upload, size: 18),
                    label: const Text('Deploy'),
                  ),
                ]),
              ],
            ),
          ),
        ),
      );
    },
  );
}


/// Honest share: build the project ZIP and open the system share
/// sheet (Drive, chat apps, email…). No fake hosted link, no
/// database — the file itself is the shareable artifact.
void shareProjectLink(BuildContext context) async {
  final p = _c.project.value;
  if (p == null) return;
  try {
    final built = await _c.buildProjectZip();
    if (built == null) return;
    final tmpDir = await getTemporaryDirectory();
    final out = File('${tmpDir.path}/${built.fileName}');
    await out.writeAsBytes(built.bytes, flush: true);
    await Share.shareXFiles([XFile(out.path, mimeType: 'application/zip')],
        subject: '${p.name} (CubicWeb project)');
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Share failed: $e')),
      );
    }
  }
}

/// Push the project to a NEW GitHub repo via the REST API.
/// Transactional-ish: repo is created first, every file PUT is
/// checked, and the first failure aborts with the repo name so the
/// user can delete the partial repo or re-run into it. Token stays
/// in the dialog only (never persisted).
void exportToGitHub(BuildContext context) async {
  final p = _c.project.value;
  if (p == null) return;
  final tokenCtrl = TextEditingController();
  final repoCtrl = TextEditingController(
      text: p.name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '-'));
  final ok = await Get.dialog<bool>(AlertDialog(
    title: const Text('Export to GitHub'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
            'Creates a new public repo and uploads every project file. '
            'Use a fine-grained token with Contents + Administration write.',
            style: TextStyle(fontSize: 12)),
        const SizedBox(height: 12),
        TextField(
          controller: tokenCtrl,
          obscureText: true,
          decoration: const InputDecoration(
            labelText: 'GitHub Personal Access Token',
            isDense: true,
            prefixIcon: Icon(LucideIcons.key, size: 18),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: repoCtrl,
          decoration: const InputDecoration(
            labelText: 'Repository name',
            isDense: true,
          ),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Get.back(result: false),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () => Get.back(result: true),
        child: const Text('Export'),
      ),
    ],
  ));
  final token = tokenCtrl.text.trim();
  final repoName = repoCtrl.text.trim();
  Future.delayed(const Duration(milliseconds: 400), tokenCtrl.dispose);
  Future.delayed(const Duration(milliseconds: 400), repoCtrl.dispose);
  if (ok != true || token.isEmpty || repoName.isEmpty) return;
  try {
    final ws = Get.find<AgentWorkspaceService>();
    final files = await ws.listFiles(p.id);
    final fileMap = <String, String>{};
    for (final f in files) {
      final content = await ws.readFile(p.id, f);
      if (content != null) fileMap[f] = content;
    }
    if (fileMap.isEmpty) throw Exception('No files to export yet.');
    final headers = {
      'Authorization': 'Bearer $token',
      'Accept': 'application/vnd.github+json',
      'X-GitHub-Api-Version': '2022-11-28',
    };
    // 1) Create repo.
    final createRes = await http.post(
      Uri.parse('https://api.github.com/user/repos'),
      headers: headers,
      body: jsonEncode({'name': repoName, 'auto_init': false}),
    );
    if (createRes.statusCode != 201) {
      final msg = createRes.body.length > 200
          ? '${createRes.body.substring(0, 200)}…'
          : createRes.body;
      throw Exception(
          'GitHub repo creation failed (${createRes.statusCode}): $msg');
    }
    // 2) Upload files — any failure aborts loudly (partial repo).
    var done = 0;
    for (final e in fileMap.entries) {
      final put = await http.put(
        Uri.parse(
            'https://api.github.com/repos/$repoName/contents/${Uri.encodeComponent(e.key)}'),
        headers: headers,
        body: jsonEncode({
          'message': 'Add ${e.key}',
          'content': base64Encode(utf8.encode(e.value)),
        }),
      );
      if (put.statusCode != 201 && put.statusCode != 200) {
        throw Exception(
            'Upload failed at "${e.key}" (${put.statusCode}) after $done file(s). '
            'Repo github.com/$repoName is partial — delete it or fix and re-export into it.');
      }
      done++;
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Exported to github.com/$repoName')),
      );
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('GitHub export failed: $e')),
      );
    }
  }
}

/// Short label for the builder composer model pill (mirrors chat).

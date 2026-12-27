part of '../cubic_repo_graph_view.dart';

// ── AI explain / fix sheet (uses the app-global model switcher) ──────────

/// Calls the user's configured model (cloud or loaded local model), the
/// same path the AI Text Detector uses.
Future<String> _rgAskModel({
  required String system,
  required String prompt,
}) async {
  final settings = Get.find<SettingsController>();
  final cloud = settings.inferenceMode.value == 'cloud';
  if (cloud) {
    final cs = Get.find<CloudService>();
    if (!cs.isConfigured) {
      throw Exception('Cloud mode is on but no provider is configured. Tap the model name to switch.');
    }
    final out = await cs.sendMessage(
      messages: [
        {'role': 'system', 'content': system},
        {'role': 'user', 'content': prompt},
      ],
      maxTokens: 1800,
      temperature: 0.4,
      includeTools: false,
    );
    final text = out.trim();
    if (text.isEmpty) throw Exception('The cloud model returned nothing.');
    return text;
  }
  final inf = Get.find<InferenceService>();
  if (!inf.isModelLoaded.value) {
    throw Exception(
        'No local model is loaded. Load one in Models or tap the model name to switch to cloud.');
  }
  final out = await inf.generate(
    prompt: prompt,
    systemPrompt: system,
    source: 'repo_graph',
    temperatureOverride: 0.4,
    maxTokensOverride: 1800,
  );
  final text = out.trim();
  if (text.isEmpty || text.startsWith('ERROR:')) {
    throw Exception(
        text.isEmpty ? 'The model returned nothing.' : text);
  }
  return text;
}

class RgAiSheet extends StatefulWidget {
  final RgProjectData project;
  final String? filePath;
  final RgSecurityIssue? issue;

  const RgAiSheet({
    super.key,
    required this.project,
    this.filePath,
    this.issue,
  }) : assert(filePath != null || issue != null,
            'Provide either a filePath (explain) or an issue (fix)');

  @override
  State<RgAiSheet> createState() => _RgAiSheetState();
}

class _RgAiSheetState extends State<RgAiSheet> {
  late final TextEditingController _questionCtrl;
  bool _busy = false;
  String? _answer;
  String? _error;

  bool get _fixMode => widget.issue != null;

  @override
  void initState() {
    super.initState();
    _questionCtrl = TextEditingController(
      text: _fixMode
          ? 'How should I fix this securely? Show the minimal change and what to rotate.'
          : '',
    );
  }

  @override
  void dispose() {
    _questionCtrl.dispose();
    super.dispose();
  }

  Future<void> _ask() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final RgAiPrompt prompt;
      if (_fixMode) {
        prompt = RgAiContext.fixIssue(widget.project, widget.issue!);
      } else {
        prompt = RgAiContext.explainFile(
          widget.project,
          widget.filePath!,
          question: _questionCtrl.text,
        );
      }
      final answer = await _rgAskModel(
        system: prompt.system,
        prompt: prompt.user,
      );
      if (!mounted) return;
      setState(() {
        _answer = rgStripThinkTags(answer);
        _busy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final file = widget.filePath == null
        ? widget.project.fileByPath(widget.issue?.file ?? '')
        : widget.project.fileByPath(widget.filePath!);
    return Container(
      constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.92),
      decoration: BoxDecoration(
        color: isDark ? Dt.cardDark : Dt.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        border: Border.all(color: Dt.hairline),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: Dt.accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(LucideIcons.sparkles,
                        size: 17, color: Dt.accent),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _fixMode ? 'Ask AI to fix' : 'Explain with AI',
                          style: appFont(
                              fontWeight: FontWeight.w800, fontSize: 15.5),
                        ),
                        Text(
                          _fixMode
                              ? '${widget.issue!.secretType} · ${widget.issue!.file}'
                              : (file?.path ?? widget.filePath ?? ''),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: appFont(
                              fontSize: 11, color: Dt.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(LucideIcons.x, size: 18),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _engineStrip(context),
              const SizedBox(height: 10),
              Text(
                _fixMode
                    ? 'The model receives the repo summary, this file (secrets masked) and the finding. Its answer is a suggestion — review before applying.'
                    : 'The model receives the full repo tree summary, this file (secrets masked), its imports/used-by and any findings in it.',
                style: appFont(
                    fontSize: 11, color: Dt.textPlaceholder, height: 1.35),
              ),
              const SizedBox(height: 10),
              Text(
                _fixMode ? 'FIX INSTRUCTION' : 'YOUR QUESTION (OPTIONAL)',
                style: appFont(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                    color: Dt.textSecondary),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _questionCtrl,
                minLines: 2,
                maxLines: 4,
                style: appFont(fontSize: 13, height: 1.35),
                decoration: InputDecoration(
                  hintText: _fixMode
                      ? 'How should I fix this securely?'
                      : 'e.g. Explain this file in Bangla simply, step by step…',
                  hintStyle:
                      appFont(fontSize: 12, color: Dt.textPlaceholder),
                  filled: true,
                  fillColor: isDark ? Dt.pillMutedDark : Dt.pillMuted,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: Dt.hairline),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: Dt.hairline),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _busy ? null : _ask,
                  icon: _busy
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(LucideIcons.sparkles, size: 15),
                  label: Text(
                    _busy
                        ? 'Thinking…'
                        : (_answer == null
                            ? 'Ask AI'
                            : 'Ask again'),
                    style: appFont(
                        fontWeight: FontWeight.w700, color: Colors.white),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Dt.accent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.red.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                        color: Colors.red.withValues(alpha: 0.35)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(LucideIcons.alertTriangle,
                          size: 15, color: Colors.redAccent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(_error!,
                            style: appFont(
                                fontSize: 12,
                                height: 1.35,
                                color: Colors.redAccent)),
                      ),
                    ],
                  ),
                ),
              ],
              if (_answer != null) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(LucideIcons.messageSquare,
                        size: 14, color: Dt.accent),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text('AI ANSWER',
                          style: appFont(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.7,
                              color: Dt.textSecondary)),
                    ),
                    TextButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(
                            ClipboardData(text: _answer!));
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                  content: Text('AI answer copied.')));
                        }
                      },
                      icon: const Icon(LucideIcons.copy, size: 13),
                      label: const Text('Copy'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark ? Dt.pillMutedDark : Dt.pillMuted,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Dt.hairline),
                  ),
                  child: SelectableText(
                    _answer!,
                    style: appFont(fontSize: 12.5, height: 1.5),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// Global-model strip, same pattern as the AI Text Detector screen.
  Widget _engineStrip(BuildContext context) {
    try {
      final s = Get.find<SettingsController>();
      return Obx(() {
        final cloud = s.inferenceMode.value == 'cloud';
        String name;
        bool ready;
        if (cloud) {
          ready = Get.isRegistered<CloudService>() &&
              Get.find<CloudService>().isConfigured;
          name = 'Cloud model';
          if (Get.isRegistered<CloudModelController>()) {
            final cm = Get.find<CloudModelController>();
            final m = cm.activeModelFor(cm.activeProvider);
            if (m.isNotEmpty) name = m;
          }
        } else {
          ready = Get.isRegistered<InferenceService>() &&
              Get.find<InferenceService>().isModelLoaded.value;
          name = Get.isRegistered<InferenceService>()
              ? Get.find<InferenceService>().loadedModelName.value
              : '';
          if (name.isEmpty) name = 'Local model';
        }
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: isDark ? Dt.pillMutedDark : Dt.pillMuted,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              Icon(cloud ? LucideIcons.cloud : LucideIcons.cpu,
                  size: 15, color: Dt.accent),
              const SizedBox(width: 8),
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: ready
                      ? const Color(0xFF34D399)
                      : Colors.orangeAccent,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: InkWell(
                  onTap: () => showModelSwitcherSheet(context),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            ready
                                ? name
                                : (cloud
                                    ? 'Cloud not configured — tap to switch'
                                    : 'No local model loaded — tap to switch'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: appFont(
                                fontSize: 11.5, fontWeight: FontWeight.w700),
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(LucideIcons.chevronDown,
                            size: 14, color: Dt.textPlaceholder),
                      ],
                    ),
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: cloud
                      ? Dt.accent.withValues(alpha: 0.14)
                      : Dt.hairline.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(cloud ? 'CLOUD' : 'LOCAL',
                    style: appFont(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                        color:
                            cloud ? Dt.accent : Dt.textPlaceholder)),
              ),
              if (!ready) ...[
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () => showModelSwitcherSheet(context),
                  style: FilledButton.styleFrom(
                    backgroundColor: Dt.accent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 6),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                    textStyle: appFont(
                        fontSize: 11, fontWeight: FontWeight.w700),
                  ),
                  child: const Text('Switch model'),
                ),
              ],
            ],
          ),
        );
      });
    } catch (_) {
      return const SizedBox.shrink();
    }
  }
}

void rgOpenAiSheet(
  BuildContext context, {
  required RgProjectData project,
  String? filePath,
  RgSecurityIssue? issue,
}) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) =>
        RgAiSheet(project: project, filePath: filePath, issue: issue),
  );
}

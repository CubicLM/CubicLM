/// CubicWeb Builder — editor host (cached load future, Save/
/// Unsaved state wiring into FileEditorCard).
part of 'agent_ide_view.dart';

extension _AgentIdeFileEditorHost on _AgentIdeViewState {
  Widget _fileEditor(BuildContext context, bool isDark, String path) {
    if (c.streamingActive.value && c.streamingFiles.containsKey(path)) {
      return StreamingFileCard(
          path: path, isDark: isDark, themeId: c.codeTheme.value);
    }
    // Cache the load future per path+revision: Obx builders re-run on
    // unrelated rebuilds (keyboard insets!), and a fresh future would
    // reset this FutureBuilder to its spinner, disposing the editor
    // (and its text focus) mid-typing.
    final cacheKey = '$path@${c.revision.value}';
    if (_editorFutureKey != cacheKey) {
      _editorFutureKey = cacheKey;
      _editorFuture = c.readFile(path);
    }
    return FutureBuilder<String?>(
      key: ValueKey('editor-$path-${c.revision.value}'),
      future: _editorFuture,
      builder: (_, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Center(
                child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))),
          );
        }
        final content = snap.data ?? '';
        return Column(
          children: [
            Expanded(
              child: FileEditorCard(
                key: ValueKey('card-$path'),
                path: path,
                // Minified AI/template output is re-indented for readability;
                // save writes back what the user sees.
                initial: prettyCode(content, path),
                isDark: isDark,
                fillHeight: true,
                wordWrap: c.wordWrap.value,
                themeId: c.codeTheme.value,
              ),
            ),
            _connectionsBar(context, isDark, path, content),
          ],
        );
      },
    );
  }
}

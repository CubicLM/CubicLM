part of '../../text_processing_toolkit_service.dart';

/// Git Cheatsheet — tool implementation (git-cheatsheet).

TptResult _tptGitCheatsheetTool(Map<String, dynamic> v) {
  return _tptCheatsheet(
    title: 'GIT CHEATSHEET',
    query: _s(v, 'search'),
    rows: _tptGitCheatsheet,
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsGitCheatsheet() => [
        _txt('search', 'Search commands'),
      ];

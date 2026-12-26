part of '../../text_processing_toolkit_service.dart';

/// Tailwind Cheatsheet — tool implementation (tailwind-cheatsheet).

TptResult _tptTailwindCheatsheetTool(Map<String, dynamic> v) {
  return _tptCheatsheet(
    title: 'TAILWIND CSS CHEATSHEET',
    query: _s(v, 'search'),
    rows: _tptTailwindCheatsheet,
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsTailwindCheatsheet() => [
        _txt('search', 'Search utility classes', def: ''),
      ];

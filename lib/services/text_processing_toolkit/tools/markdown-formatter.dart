part of '../../text_processing_toolkit_service.dart';

/// Markdown Formatter — tool implementation (markdown-formatter).

TptResult _tptMarkdownFormatterTool(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final mode = _s(v, 'mode', 'md2html');
  final out = mode == 'html2md' ? _tptHtmlToMarkdown(input) : _tptMarkdownToHtml(input);
  return TptResult(
    output: out,
    detail: mode == 'html2md' ? 'Converted HTML to Markdown.' : 'Converted Markdown to HTML.',
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsMarkdownFormatter() => [
        _mult('input', 'Input',
            def: '# Hello\n\nThis is **markdown** with `code`.'),
        _choice('mode', 'Mode', 'md2html|html2md', def: 'md2html'),
      ];

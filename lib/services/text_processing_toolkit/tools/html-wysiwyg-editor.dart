part of '../../text_processing_toolkit_service.dart';

/// HTML WYSIWYG Editor — tool implementation (html-wysiwyg-editor).

TptResult _specialHtmlEditor(Map<String, dynamic> v) {
  final html = _s(v, 'input');
  if (html.trim().isEmpty) {
    return const TptResult(
      output: '',
      detail: 'HTML editor is empty.',
    );
  }
  final plain = _stripHtmlTags(html);
  return TptResult(
    output: html,
    detail: 'HTML document (${utf8.encode(html).length} bytes); extracted text: ${plain.runes.length} characters.',
    meta: {'text': plain, 'characters': plain.runes.length},
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsHtmlWysiwygEditor() => [];

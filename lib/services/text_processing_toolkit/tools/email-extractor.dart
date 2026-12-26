part of '../../text_processing_toolkit_service.dart';

/// Email Extractor — tool implementation (email-extractor).

TptResult _tptEmailExtractorTool(Map<String, dynamic> v) =>
    _tptExtractor('email-extractor', v);

/// Declarative fields for this tool.
List<TptField> _tptFieldsEmailExtractor() => [
        _mult('input', 'Input',
            def: 'Contact hello@example.com or Sales@foo.co.uk for details.'),
        _bool('unique', 'Unique only', def: true),
      ];

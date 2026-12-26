part of '../../text_processing_toolkit_service.dart';

/// Phone Extractor — tool implementation (phone-extractor).

TptResult _tptPhoneExtractorTool(Map<String, dynamic> v) =>
    _tptExtractor('phone-extractor', v);

/// Declarative fields for this tool.
List<TptField> _tptFieldsPhoneExtractor() => [
        _mult('input', 'Input',
            def: 'Call +1 (415) 555-2671 or +44 20 7946 0958. Office: 555-1234.'),
        _bool('unique', 'Unique only', def: true),
      ];

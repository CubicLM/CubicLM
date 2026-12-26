part of '../../text_processing_toolkit_service.dart';

/// URL Extractor — tool implementation (url-extractor).

TptResult _tptUrlExtractorTool(Map<String, dynamic> v) =>
    _tptExtractor('url-extractor', v);

/// Declarative fields for this tool.
List<TptField> _tptFieldsUrlExtractor() => [
        _mult('input', 'Input',
            def:
                'Visit https://example.com/page and http://test.org/a?x=1. Also www.cubiclm.app.'),
        _bool('unique', 'Unique only', def: true),
      ];

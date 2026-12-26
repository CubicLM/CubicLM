part of '../../text_processing_toolkit_service.dart';

/// Hashtag Extractor — tool implementation (hashtag-extractor).

TptResult _tptHashtagExtractorTool(Map<String, dynamic> v) =>
    _tptExtractor('hashtag-extractor', v);

/// Declarative fields for this tool.
List<TptField> _tptFieldsHashtagExtractor() => [
        _mult('input', 'Input',
            def: 'Loving the #weekend vibes! #travel #food #weekend'),
        _bool('unique', 'Unique only', def: true),
      ];

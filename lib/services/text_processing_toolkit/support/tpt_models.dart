part of '../../text_processing_toolkit_service.dart';

/// Declarative input kinds rendered by the generic Toolkit workbench.
enum TptFieldKind { text, multiline, number, choice, toggle, color, file }

/// How a tool is presented. Most tools use the generic declarative workbench;
/// a handful of interactive tools have dedicated native screens.
enum TptPresentation {
  generic,
  chronometer,
  camera,
  textEditor,
  scratchpad,
  pixelPicker,
  htmlEditor,
  graph,
  sciCalc,
  regexPlayground,
  emojiPicker,
  paletteCollection,
}

/// One choice inside a [TptFieldKind.choice] field.
class TptChoice {
  final String value;
  final String label;
  const TptChoice(this.value, [String? label]) : label = label ?? value;
}

/// Declarative field definition for a TextProcessing Toolkit tool.
class TptField {
  final String key;
  final String label;
  final TptFieldKind kind;
  final Object? defaultValue;
  final List<TptChoice> choices;
  final String? hint;
  final bool required;
  final num? min;
  final num? max;
  final int? rows;
  final bool imageOnly;
  final bool multiple;

  const TptField({
    required this.key,
    required this.label,
    required this.kind,
    this.defaultValue,
    this.choices = const [],
    this.hint,
    this.required = false,
    this.min,
    this.max,
    this.rows,
    this.imageOnly = false,
    this.multiple = false,
  });
}

/// A tool catalog entry.
class TptTool {
  final String slug;
  final String name;
  final String tagline;
  final String category;
  final List<String> keywords;
  final List<TptField> fields;
  final TptPresentation presentation;

  const TptTool({
    required this.slug,
    required this.name,
    required this.tagline,
    required this.category,
    required this.keywords,
    required this.fields,
    required this.presentation,
  });
}

/// Downloadable output produced by a tool (image, zip, PDF, SVG...).
class TptArtifact {
  final String name;
  final Uint8List bytes;
  final String mime;
  const TptArtifact({required this.name, required this.bytes, required this.mime});
}

/// Preview payload rendered below/above the text output.
class TptPreview {
  /// image | swatches | gradient | graph | table | text
  final String kind;
  final Uint8List? imageBytes;
  final List<String> colors;
  final Map<String, dynamic> data;
  const TptPreview({
    required this.kind,
    this.imageBytes,
    this.colors = const [],
    this.data = const {},
  });
}

/// Result of executing a tool.
class TptResult {
  final String output;
  final String? detail;
  final String? error;
  final TptPreview? preview;
  final List<TptArtifact> artifacts;
  final Map<String, dynamic> meta;

  const TptResult({
    this.output = '',
    this.detail,
    this.error,
    this.preview,
    this.artifacts = const [],
    this.meta = const {},
  });

  bool get ok => error == null;
}

/// A file chosen in the workbench and handed to the engine.
class TptFileData {
  final String name;
  final Uint8List bytes;
  const TptFileData({required this.name, required this.bytes});
}

/// Runtime data loaded from bundled assets (BIP39 wordlists, OUI registry).
class TptRuntimeData {
  final Map<String, List<String>> wordlists;
  final Map<String, String> oui;

  const TptRuntimeData({required this.wordlists, required this.oui});

  static TptRuntimeData? _cache;

  static Future<TptRuntimeData> load() async {
    if (_cache != null) return _cache!;
    final wordsJson = await rootBundle.loadString('assets/tpt/bip39.json');
    final decoded = jsonDecode(wordsJson) as Map<String, dynamic>;
    final words = <String, List<String>>{
      for (final e in decoded.entries)
        e.key: (e.value as List).cast<String>(),
    };
    var oui = <String, String>{};
    try {
      final data = await rootBundle.load('assets/tpt/oui.json.gz');
      final raw = const GZipDecoder().decodeBytes(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
      final map = jsonDecode(utf8.decode(raw)) as Map<String, dynamic>;
      oui = map.map((k, v) => MapEntry(k, v.toString()));
    } catch (_) {
      // OUI registry is optional at runtime; lookup degrades to built-ins.
    }
    final runtime = TptRuntimeData(wordlists: words, oui: oui);
    _cache = runtime;
    return runtime;
  }

  static TptRuntimeData get fallback =>
      const TptRuntimeData(wordlists: {}, oui: {});
}

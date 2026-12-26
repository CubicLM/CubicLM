part of '../../text_processing_toolkit_service.dart';

TptField _txt(String key, String label,
        {String def = '', String? hint}) =>
    TptField(
        key: key,
        label: label,
        kind: TptFieldKind.text,
        defaultValue: def,
        hint: hint);

TptField _mult(String key, String label,
        {String def = '', int rows = 6, String? hint}) =>
    TptField(
        key: key,
        label: label,
        kind: TptFieldKind.multiline,
        defaultValue: def,
        rows: rows,
        hint: hint);

TptField _num(String key, String label,
        {num def = 0, num? min, num? max, String? hint}) =>
    TptField(
        key: key,
        label: label,
        kind: TptFieldKind.number,
        defaultValue: def,
        min: min,
        max: max,
        hint: hint);

TptField _bool(String key, String label, {bool def = false}) =>
    TptField(
        key: key,
        label: label,
        kind: TptFieldKind.toggle,
        defaultValue: def);

TptField _col(String key, String label, {String def = '#000000'}) =>
    TptField(
        key: key,
        label: label,
        kind: TptFieldKind.color,
        defaultValue: def);

TptField _file(String key, String label,
        {bool imageOnly = false, bool multiple = false}) =>
    TptField(
        key: key,
        label: label,
        kind: TptFieldKind.file,
        imageOnly: imageOnly,
        multiple: multiple);

List<TptChoice> _opts(String values) => values
    .split('|')
    .where((v) => v.isNotEmpty)
    .map((v) => TptChoice(v))
    .toList(growable: false);

TptField _choice(String key, String label, String values,
        {String? def}) =>
    TptField(
      key: key,
      label: label,
      kind: TptFieldKind.choice,
      defaultValue: def ?? values.split('|').first,
      choices: _opts(values),
    );

/// Declarative workbench fields for every one of the 165 tools.
List<TptField> tptFieldsFor(String slug) {
  switch (slug) {
    // ── Core Tools ─────────────────────────────────────────────────────
    case 'text-tracker-remover':
      return _tptFieldsTextTrackerRemover();
    case 'text-repeater':
      return _tptFieldsTextRepeater();
    case 'symbol-tracker-multiplier':
      return _tptFieldsSymbolTrackerMultiplier();
    case 'symbol-filter-remove':
      return _tptFieldsSymbolFilterRemove();
    case 'global-text-formatter':
      return _tptFieldsGlobalTextFormatter();

    // ── Text Utilities ─────────────────────────────────────────────────
    case 'case-converter':
      return _tptFieldsCaseConverter();
    case 'smart-replace':
      return _tptFieldsSmartReplace();
    case 'whitespace-cleaner':
      return _tptFieldsWhitespaceCleaner();
    case 'duplicate-remover':
      return _tptFieldsDuplicateRemover();
    case 'line-tools':
      return _tptFieldsLineTools();
    case 'text-compare':
      return _tptFieldsTextCompare();
    case 'find-replace':
      return _tptFieldsFindReplace();
    case 'remove-duplicate-lines':
      return _tptFieldsRemoveDuplicateLines();
    case 'reverse-text':
      return _tptFieldsReverseText();
    case 'sort-lines':
      return _tptFieldsSortLines();
    case 'text-statistics':
      return _tptFieldsTextStatistics();
    case 'word-frequency':
      return _tptFieldsWordFrequency();
    case 'word-wrap':
      return _tptFieldsWordWrap();
    case 'line-numbering':
      return _tptFieldsLineNumbering();
    case 'indent-tool':
      return _tptFieldsIndentTool();
    case 'prefix-suffix':
      return _tptFieldsPrefixSuffix();
    case 'string-obfuscator':
      return _tptFieldsStringObfuscator();
    case 'numeronym-generator':
      return _tptFieldsNumeronymGenerator();
    case 'regex-cheatsheet':
      return _tptFieldsRegexCheatsheet();
    case 'list-converter':
      return _tptFieldsListConverter();
    case 'selective-text-replacer':
      return _tptFieldsSelectiveTextReplacer();
    case 'text-editor':
      return _tptFieldsTextEditor();
    case 'font-explorer':
      return _tptFieldsFontExplorer();
    case 'glyph-browser':
      return _tptFieldsGlyphBrowser();
    case 'line-height-calc':
      return _tptFieldsLineHeightCalc();
    case 'paper-sizes':
      return _tptFieldsPaperSizes();
    case 'px-to-rem':
      return _tptFieldsPxToRem();
    case 'typography-calc':
      return _tptFieldsTypographyCalc();
    case 'text-scratchpad':
      return _tptFieldsTextScratchpad();

    // ── Extractors ─────────────────────────────────────────────────────
    case 'url-extractor':
      return _tptFieldsUrlExtractor();
    case 'email-extractor':
      return _tptFieldsEmailExtractor();
    case 'phone-extractor':
      return _tptFieldsPhoneExtractor();
    case 'hashtag-extractor':
      return _tptFieldsHashtagExtractor();
    case 'pattern-extractor':
      return _tptFieldsPatternExtractor();

    // ── Crypto & Security ──────────────────────────────────────────────
    case 'bcrypt':
      return _tptFieldsBcrypt();
    case 'encrypt-decrypt':
      return _tptFieldsEncryptDecrypt();
    case 'password-strength':
      return _tptFieldsPasswordStrength();
    case 'hmac-generator':
      return _tptFieldsHmacGenerator();
    case 'rsa-generator':
      return _tptFieldsRsaGenerator();
    case 'token-generator':
      return _tptFieldsTokenGenerator();
    case 'ulid-generator':
      return _tptFieldsUlidGenerator();
    case 'bip39-generator':
      return _tptFieldsBip39Generator();
    case 'otp-generator':
      return _tptFieldsOtpGenerator();
    case 'basic-auth':
      return _tptFieldsBasicAuth();
    case 'pdf-signature-checker':
      return _tptFieldsPdfSignatureChecker();

    // ── Converters ─────────────────────────────────────────────────────
    case 'roman-numeral':
      return _tptFieldsRomanNumeral();
    case 'base64-file':
      return _tptFieldsBase64File();
    case 'json-to-xml':
      return _tptFieldsJsonToXml();
    case 'xml-to-json':
      return _tptFieldsXmlToJson();
    case 'json-to-csv':
      return _tptFieldsJsonToCsv();
    case 'toml-converter':
      return _tptFieldsTomlConverter();
    case 'text-to-binary':
      return _tptFieldsTextToBinary();
    case 'text-to-unicode':
      return _tptFieldsTextToUnicode();
    case 'yaml-toml':
      return _tptFieldsYamlToml();
    case 'yaml-json':
      return _tptFieldsYamlJson();
    case 'doc-converter':
      return _tptFieldsDocConverter();

    // ── Web ────────────────────────────────────────────────────────────
    case 'device-info':
      return _tptFieldsDeviceInfo();
    case 'open-graph-gen':
      return _tptFieldsOpenGraphGen();
    case 'meta-tag-genny':
      return _tptFieldsMetaTagGenny();
    case 'keycode-info':
      return _tptFieldsKeycodeInfo();
    case 'user-agent-parser':
      return _tptFieldsUserAgentParser();
    case 'http-status-codes':
      return _tptFieldsHttpStatusCodes();
    case 'json-diff-viewer':
      return _tptFieldsJsonDiffViewer();
    case 'mime-types':
      return _tptFieldsMimeTypes();
    case 'html-wysiwyg-editor':
      return _tptFieldsHtmlWysiwygEditor();
    case 'safelink-decoder':
      return _tptFieldsSafelinkDecoder();
    case 'camera-recorder':
      return _tptFieldsCameraRecorder();

    // ── Images & Videos ────────────────────────────────────────────────
    case 'qr-code-gen':
      return _tptFieldsQrCodeGen();
    case 'wifi-qr-gen':
      return _tptFieldsWifiQrGen();
    case 'barcode-genny':
      return _tptFieldsBarcodeGenny();
    case 'svg-placeholder':
      return _tptFieldsSvgPlaceholder();
    case 'palette-genny':
      return _tptFieldsPaletteGenny();
    case 'background-remover':
      return _tptFieldsBackgroundRemover();
    case 'matte-generator':
      return _tptFieldsMatteGenerator();
    case 'scroll-generator':
      return _tptFieldsScrollGenerator();
    case 'social-cropper':
      return _tptFieldsSocialCropper();
    case 'watermarker':
      return _tptFieldsWatermarker();
    case 'colour-blindness-sim':
      return _tptFieldsColourBlindnessSim();
    case 'contrast-checker':
      return _tptFieldsContrastChecker();
    case 'gradient-genny':
      return _tptFieldsGradientGenny();
    case 'harmony-genny':
      return _tptFieldsHarmonyGenny();
    case 'palette-collection':
      return _tptFieldsPaletteCollection();
    case 'palette-extractor':
      return _tptFieldsPaletteExtractor();
    case 'pixel-picker':
      return _tptFieldsPixelPicker();
    case 'artwork-enhancer':
      return _tptFieldsArtworkEnhancer();
    case 'tailwind-shades':
      return _tptFieldsTailwindShades();
    case 'favicon-genny':
      return _tptFieldsFaviconGenny();
    case 'image-clipper':
      return _tptFieldsImageClipper();
    case 'image-converter':
      return _tptFieldsImageConverter();
    case 'image-splitter':
      return _tptFieldsImageSplitter();
    case 'image-tracer':
      return _tptFieldsImageTracer();
    case 'paste-image':
      return _tptFieldsPasteImage();
    case 'placeholder-genny':
      return _tptFieldsPlaceholderGenny();
    case 'svg-optimiser':
      return _tptFieldsSvgOptimiser();
    case 'imposer':
      return _tptFieldsImposer();
    case 'zine-imposer':
      return _tptFieldsZineImposer();
    case 'pdf-preflight':
      return _tptFieldsPdfPreflight();

    // ── Development ────────────────────────────────────────────────────
    case 'benchmark-builder':
      return _tptFieldsBenchmarkBuilder();
    case 'git-cheatsheet':
      return _tptFieldsGitCheatsheet();
    case 'port-generator':
      return _tptFieldsPortGenerator();
    case 'crontab-gen':
      return _tptFieldsCrontabGen();
    case 'chmod-calc':
      return _tptFieldsChmodCalc();
    case 'email-normalizer':
      return _tptFieldsEmailNormalizer();
    case 'tailwind-cheatsheet':
      return _tptFieldsTailwindCheatsheet();

    // ── Network ────────────────────────────────────────────────────────
    case 'ipv4-range-expander':
      return _tptFieldsIpv4RangeExpander();
    case 'ipv4-subnet-calc':
      return _tptFieldsIpv4SubnetCalc();
    case 'ipv4-converter':
      return _tptFieldsIpv4Converter();
    case 'ipv6-generator':
      return _tptFieldsIpv6Generator();
    case 'mac-lookup':
      return _tptFieldsMacLookup();
    case 'mac-generator':
      return _tptFieldsMacGenerator();

    // ── Math ───────────────────────────────────────────────────────────
    case 'math-evaluator':
      return _tptFieldsMathEvaluator();
    case 'percentage-calc':
      return _tptFieldsPercentageCalc();
    case 'eta-calculator':
      return _tptFieldsEtaCalculator();
    case 'algebra-calc':
      return _tptFieldsAlgebraCalc();
    case 'sci-calc':
      return _tptFieldsSciCalc();
    case 'temp-converter':
      return _tptFieldsTempConverter();
    case 'time-calc':
      return _tptFieldsTimeCalc();
    case 'unit-converter':
      return _tptFieldsUnitConverter();

    // ── Data ───────────────────────────────────────────────────────────
    case 'iban-validator':
      return _tptFieldsIbanValidator();
    case 'phone-formatter':
      return _tptFieldsPhoneFormatter();

    // ── Advanced ───────────────────────────────────────────────────────
    case 'invisible-char-detector':
      return _tptFieldsInvisibleCharDetector();
    case 'unicode-cleaner':
      return _tptFieldsUnicodeCleaner();
    case 'emoji-picker':
      return _tptFieldsEmojiPicker();
    case 'emoji-manager':
      return _tptFieldsEmojiManager();
    case 'ascii-banner':
      return _tptFieldsAsciiBanner();
    case 'char-frequency':
      return _tptFieldsCharFrequency();
    case 'cipher':
      return _tptFieldsCipher();
    case 'lorem-ipsum':
      return _tptFieldsLoremIpsum();
    case 'random-picker':
      return _tptFieldsRandomPicker();
    case 'unicode-inspector':
      return _tptFieldsUnicodeInspector();
    case 'regex-playground':
      return _tptFieldsRegexPlayground();

    // ── Dev Tools ─────────────────────────────────────────────────────
    case 'json-minify':
      return _tptFieldsJsonMinify();
    case 'docker-run-to-compose':
      return _tptFieldsDockerRunToCompose();
    case 'json-formatter':
      return _tptFieldsJsonFormatter();
    case 'html-cleaner':
      return _tptFieldsHtmlCleaner();
    case 'markdown-formatter':
      return _tptFieldsMarkdownFormatter();
    case 'slug-generator':
      return _tptFieldsSlugGenerator();
    case 'keyword-density':
      return _tptFieldsKeywordDensity();
    case 'base64-encode':
      return _tptFieldsBase64Encode();
    case 'hash-generator':
      return _tptFieldsHashGenerator();
    case 'hex-binary':
      return _tptFieldsHexBinary();
    case 'html-entities':
      return _tptFieldsHtmlEntities();
    case 'jwt-decoder':
      return _tptFieldsJwtDecoder();
    case 'morse-code':
      return _tptFieldsMorseCode();
    case 'nato-phonetic':
      return _tptFieldsNatoPhonetic();
    case 'shavian-transliterator':
      return _tptFieldsShavianTransliterator();
    case 'number-base':
      return _tptFieldsNumberBase();
    case 'password-generator':
      return _tptFieldsPasswordGenerator();
    case 'sql-formatter':
      return _tptFieldsSqlFormatter();
    case 'string-escape':
      return _tptFieldsStringEscape();
    case 'timestamp-converter':
      return _tptFieldsTimestampConverter();
    case 'url-encoder':
      return _tptFieldsUrlEncoder();
    case 'url-parser':
      return _tptFieldsUrlParser();
    case 'uuid-generator':
      return _tptFieldsUuidGenerator();
    case 'color-converter':
      return _tptFieldsColorConverter();
    case 'csv-json':
      return _tptFieldsCsvJson();
    case 'xml-formatter':
      return _tptFieldsXmlFormatter();
    case 'yaml-prettify':
      return _tptFieldsYamlPrettify();
    case 'graph-calc':
      return _tptFieldsGraphCalc();

    // ── Measurement special ──────────────────────────────────────────
    case 'chronometer':
      return _tptFieldsChronometer();
  }
  return const [
    TptField(key: 'input', label: 'Input', kind: TptFieldKind.multiline),
  ];
}

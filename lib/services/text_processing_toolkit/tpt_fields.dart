part of '../text_processing_toolkit_service.dart';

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
      return [
        _mult('input', 'Input', def: 'The quick brown fox jumps over the lazy dog.'),
        _txt('pattern', 'Word / pattern', def: 'quick'),
        _bool('regex', 'Regular expression'),
        _bool('ignoreCase', 'Ignore case', def: true),
        _bool('whole', 'Whole words only'),
        _bool('preserveSpacing', 'Preserve spacing'),
        _bool('smartCleanup', 'Smart whitespace cleanup'),
      ];
    case 'text-repeater':
      return [
        _txt('input', 'Text', def: 'ha'),
        _num('times', 'Times', def: 5, min: 0, max: 100000),
        _choice('mode', 'Mode', 'inline|line-by-line|paragraph'),
        _txt('sep', 'Separator', def: ' ', hint: r'Use \n or \t'),
        _bool('randomSep', 'Random separator case'),
        _txt('prefix', 'Prefix per copy'),
        _txt('suffix', 'Suffix per copy'),
        _bool('numbered', 'Number each copy'),
      ];
    case 'symbol-tracker-multiplier':
      return [
        _mult('input', 'Input',
            def: 'Hello!!! World??? Yes... (a+b)*c = \$9.99 #100% 🎉🎊'),
        _txt('symbols', 'Symbols to multiply', def: '!?.'),
        _num('times', 'Multiply by', def: 3, min: 1, max: 50),
        _bool('lineRangeEnabled', 'Limit to line range'),
        _num('lineStart', 'From line', def: 1, min: 1),
        _num('lineEnd', 'To line', def: 0, min: 0),
      ];
    case 'symbol-filter-remove':
      return [
        _mult('input', 'Input',
            def: 'First #tag line\nPlain line\nAnother #tag and #two\nMore plain'),
        _txt('symbols', 'Symbols', def: '#'),
        _choice('mode', 'Line action', 'keep|remove'),
        _bool('matchAll', 'Line must contain every symbol'),
        _bool('removeEmojiMode', 'Also detect emoji lines'),
      ];
    case 'global-text-formatter':
      return [
        _mult('input', 'Input',
            def: 'Style your text globally with one click.'),
        _choice('fmt', 'Format',
            'bold|italic|bold-italic|monospace|script|fraktur|double-struck|sans|small-caps|underline|strikethrough|upper|lower|title|sentence'),
        _txt('target', 'Only target word (optional)'),
        _bool('matchCase', 'Match case'),
        _bool('whole', 'Whole words only'),
      ];

    // ── Text Utilities ─────────────────────────────────────────────────
    case 'case-converter':
      return [
        _mult('input', 'Input', def: 'hello world from CubicLM'),
        _choice('mode', 'Case style',
            'upper|lower|title|sentence|camel|pascal|snake|kebab|constant|dot|alternate|inverse|header|no|path|mocking',
            def: 'upper'),
      ];
    case 'smart-replace':
      return [
        _mult('input', 'Input', def: 'The cat sat on the mat.'),
        _mult('pairs', 'Replacement pairs (find => replace)',
            def: 'cat => dog\nthe => a', rows: 4),
        _bool('regex', 'Regular expressions'),
        _bool('caseInsensitive', 'Ignore case', def: true),
        _bool('whole', 'Whole words only'),
      ];
    case 'whitespace-cleaner':
      return [
        _mult('input', 'Input', def: '  Hello   world  \n\n\n  Second\t line  '),
        _bool('trimLines', 'Trim lines', def: true),
        _bool('collapseSpaces', 'Collapse spaces', def: true),
        _bool('removeEmptyLines', 'Remove empty lines'),
        _bool('trimAll', 'Trim whole text', def: true),
        _num('tabsToSpaces', 'Tabs → spaces', def: 0, min: 0, max: 16),
        _bool('removeAllWhitespace', 'Strip all whitespace'),
      ];
    case 'duplicate-remover':
      return [
        _mult('input', 'Input', def: 'apple\nbanana\nApple\ncherry\nbanana'),
        _choice('mode', 'Mode', 'lines|words'),
        _bool('ci', 'Case insensitive', def: true),
        _bool('trim', 'Trim items', def: true),
        _bool('keepBlank', 'Keep blank lines'),
      ];
    case 'line-tools':
      return [
        _mult('input', 'Input', def: 'banana\nApple\ncherry'),
        _choice('mode', 'Action', 'sort|merge|split'),
        _choice('sortMode', 'Sort order',
            'asc|desc|len-asc|len-desc|num-asc|num-desc|shuffle'),
        _bool('ci', 'Case insensitive', def: true),
        _txt('sep', 'Merge separator', def: ', '),
        _bool('skipEmpty', 'Skip empty', def: true),
        _txt('delim', 'Split delimiter', def: ','),
        _bool('regex', 'Split delimiter is regex'),
      ];
    case 'text-compare':
      return [
        _mult('a', 'Original text', def: 'The quick brown fox\njumps over the dog\nLine three'),
        _mult('b', 'Changed text', def: 'The quick red fox\njumps over the dog\nLine three\nLine four'),
        _choice('mode', 'Compare by', 'lines|words'),
      ];
    case 'find-replace':
      return [
        _mult('input', 'Input', def: 'foo bar foo baz'),
        _txt('find', 'Find', def: 'foo'),
        _txt('replace', 'Replace with', def: 'qux'),
        _bool('regex', 'Regular expression'),
        _bool('ci', 'Ignore case'),
        _bool('whole', 'Whole words only'),
      ];
    case 'remove-duplicate-lines':
      return [
        _mult('input', 'Input', def: 'one\ntwo\nOne\nthree\ntwo'),
        _bool('ci', 'Case insensitive', def: true),
        _bool('trim', 'Trim before comparing', def: true),
        _bool('keepBlank', 'Keep blank lines'),
      ];
    case 'reverse-text':
      return [
        _mult('input', 'Input', def: 'Hello world\nSecond line'),
        _choice('mode', 'Reverse by', 'chars|words|lines'),
      ];
    case 'sort-lines':
      return [
        _mult('input', 'Input', def: 'banana\nApple\ncherry\n10\n2'),
        _choice('mode', 'Sort mode',
            'asc|desc|len-asc|len-desc|num-asc|num-desc|shuffle'),
        _bool('ci', 'Case insensitive', def: true),
      ];
    case 'text-statistics':
      return [
        _mult('text', 'Text',
            def:
                'The quick brown fox jumps over the lazy dog. This sentence has several words!\n\nDoes it count paragraphs? Yes, it does.'),
      ];
    case 'word-frequency':
      return [
        _mult('text', 'Text',
            def:
                'the quick brown fox jumps over the lazy dog the fox runs fast and the dog sleeps'),
      ];
    case 'word-wrap':
      return [
        _mult('input', 'Input',
            def:
                'The quick brown fox jumps over the lazy dog and keeps running through the long field.'),
        _num('width', 'Width (characters)', def: 40, min: 1, max: 1000),
        _bool('breakLong', 'Break long words', def: true),
      ];
    case 'line-numbering':
      return [
        _mult('input', 'Input', def: 'First line\nSecond line\nThird line'),
        _num('start', 'Start at', def: 1, min: 0),
        _bool('pad', 'Pad numbers', def: true),
        _txt('sep', 'Separator', def: '. '),
        _bool('skipEmpty', 'Skip empty lines'),
      ];
    case 'indent-tool':
      return [
        _mult('input', 'Input', def: 'line one\nline two\nline three'),
        _txt('prefix', 'Indent prefix', def: '  '),
        _choice('mode', 'Mode', 'in|out'),
      ];
    case 'prefix-suffix':
      return [
        _mult('input', 'Input', def: 'alpha\nbeta\ngamma'),
        _txt('prefix', 'Prefix', def: '- '),
        _txt('suffix', 'Suffix'),
        _bool('skipEmpty', 'Skip empty lines', def: true),
      ];
    case 'string-obfuscator':
      return [
        _mult('input', 'Input', def: 'Lorem ipsum dolor sit amet', rows: 3),
        _choice('mode', 'Mode',
            'mask|base64enc|base64dec|rot13|reverse|xor|hexenc|hexdec',
            def: 'mask'),
        _txt('xorKey', 'XOR key', def: 'key'),
        _num('keepFirst', 'Keep first chars', def: 4, min: 0),
        _num('keepLast', 'Keep last chars', def: 4, min: 0),
        _bool('keepSpace', 'Keep spaces', def: true),
        _txt('replacementChar', 'Replacement character', def: '*'),
      ];
    case 'numeronym-generator':
      return [
        _mult('input', 'Words',
            def: 'internationalization accessibility localization'),
        _bool('firstLast', 'Keep first and last letter', def: true),
        _num('count', 'Inner character count', def: 0, min: 0, max: 99),
        _txt('custom', 'Custom pattern',
            hint: 'Tokens: {w} {f} {l} {m} {n} {c}'),
      ];
    case 'regex-cheatsheet':
      return [
        _txt('search', 'Search syntax', def: ''),
      ];
    case 'list-converter':
      return [
        _mult('input', 'Input list', def: '  Apple, banana\ncherry, Apple  '),
        _bool('lowerCase', 'Convert to lowercase'),
        _bool('trimItems', 'Trim items', def: true),
        _bool('removeDuplicates', 'Remove duplicates', def: true),
        _bool('keepLineBreaks', 'Keep line breaks'),
        _bool('reverseList', 'Reverse list'),
        _choice('sortList', 'Sort list', 'none|asc|desc'),
        _txt('separator', 'Separator', def: ', '),
        _txt('itemPrefix', 'Item prefix'),
        _txt('itemSuffix', 'Item suffix'),
        _txt('listPrefix', 'List prefix'),
        _txt('listSuffix', 'List suffix'),
      ];
    case 'selective-text-replacer':
      return [
        _mult('input', 'Input',
            def: 'The quick brown fox jumps over the lazy dog'),
        _txt('lockWords', 'Locked words (comma separated)', def: 'fox, dog'),
        _mult('replacements', 'Changes for unlocked words (old => new)',
            def: 'quick => slow\nlazy => sleepy', rows: 3),
        _bool('keepSpaces', 'Keep original whitespace', def: true),
      ];
    case 'text-editor':
      return [];
    case 'font-explorer':
      return [
        _file('font', 'Font file (.ttf / .otf)'),
        _txt('previewText', 'Preview text',
            def: 'The quick brown fox jumps over the lazy dog'),
        _num('previewSize', 'Preview size', def: 48, min: 8, max: 200),
      ];
    case 'glyph-browser':
      return [
        _choice('category', 'Block',
            'basic-latin|latin-1|greek|cyrillic|arabic|devanagari|bengali|hiragana|katakana|symbols|emoji|all',
            def: 'basic-latin'),
        _txt('search', 'Search glyph'),
        _txt('start', 'Custom start hex', def: '', hint: 'e.g. 2600'),
        _txt('end', 'Custom end hex', def: ''),
      ];
    case 'line-height-calc':
      return [
        _num('fontSize', 'Font size (px)', def: 16, min: 1),
        _num('ratio', 'Line-height ratio', def: 1.5, min: 0.5),
        _num('baseFontSize', 'Base font size (px)', def: 16, min: 1),
        _txt('customRatio', 'Custom ratio (optional)'),
        _txt('reverseTarget', 'Reverse: target line height (px)'),
        _num('previewWidth', 'Preview width (px)', def: 400, min: 100),
      ];
    case 'paper-sizes':
      return [
        _txt('search', 'Search paper size'),
        _choice('unit', 'Unit', 'mm|in'),
        _txt('first', 'Compare first (name)', def: 'A4'),
        _txt('second', 'Compare second (name)', def: 'Letter'),
      ];
    case 'px-to-rem':
      return [
        _choice('mode', 'Mode', 'px-to-rem|rem-to-px'),
        _txt('pxValue', 'Pixels', def: '16'),
        _txt('remValue', 'REM', def: '1'),
        _num('baseSize', 'Base font size (px)', def: 16, min: 1),
        _txt('bulkInput', 'Bulk px values', def: '12, 16, 24, 32'),
        _num('clampMin', 'Clamp minimum (px)', def: 16),
        _num('clampMax', 'Clamp maximum (px)', def: 24),
        _num('clampMinVw', 'Clamp min viewport (px)', def: 375),
        _num('clampMaxVw', 'Clamp max viewport (px)', def: 1440),
      ];
    case 'typography-calc':
      return [
        _txt('inputValue', 'Value', def: '16'),
        _choice('inputUnit', 'Input unit',
            'px|pt|pc|in|cm|mm|em|rem|agate|cicero',
            def: 'px'),
        _num('baseFontSize', 'Base font size (px)', def: 16, min: 1),
        _num('scaleBase', 'Scale base (px)', def: 16, min: 1),
        _num('scaleRatio', 'Scale ratio', def: 1.25, min: 1.01),
        _num('scaleUp', 'Steps up', def: 5, min: 0, max: 12),
        _num('scaleDown', 'Steps down', def: 3, min: 0, max: 12),
        _choice('scaleUnit', 'Scale units', 'px|rem|em|pt', def: 'px'),
        _num('clampMin', 'Clamp minimum (px)', def: 16),
        _num('clampMax', 'Clamp maximum (px)', def: 24),
        _num('clampMinVw', 'Clamp min viewport (px)', def: 375),
        _num('clampMaxVw', 'Clamp max viewport (px)', def: 1440),
      ];
    case 'text-scratchpad':
      return [];

    // ── Extractors ─────────────────────────────────────────────────────
    case 'url-extractor':
      return [
        _mult('input', 'Input',
            def:
                'Visit https://example.com/page and http://test.org/a?x=1. Also www.cubiclm.app.'),
        _bool('unique', 'Unique only', def: true),
      ];
    case 'email-extractor':
      return [
        _mult('input', 'Input',
            def: 'Contact hello@example.com or Sales@foo.co.uk for details.'),
        _bool('unique', 'Unique only', def: true),
      ];
    case 'phone-extractor':
      return [
        _mult('input', 'Input',
            def: 'Call +1 (415) 555-2671 or +44 20 7946 0958. Office: 555-1234.'),
        _bool('unique', 'Unique only', def: true),
      ];
    case 'hashtag-extractor':
      return [
        _mult('input', 'Input',
            def: 'Loving the #weekend vibes! #travel #food #weekend'),
        _bool('unique', 'Unique only', def: true),
      ];
    case 'pattern-extractor':
      return [
        _mult('input', 'Input',
            def:
                'Mail a@b.com, visit https://example.com, IP 192.168.1.1, price \$42.50 on 2026-12-26 #tech @user'),
        _choice('kind', 'Pattern',
            'email|url|ip|phone|number|date|hashtag|mention|uuid|hexcolor|all',
            def: 'email'),
        _bool('unique', 'Unique only', def: true),
      ];

    // ── Crypto & Security ──────────────────────────────────────────────
    case 'bcrypt':
      return [
        _txt('text', 'Text to hash', def: 'correct horse battery staple'),
        _num('saltRounds', 'Salt rounds', def: 10, min: 4, max: 14),
        _txt('compareString', 'Verify: plain text'),
        _txt('compareHash', 'Verify: bcrypt hash'),
      ];
    case 'encrypt-decrypt':
      return [
        _mult('encryptText', 'Text to encrypt',
            def: 'Lorem ipsum dolor sit amet', rows: 3),
        _txt('encryptSecret', 'Secret key', def: 'my secret key'),
        _choice('encryptAlgo', 'Encryption algorithm', 'AES|TripleDES|RC4|Rabbit',
            def: 'AES'),
        _mult('decryptInput', 'Ciphertext to decrypt',
            def:
                'U2FsdGVkX1/EC3+6P5dbbkZ3e1kQ5o2yzuU0NHTjmrKnLBEwreV489Kr0DIB+uBs',
            rows: 3),
        _txt('decryptSecret', 'Decrypt secret key', def: 'my secret key'),
        _choice('decryptAlgo', 'Decryption algorithm', 'AES|TripleDES|RC4|Rabbit',
            def: 'AES'),
      ];
    case 'password-strength':
      return [
        _txt('input', 'Password', def: 'Tr0ub4dor&3'),
        _bool('showPassword', 'Show password', def: true),
      ];
    case 'hmac-generator':
      return [
        _txt('text', 'Message', def: 'The quick brown fox jumps over the lazy dog'),
        _txt('secret', 'Secret key', def: 'secret'),
        _choice('algo', 'Algorithm', 'SHA1|SHA256|SHA384|SHA512', def: 'SHA256'),
        _choice('encoding', 'Output encoding', 'Hex|Base64', def: 'Hex'),
      ];
    case 'rsa-generator':
      return [
        _num('bits', 'Key size (bits)', def: 1024, min: 256, max: 8192),
      ];
    case 'token-generator':
      return [
        _num('length', 'Length', def: 64, min: 8, max: 512),
        _bool('upper', 'Uppercase', def: true),
        _bool('lower', 'Lowercase', def: true),
        _bool('digits', 'Digits', def: true),
        _bool('symbols', 'Symbols'),
        _txt('custom', 'Custom characters'),
      ];
    case 'ulid-generator':
      return [
        _num('count', 'Count', def: 3, min: 1, max: 100),
        _choice('format', 'Format', 'raw|json|upper', def: 'raw'),
      ];
    case 'bip39-generator':
      return [
        _choice('language', 'Language',
            'English|Chinese simplified|Chinese traditional|Czech|French|Italian|Japanese|Korean|Portuguese|Spanish',
            def: 'English'),
        _txt('entropy', 'Entropy hex (optional, 16-32 bytes)',
            hint: 'Leave empty to generate a fresh 12-word mnemonic'),
        _mult('mnemonic', 'Mnemonic (optional)',
            hint: 'Paste a mnemonic to recover its entropy', rows: 3),
      ];
    case 'otp-generator':
      return [
        _txt('secret', 'Base32 secret', def: 'JBSWY3DPEHPK3PXP'),
        _num('period', 'Period (seconds)', def: 30, min: 1),
        _num('digits', 'Digits', def: 6, min: 6, max: 8),
        _choice('algo', 'Algorithm', 'SHA1|SHA256|SHA512', def: 'SHA1'),
        _txt('label', 'Account label', def: 'CubicLM:user@example.com'),
      ];
    case 'basic-auth':
      return [
        _txt('username', 'Username', def: 'admin'),
        _txt('password', 'Password', def: 'secret'),
      ];
    case 'pdf-signature-checker':
      return [
        _file('file', 'PDF file'),
      ];

    // ── Converters ─────────────────────────────────────────────────────
    case 'roman-numeral':
      return [
        _txt('input', 'Number or Roman numeral', def: '42'),
        _choice('mode', 'Mode', 'n2r|r2n'),
      ];
    case 'base64-file':
      return [
        _choice('mode', 'Mode', 'file-to-base64|base64-to-file'),
        _file('file', 'File'),
        _txt('fileName', 'File name', def: 'file'),
        _mult('base64Input', 'Base64 text',
            hint: 'Paste Base64 to decode it to a downloadable file', rows: 4),
      ];
    case 'json-to-xml':
      return [
        _mult('input', 'JSON input',
            def:
                '{\n  "note": {\n    "to": "Tove",\n    "from": "Jani",\n    "heading": "Reminder",\n    "body": "Hello!"\n  }\n}'),
        _txt('rootName', 'Root element', def: 'root'),
      ];
    case 'xml-to-json':
      return [
        _mult('input', 'XML input',
            def:
                '<root>\n  <person id="1">\n    <name>Alice</name>\n    <age>30</age>\n  </person>\n</root>'),
      ];
    case 'json-to-csv':
      return [
        _mult('input', 'JSON or CSV',
            def: '[{"name":"Alice","age":30},{"name":"Bob","age":25}]'),
        _choice('mode', 'Mode', 'j2c|c2j'),
        _txt('delimiter', 'Delimiter', def: ','),
      ];
    case 'toml-converter':
      return [
        _mult('input', 'Input',
            def: '{"title":"TOML Example","owner":{"name":"Tom","age":30}}'),
        _choice('mode', 'Mode', 'j2t|t2j', def: 'j2t'),
      ];
    case 'text-to-binary':
      return [
        _mult('input', 'Input', def: 'Hello CubicLM'),
        _choice('mode', 'Mode', 'text-to-binary|binary-to-text',
            def: 'text-to-binary'),
      ];
    case 'text-to-unicode':
      return [
        _mult('input', 'Input', def: 'Café ☕'),
        _choice('mode', 'Mode', 'text-to-unicode|unicode-to-text',
            def: 'text-to-unicode'),
      ];
    case 'yaml-toml':
      return [
        _mult('input', 'Input', def: 'foo: bar\nlist:\n  name: item\n  price: 42'),
        _choice('mode', 'Mode', 'y2t|t2y', def: 'y2t'),
      ];
    case 'yaml-json':
      return [
        _mult('input', 'Input', def: '{\n  "name": "tpt",\n  "tools": ["sort", "dedupe"]\n}'),
        _choice('mode', 'Mode', 'j2y|y2j'),
      ];
    case 'doc-converter':
      return [
        _choice('inputFormat', 'Input format',
            'auto|markdown|html|latex|text|pdf', def: 'auto'),
        _choice('outputFormat', 'Output format',
            'html|markdown|text|pdf|docx', def: 'html'),
        _file('file', 'Input file (optional)'),
        _mult('input', 'Input text',
            def: '# Hello\n\nThis is **markdown** with a list:\n\n- One\n- Two'),
        _bool('standalone', 'Standalone HTML document', def: true),
        _bool('toc', 'Include table of contents'),
      ];

    // ── Web ────────────────────────────────────────────────────────────
    case 'device-info':
      return [];
    case 'open-graph-gen':
      return [
        _txt('title', 'Title', def: 'My Page Title'),
        _mult('desc', 'Description', def: 'A brief description of the page', rows: 2),
        _txt('url', 'URL', def: 'https://example.com'),
        _txt('siteName', 'Site name', def: 'Example Site'),
        _txt('locale', 'Locale', def: 'en_US'),
        _txt('image', 'Image URL', def: 'https://example.com/image.png'),
        _txt('imageAlt', 'Image alt'),
        _txt('imageWidth', 'Image width'),
        _txt('imageHeight', 'Image height'),
        _choice('type', 'Open Graph type', 'website|article|product|profile', def: 'website'),
        _choice('twitterCard', 'Twitter card',
            'summary_large_image|summary|app|player', def: 'summary_large_image'),
        _txt('twitterSite', 'Twitter @site'),
      ];
    case 'meta-tag-genny':
      return [
        _txt('title', 'Title', def: 'My Page Title'),
        _mult('description', 'Description',
            def: 'A brief description of the page for search engines', rows: 2),
        _txt('url', 'URL', def: 'https://example.com'),
        _txt('image', 'Image URL', def: 'https://example.com/image.png'),
        _txt('siteName', 'Site name', def: 'Example Site'),
        _txt('twitterHandle', 'Twitter handle', def: '@example'),
        _choice('ogType', 'Open Graph type', 'website|article|product|profile', def: 'website'),
        _choice('twitterCard', 'Twitter card',
            'summary_large_image|summary|app|player', def: 'summary_large_image'),
        _txt('metaKeywords', 'Keywords', def: 'tools, utilities, online'),
        _txt('canonicalUrl', 'Canonical URL', def: 'https://example.com'),
        _txt('robots', 'Robots', def: 'index,follow'),
        _col('themeColor', 'Theme color', def: '#3b82f6'),
      ];
    case 'keycode-info':
      return [
        _txt('key', 'Key (single character or key name)', def: 'a'),
        _bool('ctrlKey', 'Ctrl pressed'),
        _bool('shiftKey', 'Shift pressed'),
        _bool('altKey', 'Alt pressed'),
        _bool('metaKey', 'Meta pressed'),
      ];
    case 'user-agent-parser':
      return [
        _mult('input', 'User-Agent string',
            def:
                'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
            rows: 3),
      ];
    case 'http-status-codes':
      return [
        _txt('search', 'Search code or description', def: ''),
      ];
    case 'json-diff-viewer':
      return [
        _mult('left', 'Left JSON',
            def: '{"name":"Alice","age":30,"roles":["admin","user"],"active":true}',
            rows: 3),
        _mult('right', 'Right JSON',
            def: '{"name":"Alice","age":31,"roles":["admin","editor"],"active":true,"city":"Dhaka"}',
            rows: 3),
      ];
    case 'mime-types':
      return [
        _txt('query', 'Extension or MIME type', def: 'json'),
      ];
    case 'html-wysiwyg-editor':
      return [];
    case 'safelink-decoder':
      return [
        _mult('input', 'Outlook SafeLink URL',
            def:
                'https://nam12.safelinks.protection.outlook.com/?url=https%3A%2F%2Fexample.com%2Fpage%3Fa%3D1&data=05%7C01%7Cuser%40example.com%7Cabc&reserved=0',
            rows: 3),
      ];
    case 'camera-recorder':
      return [];

    // ── Images & Videos ────────────────────────────────────────────────
    case 'qr-code-gen':
      return [
        _mult('text', 'Text or URL', def: 'https://tpt-tools.tech', rows: 3),
        _col('foreground', 'Foreground', def: '#000000'),
        _col('background', 'Background', def: '#ffffff'),
        _choice('errorLevel', 'Error correction', 'L|M|Q|H', def: 'M'),
        _num('size', 'Size (px)', def: 512, min: 64, max: 2048),
      ];
    case 'wifi-qr-gen':
      return [
        _choice('encryption', 'Encryption', 'WPA|WEP|nopass'),
        _txt('ssid', 'Network name (SSID)', def: 'MyWiFi'),
        _txt('password', 'Password', def: 'secret123'),
        _bool('hidden', 'Hidden network'),
        _num('size', 'Size (px)', def: 512, min: 64, max: 2048),
      ];
    case 'barcode-genny':
      return [
        _choice('type', 'Barcode type',
            'datamatrix|aztec|pdf417|code128|code39|ean13|upca|qr|codabar|itf',
            def: 'datamatrix'),
        _txt('content', 'Content', def: 'Hello World'),
        _num('size', 'Size (px)', def: 320, min: 64, max: 2048),
        _col('foreground', 'Foreground', def: '#000000'),
        _col('background', 'Background', def: '#ffffff'),
      ];
    case 'svg-placeholder':
      return [
        _num('width', 'Width', def: 600, min: 16, max: 4000),
        _num('height', 'Height', def: 350, min: 16, max: 4000),
        _num('fontSize', 'Font size', def: 26, min: 8, max: 200),
        _col('bgColor', 'Background', def: '#cccccc'),
        _col('fgColor', 'Foreground', def: '#333333'),
        _num('borderRadius', 'Border radius', def: 8, min: 0, max: 200),
        _txt('customText', 'Custom text', def: '600 × 350'),
      ];
    case 'palette-genny':
      return [
        _choice('strategy', 'Strategy',
            'random-cohesive|true-random|analogous|complementary|triadic|split-complementary|tetradic|monochromatic|thermos|specimen|souvenir|curfew|telegraph|70s|80s|90s|y2k|ocean-sunset|forest-morning|desert-dusk|arctic|volcanic|meadow|bauhaus|art-deco|japanese|scandinavian|mexican',
            def: 'random-cohesive'),
        _num('count', 'Colors', def: 5, min: 2, max: 10),
        _txt('seed', 'Seed (optional)'),
      ];
    case 'background-remover':
      return [
        _file('image', 'Image', imageOnly: true),
        _num('tolerance', 'Background tolerance', def: 38, min: 1, max: 160),
        _bool('softEdges', 'Feather edges', def: true),
      ];
    case 'matte-generator':
      return [
        _file('image', 'Image', imageOnly: true),
        _choice('matteType', 'Matte style', 'blur|solid|gradient', def: 'blur'),
        _col('matteColor', 'Matte color', def: '#ffffff'),
        _num('outputSize', 'Output width (px)', def: 1080, min: 64, max: 4096),
        _bool('customRatio', 'Use custom aspect ratio'),
        _num('ratioW', 'Ratio width', def: 1, min: 1, max: 20),
        _num('ratioH', 'Ratio height', def: 1, min: 1, max: 20),
        _num('padding', 'Padding (%)', def: 8, min: 0, max: 45),
      ];
    case 'scroll-generator':
      return [
        _file('image', 'Panoramic image', imageOnly: true),
        _num('tiles', 'Tiles', def: 3, min: 2, max: 10),
        _choice('fillMode', 'Edge fill', 'blur|solid|mirror', def: 'blur'),
        _col('fillColor', 'Fill color', def: '#000000'),
      ];
    case 'social-cropper':
      return [
        _file('image', 'Image', imageOnly: true),
        _choice('platform', 'Platform / ratio',
            'instagram-post|instagram-portrait|instagram-story|twitter|bluesky|threads|linkedin|youtube',
            def: 'instagram-post'),
        _num('offsetX', 'Horizontal offset (-100..100)', def: 0, min: -100, max: 100),
        _num('offsetY', 'Vertical offset (-100..100)', def: 0, min: -100, max: 100),
      ];
    case 'watermarker':
      return [
        _file('baseImage', 'Base image', imageOnly: true),
        _file('watermark', 'Watermark image (PNG)', imageOnly: true),
        _choice('position', 'Position',
            'br|bl|tr|tl|mc|mr|ml|tc|bc|random', def: 'br'),
        _num('opacity', 'Opacity (%)', def: 55, min: 0, max: 100),
        _num('scale', 'Watermark width (%)', def: 20, min: 1, max: 100),
        _num('padding', 'Padding (%)', def: 4, min: 0, max: 30),
        _choice('blendMode', 'Blend mode', 'normal|multiply|screen|overlay', def: 'normal'),
      ];
    case 'colour-blindness-sim':
      return [
        _choice('mode', 'Mode', 'color|image', def: 'color'),
        _col('colour', 'Color', def: '#e63946'),
        _choice('type', 'Vision type',
            'normal|protanopia|deuteranopia|tritanopia|achromatopsia',
            def: 'deuteranopia'),
        _file('image', 'Image (image mode)', imageOnly: true),
      ];
    case 'contrast-checker':
      return [
        _col('background', 'Background', def: '#1a1a2e'),
        _col('foreground', 'Foreground', def: '#eaeaea'),
      ];
    case 'gradient-genny':
      return [
        _choice('mode', 'Gradient mode', 'linear|radial|conic|corner', def: 'linear'),
        _num('angle', 'Angle (degrees)', def: 90, min: 0, max: 360),
        _txt('colors', 'Colors (comma separated)',
            def: '#ff7e5f, #feb47b, #6a11cb'),
        _num('width', 'Width', def: 800, min: 64, max: 2048),
        _num('height', 'Height', def: 600, min: 64, max: 2048),
      ];
    case 'harmony-genny':
      return [
        _col('baseColour', 'Base color', def: '#3b82f6'),
        _choice('harmonyType', 'Harmony type',
            'complementary|analogous|triadic|split-complementary|tetradic|square|monochromatic|shades',
            def: 'complementary'),
      ];
    case 'palette-collection':
      return [
        _choice('category', 'Category', 'all|nature|keycaps|movies|art|design|mood|era', def: 'all'),
        _txt('search', 'Search palettes'),
      ];
    case 'palette-extractor':
      return [
        _file('image', 'Image', imageOnly: true),
        _num('count', 'Colors', def: 5, min: 2, max: 10),
        _choice('strategy', 'Strategy',
            'dominant|vibrant|muted|pastel|dark|light|colorful|balanced',
            def: 'dominant'),
      ];
    case 'pixel-picker':
      return [];
    case 'artwork-enhancer':
      return [
        _file('image', 'Artwork image', imageOnly: true),
        _num('opacity', 'Noise opacity (%)', def: 2, min: 0, max: 100),
        _num('noiseScale', 'Noise scale', def: 1, min: 1, max: 8),
        _choice('noiseType', 'Noise type', 'colour|mono', def: 'colour'),
        _choice('blendMode', 'Noise placement', 'overlay|normal|add', def: 'overlay'),
        _num('seed', 'Seed', def: 1),
      ];
    case 'tailwind-shades':
      return [
        _col('baseColour', 'Base color', def: '#3b82f6'),
        _txt('colourName', 'Color name', def: 'primary'),
        _choice('mode', 'Mode', 'classic|oklch', def: 'classic'),
        _num('saturation', 'Saturation', def: 1, min: 0, max: 2),
      ];
    case 'favicon-genny':
      return [
        _file('image', 'Source image', imageOnly: true),
        _col('bgColor', 'Background', def: '#ffffff'),
        _bool('fillBg', 'Fill background'),
        _num('padding', 'Padding (%)', def: 0, min: 0, max: 40),
        _txt('customSizes', 'Custom sizes (comma separated)', def: '16,32,48,180,192,512'),
      ];
    case 'image-clipper':
      return [
        _file('image', 'PNG image', imageOnly: true),
        _num('alphaThreshold', 'Alpha threshold', def: 0, min: 0, max: 255),
        _num('expandPx', 'Expand bounds (px)', def: 0, min: 0, max: 200),
        _bool('fillBg', 'Fill background'),
        _col('bgColor', 'Background color', def: '#ffffff'),
        _choice('outputFormat', 'Output format', 'png|jpeg|webp', def: 'png'),
        _num('jpegQuality', 'JPEG quality', def: 92, min: 1, max: 100),
        _num('minSize', 'Minimum size (px)', def: 0, min: 0, max: 4096),
      ];
    case 'image-converter':
      return [
        _file('image', 'Image', imageOnly: true),
        _choice('targetFormat', 'Convert to',
            'webp|png|jpeg|gif|bmp|tiff|ico|tga', def: 'png'),
        _num('quality', 'Quality (JPEG/WebP)', def: 90, min: 1, max: 100),
      ];
    case 'image-splitter':
      return [
        _file('image', 'Image', imageOnly: true),
        _num('rows', 'Rows', def: 3, min: 1, max: 20),
        _num('cols', 'Columns', def: 3, min: 1, max: 20),
        _choice('outputFormat', 'Output format', 'png|jpeg|webp', def: 'png'),
        _num('quality', 'Quality', def: 90, min: 1, max: 100),
        _txt('prefix', 'Filename prefix', def: 'tile'),
        _col('bgColor', 'Background color', def: '#ffffff'),
        _choice('numbering', 'Numbering', 'row-col|row|col|index', def: 'row-col'),
      ];
    case 'image-tracer':
      return [
        _file('image', 'Image', imageOnly: true),
        _num('colors', 'Colors', def: 8, min: 2, max: 32),
        _choice('preset', 'Preset', 'default|photo|logo|lineart', def: 'default'),
        _num('minArea', 'Minimum region area', def: 4, min: 1, max: 500),
      ];
    case 'paste-image':
      return [
        _file('image', 'Image', imageOnly: true),
        _mult('imageBase64', '…or paste base64 / data URL',
            hint: 'data:image/png;base64,...', rows: 3),
        _num('cropX', 'Crop X', def: 0, min: 0),
        _num('cropY', 'Crop Y', def: 0, min: 0),
        _num('cropW', 'Crop width (0 = full)', def: 0, min: 0),
        _num('cropH', 'Crop height (0 = full)', def: 0, min: 0),
      ];
    case 'placeholder-genny':
      return [
        _num('width', 'Width', def: 800, min: 16, max: 4000),
        _num('height', 'Height', def: 600, min: 16, max: 4000),
        _col('bgColor', 'Background', def: '#e2e2e2'),
        _col('textColor', 'Text color', def: '#666666'),
        _txt('text', 'Custom text (optional)'),
        _choice('format', 'Format', 'png|svg', def: 'png'),
      ];
    case 'svg-optimiser':
      return [
        _mult('input', 'SVG input',
            def:
                '<svg xmlns="http://www.w3.org/2000/svg" width="200" height="100" viewBox="0 0 200 100">\n  <!-- comment -->\n  <rect x="10.0000" y="10.0000" width="180.000" height="80.000" fill="#ff0000" />\n  <circle cx="100.12345" cy="50.98765" r="24.0000" fill="#00ff00" />\n</svg>',
            rows: 7),
        _num('floatPrecision', 'Float precision', def: 3, min: 0, max: 8),
        _bool('multipass', 'Multipass optimisation', def: true),
      ];
    case 'imposer':
      return [
        _file('file', 'PDF file'),
        _choice('layoutId', 'Imposition layout',
            'saddle-stitch|perfect-bound|cut-stack|signature-16|step-and-repeat|gang-run',
            def: 'saddle-stitch'),
        _choice('paperSizeId', 'Sheet paper', 'a4|letter|a3|a5', def: 'a4'),
        _choice('orientation', 'Orientation', 'landscape|portrait', def: 'landscape'),
        _num('marginMm', 'Margin (mm)', def: 5, min: 0, max: 30),
        _num('gutterMm', 'Gutter (mm)', def: 2, min: 0, max: 20),
        _num('creepMm', 'Creep (mm)', def: 0, min: 0, max: 10),
        _choice('scaling', 'Scaling', 'fit|actual', def: 'fit'),
      ];
    case 'zine-imposer':
      return [
        _file('images', 'Page images', imageOnly: true, multiple: true),
        _choice('foldId', 'Fold', 'mini-8|accordion-8|mini-16|accordion-16|single', def: 'mini-8'),
        _choice('paperSizeId', 'Paper', 'a4|letter|a3|a5', def: 'a4'),
        _bool('doubleSided', 'Double-sided'),
        _bool('split', 'Split pages'),
        _bool('bleed', 'Include bleed'),
        _num('dpi', 'DPI', def: 300, min: 72, max: 600),
      ];
    case 'pdf-preflight':
      return [
        _file('file', 'PDF file'),
      ];

    // ── Development ────────────────────────────────────────────────────
    case 'benchmark-builder':
      return [
        _txt('unit', 'Unit', def: 'ms'),
        _mult('suites', 'Suites (Title: value, value…)',
            def: 'Suite 1: 5, 10\nSuite 2: 8, 12', rows: 4),
      ];
    case 'git-cheatsheet':
      return [
        _txt('search', 'Search commands'),
      ];
    case 'port-generator':
      return [
        _num('count', 'Count', def: 5, min: 1, max: 100),
        _bool('sort', 'Sort ports', def: true),
        _num('minPort', 'Minimum port', def: 1024, min: 1, max: 65535),
        _num('maxPort', 'Maximum port', def: 65535, min: 1, max: 65535),
      ];
    case 'crontab-gen':
      return [
        _txt('minute', 'Minute', def: '0'),
        _txt('hour', 'Hour', def: '6'),
        _txt('dom', 'Day of month', def: '*'),
        _txt('month', 'Month', def: '*'),
        _txt('dow', 'Day of week', def: '*'),
        _txt('cronInput', 'Describe an existing expression', def: '40 * * * *'),
        _bool('use24h', 'Use 24-hour time', def: true),
      ];
    case 'chmod-calc':
      return [
        _txt('octal', 'Octal mode', def: '755'),
        _txt('symbolic', 'Symbolic mode (optional)', def: 'rwxr-xr-x'),
      ];
    case 'email-normalizer':
      return [
        _txt('input', 'Email address', def: 'User.Name+spam@gmail.com'),
      ];
    case 'tailwind-cheatsheet':
      return [
        _txt('search', 'Search utility classes', def: ''),
      ];

    // ── Network ────────────────────────────────────────────────────────
    case 'ipv4-range-expander':
      return [
        _txt('startIp', 'Start IPv4', def: '192.168.1.1'),
        _txt('endIp', 'End IPv4', def: '192.168.6.255'),
      ];
    case 'ipv4-subnet-calc':
      return [
        _txt('input', 'IPv4 address / CIDR', def: '192.168.1.0/24'),
      ];
    case 'ipv4-converter':
      return [
        _txt('input', 'IPv4 address or integer', def: '192.168.1.1'),
        _choice('mode', 'Mode', 'ipv4|int', def: 'ipv4'),
      ];
    case 'ipv6-generator':
      return [
        _txt('mac', 'MAC address (optional)', def: '20:37:06:12:34:56'),
        _num('count', 'ULA addresses', def: 3, min: 1, max: 50),
      ];
    case 'mac-lookup':
      return [
        _txt('mac', 'MAC address', def: '20:37:06:12:34:56'),
      ];
    case 'mac-generator':
      return [
        _num('count', 'Count', def: 5, min: 1, max: 100),
        _txt('prefix', 'OUI prefix (optional)', def: '64:16:7F'),
        _bool('upper', 'Uppercase', def: true),
        _choice('separator', 'Separator', ':|-|.|none', def: ':'),
      ];

    // ── Math ───────────────────────────────────────────────────────────
    case 'math-evaluator':
      return [
        _mult('input', 'Expression', def: 'sin(pi/4)^2 + cos(pi/4)^2', rows: 3),
        _choice('angleMode', 'Angle mode', 'rad|deg', def: 'rad'),
        _bool('showSteps', 'Show parsed details', def: true),
      ];
    case 'percentage-calc':
      return [
        _txt('x', 'X (base value)', def: '200'),
        _txt('p', 'P (percent)', def: '15'),
        _txt('nX', 'Part value', def: '25'),
        _txt('nY', 'Whole value', def: '200'),
        _txt('from', 'From value', def: '100'),
        _txt('to', 'To value', def: '120'),
      ];
    case 'eta-calculator':
      return [
        _num('unitCount', 'Total units', def: 186, min: 0),
        _num('unitPerTimeSpan', 'Units per span', def: 3, min: 0),
        _num('timeSpan', 'Time span length', def: 5, min: 0),
        _choice('timeSpanUnit', 'Time span unit', 'ms|s|min|h', def: 'min'),
      ];
    case 'algebra-calc':
      return [
        _mult('expression', 'Expression', def: '2*(x+3) - x^2', rows: 3),
        _txt('variable', 'Variable', def: 'x'),
        _choice('operation', 'Operation',
            'simplify|expand|factor|solve|differentiate|integrate',
            def: 'simplify'),
      ];
    case 'sci-calc':
      return [];
    case 'temp-converter':
      return [
        _txt('input', 'Temperature', def: '300'),
        _choice('fromUnit', 'Scale', 'kelvin|celsius|fahrenheit', def: 'kelvin'),
      ];
    case 'time-calc':
      return [
        _txt('input', 'Timestamp / date (blank = now)',
            hint: 'Unix seconds, milliseconds or ISO-8601'),
        _num('timezoneOffset', 'Timezone offset (hours)', def: 0, min: -14, max: 14),
        _num('addAmount', 'Add amount', def: 1),
        _choice('addUnit', 'Add unit', 'minutes|hours|days|weeks|months|years',
            def: 'days'),
      ];
    case 'unit-converter':
      return [
        _choice('category', 'Category',
            'length|weight|temperature|data|speed|area|volume|time', def: 'length'),
        _txt('value', 'Value', def: '1'),
        _txt('fromUnit', 'From unit', def: 'meter',
            hint: 'e.g. meter, kilometer, foot, mile'),
        _txt('toUnit', 'To unit', def: 'foot'),
      ];

    // ── Data ───────────────────────────────────────────────────────────
    case 'iban-validator':
      return [
        _txt('input', 'IBAN', def: 'DE89370400440532013000'),
      ];
    case 'phone-formatter':
      return [
        _txt('input', 'Phone number', def: '+14155552671'),
        _choice('region', 'Default region', 'US|GB|BD|IN|DE|FR|JP|AU|CA', def: 'US'),
      ];

    // ── Advanced ───────────────────────────────────────────────────────
    case 'invisible-char-detector':
      return [
        _mult('input', 'Input',
            def: 'Paste suspicious text\u200B here\u00A0to inspect it\uFEFF.'),
        _bool('removeNbsp', 'Treat NBSP as invisible', def: true),
      ];
    case 'unicode-cleaner':
      return [
        _mult('input', 'Input',
            def: 'Café — “smart” quotes. naïve résumé\u200B'),
        _choice('form', 'Normalization form', 'NFC|NFD|NFKC|NFKD', def: 'NFC'),
        _bool('translit', 'Transliterate accents to ASCII'),
        _bool('smart', 'Replace smart punctuation', def: true),
        _bool('stripInvis', 'Strip invisible characters', def: true),
      ];
    case 'emoji-picker':
      return [
        _txt('search', 'Search emoji'),
      ];
    case 'emoji-manager':
      return [
        _mult('input', 'Input', def: 'Hello 👋 world 🌍! Coding 😀 is fun 🎉🎉'),
        _choice('mode', 'Mode', 'detect|remove|extract|replace', def: 'detect'),
        _txt('replacement', 'Replace emoji with', def: ''),
        _txt('targetEmoji', 'Specific emoji (optional)'),
      ];
    case 'ascii-banner':
      return [
        _txt('input', 'Banner text', def: 'TPT'),
        _choice('font', 'Style', 'standard|block|slant|small', def: 'standard'),
      ];
    case 'char-frequency':
      return [
        _mult('text', 'Text', def: 'hello world'),
        _bool('includeWhitespace', 'Include whitespace'),
      ];
    case 'cipher':
      return [
        _mult('input', 'Input', def: 'Hello World'),
        _choice('mode', 'Mode', 'auto|manual', def: 'manual'),
        _choice('cipher', 'Cipher',
            'caesar|rot13|atbash|vigenere|affine|railfence|columnar|playfair|morse|base64|hex|binary',
            def: 'caesar'),
        _choice('direction', 'Direction', 'encode|decode', def: 'encode'),
        _num('shift', 'Caesar shift / rails', def: 3, min: 0, max: 25),
        _txt('key', 'Key', def: 'KEY'),
        _num('affineA', 'Affine a', def: 5),
        _num('affineB', 'Affine b', def: 8),
      ];
    case 'lorem-ipsum':
      return [
        _num('paragraphs', 'Paragraphs', def: 2, min: 1, max: 50),
        _num('sentencesMin', 'Min sentences', def: 3, min: 1, max: 30),
        _num('sentencesMax', 'Max sentences', def: 6, min: 1, max: 40),
        _num('wordsMin', 'Min words', def: 8, min: 2, max: 40),
        _num('wordsMax', 'Max words', def: 15, min: 2, max: 60),
        _bool('startWithLorem', 'Start with “Lorem ipsum”', def: true),
        _bool('asHTML', 'Output HTML'),
      ];
    case 'random-picker':
      return [
        _mult('input', 'Items (one per line)', def: 'alice\nbob\ncarol\ndan'),
        _num('count', 'Pick count', def: 1, min: 1, max: 100),
        _bool('unique', 'Unique picks', def: true),
      ];
    case 'unicode-inspector':
      return [
        _mult('text', 'Text', def: 'Hello 👋 mañana'),
      ];
    case 'regex-playground':
      return [
        _txt('pattern', 'Regular expression', def: r'\b\w+@\w+\.\w+\b'),
        _txt('flags', 'Flags', def: 'g', hint: 'g, i, m, s, u'),
        _mult('text', 'Test text',
            def: 'Contact hello@example.com or sales@example.org for info.'),
        _txt('replacement', 'Replacement', def: r'[$0]'),
      ];

    // ── Dev Tools ─────────────────────────────────────────────────────
    case 'json-minify':
      return [
        _mult('input', 'JSON input',
            def: '{\n  "hello": "world",\n  "foo": "bar"\n}'),
      ];
    case 'docker-run-to-compose':
      return [
        _mult('input', 'docker run command',
            def:
                'docker run -p 80:80 -v /var/run/docker.sock:/tmp/docker.sock:ro --restart always --log-opt max-size=1g nginx'),
      ];
    case 'json-formatter':
      return [
        _mult('input', 'JSON input',
            def: '{"hello":"world","foo":"bar","count":3}'),
        _num('indent', 'Indent size', def: 2, min: 0, max: 8),
        _choice('mode', 'Mode', 'pretty|minify', def: 'pretty'),
        _bool('sortKeys', 'Sort object keys', def: true),
      ];
    case 'html-cleaner':
      return [
        _mult('input', 'HTML input',
            def:
                '<p>Hello <strong>world</strong></p><br><div>Line 2</div>'),
        _bool('keepBreaks', 'Keep line breaks', def: true),
      ];
    case 'markdown-formatter':
      return [
        _mult('input', 'Input',
            def: '# Hello\n\nThis is **markdown** with `code`.'),
        _choice('mode', 'Mode', 'md2html|html2md', def: 'md2html'),
      ];
    case 'slug-generator':
      return [
        _mult('input', 'Text', def: 'Hello, World! Café & Résumé'),
        _choice('sep', 'Separator', '-|_|.|~', def: '-'),
      ];
    case 'keyword-density':
      return [
        _mult('input', 'Text',
            def:
                'The quick brown fox jumps over the lazy dog. The dog sleeps and the fox runs.'),
        _num('ngram', 'N-gram size', def: 1, min: 1, max: 4),
        _bool('stopwords', 'Exclude stopwords', def: true),
        _num('min', 'Minimum count', def: 2, min: 1, max: 100),
      ];
    case 'base64-encode':
      return [
        _mult('textInput', 'Text to encode', def: 'Hello CubicLM'),
        _bool('encodeUrlSafe', 'URL-safe Base64'),
        _mult('base64Input', 'Base64 to decode', def: 'SGVsbG8gQ3ViaWNMTQ=='),
        _bool('decodeUrlSafe', 'URL-safe input'),
      ];
    case 'hash-generator':
      return [
        _mult('input', 'Input text', def: 'Hello CubicLM'),
        _choice('encoding', 'Output encoding', 'Hex|Base64', def: 'Hex'),
      ];
    case 'hex-binary':
      return [
        _mult('input', 'Input', def: 'Hello CubicLM'),
        _choice('mode', 'Mode',
            'hex-enc|hex-dec|bin-enc|bin-dec', def: 'hex-enc'),
      ];
    case 'html-entities':
      return [
        _mult('inputEnc', 'Text to encode', def: '<title>IT Tool</title>'),
        _mult('inputDec', 'Entities to decode',
            def: '&lt;title&gt;IT Tool&lt;/title&gt;'),
      ];
    case 'jwt-decoder':
      return [
        _mult('input', 'JWT token',
            def:
                'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiIxMjM0NTY3ODkwIiwibmFtZSI6IkpvaG4gRG9lIiwiaWF0IjoxNTE2MjM5MDIyfQ.SflKxwRJSMeKKF2QT4fwpMeJf36POk6yJV_adQssw5c'),
      ];
    case 'morse-code':
      return [
        _mult('input', 'Input', def: 'SOS HELP'),
        _choice('mode', 'Mode', 'enc|dec', def: 'enc'),
      ];
    case 'nato-phonetic':
      return [
        _mult('input', 'Input', def: 'LOVABLE'),
      ];
    case 'shavian-transliterator':
      return [
        _mult('input', 'English text', def: 'Hello, world! Welcome to CubicLM.'),
        _bool('showIpa', 'Show IPA pronunciation', def: true),
      ];
    case 'number-base':
      return [
        _txt('input', 'Number', def: '255'),
        _choice('fromBase', 'Input base', '10|2|8|16', def: '10'),
        _choice('toBase', 'Output base', '16|10|2|8|36', def: '16'),
        _txt('bitwiseA', 'Bitwise A', def: '12'),
        _txt('bitwiseB', 'Bitwise B', def: '10'),
        _choice('bitwiseOp', 'Bitwise operation',
            'AND|OR|XOR|NOT|SHL|SHR', def: 'AND'),
        _num('shiftAmount', 'Shift amount', def: 1, min: 0, max: 63),
      ];
    case 'password-generator':
      return [
        _num('length', 'Length', def: 20, min: 4, max: 256),
        _num('count', 'How many', def: 5, min: 1, max: 100),
        _bool('upper', 'Uppercase A–Z', def: true),
        _bool('lower', 'Lowercase a–z', def: true),
        _bool('digits', 'Digits 0–9', def: true),
        _bool('symbols', 'Symbols', def: true),
        _bool('ambiguous', 'Allow ambiguous characters'),
      ];
    case 'sql-formatter':
      return [
        _mult('input', 'SQL query',
            def:
                'SELECT u.id, u.name, COUNT(o.id) AS orders FROM users u LEFT JOIN orders o ON o.user_id = u.id WHERE u.active = 1 AND o.created_at > \'2024-01-01\' GROUP BY u.id, u.name ORDER BY orders DESC LIMIT 10'),
        _choice('dialect', 'Dialect',
            'sql|postgresql|mysql|mariadb|sqlite|transactsql|plsql|bigquery|spark',
            def: 'sql'),
        _choice('keywordCase', 'Keyword case', 'upper|lower|preserve',
            def: 'upper'),
        _choice('indentStyle', 'Indent style',
            'standard|tabularLeft|tabularRight', def: 'standard'),
      ];
    case 'string-escape':
      return [
        _mult('input', 'Input', def: 'Hello "world"\nLine 2'),
        _choice('flavor', 'Flavor', 'json|js|sql|unicode', def: 'json'),
        _choice('mode', 'Mode', 'enc|dec', def: 'enc'),
      ];
    case 'timestamp-converter':
      return [
        _txt('input', 'Timestamp / date (blank = now)',
            hint: 'Unix seconds/ms, ISO 8601, RFC 2822, Excel serial…'),
        _choice('format', 'Input format',
            'auto|iso|iso9075|rfc3339|rfc7231|unix|ms|utc|excel',
            def: 'auto'),
      ];
    case 'url-encoder':
      return [
        _mult('input', 'Input', def: 'https://example.com/search?q=hello world&lang=en'),
        _choice('mode', 'Mode', 'enc|dec', def: 'enc'),
      ];
    case 'url-parser':
      return [
        _mult('input', 'URL',
            def:
                'https://user:pass@example.com:8443/path/to/page?q=tpt&lang=en#section',
            rows: 3),
      ];
    case 'uuid-generator':
      return [
        _choice('version', 'Version', 'v4|v1|v3|v5|NIL', def: 'v4'),
        _num('count', 'Count', def: 1, min: 1, max: 100),
        _choice('namespace', 'Namespace (v3/v5)', 'URL|DNS|OID|X500',
            def: 'URL'),
        _txt('name', 'Name (v3/v5)', def: 'example.com'),
      ];
    case 'color-converter':
      return [
        _col('picker', 'Color', def: '#1ea54c'),
        _txt('custom', 'Or enter any color (hex, rgb, hsl, name)',
            def: ''),
      ];
    case 'csv-json':
      return [
        _mult('input', 'CSV / JSON',
            def: 'name,age\nAlice,30\nBob,25', rows: 5),
        _choice('mode', 'Mode', 'c2j|j2c', def: 'c2j'),
        _txt('delim', 'Delimiter', def: ','),
      ];
    case 'xml-formatter':
      return [
        _mult('input', 'XML input',
            def: '<hello><world>foo</world><world>bar</world></hello>'),
        _num('indentSize', 'Indent size', def: 2, min: 0, max: 8),
        _bool('collapseContent', 'Collapse short text content', def: true),
        _choice('mode', 'Mode', 'format|minify', def: 'format'),
      ];
    case 'yaml-prettify':
      return [
        _mult('input', 'YAML input',
            def: 'foo: bar\nlist:\n  name: item\n  price: 42\n'),
        _num('indentSize', 'Indent size', def: 2, min: 1, max: 8),
        _bool('sortKeys', 'Sort keys', def: false),
      ];
    case 'graph-calc':
      return [
        _mult('expression', 'Function(s) of x',
            def: 'x^2', hint: 'One expression per line, optional y= prefix'),
        _num('xMin', 'X minimum', def: -10),
        _num('xMax', 'X maximum', def: 10),
        _num('yMin', 'Y minimum', def: -10),
        _num('yMax', 'Y maximum', def: 10),
        _bool('showGrid', 'Show grid', def: true),
        _bool('showAxes', 'Show axes', def: true),
        _bool('showNumbers', 'Show numbers', def: true),
        _bool('showRoots', 'Find roots'),
        _bool('showTable', 'Show value table'),
        _num('tableXStart', 'Table start', def: -10),
        _num('tableXEnd', 'Table end', def: 10),
        _num('tableXStep', 'Table step', def: 1, min: 0.01),
      ];

    // ── Measurement special ──────────────────────────────────────────
    case 'chronometer':
      return [];
  }
  return const [
    TptField(key: 'input', label: 'Input', kind: TptFieldKind.multiline),
  ];
}

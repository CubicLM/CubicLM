part of '../../text_processing_toolkit_service.dart';

/// Canonical TextProcessing Toolkit catalog (165 tools, 14 categories).
///
/// The metadata line format is `category|slug|name|tagline`, kept compact so
/// the catalog is easy to audit against the reference feature list.
const String _tptCatalogRaw = r'''
Core Tools|text-tracker-remover|Text Tracker & Remover|Search and remove specific words, sentences, or patterns
Core Tools|text-repeater|Text Repeater|Repeat any text with custom separators and output modes
Core Tools|symbol-tracker-multiplier|Symbol Tracker & Multiplier|Analyze symbol frequency and multiply occurrences
Core Tools|symbol-filter-remove|Symbol Filter & Bulk Remove|Filter lines by symbol and remove them selectively
Core Tools|global-text-formatter|Global Text Formatter|Apply bold, italic, case and other formatting globally
Text Utilities|case-converter|Case Converter|Convert between 13 case styles including camel, snake, kebab
Text Utilities|smart-replace|Smart Replace|Advanced multi-pair find and replace with regex support
Text Utilities|whitespace-cleaner|Whitespace Cleaner|Trim, collapse, and normalize whitespace and line endings
Text Utilities|duplicate-remover|Duplicate Remover|Remove duplicate lines or duplicate words from text
Text Utilities|line-tools|Line Tools|Sort, merge, and split lines with multiple strategies
Text Utilities|text-compare|Text Compare|Diff two texts side-by-side at line or word level
Text Utilities|find-replace|Find & Replace|Quick single-pair find and replace with regex support
Text Utilities|remove-duplicate-lines|Remove Duplicate Lines|Remove duplicate lines with case and trim options
Text Utilities|reverse-text|Reverse Text|Reverse text by characters, words, or entire lines
Text Utilities|sort-lines|Sort Lines|Sort lines alphabetically, numerically, by length, or shuffle
Text Utilities|text-statistics|Text Statistics|Comprehensive stats: chars, words, sentences, reading time
Text Utilities|word-frequency|Word Frequency|Count word occurrences with frequency distribution
Text Utilities|word-wrap|Word Wrap|Wrap text to a specified line width
Text Utilities|line-numbering|Line Numbering|Add line numbers with padding and custom separators
Text Utilities|indent-tool|Indent Tool|Add or remove indentation from lines
Text Utilities|prefix-suffix|Prefix / Suffix|Add or remove prefix and suffix from every line
Text Utilities|string-obfuscator|String Obfuscator|Obfuscate/deobfuscate text with Base64, ROT13, XOR, and hex
Text Utilities|numeronym-generator|Numeronym Generator|Generate numeronyms like i18n from long words
Text Utilities|regex-cheatsheet|Regex Cheatsheet|Quick reference for regular expression syntax and patterns
Text Utilities|list-converter|List Converter|Transform lists with trimming, sorting, prefix/suffix, and more
Text Utilities|selective-text-replacer|Selective Text Replacer|Lock selected words and freely edit the rest of your text
Text Utilities|text-editor|Text Editor|Distraction-free Markdown WYSIWYG writer with tables, footnotes, task lists, and export
Text Utilities|font-explorer|Font File Explorer|Explore font file contents
Text Utilities|glyph-browser|Glyph Browser|Browse unicode glyphs
Text Utilities|line-height-calc|Line Height Calculator|Calculate optimal line heights
Text Utilities|paper-sizes|Paper Sizes|Compare and search paper sizes across ISO, US, and more standards
Text Utilities|px-to-rem|PX to REM|Convert pixels to rem and rem to pixels with custom base size
Text Utilities|typography-calc|Typography Calculator|Convert between px, pt, pc, em, rem, inches, mm, cm, agates, and ciceros
Text Utilities|text-scratchpad|Text Scratchpad|A distraction-free text area that auto-saves to local storage
Extractors|url-extractor|URL Extractor|Extract all URLs from a block of text
Extractors|email-extractor|Email Extractor|Extract all email addresses from text
Extractors|phone-extractor|Phone Extractor|Extract phone numbers in common formats
Extractors|hashtag-extractor|Hashtag Extractor|Extract all hashtags from social media text
Extractors|pattern-extractor|Pattern Extractor|Extract emails, URLs, IPs, numbers, dates, and more
Crypto & Security|bcrypt|Bcrypt Hash|Generate and verify bcrypt password hashes
Crypto & Security|encrypt-decrypt|Encrypt/Decrypt|AES encrypt and decrypt text with a password
Crypto & Security|password-strength|Password Strength|Analyze password strength with entropy and feedback
Crypto & Security|hmac-generator|HMAC Generator|Generate HMAC signatures with SHA algorithms
Crypto & Security|rsa-generator|RSA Key Generator|Generate RSA public/private key pairs
Crypto & Security|token-generator|Token Generator|Generate secure random API tokens and keys
Crypto & Security|ulid-generator|ULID Generator|Generate universally unique lexicographically sortable IDs
Crypto & Security|bip39-generator|BIP39 Passphrase|Generate BIP39 mnemonic passphrases
Crypto & Security|otp-generator|OTP Generator|Generate one-time password codes
Crypto & Security|basic-auth|Basic Auth Generator|Generate Basic Authentication header strings
Crypto & Security|pdf-signature-checker|PDF Signature Checker|Verify digital signatures in PDF files
Dev Tools|pdf-preflight|PDF Preflight|Analyse PDFs for print-readiness issues
Dev Tools|imposer|Print Imposer|Impose PDF pages onto print sheets for saddle stitch, perfect bind, gang run, and more
Dev Tools|zine-imposer|Zine Imposer|Make single-sheet zines from images — mini-zine and accordion folds
Converters|roman-numeral|Roman Numeral|Convert between numbers and Roman numerals
Converters|base64-file|Base64 File|Encode files to Base64 or decode Base64 to files
Converters|json-to-xml|JSON ↔ XML|Convert between JSON and XML formats
Converters|xml-to-json|XML ↔ JSON|Convert XML documents to JSON
Converters|json-to-csv|JSON ↔ CSV|Convert between JSON arrays and CSV spreadsheets
Converters|toml-converter|TOML Converter|Convert between TOML and JSON formats
Converters|text-to-binary|Text to ASCII Binary|Convert text to ASCII binary and binary back to text
Converters|text-to-unicode|Text to Unicode|Convert text to Unicode numeric entities and back
Converters|yaml-toml|YAML ↔ TOML|Convert between YAML and TOML formats
Converters|yaml-json|YAML ↔ JSON|Convert between YAML and JSON formats
Converters|doc-converter|Document Converter|Convert documents between Markdown, HTML, Word, EPUB, LaTeX, and more
Web|device-info|Device Info|Display browser and device information
Web|open-graph-gen|OG Meta Generator|Generate Open Graph meta tags for social sharing
Web|meta-tag-genny|Meta Tag Generator|Generate HTML meta tags with social preview
Web|keycode-info|Keycode Info|Detect and display keyboard keycode information
Web|user-agent-parser|User-Agent Parser|Parse and identify browser/OS from user-agent strings
Web|http-status-codes|HTTP Status Codes|Reference for all HTTP status codes with descriptions
Web|json-diff-viewer|JSON Diff Viewer|Compare two JSON objects and highlight differences
Web|mime-types|MIME Types|Lookup MIME types by file extension and vice versa
Web|html-wysiwyg-editor|HTML WYSIWYG Editor|Edit HTML content with a rich text editor
Web|safelink-decoder|Outlook Safelink decoder|Decode Outlook SafeLink links
Web|camera-recorder|Camera Recorder|Record videos and take screenshots using your camera
Dev Tools|json-minify|JSON Minify|Minify JSON by removing whitespace
Dev Tools|docker-run-to-compose|Docker Run to Compose|Convert a docker run command to docker-compose.yml
Images & Videos|qr-code-gen|QR Code Generator|Generate QR codes from text or URLs
Images & Videos|wifi-qr-gen|WiFi QR Code|Generate QR codes for WiFi network access
Images & Videos|barcode-genny|Barcode Genny|Generate Data Matrix, Aztec, PDF417, Code 128, EAN-13, UPC-A and more
Images & Videos|svg-placeholder|SVG Placeholder|Generate customizable SVG placeholder images
Images & Videos|palette-genny|Palette Generator|Generate, lock, edit, and export color palettes with 26 strategies
Images & Videos|background-remover|Background Remover|Remove backgrounds from images automatically using AI
Images & Videos|matte-generator|Matte Generator|Put non-square images on a square matte with blur, solid, or gradient backgrounds
Images & Videos|scroll-generator|Seamless Scroll Generator|Split panoramic images into tiles for Instagram carousel scrolls
Images & Videos|social-cropper|Social Media Cropper|Crop images to platform-specific aspect ratios for Instagram, Bluesky, Threads
Images & Videos|watermarker|Watermarker|Add image watermarks with customizable position, opacity, size, and blend modes
Images & Videos|colour-blindness-sim|Colour Blindness Simulator|Simulate colour vision deficiencies including protanopia, deuteranopia, and tritanopia
Images & Videos|contrast-checker|Contrast Checker|Check and fix WCAG colour contrast ratios between foreground and background
Images & Videos|gradient-genny|Gradient Generator|Create linear, corner, and mesh gradients with interactive colour controls
Images & Videos|harmony-genny|Harmony Generator|Generate colour harmonies using OKLCH-based complementary, analogous, triadic, and more palettes
Images & Videos|palette-collection|Palette Collection|Browse 200+ curated colour palettes from nature, keycaps, movies, art, and design
Images & Videos|palette-extractor|Palette Extractor|Extract colour palettes from images using k-means clustering with 8 strategies
Images & Videos|pixel-picker|Pixel Picker|Pick pixel colours from images with a magnifier and real-time preview
Images & Videos|artwork-enhancer|Artwork Enhancer|Add subtle colour noise to artwork for a more organic look
Images & Videos|tailwind-shades|Tailwind Shade Generator|Generate Tailwind CSS colour shades with OKLCH-based colour science
Images & Videos|favicon-genny|Favicon Generator|Generate favicons in multiple sizes from any image, including .ico
Images & Videos|image-clipper|Image Clipper|Auto-trim transparent edges from PNG images
Images & Videos|image-converter|Image Converter|Convert images between PNG, JPEG, WebP, AVIF, GIF, BMP, TIFF, ICO, and ICNS
Images & Videos|image-splitter|Image Splitter|Split panoramic images into tiles for Instagram carousel scrolls
Images & Videos|image-tracer|Image Tracer|Convert raster images to SVG vector paths with colour quantisation
Images & Videos|paste-image|Paste Image|Paste images from your clipboard and crop them
Images & Videos|placeholder-genny|Placeholder Generator|Generate custom placeholder images in PNG or SVG format
Images & Videos|svg-optimiser|SVG Optimiser|Optimise SVG files with SVGO — reduce file size and clean up code
Development|benchmark-builder|Benchmark Builder|Measure and compare execution time of code suites
Development|git-cheatsheet|Git Cheatsheet|Quick reference for common Git commands
Development|port-generator|Port Generator|Generate random port numbers with common ports reference
Development|crontab-gen|Crontab Generator|Generate and parse cron schedule expressions
Development|chmod-calc|Chmod Calculator|Calculate Unix file permission numeric and symbolic values
Development|email-normalizer|Email Normalizer|Normalize and validate email addresses
Development|tailwind-cheatsheet|Tailwind Cheat Sheet|Quick reference for Tailwind CSS utility classes
Network|ipv4-range-expander|IPv4 Range Expander|Expand an IPv4 range into the smallest CIDR block
Network|ipv4-subnet-calc|IPv4 Subnet Calculator|Calculate subnet masks, network/broadcast addresses, and hosts
Network|ipv4-converter|IPv4 Converter|Convert IPv4 addresses between decimal, hex, binary, and integer
Network|ipv6-generator|IPv6 ULA Generator|Generate random IPv6 Unique Local Addresses
Network|mac-lookup|MAC Address Lookup|Look up vendor and manufacturer info by MAC address
Network|mac-generator|MAC Generator|Generate random MAC addresses in multiple formats
Math|math-evaluator|Math Evaluator|Evaluate mathematical expressions with advanced functions
Math|percentage-calc|Percentage Calculator|Calculate percentages, increases, and decreases
Math|eta-calculator|ETA Calculator|Calculate estimated time of arrival from distance and speed
Math|algebra-calc|Algebra Calculator|Simplify, expand, factor, solve, differentiate and integrate symbolic expressions
Math|sci-calc|Scientific Calculator|Deg/rad trig, log, ln, factorial, constants, and expression history
Measurement|chronometer|Chronometer|Precision stopwatch with lap timing
Measurement|temp-converter|Temperature Converter|Convert between Celsius, Fahrenheit, and Kelvin
Measurement|time-calc|Time Calculator|Unix timestamps, date arithmetic, timezone conversion, and live clocks
Measurement|unit-converter|Unit Converter|Convert between units of length, weight, data, temperature, speed, area, and volume
Data|iban-validator|IBAN Validator|Validate and parse International Bank Account Numbers
Data|phone-formatter|Phone Formatter|Parse and format phone numbers in multiple styles
Dev Tools|regex-playground|Regex Playground|Build, test, and debug regular expressions live
Dev Tools|json-formatter|JSON Formatter|Prettify, minify, and validate JSON with error location
Dev Tools|html-cleaner|HTML Cleaner|Strip tags, decode entities, and sanitize HTML
Dev Tools|markdown-formatter|Markdown Formatter|Format markdown and preview the rendered output
Dev Tools|slug-generator|Slug Generator|Generate clean URL slugs from titles and phrases
Dev Tools|keyword-density|Keyword Density|Analyze keyword frequency and density percentages
Dev Tools|base64-encode|Base64 Encode/Decode|Encode and decode Base64 text
Dev Tools|hash-generator|Hash Generator|Generate SHA-1, SHA-256, SHA-384, SHA-512 hashes
Dev Tools|hex-binary|Hex / Binary|Convert between text, hex, and binary representations
Dev Tools|html-entities|HTML Entities|Encode and decode HTML entities
Dev Tools|jwt-decoder|JWT Decoder|Decode JWT tokens and inspect header/payload/signature
Dev Tools|morse-code|Morse Code|Convert text to and from Morse code
Dev Tools|nato-phonetic|NATO Phonetic|Convert text to NATO phonetic alphabet
Dev Tools|shavian-transliterator|Shavian Transliterator|Convert English text to the Shavian alphabet with gloss, IPA, and phoneme editing
Dev Tools|graph-calc|Graph Calculator|Plot multiple functions, inequalities, pan/zoom, trace points, and zoom presets
Dev Tools|number-base|Base Converter|Convert between bases. Bitwise AND, OR, XOR, NOT, shift operations with 16-bit toggle
Dev Tools|password-generator|Password Generator|Generate secure random passwords
Dev Tools|sql-formatter|SQL Formatter|Format SQL queries for readability
Dev Tools|string-escape|String Escape|Escape and unescape JSON, JS, SQL, and Unicode strings
Dev Tools|timestamp-converter|Timestamp Converter|Convert between Unix timestamps and human-readable dates
Dev Tools|url-encoder|URL Encoder/Decoder|Encode and decode URL components
Dev Tools|url-parser|URL Parser|Parse URLs into protocol, host, path, query parameters
Dev Tools|uuid-generator|UUID Generator|Generate UUID v4 identifiers
Dev Tools|color-converter|Color Converter|Convert between hex, RGB, RGBA, HSL, HSLA color formats
Dev Tools|csv-json|CSV ↔ JSON|Convert between CSV and JSON formats
Dev Tools|xml-formatter|XML Formatter|Pretty-print and format XML documents
Dev Tools|yaml-prettify|YAML Prettify|Pretty-print and format YAML documents
Advanced|invisible-char-detector|Invisible Character Detector|Detect and remove zero-width and hidden characters
Advanced|unicode-cleaner|Unicode Cleaner|Normalize, transliterate, and clean Unicode text
Advanced|emoji-picker|Emoji Picker|Browse and search emojis, copy to clipboard
Advanced|emoji-manager|Emoji Manager|Detect, remove, replace, and extract emojis from text
Advanced|ascii-banner|ASCII Banner|Generate ASCII art banners from text
Advanced|char-frequency|Character Frequency|Analyze character frequency distribution with bar chart
Advanced|cipher|Cipher|Encode and decode Caesar, ROT13, and Atbash ciphers
Advanced|lorem-ipsum|Lorem Ipsum Generator|Generate Lorem Ipsum placeholder text
Advanced|random-picker|Random Picker|Pick random items from a list
Advanced|unicode-inspector|Unicode Inspector|Inspect Unicode codepoints, graphemes, and properties
''';

List<TptTool> _buildTptCatalog() {
  final out = <TptTool>[];
  for (final line in _tptCatalogRaw.split('\n')) {
    if (line.trim().isEmpty) continue;
    final p = line.split('|');
    if (p.length != 4) continue;
    final slug = p[1].trim();
    out.add(
      TptTool(
        category: p[0].trim(),
        slug: slug,
        name: p[2].trim(),
        tagline: p[3].trim(),
        keywords: [
          slug.replaceAll('-', ' '),
          p[2].trim().toLowerCase(),
          p[3].trim().toLowerCase(),
        ],
        fields: tptFieldsFor(slug),
        presentation: tptPresentationFor(slug),
      ),
    );
  }
  return List.unmodifiable(out);
}

/// All 165 TextProcessing Toolkit tools with their declarative input fields.
final List<TptTool> tptTools = _buildTptCatalog();

/// Category display order used by the Toolkit home screen.
const List<String> tptCategories = [
  'Core Tools',
  'Text Utilities',
  'Extractors',
  'Crypto & Security',
  'Converters',
  'Web',
  'Images & Videos',
  'Dev Tools',
  'Advanced',
  'Development',
  'Network',
  'Math',
  'Measurement',
  'Data',
];

/// Look up a tool by slug. Throws [StateError] for unknown slugs.
TptTool tptToolBySlug(String slug) =>
    tptTools.firstWhere((t) => t.slug == slug);

TptPresentation tptPresentationFor(String slug) {
  switch (slug) {
    case 'chronometer':
      return TptPresentation.chronometer;
    case 'camera-recorder':
      return TptPresentation.camera;
    case 'text-editor':
      return TptPresentation.textEditor;
    case 'text-scratchpad':
      return TptPresentation.scratchpad;
    case 'pixel-picker':
      return TptPresentation.pixelPicker;
    case 'html-wysiwyg-editor':
      return TptPresentation.htmlEditor;
    case 'graph-calc':
      return TptPresentation.graph;
    case 'sci-calc':
      return TptPresentation.sciCalc;
    case 'regex-playground':
      return TptPresentation.regexPlayground;
    case 'emoji-picker':
      return TptPresentation.emojiPicker;
    case 'palette-collection':
      return TptPresentation.paletteCollection;
    default:
      return TptPresentation.generic;
  }
}

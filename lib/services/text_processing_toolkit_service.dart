import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Offset, Size;

import 'package:archive/archive.dart';
import 'package:barcode/barcode.dart';
import 'package:bcrypt/bcrypt.dart';
import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart' show rootBundle;
import 'package:image/image.dart' as img;
import 'package:pdf/pdf.dart' as pdf;
import 'package:pdf/widgets.dart' as pw;
import 'package:pointycastle/export.dart' as pc;
import 'package:qr/qr.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart' as sf;
import 'package:unorm_dart/unorm_dart.dart' as unorm;
import 'package:xml/xml.dart';
import 'package:yaml/yaml.dart';

part 'text_processing_toolkit/support/tpt_models.dart';
part 'text_processing_toolkit/support/tpt_catalog.dart';
part 'text_processing_toolkit/support/tpt_fields.dart';
part 'text_processing_toolkit/support/tpt_common.dart';
part 'text_processing_toolkit/support/tpt_text_engine.dart';
part 'text_processing_toolkit/support/tpt_dev_engine.dart';
part 'text_processing_toolkit/support/tpt_dev_tools.dart';
part 'text_processing_toolkit/support/tpt_development.dart';
part 'text_processing_toolkit/support/tpt_converters.dart';
part 'text_processing_toolkit/support/tpt_web_engine.dart';
part 'text_processing_toolkit/support/tpt_advanced_engine.dart';
part 'text_processing_toolkit/support/tpt_network_engine.dart';
part 'text_processing_toolkit/support/tpt_math_engine.dart';
part 'text_processing_toolkit/support/tpt_security_engine.dart';
part 'text_processing_toolkit/support/tpt_media_engine.dart';
part 'text_processing_toolkit/support/tpt_pdf_engine.dart';
part 'text_processing_toolkit/support/tpt_special_engine.dart';

// Per-tool implementations (one file per tool).
part 'text_processing_toolkit/tools/text-tracker-remover.dart';
part 'text_processing_toolkit/tools/text-repeater.dart';
part 'text_processing_toolkit/tools/symbol-tracker-multiplier.dart';
part 'text_processing_toolkit/tools/symbol-filter-remove.dart';
part 'text_processing_toolkit/tools/global-text-formatter.dart';
part 'text_processing_toolkit/tools/case-converter.dart';
part 'text_processing_toolkit/tools/smart-replace.dart';
part 'text_processing_toolkit/tools/whitespace-cleaner.dart';
part 'text_processing_toolkit/tools/duplicate-remover.dart';
part 'text_processing_toolkit/tools/line-tools.dart';
part 'text_processing_toolkit/tools/text-compare.dart';
part 'text_processing_toolkit/tools/find-replace.dart';
part 'text_processing_toolkit/tools/remove-duplicate-lines.dart';
part 'text_processing_toolkit/tools/reverse-text.dart';
part 'text_processing_toolkit/tools/sort-lines.dart';
part 'text_processing_toolkit/tools/text-statistics.dart';
part 'text_processing_toolkit/tools/word-frequency.dart';
part 'text_processing_toolkit/tools/word-wrap.dart';
part 'text_processing_toolkit/tools/line-numbering.dart';
part 'text_processing_toolkit/tools/indent-tool.dart';
part 'text_processing_toolkit/tools/prefix-suffix.dart';
part 'text_processing_toolkit/tools/string-obfuscator.dart';
part 'text_processing_toolkit/tools/numeronym-generator.dart';
part 'text_processing_toolkit/tools/regex-cheatsheet.dart';
part 'text_processing_toolkit/tools/list-converter.dart';
part 'text_processing_toolkit/tools/selective-text-replacer.dart';
part 'text_processing_toolkit/tools/text-editor.dart';
part 'text_processing_toolkit/tools/font-explorer.dart';
part 'text_processing_toolkit/tools/glyph-browser.dart';
part 'text_processing_toolkit/tools/line-height-calc.dart';
part 'text_processing_toolkit/tools/paper-sizes.dart';
part 'text_processing_toolkit/tools/px-to-rem.dart';
part 'text_processing_toolkit/tools/typography-calc.dart';
part 'text_processing_toolkit/tools/text-scratchpad.dart';
part 'text_processing_toolkit/tools/url-extractor.dart';
part 'text_processing_toolkit/tools/email-extractor.dart';
part 'text_processing_toolkit/tools/phone-extractor.dart';
part 'text_processing_toolkit/tools/hashtag-extractor.dart';
part 'text_processing_toolkit/tools/pattern-extractor.dart';
part 'text_processing_toolkit/tools/bcrypt.dart';
part 'text_processing_toolkit/tools/encrypt-decrypt.dart';
part 'text_processing_toolkit/tools/password-strength.dart';
part 'text_processing_toolkit/tools/hmac-generator.dart';
part 'text_processing_toolkit/tools/rsa-generator.dart';
part 'text_processing_toolkit/tools/token-generator.dart';
part 'text_processing_toolkit/tools/ulid-generator.dart';
part 'text_processing_toolkit/tools/bip39-generator.dart';
part 'text_processing_toolkit/tools/otp-generator.dart';
part 'text_processing_toolkit/tools/basic-auth.dart';
part 'text_processing_toolkit/tools/pdf-signature-checker.dart';
part 'text_processing_toolkit/tools/pdf-preflight.dart';
part 'text_processing_toolkit/tools/imposer.dart';
part 'text_processing_toolkit/tools/zine-imposer.dart';
part 'text_processing_toolkit/tools/roman-numeral.dart';
part 'text_processing_toolkit/tools/base64-file.dart';
part 'text_processing_toolkit/tools/json-to-xml.dart';
part 'text_processing_toolkit/tools/xml-to-json.dart';
part 'text_processing_toolkit/tools/json-to-csv.dart';
part 'text_processing_toolkit/tools/toml-converter.dart';
part 'text_processing_toolkit/tools/text-to-binary.dart';
part 'text_processing_toolkit/tools/text-to-unicode.dart';
part 'text_processing_toolkit/tools/yaml-toml.dart';
part 'text_processing_toolkit/tools/yaml-json.dart';
part 'text_processing_toolkit/tools/doc-converter.dart';
part 'text_processing_toolkit/tools/device-info.dart';
part 'text_processing_toolkit/tools/open-graph-gen.dart';
part 'text_processing_toolkit/tools/meta-tag-genny.dart';
part 'text_processing_toolkit/tools/keycode-info.dart';
part 'text_processing_toolkit/tools/user-agent-parser.dart';
part 'text_processing_toolkit/tools/http-status-codes.dart';
part 'text_processing_toolkit/tools/json-diff-viewer.dart';
part 'text_processing_toolkit/tools/mime-types.dart';
part 'text_processing_toolkit/tools/html-wysiwyg-editor.dart';
part 'text_processing_toolkit/tools/safelink-decoder.dart';
part 'text_processing_toolkit/tools/camera-recorder.dart';
part 'text_processing_toolkit/tools/json-minify.dart';
part 'text_processing_toolkit/tools/docker-run-to-compose.dart';
part 'text_processing_toolkit/tools/qr-code-gen.dart';
part 'text_processing_toolkit/tools/wifi-qr-gen.dart';
part 'text_processing_toolkit/tools/barcode-genny.dart';
part 'text_processing_toolkit/tools/svg-placeholder.dart';
part 'text_processing_toolkit/tools/palette-genny.dart';
part 'text_processing_toolkit/tools/background-remover.dart';
part 'text_processing_toolkit/tools/matte-generator.dart';
part 'text_processing_toolkit/tools/scroll-generator.dart';
part 'text_processing_toolkit/tools/social-cropper.dart';
part 'text_processing_toolkit/tools/watermarker.dart';
part 'text_processing_toolkit/tools/colour-blindness-sim.dart';
part 'text_processing_toolkit/tools/contrast-checker.dart';
part 'text_processing_toolkit/tools/gradient-genny.dart';
part 'text_processing_toolkit/tools/harmony-genny.dart';
part 'text_processing_toolkit/tools/palette-collection.dart';
part 'text_processing_toolkit/tools/palette-extractor.dart';
part 'text_processing_toolkit/tools/pixel-picker.dart';
part 'text_processing_toolkit/tools/artwork-enhancer.dart';
part 'text_processing_toolkit/tools/tailwind-shades.dart';
part 'text_processing_toolkit/tools/favicon-genny.dart';
part 'text_processing_toolkit/tools/image-clipper.dart';
part 'text_processing_toolkit/tools/image-converter.dart';
part 'text_processing_toolkit/tools/image-splitter.dart';
part 'text_processing_toolkit/tools/image-tracer.dart';
part 'text_processing_toolkit/tools/paste-image.dart';
part 'text_processing_toolkit/tools/placeholder-genny.dart';
part 'text_processing_toolkit/tools/svg-optimiser.dart';
part 'text_processing_toolkit/tools/benchmark-builder.dart';
part 'text_processing_toolkit/tools/git-cheatsheet.dart';
part 'text_processing_toolkit/tools/port-generator.dart';
part 'text_processing_toolkit/tools/crontab-gen.dart';
part 'text_processing_toolkit/tools/chmod-calc.dart';
part 'text_processing_toolkit/tools/email-normalizer.dart';
part 'text_processing_toolkit/tools/tailwind-cheatsheet.dart';
part 'text_processing_toolkit/tools/ipv4-range-expander.dart';
part 'text_processing_toolkit/tools/ipv4-subnet-calc.dart';
part 'text_processing_toolkit/tools/ipv4-converter.dart';
part 'text_processing_toolkit/tools/ipv6-generator.dart';
part 'text_processing_toolkit/tools/mac-lookup.dart';
part 'text_processing_toolkit/tools/mac-generator.dart';
part 'text_processing_toolkit/tools/math-evaluator.dart';
part 'text_processing_toolkit/tools/percentage-calc.dart';
part 'text_processing_toolkit/tools/eta-calculator.dart';
part 'text_processing_toolkit/tools/algebra-calc.dart';
part 'text_processing_toolkit/tools/sci-calc.dart';
part 'text_processing_toolkit/tools/chronometer.dart';
part 'text_processing_toolkit/tools/temp-converter.dart';
part 'text_processing_toolkit/tools/time-calc.dart';
part 'text_processing_toolkit/tools/unit-converter.dart';
part 'text_processing_toolkit/tools/iban-validator.dart';
part 'text_processing_toolkit/tools/phone-formatter.dart';
part 'text_processing_toolkit/tools/regex-playground.dart';
part 'text_processing_toolkit/tools/json-formatter.dart';
part 'text_processing_toolkit/tools/html-cleaner.dart';
part 'text_processing_toolkit/tools/markdown-formatter.dart';
part 'text_processing_toolkit/tools/slug-generator.dart';
part 'text_processing_toolkit/tools/keyword-density.dart';
part 'text_processing_toolkit/tools/base64-encode.dart';
part 'text_processing_toolkit/tools/hash-generator.dart';
part 'text_processing_toolkit/tools/hex-binary.dart';
part 'text_processing_toolkit/tools/html-entities.dart';
part 'text_processing_toolkit/tools/jwt-decoder.dart';
part 'text_processing_toolkit/tools/morse-code.dart';
part 'text_processing_toolkit/tools/nato-phonetic.dart';
part 'text_processing_toolkit/tools/shavian-transliterator.dart';
part 'text_processing_toolkit/tools/graph-calc.dart';
part 'text_processing_toolkit/tools/number-base.dart';
part 'text_processing_toolkit/tools/password-generator.dart';
part 'text_processing_toolkit/tools/sql-formatter.dart';
part 'text_processing_toolkit/tools/string-escape.dart';
part 'text_processing_toolkit/tools/timestamp-converter.dart';
part 'text_processing_toolkit/tools/url-encoder.dart';
part 'text_processing_toolkit/tools/url-parser.dart';
part 'text_processing_toolkit/tools/uuid-generator.dart';
part 'text_processing_toolkit/tools/color-converter.dart';
part 'text_processing_toolkit/tools/csv-json.dart';
part 'text_processing_toolkit/tools/xml-formatter.dart';
part 'text_processing_toolkit/tools/yaml-prettify.dart';
part 'text_processing_toolkit/tools/invisible-char-detector.dart';
part 'text_processing_toolkit/tools/unicode-cleaner.dart';
part 'text_processing_toolkit/tools/emoji-picker.dart';
part 'text_processing_toolkit/tools/emoji-manager.dart';
part 'text_processing_toolkit/tools/ascii-banner.dart';
part 'text_processing_toolkit/tools/char-frequency.dart';
part 'text_processing_toolkit/tools/cipher.dart';
part 'text_processing_toolkit/tools/lorem-ipsum.dart';
part 'text_processing_toolkit/tools/random-picker.dart';
part 'text_processing_toolkit/tools/unicode-inspector.dart';

/// Native TextProcessing Toolkit service.
///
/// Every tool in [tptTools] is executed by pure Dart logic in the `part`
/// files below. Call [run] with a tool slug and a map of field values;
/// missing values fall back to the declarative defaults in [TptTool.fields].
class TextProcessingToolkitService {
  TextProcessingToolkitService._();

  static List<TptTool> get tools => tptTools;

  static List<String> get categories => tptCategories;

  static TptTool? findTool(String slug) {
    for (final t in tptTools) {
      if (t.slug == slug) return t;
    }
    return null;
  }

  /// Default input map for a tool (used to seed the workbench).
  static Map<String, dynamic> defaultsFor(String slug) {
    final tool = findTool(slug);
    if (tool == null) return {};
    return {
      for (final f in tool.fields) f.key: f.defaultValue,
    };
  }

  /// Run a tool. Never throws: failures are returned as [TptResult.error].
  static Future<TptResult> run(
    String slug,
    Map<String, dynamic> inputs, {
    TptRuntimeData? data,
    int salt = 0,
  }) async {
    final tool = findTool(slug);
    if (tool == null) {
      return TptResult(
        output: '',
        error: 'Unknown tool: $slug',
      );
    }
    final runtime = data ?? await TptRuntimeData.load();
    final merged = <String, dynamic>{
      ...defaultsFor(slug),
      ...inputs,
    };
    try {
      final result = await _runTptTool(slug, merged, runtime, salt);
      // Tools that silently succeed on empty input get a helpful note so
      // the workbench explains the blank output instead of showing nothing.
      if (result.ok &&
          result.output.isEmpty &&
          result.artifacts.isEmpty &&
          result.preview == null) {
        final existing = result.detail?.trim() ?? '';
        return TptResult(
          output: result.output,
          detail: existing.isEmpty
              ? 'Input was empty — nothing to process.'
              : '$existing Input was empty — nothing to process.',
          preview: result.preview,
          artifacts: result.artifacts,
          meta: result.meta,
        );
      }
      return result;
    } catch (e) {
      var msg = e.toString()
          .replaceFirst(RegExp(r'^(Exception|Invalid argument\(s\)):?\s*'), '');
      // Keep errors to one readable line (raw parser errors are multiline).
      msg = msg.split('\n').first.trim();
      if (msg.length > 220) msg = '${msg.substring(0, 217)}...';
      if (msg.isEmpty) msg = 'Something went wrong.';
      return TptResult(output: '[error] $msg', error: msg);
    }
  }
}

Future<TptResult> _runTptTool(
  String slug,
  Map<String, dynamic> v,
  TptRuntimeData data,
  int salt,
) async {
  // Text & core tools
  final text = _runTptTextTool(slug, v);
  if (text != null) return text;
  // Developer, converters, formatters
  final dev = await _runTptDevTool(slug, v, data);
  if (dev != null) return dev;
  // Web / network / data / development reference tools
  final net = await _runTptNetworkTool(slug, v, data);
  if (net != null) return net;
  // Math / measurement
  final mathRes = _runTptMathTool(slug, v);
  if (mathRes != null) return mathRes;
  // Crypto & security
  final sec = await _runTptSecurityTool(slug, v, data, salt);
  if (sec != null) return sec;
  // Images, QR, palettes, PDFs
  final media = await _runTptMediaTool(slug, v, data);
  if (media != null) return media;
  // Special presentation tools (chronometer, camera, editors...)
  final special = await _runTptSpecialTool(slug, v, data);
  if (special != null) return special;
  return TptResult(output: '', error: 'Tool "$slug" is not implemented.');
}

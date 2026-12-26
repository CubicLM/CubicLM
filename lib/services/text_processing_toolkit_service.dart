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

part 'text_processing_toolkit/tpt_models.dart';
part 'text_processing_toolkit/tpt_catalog.dart';
part 'text_processing_toolkit/tpt_fields.dart';
part 'text_processing_toolkit/tpt_common.dart';
part 'text_processing_toolkit/tpt_text_engine.dart';
part 'text_processing_toolkit/tpt_dev_engine.dart';
part 'text_processing_toolkit/tpt_dev_tools.dart';
part 'text_processing_toolkit/tpt_development.dart';
part 'text_processing_toolkit/tpt_converters.dart';
part 'text_processing_toolkit/tpt_web_engine.dart';
part 'text_processing_toolkit/tpt_advanced_engine.dart';
part 'text_processing_toolkit/tpt_network_engine.dart';
part 'text_processing_toolkit/tpt_math_engine.dart';
part 'text_processing_toolkit/tpt_security_engine.dart';
part 'text_processing_toolkit/tpt_media_engine.dart';
part 'text_processing_toolkit/tpt_pdf_engine.dart';
part 'text_processing_toolkit/tpt_special_engine.dart';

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
      return await _runTptTool(slug, merged, runtime, salt);
    } catch (e) {
      final msg = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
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

part of '../../text_processing_toolkit_service.dart';

/// Developer tools, converters, web helpers and advanced text tools.
Future<TptResult?> _runTptDevTool(
  String slug,
  Map<String, dynamic> v,
  TptRuntimeData data,
) async {
  final dev = await _runTptDevToolImpl(slug, v);
  if (dev != null) return dev;
  final development = _runTptDevelopmentTool(slug, v);
  if (development != null) return development;
  final conv = await _runTptConverterTool(slug, v);
  if (conv != null) return conv;
  final web = _runTptWebTool(slug, v);
  if (web != null) return web;
  final adv = _runTptAdvancedTool(slug, v);
  if (adv != null) return adv;
  return null;
}

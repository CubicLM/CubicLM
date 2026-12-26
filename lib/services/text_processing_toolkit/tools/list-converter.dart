part of '../../text_processing_toolkit_service.dart';

/// List Converter — tool implementation (list-converter).

TptResult _tptListConverter(Map<String, dynamic> v) {
  final input = _s(v, 'input');
  final lower = _b(v, 'lowerCase');
  final trim = _b(v, 'trimItems', true);
  final dedupe = _b(v, 'removeDuplicates', true);
  final keepLines = _b(v, 'keepLineBreaks');
  final reverse = _b(v, 'reverseList');
  final sortMode = _s(v, 'sortList', 'none');
  final sep = _s(v, 'separator', ', ');
  final itemPrefix = _s(v, 'itemPrefix');
  final itemSuffix = _s(v, 'itemSuffix');
  final listPrefix = _s(v, 'listPrefix');
  final listSuffix = _s(v, 'listSuffix');

  List<String> parseItems(String s) {
    final out = <String>[];
    for (final line in s.split('\n')) {
      for (final part in line.split(RegExp(r'[,\u060C]'))) {
        var item = trim ? part.trim() : part;
        if (item.isEmpty) continue;
        if (lower) item = item.toLowerCase();
        out.add(item);
      }
    }
    return out;
  }

  var items = parseItems(input);
  if (dedupe) {
    final seen = <String>{};
    items = items.where((i) => seen.add(i)).toList();
  }
  if (reverse) items = items.reversed.toList();
  if (sortMode == 'asc') {
    items = _tptSortStrings(items, 'asc');
  } else if (sortMode == 'desc') {
    items = _tptSortStrings(items, 'desc');
  }
  final formatted = items.map((i) => '$itemPrefix$i$itemSuffix').toList();
  final body = keepLines ? formatted.join('\n') : formatted.join(sep);
  return TptResult(
    output: '$listPrefix$body$listSuffix',
    detail: 'Converted ${formatted.length} list item${formatted.length == 1 ? '' : 's'}.',
  );
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsListConverter() => [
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

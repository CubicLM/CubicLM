part of '../../text_processing_toolkit_service.dart';

/// Line Height Calculator — tool implementation (line-height-calc).

TptResult _tptLineHeightCalc(Map<String, dynamic> v) {
  final fontSize = _d(v, 'fontSize', 16);
  final ratio = _d(v, 'ratio', 1.5);
  final baseFontSize = _d(v, 'baseFontSize', 16);
  final customRatioRaw = _s(v, 'customRatio').trim();
  final reverseTargetRaw = _s(v, 'reverseTarget').trim();
  final previewWidth = _d(v, 'previewWidth', 400);
  final customRatio = double.tryParse(customRatioRaw);
  final target = double.tryParse(reverseTargetRaw);
  final effRatio = customRatio != null && customRatio > 0 ? customRatio : ratio;
  final lineHeightPx = fontSize * effRatio;
  final rem = effRatio;
  final baseLine = baseFontSize * effRatio;
  final out = <String>[
    'Font size:       ${_formatNum(fontSize)} px',
    'Line-height ratio: ${_formatNum(effRatio)}',
    'Line height:     ${_formatNum(lineHeightPx)} px  (${_formatNum(rem, maxDecimals: 4)}em)',
    'Base font size:  ${_formatNum(baseFontSize)} px',
    'Base line height: ${_formatNum(baseLine)} px',
    'Preview width:   ${_formatNum(previewWidth)} px',
    'CSS:             line-height: ${_formatNum(effRatio, maxDecimals: 4)}; font-size: ${_formatNum(fontSize)}px;',
  ];
  if (target != null && target > 0 && fontSize > 0) {
    out.add('Reverse target:  ${_formatNum(target)} px → ratio ${_formatNum(target / fontSize, maxDecimals: 4)}');
  }
  out.add('');
  out.add('Common ratios: 1.2 tight · 1.4 body · 1.5 normal · 1.6 relaxed · 1.8 loose');
  out.add('Formula: line-height = font-size × ratio');
  return TptResult(output: out.join('\n'), detail: 'Line height calculated.');
}

/// Declarative fields for this tool.
List<TptField> _tptFieldsLineHeightCalc() => [
        _num('fontSize', 'Font size (px)', def: 16, min: 1),
        _num('ratio', 'Line-height ratio', def: 1.5, min: 0.5),
        _num('baseFontSize', 'Base font size (px)', def: 16, min: 1),
        _txt('customRatio', 'Custom ratio (optional)'),
        _txt('reverseTarget', 'Reverse: target line height (px)'),
        _num('previewWidth', 'Preview width (px)', def: 400, min: 100),
      ];

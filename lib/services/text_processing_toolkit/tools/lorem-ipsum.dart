part of '../../text_processing_toolkit_service.dart';

/// Lorem Ipsum Generator — tool implementation (lorem-ipsum).

const List<String> _advLoremWords = [
  'lorem', 'ipsum', 'dolor', 'sit', 'amet', 'consectetur', 'adipiscing',
  'elit', 'sed', 'do', 'eiusmod', 'tempor', 'incididunt', 'ut', 'labore',
  'et', 'dolore', 'magna', 'aliqua', 'enim', 'ad', 'minim', 'veniam',
  'quis', 'nostrud', 'exercitation', 'ullamco', 'laboris', 'nisi',
  'aliquip', 'ex', 'ea', 'commodo', 'consequat', 'duis', 'aute', 'irure',
  'in', 'reprehenderit', 'voluptate', 'velit', 'esse', 'cillum',
  'fugiat', 'nulla', 'pariatur', 'excepteur', 'sint', 'occaecat',
  'cupidatat', 'non', 'proident', 'sunt', 'culpa', 'qui', 'officia',
  'deserunt', 'mollit', 'anim', 'id', 'est', 'laborum', 'perspiciatis',
  'unde', 'omnis', 'iste', 'natus', 'error', 'voluptatem', 'accusantium',
  'doloremque', 'laudantium', 'totam', 'rem', 'aperiam', 'eaque', 'ipsa',
  'quae', 'ab', 'illo', 'inventore', 'veritatis', 'quasi', 'architecto',
  'beatae', 'vitae', 'dicta', 'explicabo', 'nemo', 'ipsam', 'quia',
  'voluptas', 'aspernatur', 'odit', 'aut', 'fugit', 'sed', 'quia',
  'consequuntur', 'magni', 'dolores', 'eos', 'ratione', 'sequi',
  'nesciunt', 'neque', 'porro', 'quisquam', 'facere', 'possumus',
  'omnis', 'voluptatem', 'quasi', 'arkitecto',
];

TptResult _advLoremIpsum(Map<String, dynamic> v) {
  final paragraphs = _i(v, 'paragraphs', 2).clamp(1, 50);
  var sMin = _i(v, 'sentencesMin', 3).clamp(1, 30);
  var sMax = _i(v, 'sentencesMax', 6).clamp(1, 40);
  if (sMax < sMin) sMax = sMin;
  var wMin = _i(v, 'wordsMin', 8).clamp(2, 40);
  var wMax = _i(v, 'wordsMax', 15).clamp(2, 60);
  if (wMax < wMin) wMax = wMin;
  final startLorem = _b(v, 'startWithLorem', true);
  final asHtml = _b(v, 'asHTML');
  final rnd = math.Random();
  final paras = <String>[];
  for (var p = 0; p < paragraphs; p++) {
    final sentenceCount = sMin + (sMax == sMin ? 0 : rnd.nextInt(sMax - sMin + 1));
    final sentences = <String>[];
    for (var sIdx = 0; sIdx < sentenceCount; sIdx++) {
      final wordCount = wMin + (wMax == wMin ? 0 : rnd.nextInt(wMax - wMin + 1));
      final words = <String>[];
      for (var w = 0; w < wordCount; w++) {
        words.add(_advLoremWords[rnd.nextInt(_advLoremWords.length)]);
      }
      var sentence = words.join(' ');
      sentence = '${sentence[0].toUpperCase()}${sentence.substring(1)}.';
      sentences.add(sentence);
    }
    var para = sentences.join(' ');
    if (startLorem && p == 0) {
      para = para.replaceFirst(
        RegExp(r'^[^.]*\.'),
        'Lorem ipsum dolor sit amet, consectetur adipiscing elit.',
      );
    }
    paras.add(asHtml ? '<p>$para</p>' : para);
  }
  final out = paras.join('\n\n');
  return TptResult(
    output: out,
    detail: 'Generated $paragraphs paragraph${paragraphs == 1 ? '' : 's'} of lorem ipsum${asHtml ? ' as HTML' : ''}.',
    meta: {'paragraphs': paragraphs, 'asHTML': asHtml},
  );
}

// ── Random picker ────────────────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsLoremIpsum() => [
        _num('paragraphs', 'Paragraphs', def: 2, min: 1, max: 50),
        _num('sentencesMin', 'Min sentences', def: 3, min: 1, max: 30),
        _num('sentencesMax', 'Max sentences', def: 6, min: 1, max: 40),
        _num('wordsMin', 'Min words', def: 8, min: 2, max: 40),
        _num('wordsMax', 'Max words', def: 15, min: 2, max: 60),
        _bool('startWithLorem', 'Start with “Lorem ipsum”', def: true),
        _bool('asHTML', 'Output HTML'),
      ];

part of '../text_processing_toolkit_service.dart';

/// Special-presentation tools. These have dedicated interactive screens;
/// this runner backs them (search, stats, fallbacks) so `run()` works for
/// every slug in the catalog.
Future<TptResult?> _runTptSpecialTool(
  String slug,
  Map<String, dynamic> v,
  TptRuntimeData data,
) async {
  switch (slug) {
    case 'chronometer':
      return _specialChronometer(v);
    case 'camera-recorder':
      return _specialCamera(v);
    case 'text-editor':
    case 'text-scratchpad':
      return _specialTextEditor(slug, v);
    case 'html-wysiwyg-editor':
      return _specialHtmlEditor(v);
    case 'pixel-picker':
      return _specialPixelPicker(v);
    case 'emoji-picker':
      return _specialEmojiPicker(v);
    case 'sci-calc':
      return _mathSciCalc(v);
  }
  return null;
}

TptResult _specialChronometer(Map<String, dynamic> v) {
  final elapsedRaw = _s(v, 'elapsed').trim();
  final elapsed = double.tryParse(elapsedRaw);
  if (elapsed != null && elapsed >= 0) {
    final totalMs = (elapsed * 1000).round();
    final mins = totalMs ~/ 60000;
    final secs = (totalMs % 60000) ~/ 1000;
    final ms = totalMs % 1000;
    return TptResult(
      output: '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}.${ms.toString().padLeft(3, '0')}',
      detail: 'Formatted elapsed time.',
      meta: {'elapsedSeconds': elapsed},
    );
  }
  return const TptResult(
    output:
        'Chronometer — use the on-screen stopwatch to time laps. It keeps running time, lap splits and total elapsed, and can export the lap list as text.',
    detail: 'Interactive stopwatch screen.',
  );
}

TptResult _specialCamera(Map<String, dynamic> v) {
  final file = _f(v, 'image');
  if (file != null && file.bytes.isNotEmpty) {
    final image = img.decodeImage(file.bytes);
    if (image != null) {
      return TptResult(
        output: 'Captured image: ${image.width}×${image.height} px (${file.bytes.length} bytes).',
        detail: 'Camera capture received.',
        artifacts: [
          TptArtifact(name: 'capture.png', bytes: file.bytes, mime: 'image/png'),
        ],
        preview: TptPreview(kind: 'image', imageBytes: file.bytes),
      );
    }
  }
  return const TptResult(
    output:
        'Camera recorder — use the dedicated camera screen to capture a photo. Captures can be saved or shared from there.',
    detail: 'Interactive camera screen.',
  );
}

TptResult _specialTextEditor(String slug, Map<String, dynamic> v) {
  final text = _s(v, 'input');
  final words = text
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .length;
  final lines = text.isEmpty ? 0 : text.split('\n').length;
  final minutes = words / 200;
  final reading = minutes < 1
      ? '< 1 min read'
      : '${minutes.toStringAsFixed(1)} min read';
  final name = slug == 'text-editor' ? 'Text editor' : 'Scratchpad';
  return TptResult(
    output: text,
    detail: '$name — $words words, $lines lines, ${text.runes.length} characters ($reading).',
    meta: {
      'words': words,
      'lines': lines,
      'characters': text.runes.length,
      'slug': slug,
    },
  );
}

TptResult _specialHtmlEditor(Map<String, dynamic> v) {
  final html = _s(v, 'input');
  if (html.trim().isEmpty) {
    return const TptResult(
      output: '',
      detail: 'HTML editor is empty.',
    );
  }
  final plain = _stripHtmlTags(html);
  return TptResult(
    output: html,
    detail: 'HTML document (${utf8.encode(html).length} bytes); extracted text: ${plain.runes.length} characters.',
    meta: {'text': plain, 'characters': plain.runes.length},
  );
}

TptResult _specialPixelPicker(Map<String, dynamic> v) {
  final colorRaw = _s(v, 'color').trim();
  final file = _f(v, 'image');
  if (colorRaw.isNotEmpty) {
    final color = _parseColor(colorRaw);
    final hsl = _rgbToHsl(color);
    final hsv = _rgbToHsv(color);
    return TptResult(
      output:
          'HEX:  ${color.hex()}\nRGB:  rgb(${color.r}, ${color.g}, ${color.b})\nRGBA: rgba(${color.r}, ${color.g}, ${color.b}, ${color.a.toStringAsFixed(2)})\nHSL:  hsl(${hsl[0].round()}, ${(hsl[1] * 100).round()}%, ${(hsl[2] * 100).round()}%)\nHSV:  hsv(${hsv[0].round()}, ${(hsv[1] * 100).round()}%, ${(hsv[2] * 100).round()}%)',
      detail: 'Colour details for ${color.hex()}.',
      preview: TptPreview(kind: 'swatches', colors: [color.hex()]),
      meta: {'hex': color.hex(), 'r': color.r, 'g': color.g, 'b': color.b},
    );
  }
  if (file != null && file.bytes.isNotEmpty) {
    final image = img.decodeImage(file.bytes);
    if (image != null) {
      final center = image.getPixel(image.width ~/ 2, image.height ~/ 2);
      final color = _Rgb(center.r.toInt(), center.g.toInt(), center.b.toInt());
      return TptResult(
        output:
            'Centre pixel: ${color.hex()}  rgb(${color.r}, ${color.g}, ${color.b})\nImage: ${image.width}×${image.height} px. Tap a pixel in the picker screen for exact coordinates.',
        detail: 'Centre-pixel colour ${color.hex()}.',
        preview: TptPreview(kind: 'swatches', colors: [color.hex()]),
        meta: {'hex': color.hex()},
      );
    }
  }
  return const TptResult(
    output:
        'Pixel picker — open an image and tap any pixel to copy its HEX/RGB values with coordinates.',
    detail: 'Interactive pixel picker screen.',
  );
}

// ── Emoji picker dataset ─────────────────────────────────────────────────

class _SpecialEmoji {
  final String emoji;
  final String name;
  final List<String> keywords;
  const _SpecialEmoji(this.emoji, this.name, this.keywords);
}

const List<_SpecialEmoji> _specialEmojis = [
  _SpecialEmoji('😀', 'grinning face', ['happy', 'smile', 'joy']),
  _SpecialEmoji('😄', 'grinning smiling eyes', ['happy', 'joy']),
  _SpecialEmoji('😁', 'beaming face', ['smile', 'teeth']),
  _SpecialEmoji('😂', 'face with tears of joy', ['laugh', 'cry', 'lol']),
  _SpecialEmoji('🤣', 'rolling on floor laughing', ['rofl', 'laugh']),
  _SpecialEmoji('😊', 'smiling face with smiling eyes', ['blush', 'warm', 'happy']),
  _SpecialEmoji('😍', 'smiling face with heart eyes', ['love', 'heart']),
  _SpecialEmoji('😘', 'face blowing a kiss', ['kiss', 'love']),
  _SpecialEmoji('😎', 'smiling face with sunglasses', ['cool', 'sunglasses']),
  _SpecialEmoji('🤔', 'thinking face', ['think', 'hmm']),
  _SpecialEmoji('🤨', 'face with raised eyebrow', ['suspicious', 'doubt']),
  _SpecialEmoji('😐', 'neutral face', ['meh', 'neutral']),
  _SpecialEmoji('😑', 'expressionless face', ['blank']),
  _SpecialEmoji('😶', 'face without mouth', ['silent']),
  _SpecialEmoji('🙄', 'face with rolling eyes', ['eye roll', 'annoyed']),
  _SpecialEmoji('😏', 'smirking face', ['smirk']),
  _SpecialEmoji('😌', 'relieved face', ['calm', 'relaxed']),
  _SpecialEmoji('😴', 'sleepy face', ['tired', 'sleep']),
  _SpecialEmoji('😷', 'face with medical mask', ['sick', 'mask']),
  _SpecialEmoji('🤒', 'face with thermometer', ['fever', 'sick']),
  _SpecialEmoji('🤕', 'face with head-bandage', ['hurt', 'sick']),
  _SpecialEmoji('🥳', 'partying face', ['party', 'celebrate']),
  _SpecialEmoji('🥺', 'pleading face', ['please', 'cute', 'puppy']),
  _SpecialEmoji('😢', 'crying face', ['sad', 'tear']),
  _SpecialEmoji('😭', 'loudly crying face', ['sob', 'cry']),
  _SpecialEmoji('😱', 'face screaming in fear', ['scared', 'shock']),
  _SpecialEmoji('😡', 'pouting face', ['angry', 'mad']),
  _SpecialEmoji('🤯', 'exploding head', ['mind blown', 'wow']),
  _SpecialEmoji('🥴', 'woozy face', ['dizzy', 'drunk']),
  _SpecialEmoji('👍', 'thumbs up', ['like', 'approve', 'yes']),
  _SpecialEmoji('👎', 'thumbs down', ['dislike', 'no']),
  _SpecialEmoji('👏', 'clapping hands', ['applause', 'bravo']),
  _SpecialEmoji('🙌', 'raising hands', ['celebrate', 'praise']),
  _SpecialEmoji('🙏', 'folded hands', ['pray', 'thanks', 'please']),
  _SpecialEmoji('💪', 'flexed biceps', ['strong', 'muscle']),
  _SpecialEmoji('👋', 'waving hand', ['hello', 'hi', 'bye']),
  _SpecialEmoji('🤝', 'handshake', ['deal', 'agree']),
  _SpecialEmoji('✌️', 'victory hand', ['peace', 'victory', 'two']),
  _SpecialEmoji('🤞', 'crossed fingers', ['luck', 'hope']),
  _SpecialEmoji('👀', 'eyes', ['look', 'watch', 'see']),
  _SpecialEmoji('❤️', 'red heart', ['love', 'heart']),
  _SpecialEmoji('🧡', 'orange heart', ['love', 'heart']),
  _SpecialEmoji('💛', 'yellow heart', ['love', 'heart']),
  _SpecialEmoji('💚', 'green heart', ['love', 'heart']),
  _SpecialEmoji('💙', 'blue heart', ['love', 'heart']),
  _SpecialEmoji('💜', 'purple heart', ['love', 'heart']),
  _SpecialEmoji('🖤', 'black heart', ['love', 'heart', 'dark']),
  _SpecialEmoji('💔', 'broken heart', ['sad', 'breakup']),
  _SpecialEmoji('💯', 'hundred points', ['100', 'perfect', 'score']),
  _SpecialEmoji('🔥', 'fire', ['hot', 'lit', 'trend']),
  _SpecialEmoji('⭐', 'star', ['favorite', 'rating']),
  _SpecialEmoji('✨', 'sparkles', ['shine', 'magic', 'new']),
  _SpecialEmoji('⚡', 'high voltage', ['energy', 'fast', 'electric']),
  _SpecialEmoji('💥', 'collision', ['boom', 'impact']),
  _SpecialEmoji('🎉', 'party popper', ['party', 'celebrate', 'confetti']),
  _SpecialEmoji('🎊', 'confetti ball', ['party', 'celebrate']),
  _SpecialEmoji('🎂', 'birthday cake', ['birthday', 'cake', 'party']),
  _SpecialEmoji('🍕', 'pizza', ['food', 'pizza']),
  _SpecialEmoji('🍔', 'hamburger', ['food', 'burger']),
  _SpecialEmoji('🍟', 'french fries', ['food', 'fries']),
  _SpecialEmoji('🌮', 'taco', ['food', 'mexican']),
  _SpecialEmoji('🍣', 'sushi', ['food', 'japanese', 'fish']),
  _SpecialEmoji('🍩', 'doughnut', ['food', 'dessert', 'sweet']),
  _SpecialEmoji('🍦', 'soft ice cream', ['food', 'dessert', 'icecream']),
  _SpecialEmoji('☕', 'hot beverage', ['coffee', 'tea', 'drink']),
  _SpecialEmoji('🍺', 'beer mug', ['beer', 'drink', 'party']),
  _SpecialEmoji('🍷', 'wine glass', ['wine', 'drink']),
  _SpecialEmoji('🐶', 'dog face', ['dog', 'puppy', 'pet']),
  _SpecialEmoji('🐱', 'cat face', ['cat', 'kitten', 'pet']),
  _SpecialEmoji('🦁', 'lion', ['animal', 'wild', 'king']),
  _SpecialEmoji('🐼', 'panda', ['animal', 'bear', 'cute']),
  _SpecialEmoji('🦄', 'unicorn', ['magic', 'mythical', 'rainbow']),
  _SpecialEmoji('🐸', 'frog', ['animal', 'green']),
  _SpecialEmoji('🦋', 'butterfly', ['insect', 'pretty', 'spring']),
  _SpecialEmoji('🐢', 'turtle', ['animal', 'slow']),
  _SpecialEmoji('🐙', 'octopus', ['animal', 'sea']),
  _SpecialEmoji('🌸', 'cherry blossom', ['flower', 'spring', 'sakura']),
  _SpecialEmoji('🌻', 'sunflower', ['flower', 'summer']),
  _SpecialEmoji('🌹', 'rose', ['flower', 'love', 'red']),
  _SpecialEmoji('🌍', 'globe Europe-Africa', ['earth', 'world', 'planet']),
  _SpecialEmoji('🌙', 'crescent moon', ['night', 'moon', 'sleep']),
  _SpecialEmoji('☀️', 'sun', ['sunny', 'day', 'weather']),
  _SpecialEmoji('🌈', 'rainbow', ['colorful', 'pride', 'weather']),
  _SpecialEmoji('☁️', 'cloud', ['weather', 'sky']),
  _SpecialEmoji('🌧️', 'cloud with rain', ['rain', 'weather']),
  _SpecialEmoji('⛄', 'snowman', ['winter', 'snow', 'christmas']),
  _SpecialEmoji('💡', 'light bulb', ['idea', 'electric', 'bright']),
  _SpecialEmoji('📚', 'books', ['read', 'study', 'books']),
  _SpecialEmoji('💻', 'laptop', ['computer', 'code', 'work']),
  _SpecialEmoji('📱', 'mobile phone', ['phone', 'mobile']),
  _SpecialEmoji('🎧', 'headphone', ['music', 'audio', 'listen']),
  _SpecialEmoji('🎮', 'video game', ['gaming', 'controller', 'play']),
  _SpecialEmoji('⚽', 'soccer ball', ['sports', 'football', 'soccer']),
  _SpecialEmoji('🏀', 'basketball', ['sports', 'basketball']),
  _SpecialEmoji('🚗', 'automobile', ['car', 'vehicle', 'drive']),
  _SpecialEmoji('✈️', 'airplane', ['travel', 'flight', 'plane']),
  _SpecialEmoji('🚀', 'rocket', ['space', 'launch', 'fast', 'startup']),
  _SpecialEmoji('🏠', 'house', ['home', 'house']),
  _SpecialEmoji('💰', 'money bag', ['money', 'rich', 'cash']),
  _SpecialEmoji('💎', 'gem stone', ['diamond', 'jewel', 'rich']),
  _SpecialEmoji('🏆', 'trophy', ['winner', 'champion', 'award']),
  _SpecialEmoji('🎁', 'wrapped gift', ['gift', 'present', 'birthday']),
  _SpecialEmoji('🎈', 'balloon', ['party', 'birthday', 'celebrate']),
  _SpecialEmoji('🧸', 'teddy bear', ['toy', 'cute', 'bear']),
  _SpecialEmoji('👑', 'crown', ['king', 'queen', 'royal', 'winner']),
  _SpecialEmoji('✅', 'check mark button', ['done', 'ok', 'yes', 'correct']),
  _SpecialEmoji('❌', 'cross mark', ['no', 'wrong', 'error']),
  _SpecialEmoji('⚠️', 'warning', ['alert', 'warning', 'caution']),
  _SpecialEmoji('ℹ️', 'information', ['info', 'help']),
  _SpecialEmoji('🔍', 'magnifying glass tilted left', ['search', 'find', 'look']),
  _SpecialEmoji('🗓️', 'calendar', ['date', 'schedule', 'plan']),
  _SpecialEmoji('⏰', 'alarm clock', ['time', 'alarm', 'wake']),
  _SpecialEmoji('📷', 'camera', ['photo', 'picture', 'capture']),
  _SpecialEmoji('🎵', 'musical note', ['music', 'song', 'note']),
  _SpecialEmoji('💬', 'speech balloon', ['chat', 'message', 'talk']),
  _SpecialEmoji('📣', 'megaphone', ['announce', 'loud', 'alert']),
];

TptResult _specialEmojiPicker(Map<String, dynamic> v) {
  final query = _s(v, 'search').trim().toLowerCase();
  final matches = _specialEmojis.where((e) {
    if (query.isEmpty) return true;
    return e.name.toLowerCase().contains(query) ||
        e.keywords.any((k) => k.contains(query)) ||
        e.emoji == query;
  }).toList();
  final sb = StringBuffer();
  if (matches.isEmpty) {
    sb.writeln('No emojis match "$query". Try “heart”, “food”, or “happy”.');
  } else {
    for (final e in matches) {
      sb.writeln('${e.emoji}  ${e.name}');
    }
  }
  return TptResult(
    output: sb.toString().trimRight(),
    detail: '${matches.length} emoji${matches.length == 1 ? '' : 's'}${query.isEmpty ? '' : ' matching "$query"'} available.',
    meta: {
      'count': matches.length,
      'emojis': [for (final e in matches) e.emoji],
      'names': [for (final e in matches) e.name],
    },
  );
}

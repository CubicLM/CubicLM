import 'package:flutter_test/flutter_test.dart';
import 'package:cubiclm/controllers/translator_controller.dart';

void main() {
  group('language catalog', () {
    test('labelOf resolves auto, known and unknown ids', () {
      expect(translatorLabelOf('auto'), 'Auto');
      expect(translatorLabelOf('en'), 'English');
      expect(translatorLabelOf('bn'), 'Bengali (Bangla)');
      expect(translatorLabelOf('xx'), 'xx');
      expect(TranslatorController.labelOf('hi'), 'Hindi');
    });

    test('native names and RTL flags', () {
      final bn = translatorLanguages.firstWhere((l) => l.id == 'bn');
      expect(bn.nativeName, 'বাংলা');
      expect(bn.isRtl, isFalse);
      expect(translatorIsRtl('ar'), isTrue);
      expect(translatorIsRtl('ur'), isTrue);
      expect(translatorIsRtl('en'), isFalse);
      expect(translatorLocaleId('bn'), 'bn-BD');
      expect(translatorLocaleId('vi'), 'vi-VN');
      expect(translatorLocaleId('xx'), 'en-US');
    });
  });

  group('prompt builder', () {
    test('generic prompt asks for translation only', () {
      final p = buildTranslationPrompt(
          sourceLabel: 'Hindi', targetLabel: 'English', text: 'नमस्ते');
      expect(p, contains('from Hindi to English'));
      expect(p, contains('Output ONLY the translation'));
      expect(p, contains('नमस्ते'));
    });

    test('tone instruction follows the tone chip', () {
      final formal = buildTranslationPrompt(
          sourceLabel: 'English',
          targetLabel: 'Bengali (Bangla)',
          text: 'hi',
          tone: 'formal');
      expect(formal, contains('formal, respectful register'));
      final casual = buildTranslationPrompt(
          sourceLabel: 'English',
          targetLabel: 'Bengali (Bangla)',
          text: 'hi',
          tone: 'casual');
      expect(casual, contains('casual, friendly spoken register'));
    });

    test('bn-en pair gets chalit guidance', () {
      final p = buildTranslationPrompt(
          sourceLabel: 'English',
          targetLabel: 'Bengali (Bangla)',
          text: 'Thank you very much',
          sourceId: 'en',
          targetId: 'bn');
      expect(p, contains('chalit-bhasha'));
      expect(p, contains('placeholders'));
    });

    test('Banglish input is called out for bn target/source', () {
      final p = buildTranslationPrompt(
          sourceLabel: 'Bengali (Bangla)',
          targetLabel: 'English',
          text: 'ami kalke barite jacchi',
          sourceId: 'bn',
          targetId: 'en');
      expect(p, contains('Banglish'));
      expect(p, contains('do not transliterate'));
    });

    test('plain English does not trigger the Banglish note', () {
      final p = buildTranslationPrompt(
          sourceLabel: 'English',
          targetLabel: 'Bengali (Bangla)',
          text: 'I am going home tomorrow',
          sourceId: 'en',
          targetId: 'bn');
      expect(p, isNot(contains('Banglish — Bengali')));
    });
  });

  group('output cleanup', () {
    test('strips exact input echo', () {
      expect(cleanTranslationOutput('hello world\n\nनमस्ते दुनिया', 'hello world'),
          'नमस्ते दुनिया');
    });

    test('strips surrounding quotes and fences', () {
      expect(cleanTranslationOutput('"Bonjour"', 'Hello'), 'Bonjour');
      expect(cleanTranslationOutput('```\nBonjour\n```', 'Hello'), 'Bonjour');
      expect(cleanTranslationOutput('```fr\nBonjour\n```', 'Hello'), 'Bonjour');
      expect(cleanTranslationOutput('**Bonjour**', 'Hello'), 'Bonjour');
    });

    test('strips preamble lines', () {
      expect(
          cleanTranslationOutput('Here is the translation:\nBonjour', 'Hello'),
          'Bonjour');
      expect(cleanTranslationOutput('Translation: Bonjour', 'Hello'), 'Bonjour');
      expect(cleanTranslationOutput('অনুবাদ: হ্যালো', 'Hello'), 'হ্যালো');
    });

    test('preserves paragraphs', () {
      expect(cleanTranslationOutput('Line one.\n\nLine two.', 'x'),
          'Line one.\n\nLine two.');
    });

    test('strips think reasoning blocks from final output', () {
      expect(
          cleanTranslationOutput(
              '<think>The user wants a greeting.</think>Bonjour', 'Hello'),
          'Bonjour');
      expect(
          cleanTranslationOutput(
              '<thinking>plan</thinking>\nহ্যালো', 'Hello'),
          'হ্যালো');
      // Unclosed reasoning (truncated before any translation) → empty.
      expect(cleanTranslationOutput('<think>still thinking', 'Hello'), '');
    });

    test('streaming cleanup hides in-progress think blocks', () {
      expect(cleanStreamingTranslationOutput('<think>plan', 'hi'), '');
      expect(
          cleanStreamingTranslationOutput(
              '<think>plan</think>Bon', 'hi'),
          'Bon');
    });

    test('streaming cleanup hides empty preamble and opening fence', () {
      expect(cleanStreamingTranslationOutput('Here is the translation:', 'hi'),
          '');
      expect(cleanStreamingTranslationOutput('```\nBon', 'hi'), 'Bon');
      expect(cleanStreamingTranslationOutput('"Bon', 'hi'), 'Bon');
    });
  });

  group('chunking', () {
    test('short text is a single chunk', () {
      final chunks = chunkTextForTranslation('Hello world.');
      expect(chunks, hasLength(1));
      expect(chunks.single.text, 'Hello world.');
    });

    test('long multi-paragraph text splits and reconstructs', () {
      final p1 = List.filled(60, 'word').join(' ');
      final p2 = List.filled(60, 'term').join(' ');
      final text = '$p1\n\n$p2';
      final chunks = chunkTextForTranslation(text, maxChars: 200);
      expect(chunks.length, greaterThan(1));
      for (final c in chunks) {
        expect(c.text.length, lessThanOrEqualTo(200));
      }
      final rebuilt = chunks.map((c) => c.text + c.separatorAfter).join();
      expect(rebuilt, text);
    });

    test('empty text yields no chunks', () {
      expect(chunkTextForTranslation('   '), isEmpty);
    });
  });

  group('detection', () {
    test('script detection for non-Latin languages', () {
      expect(detectScriptLanguageId('আমি ভাত খাই'), 'bn');
      expect(detectScriptLanguageId('मैं खाना खाता हूं'), 'hi');
      expect(detectScriptLanguageId('مرحبا بالعالم'), 'ar');
      expect(detectScriptLanguageId('ٹیلی فون'), 'ur');
      expect(detectScriptLanguageId('你好世界'), 'zh');
      expect(detectScriptLanguageId('こんにちは'), 'ja');
      expect(detectScriptLanguageId('안녕하세요'), 'ko');
      expect(detectScriptLanguageId('สวัสดีครับ'), 'th');
      expect(detectScriptLanguageId('Привет мир'), 'ru');
    });

    test('Latin and empty text are not script-detected', () {
      expect(detectScriptLanguageId('Hello world'), isNull);
      expect(detectScriptLanguageId(''), isNull);
    });

    test('Banglish heuristic', () {
      expect(looksLikeBanglish('ami kalke barite jacchi, tumi ascho?'), isTrue);
      expect(looksLikeBanglish('I am going home tomorrow'), isFalse);
      expect(looksLikeBanglish('আমি কালকে বাড়িতে যাচ্ছি'), isFalse);
    });

    test('token estimate is clamped', () {
      expect(estimateTranslationMaxTokens('hi'), 256);
      expect(estimateTranslationMaxTokens('x' * 5000), 2048);
      expect(estimateTranslationMaxTokens('x' * 200), greaterThan(256));
    });
  });

  group('history item', () {
    test('round-trips through map and keys match', () {
      const item = TranslatorHistoryItem(
        sourceId: 'en',
        targetId: 'bn',
        sourceText: 'Hello',
        translation: 'হ্যালো',
        tone: 'formal',
        createdAtMs: 42,
      );
      final back = TranslatorHistoryItem.fromMap(item.toMap());
      expect(back.sourceId, 'en');
      expect(back.targetId, 'bn');
      expect(back.sourceText, 'Hello');
      expect(back.translation, 'হ্যালো');
      expect(back.tone, 'formal');
      expect(back.createdAtMs, 42);
      expect(back.key, item.key);
    });
  });
}

import 'package:get/get.dart';

part 'app_translations_ar.dart';
part 'app_translations_bn.dart';
part 'app_translations_de.dart';
part 'app_translations_en.dart';
part 'app_translations_es.dart';
part 'app_translations_fr.dart';
part 'app_translations_hi.dart';
part 'app_translations_id.dart';
part 'app_translations_ja.dart';
part 'app_translations_ko.dart';
part 'app_translations_pt.dart';
part 'app_translations_ru.dart';
part 'app_translations_tr.dart';
part 'app_translations_ur.dart';
part 'app_translations_zh.dart';

class AppTranslations extends Translations {
  @override
  Map<String, Map<String, String>> get keys => {
        'en': {..._english, ..._translatorEn},
        'bn': {..._bangla, ..._translatorBn},
        'hi': {..._hindi, ..._translatorEn},
        'ar': {..._arabic, ..._translatorEn},
        'zh': {..._chinese, ..._translatorEn},
        'es': {..._spanish, ..._translatorEn},
        'fr': {..._french, ..._translatorEn},
        'ja': {..._japanese, ..._translatorEn},
        'ko': {..._korean, ..._translatorEn},
        'pt': {..._portuguese, ..._translatorEn},
        'de': {..._german, ..._translatorEn},
        'tr': {..._turkish, ..._translatorEn},
        'id': {..._indonesian, ..._translatorEn},
        'ru': {..._russian, ..._translatorEn},
        'ur': {..._urdu, ..._translatorEn},
      };

  // CubicTranslator strings. English + Bangla translated; other locales
  // reuse the English map (parity-safe, falls back gracefully).
  static const _translatorEn = {
    'translator_title': 'CubicTranslator',
    'translator_enter_hint': 'Enter text to translate…',
    'translator_translate': 'Translate',
    'translator_stop': 'Stop',
    'translator_translating': 'Translating…',
    'translator_output_hint': 'Translation will appear here.',
  };

  static const _translatorBn = {
    'translator_title': 'CubicTranslator',
    'translator_enter_hint': 'অনুবাদ করতে টেক্সট লিখুন…',
    'translator_translate': 'অনুবাদ করুন',
    'translator_stop': 'থামান',
    'translator_translating': 'অনুবাদ হচ্ছে…',
    'translator_output_hint': 'অনুবাদ এখানে দেখা যাবে।',
  };

}


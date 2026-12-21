/// Translator language catalog.
///
/// Split from `translator_controller.dart` - behavior is unchanged.
/// Contains: TranslatorLanguage, translatorLanguages, translatorLabelOf,
///   translatorLocaleId, translatorIsRtl
part of '../translator_controller.dart';

/// A translatable language (stable id + display label + native name).
class TranslatorLanguage {
  final String id;
  final String label;

  /// Name in the language itself (বাংলা, हिन्दी…) — shown in the picker
  /// so users pick by the script they read, not the English label.
  final String nativeName;

  const TranslatorLanguage(this.id, this.label, [this.nativeName = '']);

  bool get isRtl => translatorIsRtl(id);
}

/// All languages CubicTranslator can target ('auto' is source-only).
const translatorLanguages = [
  TranslatorLanguage('en', 'English', 'English'),
  TranslatorLanguage('bn', 'Bengali (Bangla)', 'বাংলা'),
  TranslatorLanguage('hi', 'Hindi', 'हिन्दी'),
  TranslatorLanguage('ur', 'Urdu', 'اردو'),
  TranslatorLanguage('ar', 'Arabic', 'العربية'),
  TranslatorLanguage('es', 'Spanish', 'Español'),
  TranslatorLanguage('fr', 'French', 'Français'),
  TranslatorLanguage('de', 'German', 'Deutsch'),
  TranslatorLanguage('pt', 'Portuguese', 'Português'),
  TranslatorLanguage('ru', 'Russian', 'Русский'),
  TranslatorLanguage('zh', 'Chinese (Simplified)', '简体中文'),
  TranslatorLanguage('ja', 'Japanese', '日本語'),
  TranslatorLanguage('ko', 'Korean', '한국어'),
  TranslatorLanguage('tr', 'Turkish', 'Türkçe'),
  TranslatorLanguage('id', 'Indonesian', 'Bahasa Indonesia'),
  TranslatorLanguage('vi', 'Vietnamese', 'Tiếng Việt'),
  TranslatorLanguage('it', 'Italian', 'Italiano'),
  TranslatorLanguage('nl', 'Dutch', 'Nederlands'),
  TranslatorLanguage('th', 'Thai', 'ไทย'),
  TranslatorLanguage('ms', 'Malay', 'Bahasa Melayu'),
];

/// Display label for a language id ('auto' → 'Auto').
String translatorLabelOf(String id) {
  if (id == 'auto') return 'Auto';
  for (final l in translatorLanguages) {
    if (l.id == id) return l.label;
  }
  return id;
}

/// BCP-47 locale for TTS/STT for a translator language id.
String translatorLocaleId(String id) {
  switch (id) {
    case 'bn':
      return 'bn-BD';
    case 'hi':
      return 'hi-IN';
    case 'ur':
      return 'ur-PK';
    case 'ar':
      return 'ar-SA';
    case 'es':
      return 'es-ES';
    case 'fr':
      return 'fr-FR';
    case 'de':
      return 'de-DE';
    case 'pt':
      return 'pt-BR';
    case 'ru':
      return 'ru-RU';
    case 'zh':
      return 'zh-CN';
    case 'ja':
      return 'ja-JP';
    case 'ko':
      return 'ko-KR';
    case 'tr':
      return 'tr-TR';
    case 'id':
      return 'id-ID';
    case 'vi':
      return 'vi-VN';
    case 'it':
      return 'it-IT';
    case 'nl':
      return 'nl-NL';
    case 'th':
      return 'th-TH';
    case 'ms':
      return 'ms-MY';
    case 'en':
    default:
      return 'en-US';
  }
}

/// Right-to-left languages in the catalog (Arabic script).
bool translatorIsRtl(String id) => id == 'ar' || id == 'ur';

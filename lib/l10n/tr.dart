import 'dart:async';
import 'dart:ui' show Locale, TextDirection;

import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart' show Bidi;

import 'app_localizations.dart';

export 'app_localizations.dart' show AppLocalizations;

/// The app's languages (app-languages), as language tags. Portuguese is
/// Brazilian (app-languages D1); `zh-Hans` is the base `zh` ARB file
/// (cjk-languages D1). Arabic is last, so no earlier picker entry moves
/// (arabic-language D1).
const supportedLanguages = ['en', 'de', 'fr', 'es', 'pt', 'it', 'ja', 'zh-Hans', 'zh-Hant', 'zh-Hant-HK', 'ar'];

/// Each language by its own name, whatever language is showing.
const languageNativeNames = {
  'en': 'English',
  'de': 'Deutsch',
  'fr': 'Français',
  'es': 'Español',
  'pt': 'Português (Brasil)',
  'it': 'Italiano',
  'ja': '日本語',
  'zh-Hans': '简体中文',
  'zh-Hant': '繁體中文',
  'zh-Hant-HK': '繁體中文（香港）',
  'ar': 'العربية',
};

/// The app's language where no zone names one (design D3). Only the app's
/// [LanguageController] and the web admin's language set this.
String activeLanguage = 'en';

/// The zone value naming this zone's language.
const _languageKey = #nightingaleLanguage;

/// The supported language [tag] (`de`, `de-AT`, `pt_PT`, `zh-TW`) belongs
/// to; null for none. Chinese goes by script and region (cjk-languages D1).
String? supportedLanguage(String? tag) {
  if (tag == null) return null;
  final parts = tag.trim().toLowerCase().split(RegExp('[-_]'));
  final base = parts.first;
  final rest = parts.skip(1).toList();
  if (base == 'zh' || base == 'yue') {
    final script = rest.isNotEmpty && rest.first.length == 4 ? rest.first : null;
    final region = rest.skip(script == null ? 0 : 1).firstOrNull;
    if (script == 'hans') return 'zh-Hans';
    if (base == 'yue' || region == 'hk' || region == 'mo') return 'zh-Hant-HK';
    if (script == 'hant' || region == 'tw') return 'zh-Hant';
    return 'zh-Hans';
  }
  return supportedLanguages.contains(base) ? base : null;
}

/// [language]'s `Locale`, with its script and region, for `MaterialApp`,
/// `Localizations` and the ARB lookup.
Locale localeOf(String language) {
  final parts = language.split('-');
  return Locale.fromSubtags(
    languageCode: parts.first,
    scriptCode: parts.length > 1 && parts[1].length == 4 ? parts[1] : null,
    countryCode: parts.length > 2 ? parts[2] : (parts.length == 2 && parts[1].length == 2 ? parts[1] : null),
  );
}

/// [language]'s locale name for `intl`: the existing six map to themselves.
String intlLocaleOf(String language) => switch (language) {
      'zh-Hans' => 'zh',
      'zh-Hant' => 'zh_TW',
      'zh-Hant-HK' => 'zh_HK',
      _ => language,
    };

/// Whether [language] is written in Japanese or Chinese characters.
bool isCjk(String language) => language == 'ja' || language.startsWith('zh');

/// The languages written right to left (arabic-language D1).
const _rtlLanguages = {'ar'};

/// Whether [language] is written right to left.
bool isRtl(String language) => _rtlLanguages.contains(language);

/// [language]'s writing direction.
TextDirection textDirectionOf(String language) => isRtl(language) ? TextDirection.rtl : TextDirection.ltr;

/// The direction of text that isn't ours (a title, a name) from its first
/// strong character; when it has none, such as digits or punctuation only,
/// [fallback] or else the current language's direction (arabic-language D1,
/// D6).
TextDirection textDirectionFor(String text, {TextDirection? fallback}) {
  if (Bidi.startsWithRtl(text)) return TextDirection.rtl;
  if (Bidi.startsWithLtr(text)) return TextDirection.ltr;
  return fallback ?? textDirectionOf(currentLanguage);
}

/// The first supported language of an `Accept-Language` header; null for none.
String? languageFromHeader(String? header) {
  if (header == null) return null;
  for (final part in header.split(',')) {
    if (supportedLanguage(part.split(';').first) case final language?) return language;
  }
  return null;
}

/// The language text is being written in here: this zone's, or the app's.
String get currentLanguage => Zone.current[_languageKey] as String? ?? activeLanguage;

/// Runs [body], and all async work it starts, in [language]; an unsupported
/// or null language means the surrounding language.
R runInLanguage<R>(String? language, R Function() body) {
  final supported = supportedLanguage(language);
  return supported == null ? body() : runZoned(body, zoneValues: {_languageKey: supported});
}

final _strings = <String, AppLocalizations>{};

/// The text in [language], whatever language is current.
AppLocalizations stringsFor(String language) =>
    _strings[language] ??= lookupAppLocalizations(localeOf(language));

/// The interface text in the current language (design D2): English in code
/// that sets no language, so tests read as they always did.
AppLocalizations get tr => stringsFor(currentLanguage);

/// `intl`'s date data; the app's entry points wait for it, and [format.dart]
/// asks for it too, so code that has no entry point can't miss it.
final Future<void> languageDataReady = initializeDateFormatting();

/// Pieces of one line shown together: a title, a time, a label.
extension JoinShown on Iterable<Object?> {
  /// [join], for the screen: in a right-to-left language each piece is
  /// wrapped in directional isolates, so a title keeps its own order and
  /// punctuation and the line reads in the interface's order. Other languages
  /// get exactly [join] (arabic-language D6). Show the result in the
  /// interface's direction (a plain `Text`).
  String joinShown(String separator) =>
      isRtl(currentLanguage) ? map((p) => '\u2068$p\u2069').join(separator) : join(separator);
}

/// "Kids, Movies", "キッズ、映画": names (profiles, shows, channels) listed
/// with the language's separator.
///
/// Right to left, each name keeps its own direction and the list reads from
/// the right: the names are isolated, and the list starts with a
/// right-to-left mark so that, put in a message's isolate, it still reads
/// right to left (arabic-language D6). Other languages get a plain join.
String joinList(Iterable<Object?> names) {
  if (!isRtl(currentLanguage)) return names.join(tr.listSeparator);
  return names.isEmpty ? '' : '\u200F${names.map((n) => '\u2068$n\u2069').join(tr.listSeparator)}';
}

/// "Sam", "Sam and Alex", "Sam, Alex and Kim"; "サム、アレックスとキム".
///
/// Right to left, as [joinList]; the last name is isolated by the message
/// itself.
String joinNames(List<String> names) {
  if (names.length < 2) return names.isEmpty ? '' : names.single;
  return tr.and(joinList(names.sublist(0, names.length - 1)), names.last);
}

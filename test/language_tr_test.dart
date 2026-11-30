import 'dart:ui' show TextDirection;

import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/l10n/tr.dart';

void main() {
  tearDown(() => activeLanguage = 'en');

  test('code that sets no language gets English', () {
    expect(tr.sleepTimer, 'Sleep timer');
  });

  test('tr follows the app language', () {
    activeLanguage = 'de';
    expect(tr.sleepTimer, 'Sleep-Timer');
  });

  test('a zone overrides the app language, and an unsupported one is ignored', () {
    activeLanguage = 'fr';
    expect(runInLanguage('it', () => currentLanguage), 'it');
    expect(runInLanguage('ko', () => currentLanguage), 'fr');
    expect(runInLanguage(null, () => currentLanguage), 'fr');
  });

  test('concurrent async work keeps its own language', () async {
    final seen = <String, List<String>>{'de': [], 'it': []};
    Future<void> worker(String language) => runInLanguage(language, () async {
          for (var i = 0; i < 20; i++) {
            await Future<void>.delayed(Duration(milliseconds: i.isEven ? 1 : 0));
            seen[language]!.add(tr.languageTitle);
          }
        });
    await Future.wait([worker('de'), worker('it')]);
    expect(seen['de']!.toSet(), {'Sprache'});
    expect(seen['it']!.toSet(), {'Lingua'});
  });

  test('tags resolve to a supported language', () {
    expect(supportedLanguage('de-AT'), 'de');
    expect(supportedLanguage('pt_PT'), 'pt');
    expect(supportedLanguage('ko'), isNull);
    expect(languageFromHeader('pl;q=0.9, it-IT;q=0.8, en;q=0.5'), 'it');
    expect(languageFromHeader('ko'), isNull);
    expect(languageFromHeader(null), isNull);
  });

  test('Japanese and Chinese tags resolve by script and region (cjk-languages D1)', () {
    const table = {
      'ja': 'ja', 'ja-JP': 'ja', 'JA_jp': 'ja',
      'zh': 'zh-Hans', 'zh-CN': 'zh-Hans', 'zh-SG': 'zh-Hans', 'zh-Hans': 'zh-Hans', 'zh-Hans-HK': 'zh-Hans', 'zh_Hans_CN': 'zh-Hans',
      'yue-Hans': 'zh-Hans', 'yue-Hans-CN': 'zh-Hans',
      'zh-TW': 'zh-Hant', 'zh-Hant': 'zh-Hant', 'zh-Hant-TW': 'zh-Hant', 'zh_Hant_TW': 'zh-Hant',
      'zh-HK': 'zh-Hant-HK', 'zh-MO': 'zh-Hant-HK', 'zh-Hant-HK': 'zh-Hant-HK', 'zh-Hant-MO': 'zh-Hant-HK', 'zh_Hant_HK': 'zh-Hant-HK',
      'yue': 'zh-Hant-HK', 'yue-HK': 'zh-Hant-HK', 'yue-Hant': 'zh-Hant-HK', 'yue-Hant-HK': 'zh-Hant-HK',
      'en': 'en', 'de': 'de', 'fr': 'fr', 'es': 'es', 'pt': 'pt', 'it': 'it',
    };
    for (final MapEntry(:key, :value) in table.entries) {
      expect(supportedLanguage(key), value, reason: key);
    }
    for (final tag in ['ko', 'ko-KR', 'pl', 'xx', '']) {
      expect(supportedLanguage(tag), isNull, reason: tag);
    }
    // Every supported tag is its own language.
    for (final language in supportedLanguages) {
      expect(supportedLanguage(language), language);
    }
    expect(languageFromHeader('zh-TW,zh;q=0.9'), 'zh-Hant');
    expect(languageFromHeader('ko-KR, zh-HK;q=0.8'), 'zh-Hant-HK');
  });

  test('locales and intl locales carry script and region', () {
    expect(localeOf('de').toLanguageTag(), 'de');
    expect(localeOf('ja').toLanguageTag(), 'ja');
    expect(localeOf('zh-Hans').toLanguageTag(), 'zh-Hans');
    expect(localeOf('zh-Hant').toLanguageTag(), 'zh-Hant');
    expect(localeOf('zh-Hant-HK').toLanguageTag(), 'zh-Hant-HK');
    expect(localeOf('ar').toLanguageTag(), 'ar');
    expect([for (final l in supportedLanguages) intlLocaleOf(l)],
        ['en', 'de', 'fr', 'es', 'pt', 'it', 'ja', 'zh', 'zh_TW', 'zh_HK', 'ar']);
  });

  test('each Chinese tag reads its own ARB file', () {
    expect(stringsFor('zh-Hant-HK').profiles, '個人檔案');
    expect(stringsFor('zh-Hant').profiles, '設定檔');
    expect(stringsFor('zh-Hans').profiles, '个人资料');
    expect(stringsFor('zh-Hant-HK').localeName, 'zh_Hant_HK');
    expect(stringsFor('zh-Hant').localeName, 'zh_Hant');
    expect(stringsFor('zh-Hans').localeName, 'zh');
    expect(stringsFor('ja').localeName, 'ja');
  });

  test('lists join with the language\'s own separator', () {
    expect(joinNames(['Sam', 'Alex', 'Kim']), 'Sam, Alex and Kim');
    expect(joinNames(['Sam', 'Alex']), 'Sam and Alex');
    expect(runInLanguage('ja', () => joinNames(['サム', 'アレックス', 'キム'])), 'サム、アレックスとキム');
  });

  test('Arabic of any region is Arabic (arabic-language D1)', () {
    for (final tag in ['ar', 'ar-EG', 'ar_SA', 'ar-MA', 'ar-Latn', 'AR_eg']) {
      expect(supportedLanguage(tag), 'ar', reason: tag);
    }
    expect(languageFromHeader('ar-SA,ar;q=0.9,en;q=0.8'), 'ar');
    expect(languageNativeNames['ar'], 'العربية');
    expect(supportedLanguages.last, 'ar', reason: 'no earlier picker entry moves');
    expect(stringsFor('ar').localeName, 'ar');
  });

  test('only Arabic is right to left', () {
    expect([for (final l in supportedLanguages) if (isRtl(l)) l], ['ar']);
    expect(textDirectionOf('ar'), TextDirection.rtl);
    expect(textDirectionOf('en'), TextDirection.ltr);
    expect(textDirectionOf('zh-Hant-HK'), TextDirection.ltr);
  });

  test('text that isn\'t ours goes by its first strong character', () {
    expect(textDirectionFor('Star Wars: Episode IV!'), TextDirection.ltr);
    expect(runInLanguage('ar', () => textDirectionFor('Star Wars: Episode IV!')), TextDirection.ltr);
    expect(textDirectionFor('حرب النجوم'), TextDirection.rtl);
    expect(textDirectionFor('24 ساعة'), TextDirection.rtl, reason: 'a number first is neutral');
    expect(textDirectionFor('1984 (Remastered)'), TextDirection.ltr);
    expect(textDirectionFor('«${'\u2068'}Lost${'\u2069'}»'), TextDirection.ltr);
    // No strong character: the current language's direction.
    expect(textDirectionFor('!?…'), TextDirection.ltr);
    expect(runInLanguage('ar', () => textDirectionFor('!?…')), TextDirection.rtl);
    expect(textDirectionFor(''), TextDirection.ltr);
    expect(runInLanguage('ar', () => textDirectionFor('')), TextDirection.rtl);
    expect(runInLanguage('ar', () => textDirectionFor('2024')), TextDirection.rtl);
  });

  test('pieces of a line keep their own direction in Arabic, and English is a plain join', () {
    final parts = ['S2 · E6 · Chapter 12', '12:17 – 12:48 PM'];
    expect(parts.joinShown('    '), parts.join('    '));
    expect(runInLanguage('ja', () => parts.joinShown(' · ')), parts.join(' · '));
    expect(runInLanguage('ar', () => ['Chapter 12', '12:17 – 12:48 م'].joinShown(' · ')),
        '\u2068Chapter 12\u2069 · \u206812:17 – 12:48 م\u2069');
    expect(runInLanguage('ar', () => <Object?>['Jellyfin', 7].joinShown(' · ')), '\u2068Jellyfin\u2069 · \u20687\u2069');
  });

  test('a list of names reads in the interface\'s order in Arabic, each name in its own direction', () {
    expect(joinList(['Kids', 'Movies']), 'Kids, Movies');
    expect(runInLanguage('ja', () => joinList(['キッズ', '映画'])), 'キッズ、映画');
    expect(runInLanguage('ar', () => joinList(['Kids', 'Movies'])), '\u200F\u2068Kids\u2069، \u2068Movies\u2069');
    expect(runInLanguage('ar', () => joinList(const [])), '');
  });

  test('the signed-in user is marked in every language', () {
    for (final language in supportedLanguages) {
      final label = runInLanguage(language, () => tr.nameYou('Sam'));
      expect(label, contains('Sam'), reason: language);
      expect(label, isNot('Sam'), reason: language);
    }
    expect(tr.nameYou('Sam'), 'Sam (you)');
    expect(runInLanguage('ar', () => tr.nameYou('Sam')), '\u2068Sam\u2069 (أنت)');
  });

  test('a role beside a name, and two sentences, in each script\'s punctuation', () {
    expect(tr.nameRole('Sam', tr.partyHost), 'Sam (Host)');
    expect(runInLanguage('ja', () => tr.nameRole('Sam', 'ホスト')), 'Sam（ホスト）');
    expect(runInLanguage('ar', () => tr.nameRole('Sam', 'المضيف')), '\u2068Sam\u2069 (\u2068المضيف\u2069)');
    expect(tr.twoSentences('Sam and Alex', 'In sync'), 'Sam and Alex. In sync');
    expect(runInLanguage('zh-Hans', () => tr.twoSentences('A', 'B')), 'A。B');
  });
}

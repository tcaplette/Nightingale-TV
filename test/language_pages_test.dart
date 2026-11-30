import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/backup/transfer_page.dart';
import 'package:nightingale_tv/l10n/tr.dart';
import 'package:nightingale_tv/remote/remote_page.dart';

void main() {
  for (final language in supportedLanguages) {
    test('the remote and transfer pages resolve every key in $language', () {
      runInLanguage(language, () {
        for (final (page, texts) in [(remotePageHtml(), remotePageTexts()), (transferPageHtml(), transferPageTexts())]) {
          expect(page, isNot(contains('@@')), reason: 'a key with no text');
          expect(page, isNot(contains('/*TEXTS*/')));
          expect(page, contains('<html lang="$language" dir="${language == 'ar' ? 'rtl' : 'ltr'}">'));
          expect(page, contains('const LANG = "$language"'));
          expect(texts.values.where((v) => v.isEmpty), isEmpty);
          final keys = RegExp(r'\bT\.(\w+)').allMatches(page).map((m) => m[1]!).toSet();
          expect(keys.where((k) => !texts.containsKey(k)), isEmpty, reason: 'scripts read every key from T');
        }
      });
    });
  }

  test('the remote page reads as German, and follows a change of language', () {
    final page = runInLanguage('de', remotePageHtml);
    expect(page, contains('>Zurück<'));
    expect(page, contains('>TV-Guide<'));
    expect(page, contains('s.language !== LANG'));
  });

  test('the pages declare a full language tag', () {
    expect(runInLanguage('zh-Hant-HK', remotePageHtml), contains('<html lang="zh-Hant-HK" dir="ltr">'));
    expect(runInLanguage('zh-Hans', transferPageHtml), contains('<html lang="zh-Hans" dir="ltr">'));
  });

  test('in Arabic the pages are right to left, and the remote\'s D-pad and dial pad aren\'t (arabic-language)', () {
    final remote = runInLanguage('ar', remotePageHtml);
    expect(remote, contains('<html lang="ar" dir="rtl">'));
    expect(runInLanguage('ar', transferPageHtml), contains('<html lang="ar" dir="rtl">'));
    expect(remote, contains('.pad { direction: ltr; }'));
    expect(remote, contains('direction: ltr; }'), reason: 'the dial pad');
    // The left arrow still sends Left.
    expect(remote, contains('<button class="left" data-key="left"'));
    expect(remote, contains("'ar-u-nu-latn'"), reason: 'Western digits in times');
    // No physical sides outside the D-pad.
    final css = remote.substring(remote.indexOf('<style>'), remote.indexOf('</style>'));
    final physical = RegExp(r'(text-align:\s*(left|right)|margin-(left|right)|padding-(left|right)|float:\s*(left|right))').allMatches(css);
    expect([for (final m in physical) m[0]], isEmpty);
  });

  test('the transfer page is translated', () {
    expect(runInLanguage('it', transferPageHtml), contains('Scarica backup'));
  });

  test('the web admin keeps Flutter\'s own view left to right under dir="rtl" (arabic-language D2)', () {
    // Flutter mirrors its own rendering; in a right-to-left document its
    // accessibility nodes would land off screen without this.
    expect(File('web/index.html').readAsStringSync(), contains('flutter-view { direction: ltr; }'));
  });

  test('a browser language like "en-US@posix" can\'t stop the web admin from starting', () {
    // Flutter's engine passes each browser language to Intl.Locale, which
    // throws on Chromium's "en-US@posix" (LANG=C on Linux); the page fixes
    // them first, from a file because the CSP allows only 'self' scripts.
    final html = File('web/index.html').readAsStringSync();
    final fix = html.indexOf('<script src="browser_languages.js"></script>');
    expect(fix, greaterThan(0));
    expect(fix, lessThan(html.indexOf('flutter_bootstrap.js')), reason: 'before the engine starts');
    final js = File('web/browser_languages.js').readAsStringSync();
    expect(js, contains("replace(/@.*\$/, '')"));
    expect(js, contains('new Intl.Locale('));
    expect(js, contains("tags = ['en-US']"));
  });
}

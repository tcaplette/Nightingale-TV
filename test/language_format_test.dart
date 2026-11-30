import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/channels/program_block.dart';
import 'package:nightingale_tv/l10n/tr.dart';
import 'package:nightingale_tv/ui/format.dart';

void main() {
  final evening = DateTime(2026, 10, 18, 19, 30);
  final later = DateTime(2026, 10, 18, 20);
  final moment = DateTime(2026, 10, 18, 21, 5);
  T inLang<T>(String l, T Function() f) => runInLanguage(l, f);

  group('English stays exactly as it was', () {
    test('every format', () {
      expect(formatTime(evening), '7:30 PM');
      expect(formatTime(evening, withPeriod: false), '7:30');
      expect(formatRange(evening, later), '7:30 – 8:00 PM');
      expect(formatRange(DateTime(2026, 1, 1, 11, 30), DateTime(2026, 1, 1, 12, 15)), '11:30 AM – 12:15 PM');
      expect(formatDate(evening), 'SUN OCT 18');
      expect(formatMoment(moment), 'Oct 18, 9:05 PM');
      expect(formatRecent(moment, now: moment), 'today 9:05 PM');
      expect(formatRecent(moment, now: moment.add(const Duration(days: 1))), 'yesterday 9:05 PM');
      expect(formatMinutes(const Duration(seconds: 20)), 'under a minute');
      expect(formatMinutes(const Duration(minutes: 22)), '22 min');
      expect(formatMinutes(const Duration(minutes: 60)), '1 hr');
      expect(formatMinutes(const Duration(minutes: 65)), '1 hr 5 min');
      expect(formatClockMinute(7 * 60), '7:00 AM');
      expect(formatBehind(const Duration(minutes: 12, seconds: 34)), '12:34 behind');
      expect(weekdayName(1), 'Mon');
      expect(monthName(12), 'Dec');
      expect(const MonthDay(12, 1).toString(), 'Dec 1');
      expect(describeDays({1, 3, 5}), 'Mon, Wed, Fri');
    });
  });

  group('the five other languages use 24-hour time and the day first', () {
    for (final language in ['de', 'fr', 'es', 'pt', 'it']) {
      test(language, () {
        inLang(language, () {
          expect(formatTime(evening), '19:30');
          expect(formatRange(evening, later), '19:30 – 20:00');
          expect(formatMoment(moment), allOf(contains('21:05'), startsWith('18')));
          expect(formatDate(evening), allOf(contains('18'), isNot(contains('.  '))));
          expect(formatMonthDay(10, 18), startsWith('18'));
        });
      });
    }

    test('month and weekday names are the language\'s', () {
      expect(inLang('fr', () => formatMoment(moment)), startsWith('18 oct'));
      expect(inLang('fr', () => formatMoment(moment)), contains('21:05'));
      expect(inLang('de', () => formatDate(evening)), 'SO 18. OKT');
      expect(inLang('it', () => monthName(10)), 'Ott');
      expect(inLang('es', () => weekdayName(7)), 'Dom');
    });
  });

  group('Japanese and Chinese (cjk-languages D5)', () {
    final wednesday = DateTime(2026, 11, 18, 19, 30);
    final monday = DateTime(2026, 11, 16);
    for (final language in ['ja', 'zh-Hans', 'zh-Hant', 'zh-Hant-HK']) {
      test('$language uses 24-hour time and month before day', () {
        inLang(language, () {
          expect(formatTime(wednesday), '19:30');
          expect(formatRange(evening, later), '19:30 – 20:00');
          expect(formatMonthDay(11, 18), '11月18日');
          expect(monthName(11), '11月');
          expect(formatMoment(moment), allOf(contains('10月18日'), contains('21:05')));
          expect(formatClockMinute(7 * 60), '07:00');
        });
      });
    }

    test('weekday names are the language\'s own, with no case change', () {
      expect(inLang('ja', () => formatDate(wednesday)), '11月18日(水)');
      expect(inLang('ja', () => weekdayName(monday.weekday)), '月');
      expect(inLang('zh-Hans', () => weekdayName(monday.weekday)), '周一');
      expect(inLang('zh-Hans', () => formatDate(wednesday)), '11月18日周三');
      expect(inLang('zh-Hant', () => weekdayName(monday.weekday)), '週一');
      expect(inLang('zh-Hant-HK', () => weekdayName(monday.weekday)), '週一');
      expect(inLang('zh-Hant', () => formatDate(wednesday)), '11月18日週三');
    });

    test('a list of days uses 、', () {
      expect(inLang('ja', () => describeDays({1, 3, 5})), '月、水、金');
    });
  });

  group('Arabic (arabic-language D5)', () {
    final wednesday = DateTime(2026, 11, 18, 19, 30);
    String ar(String Function() f) => inLang('ar', f);

    test('the 12-hour clock with ص and م, in Western digits', () {
      expect(ar(() => formatTime(wednesday)), '7:30 م');
      expect(ar(() => formatTime(DateTime(2026, 11, 18, 7, 5))), '7:05 ص');
      expect(ar(() => formatTime(wednesday, withPeriod: false)), '7:30');
      expect(ar(() => formatClockMinute(0)), '12:00 ص');
      expect(ar(() => formatClockMinute(12 * 60)), '12:00 م');
    });

    test('a time range names the period once, unless it changes', () {
      expect(ar(() => formatRange(wednesday, DateTime(2026, 11, 18, 20))), '7:30 – 8:00 م');
      expect(ar(() => formatRange(DateTime(2026, 1, 1, 11, 30), DateTime(2026, 1, 1, 12, 15))), '11:30 ص – 12:15 م');
    });

    test('whole weekday and month names, the day first', () {
      expect(ar(() => weekdayName(3)), 'الأربعاء');
      expect(ar(() => weekdayName(1)), 'الاثنين');
      expect(ar(() => monthName(11)), 'نوفمبر');
      expect(ar(() => formatMonthDay(11, 18)), '18 نوفمبر');
      expect(ar(() => formatDate(wednesday)), 'الأربعاء، 18 نوفمبر');
    });

    test('durations and clock spans in Western digits', () {
      expect(ar(() => formatClockSpan(const Duration(minutes: 63, seconds: 4))), '1:03:04');
      expect(ar(() => formatMinutes(const Duration(minutes: 22))), contains('22'));
      expect(ar(() => formatMinutes(const Duration(minutes: 65))), allOf(contains('1'), contains('5')));
      expect(ar(() => formatBehind(const Duration(minutes: 12, seconds: 34))), contains('12:34'));
    });

    test('no Eastern Arabic digits anywhere', () {
      final eastern = RegExp('[٠-٩۰-۹]');
      final all = ar(() => [
            for (var h = 0; h < 24; h++) formatTime(DateTime(2026, 11, 18, h, 45)),
            for (var m = 1; m <= 12; m++) formatDate(DateTime(2026, m, 28)),
            formatMoment(wednesday),
            for (final m in [0, 1, 2, 3, 11, 22, 60, 65, 125]) formatMinutes(Duration(minutes: m)),
          ].join(' '));
      expect(eastern.hasMatch(all), isFalse, reason: all);
    });

    test('lists use the Arabic comma and و', () {
      final controls = RegExp('[\u200E\u200F\u2066-\u2069]');
      expect(ar(() => joinNames(['سام', 'أليكس', 'كيم'])).replaceAll(controls, ''), 'سام، أليكس وكيم');
      // Each name is isolated, and the list reads from the right.
      expect(ar(() => joinNames(['Sam', 'Alex', 'Kim'])), '\u2068\u200F\u2068Sam\u2069، \u2068Alex\u2069\u2069 و\u2068Kim\u2069');
      expect(ar(() => describeDays({1, 3, 5})), 'الاثنين، الأربعاء، الجمعة');
    });
  });
}

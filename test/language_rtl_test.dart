// Right-to-left groundwork (arabic-language): where direction comes from, and
// the pieces that keep their own direction inside an Arabic screen.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/l10n/tr.dart';
import 'package:nightingale_tv/ui/widgets/server_text.dart';

void main() {
  tearDown(() => activeLanguage = 'en');

  Future<TextDirection> appDirection(WidgetTester tester, String language) async {
    late TextDirection seen;
    await tester.pumpWidget(MaterialApp(
      locale: localeOf(language),
      supportedLocales: [for (final l in supportedLanguages) localeOf(l)],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Builder(builder: (context) {
        seen = Directionality.of(context);
        return const SizedBox();
      }),
    ));
    return seen;
  }

  testWidgets('MaterialApp lays Arabic out right to left, and every other language left to right (D2)', (tester) async {
    expect(await appDirection(tester, 'ar'), TextDirection.rtl);
    for (final language in supportedLanguages.where((l) => l != 'ar')) {
      expect(await appDirection(tester, language), TextDirection.ltr, reason: language);
    }
  });

  test('icons that point a way mirror, and media, check and logo icons don\'t (D3)', () {
    const mirror = {
      'arrow_back': Icons.arrow_back,
      'arrow_forward': Icons.arrow_forward,
      'chevron_left': Icons.chevron_left,
      'chevron_right': Icons.chevron_right,
      'arrow_left': Icons.arrow_left,
      'arrow_right': Icons.arrow_right,
      'open_in_new': Icons.open_in_new,
      'send': Icons.send,
      'undo': Icons.undo,
      'view_list': Icons.view_list,
    };
    const fixed = {
      'play_arrow': Icons.play_arrow,
      'pause': Icons.pause,
      'replay_10': Icons.replay_10,
      'forward_30': Icons.forward_30,
      'skip_previous': Icons.skip_previous,
      'skip_next': Icons.skip_next,
      'check': Icons.check,
      'closed_caption': Icons.closed_caption,
      'fullscreen': Icons.fullscreen,
      'live_tv': Icons.live_tv,
    };
    expect([for (final MapEntry(:key, :value) in mirror.entries) if (!value.matchTextDirection) key], isEmpty);
    expect([for (final MapEntry(:key, :value) in fixed.entries) if (value.matchTextDirection) key], isEmpty);
  });

  group('ServerText (D6)', () {
    Future<Text> shown(WidgetTester tester, TextDirection interface, String text, {TextAlign? align}) async {
      await tester.pumpWidget(Directionality(
        textDirection: interface,
        child: Center(child: SizedBox(width: 600, child: ServerText(text, textAlign: align))),
      ));
      return tester.widget<Text>(find.byType(Text));
    }

    testWidgets('an English title on an Arabic screen reads left to right in a right-aligned slot', (tester) async {
      final text = await shown(tester, TextDirection.rtl, 'Star Wars: Episode IV!');
      expect(text.textDirection, TextDirection.ltr);
      expect(text.textAlign, TextAlign.right);
      // The paragraph keeps the "!" at the title's end, and the text sits at
      // the slot's right edge.
      final paragraph = tester.renderObject<RenderParagraph>(find.byType(RichText));
      expect(paragraph.textDirection, TextDirection.ltr);
      final box = tester.getRect(find.byType(SizedBox));
      final line = paragraph.getBoxesForSelection(const TextSelection(baseOffset: 0, extentOffset: 22)).single;
      expect(box.left + line.right, closeTo(box.right, 1));
    });

    testWidgets('an Arabic title on an English screen reads right to left in a left-aligned slot', (tester) async {
      final text = await shown(tester, TextDirection.ltr, 'حرب النجوم');
      expect(text.textDirection, TextDirection.rtl);
      expect(text.textAlign, TextAlign.left);
    });

    testWidgets('a title that starts with a digit goes by its first letter', (tester) async {
      expect((await shown(tester, TextDirection.rtl, '24: Live Another Day')).textDirection, TextDirection.ltr);
      expect((await shown(tester, TextDirection.ltr, '24 ساعة')).textDirection, TextDirection.rtl);
      // Digits alone take the interface's direction.
      expect((await shown(tester, TextDirection.rtl, '1984')).textDirection, TextDirection.rtl);
      expect((await shown(tester, TextDirection.ltr, '1984')).textDirection, TextDirection.ltr);
    });

    testWidgets('start and end are the interface\'s; centre stays centre', (tester) async {
      expect((await shown(tester, TextDirection.rtl, 'Lost', align: TextAlign.end)).textAlign, TextAlign.left);
      expect((await shown(tester, TextDirection.ltr, 'Lost', align: TextAlign.end)).textAlign, TextAlign.right);
      expect((await shown(tester, TextDirection.rtl, 'Lost', align: TextAlign.center)).textAlign, TextAlign.center);
    });

    testWidgets('English text on an English screen draws exactly as Text did', (tester) async {
      final text = await shown(tester, TextDirection.ltr, 'Star Trek');
      expect(text.textDirection, TextDirection.ltr);
      expect(text.textAlign, TextAlign.left, reason: 'start in a left-to-right paragraph');
    });
  });
}

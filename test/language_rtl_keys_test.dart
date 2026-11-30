// Right-to-left screens and keys (arabic-language D3, D4, D6), in Arabic and
// in English: the guide mirrors and its keys follow it, transport doesn't,
// spatial focus goes by position, and addresses stay left to right.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/l10n/tr.dart';
import 'package:nightingale_tv/playback/tuner.dart';
import 'package:nightingale_tv/ui/break_plan_editor_screen.dart';
import 'package:nightingale_tv/ui/guide_view.dart';
import 'package:nightingale_tv/ui/login_screen.dart';
import 'package:nightingale_tv/ui/menu_screen.dart';
import 'package:nightingale_tv/ui/tv_screen.dart';
import 'package:nightingale_tv/ui/widgets/transport_bar.dart';
import 'package:nightingale_tv/ui/widgets/tv_focus.dart';

import 'language_arb_support.dart';
import 'portrait_harness.dart';

void main() {
  late PortraitHarness h;
  late DateTime now;

  // Real widths: the bundled Latin, CJK and Arabic fonts.
  setUpAll(loadAppFonts);

  /// The device, and so the household on Automatic, in [language].
  void speak(WidgetTester tester, String language) {
    tester.platformDispatcher.localesTestValue = [localeOf(language)];
    activeLanguage = language;
    addTearDown(() {
      tester.platformDispatcher.clearLocalesTestValue();
      activeLanguage = 'en';
    });
  }

  Future<void> open(WidgetTester tester, String language, Widget screen, {bool television = false}) async {
    speak(tester, language);
    runAs(television ? TargetPlatform.android : TargetPlatform.linux, television: television);
    setWindow(tester, const Size(1920, 1080));
    now = DateTime.now();
    h = await PortraitHarness.start(tester, clock: () => now);
    await h.show(tester, screen);
    await tester.pump();
  }

  Future<void> key(WidgetTester tester, LogicalKeyboardKey k) async {
    await tester.sendKeyEvent(k);
    await tester.pump();
    await tester.pump();
  }

  Rect focusedRect(WidgetTester tester) => tester.getRect(find.byElementPredicate(
      (e) => identical(e, FocusManager.instance.primaryFocus!.context)));

  for (final (language, rtl) in [('ar', true), ('en', false)]) {
    final next = rtl ? LogicalKeyboardKey.arrowLeft : LogicalKeyboardKey.arrowRight;
    final back = rtl ? LogicalKeyboardKey.arrowRight : LogicalKeyboardKey.arrowLeft;

    group(language, () {
      testWidgets('the guide: channels on the ${rtl ? 'right' : 'left'}, and ${rtl ? 'Left' : 'Right'} moves to the next '
          'programme, further ${rtl ? 'left' : 'right'}', (tester) async {
        await open(tester, language, GuideView(onWatch: (_) {}, onClose: () {}, onMenu: () {}, clock: () => now));
        expect(Directionality.of(tester.element(find.byType(GuideView))), rtl ? TextDirection.rtl : TextDirection.ltr);
        final cells = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_ProgramCell');
        dynamic focused() => tester.widgetList(cells).cast<dynamic>().firstWhere((w) => w.focused == true);
        Rect rectOf(dynamic cell) => tester.getRect(find.byWidget(cell as Widget));

        // The channel column's header, "Today", is beside the grid on the
        // language's start side.
        final today = tester.getCenter(find.text(tr.today2));
        final first = focused();
        final firstRect = rectOf(first);
        expect(rtl ? today.dx > firstRect.center.dx : today.dx < firstRect.center.dx, isTrue, reason: 'channel column side');

        await key(tester, next);
        final second = focused();
        expect(second.program.start, first.program.end, reason: 'the next programme');
        final secondRect = rectOf(second);
        expect(rtl ? secondRect.center.dx < firstRect.center.dx : secondRect.center.dx > firstRect.center.dx, isTrue,
            reason: 'later programmes are further ${rtl ? 'left' : 'right'}');

        await key(tester, back);
        expect(focused().program.start, first.program.start, reason: 'back to the one on now');
        // Home jumps back to now from later in the day.
        for (var i = 0; i < 4; i++) {
          await key(tester, next);
        }
        await key(tester, LogicalKeyboardKey.home);
        expect(focused().program.start, first.program.start);
        await h.end(tester);
      });

      testWidgets('the transport bar stays left to right: Left rewinds, the seek bar fills rightward', (tester) async {
        await open(tester, language, const TvScreen());
        final ch = h.app.channels.firstWhere((c) => !c.isMusic);
        await tester.runAsync(() => h.app.setLastChannel(ch));
        await h.show(tester, const TvScreen());
        for (var i = 0; i < 20 && h.tuner.status != TunerStatus.playing; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
          await tester.pump();
        }
        expect(h.tuner.status, TunerStatus.playing);
        await tester.pump(const Duration(seconds: 6));
        await key(tester, LogicalKeyboardKey.arrowRight);
        expect(find.byType(TransportBar), findsOneWidget);
        await key(tester, LogicalKeyboardKey.arrowLeft);
        expect(h.tuner.seekTarget, now.subtract(const Duration(seconds: 10)), reason: 'Left rewinds in every language');
        expect(tester.getCenter(find.byIcon(Icons.replay_10)).dx, lessThan(tester.getCenter(find.byIcon(Icons.forward_30)).dx));
        expect(tester.getCenter(find.byIcon(Icons.skip_previous)).dx, lessThan(tester.getCenter(find.byIcon(Icons.replay_10)).dx));
        // Ten seconds behind the live point: the thumb is near the right end.
        final seek = tester.getRect(find.byKey(const ValueKey('transport-seek')));
        expect(tester.getCenter(find.byKey(const ValueKey('transport-position'))).dx, greaterThan(seek.center.dx));
        // The bar's own labels (the time of day, how far behind) read in the
        // interface's direction; the title in its own.
        final labels = [
          for (final t in tester.widgetList<Text>(find.descendant(of: find.byType(TransportBar), matching: find.byType(Text))))
            if (t.textDirection != null && t.data != h.tuner.program?.title) t.textDirection,
        ];
        expect(labels, isNotEmpty);
        expect(labels.toSet(), {rtl ? TextDirection.rtl : TextDirection.ltr});
        await tester.pump(Tuner.seekDebounce);
        await h.end(tester);
      });

      testWidgets('a value picker: the key toward its larger end raises the value', (tester) async {
        await open(tester, language, const SizedBox(), television: true);
        await h.show(tester, BreakPlanEditorScreen(initial: h.app.settings.commercialPlan.roles, title: 'Lost'));
        await tester.pump(const Duration(milliseconds: 300));
        final toggles = find.byType(TvToggle);
        TvToggle focusedToggle() =>
            FocusManager.instance.primaryFocus!.context!.findAncestorWidgetOfExactType<TvToggle>()!;
        final before = focusedToggle();
        final beforeRect = focusedRect(tester);
        final order = tester.widgetList<TvToggle>(toggles).toList();
        await key(tester, next);
        final after = focusedToggle();
        expect(order.indexOf(after), order.indexOf(before) + 1, reason: 'the next, larger value');
        expect(rtl ? focusedRect(tester).center.dx < beforeRect.center.dx : focusedRect(tester).center.dx > beforeRect.center.dx,
            isTrue, reason: 'its on-screen neighbour');
        await h.end(tester);
      });

      testWidgets('spatial focus in the menu\'s dialogs goes to the on-screen neighbour', (tester) async {
        await open(tester, language, Builder(builder: (context) {
          return Center(child: TvButton(label: 'open', autofocus: true, onPressed: () => confirm(context, title: 'Reset?', message: 'Sure?', action: 'Reset')));
        }), television: true);
        await key(tester, LogicalKeyboardKey.enter);
        await tester.pump(const Duration(milliseconds: 300));
        final cancel = focusedRect(tester);
        expect(FocusManager.instance.primaryFocus!.context!.findAncestorWidgetOfExactType<TvButton>()!.label, tr.cancel);
        // Cancel comes first: on the right in Arabic, so Reset is to its left.
        await key(tester, next);
        expect(FocusManager.instance.primaryFocus!.context!.findAncestorWidgetOfExactType<TvButton>()!.label, 'Reset');
        expect(rtl ? focusedRect(tester).center.dx < cancel.center.dx : focusedRect(tester).center.dx > cancel.center.dx, isTrue);
        await h.end(tester);
      });

      testWidgets('the server address field is entered and shown left to right, its label in the interface', (tester) async {
        await open(tester, language, const LoginScreen(adding: true));
        await tester.pump(const Duration(milliseconds: 300));
        final field = find.descendant(of: find.byKey(const ValueKey('server')), matching: find.byType(EditableText));
        await tester.enterText(field, 'http://192.168.1.20:8096');
        await tester.pump();
        expect(tester.widget<EditableText>(field).textDirection, TextDirection.ltr);
        expect(tester.widget<EditableText>(field).controller.text, 'http://192.168.1.20:8096');
        final label = find.descendant(of: find.byKey(const ValueKey('server')), matching: find.text(tr.serverAddress));
        expect(label, findsOneWidget);
        expect(Directionality.of(tester.element(label)), rtl ? TextDirection.rtl : TextDirection.ltr);
        await h.end(tester);
      });
    });
  }
}

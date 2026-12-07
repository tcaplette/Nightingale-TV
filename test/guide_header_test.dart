// The guide's header on a TV, with every control there (the Guide | On Demand
// switch, Menu, Sleep, Back), in every language and on the longest date of the
// year: the buttons keep their labels, the switch is readable, the title (in a
// watch party, with no switch) is readable or left out, never shrunk to a
// sliver, and the date and time keep their full size in the tab row.
import 'package:flutter/rendering.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/l10n/tr.dart';
import 'package:nightingale_tv/ui/format.dart';
import 'package:nightingale_tv/ui/guide_view.dart';
import 'package:nightingale_tv/ui/widgets/destination_switch.dart';

import 'language_arb_support.dart';
import 'portrait_harness.dart';

void main() {
  // Real widths: the bundled Latin, CJK and Arabic fonts.
  setUpAll(loadAppFonts);

  for (final (language, party) in [
    for (final language in supportedLanguages)
      for (final party in [false, true]) (language, party),
  ]) {
    testWidgets('$language${party ? ' in a party' : ''}: ${party ? 'the title is readable or left out' : 'the switch is readable'}, the clock is at full size',
        (tester) async {
      tester.platformDispatcher.localesTestValue = [localeOf(language)];
      activeLanguage = language;
      addTearDown(() {
        tester.platformDispatcher.clearLocalesTestValue();
        activeLanguage = 'en';
      });
      runAs(TargetPlatform.android, television: true);
      setWindow(tester, const Size(1920, 1080));
      String clockOf(DateTime t) => '${formatDate(t)}   ${formatTime(t)}';
      var now = DateTime(2026, 1, 1, 22, 10);
      for (var d = now; d.year == 2026; d = d.add(const Duration(days: 1))) {
        if (clockOf(d).length > clockOf(now).length) now = d;
      }
      final semantics = tester.ensureSemantics();
      final h = await PortraitHarness.start(tester, clock: () => now);
      await h.show(tester,
          GuideView(onWatch: (_) {}, onClose: () {}, onMenu: () {}, onSleep: () {}, onOnDemand: party ? null : () {}, clock: () => now));
      await tester.pump();

      final title = find.text(tr.nightingaleTvGuide);
      final destinations = find.byType(DestinationSwitch);
      if (!party) {
        expect(title, findsNothing, reason: 'the switch takes the title\'s place');
        expect(destinations, findsOneWidget);
        final box = tester.renderObject<RenderFittedBox>(find.ancestor(of: destinations, matching: find.byType(FittedBox)).first);
        expect(box.size.width / box.child!.size.width, greaterThanOrEqualTo(0.85 - 1e-6), reason: 'the switch is readable');
        for (final label in [tr.guide2, tr.onDemandTitle, tr.menu, tr.sleep]) {
          expect(find.text(label), findsOneWidget, reason: label);
        }
        expect(find.byIcon(Icons.arrow_back), findsWidgets);
      } else if (title.evaluate().isNotEmpty) {
        expect(destinations, findsNothing);
        final box = tester.renderObject<RenderFittedBox>(find.ancestor(of: title, matching: find.byType(FittedBox)).first);
        expect(box.size.width / box.child!.size.width, greaterThanOrEqualTo(0.85 - 1e-6), reason: 'the title, if shown, is readable');
      } else {
        expect(find.bySemanticsLabel(tr.nightingaleTvGuide), findsOneWidget, reason: 'kept for screen readers');
      }

      final clock = find.text(clockOf(now));
      expect(clock, findsOneWidget);
      final row = find.ancestor(of: clock, matching: find.byType(GuideTabRow));
      expect(row, findsOneWidget);
      expect(find.descendant(of: row, matching: find.ancestor(of: clock, matching: find.byType(FittedBox))), findsNothing,
          reason: 'never scaled');
      final paragraph = tester.renderObject<RenderParagraph>(find.descendant(of: clock, matching: find.byType(RichText)));
      expect(paragraph.didExceedMaxLines, isFalse, reason: 'the whole date and time');
      expect(tester.takeException(), isNull, reason: 'no overflow');
      semantics.dispose();
      await h.end(tester);
    });
  }
}

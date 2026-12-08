// The Guide | On Demand switch's look (menu-reorganization D9; on-demand),
// drawn with the bundled fonts and icons: in the guide's header with nothing,
// Guide or On Demand lit, and in the On Demand screen's title bar with Guide
// focused, in English and Arabic. Update with
//   flutter test --update-goldens test/destination_switch_golden_test.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/l10n/tr.dart';
import 'package:nightingale_tv/theme/tv_theme.dart';
import 'package:nightingale_tv/ui/widgets/destination_switch.dart';
import 'package:nightingale_tv/ui/widgets/tv_focus.dart';

import 'language_arb_support.dart';

void main() {
  setUpAll(() async {
    await loadAppFonts();
    await loadMaterialIcons();
  });
  final g = GuideTheme.cableGuide;

  Future<void> show(WidgetTester tester, String language, Widget child) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1;
    activeLanguage = language;
    addTearDown(() {
      tester.view.reset();
      activeLanguage = 'en';
    });
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: g.toThemeData(),
      locale: localeOf(language),
      supportedLocales: [for (final l in supportedLanguages) localeOf(l)],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Material(color: g.backgroundBottom, child: Align(alignment: Alignment.topCenter, child: child)),
    ));
    await tester.pumpAndSettle();
  }

  /// The guide's header bar, with the switch where its title would be.
  Widget header(Destination? lit) => RepaintBoundary(
        key: const ValueKey('golden'),
        child: Container(
          width: 900,
          height: 110,
          color: g.header,
          padding: const EdgeInsetsDirectional.only(start: 40),
          alignment: AlignmentDirectional.centerStart,
          child: DestinationSwitch(selected: Destination.guide, highlighted: lit, onSelect: (_) {}),
        ),
      );

  for (final language in ['en', 'ar']) {
    for (final (name, lit) in [('none', null), ('guide', Destination.guide), ('on_demand', Destination.onDemand)]) {
      testWidgets('the guide header in $language, $name lit', (tester) async {
        await show(tester, language, header(lit));
        await expectLater(find.byKey(const ValueKey('golden')), matchesGoldenFile('goldens/switch_header_${name}_$language.png'));
      });
    }

    testWidgets('the On Demand title bar in $language with Guide focused', (tester) async {
      await show(
          tester,
          language,
          RepaintBoundary(
            key: const ValueKey('golden'),
            child: SizedBox(
              width: 1200,
              height: 200,
              child: TvPage(
                title: tr.onDemandTitle,
                onBack: () {},
                heading: DestinationSwitch(selected: Destination.onDemand, focusable: true, onSelect: (_) {}),
                child: const SizedBox.expand(),
              ),
            ),
          ));
      // The back button, then Guide.
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(
          FocusManager.instance.primaryFocus?.context
              ?.findAncestorWidgetOfExactType<Semantics>()
              ?.key,
          const ValueKey('destination:guide'));
      await expectLater(find.byKey(const ValueKey('golden')), matchesGoldenFile('goldens/switch_on_demand_bar_$language.png'));
    });
  }
}

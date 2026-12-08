import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/l10n/tr.dart';
import 'package:nightingale_tv/ui/language_picker.dart';
import 'package:nightingale_tv/ui/menu_screen.dart';
import 'package:nightingale_tv/ui/widgets/settings_rows.dart';
import 'package:nightingale_tv/ui/widgets/tv_focus.dart';

import 'portrait_harness.dart';

void main() {
  tearDown(() => activeLanguage = 'en');

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<PortraitHarness> open(WidgetTester tester, {bool television = true}) async {
    runAs(TargetPlatform.android, television: television);
    setWindow(tester, const Size(1920, 1080));
    final h = await PortraitHarness.start(tester);
    await h.show(tester, const MenuScreen());
    await settle(tester);
    // Menu → System → Language.
    await tester.tap(find.text('System'));
    await settle(tester);
    await tester.ensureVisible(find.text('Language'));
    await tester.pump();
    await tester.tap(find.text('Language'));
    await settle(tester);
    return h;
  }

  testWidgets('the picker lists Automatic and each language by its own name', (tester) async {
    await open(tester);
    expect(find.byType(TvToggle), findsNWidgets(12));
    for (final name in ['Automatic', 'English', 'Deutsch', 'Français', 'Español', 'Português (Brasil)', 'Italiano', '日本語', '简体中文', '繁體中文', '繁體中文（香港）', 'العربية']) {
      expect(find.text(name, skipOffstage: false), findsWidgets, reason: name);
    }
    // The last language scrolls into view when it takes focus.
    final last = find.ancestor(of: find.text('العربية'), matching: find.byType(TvToggle));
    Focus.of(tester.element(find.text('العربية'))).requestFocus();
    await settle(tester);
    expect(tester.getRect(last).bottom, lessThanOrEqualTo(1080));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('choosing keeps the picker open and focused, saves it, and leaves the menu', (tester) async {
    final h = await open(tester);
    final row = find.ancestor(of: find.text('Español'), matching: find.byType(TvToggle));
    await tester.tap(row);
    await tester.pump();
    await settle(tester);
    expect(h.household.current!.language, 'es');
    // The switch loads the language's strings off the test clock: wait for
    // them (a fixed settle is too short when the whole suite runs).
    for (var i = 0; i < 60 && find.text('Idioma').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.descendant(of: find.byType(Dialog), matching: find.text('Español')), findsOneWidget, reason: 'the picker stays open');
    expect(find.descendant(of: find.widgetWithText(SettingsRow, 'Idioma'), matching: find.text('Español')), findsOneWidget,
        reason: 'the row shows the language');
    expect(find.text('Idioma'), findsWidgets, reason: 'its title is in Spanish');
    expect(find.byType(MenuCategoryPage), findsOneWidget, reason: 'the screen stays');
    final focused = FocusManager.instance.primaryFocus!.context!;
    expect(focused.findAncestorWidgetOfExactType<Dialog>(), isNotNull, reason: 'focus stays in the picker');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('French shows Automatic in French and German still as Deutsch', (tester) async {
    final h = await PortraitHarness.start(tester);
    await tester.runAsync(() => h.household.setLanguage(h.household.current!, 'fr'));
    runAs(TargetPlatform.android, television: true);
    setWindow(tester, const Size(1920, 1080));
    await h.show(tester, Builder(builder: (context) {
      return Center(child: TextButton(onPressed: () => showLanguagePicker(context, h.household.current!), child: const Text('open')));
    }));
    await tester.tap(find.text('open'));
    await settle(tester);
    expect(find.text('Automatique'), findsWidgets);
    expect(find.text('Deutsch'), findsOneWidget);
    expect(find.text('日本語', skipOffstage: false), findsOneWidget, reason: 'Japanese keeps its own name');
    expect(find.text('العربية', skipOffstage: false), findsOneWidget, reason: 'Arabic keeps its own name');
    await tester.pumpWidget(const SizedBox());
  });
}

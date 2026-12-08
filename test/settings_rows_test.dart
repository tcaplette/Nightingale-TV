import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/theme/tv_theme.dart';
import 'package:nightingale_tv/ui/widgets/screen_layout.dart';
import 'package:nightingale_tv/ui/widgets/settings_rows.dart';
import 'package:nightingale_tv/ui/widgets/tv_focus.dart';

/// Settings rows, switch rows, sections and the choice picker
/// (menu-reorganization D3; settings-menu).
void main() {
  final g = GuideTheme.cableGuide;
  late BuildContext screen;

  Future<void> show(WidgetTester tester, Widget child,
      {TextDirection direction = TextDirection.ltr, double width = 860, ScreenLayout? layout, Size view = const Size(1920, 1080)}) async {
    tester.view.physicalSize = view;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: g.toThemeData(),
      builder: (context, child) => Directionality(
        textDirection: direction,
        child: layout == null ? child! : ScreenLayoutScope(layout: layout, child: child!),
      ),
      home: Material(
        child: Builder(builder: (context) {
          screen = context;
          return Center(child: SizedBox(width: width, child: child));
        }),
      ),
    ));
    await tester.pump();
  }

  Color? fill(WidgetTester tester, Finder row) =>
      (tester.widget<AnimatedContainer>(find.descendant(of: row, matching: find.byType(AnimatedContainer)).first).decoration!
              as BoxDecoration)
          .color;

  testWidgets('left to right: icon and label at the start, the value and chevron at the end', (tester) async {
    await show(tester, const SettingsRow(label: 'Guide range', icon: Icons.schedule, value: '8 hours', chevron: true));
    final row = tester.getRect(find.byType(SettingsRow));
    expect(tester.getSize(find.byType(SettingsRow)).height, SettingsRow.height);
    final icon = tester.getRect(find.byIcon(Icons.schedule));
    final label = tester.getRect(find.text('Guide range'));
    final value = tester.getRect(find.text('8 hours'));
    final chevron = tester.getRect(find.byIcon(Icons.chevron_right));
    expect(icon.left - row.left, lessThan(60));
    expect(label.left, greaterThan(icon.right));
    expect(value.left, greaterThan(label.right));
    expect(chevron.left, greaterThanOrEqualTo(value.right));
    expect(row.right - chevron.right, lessThan(40));
    // The value text sits at the end of its room.
    final valueRight = tester.getBottomRight(find.text('8 hours')).dx;
    expect(chevron.left - valueRight, lessThan(20));
  });

  testWidgets('Arabic: label on the right, value on the left, chevron pointing left', (tester) async {
    await show(tester, const SettingsRow(label: 'مدى الدليل', icon: Icons.schedule, value: '8 ساعات', chevron: true),
        direction: TextDirection.rtl);
    final row = tester.getRect(find.byType(SettingsRow));
    final icon = tester.getRect(find.byIcon(Icons.schedule));
    final label = tester.getRect(find.text('مدى الدليل'));
    final value = tester.getRect(find.text('8 ساعات'));
    final chevron = tester.getRect(find.byIcon(Icons.chevron_right));
    expect(row.right - icon.right, lessThan(60));
    expect(label.right, lessThan(icon.left));
    expect(value.right, lessThan(label.left));
    expect(chevron.right, lessThanOrEqualTo(value.left));
    expect(chevron.left - row.left, lessThan(40));
    // Icons.chevron_right mirrors: drawn as a left-pointing chevron.
    expect(tester.widget<Icon>(find.byIcon(Icons.chevron_right)).icon!.matchTextDirection, isTrue);
  });

  testWidgets('focus: the focus fill and white ring, red for a danger row', (tester) async {
    await show(
        tester,
        const Column(children: [
          SettingsRow(key: ValueKey('a'), label: 'Playback', autofocus: true, onPressed: _noop),
          SettingsRow(key: ValueKey('b'), label: 'Sign out', danger: true, onPressed: _noop),
        ]));
    await tester.pump();
    final a = find.byKey(const ValueKey('a'));
    final b = find.byKey(const ValueKey('b'));
    expect(fill(tester, a), g.focus);
    final ring = (tester.widget<AnimatedContainer>(find.descendant(of: a, matching: find.byType(AnimatedContainer))).decoration!
            as BoxDecoration)
        .border! as Border;
    expect(ring.top.color, Colors.white);
    expect(fill(tester, b), g.cell);
    // Not focused, a danger row's label is red.
    expect(tester.widget<Text>(find.text('Sign out')).style!.color, g.nowLine);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(fill(tester, b), g.nowLine);
    expect(fill(tester, a), g.cell);
  });

  testWidgets('a moving pointer focuses a row; OK, a click and a tap press it', (tester) async {
    var pressed = 0;
    await show(
        tester,
        Column(children: [
          const SettingsRow(key: ValueKey('a'), label: 'Playback', autofocus: true, onPressed: _noop),
          SettingsRow(key: const ValueKey('b'), label: 'Retro look', onPressed: () => pressed++),
        ]));
    await tester.pump();
    final b = find.byKey(const ValueKey('b'));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(b));
    await tester.pump();
    expect(fill(tester, b), g.focus);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(pressed, 1);
    await tester.tap(b, kind: PointerDeviceKind.mouse);
    expect(pressed, 2);
    await tester.tap(b);
    expect(pressed, 3);
  });

  testWidgets('a locked row shows a lock in place of its icon; a badge shows its count', (tester) async {
    await show(tester, const SettingsRow(label: 'Channels', icon: Icons.live_tv, locked: true, badge: 2, onPressed: _noop));
    expect(find.byIcon(Icons.lock), findsOneWidget);
    expect(find.byIcon(Icons.live_tv), findsNothing);
    expect(find.text('2'), findsOneWidget);
  });

  testWidgets('a switch row flips with OK, a click and a tap', (tester) async {
    var on = true;
    await show(
        tester,
        StatefulBuilder(
          builder: (context, setState) => SettingsSwitchRow(
            label: 'Music channels',
            on: on,
            autofocus: true,
            onChanged: (v) => setState(() => on = v),
          ),
        ));
    await tester.pump();
    final row = tester.getRect(find.byType(SettingsRow));
    Rect thumb() => tester.getRect(find.descendant(
        of: find.byType(SettingsSwitchRow),
        matching: find.byWidgetPredicate((w) => w is Container && w.decoration is BoxDecoration &&
            (w.decoration! as BoxDecoration).shape == BoxShape.circle)));
    // On: the thumb is at the switch's end.
    expect(row.right - thumb().right, lessThan(60));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(on, isFalse);
    expect(row.right - thumb().right, greaterThan(60));
    await tester.tap(find.byType(SettingsSwitchRow), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(on, isTrue);
    await tester.tap(find.byType(SettingsSwitchRow));
    await tester.pumpAndSettle();
    expect(on, isFalse);
  });

  testWidgets('a long German label with a long value fits at 860 wide, the label in full', (tester) async {
    // The test font's glyphs are wider than the app's: at this scale they
    // match it.
    tester.platformDispatcher.textScaleFactorTestValue = 0.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    const label = 'Neue Folgen als Premiere zeigen';
    const value = 'Haupteinstellung (Ab und zu)';
    await show(tester, const SettingsRow(label: label, icon: Icons.closed_caption, value: value, chevron: true));
    expect(tester.takeException(), isNull);
    final text = tester.renderObject<RenderParagraph>(find.text(label));
    expect(text.didExceedMaxLines, isFalse, reason: 'the label is cut short');
    final valueText = tester.renderObject<RenderParagraph>(find.text(value));
    expect(valueText.didExceedMaxLines, isFalse, reason: 'the value is cut short');
    expect(tester.getRect(find.text(label)).right, lessThan(tester.getRect(find.text(value)).left));
  });

  testWidgets('squeezed to almost nothing (a turn\'s first frame), a row with a value lays out without an error',
      (tester) async {
    await show(tester, const SettingsRow(label: 'Number', icon: Icons.tag, value: '7'), width: 130);
    expect(tester.takeException(), isNull);
  });

  testWidgets('too narrow for both side by side, the value goes under the label, whole', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 0.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    const label = 'Reihenfolge';
    const value = 'Der Reihe nach (Serien wechseln sich ab)';
    await show(tester, const SettingsRow(label: label, icon: Icons.shuffle, value: value), width: 400);
    expect(tester.takeException(), isNull);
    expect(tester.getRect(find.text(value)).top, greaterThanOrEqualTo(tester.getRect(find.text(label)).bottom));
    expect(tester.renderObject<RenderParagraph>(find.text(value)).didExceedMaxLines, isFalse, reason: 'the value is cut short');
    expect(tester.renderObject<RenderParagraph>(find.text(label)).didExceedMaxLines, isFalse);
  });

  testWidgets('sections: an accent heading, rows 12 apart', (tester) async {
    await show(
        tester,
        const SettingsSection(title: 'Lineup', children: [
          SettingsRow(key: ValueKey('a'), label: 'Edit channels'),
          SettingsRow(key: ValueKey('b'), label: 'Number of channels'),
        ]));
    expect(find.text('LINEUP'), findsOneWidget);
    expect(tester.widget<Text>(find.text('LINEUP')).style!.color, g.accent);
    expect(tester.getTopLeft(find.byKey(const ValueKey('b'))).dy - tester.getBottomLeft(find.byKey(const ValueKey('a'))).dy, 12);
  });

  group('the choice picker', () {
    /// Opens the picker; pump to show it.
    Future<(String?,)?> open(WidgetTester tester) => showChoicePicker<String?>(
        screen,
        title: 'Guide range',
        help: 'How far ahead the guide goes.',
        choices: [null, '3 hours', '5 hours', '8 hours'],
        selected: '5 hours',
        label: (c) => c ?? 'Main setting',
      );

    String? focused() => FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<TvToggle>()?.label;

    testWidgets('focus starts on the current choice; picking returns it', (tester) async {
      await show(tester, const SizedBox());
      final result = open(tester);
      await tester.pumpAndSettle();
      expect(find.text('How far ahead the guide goes.'), findsOneWidget);
      expect(focused(), '5 hours');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(focused(), '8 hours');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(await result, ('8 hours',));
      expect(find.byType(Dialog), findsNothing);
    });

    testWidgets('a null choice can be picked, by tap', (tester) async {
      await show(tester, const SizedBox());
      final result = open(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Main setting'));
      await tester.pumpAndSettle();
      expect(await result, (null,));
    });

    testWidgets('Back returns null', (tester) async {
      await show(tester, const SizedBox());
      final result = open(tester);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(await result, isNull);
    });

    testWidgets('it fits on a portrait phone', (tester) async {
      const canvas = Size(1080, 2340);
      await show(tester, const SizedBox(),
          layout: const ScreenLayout.portrait(canvas), view: canvas, width: 1000);
      final result = open(tester);
      await tester.pumpAndSettle();
      final dialog = tester.getRect(find.byType(Dialog));
      expect(dialog.left, greaterThanOrEqualTo(0));
      expect(dialog.right, lessThanOrEqualTo(canvas.width));
      for (final label in ['Main setting', '3 hours', '5 hours', '8 hours']) {
        final r = tester.getRect(find.text(label));
        expect(r.right, lessThanOrEqualTo(dialog.right), reason: label);
        expect(r.bottom, lessThanOrEqualTo(canvas.height), reason: label);
      }
      expect(tester.takeException(), isNull);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(await result, isNull);
    });
  });
}

void _noop() {}

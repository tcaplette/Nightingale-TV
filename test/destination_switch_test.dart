import 'dart:ui' show Tristate;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/theme/tv_theme.dart';
import 'package:nightingale_tv/ui/widgets/destination_switch.dart';

/// The Guide | On Demand switch and bar (on-demand-navigation D1–D3).
void main() {
  final g = GuideTheme.cableGuide;

  Future<void> show(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(theme: g.toThemeData(), home: Material(child: Center(child: child))));
  }

  /// The fill of [d]'s segment.
  Color? fill(WidgetTester tester, Destination d) {
    final box = tester.widget<AnimatedContainer>(
        find.descendant(of: find.byKey(ValueKey('destination:${d.name}')), matching: find.byType(AnimatedContainer)));
    return (box.decoration! as BoxDecoration).color;
  }

  testWidgets('the selected segment is drawn distinctly; the highlight is the focus colour', (tester) async {
    await show(tester, DestinationSwitch(selected: Destination.guide, onSelect: (_) {}));
    expect(find.text('Guide'), findsOneWidget);
    expect(find.text('On Demand'), findsOneWidget);
    expect(fill(tester, Destination.guide), g.accent);
    expect(fill(tester, Destination.onDemand), Colors.transparent);
    await show(tester, DestinationSwitch(selected: Destination.guide, highlighted: Destination.onDemand, onSelect: (_) {}));
    expect(fill(tester, Destination.onDemand), g.focus);
    expect(fill(tester, Destination.guide), g.accent);
  });

  testWidgets('pointer: hover reports the segment, a click selects it', (tester) async {
    Destination? hovered, picked;
    await show(tester, DestinationSwitch(selected: Destination.guide, onSelect: (d) => picked = d, onHover: (d) => hovered = d));
    final onDemand = find.byKey(const ValueKey('destination:onDemand'));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(onDemand));
    await tester.pump();
    expect(hovered, Destination.onDemand);
    await tester.tap(onDemand, kind: PointerDeviceKind.mouse);
    expect(picked, Destination.onDemand);
  });

  testWidgets('focusable: the segments are D-pad stops, OK selects', (tester) async {
    Destination? picked;
    await show(tester, DestinationSwitch(selected: Destination.onDemand, focusable: true, onSelect: (d) => picked = d));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(fill(tester, Destination.guide), g.focus);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(picked, Destination.guide);
  });

  testWidgets('the bar: both destinations, the selected one marked, a tap selects', (tester) async {
    Destination? picked;
    await show(tester, DestinationBar(selected: Destination.onDemand, onSelect: (d) => picked = d));
    expect(tester.getSemantics(find.byKey(const ValueKey('destination-bar:onDemand'))).flagsCollection.isSelected, Tristate.isTrue);
    expect(tester.getSemantics(find.byKey(const ValueKey('destination-bar:guide'))).flagsCollection.isSelected, Tristate.isFalse);
    expect(tester.getSize(find.byKey(const ValueKey('destination-bar:guide'))).height, greaterThanOrEqualTo(48));
    await tester.tap(find.text('Guide'));
    expect(picked, Destination.guide);
  });
}

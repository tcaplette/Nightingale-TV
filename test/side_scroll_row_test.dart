import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/theme/tv_theme.dart';
import 'package:nightingale_tv/ui/widgets/side_scroll_row.dart';
import 'package:nightingale_tv/ui/widgets/tv_focus.dart';

/// Pointer arrows on sideways rows (pointer-focus "Sideways rows have arrows
/// for the pointer", on-demand-navigation D5).
void main() {
  const back = ValueKey('side-scroll-back'), forward = ValueKey('side-scroll-forward');
  late ScrollController controller;

  /// A 1000-wide row of [count] 200-wide focusable items, centred on a
  /// 1600×400 screen.
  Future<void> show(WidgetTester tester, {int count = 20, TextDirection direction = TextDirection.ltr}) async {
    tester.view.physicalSize = const Size(1600, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(
      theme: GuideTheme.cableGuide.toThemeData(),
      home: Directionality(
        textDirection: direction,
        child: Center(
          child: SizedBox(
            width: 1000,
            height: 200,
            child: SideScrollRow(
              controller: controller,
              child: ListView.builder(
                controller: controller,
                scrollDirection: Axis.horizontal,
                itemCount: count,
                itemBuilder: (_, i) => TvFocusable(
                  key: ValueKey('item$i'),
                  autofocus: i == 0,
                  onPressed: () {},
                  builder: (_, focused) => SizedBox(width: 200, child: Text('$i${focused ? '*' : ''}')),
                ),
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.pump();
  }

  Future<TestGesture> mouseOver(WidgetTester tester, Offset at) async {
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(1, 1));
    addTearDown(mouse.removePointer);
    await mouse.moveTo(at);
    await tester.pump();
    return mouse;
  }

  testWidgets('more to the right: › shows, ‹ doesn\'t', (tester) async {
    await show(tester);
    expect(find.byKey(forward), findsNothing, reason: 'no pointer yet');
    await mouseOver(tester, const Offset(800, 200));
    expect(find.byKey(forward), findsOneWidget);
    expect(find.byKey(back), findsNothing);
    expect(find.bySemanticsLabel('Scroll forward'), findsOneWidget);
  });

  testWidgets('clicking through: about one screenful, ‹ shows, focus stays; at the end › is gone', (tester) async {
    await show(tester);
    // Onto the row (the item under the pointer takes focus), then onto ›.
    final mouse = await mouseOver(tester, const Offset(800, 200));
    expect(find.text('2*'), findsOneWidget);
    await mouse.moveTo(const Offset(1270, 200));
    await tester.pump();
    expect(find.text('2*'), findsOneWidget, reason: 'the arrow is opaque: the item under it is not hover-focused');
    await mouse.down(const Offset(1270, 200));
    await mouse.up();
    await tester.pumpAndSettle();
    expect(controller.offset, closeTo(850, 1));
    expect(find.byKey(back), findsOneWidget);
    expect(find.text('2*', skipOffstage: false), findsOneWidget, reason: 'focus stays where it was, out of view');
    for (var i = 0; i < 6 && find.byKey(forward).evaluate().isNotEmpty; i++) {
      await tester.tapAt(const Offset(1270, 200), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
    }
    expect(controller.offset, controller.position.maxScrollExtent);
    expect(find.byKey(forward), findsNothing);
    expect(find.text('19'), findsOneWidget);
    expect(find.byKey(back), findsOneWidget);
    // A D-pad press scrolls back to the focused item, and the next moves on.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(find.text('2*'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(find.text('3*'), findsOneWidget);
  });

  testWidgets('leaving the row hides both arrows', (tester) async {
    await show(tester);
    controller.jumpTo(400);
    await tester.pump();
    final mouse = await mouseOver(tester, const Offset(800, 200));
    expect(find.byKey(back), findsOneWidget);
    expect(find.byKey(forward), findsOneWidget);
    await mouse.moveTo(const Offset(800, 20));
    await tester.pump();
    expect(find.byKey(back), findsNothing);
    expect(find.byKey(forward), findsNothing);
  });

  testWidgets('a row that fits shows no arrow', (tester) async {
    await show(tester, count: 4);
    await mouseOver(tester, const Offset(800, 200));
    expect(find.byKey(back), findsNothing);
    expect(find.byKey(forward), findsNothing);
  });

  testWidgets('the D-pad moves along the row without arrows and never lands on one', (tester) async {
    await show(tester);
    for (var i = 0; i < 19; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(find.byKey(forward), findsNothing);
      expect(find.byKey(back), findsNothing);
    }
    expect(find.text('19*'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(find.text('19*'), findsOneWidget);
  });

  testWidgets('touch shows no arrows, and a drag scrolls', (tester) async {
    await show(tester);
    await tester.dragFrom(const Offset(1000, 200), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(controller.offset, greaterThan(0));
    expect(find.byKey(back), findsNothing);
    expect(find.byKey(forward), findsNothing);
  });

  testWidgets('right to left: the start arrow is on the right and scrolls toward the start', (tester) async {
    await show(tester, direction: TextDirection.rtl);
    final mouse = await mouseOver(tester, const Offset(800, 200));
    expect(find.byKey(back), findsNothing);
    expect(tester.getCenter(find.byKey(forward)).dx, lessThan(800), reason: 'the end is on the left');
    await mouse.down(tester.getCenter(find.byKey(forward)));
    await mouse.up();
    await tester.pumpAndSettle();
    expect(controller.offset, closeTo(850, 1));
    expect(tester.getCenter(find.byKey(back)).dx, greaterThan(800), reason: 'the start is on the right');
    await mouse.down(tester.getCenter(find.byKey(back)));
    await mouse.up();
    await tester.pumpAndSettle();
    expect(controller.offset, 0);
    expect(find.byKey(back), findsNothing);
  });
}

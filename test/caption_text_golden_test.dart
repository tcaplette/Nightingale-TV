// Text captions in each preset and edge, drawn with the bundled fonts, so a
// change to the one caption renderer (caption-style D2) shows as a diff.
// Linux only: goldens are rendered by the host's engine.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/playback/caption_size.dart';
import 'package:nightingale_tv/playback/caption_style.dart';

import 'language_arb_support.dart';

/// A strip of captions over a mid-gray picture, one per look.
Widget strip(List<CaptionLook> looks, {CaptionSize size = CaptionSize.medium}) => MaterialApp(
      debugShowCheckedModeBanner: false,
      home: DefaultTextStyle(
        style: const TextStyle(fontFamily: 'Barlow'),
        child: ColoredBox(
          color: const Color(0xff7f8a99),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final look in looks)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: CaptionText(const ['Captions look like this'], look: look, size: size),
                ),
            ],
          ),
        ),
      ),
    );

Future<void> pumpStrip(WidgetTester tester, List<CaptionLook> looks) async {
  tester.view.physicalSize = Size(1400, 100.0 * looks.length);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(strip(looks));
}

List<CaptionLook> edges(CaptionColor text) => [
      for (final e in CaptionEdge.values)
        CaptionLook(textColor: text, backgroundOpacity: 0, edge: e),
    ];

void main() {
  setUpAll(loadAppFonts);
  final linux = !Platform.isLinux;

  testWidgets('Default and the four presets', (tester) async {
    await pumpStrip(tester, [
      for (final p in [CaptionPreset.standard, CaptionPreset.whiteOnBlack, CaptionPreset.blackOnWhite, CaptionPreset.yellowOnBlack,
        CaptionPreset.yellowOnBlue])
        CaptionStyle(p).resolve(null),
    ]);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/captions_presets.png'));
  }, skip: linux);

  testWidgets('each edge on white text', (tester) async {
    await pumpStrip(tester, edges(CaptionColor.white));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/captions_edges_white.png'));
  }, skip: linux);

  testWidgets('each edge on black text, drawn in white', (tester) async {
    await pumpStrip(tester, edges(CaptionColor.black));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/captions_edges_black.png'));
  }, skip: linux);

  // The fonts are the system's generic families, which the test engine
  // doesn't have; they're checked by family below.
  testWidgets('Custom: colors and opacities', (tester) async {
    await pumpStrip(tester, [
      const CaptionLook(textColor: CaptionColor.cyan, textOpacity: 50, backgroundColor: CaptionColor.magenta, backgroundOpacity: 25),
      const CaptionLook(textColor: CaptionColor.green, backgroundColor: CaptionColor.red, backgroundOpacity: 75),
      const CaptionLook(textColor: CaptionColor.blue, backgroundColor: CaptionColor.white, backgroundOpacity: 50),
    ]);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/captions_custom.png'));
  }, skip: linux);

  group('geometry', () {
    TextStyle styleOf(WidgetTester tester, {bool fill = true}) {
      final texts = tester.widgetList<Text>(find.byType(Text)).toList();
      return (fill ? texts.last : texts.first).style!;
    }

    testWidgets('background opacity 0 draws no box', (tester) async {
      await pumpStrip(tester, [const CaptionLook(backgroundOpacity: 0)]);
      expect(styleOf(tester).background, isNull);
      expect(styleOf(tester).backgroundColor, isNull);
      await pumpStrip(tester, [const CaptionLook(backgroundOpacity: 0, edge: CaptionEdge.outline)]);
      expect(find.byType(Text), findsNWidgets(2), reason: 'outline: a stroked copy under the fill');
      for (final t in tester.widgetList<Text>(find.byType(Text))) {
        expect(t.style!.background, isNull);
      }
    });

    testWidgets('a box behind the lines in the background color', (tester) async {
      await pumpStrip(tester, [CaptionStyle(CaptionPreset.yellowOnBlue).resolve(null)]);
      expect(styleOf(tester).background!.color, const Color(0xff0000ff));
      expect(styleOf(tester).color, const Color(0xffffff00));
    });

    testWidgets('outline: the stroke under the fill, about 8% of the font size, the box under both', (tester) async {
      await pumpStrip(tester, [const CaptionLook(edge: CaptionEdge.outline, backgroundOpacity: 50)]);
      final stroke = styleOf(tester, fill: false);
      expect(stroke.foreground!.style, PaintingStyle.stroke);
      expect(stroke.foreground!.strokeWidth, closeTo(54 * 0.08, 1e-6));
      expect(stroke.background, isNotNull);
      expect(styleOf(tester).background, isNull);
    });

    testWidgets('drop shadow below right; raised and depressed light one side, shade the other', (tester) async {
      await pumpStrip(tester, [const CaptionLook(edge: CaptionEdge.dropShadow)]);
      final drop = styleOf(tester).shadows!.single;
      expect(drop.offset.dx > 0 && drop.offset.dy > 0, isTrue);
      await pumpStrip(tester, [const CaptionLook(edge: CaptionEdge.raised)]);
      final raised = styleOf(tester).shadows!;
      expect(raised.first.offset.dx < 0 && raised.last.offset.dx > 0, isTrue);
      expect(raised.last.color.toARGB32(), 0xff000000, reason: 'shade below right');
      await pumpStrip(tester, [const CaptionLook(edge: CaptionEdge.depressed)]);
      expect(styleOf(tester).shadows!.first.color.toARGB32(), 0xff000000, reason: 'shade above left');
    });

    testWidgets('the four fonts: the app\'s, then the generic families', (tester) async {
      final families = <String?>[];
      for (final f in CaptionFont.values) {
        await pumpStrip(tester, [CaptionLook(font: f)]);
        families.add(styleOf(tester).fontFamily);
      }
      expect(families, [null, 'sans-serif', 'serif', 'monospace']);
    });

    testWidgets('the guide preview: captions shrink with the picture', (tester) async {
      Future<double> fontIn(Size box) async {
        await tester.pumpWidget(Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: SizedBox.fromSize(
              size: box,
              child: const CaptionOverlay(['Hello'], look: CaptionLook.standard, size: CaptionSize.large),
            ),
          ),
        ));
        return tester.widget<Text>(find.byType(Text)).style!.fontSize!;
      }

      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      expect(await fontIn(const Size(1920, 1080)), 68);
      expect(await fontIn(const Size(480, 270)), closeTo(68 * 0.25, 1e-6));
      expect(tester.getBottomLeft(find.byType(Text)).dy, closeTo(540 + 135 - captionPadding.bottom, 1),
          reason: 'bottom centre, inside the padding');
    });
  });
}

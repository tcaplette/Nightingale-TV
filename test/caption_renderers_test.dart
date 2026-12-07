// Every player draws its text captions with CaptionText in the profile's
// style and size (caption-style "One look on every player").
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/playback/caption_size.dart';
import 'package:nightingale_tv/playback/caption_style.dart';
import 'package:nightingale_tv/playback/exo_tuner_player.dart';
import 'package:nightingale_tv/playback/tuner_player.dart';

void main() {
  final yellow = CaptionStyle(CaptionPreset.yellowOnBlack).resolve(null);

  Future<void> pump(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: SizedBox.expand(child: child)));
  }

  TextStyle fill(WidgetTester tester) => tester.widgetList<Text>(find.byType(Text)).last.style!;

  group('ExoPlayer (Android)', () {
    testWidgets('text cues in the profile\'s style and size, changing live', (tester) async {
      final cues = ValueNotifier(const ExoCues(['Hello', ' there '], []));
      final size = ValueNotifier(CaptionSize.large);
      final look = ValueNotifier(yellow);
      await pump(tester, ExoTextCues(cues, size, look));
      expect(find.text('Hello\nthere'), findsOneWidget);
      expect(fill(tester).color, const Color(0xffffff00));
      expect(fill(tester).background!.color.toARGB32(), 0xff000000);
      expect(fill(tester).fontSize, 68);
      look.value = const CaptionLook(backgroundOpacity: 0, edge: CaptionEdge.outline);
      await tester.pump();
      expect(find.byType(Text), findsNWidgets(2), reason: 'broadcast captions take the outline too');
      expect(fill(tester).background, isNull);
      cues.value = ExoCues.none;
      await tester.pump();
      expect(find.byType(Text), findsNothing);
    });
  });

  group('media_kit (Linux)', () {
    testWidgets('lines appear and clear with the subtitle stream, in the profile\'s style', (tester) async {
      final stream = StreamController<List<String>>.broadcast(sync: true);
      addTearDown(stream.close);
      final size = ValueNotifier(CaptionSize.medium);
      final look = ValueNotifier(yellow);
      await pump(tester, MpvTextCues(stream.stream, size, look, initial: const ['', '']));
      expect(find.byType(Text), findsNothing);
      stream.add(const ['Where are you going?', '']);
      await tester.pump();
      expect(find.text('Where are you going?'), findsOneWidget);
      expect(fill(tester).color, const Color(0xffffff00));
      expect(fill(tester).fontSize, 54);
      size.value = CaptionSize.extraLarge;
      look.value = CaptionStyle(CaptionPreset.blackOnWhite).resolve(null);
      await tester.pump();
      expect(fill(tester).fontSize, 84);
      expect(fill(tester).color, const Color(0xff000000));
      stream.add(const ['', '']);
      await tester.pump();
      expect(find.byType(Text), findsNothing, reason: 'cleared with the stream');
      stream.add(const ['Two', 'lines']);
      await tester.pump();
      expect(find.text('Two\nlines'), findsOneWidget);
    });

    testWidgets('starts with the line already showing', (tester) async {
      await pump(tester, MpvTextCues(const Stream.empty(), ValueNotifier(CaptionSize.medium), ValueNotifier(CaptionLook.standard),
          initial: const ['Already here', '']));
      expect(find.text('Already here'), findsOneWidget);
    });
  });
}

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/app_scope.dart';
import 'package:nightingale_tv/app_state.dart';
import 'package:nightingale_tv/platform/platform_info.dart';
import 'package:nightingale_tv/playback/caption_size.dart';
import 'package:nightingale_tv/playback/caption_style.dart';
import 'package:nightingale_tv/playback/subtitles.dart';
import 'package:nightingale_tv/playback/tuner.dart';
import 'package:nightingale_tv/server/media_server.dart';
import 'package:nightingale_tv/theme/tv_theme.dart';
import 'package:nightingale_tv/ui/captions_picker.dart';
import 'package:nightingale_tv/ui/playback_screen.dart';
import 'package:nightingale_tv/ui/widgets/screen_layout.dart';
import 'package:nightingale_tv/ui/widgets/settings_rows.dart';
import 'package:nightingale_tv/ui/widgets/tv_focus.dart';

import 'fake_playback.dart';
import 'fixtures.dart';

const english = SubtitleTrack(id: '2', codec: 'subrip', language: 'eng', position: 0);
const spanish = SubtitleTrack(id: '3', codec: 'subrip', language: 'spa', position: 1);

class _Tuner extends Tuner {
  _Tuner(super.app, {super.player});

  List<SubtitleTrack> tracks = const [english, spanish];
  bool burned = false;
  bool live = false;

  @override
  bool get captionsBurnedIn => burned;
  @override
  bool get isLive => live;
  @override
  List<SubtitleTrack>? get subtitleTracks => tracks;
  @override
  Future<List<SubtitleTrack>?> loadSubtitleTracks() async => tracks;
}

void main() {
  late Directory dir;
  late AppState app;
  late _Tuner tuner;
  late BuildContext screen;

  Future<void> start(WidgetTester tester, {ScreenLayout? layout, Widget? home, Size view = const Size(1920, 1080)}) async {
    tester.view.physicalSize = view;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('nightingale_tv_caption_picker');
      app = await signedInApp(dir, fakeLibrary());
      await app.setPlayback(app.settings.playback.copyWith(captions: true));
    });
    tuner = _Tuner(app, player: FakePlayer([]))..shownSubtitle = english;
    final body = Builder(builder: (context) {
      screen = context;
      return home ?? const SizedBox.expand();
    });
    await tester.pumpWidget(MaterialApp(
      theme: GuideTheme.cableGuide.toThemeData(),
      // Above the Navigator, as TvCanvas is: dialogs are under it too.
      builder: layout == null ? null : (context, child) => ScreenLayoutScope(layout: layout, child: child!),
      home: AppScope(app: app, tuner: tuner, child: body),
    ));
    addTearDown(() async {
      tuner.dispose();
      for (var i = 0; i < 5; i++) {
        await tester.pump();
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      }
      await tester.runAsync(() async {
        await app.close();
        await dir.delete(recursive: true);
      });
    });
  }

  /// The test font's glyphs are far wider than the app's: at this scale the
  /// sizes are one row, as they are on a TV.
  void realisticTextWidth(WidgetTester tester) {
    tester.platformDispatcher.textScaleFactorTestValue = 0.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

  Future<void> open(WidgetTester tester) async {
    showCaptionsPicker(screen, tuner);
    await tester.pumpAndSettle();
  }

  Finder inDialog(Finder f) => find.descendant(of: find.byType(Dialog), matching: f);

  TvToggle toggle(WidgetTester tester, String label) => tester.widget<TvToggle>(
      inDialog(find.byWidgetPredicate((w) => w is TvToggle && w.label == label)));

  String? focused() {
    final context = FocusManager.instance.primaryFocus?.context;
    return context?.findAncestorWidgetOfExactType<TvToggle>()?.label ?? (context?.findAncestorWidgetOfExactType<TvButton>()?.label ?? context?.findAncestorWidgetOfExactType<SettingsRow>()?.label);
  }

  Text sample(WidgetTester tester) => tester.widget<Text>(find.text(captionSampleText));

  List<String> sizeLabels() => [for (final s in CaptionSize.values) s.label];

  /// Taps [label] in the picker, scrolled into view first as a pointer user
  /// would: the picker can be taller than the screen.
  Future<void> tapIn(WidgetTester tester, String label) async {
    final target = inDialog(find.text(label));
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
  }

  Future<void> key(WidgetTester tester, LogicalKeyboardKey k) async {
    await tester.sendKeyEvent(k);
    await tester.pumpAndSettle();
  }

  testWidgets('opens focused on the current track; Style, then Size, above it; Left and Right move along them', (tester) async {
    realisticTextWidth(tester);
    await start(tester);
    await open(tester);
    expect(focused(), subtitleLabel(english));
    expect(toggle(tester, 'Medium').on, isTrue);
    expect(tester.getTopLeft(inDialog(find.text('Size'))).dy, lessThan(tester.getTopLeft(inDialog(find.text('Off'))).dy));

    await key(tester, LogicalKeyboardKey.arrowUp);
    expect(focused(), 'Off');
    await key(tester, LogicalKeyboardKey.arrowUp);
    expect(focused(), 'Default', reason: 'the Style row; Use system style only on Android');
    await key(tester, LogicalKeyboardKey.arrowUp);
    expect(sizeLabels(), contains(focused()));
    expect(focused(), 'Small', reason: 'straight above the left-aligned rows');
    await key(tester, LogicalKeyboardKey.arrowRight);
    expect(focused(), 'Medium');
    await key(tester, LogicalKeyboardKey.arrowLeft);
    expect(focused(), 'Small');
  });

  testWidgets('choosing a size saves it, applies it and leaves the picker open with focus kept', (tester) async {
    realisticTextWidth(tester);
    await start(tester);
    final player = tuner.media as FakePlayer;
    await open(tester);
    expect(sample(tester).style!.fontSize, 54);

    for (var i = 0; i < 6 && !sizeLabels().contains(focused()); i++) {
      await key(tester, LogicalKeyboardKey.arrowUp);
    }
    for (var i = 0; i < 4 && focused() != 'Large'; i++) {
      await key(tester, LogicalKeyboardKey.arrowRight);
    }
    await key(tester, LogicalKeyboardKey.enter);

    expect(find.byType(Dialog), findsOneWidget);
    expect(focused(), 'Large');
    expect(app.settings.playback.captionSize, CaptionSize.large);
    expect(player.captionSizes.last, CaptionSize.large);
    expect(toggle(tester, 'Large').on, isTrue);
    expect(toggle(tester, 'Medium').on, isFalse);
    expect(sample(tester).style!.fontSize, 68);
  });

  testWidgets('the sample is drawn in the profile\'s style, and follows a change', (tester) async {
    await start(tester);
    await open(tester);
    expect(sample(tester).style!.color, const Color(0xffffffff));
    expect(sample(tester).style!.background!.color.toARGB32(), 0xaa000000, reason: 'Default');
    await tester.runAsync(() =>
        app.setPlayback(app.settings.playback.copyWith(captionStyle: () => const CaptionStyle(CaptionPreset.yellowOnBlack))));
    await tester.pump();
    expect(sample(tester).style!.color, const Color(0xffffff00));
    expect(sample(tester).style!.background!.color.toARGB32(), 0xff000000);
  });

  testWidgets('with a pointer or touch too', (tester) async {
    await start(tester);
    await open(tester);
    await tapIn(tester, 'Extra large');
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsOneWidget);
    expect(app.captionSize.value, CaptionSize.extraLarge);
  });

  testWidgets('the rows below stay where they are whatever the size', (tester) async {
    await start(tester);
    await open(tester);
    // Measured from the Size heading: the picker may scroll to the row.
    double y0() => tester.getTopLeft(inDialog(find.text('Off'))).dy - tester.getTopLeft(inDialog(find.text('Size'))).dy;
    final y = y0();
    for (final s in CaptionSize.values) {
      await tapIn(tester, s.label);
      await tester.pumpAndSettle();
      expect(y0(), y, reason: s.label);
    }
  });

  testWidgets('captions off: the size is still saved', (tester) async {
    await start(tester);
    await tester.runAsync(() => app.setPlayback(app.settings.playback.copyWith(captions: false)));
    await open(tester);
    await tapIn(tester, 'Small');
    await tester.pumpAndSettle();
    expect(app.settings.playback.captionSize, CaptionSize.small);
    expect(app.settings.playback.captions, isFalse);
  });

  testWidgets('on a live channel too', (tester) async {
    await start(tester);
    tuner.live = true;
    await open(tester);
    expect(focused(), 'On');
    await tapIn(tester, 'Large');
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsOneWidget);
    expect(app.captionSize.value, CaptionSize.large);
  });

  testWidgets('a track row still closes the picker', (tester) async {
    await start(tester);
    await open(tester);
    await tapIn(tester, 'Off');
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
  });

  testWidgets('burned in: the note replaces the sizes and the track rows still work', (tester) async {
    await start(tester);
    tuner.burned = true;
    await open(tester);
    expect(find.text(burnedInCaptionsNote), findsOneWidget);
    expect(inDialog(find.text('Large')), findsNothing);
    expect(find.text(captionSampleText), findsNothing);
    expect(focused(), subtitleLabel(english));
    await tapIn(tester, 'Off');
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
  });

  testWidgets('upright, the sample is scaled to the picture', (tester) async {
    await start(tester, layout: const ScreenLayout.portrait(Size(1080, 2000)), view: const Size(1080, 2000));
    await open(tester);
    expect(sample(tester).style!.fontSize, closeTo(54 * 1080 / 1920, 1e-9));
  });

  testWidgets('a long track list scrolls, and focus stays in view', (tester) async {
    await start(tester);
    tuner.tracks = [for (var i = 0; i < 30; i++) SubtitleTrack(id: '$i', codec: 'subrip', language: 'eng', position: i, title: 'Track $i')];
    tuner.shownSubtitle = tuner.tracks[25];
    await open(tester);
    expect(tester.takeException(), isNull);
    final row = find.ancestor(of: find.text(subtitleLabel(tuner.tracks[25])), matching: find.byType(TvToggle));
    expect(tester.getRect(row).bottom, lessThanOrEqualTo(1080));
    expect(tester.getRect(row).top, greaterThanOrEqualTo(0));
  });

  testWidgets('the menu edits the same size the picker shows', (tester) async {
    await start(tester, home: const PlaybackScreen(), view: const Size(1920, 4000));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TvToggle, 'Large'));
    await tester.pumpAndSettle();
    expect(app.settings.playback.captionSize, CaptionSize.large);
    expect(tester.widget<TvToggle>(find.widgetWithText(TvToggle, 'Large')).on, isTrue);

    await open(tester);
    expect(toggle(tester, 'Large').on, isTrue);
    await tapIn(tester, 'Small');
    await tester.pumpAndSettle();
    Navigator.of(screen).pop();
    await tester.pumpAndSettle();
    expect(tester.widget<TvToggle>(find.widgetWithText(TvToggle, 'Small')).on, isTrue);
    expect(tester.widget<TvToggle>(find.widgetWithText(TvToggle, 'Large')).on, isFalse);
  });

  group('caption style (caption-style D5)', () {
    Finder byKey(String k) => find.byKey(ValueKey(k));
    TvToggle keyed(WidgetTester tester, String k) => tester.widget<TvToggle>(byKey(k));
    final yellowOnBlack = CaptionStyle(CaptionPreset.yellowOnBlack).resolve(null);

    testWidgets('choosing a preset with the D-pad: applied at once, the picker open with it focused', (tester) async {
      realisticTextWidth(tester);
      await start(tester);
      final player = tuner.media as FakePlayer;
      await open(tester);
      await key(tester, LogicalKeyboardKey.arrowUp);
      await key(tester, LogicalKeyboardKey.arrowUp);
      expect(focused(), 'Default');
      for (var i = 0; i < 6 && focused() != 'Yellow on black'; i++) {
        await key(tester, LogicalKeyboardKey.arrowRight);
      }
      await key(tester, LogicalKeyboardKey.enter);
      expect(find.byType(Dialog), findsOneWidget);
      expect(focused(), 'Yellow on black');
      expect(keyed(tester, 'caption-preset-yellowOnBlack').on, isTrue);
      expect(keyed(tester, 'caption-preset-standard').on, isFalse);
      expect(app.settings.playback.captionStyle, const CaptionStyle(CaptionPreset.yellowOnBlack));
      expect(player.captionLooks.last, yellowOnBlack, reason: 'the captions on screen');
      expect(sample(tester).style!.color, const Color(0xffffff00));
    });

    testWidgets('with a pointer or touch too', (tester) async {
      await start(tester);
      await open(tester);
      await tester.ensureVisible(byKey('caption-preset-yellowOnBlue'));
      await tester.pumpAndSettle();
      await tester.tap(byKey('caption-preset-yellowOnBlue'), kind: PointerDeviceKind.touch);
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsOneWidget);
      expect(app.captionLook.value.backgroundColor, CaptionColor.blue);
      await tester.ensureVisible(byKey('caption-preset-blackOnWhite'));
      await tester.pumpAndSettle();
      await tester.tap(byKey('caption-preset-blackOnWhite'), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(app.captionLook.value.textColor, CaptionColor.black);
    });

    testWidgets('Use system style is offered on Android only', (tester) async {
      await start(tester);
      await open(tester);
      expect(byKey('caption-preset-system'), findsNothing, reason: 'Linux has no system style');
      expect(keyed(tester, 'caption-preset-standard').on, isTrue, reason: 'not chosen is Default here');
      Navigator.pop(tester.element(find.byType(Dialog)));
      await tester.pumpAndSettle();
      PlatformInfo.debugOverride = TargetPlatform.android;
      addTearDown(PlatformInfo.debugReset);
      await open(tester);
      expect(keyed(tester, 'caption-preset-system').on, isTrue, reason: 'not chosen follows the system');
      expect(find.text('Use system style'), findsOneWidget);
    });

    testWidgets('a PGS track: the note where the Style row was; the track and size rows still work', (tester) async {
      await start(tester);
      const pgs = SubtitleTrack(id: '4', codec: 'pgssub', language: 'eng', position: 2, title: 'PGS');
      tuner.tracks = const [english, pgs];
      tuner.shownSubtitle = pgs;
      await open(tester);
      expect(byKey('caption-style-fixed'), findsOneWidget);
      expect(find.text(captionStyleFixedNote), findsOneWidget);
      expect(byKey('caption-preset-standard'), findsNothing);
      await tapIn(tester, 'Large');
      await tester.pumpAndSettle();
      expect(app.captionSize.value, CaptionSize.large);
      expect(toggle(tester, subtitleLabel(english)).onPressed, isNotNull);
    });

    testWidgets('a burned conversion: the note', (tester) async {
      await start(tester);
      tuner.burned = true;
      await open(tester);
      expect(byKey('caption-style-fixed'), findsOneWidget);
      expect(byKey('caption-preset-standard'), findsNothing);
    });

    testWidgets('a live channel\'s broadcast captions can be styled', (tester) async {
      await start(tester);
      tuner.live = true;
      tuner.shownSubtitle = null;
      await open(tester);
      expect(byKey('caption-preset-standard'), findsOneWidget);
      expect(byKey('caption-style-fixed'), findsNothing);
    });

    group('the style panel', () {
      Future<void> openPanel(WidgetTester tester) async {
        await open(tester);
        await tester.ensureVisible(byKey('caption-customize'));
        await tester.pumpAndSettle();
        await tester.tap(byKey('caption-customize'));
        await tester.pumpAndSettle();
        expect(find.byType(Dialog), findsNothing, reason: 'the picker closes, the picture shows');
        expect(byKey('caption-style-panel'), findsOneWidget);
      }

      testWidgets('D-pad: Edge to Drop shadow changes the captions at once; the style becomes Custom; Back closes', (tester) async {
        realisticTextWidth(tester);
        await start(tester);
        final player = tuner.media as FakePlayer;
        await openPanel(tester);
        expect(focused(), 'White', reason: 'starts on the text color in force');
        for (var i = 0; i < 4; i++) {
          await key(tester, LogicalKeyboardKey.arrowDown);
        }
        expect(focused(), 'None', reason: 'down to the Edge row');
        for (var i = 0; i < 4 && focused() != 'Drop shadow'; i++) {
          await key(tester, LogicalKeyboardKey.arrowRight);
        }
        await key(tester, LogicalKeyboardKey.enter);
        expect(app.captionLook.value.edge, CaptionEdge.dropShadow);
        expect(player.captionLooks.last.edge, CaptionEdge.dropShadow, reason: 'the captions over the program');
        expect(app.settings.playback.captionStyle!.preset, CaptionPreset.custom);
        expect(app.captionLook.value.textColor, CaptionColor.white, reason: 'started from the style in force');
        expect(byKey('caption-style-panel'), findsOneWidget, reason: 'stays open');
        await key(tester, LogicalKeyboardKey.escape);
        expect(byKey('caption-style-panel'), findsNothing);
      });

      testWidgets('pointer and touch; a preset becomes Custom from its own look', (tester) async {
        await start(tester);
        await tester.runAsync(() => app.setCaptionPreset(CaptionPreset.yellowOnBlue));
        await openPanel(tester);
        await tester.tap(byKey('caption-edge-${CaptionEdge.outline}'), kind: PointerDeviceKind.mouse);
        await tester.pumpAndSettle();
        expect(app.captionLook.value,
            const CaptionLook(textColor: CaptionColor.yellow, backgroundColor: CaptionColor.blue, backgroundOpacity: 100, edge: CaptionEdge.outline));
        await tester.ensureVisible(byKey('caption-backgroundOpacity-0'));
        await tester.pumpAndSettle();
        await tester.tap(byKey('caption-backgroundOpacity-0'), kind: PointerDeviceKind.touch);
        await tester.pumpAndSettle();
        expect(app.captionLook.value.backgroundOpacity, 0);
        expect(keyed(tester, 'caption-backgroundOpacity-0').on, isTrue);
        expect(app.settings.playback.captionStyle!.preset, CaptionPreset.custom);
      });

      testWidgets('leaves the bottom-centre captions in view', (tester) async {
        await start(tester);
        await openPanel(tester);
        final panel = tester.getRect(byKey('caption-style-panel'));
        expect(panel.left, greaterThan(1920 * 0.6), reason: 'a side panel at the end');
        expect(panel.right, 1920);
      });
    });

    testWidgets('Menu > Playback: cyan text from the menu; the picker shows Custom after', (tester) async {
      await start(tester, home: const PlaybackScreen(), view: const Size(1920, 6000));
      await tester.pumpAndSettle();
      expect(byKey('menu-caption-sample'), findsOneWidget);
      await tester.ensureVisible(byKey('caption-text-${CaptionColor.cyan}'));
      await tester.pumpAndSettle();
      await tester.tap(byKey('caption-text-${CaptionColor.cyan}'));
      await tester.pumpAndSettle();
      expect(app.captionLook.value.textColor, CaptionColor.cyan);
      expect(app.settings.playback.captionStyle!.preset, CaptionPreset.custom);
      final menuSample = tester.widget<Text>(find.descendant(of: byKey('menu-caption-sample'), matching: find.byType(Text)).last);
      expect(menuSample.style!.color, const Color(0xff00ffff));
      await open(tester);
      expect(tester.widget<TvToggle>(inDialog(byKey('caption-preset-custom'))).on, isTrue);
    });

    testWidgets('Menu > Playback with the D-pad: a preset row and the parts', (tester) async {
      await start(tester, home: const PlaybackScreen(), view: const Size(1920, 6000));
      await tester.pumpAndSettle();
      await tester.ensureVisible(byKey('caption-preset-standard'));
      await tester.pumpAndSettle();
      Focus.of(tester.element(find.descendant(of: byKey('caption-preset-standard'), matching: find.byType(Text)).first)).requestFocus();
      await tester.pumpAndSettle();
      expect(focused(), 'Default');
      await key(tester, LogicalKeyboardKey.arrowRight);
      await key(tester, LogicalKeyboardKey.enter);
      expect(app.settings.playback.captionStyle, const CaptionStyle(CaptionPreset.whiteOnBlack));
    });
  });
}

import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/account/record_codec.dart';
import 'package:nightingale_tv/account/sync_schema.dart';
import 'package:nightingale_tv/app_state.dart';
import 'package:nightingale_tv/platform/platform_info.dart';
import 'package:nightingale_tv/playback/caption_style.dart';
import 'package:nightingale_tv/theme/tv_theme.dart';
import 'package:nightingale_tv/ui/caption_style_panel.dart';
import 'package:nightingale_tv/ui/widgets/tv_focus.dart';

import 'fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('presets', () {
    Color text(CaptionPreset p) => CaptionStyle(p).resolve(null).text;
    Color box(CaptionPreset p) => CaptionStyle(p).resolve(null).background;

    test('Default is white on the old 67% black box', () {
      expect(text(CaptionPreset.standard), const Color(0xffffffff));
      expect(box(CaptionPreset.standard), const Color(0xaa000000));
      expect(CaptionStyle.standard.resolve(null).edge, CaptionEdge.none);
      expect(CaptionStyle.standard.resolve(null).font, CaptionFont.standard);
    });

    test('the four color presets, on opaque boxes', () {
      expect((text(CaptionPreset.whiteOnBlack), box(CaptionPreset.whiteOnBlack)), (const Color(0xffffffff), const Color(0xff000000)));
      expect((text(CaptionPreset.blackOnWhite), box(CaptionPreset.blackOnWhite)), (const Color(0xff000000), const Color(0xffffffff)));
      expect((text(CaptionPreset.yellowOnBlack), box(CaptionPreset.yellowOnBlack)), (const Color(0xffffff00), const Color(0xff000000)));
      expect((text(CaptionPreset.yellowOnBlue), box(CaptionPreset.yellowOnBlue)), (const Color(0xffffff00), const Color(0xff0000ff)));
    });

    test('the eight colors are the CEA-708 primaries', () {
      expect([for (final c in CaptionColor.values) c.rgb.toARGB32()], [
        0xffffffff, 0xffffff00, 0xff00ff00, 0xff00ffff, 0xff0000ff, 0xffff00ff, 0xffff0000, 0xff000000, //
      ]);
    });

    test('Use system style is the system\'s look, Default where there is none', () {
      const sys = CaptionLook(textColor: CaptionColor.green, backgroundOpacity: 50);
      expect(CaptionStyle.system.resolve(sys), sys);
      expect(CaptionStyle.system.resolve(null), CaptionLook.standard);
      expect(CaptionStyle.resolveChosen(null, sys), sys, reason: 'not chosen follows the system');
      expect(CaptionStyle.resolveChosen(const CaptionStyle(CaptionPreset.yellowOnBlue), sys).textColor, CaptionColor.yellow,
          reason: 'a choice wins over the system');
    });

    test('opacities and edges', () {
      const look = CaptionLook(textOpacity: 50, backgroundOpacity: 0, edge: CaptionEdge.outline);
      expect(look.text.a, closeTo(0.5, 0.01));
      expect(look.background.a, 0);
      expect(look.edgeColor.toARGB32() & 0xffffff, 0x000000);
      expect(const CaptionLook(textColor: CaptionColor.black).edgeColor.toARGB32() & 0xffffff, 0xffffff,
          reason: 'the edge round black text is white');
    });

    test('Default as Custom snaps its box to the 75% step', () {
      final custom = CaptionLook.standard.toCustom();
      expect(custom.preset, CaptionPreset.custom);
      expect(custom.look!.backgroundOpacity, 75);
      expect(custom.look!.backgroundAlpha, isNull);
      expect(CaptionLook.standard.copyWith(edge: CaptionEdge.raised).backgroundAlpha, 0xaa, reason: 'the box is kept');
      expect(CaptionLook.standard.copyWith(backgroundColor: CaptionColor.blue).backgroundAlpha, isNull);
    });
  });

  group('JSON', () {
    const custom = CaptionStyle.custom(CaptionLook(
        textColor: CaptionColor.cyan,
        textOpacity: 75,
        backgroundColor: CaptionColor.magenta,
        backgroundOpacity: 25,
        edge: CaptionEdge.depressed,
        font: CaptionFont.monospace));

    test('round trip, presets and Custom', () {
      for (final p in CaptionPreset.values.where((p) => p != CaptionPreset.custom)) {
        expect(CaptionStyle.fromJson(CaptionStyle(p).toJson()), CaptionStyle(p));
      }
      expect(CaptionStyle.fromJson(custom.toJson()), custom);
      expect(custom.toJson(), {
        'preset': 'custom', 'textColor': 'cyan', 'textOpacity': 75, 'backgroundColor': 'magenta', //
        'backgroundOpacity': 25, 'edge': 'depressed', 'font': 'monospace',
      });
    });

    test('anything unknown loads as not chosen', () {
      expect(CaptionStyle.fromJson(null), isNull);
      expect(CaptionStyle.fromJson('yellow'), isNull);
      expect(CaptionStyle.fromJson({'preset': 'neon'}), isNull);
      expect(CaptionStyle.fromJson({...custom.toJson(), 'textColor': 'orange'}), isNull);
      expect(CaptionStyle.fromJson({...custom.toJson(), 'textOpacity': 60}), isNull);
      expect(CaptionStyle.fromJson({...custom.toJson(), 'backgroundOpacity': 67}), isNull);
      expect(CaptionStyle.fromJson({...custom.toJson(), 'edge': 'glow'}), isNull);
      expect(CaptionStyle.fromJson({'preset': 'custom'}), isNull);
    });

    test('the web player\'s look: Default for a profile following the system', () {
      expect(CaptionStyle.lookJson(null), CaptionLook.standard.toJson());
      expect(CaptionStyle.lookJson(CaptionStyle.system)['backgroundAlpha'], 0xaa);
      expect(CaptionLook.fromJson(CaptionStyle.lookJson(null)), CaptionLook.standard);
      expect(CaptionLook.fromJson(CaptionStyle.lookJson(const CaptionStyle(CaptionPreset.yellowOnBlue)))!.backgroundColor,
          CaptionColor.blue);
    });
  });

  group('the system style on the nearest options (D3)', () {
    test('yellow on black', () {
      final look = CaptionLook.fromSystem({
        'foreground': 0xffffff00, 'foregroundSet': true, 'background': 0xff000000, 'backgroundSet': true, //
        'window': 0x00000000, 'windowSet': true, 'edgeType': 0, 'typeface': null,
      })!;
      expect((look.textColor, look.textOpacity, look.backgroundColor, look.backgroundOpacity),
          (CaptionColor.yellow, 100, CaptionColor.black, 100));
      expect((look.edge, look.font), (CaptionEdge.none, CaptionFont.standard));
    });

    test('nearest color and opacity step', () {
      final look = CaptionLook.fromSystem({'foreground': 0xc0e8e010, 'background': 0x60102090, 'edgeType': -1})!;
      expect((look.textColor, look.textOpacity), (CaptionColor.yellow, 75));
      expect((look.backgroundColor, look.backgroundOpacity), (CaptionColor.blue, 25));
    });

    test('a clear background with a window color: the window is the box', () {
      final look = CaptionLook.fromSystem({'background': 0x00000000, 'window': 0xff0000ff, 'windowSet': true})!;
      expect((look.backgroundColor, look.backgroundOpacity), (CaptionColor.blue, 100));
      final none = CaptionLook.fromSystem({'background': 0x00000000, 'window': 0x00000000})!;
      expect(none.backgroundOpacity, 0, reason: 'both clear: no box');
    });

    test('each edge type', () {
      CaptionEdge edge(int type) => CaptionLook.fromSystem({'edgeType': type})!.edge;
      expect([for (final t in [-1, 0, 1, 2, 3, 4, 9]) edge(t)], [
        CaptionEdge.none, CaptionEdge.none, CaptionEdge.outline, CaptionEdge.dropShadow, CaptionEdge.raised, //
        CaptionEdge.depressed, CaptionEdge.none,
      ]);
    });

    test('typefaces: monospace, serif, else sans-serif; none is Default', () {
      CaptionFont font(String? t) => CaptionLook.fromSystem({'typeface': t})!.font;
      expect(font('monospace'), CaptionFont.monospace);
      expect(font('sans-serif-monospace'), CaptionFont.monospace);
      expect(font('serif-monospace'), CaptionFont.monospace);
      expect(font('serif'), CaptionFont.serif);
      expect(font('sans-serif'), CaptionFont.sansSerif);
      expect(font('sans-serif-condensed'), CaptionFont.sansSerif);
      expect(font('casual'), CaptionFont.sansSerif);
      expect(font(null), CaptionFont.standard);
    });

    test('unset parts are Default\'s; nothing readable is no system style', () {
      final look = CaptionLook.fromSystem({
        'foreground': 0xff000000, 'foregroundSet': false, 'background': 0xff000000, 'backgroundSet': false, //
        'edgeType': -1, 'typeface': null,
      });
      expect(look, CaptionLook.standard, reason: 'unset colors are not black');
      expect(CaptionLook.fromSystem(null), isNull);
      expect(CaptionLook.fromSystem('nope'), isNull);
    });
  });

  group('PlaybackSettings', () {
    const yellow = PlaybackSettings(captionStyle: CaptionStyle(CaptionPreset.yellowOnBlue));

    test('round trip on every way a saved bitrate is read', () {
      expect(PlaybackSettings.fromJson(yellow.toJson()).captionStyle, yellow.captionStyle);
      final json = yellow.toJson()['captionStyle'];
      expect(PlaybackSettings.fromJson({'bitrate': 8000, 'captionStyle': json}).captionStyle, yellow.captionStyle);
      expect(PlaybackSettings.fromJson({'maxBitrateMbps': 8, 'captionStyle': json}).captionStyle, yellow.captionStyle);
      expect(PlaybackSettings.fromJson({'captionStyle': json}).captionStyle, yellow.captionStyle);
    });

    test('old settings load with no style chosen; unknown too', () {
      expect(PlaybackSettings.fromJson({'bitrate': 'original', 'captions': true}).captionStyle, isNull);
      expect(PlaybackSettings.fromJson({'captionStyle': {'preset': 'sparkle'}}).captionStyle, isNull);
      expect(PlaybackSettings.off.toJson().containsKey('captionStyle'), isFalse);
    });

    test('captions chosen: saved, or derived from old settings', () {
      expect(PlaybackSettings.fromJson({'captions': true}).captionsChosen, isTrue);
      expect(PlaybackSettings.fromJson({'captionLanguage': 'spa'}).captionsChosen, isTrue);
      expect(PlaybackSettings.fromJson({'captions': false}).captionsChosen, isFalse);
      expect(PlaybackSettings.fromJson({'captions': true, 'captionsChosen': false}).captionsChosen, isFalse);
      expect(PlaybackSettings.fromJson(const PlaybackSettings(captionsChosen: true).toJson()).captionsChosen, isTrue);
    });

    test('in ==, hashCode, copyWith; changes no playback decision', () {
      expect(yellow, isNot(PlaybackSettings.off));
      expect(yellow.hashCode, const PlaybackSettings(captionStyle: CaptionStyle(CaptionPreset.yellowOnBlue)).hashCode);
      expect(PlaybackSettings.off.copyWith(captionStyle: () => yellow.captionStyle), yellow);
      expect(yellow.copyWith(captionStyle: () => null), PlaybackSettings.off);
      expect(PlaybackSettings.off.copyWith(captionsChosen: true), isNot(PlaybackSettings.off));
      expect(yellow.decidesLike(PlaybackSettings.off), isTrue);
      expect(const PlaybackSettings(captionsChosen: true).decidesLike(PlaybackSettings.off), isTrue);
      expect('$yellow', contains('yellowOnBlue'));
    });

    test('syncs as its own setting: another TV\'s style applies, the rest stays', () {
      const pid = 'p1';
      final mine = {'playback': PlaybackSettings.off.copyWith(onScreenClock: true).toJson()};
      final records = RecordCodec.settings(pid, {'playback': yellow.toJson()});
      final styleId = recordId(SyncSchema.setting, '$pid/playback.captionStyle');
      expect(records[styleId], yellow.toJson()['captionStyle']);
      final out = RecordCodec.applySettings(pid, mine, {styleId: records[styleId]});
      final playback = PlaybackSettings.fromJson(out['playback']);
      expect(playback.captionStyle, yellow.captionStyle, reason: 'the other TV\'s style');
      expect(playback.onScreenClock, isTrue, reason: 'this TV\'s clock stays');
    });
  });

  group('the style in force', () {
    late Directory dir;
    late AppState app;
    const channel = MethodChannel('nightingale_tv/platform');
    Map<String, Object?> system = {};

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('nightingale_tv_caption_style');
      system = {};
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async => system[call.method]);
      app = await signedInApp(dir, fakeLibrary());
    });

    tearDown(() async {
      PlatformInfo.debugReset();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
      await app.close();
      await app.storage.flush();
      await dir.delete(recursive: true);
    });

    test('Android: the system style, switch and language are read over the platform channel', () async {
      PlatformInfo.debugOverride = TargetPlatform.android;
      system = {
        'captionStyle': {
          'foreground': 0xffffff00, 'foregroundSet': true, 'background': 0xff000000, 'backgroundSet': true, //
          'window': 0, 'windowSet': false, 'edgeType': 1, 'edgeColor': 0xff000000, 'edgeColorSet': true, 'typeface': 'serif',
        },
        'captionsEnabled': true,
        'captionLocale': 'es-MX',
      };
      await app.readSystemCaptions();
      expect(app.captionLook.value,
          const CaptionLook(textColor: CaptionColor.yellow, backgroundOpacity: 100, edge: CaptionEdge.outline, font: CaptionFont.serif));
      expect(app.systemCaptionsEnabled, isTrue);
      expect(app.systemCaptionLanguage, 'spa');
      expect(app.captionsOn, isTrue, reason: 'a profile that never chose follows the switch');
      expect(app.captionLanguage, 'spa');
      // Read again on resume: the system changed.
      system = {'captionStyle': null, 'captionsEnabled': false};
      await app.readSystemCaptions();
      expect(app.captionLook.value, CaptionLook.standard);
      expect(app.captionsOn, isFalse);
      expect(app.captionLanguage, isNull);
    });

    test('a choice wins over the system; Use system style goes back to it', () async {
      PlatformInfo.debugOverride = TargetPlatform.android;
      system = {'captionStyle': {'foreground': 0xffffff00, 'background': 0xff000000, 'edgeType': 0}};
      await app.readSystemCaptions();
      expect(app.captionLook.value.textColor, CaptionColor.yellow);
      await app.setPlayback(app.settings.playback.copyWith(captionStyle: () => const CaptionStyle(CaptionPreset.blackOnWhite)));
      expect(app.captionLook.value.textColor, CaptionColor.black);
      system = {'captionStyle': {'foreground': 0xff00ff00, 'background': 0xff000000, 'edgeType': 0}};
      await app.readSystemCaptions();
      expect(app.captionLook.value.textColor, CaptionColor.black, reason: 'stays when the system changes');
      await app.setPlayback(app.settings.playback.copyWith(captionStyle: () => CaptionStyle.system));
      expect(app.captionLook.value.textColor, CaptionColor.green);
    });

    test('Linux: no system style, switch or language; nothing is asked', () async {
      PlatformInfo.debugOverride = TargetPlatform.linux;
      final asked = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
        asked.add(call.method);
        return {'captionStyle': {'foreground': 0xffffff00}, 'captionsEnabled': true, 'captionLocale': 'es'}[call.method];
      });
      await app.readSystemCaptions();
      expect(asked, isEmpty);
      expect(app.systemCaptionLook, isNull);
      expect(app.captionLook.value, CaptionLook.standard);
      expect(app.captionsOn, isFalse);
      expect(app.captionLanguage, isNull);
    });

    test('a style chosen on another TV applies here as it syncs', () async {
      expect(app.captionLook.value, CaptionLook.standard);
      final json = (await app.storage.readJson('settings.json'))! as Map<String, Object?>;
      json['playback'] = {
        ...(json['playback'] as Map<String, Object?>? ?? {}),
        'captionStyle': const CaptionStyle(CaptionPreset.yellowOnBlue).toJson(),
      };
      await app.storage.writeJson('settings.json', json);
      await app.reloadSynced({'settings.json'});
      expect(app.settings.playback.captionStyle, const CaptionStyle(CaptionPreset.yellowOnBlue));
      expect(app.captionLook.value.backgroundColor, CaptionColor.blue);
      expect(app.captionLook.value.textColor, CaptionColor.yellow);
    });

    test('choosing a style applies at once and is saved', () async {
      await app.setPlayback(app.settings.playback.copyWith(captionStyle: () => const CaptionStyle(CaptionPreset.blackOnWhite)));
      expect(app.captionLook.value.textColor, CaptionColor.black);
      await app.storage.flush();
      final saved = (await app.storage.readJson('settings.json'))! as Map<String, Object?>;
      expect((saved['playback'] as Map)['captionStyle'], {'preset': 'blackOnWhite'});
    });
  });

  testWidgets('a choice row wider than its panel gets the pointer arrows, and they scroll it (pointer-focus)', (tester) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: GuideTheme.cableGuide.toThemeData(),
      home: Material(
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 600,
            child: CaptionRadioRow(children: [
              for (var i = 0; i < 8; i++) TvToggle(label: 'Choice $i', radio: true, on: i == 0, onPressed: () {}),
            ]),
          ),
        ),
      ),
    ));
    final scroll = tester.widget<SingleChildScrollView>(find.byType(SingleChildScrollView));
    final forward = find.byKey(const ValueKey('side-scroll-forward')), back = find.byKey(const ValueKey('side-scroll-back'));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(900, 600));
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.byType(CaptionRadioRow)));
    await tester.pump();
    expect(forward, findsOneWidget);
    expect(back, findsNothing);
    await tester.tap(forward, kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(scroll.controller!.offset, greaterThan(400));
    expect(back, findsOneWidget);
    await mouse.moveTo(const Offset(900, 600));
    await tester.pump();
    expect(forward, findsNothing, reason: 'off the row, the arrows hide');
    expect(back, findsNothing);
  });
}

// Caption styles with real playback (caption-style 5.3 and 5.4), against the
// docker Jellyfin of test-data.md (tool/test_servers), its "Sub Test
// Embedded" (two SRT tracks) and "Sub Test PGS" (a PGS track) movies.
//
// Linux, in a private X server, with SNAP_DIR for the canvas snapshots:
//   CS_PLAT=linux CS_URL=http://127.0.0.1:8097 CS_USER=… CS_PW=… SNAP_DIR=… \
//     xvfb-run -a -s '-screen 0 1920x1080x24' flutter test integration_test/caption_style_live_test.dart -d linux
// The Android TV emulator, with its system caption settings set by the host
// beforehand (Yellow on black, Captions on, Spanish) and the server reached
// through the emulator's host alias; it also needs the fake tuner (test_servers.sh
// up tuner) for a Live TV channel's CEA-608 captions:
//   flutter test integration_test/caption_style_live_test.dart -d emulator-5554 --flavor free --dart-define=CS_PLAT=tv \
//     --dart-define=CS_URL=http://10.0.2.2:8097 --dart-define=CS_USER=… --dart-define=CS_PW=…
// The test prints "CS HOST snap <name>" where the host takes a screenshot.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:media_kit/media_kit.dart' hide SubtitleTrack;
import 'package:nightingale_tv/app_scope.dart';
import 'package:nightingale_tv/app_state.dart';
import 'package:nightingale_tv/channels/channel.dart';
import 'package:nightingale_tv/channels/schedule.dart';
import 'package:nightingale_tv/commercials/break_plan.dart';
import 'package:nightingale_tv/commercials/commercial_pool.dart';
import 'package:nightingale_tv/data/app_storage.dart';
import 'package:nightingale_tv/jellyfin/jellyfin_client.dart';
import 'package:nightingale_tv/library/library_index.dart';
import 'package:nightingale_tv/main.dart';
import 'package:nightingale_tv/playback/caption_style.dart';
import 'package:nightingale_tv/playback/exo_tuner_player.dart';
import 'package:nightingale_tv/playback/tuner.dart';
import 'package:nightingale_tv/playback/tuner_player.dart';
import 'package:nightingale_tv/profiles/household.dart';
import 'package:nightingale_tv/server/server_clients.dart';
import 'package:nightingale_tv/ui/captions_picker.dart';
import 'package:nightingale_tv/ui/tv_screen.dart';

final _env = <String, String?>{
  ...Platform.environment,
  for (final (k, v) in const [
    ('CS_PLAT', String.fromEnvironment('CS_PLAT')),
    ('CS_URL', String.fromEnvironment('CS_URL')),
    ('CS_USER', String.fromEnvironment('CS_USER')),
    ('CS_PW', String.fromEnvironment('CS_PW')),
  ])
    if (v != '') k: v,
};

// ignore: avoid_print
void _say(String s) => print('CS $s');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final plat = _env['CS_PLAT'];

  testWidgets('caption styles on ${plat ?? '(CS_PLAT unset)'}', (tester) async {
    if (!const {'linux', 'tv'}.contains(plat)) {
      markTestSkipped('Set CS_PLAT (linux or tv) and CS_URL, CS_USER, CS_PW.');
      return;
    }
    final linux = plat == 'linux';
    if (linux) MediaKit.ensureInitialized();
    final dir = await Directory.systemTemp.createTemp('nightingale_tv_caption_style_live');
    final household = Household(await AppStorage.at(dir), runAnalysis: false);
    late AppState app;

    Future<void> wait(Duration d) async {
      final end = DateTime.now().add(d);
      do {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump();
      } while (DateTime.now().isBefore(end));
    }

    /// The canvas at 1920 wide from Flutter's layers (Linux), or a host
    /// screenshot (the emulator).
    Future<void> snap(String name) async {
      await wait(const Duration(milliseconds: 600));
      if (!linux) {
        _say('HOST snap $plat-$name');
        await wait(const Duration(seconds: 2));
        return;
      }
      final snapDir = _env['SNAP_DIR'];
      if (snapDir == null) return;
      final view = tester.binding.renderViews.first;
      final layer = view.debugLayer! as OffsetLayer;
      final image = await tester.runAsync(() => layer.toImage(Offset.zero & view.size, pixelRatio: 1920 / view.size.width));
      final bytes = await tester.runAsync(() => image!.toByteData(format: ui.ImageByteFormat.png));
      await File('$snapDir/$plat-$name.png').writeAsBytes(bytes!.buffer.asUint8List());
      _say('snap $plat-$name');
    }

    // ---- Sign in, a channel of the two movies, no breaks ------------------------
    await tester.runAsync(() async {
      await household.start();
      app = household.app!;
      final found = await identifyServer(_env['CS_URL']!, deviceId: app.settings.installId, deviceName: app.deviceName);
      final client = found.client as JellyfinClient;
      await app.completeSignIn(await client.authenticateByName(_env['CS_USER']!, _env['CS_PW']!, serverName: found.info.name), client);
    });
    expect(app.phase, AppPhase.ready, reason: app.syncError ?? '');
    _say('movies: ${[for (final m in app.library.movies) m.title]}');
    MediaEntry movie(String title) => app.library.movies.firstWhere((m) => m.title.startsWith(title));
    final srt = movie('Sub Test Embedded');
    final pgs = movie('Sub Test PGS');
    final libraries = (await tester.runAsync(app.client!.libraries))!;
    final movies = libraries.firstWhere((l) => l.name.toLowerCase().contains('movie'));
    await tester.runAsync(() async {
      await app.setGlobalPlan(BreakPlan.off);
      await app.setPlayback(app.settings.playback.copyWith(reportPlayback: false));
    });
    final ch = (await tester.runAsync(() => app.createCustomChannel(
        'Caption styles',
        ChannelSource(roots: [PoolRoot(itemId: movies.id, libraryId: movies.id, label: movies.name)], includeMovies: true),
        order: PlaybackOrder.cyclic)))!;
    ch.playlist = [srt.id, pgs.id];
    await tester.runAsync(() => app.updateChannel(ch));
    _say('signed in; system style ${app.systemCaptionLook}, captions ${app.captionsOn}, language ${app.captionLanguage}');

    await tester.pumpWidget(NightingaleTvApp(household: household));
    await wait(const Duration(seconds: 2));
    final tuner = AppScope.tunerOf(tester.element(find.byType(TvScreen)));

    ScheduledProgram airing(MediaEntry item) {
      final s = app.scheduleFor(ch)!;
      var seg = s.playbackAt(DateTime.now());
      for (var i = 0; i < 200; i++) {
        if (seg.item?.id == item.id) return seg;
        seg = s.playbackAt(seg.end);
      }
      throw StateError('${item.title} not on the channel');
    }

    Future<void> tuneTo(MediaEntry item, Duration into) async {
      final seg = airing(item);
      ch.anchor = ch.anchor.add(DateTime.now().subtract(into).difference(seg.start));
      ch.slotCarry = null;
      await tester.runAsync(() => app.updateChannel(ch));
      await tester.runAsync(() => tuner.tune(ch));
      for (var i = 0; i < 400 && tuner.status != TunerStatus.playing; i++) {
        await wait(const Duration(milliseconds: 100));
      }
      expect(tuner.status, TunerStatus.playing, reason: tuner.error ?? '');
      expect(tuner.segment?.item?.id, item.id);
      _say('on air: ${item.title}');
    }

    String cue() {
      final media = tuner.media;
      if (media is ExoTunerPlayer) return media.cues.value.text.join(' / ');
      if (media is MediaKitTunerPlayer) return media.player.state.subtitle.where((l) => l.isNotEmpty).join(' / ');
      return '';
    }

    /// Plays until a text cue shows, then holds that picture.
    Future<void> holdOnCue() async {
      await tester.runAsync(tuner.media.resume);
      final end = DateTime.now().add(const Duration(seconds: 90));
      while (cue().isEmpty) {
        if (DateTime.now().isAfter(end)) fail('no text cue in 90 s (track ${tuner.shownSubtitle})');
        await wait(const Duration(milliseconds: 120));
      }
      await tester.runAsync(tuner.media.pause);
      await wait(const Duration(milliseconds: 500));
      _say('holding on cue "${cue()}"');
    }

    /// The caption on the picture as drawn: its look and its fill text.
    CaptionText drawn() => tester.widget<CaptionText>(find.byWidgetPredicate((w) => w is CaptionText && w.lines.join().isNotEmpty).first);

    Future<void> style(CaptionStyle? s, String name) async {
      await tester.runAsync(() => app.setPlayback(app.settings.playback.copyWith(captionStyle: () => s)));
      await wait(const Duration(milliseconds: 600));
      final expected = CaptionStyle.resolveChosen(s, app.systemCaptionLook);
      expect(drawn().look, expected, reason: name);
      _say('$name: drawn ${drawn().look} "${drawn().lines.join(' / ')}"');
      await snap(name);
    }

    // ---- A never-chosen profile: the system's switch, language and style -------
    await tuneTo(srt, const Duration(seconds: 30));
    if (!linux) {
      // The host set the system to Captions on, Spanish, Yellow on black.
      expect(app.captionsOn, isTrue, reason: 'follows the system Captions switch');
      expect(tuner.shownSubtitle?.language, 'spa', reason: 'the system caption language');
      await holdOnCue();
      expect(cue(), contains('SPANISH'));
      expect(drawn().look.textColor, CaptionColor.yellow, reason: 'the system style');
      expect(drawn().look.backgroundColor, CaptionColor.black);
      await snap('system-yellow-on-black');
      // Choosing Black on white in the app overrides the system.
      await style(const CaptionStyle(CaptionPreset.blackOnWhite), 'chosen-black-on-white');
      // Use system style returns to it.
      await style(CaptionStyle.system, 'use-system-style');
      expect(drawn().look.textColor, CaptionColor.yellow);
    } else {
      expect(app.captionsOn, isFalse, reason: 'Linux: off until turned on');
      final english = (await tester.runAsync(tuner.loadSubtitleTracks))!.firstWhere((t) => t.language == 'eng');
      await tester.runAsync(() => tuner.pickSubtitle(english));
      await holdOnCue();
      expect(cue(), contains('ENGLISH'));
    }

    // ---- Each preset, and Custom with an outline and no box --------------------
    if (linux) {
      for (final p in [CaptionPreset.standard, CaptionPreset.whiteOnBlack, CaptionPreset.blackOnWhite, CaptionPreset.yellowOnBlack,
        CaptionPreset.yellowOnBlue]) {
        await style(CaptionStyle(p), 'preset-${p.name}');
      }
      await style(const CaptionStyle.custom(CaptionLook(backgroundOpacity: 0, edge: CaptionEdge.outline)), 'custom-outline-no-box');
      final layers = find.descendant(of: find.byWidgetPredicate((w) => w is CaptionText && w.lines.join().isNotEmpty), matching: find.byType(Text));
      expect(layers, findsNWidgets(2), reason: 'a stroked copy under the fill');
      expect(tester.widgetList<Text>(layers).every((t) => t.style!.background == null), isTrue, reason: 'no box');
    }

    // ---- A PGS movie: the note where the Style row would be --------------------
    await tuneTo(pgs, const Duration(seconds: 30));
    final image = (await tester.runAsync(tuner.loadSubtitleTracks))!.firstWhere((t) => t.isImage);
    await tester.runAsync(() => tuner.pickSubtitle(image));
    await wait(const Duration(seconds: 4));
    expect(tuner.shownSubtitle, image);
    showCaptionsPicker(tester.element(find.byType(Overlay).first), tuner);
    await wait(const Duration(seconds: 1));
    expect(find.text(captionStyleFixedNote), findsOneWidget);
    expect(find.byKey(const ValueKey('caption-preset-standard')), findsNothing);
    _say('pgs: the note shows in the picker');
    await snap('pgs-note');
    Navigator.of(tester.element(find.byType(Dialog))).pop();
    await wait(const Duration(seconds: 1));

    // ---- TV: a Live TV channel's broadcast (CEA-608) captions follow the style ----
    if (!linux) {
      final source = await tester.runAsync(() => app.addM3uSource(name: 'Fake tuner', playlistUrl: 'http://10.0.2.2:5104/channels.m3u'));
      if (source == null) fail('adding the fake tuner failed: ${tester.takeException()}');
      for (var i = 0; i < 600 && app.live.isRefreshing(source); i++) {
        await wait(const Duration(milliseconds: 100));
      }
      final cc = app.channels.firstWhere((c) => c.isLive && c.live!.sourceNumber == '7.1');
      await tester.runAsync(() => tuner.tune(cc));
      for (var i = 0; i < 250 && tuner.status != TunerStatus.playing; i++) {
        await wait(const Duration(milliseconds: 100));
      }
      expect(tuner.status, TunerStatus.playing, reason: tuner.liveMessage ?? tuner.error ?? '');
      // Live has no track list: captions on shows the stream's own captions.
      expect(app.captionsOn, isTrue);
      final end = DateTime.now().add(const Duration(seconds: 30));
      while (cue().isEmpty) {
        if (DateTime.now().isAfter(end)) fail('no broadcast caption in 30 s (track ${tuner.shownSubtitle})');
        await wait(const Duration(milliseconds: 120));
      }
      await wait(const Duration(milliseconds: 300));
      expect(cue(), contains('Fake captions'));
      expect(drawn().look, app.systemCaptionLook, reason: 'broadcast captions in the system style');
      _say('live-tv: drawn ${drawn().look} "${drawn().lines.join(' / ')}"');
      await snap('live-tv-608');
    }

    // The app owns the tuner: unmounting it stops and disposes the tuner.
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(seconds: 2));
      await household.closeAll();
    });
    _say('done');
  });
}

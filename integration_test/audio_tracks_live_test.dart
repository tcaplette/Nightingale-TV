// Audio tracks on the Android TV emulator with ExoPlayer (audio-tracks 7.4),
// against the Docker Jellyfin and its audio test movies (make_media.sh,
// test-data.md). Run the host side beside it: it presses the real keys
// (D-pad, the Audio track key) and takes the screenshots the test asks for:
//
//   flutter test integration_test/audio_tracks_live_test.dart -d emulator-5554 \
//     --dart-define=AUDIO_URL=http://10.0.2.2:8097 --dart-define=AUDIO_USER=… --dart-define=AUDIO_PW=… \
//     --dart-define=AUDIO_CASE=main --dart-define=NIGHTINGALE_TV_DEBUG_PLAYBACK=1 | tee run.log
//   integration_test/audio_tracks_host.py run.log shots emulator-5554
//
// AUDIO_CASE=main: "Commentary First" opens on its main track, Spanish on
// "Audio Test" within 2 s, a forced conversion with Spanish, the D-pad path
// to the Audio button and the Audio track key. AUDIO_CASE=description, after
// `adb -s emulator-5554 shell settings put secure
// enabled_accessibility_audio_description_by_default 1` (Android 13+): "Audio Test"
// opens on its description track.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:nightingale_tv/app_scope.dart';
import 'package:nightingale_tv/app_state.dart';
import 'package:nightingale_tv/channels/channel.dart';
import 'package:nightingale_tv/commercials/break_plan.dart';
import 'package:nightingale_tv/data/app_storage.dart';
import 'package:nightingale_tv/jellyfin/jellyfin_client.dart';
import 'package:nightingale_tv/library/library_index.dart';
import 'package:nightingale_tv/library/pool_root.dart';
import 'package:nightingale_tv/main.dart';
import 'package:nightingale_tv/playback/audio_tracks.dart';
import 'package:nightingale_tv/playback/exo_tuner_player.dart';
import 'package:nightingale_tv/playback/tuner.dart';
import 'package:nightingale_tv/profiles/household.dart';
import 'package:nightingale_tv/server/server_clients.dart';
import 'package:nightingale_tv/ui/tv_screen.dart';
import 'package:nightingale_tv/ui/widgets/transport_bar.dart';

const _url = String.fromEnvironment('AUDIO_URL');
const _user = String.fromEnvironment('AUDIO_USER');
const _pw = String.fromEnvironment('AUDIO_PW');
const _case = String.fromEnvironment('AUDIO_CASE');

// ignore: avoid_print
void _say(String s) => print('AUDIO $s');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('audio tracks with ExoPlayer: ${_case.isEmpty ? '(AUDIO_CASE unset)' : _case}', (tester) async {
    if (!Platform.isAndroid || _url.isEmpty || !const {'main', 'description'}.contains(_case)) {
      markTestSkipped('On an Android emulator, with AUDIO_URL, AUDIO_USER, AUDIO_PW and AUDIO_CASE set.');
      return;
    }
    final dir = await Directory.systemTemp.createTemp('nightingale_tv_audio_live');
    final household = Household(await AppStorage.at(dir), runAnalysis: false);
    late AppState app;

    Future<void> wait(Duration d) async {
      final end = DateTime.now().add(d);
      do {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump();
      } while (DateTime.now().isBefore(end));
    }

    Future<void> host(String command) async {
      _say('HOST $command');
      await wait(const Duration(milliseconds: 1300));
    }

    // ---- Sign in, and a channel for the clips, without breaks ----------------------
    await tester.runAsync(() async {
      await household.start();
      app = household.app!;
      final found = await identifyServer(_url, deviceId: app.settings.installId, deviceName: app.deviceName);
      final client = found.client as JellyfinClient;
      await app.completeSignIn(await client.authenticateByName(_user, _pw, serverName: found.info.name), client);
      await app.setGlobalPlan(BreakPlan.off);
      await app.setPlayback(app.settings.playback.copyWith(reportPlayback: false));
    });
    expect(app.phase, AppPhase.ready, reason: app.syncError ?? '');
    _say('signed in; audio description from the system: ${app.systemAudioDescription}');
    MediaEntry movie(String title) => app.library.movies.firstWhere((m) => m.title.startsWith(title));
    final audioTest = movie('Audio Test'), commentaryFirst = movie('Commentary First');
    final movies = (await tester.runAsync(app.client!.libraries))!.firstWhere((l) => l.name == 'Movies');
    final ch = (await tester.runAsync(() => app.createCustomChannel('Audio',
        ChannelSource(roots: [PoolRoot(itemId: movies.id, libraryId: movies.id, label: 'Movies')], includeMovies: true),
        order: PlaybackOrder.cyclic)))!;

    await tester.pumpWidget(NightingaleTvApp(household: household));
    await wait(const Duration(seconds: 2));
    final tuner = AppScope.tunerOf(tester.element(find.byType(TvScreen)));
    expect(tuner.media, isA<ExoTunerPlayer>());

    AudioTrack? playing() => tuner.audioTracks.where((t) => t.selected).firstOrNull;
    String tracks() => [for (final t in tuner.audioTracks) '${t.selected ? '*' : ''}${audioLabel(t)}'].join(' | ');

    /// Plays [item] alone on the channel, 20 s in.
    Future<void> play(MediaEntry item) async {
      ch.playlist = [item.id];
      ch.slotCarry = null;
      await tester.runAsync(() => app.updateChannel(ch));
      final seg = app.scheduleFor(ch)!.playbackAt(DateTime.now());
      ch.anchor = ch.anchor.add(DateTime.now().subtract(const Duration(seconds: 20)).difference(seg.start));
      await tester.runAsync(() => app.updateChannel(ch));
      await tester.runAsync(() => tuner.tune(ch));
      for (var i = 0; i < 400 && (tuner.status != TunerStatus.playing || playing() == null); i++) {
        await wait(const Duration(milliseconds: 100));
      }
      expect(tuner.status, TunerStatus.playing, reason: tuner.error ?? '');
      expect(tuner.segment?.item?.id, item.id);
      _say('on air: ${item.title}, converting=${tuner.converting}; tracks: ${tracks()}');
    }

    Future<AudioTrack?> becomes(bool Function(AudioTrack t) test, {Duration within = const Duration(seconds: 5)}) async {
      final end = DateTime.now().add(within);
      while (DateTime.now().isBefore(end)) {
        final now = playing();
        if (now != null && test(now)) return now;
        await wait(const Duration(milliseconds: 50));
      }
      return playing();
    }

    if (_case == 'description') {
      expect(app.systemAudioDescription, isTrue, reason: 'enabled_accessibility_audio_description_by_default is 1');
      await play(audioTest);
      final heard = await becomes((t) => t.isDescription);
      _say('description case: playing ${heard == null ? 'nothing' : audioLabel(heard)}');
      expect(heard?.isDescription, isTrue);
      await host('snap description');
    } else {
      expect(app.systemAudioDescription, isFalse, reason: 'run with enabled_accessibility_audio_description_by_default unset');

      // Commentary First: the main track, though the commentary is first and default.
      await play(commentaryFirst);
      final main = await becomes((t) => t.title == 'Main');
      expect(main?.title, 'Main', reason: tracks());
      expect(main?.isCommentary, isFalse);

      // Audio Test: the main track, then Spanish, picked, within 2 s.
      await play(audioTest);
      expect((await becomes((t) => t.title == 'Main'))?.title, 'Main', reason: tracks());
      final spanish = tuner.audioTracks.firstWhere((t) => t.language == 'spa');
      final clock = Stopwatch()..start();
      await tester.runAsync(() => tuner.pickAudio(spanish));
      final heard = await becomes((t) => t.language == 'spa', within: const Duration(seconds: 2));
      clock.stop();
      _say('picked Spanish: playing ${heard == null ? 'nothing' : audioLabel(heard)} after ${clock.elapsedMilliseconds} ms');
      expect(heard?.language, 'spa');

      // The Audio track key, pressed for real: the next track, with a toast.
      final before = playing()!.position;
      await host('key MEDIA_AUDIO_TRACK');
      final next = await becomes((t) => t.position != before);
      _say('Audio track key: from position $before to ${next == null ? 'nothing' : '${next.position} ${audioLabel(next)}'}');
      expect(next?.position, isNot(before));
      await host('snap audio-key');

      // The D-pad path to the Audio button: Right shows the options, then Right
      // until Audio is highlighted, then OK opens the picker.
      final keysDown = <LogicalKeyboardKey>{};
      bool listen(KeyEvent e) {
        if (e is KeyDownEvent) keysDown.add(e.logicalKey);
        return false;
      }

      HardwareKeyboard.instance.addHandler(listen);
      Future<void> press(String adb, LogicalKeyboardKey k) async {
        for (var attempt = 0; attempt < 4; attempt++) {
          keysDown.clear();
          await host('key $adb');
          for (var i = 0; i < 40 && !keysDown.contains(k); i++) {
            await wait(const Duration(milliseconds: 100));
          }
          if (keysDown.contains(k)) return wait(const Duration(milliseconds: 300));
          _say('key $adb did not arrive; sending it again');
        }
        fail('key $adb never arrived');
      }

      // The bar's path (player_options_test): Left, Down, then Right until Audio.
      PlayerOption? lit() {
        final w = find.byType(PlayerOptions);
        return w.evaluate().isEmpty ? null : tester.widget<PlayerOptions>(w.first).focused;
      }

      await press('DPAD_LEFT', LogicalKeyboardKey.arrowLeft);
      await press('DPAD_DOWN', LogicalKeyboardKey.arrowDown);
      for (var i = 0; i < 5 && lit() != PlayerOption.audio; i++) {
        await press('DPAD_RIGHT', LogicalKeyboardKey.arrowRight);
      }
      _say('D-pad: highlighted ${lit()}');
      expect(lit(), PlayerOption.audio);
      await host('snap audio-button');
      await press('DPAD_CENTER', LogicalKeyboardKey.select);
      await wait(const Duration(seconds: 1));
      expect(find.byKey(const ValueKey('audio-track-0')), findsOneWidget, reason: 'the picker is open');
      await host('snap audio-picker');
      // Back to the main track from the picker, with the D-pad.
      final playingNow = playing()!.position;
      // Focus starts on the track playing; Up to the first row (it stops there).
      for (var i = 0; i < tuner.audioTracks.length; i++) {
        await press('DPAD_UP', LogicalKeyboardKey.arrowUp);
      }
      await press('DPAD_CENTER', LogicalKeyboardKey.select);
      final back = await becomes((t) => t.position == 0);
      _say('picker: from position $playingNow to ${back?.position}');
      expect(back?.position, 0);
      HardwareKeyboard.instance.removeHandler(listen);

      // A forced conversion reopens with the pick: Spanish. The clip
      // (1.3 Mbps) is under every Quality cap, so it's the fallback's
      // conversion, forceTranscode as a failed direct play asks.
      await tester.runAsync(() => tuner.pickAudio(spanish));
      expect((await becomes((t) => t.language == 'spa'))?.language, 'spa');
      await tester.runAsync(tuner.debugFallBack);
      for (var i = 0; i < 300 && !(tuner.converting && tuner.status == TunerStatus.playing); i++) {
        await wait(const Duration(milliseconds: 100));
      }
      expect(tuner.converting, isTrue, reason: tuner.error ?? '');
      final converted = playing();
      _say('converting with ${converted == null ? 'no audio choice' : audioLabel(converted)}; tracks: ${tracks()}');
      expect(converted?.language, 'spa');
    }

    // The diagnostics log's audio lines.
    final logs = [
      for (final f in dir.listSync(recursive: true))
        if (f is File && f.path.endsWith('playback-debug.log')) f,
    ];
    for (final f in logs) {
      for (final line in f.readAsLinesSync().where((l) => l.contains('EVENT') && l.contains('audio'))) {
        _say('diagnostics: $line');
      }
    }
    await tester.runAsync(() async {
      await app.signOut();
      household.leave();
    });
    await dir.delete(recursive: true);
  }, timeout: const Timeout(Duration(minutes: 10)));
}

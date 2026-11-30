// HDR files on devices that can't turn HDR into SDR (hdr-sdr-fallback 5.1–5.4),
// on an Android TV emulator with one Docker test server up (tool/test_servers),
// its library holding Movies/HDR Test AVC (2026) and HDR Test (2026)
// (make_media.sh). The checks use the H.264 one, 8-bit and tagged HDR10: every
// decoder plays it, so only the video range can refuse it, on emulators too
// (their HEVC decoders take Main only, or nothing). The HEVC Main 10 clip's
// decision is logged for real devices:
//
//   flutter test integration_test/hdr_sdr_live_test.dart -d emulator-5554 \
//     --dart-define=HDR_SERVER=jellyfin --dart-define=HDR_URL=http://10.0.2.2:8097 \
//     --dart-define=HDR_USER=… --dart-define=HDR_PW=… --dart-define=HDR_CASE=old-sdr
//
// HDR_SERVER is jellyfin, emby or plex (the unclaimed Docker Plex needs no user).
// HDR_TONEMAPS=false when the server converts without tone mapping (Emby
// without Emby Premiere): the decoder's output is then not checked for SDR.
// HDR_CASE:
//   old-sdr          Android 12 or earlier, SDR display (5.1, 5.3): the profile allows SDR
//                    only, the HDR clip is converted for its range, and the decoder's
//                    output is SDR
//   old-hdr-display  the same with `adb shell setprop debug.nightingale_tv.hdr_display 1`
//                    (5.1): the profile names the display's HDR formats, and the clip
//                    isn't refused for its range
//   new              Android 13+ (5.2, 5.4): no range condition, the clip isn't refused
//                    for its range, and an SDR episode direct-plays
//   new-forced       Android 13+ with `adb shell setprop debug.nightingale_tv.force_hdr_ignored 1`
//                    (5.2): playing marks the device, the playing item is decided again,
//                    and the next profile has the condition
import 'dart:io';

import 'package:flutter/widgets.dart' show SizedBox;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:nightingale_tv/app_scope.dart';
import 'package:nightingale_tv/app_state.dart';
import 'package:nightingale_tv/channels/channel.dart';
import 'package:nightingale_tv/commercials/break_plan.dart';
import 'package:nightingale_tv/commercials/commercial_pool.dart';
import 'package:nightingale_tv/data/app_storage.dart';
import 'package:nightingale_tv/jellyfin/jellyfin_client.dart';
import 'package:nightingale_tv/main.dart';
import 'package:nightingale_tv/playback/exo_tuner_player.dart';
import 'package:nightingale_tv/playback/hdr_mark.dart';
import 'package:nightingale_tv/playback/tuner.dart';
import 'package:nightingale_tv/profiles/household.dart';
import 'package:nightingale_tv/reporting/video_report.dart';
import 'package:nightingale_tv/server/media_server.dart';
import 'package:nightingale_tv/server/server_clients.dart';
import 'package:nightingale_tv/ui/tv_screen.dart';

const _server = String.fromEnvironment('HDR_SERVER');
const _url = String.fromEnvironment('HDR_URL');
const _user = String.fromEnvironment('HDR_USER');
const _pw = String.fromEnvironment('HDR_PW');
const _case = String.fromEnvironment('HDR_CASE');
const _toneMaps = bool.fromEnvironment('HDR_TONEMAPS', defaultValue: true);

// ignore: avoid_print
void _say(String s) => print('${DateTime.now().toIso8601String()} HDRTEST $s');

/// The video range condition of [profile]'s H.264 codec profile, as Jellyfin
/// reads it (every codec carries the same one).
String? _ranges(Map<String, Object?>? profile) {
  for (final cp in (profile?['CodecProfiles'] as List? ?? const []).cast<Map<String, Object?>>()) {
    if (cp['Codec'] != 'h264' || cp['ApplyConditions'] != null) continue;
    for (final c in (cp['Conditions'] as List).cast<Map<String, Object?>>()) {
      if (c['Property'] == 'VideoRangeType') return '${c['Value']}';
    }
  }
  return null;
}

/// Why the server converts, from a transcode template (Jellyfin and Emby name it).
String _reasons(PlaybackDecision d) =>
    d.transcodeTemplate == null ? 'direct play' : (d.transcodeTemplate!.queryParameters['TranscodeReasons'] ?? 'transcode');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('HDR on the ${_server.isEmpty ? '(HDR_SERVER unset)' : _server} test server: $_case', (tester) async {
    if (!Platform.isAndroid || !const {'jellyfin', 'emby', 'plex'}.contains(_server) || _case.isEmpty) {
      markTestSkipped('On an Android emulator, with HDR_SERVER, HDR_URL and HDR_CASE set.');
      return;
    }
    final dir = await Directory.systemTemp.createTemp('nightingale_tv_hdr_live');
    final storage = await AppStorage.at(dir);
    final household = Household(storage, runAnalysis: false);
    HdrMark.instance.reset();
    await tester.runAsync(() => HdrMark.instance.load(storage));
    late AppState app;

    Future<void> wait(Duration d) async {
      final end = DateTime.now().add(d);
      do {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump();
      } while (DateTime.now().isBefore(end));
    }

    // ---- Sign in ---------------------------------------------------------------
    await tester.runAsync(() async {
      await household.start();
      app = household.app!;
      final found = await identifyServer(_url, deviceId: app.settings.installId, deviceName: app.deviceName);
      if (_server == 'plex') {
        found.client.close();
        final session = ServerSession(
          kind: ServerKind.plex,
          serverUrl: _url,
          serverName: found.info.name,
          serverId: found.info.id,
          userId: 'local',
          userName: 'local',
          accessToken: '',
          deviceId: app.settings.installId,
        );
        await app.completeSignIn(session, app.clientForSession(session));
      } else {
        final client = found.client as JellyfinClient;
        await app.completeSignIn(await client.authenticateByName(_user, _pw, serverName: found.info.name), client);
      }
    });
    expect(app.phase, AppPhase.ready, reason: app.syncError ?? '');
    final hdr = app.library.movies.firstWhere((m) => m.title.startsWith('HDR Test AVC'));
    final hdrHevc = app.library.movies.firstWhere((m) => m.title.startsWith('HDR Test') && !m.title.contains('AVC'));
    // H.264/AAC in MP4, SDR (make_media.sh).
    final sdrEpisode = app.library.movies.firstWhere((m) => m.title.startsWith('The Long Hallway'));

    final profile = (await tester.runAsync(() => app.deviceProfile(null)))!;
    _say('profile ranges: ${_ranges(profile) ?? 'none'}');
    final decision = (await tester.runAsync(() => app.client!.playbackDecision(hdr.sourceId, profile: profile)))!;
    _say('HDR clip on $_server: ${_reasons(decision)}');
    final hevc = (await tester.runAsync(() => app.client!.playbackDecision(hdrHevc.sourceId, profile: profile)))!;
    _say('HEVC Main 10 HDR clip on $_server: ${_reasons(hevc)}');

    switch (_case) {
      case 'old-sdr':
        expect(_ranges(profile), 'SDR|DOVIWithSDR');
        expect(decision.transcodeTemplate, isNotNull, reason: 'converted, not direct-played');
        if (_server == 'jellyfin') expect(_reasons(decision), contains('VideoRangeTypeNotSupported'));
        if (_server == 'emby') expect(_reasons(decision), contains('VideoRangeNotSupported'));
        // 5.3: SDR still direct-plays under the condition.
        final sdr = (await tester.runAsync(() => app.client!.playbackDecision(sdrEpisode.sourceId, profile: profile)))!;
        _say('SDR movie ${sdrEpisode.title}: ${_reasons(sdr)}');
        expect(sdr.transcodeTemplate, isNull, reason: 'SDR H.264 direct-plays as before');
      case 'old-hdr-display':
        expect(_ranges(profile), contains('HDR10'));
        expect(_reasons(decision), isNot(contains('VideoRange')), reason: 'not refused for its range');
      case 'new' || 'new-forced':
        expect(_ranges(profile), isNull, reason: 'Android 13+ converts HDR itself');
        expect(_reasons(decision), isNot(contains('VideoRange')));
        final sdr = (await tester.runAsync(() => app.client!.playbackDecision(sdrEpisode.sourceId, profile: profile)))!;
        _say('SDR movie ${sdrEpisode.title}: ${_reasons(sdr)}');
        if (_case == 'new') expect(sdr.transcodeTemplate, isNull, reason: 'SDR H.264 direct-plays as before');
    }

    // ---- Play the HDR clip on a channel of its own -------------------------------
    final movies = (await tester.runAsync(app.client!.libraries))!.firstWhere((l) => l.name == 'Movies');
    await tester.runAsync(() => app.setGlobalPlan(BreakPlan.off));
    final ch = (await tester.runAsync(() => app.createCustomChannel('HDR',
        ChannelSource(roots: [PoolRoot(itemId: movies.id, libraryId: movies.id, label: 'Movies')], includeMovies: true),
        order: PlaybackOrder.cyclic)))!;
    ch.playlist = [hdr.id];
    await tester.runAsync(() => app.updateChannel(ch));
    await tester.runAsync(() => app.setLastChannel(ch));
    await tester.pumpWidget(NightingaleTvApp(household: household));
    await wait(const Duration(seconds: 2));
    final tuner = AppScope.tunerOf(tester.element(find.byType(TvScreen)));
    Future<void> playing() async {
      for (var i = 0; i < 300 && tuner.status != TunerStatus.playing; i++) {
        await wait(const Duration(milliseconds: 100));
      }
      expect(tuner.status, TunerStatus.playing, reason: tuner.error ?? '');
    }

    await playing();
    await wait(const Duration(seconds: 3));
    final exo = tuner.media as ExoTunerPlayer;
    final stream = (await tester.runAsync(() => VideoReportPlatform().stream(exo.id!)))!;
    final output = (stream['decoder_output'] as Map?) ?? const {};
    _say('decoder output: color-transfer ${output['color-transfer']} | hdr ${stream['hdr']} | decoder ${stream['decoder']}');

    if (_case == 'old-sdr' && _toneMaps) {
      // MediaFormat.COLOR_TRANSFER_ST2084 (6) or _HLG (7) would be HDR reaching the display.
      expect(output['color-transfer'], isNot(anyOf(6, 7, '6', '7')), reason: 'the picture reaching the display is SDR');
    }

    if (_case == 'new-forced') {
      for (var i = 0; i < 100 && !HdrMark.instance.marked; i++) {
        await wait(const Duration(milliseconds: 100));
      }
      expect(HdrMark.instance.marked, isTrue, reason: 'the ignored request marked the device');
      // The tuner re-decides where the viewer is and plays on.
      await wait(const Duration(seconds: 1));
      await playing();
      expect(app.savedDecision(hdr.sourceId, null), isNotNull, reason: 'decided again under the new profile');
      final after = (await tester.runAsync(() => app.deviceProfile(null)))!;
      expect(_ranges(after), startsWith('SDR|DOVIWithSDR'), reason: 'the next profile has the condition');
      final saved = await tester.runAsync(() => storage.readJson(HdrMark.file));
      expect(saved, {'hdrToSdrIgnored': true}, reason: 'saved for the device');
      // 5.4: an SDR episode still direct-plays under the marked profile.
      final sdr = (await tester.runAsync(() => app.client!.playbackDecision(sdrEpisode.sourceId, profile: after)))!;
      _say('SDR episode after the mark: ${_reasons(sdr)}');
      expect(sdr.transcodeTemplate, isNull, reason: 'SDR direct-plays with the condition too');
      // The profile is unchanged apart from the condition.
      final without = {
        ...after,
        'CodecProfiles': [
          for (final cp in (after['CodecProfiles'] as List).cast<Map<String, Object?>>())
            if ((cp['Conditions'] as List).any((c) => (c as Map)['Property'] != 'VideoRangeType'))
              {
                ...cp,
                'Conditions': [
                  for (final c in (cp['Conditions'] as List).cast<Map<String, Object?>>())
                    if (c['Property'] != 'VideoRangeType') c
                ]
              }
        ]
      };
      expect(without, profile, reason: 'nothing else in the profile changed');
    }

    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() async {
      await tuner.stop();
      await household.app?.close();
      await dir.delete(recursive: true);
    });
    HdrMark.instance.reset();
  });
}

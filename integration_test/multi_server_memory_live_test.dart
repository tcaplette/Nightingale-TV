// Several servers on a low-memory TV (multi-server-memory 8.2): the test
// server (Jellyfin) as main, then Docker Emby, Docker Plex and the media and
// archive SMB shares added one after another, each through the sign-in steps
// the Add a server screens use (Plex, unclaimed in Docker, by its address:
// its sign-in through plex.tv needs a person to link a code). The real app
// shows the guide throughout, and the D-pad is pressed on it from the host.
//
// The host script (run beside `flutter drive`) presses the D-pad every 1.5 s
// (`input keyevent`) and reads `pidof` and `dumpsys meminfo` after each
// `ADDED` line. Each press is answered when the frame after it is drawn: this
// test prints a `KEY` line then (the device's clock), and the host pairs it
// with the device time it sent the press at. Here, the time from handling a
// press to drawing its frame must stay under a second.
//
//   flutter build apk --profile --flavor free --target-platform android-x64 \
//     -t integration_test/multi_server_memory_live_test.dart --dart-define=JF_URL=… --dart-define=JF_USER=… \
//     --dart-define=JF_PW=… --dart-define=EMBY_USER=… --dart-define=EMBY_PW=… --dart-define=SMB_PW=…
//   flutter drive --profile --driver=test_driver/integration_test.dart \
//     --target=integration_test/multi_server_memory_live_test.dart \
//     --use-application-binary=build/app/outputs/flutter-apk/app-free-profile.apk -d emulator-5556
//
// Docker servers: tool/test_servers/test_servers.sh up emby+plex, then up
// samba. Credentials come only from --dart-define.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:media_kit/media_kit.dart' hide AudioTrack;
import 'package:nightingale_tv/app_state.dart';
import 'package:nightingale_tv/data/app_storage.dart';
import 'package:nightingale_tv/main.dart';
import 'package:nightingale_tv/platform/platform_info.dart';
import 'package:nightingale_tv/profiles/household.dart';
import 'package:nightingale_tv/server/media_server.dart';
import 'package:nightingale_tv/server/server_clients.dart';
import 'package:nightingale_tv/server/server_set.dart';
import 'package:nightingale_tv/server/sign_in_flow.dart';
import 'package:nightingale_tv/server/smb/smb_library.dart';
import 'package:path_provider/path_provider.dart';

const _jfUrl = String.fromEnvironment('JF_URL');
const _jfUser = String.fromEnvironment('JF_USER');
const _jfPw = String.fromEnvironment('JF_PW');
const _embyUrl = String.fromEnvironment('EMBY_URL', defaultValue: 'http://10.0.2.2:8096');
const _embyUser = String.fromEnvironment('EMBY_USER');
const _embyPw = String.fromEnvironment('EMBY_PW');
const _plexUrl = String.fromEnvironment('PLEX_URL', defaultValue: 'http://10.0.2.2:32400');
const _smbHost = String.fromEnvironment('SMB_HOST', defaultValue: '10.0.2.2:1445');
const _smbPw = String.fromEnvironment('SMB_PW');

// ignore: avoid_print
void _say(String s) => print('MSM ${DateTime.now().millisecondsSinceEpoch} $s');

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a 1 GB TV adds four servers to a profile, one after another', (tester) async {
    if (_jfUrl.isEmpty || _embyUser.isEmpty || _smbPw.isEmpty) {
      markTestSkipped('Set JF_URL, JF_USER, JF_PW, EMBY_USER, EMBY_PW and SMB_PW.');
      return;
    }
    // Real frames and real key presses while the test waits.
    binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
    // As main() does: mpv everywhere but Android, and a TV's focus always shows.
    if (!Platform.isAndroid) MediaKit.ensureInitialized();
    await tester.runAsync(PlatformInfo.init);
    if (PlatformInfo.isTelevision) FocusManager.instance.highlightStrategy = FocusHighlightStrategy.alwaysTraditional;
    // A profile of its own, empty at the start.
    final storage = (await tester.runAsync(() async {
      final folder = Directory('${(await getApplicationSupportDirectory()).path}/msm');
      if (await folder.exists()) await folder.delete(recursive: true);
      return AppStorage.at(folder);
    }))!;
    final household = Household(storage);
    late final AppState app;

    Future<void> wait(Duration d) => tester.runAsync(() => Future<void>.delayed(d));
    Future<T> io<T>(Future<T> Function() f) async => (await tester.runAsync(f)) as T;

    // Every D-pad press, timed from Android's key event to the frame drawn
    // after it. Never handled here.
    final answers = <(String, int)>[];
    var phase = 'idle';
    final clock = Stopwatch()..start();
    bool pressed(KeyEvent e) {
      if (e is KeyDownEvent) {
        final handled = clock.elapsedMilliseconds;
        final handledAt = DateTime.now().millisecondsSinceEpoch;
        final during = phase;
        SchedulerBinding.instance.addPostFrameCallback((_) {
          final drawn = clock.elapsedMilliseconds - handled;
          answers.add((during, drawn));
          _say('KEY ${e.logicalKey.keyLabel} $during: handled at $handledAt, drawn $drawn ms after it was handled');
        });
        SchedulerBinding.instance.scheduleFrame();
      }
      return false;
    }

    HardwareKeyboard.instance.addHandler(pressed);
    addTearDown(() => HardwareKeyboard.instance.removeHandler(pressed));

    Future<void> added(String what) async {
      await io(() => app.scansDone);
      expect(app.syncError, isNull, reason: what);
      final counts = app.serversReport();
      _say('ADDED $what: ${app.servers.ordered.length} servers, ${counts['episodes']} episodes, ${counts['movies']} movies, '
          '${counts['songs']} songs; states ${[for (final s in app.servers.ordered) '${s.key}=${s.state.name}'].join(' ')}');
      // The host samples memory and the process now, and presses the D-pad
      // between adds too.
      await wait(const Duration(seconds: 12));
    }

    // ---- The main server, as a first sign-in ----
    await io(() async {
      await household.start();
      app = household.app!;
      final flow = SignInFlow(app);
      await flow.connect(_jfUrl);
      if (flow.step.stage == SignInStage.method) flow.choosePassword();
      await flow.signInWithPassword(_jfUser, _jfPw);
      expect(flow.finished, isTrue, reason: flow.step.error ?? '');
      flow.dispose();
    });
    expect(app.phase, AppPhase.ready, reason: app.syncError ?? '');
    await tester.pumpWidget(NightingaleTvApp(household: household));
    await wait(const Duration(seconds: 3));
    SchedulerBinding.instance.scheduleFrame();
    _say('READY main: ${app.library.episodes.length} episodes, ${app.library.movies.length} movies');
    // The host opens the guide and times a few presses while nothing scans.
    await wait(const Duration(seconds: 15));

    // ---- Emby ----
    phase = 'emby';
    _say('ADDING emby');
    await io(() async {
      final flow = SignInFlow(app, adding: true);
      await flow.connect(_embyUrl);
      if (flow.step.stage == SignInStage.method) flow.choosePassword();
      await flow.signInWithPassword(_embyUser, _embyPw);
      if (flow.step.stage == SignInStage.color) await flow.keepColor();
      expect(flow.finished, isTrue, reason: flow.step.error ?? '');
      flow.dispose();
    });
    await added('emby');

    // ---- Plex ----
    phase = 'plex';
    _say('ADDING plex');
    await io(() async {
      final found = await identifyServer(_plexUrl, deviceId: app.settings.installId, deviceName: app.deviceName);
      found.client.close();
      final session = ServerSession(
        kind: ServerKind.plex,
        serverUrl: _plexUrl,
        serverName: found.info.name,
        serverId: found.info.id,
        userId: 'local',
        userName: 'local',
        accessToken: '',
        deviceId: app.settings.installId,
      );
      await app.addServer(session, app.clientForSession(session, key: 's${app.servers.nextKey}'));
    });
    await added('plex');

    // ---- The SMB shares ----
    for (final (share, folders) in [
      (
        'media',
        {
          'TV': SmbFolderType.tvShows,
          'Movies': SmbFolderType.movies,
          'Music': SmbFolderType.music,
          'Music Videos': SmbFolderType.musicVideos,
          'Home Videos': SmbFolderType.homeVideos,
        }
      ),
      (
        'archive',
        {
          'Names/TV': SmbFolderType.tvShows,
          'Names/Movies': SmbFolderType.movies,
          'Formats': SmbFolderType.movies,
          'Home': SmbFolderType.homeVideos,
        }
      ),
    ]) {
      phase = 'smb-$share';
      _say('ADDING smb-$share');
      await io(() async {
        final flow = SignInFlow(app, adding: true);
        await flow.smbConnect('smb://$_smbHost/$share');
        if (flow.step.stage == SignInStage.smbSignIn) await flow.smbSignIn('smbtest', _smbPw);
        expect(flow.step.stage, SignInStage.smbFolders, reason: flow.step.error ?? '');
        for (final e in folders.entries) {
          flow.mapSmbFolder(e.key, e.value);
        }
        await flow.finishSmb();
        if (flow.step.stage == SignInStage.color) await flow.keepColor();
        expect(flow.finished, isTrue, reason: flow.step.error ?? '');
        flow.dispose();
      });
      await added('smb-$share');
    }

    // A share's first scan waits for a few of its files to be read; the
    // rest are read in the background, and its programs join as they are.
    bool archiveIn() => app.library.episodes.any((e) => e.copies.any((c) => ServerSet.keyOf(c.id) == 's5'));
    for (var i = 0; i < 300 && !archiveIn(); i++) {
      await wait(const Duration(seconds: 1));
    }
    await io(() => app.scansDone);
    _say('ADDED archive files read: ${app.library.episodes.length} episodes, ${app.library.movies.length} movies');
    await wait(const Duration(seconds: 12));
    expect(app.servers.ordered.map((s) => s.kind),
        [ServerKind.jellyfin, ServerKind.emby, ServerKind.plex, ServerKind.smb, ServerKind.smb]);
    expect([for (final s in app.servers.ordered) s.state], everyElement(ServerState.ok));
    expect(archiveIn(), isTrue, reason: "the last share's episodes are in");
    // The D-pad answered within a second throughout.
    expect(answers.length, greaterThan(40), reason: 'presses reached the app');
    final slowest = <String, int>{};
    for (final (during, ms) in answers) {
      slowest[during] = slowest[during] == null || ms > slowest[during]! ? ms : slowest[during]!;
    }
    _say('DPAD ${answers.length} presses answered; slowest from handled to drawn, by phase (ms): $slowest');
    expect(slowest.values, everyElement(lessThan(1000)));
    _say('DONE');
  }, timeout: const Timeout(Duration(minutes: 30)));
}

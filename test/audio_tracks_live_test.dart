// Audio tracks live (audio-tracks 7.3), against the Docker test servers and
// the samba share (tool/test_servers, test-data.md) with the audio test
// movies (make_media.sh): real clients, real mpv decks, and ffmpeg's
// volumedetect on what a server converts. One source per run:
//
//   AUDIO_LIVE=jellyfin USER=… PASSWORD=… AUDIO_TEST_ID=… COMMENTARY_FIRST_ID=… flutter test test/audio_tracks_live_test.dart
//   AUDIO_LIVE=emby …   AUDIO_LIVE=plex AUDIO_TEST_ID=… COMMENTARY_FIRST_ID=…   AUDIO_LIVE=smb PASSWORD=…
//
// Skipped without AUDIO_LIVE. Each check prints a LIVE line for the report.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:media_kit/media_kit.dart' hide AudioTrack;
import 'package:nightingale_tv/data/app_storage.dart';
import 'package:nightingale_tv/jellyfin/jellyfin_client.dart';
import 'package:nightingale_tv/library/index_builder.dart';
import 'package:nightingale_tv/playback/audio_tracks.dart';
import 'package:nightingale_tv/playback/tuner_player.dart';
import 'package:nightingale_tv/server/emby_client.dart';
import 'package:nightingale_tv/server/media_server.dart';
import 'package:nightingale_tv/server/plex/plex_client.dart';
import 'package:nightingale_tv/server/smb/smb_gateway.dart';
import 'package:nightingale_tv/server/smb/smb_library.dart';
import 'package:nightingale_tv/server/smb/smb_profile.dart';
import 'package:nightingale_tv/server/smb/smb_share.dart';
import 'package:nightingale_tv/server/smb/smb_server.dart';

final _env = Platform.environment;
final _source = _env['AUDIO_LIVE'];

void main() {
  late MediaServer client;
  late String audioTest, commentaryFirst;
  Directory? dir;
  AppStorage? storage;

  setUpAll(() async {
    if (_source == null) return;
    MediaKit.ensureInitialized();
    switch (_source) {
      case 'jellyfin' || 'emby':
        final url = _source == 'emby' ? 'http://127.0.0.1:8096' : 'http://127.0.0.1:8097';
        final signIn = _source == 'emby'
            ? EmbyClient(serverUrl: url, deviceId: 'audio-live', deviceName: 'audio live')
            : JellyfinClient(serverUrl: url, deviceId: 'audio-live', deviceName: 'audio live');
        final session = await signIn.authenticateByName(_env['USER_NAME']!, _env['PASSWORD']!, serverName: 'test');
        client = _source == 'emby'
            ? EmbyClient.fromSession(session, deviceName: 'audio live')
            : JellyfinClient.fromSession(session, deviceName: 'audio live');
        audioTest = _env['AUDIO_TEST_ID']!;
        commentaryFirst = _env['COMMENTARY_FIRST_ID']!;
      case 'plex':
        client = PlexClient(
            serverUrl: 'http://127.0.0.1:32400', deviceId: 'audio-live', deviceName: 'audio live', accessToken: '', userId: 'local');
        // Plex plays a file by its part path, which the library listing gives.
        await client.fetchLibraryIndex();
        audioTest = _env['AUDIO_TEST_ID']!;
        commentaryFirst = _env['COMMENTARY_FIRST_ID']!;
      case 'smb':
        IndexBuilder.useIsolate = false;
        dir = await Directory.systemTemp.createTemp('audio_live_smb');
        storage = await AppStorage.at(Directory('${dir!.path}/profile'),
            logosDir: Directory('${dir!.path}/logos'), analysisDir: Directory('${dir!.path}/analysis'));
        final ready = <bool>[];
        final profile = SmbProfile(storage!,
            profileName: () => 'Audio', hold: ValueNotifier(false), onFilesReady: (s, {required last}) => ready.add(last), onChanged: () {});
        final ref = await profile.secrets.put(SmbCredentials(user: 'smbtest', password: _env['PASSWORD']!));
        const id = 'audio-live-media';
        profile.configOf(id).mappings = const [SmbMapping('Movies', SmbFolderType.movies)];
        await profile.saveConfig(id);
        await SmbGateway.ensureStarted();
        final server = profile.client(ServerSession(
          kind: ServerKind.smb,
          serverUrl: 'smb://127.0.0.1:1445/media',
          serverName: 'media on 127.0.0.1',
          serverId: id,
          userId: 'smbtest',
          userName: 'smbtest',
          accessToken: ref,
          deviceId: 'dev',
        ));
        client = server;
        var index = await server.fetchLibraryIndex();
        for (var i = 0; i < 300 && !ready.contains(true); i++) {
          await Future<void>.delayed(const Duration(milliseconds: 200));
        }
        server.rebuildNext();
        index = await server.fetchLibraryIndex();
        String idOf(String title) => index.movies.firstWhere((m) => m.title.startsWith(title)).sourceId;
        audioTest = idOf('Audio Test');
        commentaryFirst = idOf('Commentary First');
      default:
        throw StateError('AUDIO_LIVE is jellyfin, emby, plex or smb');
    }
  });

  tearDownAll(() async {
    if (_source != 'smb') return;
    (client as SmbServer).close();
    await storage?.flush();
    await SmbGateway.stop();
    await dir?.delete(recursive: true);
  });

  late MediaKitTunerPlayer mpv;
  setUp(() {
    if (_source != null) mpv = MediaKitTunerPlayer(verboseLog: false, video: false);
  });
  tearDown(() {
    if (_source != null) mpv.dispose();
  });

  Future<String> aid(Player p) => (p.platform as NativePlayer).getProperty('aid');
  Future<void> quiet() async {
    for (final p in mpv.debugDecks) {
      await (p.platform as NativePlayer).setProperty('ao', 'null');
    }
  }

  Future<String> aidBecomes(String want) async {
    var now = '';
    for (var i = 0; i < 200; i++) {
      now = await aid(mpv.debugDecks.first);
      if (now == want) return now;
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    return now;
  }

  test('Commentary First opens on the main track (aid 2)', () async {
    if (_source == null) return markTestSkipped('AUDIO_LIVE is not set');
    await quiet();
    await mpv.open(client.streamUri(commentaryFirst), headers: client.authHeaders, audio: const AudioRule(preferred: 'eng'));
    expect(await aidBecomes('2'), '2');
    final heard = mpv.audioTracks.value.where((t) => t.selected).single;
    debugPrint('LIVE $_source commentary-first aid=2 heard=${audioLabel(heard)} of ${mpv.audioTracks.value.map(audioLabel).toList()}');
    expect(heard.title, 'Main');
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('Audio Test: the main track, then Spanish within 2 s when played directly', () async {
    if (_source == null) return markTestSkipped('AUDIO_LIVE is not set');
    await quiet();
    await mpv.open(client.streamUri(audioTest), headers: client.authHeaders);
    expect(await aidBecomes('1'), '1');
    final clock = Stopwatch()..start();
    await mpv.setAudio(const AudioRule(preferred: 'spa'));
    expect(await aidBecomes('3'), '3');
    clock.stop();
    debugPrint('LIVE $_source audio-test spanish aid=3 in ${clock.elapsedMilliseconds} ms');
    expect(clock.elapsed, lessThan(const Duration(seconds: 2)));
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('a forced conversion asks for Spanish, and Spanish is what comes back', () async {
    if (_source == null) return markTestSkipped('AUDIO_LIVE is not set');
    final decision = await client.playbackDecision(audioTest, maxBitrate: 2000000, forceTranscode: true);
    final template = decision.transcodeTemplate;
    expect(template, isNotNull);
    final tracks = decision.audioTracks.isNotEmpty ? decision.audioTracks : await client.audioTracks(audioTest);
    final spanish = chooseAudio(tracks, preferred: 'spa')!;
    expect(spanish.language, 'spa');
    final url = await client.transcodeUri(template!,
        playSessionId: 'audio-live-${DateTime.now().millisecondsSinceEpoch}', startAt: const Duration(seconds: 30), audio: spanish);
    // The converted sound's level: the Spanish track is -54 dB, the main
    // one -34 dB (test-data.md).
    final headers = [for (final e in client.authHeaders.entries) '${e.key}: ${e.value}\r\n'].join();
    final r = await Process.run('ffmpeg', [
      '-hide_banner', '-nostdin', if (headers.isNotEmpty) ...['-headers', headers], '-i', '$url',
      '-t', '8', '-map', '0:a:0', '-af', 'volumedetect', '-f', 'null', '-',
    ]).timeout(const Duration(seconds: 90));
    final mean = RegExp(r'mean_volume: (-?[0-9.]+) dB').firstMatch(r.stderr as String)?.group(1);
    debugPrint('LIVE $_source conversion asked ${audioLabel(spanish)} (server id ${spanish.serverId}): mean $mean dB');
    expect(mean, isNotNull, reason: '${r.stderr}');
    expect(double.parse(mean!), closeTo(-54, 3), reason: 'the Spanish track, not the main (-34 dB)');
  }, timeout: const Timeout(Duration(minutes: 3)));
}

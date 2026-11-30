import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nightingale_tv/data/app_storage.dart';
import 'package:nightingale_tv/jellyfin/jellyfin_client.dart';
import 'package:nightingale_tv/server/emby_client.dart';
import 'package:nightingale_tv/server/media_server.dart';
import 'package:nightingale_tv/server/plex/plex_client.dart';
import 'package:nightingale_tv/server/smb/smb_history.dart';

/// On-demand stopped reports on each kind of server (play-reporting,
/// smb-history): the tuner reports where an on-demand viewing stopped
/// (on_demand_tuner_test.dart); here each server is told so.
void main() {
  final sent = <http.Request>[];
  setUp(sent.clear);
  final client = MockClient((r) async {
    sent.add(r);
    return http.Response('', 204);
  });
  const runtime = Duration(minutes: 22);
  const stoppedAt = Duration(minutes: 14, seconds: 20);
  PlaybackReport stopped(Duration at) =>
      PlaybackReport(itemId: 'ep6', playSessionId: 's1', position: at, runtime: runtime);

  for (final (name, make) in [
    ('Jellyfin', () => JellyfinClient(serverUrl: 'http://jf.local:8097', deviceId: 'd', deviceName: 'TV', accessToken: 't', userId: 'u1', httpClient: client) as MediaServer),
    ('Emby', () => EmbyClient(serverUrl: 'http://emby.local:8096', deviceId: 'd', deviceName: 'TV', accessToken: 't', userId: 'u1', httpClient: client) as MediaServer),
  ]) {
    test('$name: stopped at 14:20 is the new resume point', () async {
      await make().reportPlaybackStopped(stopped(stoppedAt));
      expect(sent.single.url.path, endsWith('/Sessions/Playing/Stopped'));
      expect(sent.single.body, contains('"PositionTicks":${stoppedAt.inMicroseconds * 10}'));
    });
  }

  test('Plex: stopped at 14:20 is the viewOffset', () async {
    final plex = PlexClient(
        serverUrl: 'http://192.168.1.20:32400', deviceId: 'd', deviceName: 'TV', accessToken: 't', userId: '1', httpClient: client);
    await plex.reportPlaybackStopped(stopped(stoppedAt));
    final q = sent.single.url.queryParameters;
    expect(sent.single.url.path, '/:/timeline');
    expect(q['state'], 'stopped');
    expect(q['time'], '${stoppedAt.inMilliseconds}');
    expect(q['duration'], '${runtime.inMilliseconds}');
  });

  group('SMB history', () {
    late Directory dir;
    late SmbHistory history;
    setUp(() async {
      dir = await Directory.systemTemp.createTemp('ntv_od_smb');
      history = SmbHistory(await AppStorage.at(dir), serverId: 's', deviceFileId: 'tv1');
    });
    tearDown(() => dir.delete(recursive: true));

    test('stopped on demand at 8:00 records 8:00 as the resume point', () async {
      await history.record('e|show|1|6', const Duration(minutes: 8), runtime);
      expect(history.resumeOf('e|show|1|6'), const Duration(minutes: 8));
      expect(history.playsOf('e|show|1|6'), 0);
    });

    test('from 90% it counts as watched, with no resume point', () async {
      await history.record('e|show|1|6', runtime * 0.92, runtime);
      expect(history.playsOf('e|show|1|6'), 1);
      expect(history.resumeOf('e|show|1|6'), Duration.zero);
    });

    test('when it was last played, for what plays next', () async {
      expect(history.lastOf('e|show|1|6'), isNull);
      await history.record('e|show|1|6', const Duration(minutes: 8), runtime, now: DateTime.utc(2026, 11, 27, 4));
      expect(history.lastOf('e|show|1|6'), DateTime.utc(2026, 11, 27, 4));
      await history.record('e|show|1|6', runtime, runtime, now: DateTime.utc(2026, 11, 27, 5));
      expect(history.lastOf('e|show|1|6'), DateTime.utc(2026, 11, 27, 5));
    });
  });
}

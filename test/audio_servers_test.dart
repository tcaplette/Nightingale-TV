// Audio tracks from the media servers (audio-tracks D2, D5): parsed from
// responses recorded from the Docker test servers for the audio test movies
// (make_media.sh, test-data.md), and the conversion URLs that ask for one.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nightingale_tv/jellyfin/jellyfin_client.dart';
import 'package:nightingale_tv/playback/audio_tracks.dart';
import 'package:nightingale_tv/server/emby_client.dart';
import 'package:nightingale_tv/server/media_server.dart';
import 'package:nightingale_tv/server/plex/plex_client.dart';

/// `PlaybackInfo` media sources (Jellyfin, Emby) and item parts (Plex), by
/// item name, as the Docker servers answered on 2026-12-05.
Map<String, Object?> recorded(String server) =>
    jsonDecode(File('test/fixtures/audio_servers/$server.json').readAsStringSync()) as Map<String, Object?>;

http.Response json(Object? body) => http.Response(jsonEncode(body), 200, headers: {'content-type': 'application/json'});

/// What the tracks say, in order: (position, server id, language, title,
/// default, commentary, description).
List<(int, String?, String?, String?, bool, bool, bool)> summary(List<AudioTrack> tracks) => [
      for (final t in tracks) (t.position, t.serverId, t.language, t.title, t.isDefault, t.isCommentary, t.isDescription),
    ];

void main() {
  for (final server in ['jellyfin', 'emby']) {
    group(server, () {
      final info = recorded('${server}_playback_info');
      Map<String, Object?> named(String prefix) =>
          info.entries.firstWhere((e) => e.key.startsWith(prefix)).value! as Map<String, Object?>;
      Map<String, Object?> source(String prefix) =>
          ((named(prefix)['MediaSources']! as List).first as Map).cast<String, Object?>();
      final sent = <http.Request>[];
      JellyfinClient client(Object? answer) {
        final http = MockClient((r) async {
          sent.add(r);
          return json(answer);
        });
        return server == 'emby'
            ? EmbyClient(
                serverUrl: 'http://emby.local:8096', deviceId: 'd', deviceName: 'TV', accessToken: 't', userId: 'u1',
                httpClient: http)
            : JellyfinClient(
                serverUrl: 'http://jf.local:8097', deviceId: 'd', deviceName: 'TV', accessToken: 't', userId: 'u1',
                httpClient: http);
      }

      setUp(sent.clear);

      test('the Audio Test movie: four tracks, commentary and description by their titles', () {
        expect(summary(JellyfinClient.parseAudioTracks(source('Audio Test'))), [
          (0, '1', 'eng', 'Main', true, false, false),
          (1, '2', 'eng', "Director's commentary", false, true, false),
          (2, '3', 'spa', null, false, false, false),
          (3, '4', 'eng', 'Audio Description', false, false, true),
        ]);
      });

      test('a commentary-default item: the automatic choice is the main track', () {
        final tracks = JellyfinClient.parseAudioTracks(source('Commentary First'));
        expect(summary(tracks), [(0, '1', 'eng', 'Commentary', true, true, false), (1, '2', 'eng', 'Main', false, false, false)]);
        expect(chooseAudio(tracks, preferred: 'eng')!.title, 'Main');
      });

      test("the decision carries the tracks: direct play, and a conversion's", () async {
        final direct = await client(named('Audio Test')).playbackDecision('x');
        expect(direct.transcodeTemplate, isNull);
        expect(direct.audioTracks, hasLength(4));
        final converting = {
          'MediaSources': [
            {
              ...source('Commentary First'),
              'SupportsDirectPlay': false,
              'TranscodingUrl': '/videos/x/master.m3u8?MediaSourceId=x&AudioStreamIndex=1&api_key=secret',
            },
          ],
        };
        final decision = await client(converting).playbackDecision('x', maxBitrate: 4000000);
        expect(decision.transcodeTemplate, isNotNull);
        expect(summary(decision.audioTracks).map((t) => t.$4), ['Commentary', 'Main']);
      });

      test('the item listing gives the tracks to the export, in one request', () async {
        final c = client(named('Audio Test'));
        final tracks = await c.audioTracks('item1');
        expect(tracks.map((t) => t.serverId), ['1', '2', '3', '4']);
        expect(sent.single.url.path, endsWith('/Users/u1/Items/item1'));
      });

      test('a conversion asks for the chosen track, and a rejoin replaces it', () async {
        final c = client(const {});
        final template = Uri.parse('http://jf.local:8097/videos/x/master.m3u8?MediaSourceId=x&AudioStreamIndex=1');
        final tracks = JellyfinClient.parseAudioTracks(source('Audio Test'));
        final spanish = await c.transcodeUri(template, playSessionId: 'j1', startAt: Duration.zero, audio: tracks[2]);
        expect(spanish.queryParametersAll['AudioStreamIndex'], ['3']);
        // The rejoin builds on the last job's URL.
        final again = await c.transcodeUri(spanish,
            playSessionId: 'j2', startAt: const Duration(minutes: 1), audio: tracks[3]);
        expect(again.queryParametersAll['AudioStreamIndex'], ['4']);
        expect(again.queryParameters['StartTimeTicks'], '600000000');
        expect(again.queryParameters['PlaySessionId'], 'j2');
        // No track named: the template's own index stays.
        final plain = await c.transcodeUri(template, playSessionId: 'j3', startAt: Duration.zero);
        expect(plain.queryParameters['AudioStreamIndex'], '1');
      });

      test('a direct stream (remux) asks for the track too', () async {
        final c = client(const {});
        final remux = Uri.parse('http://jf.local:8097/videos/x/stream.ts?VideoCodec=copy&MediaSourceId=x');
        final tracks = JellyfinClient.parseAudioTracks(source('Commentary First'));
        final job = await c.transcodeUri(remux, playSessionId: 'j1', startAt: Duration.zero, audio: tracks[1]);
        expect(job.queryParameters['AudioStreamIndex'], '2');
        expect(job.queryParameters['VideoCodec'], 'copy');
      });
    });
  }

  group('plex', () {
    final parts = recorded('plex_parts');
    Map<String, Object?> part(String prefix) =>
        ((parts.entries.firstWhere((e) => e.key.startsWith(prefix)).value! as Map)['Part']! as Map).cast<String, Object?>();
    Map<String, Object?> metadata(String prefix) => {
          'MediaContainer': {
            'Metadata': [
              {
                'ratingKey': '34',
                'Media': [
                  {'bitrate': 1200, 'videoCodec': 'h264', 'Part': [part(prefix)]},
                ],
              },
            ],
          },
        };
    final sent = <http.Request>[];
    PlexClient plex(String prefix) => PlexClient(
          serverUrl: 'http://192.168.1.20:32400',
          deviceId: 'dev1',
          deviceName: 'Living room',
          accessToken: 'server-token',
          userId: '1001',
          httpClient: MockClient((r) async {
            sent.add(r);
            if (r.url.path.startsWith('/library/metadata/')) return json(metadata(prefix));
            if (r.url.path.endsWith('/decision')) {
              return json({
                'MediaContainer': {
                  'transcodeDecisionCode': 1001,
                  'directPlayDecisionCode': 3000,
                  'Metadata': [
                    {
                      'Media': [
                        {
                          'Part': [
                            {
                              'Stream': [
                                {'streamType': 1, 'decision': 'transcode'},
                              ],
                            },
                          ],
                        },
                      ],
                    },
                  ],
                },
              });
            }
            return json({'MediaContainer': {'size': 0}});
          }),
        );
    setUp(sent.clear);

    test('the Audio Test movie: stream ids, the part, and the description flag', () {
      final tracks = PlexClient.parseAudioTracks(part('Audio Test'));
      expect(summary(tracks), [
        (0, '50', 'eng', 'Main', true, false, false),
        (1, '51', 'eng', "Director's commentary", false, true, false),
        (2, '52', 'spa', null, false, false, false),
        (3, '53', 'eng', 'Audio Description', false, false, true),
      ]);
      expect(tracks.map((t) => t.source).toSet(), {'${part('Audio Test')['id']}'});
    });

    test('a commentary-default item: the automatic choice is the main track', () {
      final tracks = PlexClient.parseAudioTracks(part('Commentary First'));
      expect(tracks.first.isCommentary, isTrue);
      expect(chooseAudio(tracks)!.title, 'Main');
    });

    test("a conversion's decision lists every track, from the item (the decision lists one)", () async {
      final decision = await plex('Audio Test').playbackDecision('34', maxBitrate: 4000000, forceTranscode: true);
      expect(decision.audioTracks.map((t) => t.serverId), ['50', '51', '52', '53']);
    });

    test('a job selects its track on the part for the decision, then puts the selection back', () async {
      final client = plex('Audio Test');
      final tracks = await client.audioTracks('34');
      final partId = '${part('Audio Test')['id']}';
      sent.clear();
      final t = Uri.parse('http://192.168.1.20:32400/video/:/transcode/universal/start.m3u8'
          '?path=%2Flibrary%2Fmetadata%2F34&subtitles=none&copyts=1&offset=0');
      await client.transcodeUri(t, playSessionId: 'job1', startAt: const Duration(seconds: 30), audio: tracks[2]);
      expect([for (final r in sent) '${r.method} ${r.url.path} ${r.url.queryParameters['audioStreamID'] ?? ''}'.trim()], [
        'PUT /library/parts/$partId 52',
        'GET /video/:/transcode/universal/decision',
        'PUT /library/parts/$partId 50',
      ]);
      // The track the server already selects: no PUTs.
      sent.clear();
      await client.transcodeUri(t, playSessionId: 'job2', startAt: Duration.zero, audio: tracks[0]);
      expect([for (final r in sent) r.method], ['GET']);
    });

    test('the selection is put back even when the decision fails', () async {
      var fail = true;
      final client = PlexClient(
        serverUrl: 'http://192.168.1.20:32400',
        deviceId: 'dev1',
        deviceName: 'Living room',
        accessToken: 'server-token',
        userId: '1001',
        httpClient: MockClient((r) async {
          sent.add(r);
          if (r.url.path.startsWith('/library/metadata/')) return json(metadata('Commentary First'));
          if (r.url.path.endsWith('/decision') && fail) return http.Response('busy', 503);
          return json({'MediaContainer': {'size': 0}});
        }),
      );
      final tracks = await client.audioTracks('35');
      sent.clear();
      final t = Uri.parse('http://192.168.1.20:32400/video/:/transcode/universal/start.m3u8?path=%2Flibrary%2Fmetadata%2F35');
      await expectLater(
          client.transcodeUri(t, playSessionId: 'job1', startAt: Duration.zero, audio: tracks[1]), throwsA(isA<ServerException>()));
      expect([for (final r in sent) if (r.method == 'PUT') r.url.queryParameters['audioStreamID']], ['56', '55']);
      fail = false;
    });
  });
}

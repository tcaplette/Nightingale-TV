import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nightingale_tv/jellyfin/jellyfin_client.dart';
import 'package:nightingale_tv/library/library_index.dart';
import 'package:nightingale_tv/ondemand/on_demand_history.dart';
import 'package:nightingale_tv/ondemand/show_progress.dart';
import 'package:nightingale_tv/server/emby_client.dart';
import 'package:nightingale_tv/server/plex/plex_client.dart';

/// Show progress (on-demand D5) from the servers' recorded answers
/// (test/fixtures, from the Docker test servers).
Map<String, Object?> fixture(String server, String name) =>
    jsonDecode(File('test/fixtures/$server/$name.json').readAsStringSync()) as Map<String, Object?>;

MediaEntry ep(String id, int season, int episode) => MediaEntry(
    id: id, kind: MediaKind.episode, title: id, runtime: const Duration(minutes: 22), seriesKey: 's', season: season, episode: episode);

void main() {
  final sent = <http.Request>[];
  setUp(sent.clear);
  MockClient answering(Object body) => MockClient((r) async {
        sent.add(r);
        return http.Response(jsonEncode(body), 200, headers: {'content-type': 'application/json'});
      });

  test('Jellyfin: /Shows/{id}/Episodes with UserData; played and resume points', () async {
    final answer = {
      'Items': [fixture('jellyfin', 'item_subtitles_embedded'), fixture('jellyfin', 'item_subtitles_external')],
      'TotalRecordCount': 2,
    };
    final client = JellyfinClient(
        serverUrl: 'http://jf.local:8097', deviceId: 'd', deviceName: 'TV', accessToken: 't', userId: 'u1', httpClient: answering(answer));
    final p = await client.showProgress('show1');
    expect(sent.single.url.path, '/Shows/show1/Episodes');
    expect(sent.single.url.queryParameters, containsPair('UserId', 'u1'));
    expect(sent.single.url.queryParameters['Fields'], contains('UserData'));
    expect(p['02f10eabe9b6edd254a42290a92c96b5'], (played: false, resume: const Duration(microseconds: 52156000), last: DateTime.utc(2026, 11, 7, 8, 48, 35, 845, 970)));
    expect(p['ea32ecb07427af6e0220b43f2980769a'], (played: true, resume: Duration.zero, last: DateTime.utc(2026, 11, 7, 8, 51, 23, 137, 913)));
    expect(
        JellyfinClient.parseShowProgress({
          'Items': [
            {
              'Id': 'x',
              'UserData': {'Played': true, 'LastPlayedDate': '2026-11-27T04:19:34.0000000Z'}
            }
          ]
        })['x']!
            .last,
        DateTime.utc(2026, 11, 27, 4, 19, 34),
        reason: 'when it was last played');
  });

  test('Emby: the same request and answer', () async {
    final answer = {
      'Items': [fixture('emby', 'item_resume_point'), fixture('emby', 'item_subtitles_external')],
    };
    final client = EmbyClient(
        serverUrl: 'http://emby.local:8096', deviceId: 'd', deviceName: 'TV', accessToken: 't', userId: 'u1', httpClient: answering(answer));
    final p = await client.showProgress('34');
    expect(sent.single.url.path, endsWith('/Shows/34/Episodes'));
    expect(p['59']!.resume, const Duration(minutes: 5));
    expect(p['176']!.played, isTrue);
  });

  test('Plex: allLeaves, viewCount and viewOffset', () async {
    final answer = fixture('plex', 'episodes_page1');
    final client = PlexClient(
        serverUrl: 'http://192.168.1.20:32400', deviceId: 'd', deviceName: 'TV', accessToken: 't', userId: '1', httpClient: answering(answer));
    final p = await client.showProgress('2');
    expect(sent.single.url.path, '/library/metadata/2/allLeaves');
    expect(p['4'], (played: true, resume: Duration.zero, last: DateTime.fromMillisecondsSinceEpoch(1792608633000, isUtc: true)),
        reason: 'recorded as watched, with lastViewedAt');
    expect(p.values.where((v) => !v.played), isNotEmpty);
    expect(PlexClient.parseShowProgress({
      'Metadata': [
        {'ratingKey': '9', 'viewOffset': 860000}
      ]
    })['9'], (played: false, resume: const Duration(minutes: 14, seconds: 20), last: null));
  });

  test('multi-server: each episode from the server of the copy that plays', () {
    final a = ep('a', 1, 1), b = ep('b', 1, 2);
    final picks = {'a': (key: 'main', id: 'a'), 'b': (key: 'srv2', id: 'srv2~b2')};
    final out = combineProgress([a, b], (e) => picks[e.id], {
      'main': {'a': (played: true, resume: Duration.zero, last: null), 'b': (played: true, resume: Duration.zero, last: null)},
      'srv2': {'srv2~b2': (played: false, resume: const Duration(minutes: 3), last: null)},
    });
    expect(out['a']!.played, isTrue);
    expect(out['b'], (played: false, resume: const Duration(minutes: 3), last: null), reason: 'the copy that plays answers');
  });

  group('what plays next', () {
    final show = [ep('sp', 0, 1), ep('e1', 1, 1), ep('e2', 1, 2), ep('e3', 1, 3)];
    test('nothing watched: S1E1, not a special', () {
      expect(nextToPlay(show, const {})!.episode.id, 'e1');
    });
    test('after the last watched', () {
      expect(nextToPlay(show, {'e1': (played: true, resume: Duration.zero, last: null)})!.episode.id, 'e2');
    });
    test('a resume point resumes', () {
      final n = nextToPlay(show, {
        'e1': (played: true, resume: Duration.zero, last: null),
        'e2': (played: false, resume: const Duration(minutes: 14, seconds: 20), last: null),
      })!;
      expect(n.episode.id, 'e2');
      expect(n.resume, const Duration(minutes: 14, seconds: 20));
    });
    test('More of this show: the one after the episode on screen', () {
      expect(nextToPlay(show, const {}, after: show[1])!.episode.id, 'e2');
      expect(nextToPlay(show, const {}, after: show[3]), isNull);
    });
    test('local history with reporting off', () {
      final h = OnDemandHistory()..record(show[2], const Duration(minutes: 8), DateTime(2026));
      expect(localProgress(h, show)['e2'], (played: false, resume: const Duration(minutes: 8), last: DateTime(2026)));
    });
    test('from the episode watched most recently, not the furthest one', () {
      // A channel marked e3 watched last week; e1 was watched on demand today.
      final n = nextToPlay(show, {
        'e1': (played: true, resume: Duration.zero, last: DateTime(2026, 11, 27)),
        'e3': (played: true, resume: Duration.zero, last: DateTime(2026, 11, 20)),
      })!;
      expect(n.episode.id, 'e2');
      // Stopped part-way through e2 just now: Resume e2.
      final r = nextToPlay(show, {
        'e1': (played: true, resume: Duration.zero, last: DateTime(2026, 11, 27, 4)),
        'e2': (played: false, resume: const Duration(seconds: 38), last: DateTime(2026, 11, 27, 5)),
        'e3': (played: true, resume: Duration.zero, last: DateTime(2026, 11, 20)),
      })!;
      expect((r.episode.id, r.resume), ('e2', const Duration(seconds: 38)));
    });
    test('marks without a time count as older; among them, show order', () {
      expect(
          nextToPlay(show, {
            'e1': (played: true, resume: Duration.zero, last: DateTime(2026)),
            'e3': (played: true, resume: Duration.zero, last: null),
          })!
              .episode
              .id,
          'e2');
      expect(
          nextToPlay(show, {
            'e1': (played: true, resume: Duration.zero, last: null),
            'e2': (played: true, resume: Duration.zero, last: null),
          })!
              .episode
              .id,
          'e3');
    });
  });
}

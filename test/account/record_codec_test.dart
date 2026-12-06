// Account's records (2026-11-29-household-sync design D5, D10; tasks 4.3).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/account/record_codec.dart';
import 'package:nightingale_tv/account/sync_schema.dart';

const _pid = 'mom0000000000001';

/// A profile's files as the app writes them, with every kind of secret and
/// per-device value in them.
Map<String, Object?> _profileFiles() => {
      'settings.json': {
        'installId': 'nightingaletv-INSTALL-ID-SECRET',
        'lastChannelId': 'user:last',
        'guideTab': 'all',
        'commercialPlan': {'kind': 'automatic'},
        'commercialPools': [
          {'id': 'pool-1', 'name': 'Ads', 'roots': [], 'kind': 'commercials'}
        ],
        'commercialsEnabled': true,
        'commercialLibraryIds': ['lib1'],
        'playback': {'onScreenClock': true, 'captions': false, 'transcodeIfNeeded': true},
        'logoMode': 'always',
        'groups': [
          {'id': 'group:1', 'name': 'Kids', 'channels': ['user:a']}
        ],
        'guideTabs': ['all', 'group:1'],
        'serverColors': {'main': '#ff0000'},
        'onDemandHistory': [
          {'id': 'item1', 'pos': 1000, 'len': 5000, 'at': '2026-11-01T10:00:00.000Z'}
        ],
      },
      'channels.json': [
        {'id': 'user:a', 'number': 7, 'name': 'News', 'playlist': ['e1', 'e2']},
        {'id': 'youtube:x', 'number': 30, 'name': 'Tube', 'playlist': ['YOUTUBE-VIDEO-SECRET'], 'youtube': {'channelId': 'UC1'}},
      ],
      'blocks.json': [
        {'id': 'block:1', 'title': 'Mornings', 'channelId': 'user:a'}
      ],
      'live_sources.json': {
        'sources': [
          {'id': 'src1', 'kind': 'm3u', 'name': 'IPTV', 'playlistFile': 'src1-playlist.m3u', 'chosen': {}}
        ]
      },
      'smb_shares.json': {
        'shares': {
          'smb-1': {'folders': [], 'historyName': 'Mom', 'keepLocal': true}
        },
        'historyFileId': 'DEVICE-HISTORY-FILE-ID',
      },
      'session.json': {
        'kind': 'jellyfin',
        'serverUrl': 'http://jf.local',
        'serverName': 'Den',
        'serverId': 'srv1',
        'userId': 'u1',
        'userName': 'mom',
        'accessToken': 'ACCESS-TOKEN-SECRET',
        'deviceId': 'nightingaletv-INSTALL-ID-SECRET',
      },
      'servers.json': {
        'servers': [
          {
            'key': 'plex-1',
            'session': {
              'kind': 'plex',
              'serverUrl': 'http://plex.local',
              'serverName': 'Plex',
              'serverId': 'p1',
              'userId': 'pu',
              'userName': 'mom',
              'accessToken': 'PLEX-TOKEN-SECRET',
            },
            'qualityLimit': 8000,
          },
          {
            'key': 'yt-1',
            'session': {
              'kind': 'youtube',
              'serverUrl': 'youtube',
              'serverName': 'YouTube',
              'userId': 'g',
              'userName': 'mom',
              'accessToken': 'GOOGLE-REFRESH-SECRET',
              'clientId': 'client.apps',
              'clientSecret': 'CLIENT-SECRET',
            },
          },
        ],
        'order': ['main', 'plex-1', 'yt-1'],
        'nextKey': 3,
      },
    };

Map<String, Object?> _encodeAll(Map<String, Object?> files) => {
      ...RecordCodec.settings(_pid, files['settings.json']),
      ...RecordCodec.channels(_pid, files['channels.json']),
      ...RecordCodec.blocks(_pid, files['blocks.json']),
      ...RecordCodec.liveSources(_pid, files['live_sources.json']),
      ...RecordCodec.smbShares(_pid, files['smb_shares.json']),
      ...RecordCodec.serverSet(_pid, session: files['session.json'], servers: files['servers.json']),
    };

/// The keys [className]'s `toJson` writes, read from its source.
Set<String> _toJsonKeys(String path, String className) {
  final src = File(path).readAsStringSync();
  final start = src.indexOf(RegExp('class $className\\b'));
  expect(start, greaterThanOrEqualTo(0), reason: '$className in $path');
  final body = src.substring(src.indexOf('toJson() => {', start));
  final end = body.indexOf('\n      };');
  return {for (final m in RegExp(r"'([A-Za-z0-9_]+)'\s*:").allMatches(body.substring(0, end))) m.group(1)!};
}

void main() {
  test('every synced file round-trips through records', () {
    final files = _profileFiles();
    final records = _encodeAll(files);
    // Written into empty files on another device…
    final settings = RecordCodec.applySettings(_pid, null, {
      for (final e in records.entries)
        if (RecordCodec.settingsScope(_pid).any(e.key.startsWith)) e.key: e.value,
    });
    final channels = RecordCodec.applyById(_pid, SyncSchema.channel, null, records);
    final blocks = RecordCodec.applyById(_pid, SyncSchema.block, null, records);
    final live = RecordCodec.applyLiveSources(_pid, null, records);
    final smb = RecordCodec.applySmbShares(_pid, null, records);
    final servers = RecordCodec.applyServers(null, records[recordId(SyncSchema.serverSet, _pid)] as Map<String, Object?>?);
    // …they encode to the same records.
    final again = {
      ...RecordCodec.settings(_pid, settings),
      ...RecordCodec.channels(_pid, channels),
      ...RecordCodec.blocks(_pid, blocks),
      ...RecordCodec.liveSources(_pid, live),
      ...RecordCodec.smbShares(_pid, smb),
      ...RecordCodec.serverSet(_pid, hint: (records[recordId(SyncSchema.serverSet, _pid)]! as Map)['main'], servers: servers),
    };
    expect(again, records);

    final profiles = [
      {'id': _pid, 'name': 'Mom', 'kind': 'adult', 'color': 2, 'pinHash': 'h', 'pinSalt': 's', 'needsRescan': true},
    ];
    final p = RecordCodec.profiles(profiles);
    expect(RecordCodec.profiles(RecordCodec.applyProfiles(null, {for (final e in p.entries) splitRecordId(e.key).key: e.value})), p);
  });

  test('records hold no token, password, secret, installId, YouTube video or per-device value', () {
    final text = jsonEncode(_encodeAll(_profileFiles()));
    for (final secret in [
      'ACCESS-TOKEN-SECRET', 'PLEX-TOKEN-SECRET', 'GOOGLE-REFRESH-SECRET', 'CLIENT-SECRET', 'INSTALL-ID-SECRET', //
      'YOUTUBE-VIDEO-SECRET', 'DEVICE-HISTORY-FILE-ID', 'user:last', '/guideTab"', '/lastChannelId"', 'needsRescan', //
      'commercialsEnabled', 'commercialLibraryIds', 'accessToken', 'clientSecret', //
    ]) {
      expect(text, isNot(contains(secret)), reason: secret);
    }
    expect(jsonEncode(RecordCodec.profiles([
      {'id': _pid, 'name': 'Mom', 'kind': 'adult', 'needsRescan': true}
    ])), isNot(contains('needsRescan')));
  });

  test('settings are one record each, and playback field by field', () {
    final r = RecordCodec.settings(_pid, _profileFiles()['settings.json']);
    expect(r[recordId(SyncSchema.setting, '$_pid/playback.onScreenClock')], true);
    expect(r[recordId(SyncSchema.setting, '$_pid/playback.captions')], false);
    expect(r[recordId(SyncSchema.setting, '$_pid/logoMode')], 'always');
    expect(r[recordId(SyncSchema.setting, '$_pid/serverColors.main')], '#ff0000');
    expect(r[recordId(SyncSchema.pool, '$_pid/pool-1')], isA<Map>());
    expect(r[recordId(SyncSchema.group, '$_pid/group:1')], isA<Map>());
    expect(r[recordId(SyncSchema.watch, '$_pid/item1')], isA<Map>());
    // Two devices' settings combine field by field.
    final mine = RecordCodec.applySettings(_pid, {'playback': {'onScreenClock': false, 'captions': true}}, {
      recordId(SyncSchema.setting, '$_pid/playback.onScreenClock'): true,
    });
    expect(mine['playback'], {'onScreenClock': true, 'captions': true});
  });

  test('per-device settings stay as they are when synced settings arrive', () {
    final out = RecordCodec.applySettings(_pid, {'installId': 'mine', 'lastChannelId': 'c', 'guideTab': 't', 'logoMode': 'off'}, {
      recordId(SyncSchema.setting, '$_pid/logoMode'): 'always',
      recordId(SyncSchema.setting, '$_pid/installId'): 'theirs',
    });
    expect(out, {'installId': 'mine', 'lastChannelId': 'c', 'guideTab': 't', 'logoMode': 'always'});
  });

  test('every key a model writes is known (D10)', () {
    final models = {
      SyncSchema.profile: ('lib/profiles/profile.dart', 'Profile'),
      SyncSchema.channel: ('lib/channels/channel.dart', 'Channel'),
      SyncSchema.block: ('lib/channels/program_block.dart', 'ProgramBlock'),
      SyncSchema.pool: ('lib/commercials/commercial_pool.dart', 'CommercialPool'),
      SyncSchema.group: ('lib/channels/channel_groups.dart', 'ChannelGroup'),
      SyncSchema.watch: ('lib/ondemand/on_demand_history.dart', 'OnDemandMark'),
      SyncSchema.liveSource: ('lib/live/live_source.dart', 'LiveSource'),
      SyncSchema.smbShare: ('lib/server/smb/smb_server.dart', 'SmbShareConfig'),
    };
    for (final e in models.entries) {
      final keys = _toJsonKeys(e.value.$1, e.value.$2);
      expect(keys, isNotEmpty, reason: e.value.$2);
      final unknown = keys.difference(SyncSchema.knownKeys[e.key]!)
        // The rescan flag is this device's library state and never syncs.
        ..remove('needsRescan');
      expect(unknown, isEmpty, reason: '${e.value.$2}.toJson writes keys SyncSchema.knownKeys[${e.key}] lacks');
    }
  });

  test('unknown keys from a newer version survive an edit (D10)', () {
    // A newer TV gave channel 7 a setting this version doesn't know…
    final newer = {'id': 'user:a', 'number': 7, 'name': 'News', 'playlist': ['e1'], 'futureSetting': 'kept'};
    final local = RecordCodec.applyById(_pid, SyncSchema.channel, null, {recordId(SyncSchema.channel, '$_pid/user:a'): newer});
    expect((local.single! as Map)['futureSetting'], 'kept', reason: 'written into the file as pulled');
    // …and this version rewrites channels.json without it, then renames.
    final rewritten = [
      {'id': 'user:a', 'number': 7, 'name': 'Headlines', 'playlist': ['e1']}
    ];
    final known = SyncSchema.knownKeys[SyncSchema.channel]!;
    final extra = {for (final e in newer.entries) if (!known.contains(e.key)) e.key: e.value};
    final encoded = RecordCodec.channels(_pid, rewritten).values.single! as Map<String, Object?>;
    final sent = {...extra, ...encoded};
    expect(sent['futureSetting'], 'kept');
    expect(sent['name'], 'Headlines');
  });

  test('a synced server set keeps this device\'s own sign-ins and asks for new ones', () {
    final local = _profileFiles()['servers.json'];
    final synced = (RecordCodec.serverSet(_pid, servers: {
      'servers': [
        ((local! as Map)['servers'] as List).first,
        {
          'key': 'emby-4',
          'session': {'kind': 'emby', 'serverUrl': 'http://emby.local', 'serverName': 'Emby', 'serverId': 'e1', 'userName': 'mom'},
        }
      ],
      'order': ['main', 'plex-1', 'emby-4'],
      'nextKey': 5,
    }).values.single! as Map<String, Object?>);
    final out = RecordCodec.applyServers(local, synced)!;
    final servers = (out['servers'] as List).cast<Map>();
    expect(servers.firstWhere((s) => s['key'] == 'plex-1')['session']['accessToken'], 'PLEX-TOKEN-SECRET',
        reason: 'signed in here: kept');
    expect(servers.firstWhere((s) => s['key'] == 'emby-4')['hint']['serverUrl'], 'http://emby.local', reason: 'new: a hint');
    expect(servers.any((s) => s['key'] == 'yt-1'), isFalse, reason: 'removed elsewhere');
    expect(out['order'], ['main', 'plex-1', 'emby-4']);
  });

  test('watch history (lineup-rewrite D8): one seen record per program, the newer time winning', () {
    final history = {
      'seen': {
        'movie-1': {'at': '2026-12-03T21:45:00.000Z'},
        'ep-7': {'at': '2026-12-02T20:00:00.000Z', 'show': 'show a|2001'},
      },
    };
    final records = RecordCodec.seen(_pid, history);
    expect(records, {
      recordId(SyncSchema.seen, '$_pid/movie-1'): {'at': '2026-12-03T21:45:00.000Z'},
      recordId(SyncSchema.seen, '$_pid/ep-7'): {'at': '2026-12-02T20:00:00.000Z', 'show': 'show a|2001'},
    });
    expect(RecordCodec.seen(_pid, RecordCodec.applySeen(null, records)), records, reason: 'round trip');
    for (final r in records.values) {
      expect((r! as Map).keys.toSet().difference(SyncSchema.knownKeys[SyncSchema.seen]!), isEmpty);
    }
    expect(SyncSchema.kinds, contains(SyncSchema.seen));
    expect(SyncSchema.syncsProfileFile(SyncSchema.watchHistoryFile), isTrue);

    // Another device's older time doesn't move a program back; a newer one
    // wins; a delete (pruned there) removes it.
    final applied = RecordCodec.applySeen(history, {
      recordId(SyncSchema.seen, '$_pid/movie-1'): {'at': '2026-11-01T00:00:00.000Z'},
      recordId(SyncSchema.seen, '$_pid/ep-7'): {'at': '2026-12-04T08:00:00.000Z', 'show': 'show a|2001'},
      recordId(SyncSchema.seen, '$_pid/ep-8'): null,
    });
    expect(applied, {
      'seen': {
        'movie-1': {'at': '2026-12-03T21:45:00.000Z'},
        'ep-7': {'at': '2026-12-04T08:00:00.000Z', 'show': 'show a|2001'},
      },
    });
    expect(RecordCodec.applySeen(applied, {recordId(SyncSchema.seen, '$_pid/movie-1'): null}), {
      'seen': {
        'ep-7': {'at': '2026-12-04T08:00:00.000Z', 'show': 'show a|2001'},
      },
    });
    expect(RecordCodec.seen(_pid, null), isEmpty);
  });

  test('share history syncs only when it stays on the device', () {
    const file = '0123456789abcdef0123.json';
    final mine = {'k1': [1, 2, 3, 4]};
    expect(RecordCodec.smbPlay(_pid, file, {'mine': mine, 'place': 'readOnly'}, 'dev'), hasLength(1));
    expect(RecordCodec.smbPlay(_pid, file, {'mine': mine, 'place': 'device'}, 'dev'), hasLength(1));
    expect(RecordCodec.smbPlay(_pid, file, {'mine': mine}, 'dev'), isEmpty, reason: 'on the share: shared there');
    final applied = RecordCodec.applySmbPlay({'mine': mine, 'others': {}}, {'other-dev': {'mine': {'k1': [1, 9, 0, 0]}}});
    expect(applied['household'], {'other-dev': {'k1': [1, 9, 0, 0]}});
    expect(applied['mine'], mine);
  });
}

// Account's engine against the fake backend (household-sync tasks
// 4.4–4.7, 4.9, 4.10): two devices of one household, each with its own data
// folder, as two TVs.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nightingale_tv/data/app_storage.dart';
import 'package:nightingale_tv/account/account_build.dart';
import 'package:nightingale_tv/account/backend.dart';
import 'package:nightingale_tv/account/record_codec.dart';
import 'package:nightingale_tv/account/sync_api.dart';
import 'package:nightingale_tv/account/sync_engine.dart';
import 'package:nightingale_tv/account/sync_schema.dart';
import 'package:nightingale_tv/account/sync_state.dart';
import 'package:nightingale_tv/server/smb/smb_history.dart';
import 'package:nightingale_tv/server/smb/smb_library.dart';

import 'fake_household_backend.dart';

const _pid = 'mom0000000000001';

class _Host implements SyncHost {
  final reloads = <SyncApplied>[];
  final undo = <(RemoteUndo, String)>[];
  bool undoWorks = true;
  SyncFailure? signedOutWhy;

  @override
  Future<void> applied(SyncApplied what) async => reloads.add(what);

  @override
  Future<bool> saveUndoPoint(RemoteUndo why, {required String subject}) async {
    if (!undoWorks) return false;
    undo.add((why, subject));
    return true;
  }

  @override
  void signedOut(SyncFailure why) => signedOutWhy = why;
}

class _Device {
  _Device(this.name, this.dir, this.root, this.api, this.host, this.id);

  final String name;
  final Directory dir;
  final AppStorage root;
  final FakeHouseholdApi api;
  final _Host host;
  final String id;
  late SyncEngine engine;

  AppStorage get profile => AppStorage.existing(Directory('${dir.path}/profiles/$_pid'));

  Future<Object?> read(String name) => profile.readRaw(name);

  Future<void> write(String name, Object? data) async {
    await Directory('${dir.path}/profiles/$_pid').create(recursive: true);
    await profile.writeJson(name, data);
  }

  Future<SyncEngine> start({DateTime Function()? clock}) async {
    engine = SyncEngine(
        root: root, api: api, deviceId: id, householdId: 'fake-household', host: host, clock: clock, debounce: const Duration(hours: 1));
    await engine.load();
    return engine;
  }
}

void main() {
  late FakeHousehold household;
  final devices = <_Device>[];

  Future<_Device> device(String name, {DateTime Function()? clock}) async {
    final dir = await Directory.systemTemp.createTemp('acct_$name');
    final root = await AppStorage.at(dir);
    final id = '00000000-0000-4000-8000-00000000000${devices.length + 1}';
    final d = _Device(name, dir, root, FakeHouseholdApi(household), _Host(), id);
    await d.api.register(device: id, name: name, kind: 'tv');
    await root.writeJson(SyncSchema.profilesFile, [
      {'id': _pid, 'name': 'Mom', 'kind': 'adult', 'color': 1}
    ]);
    await d.start(clock: clock);
    devices.add(d);
    // Signing in sends the device's household first (D14).
    await d.engine.uploadAll();
    return d;
  }

  setUp(() {
    household = FakeHousehold();
    AppStorage.onWritten = (s, n, data) {
      for (final d in devices) {
        d.engine.written(s, n, data);
      }
    };
  });

  tearDown(() async {
    AppStorage.onWritten = null;
    for (final d in devices) {
      await d.engine.close();
      await AppStorage.flushAll();
      await d.dir.delete(recursive: true);
    }
    devices.clear();
  });

  Map<String, Object?> channel(String id, int number, String name, [Map<String, Object?> extra = const {}]) =>
      {'id': id, 'number': number, 'name': name, 'playlist': <String>[], ...extra};

  String nameOf(Object? channels, String id) =>
      '${(channels! as List).cast<Map>().firstWhere((c) => c['id'] == id)['name']}';

  group('watching writes (4.4)', () {
    test('a write queues its changes, and a sync write queues nothing', () async {
      final a = await device('living');
      a.api.offline = true;
      await a.write(SyncSchema.channelsFile, [channel('user:7', 7, 'News')]);
      await a.engine.syncNow();
      expect(a.engine.outbox.changes.map((c) => c.id), contains(recordId(SyncSchema.channel, '$_pid/user:7')));
      final before = a.engine.outbox.length;
      await a.profile.writeJson(SyncSchema.blocksFile, [
        {'id': 'b1', 'title': 'x'}
      ], fromSync: true);
      await a.engine.syncNow();
      expect(a.engine.outbox.length, before, reason: 'a sync write is never sent back');
    });

    test('the outbox survives a restart and is sent after it', () async {
      final a = await device('living');
      a.api.offline = true;
      await a.write(SyncSchema.channelsFile, [channel('user:7', 7, 'News')]);
      await a.engine.syncNow();
      await a.engine.close();
      a.api.offline = false;
      await a.start();
      expect(a.engine.outbox.isEmpty, isFalse, reason: 'read back from outbox.json');
      await a.engine.syncNow();
      expect(a.engine.outbox.isEmpty, isTrue);
      expect(household.live[recordId(SyncSchema.channel, '$_pid/user:7')], isNotNull);
    });
  });

  group('push, pull and apply (4.5)', () {
    test('renaming a channel shows on the other device, which reloads in place', () async {
      final a = await device('living'), b = await device('bedroom');
      await a.write(SyncSchema.channelsFile, [channel('user:7', 7, 'News')]);
      await a.engine.syncNow();
      await b.engine.syncNow();
      expect(nameOf(await b.read(SyncSchema.channelsFile), 'user:7'), 'News');
      await a.write(SyncSchema.channelsFile, [channel('user:7', 7, 'Headlines')]);
      await a.engine.syncNow();
      await b.engine.syncNow();
      expect(nameOf(await b.read(SyncSchema.channelsFile), 'user:7'), 'Headlines');
      expect(b.host.reloads.last.files[_pid], contains(SyncSchema.channelsFile), reason: 'AppState.reloadSynced is asked');
      expect(b.engine.outbox.isEmpty, isTrue, reason: 'what was pulled isn\'t sent back');
    });

    test("the audio preferences (audio-tracks D6) reach the other device, field by field", () async {
      final a = await device('living'), b = await device('bedroom');
      await b.write(SyncSchema.settingsFile, {
        'playback': {'captions': true},
      });
      await b.engine.syncNow();
      await a.engine.syncNow();
      final mine = (await a.read(SyncSchema.settingsFile) as Map? ?? const {}).cast<String, Object?>();
      await a.write(SyncSchema.settingsFile, {
        ...mine,
        'playback': {...(mine['playback'] as Map? ?? const {}).cast<String, Object?>(), 'audioLanguage': 'spa', 'audioDescription': true},
      });
      await a.engine.syncNow();
      await b.engine.syncNow();
      final playback = ((await b.read(SyncSchema.settingsFile) as Map)['playback'] as Map).cast<String, Object?>();
      expect(playback['audioLanguage'], 'spa');
      expect(playback['audioDescription'], true);
      expect(playback['captions'], true, reason: "the other fields stay");
      expect(b.host.reloads.last.files[_pid], contains(SyncSchema.settingsFile));
    });

    test('offline edits are sent after a restart and reconnect, and the newer one wins', () async {
      final a = await device('living'), b = await device('bedroom');
      await a.write(SyncSchema.channelsFile, [channel('user:1', 1, 'One'), channel('user:2', 2, 'Two')]);
      await a.engine.syncNow();
      await b.engine.syncNow();
      a.api.offline = true;
      await a.write(SyncSchema.channelsFile, [channel('user:1', 1, 'Uno'), channel('user:2', 2, 'Dos')]);
      await a.engine.syncNow();
      await a.engine.close();
      a.api.offline = false;
      await a.start();
      await a.engine.syncNow();
      await b.engine.syncNow();
      final ch = await b.read(SyncSchema.channelsFile);
      expect([nameOf(ch, 'user:1'), nameOf(ch, 'user:2')], ['Uno', 'Dos']);
    });

    test('back-off while unreachable: 5 s doubling to a minute, reset once through', () async {
      final a = await device('living');
      await a.engine.connect();
      a.api.offline = true;
      final waits = <Duration>[];
      for (var i = 0; i < 6; i++) {
        waits.add(a.engine.backoff);
        await a.engine.syncNow();
      }
      expect(waits, [
        const Duration(seconds: 5), const Duration(seconds: 10), const Duration(seconds: 20), //
        const Duration(seconds: 40), const Duration(minutes: 1), const Duration(minutes: 1),
      ]);
      expect(a.engine.status.value.phase, SyncPhase.unreachable);
      a.api.offline = false;
      await a.engine.syncNow();
      expect(a.engine.backoff, const Duration(seconds: 5));
      expect(a.engine.status.value.phase, SyncPhase.idle);
      await a.engine.disconnect();
    });

    test('a TV off for a week catches up 20 edits', () async {
      final a = await device('living'), b = await device('bedroom');
      await a.write(SyncSchema.channelsFile, [for (var i = 1; i <= 20; i++) channel('user:$i', i, 'Ch $i')]);
      await a.engine.syncNow();
      await b.engine.syncNow();
      for (var i = 1; i <= 20; i++) {
        final list = [for (var j = 1; j <= 20; j++) channel('user:$j', j, j <= i ? 'Edited $j' : 'Ch $j')];
        await a.write(SyncSchema.channelsFile, list);
        await a.engine.syncNow();
      }
      await b.engine.syncNow();
      final ch = await b.read(SyncSchema.channelsFile);
      for (var i = 1; i <= 20; i++) {
        expect(nameOf(ch, 'user:$i'), 'Edited $i');
      }
    });

    test('a device away past the 90-day purge fetches everything, and deleted channels go', () async {
      var now = DateTime.utc(2026, 1, 1);
      household.clock = () => now;
      final a = await device('living', clock: () => now), b = await device('bedroom', clock: () => now);
      await a.write(SyncSchema.channelsFile, [channel('user:1', 1, 'Keep'), channel('user:2', 2, 'Gone')]);
      await a.engine.syncNow();
      await b.engine.syncNow();
      // A deletes one, and the TV stays off for 120 days; the marker is purged.
      await a.write(SyncSchema.channelsFile, [channel('user:1', 1, 'Keep'), channel('user:3', 3, 'New')]);
      await a.engine.syncNow();
      now = now.add(const Duration(days: 120));
      household.purge(const Duration(days: 90));
      // A newer change so B's cursor is behind the purge.
      await a.write(SyncSchema.channelsFile, [channel('user:1', 1, 'Kept'), channel('user:3', 3, 'New')]);
      await a.engine.syncNow();
      expect(household.purgedSeq, greaterThan(b.engine.state.cursor));
      await b.engine.syncNow();
      final ch = (await b.read(SyncSchema.channelsFile))! as List;
      expect(ch.map((c) => (c as Map)['id']), unorderedEquals(['user:1', 'user:3']));
      expect(nameOf(ch, 'user:1'), 'Kept');
    });
  });

  test('deleting a profile deletes everything it had on the backend', () async {
    final a = await device('living');
    await a.write(SyncSchema.channelsFile, [channel('user:1', 1, 'One')]);
    await a.write(SyncSchema.settingsFile, {'installId': 'x', 'logoMode': 'always'});
    await a.engine.syncNow();
    expect(household.live.keys.where((k) => k.contains(_pid)), isNotEmpty);
    await a.root.writeJson(SyncSchema.profilesFile, const <Object?>[]);
    await Directory('${a.dir.path}/profiles/$_pid').delete(recursive: true);
    await a.engine.syncNow();
    expect(household.live.keys.where((k) => k.contains(_pid)), isEmpty);
  });

  test('after a restore, the whole folder is compared and the difference sent', () async {
    final a = await device('living');
    await a.write(SyncSchema.channelsFile, [channel('user:1', 1, 'Before')]);
    await a.engine.syncNow();
    // A restore swaps the files in without writing them through AppStorage.
    File('${a.dir.path}/profiles/$_pid/channels.json').writeAsStringSync(jsonEncode([channel('user:1', 1, 'Restored'), channel('user:2', 2, 'Back')]));
    await a.engine.resyncAll();
    expect((household.live[recordId(SyncSchema.channel, '$_pid/user:1')]! as Map)['name'], 'Restored');
    expect(household.live[recordId(SyncSchema.channel, '$_pid/user:2')], isNotNull);
  });

  group('merge rules (4.6)', () {
    test('two new channels on 20 from two offline TVs: the first made keeps 20, the other is 21 everywhere', () async {
      var now = DateTime.utc(2026, 1, 1, 10);
      household.clock = () => now;
      final a = await device('living', clock: () => now), b = await device('bedroom', clock: () => now);
      await a.write(SyncSchema.channelsFile, [channel('user:a', 20, 'A')]);
      await a.engine.syncNow();
      now = now.add(const Duration(minutes: 1));
      await b.write(SyncSchema.channelsFile, [channel('user:b', 20, 'B')]);
      await b.engine.syncNow();
      // Both catch up, move, and send the same move.
      await a.engine.syncNow();
      await b.engine.syncNow();
      await a.engine.syncNow();
      for (final d in [a, b]) {
        final ch = (await d.read(SyncSchema.channelsFile))! as List;
        final numbers = {for (final c in ch.cast<Map>()) c['id']: c['number']};
        expect(numbers, {'user:a': 20, 'user:b': 21}, reason: d.name);
      }
    });

    test('the same generated channel made on two TVs is one channel', () async {
      final a = await device('living'), b = await device('bedroom');
      final show = channel('show:cheers', 12, 'Cheers', {'auto': true});
      await a.write(SyncSchema.channelsFile, [show]);
      await b.write(SyncSchema.channelsFile, [show]);
      await a.engine.syncNow();
      await b.engine.syncNow();
      await a.engine.syncNow();
      expect(household.live.keys.where((k) => k.startsWith('channel|')), [recordId(SyncSchema.channel, '$_pid/show:cheers')]);
      expect(((await a.read(SyncSchema.channelsFile))! as List), hasLength(1));
    });

    test('Continue watching is shared, newest first, and kept to 20', () async {
      final a = await device('living'), b = await device('bedroom');
      Map<String, Object?> mark(String id, int minute, int pos) =>
          {'id': id, 'pos': pos, 'len': 3600000, 'at': DateTime.utc(2026, 1, 1, 10, minute).toIso8601String()};
      await a.write(SyncSchema.settingsFile, {'installId': 'a', 'onDemandHistory': [for (var i = 0; i < 20; i++) mark('old$i', i, 0)]});
      await a.engine.syncNow();
      await b.write(SyncSchema.settingsFile, {'installId': 'b'});
      await b.engine.syncNow();
      // Mom stops a movie at 42:10 in the living room.
      await a.write(SyncSchema.settingsFile, {
        'installId': 'a',
        'onDemandHistory': [mark('movie', 59, 2530000), for (var i = 0; i < 20; i++) mark('old$i', i, 0)],
      });
      await a.engine.syncNow();
      await b.engine.syncNow();
      await a.engine.syncNow();
      final marks = ((await b.read(SyncSchema.settingsFile))! as Map)['onDemandHistory'] as List;
      expect((marks.first as Map)['id'], 'movie');
      expect((marks.first as Map)['pos'], 2530000);
      expect(marks, hasLength(20), reason: 'the oldest went');
      expect(((await b.read(SyncSchema.settingsFile))! as Map)['installId'], 'b', reason: 'per device');
    });

    test('watch history (lineup-rewrite D8): a movie watched on one TV is counted on the other, the newer time kept',
        () async {
      final a = await device('living'), b = await device('bedroom');
      await a.write(SyncSchema.watchHistoryFile, {
        'seen': {
          'movie-1': {'at': '2026-12-03T21:45:00.000Z'},
          'ep-7': {'at': '2026-12-01T20:00:00.000Z', 'show': 'show a|2001'},
        },
      });
      // The bedroom TV watched episode 7 again later.
      await b.write(SyncSchema.watchHistoryFile, {
        'seen': {
          'ep-7': {'at': '2026-12-04T08:00:00.000Z', 'show': 'show a|2001'},
        },
      });
      await a.engine.syncNow();
      await b.engine.syncNow();
      await a.engine.syncNow();
      for (final d in [a, b]) {
        expect(await d.read(SyncSchema.watchHistoryFile), {
          'seen': {
            'movie-1': {'at': '2026-12-03T21:45:00.000Z'},
            'ep-7': {'at': '2026-12-04T08:00:00.000Z', 'show': 'show a|2001'},
          },
        }, reason: d.name);
      }
      expect(b.host.reloads.any((r) => r.files[_pid]?.contains(SyncSchema.watchHistoryFile) ?? false), isTrue,
          reason: 'the app reads it again (and reorders nothing for it)');
    });

    test('a read-only share watched once on each TV counts 2 on both', () async {
      final a = await device('living'), b = await device('bedroom');
      final file = '${smbIdOf('smb-1')}.json';
      const key = 'e|cheers|1|1';
      for (final d in [a, b]) {
        await d.write('smb_history/$file', {
          'mine': {key: [1, 1000, 0, 1000]},
          'place': 'readOnly',
        });
        await d.engine.syncNow();
      }
      await a.engine.syncNow();
      for (final d in [a, b]) {
        final h = SmbHistory(d.profile, serverId: 'smb-1', deviceFileId: 'x');
        await h.load();
        expect(h.playsOf(key), 2, reason: d.name);
      }
    });
  });

  group('undo points for changes from other devices (4.7)', () {
    test('a remote profile delete, a lineup reset and 6 channel removals each save one first', () async {
      final a = await device('server'), b = await device('living');
      await a.write(SyncSchema.channelsFile, [for (var i = 1; i <= 8; i++) channel('user:$i', i, 'Ch $i')]);
      await a.write(SyncSchema.settingsFile, {'installId': 'a'});
      await a.engine.syncNow();
      await b.engine.syncNow();
      b.engine.knowDevices([SyncDevice(id: '00000000-0000-4000-8000-000000000001', name: 'Docker server', kind: 'server', lastSeen: _epoch)]);

      await a.write(SyncSchema.channelsFile, [for (var i = 1; i <= 2; i++) channel('user:$i', i, 'Ch $i')]);
      await a.engine.syncNow();
      await b.engine.syncNow();
      expect(b.host.undo.last, (RemoteUndo.channelsRemoved, 'Docker server'));

      await a.write(SyncSchema.settingsFile, {'installId': 'a', SyncSchema.lineupResetAt: '2026-11-29T10:00:00Z'});
      await a.engine.syncNow();
      await b.engine.syncNow();
      expect(b.host.undo.last, (RemoteUndo.lineupReset, 'Mom'));

      await a.root.writeJson(SyncSchema.profilesFile, const <Object?>[]);
      await a.engine.syncNow();
      await b.engine.syncNow();
      expect(b.host.undo.last, (RemoteUndo.profileDeleted, 'Mom'));
      expect(b.host.reloads.last.deletedProfiles, {_pid});
    });

    test('a batch that can\'t save its undo point waits, and applies at the next catch-up', () async {
      final a = await device('server'), b = await device('living');
      await a.write(SyncSchema.channelsFile, [for (var i = 1; i <= 8; i++) channel('user:$i', i, 'Ch $i')]);
      await a.engine.syncNow();
      await b.engine.syncNow();
      final cursor = b.engine.state.cursor;
      await a.write(SyncSchema.channelsFile, const <Object?>[]);
      await a.engine.syncNow();
      b.host.undoWorks = false; // the disk is full
      await b.engine.syncNow();
      expect(((await b.read(SyncSchema.channelsFile))! as List), hasLength(8), reason: 'not applied');
      expect(b.engine.state.cursor, cursor, reason: 'the cursor didn\'t move');
      expect(b.engine.status.value.phase, SyncPhase.waitingForUndo);
      b.host.undoWorks = true;
      await b.engine.syncNow();
      expect(((await b.read(SyncSchema.channelsFile))! as List), isEmpty);
    });
  });

  group('files (4.9)', () {
    test('a logo and a picked Live TV file reach the other device; a 40 MB guide stays', () async {
      final a = await device('living'), b = await device('bedroom');
      final logo = Uint8List.fromList(List.generate(2048, (i) => i % 251));
      await File('${a.dir.path}/logos/0123456789abcdef.png').writeAsBytes(logo);
      final live = Directory('${a.dir.path}/profiles/$_pid/live_files')..createSync(recursive: true);
      File('${live.path}/src1-playlist.m3u').writeAsStringSync('#EXTM3U\n');
      final guide = File('${live.path}/src1-guide.xml');
      await guide.writeAsBytes(Uint8List(40 * 1024 * 1024));
      a.engine.filesChanged();
      await a.engine.syncNow();
      await b.engine.syncNow();
      expect(File('${b.dir.path}/logos/0123456789abcdef.png').readAsBytesSync(), logo);
      expect(File('${b.dir.path}/profiles/$_pid/live_files/src1-playlist.m3u').readAsStringSync(), '#EXTM3U\n');
      expect(File('${b.dir.path}/profiles/$_pid/live_files/src1-guide.xml').existsSync(), isFalse,
          reason: 'over 5 MB: the other device asks for it');
      expect(household.files.keys, contains(sha256.convert(logo).toString()));
    });
  });

  group('limits, removed devices, old schemas (4.10)', () {
    test('a full household keeps the change and says which limit, then sends it once there is room', () async {
      final a = await device('living');
      household.maxRecords = 1;
      await a.write(SyncSchema.channelsFile, [channel('user:1', 1, 'One'), channel('user:2', 2, 'Two')]);
      await a.engine.syncNow();
      expect(a.engine.status.value.phase, SyncPhase.full);
      expect(a.engine.status.value.full, SyncFailure.limitRecords);
      expect(a.engine.outbox.length, 2, reason: 'kept');
      household.maxRecords = 100;
      await a.engine.syncNow();
      expect(a.engine.outbox.isEmpty, isTrue);
      expect(a.engine.status.value.phase, SyncPhase.idle);
    });

    test('too many files: logos and files', () async {
      final a = await device('living');
      household.maxFiles = 0;
      await File('${a.dir.path}/logos/0123456789abcdef.png').writeAsBytes([1, 2, 3]);
      a.engine.filesChanged();
      await a.engine.syncNow();
      expect(a.engine.status.value.full, SyncFailure.limitFiles);
      expect(File('${a.dir.path}/logos/0123456789abcdef.png').existsSync(), isTrue, reason: 'works on this device');
    });

    test('a removed device signs out and keeps its setup', () async {
      final a = await device('living'), b = await device('old tv');
      await b.write(SyncSchema.channelsFile, [channel('user:1', 1, 'Mine')]);
      await b.engine.syncNow();
      await a.api.removeDevice(a.id, b.id);
      await b.write(SyncSchema.channelsFile, [channel('user:1', 1, 'Edit')]);
      await b.engine.syncNow();
      expect(b.host.signedOutWhy, SyncFailure.deviceRemoved);
      expect(nameOf(await b.read(SyncSchema.channelsFile), 'user:1'), 'Edit', reason: 'its setup stays');
      final calls = household.calls.length;
      await b.engine.syncNow();
      expect(household.calls.length, calls, reason: 'no more requests');
    });

    test('an old schema stops syncing: "needs updating" for the official and own backends', () async {
      final client = MockClient((r) async => http.Response('0', 200));
      expect(await AccountBackend.check('https://x.example', 'sb_publishable_x', client: client), BackendProblem.needsUpdate);
      final a = await device('living');
      a.api.offline = false;
      final old = _OldSchemaApi(household);
      final engine = SyncEngine(root: a.root, api: old, deviceId: a.id, householdId: 'fake-household', host: a.host);
      await engine.load();
      await engine.syncNow();
      expect(engine.status.value.phase, SyncPhase.needsUpdate);
      await engine.close();
    });
  });

  group('checking a backend (4.1)', () {
    test('secret keys are refused before any request', () async {
      var asked = 0;
      final client = MockClient((r) async {
        asked++;
        return http.Response('1', 200);
      });
      final jwt = [
        base64Url.encode(utf8.encode('{"alg":"HS256"}')),
        base64Url.encode(utf8.encode('{"role":"service_role"}')),
        'sig',
      ].join('.');
      expect(await AccountBackend.check('https://x.example', 'sb_secret_abc', client: client), BackendProblem.secretKey);
      expect(await AccountBackend.check('https://x.example', jwt, client: client), BackendProblem.secretKey);
      expect(asked, 0);
    });

    test('a project without the tables, a wrong address, and a working one', () async {
      Future<BackendProblem?> answer(int status, String body) =>
          AccountBackend.check('https://x.example', 'sb_publishable_x', client: MockClient((r) async => http.Response(body, status)));
      expect(await answer(404, '{"code":"PGRST202","message":"Could not find the function"}'), BackendProblem.notSetUp);
      expect(await answer(200, '<html>parked domain</html>'), BackendProblem.unreachable);
      expect(await answer(200, '2'), isNull);
      expect(await answer(200, '1'), BackendProblem.needsUpdate, reason: 'an older schema');
      expect(
          await AccountBackend.check('https://x.example', 'k',
              client: MockClient((r) async => throw const SocketException('no route'))),
          BackendProblem.unreachable);
      expect(await AccountBackend.check('not an address at all', 'k'), BackendProblem.unreachable);
    });

    test('the build\'s backend: only release builds with a sharing.env, never server mode', () {
      BackendConfig? of({bool release = true, bool server = false, String url = 'https://b.example', String key = 'k'}) =>
          AccountBackend.buildBackendFor(release: release, serverMode: server, url: url, key: key);
      expect(of(), const BackendConfig(url: 'https://b.example', key: 'k', own: false), reason: 'official or source release');
      expect(of(release: false), isNull, reason: 'debug and profile builds');
      expect(of(url: '', key: ''), isNull, reason: 'a release from a fresh clone, no sharing.env');
      expect(of(server: true), isNull, reason: 'server mode, even with the official sharing.env');
    });

    test('which backend each build uses', () async {
      final dir = await Directory.systemTemp.createTemp('acct_backend');
      addTearDown(() => dir.delete(recursive: true));
      final root = await AppStorage.at(dir);
      addTearDown(() => AccountBackend.debugBuildBackend = null);
      // A debug build, or server mode, has none: the user's own is asked for.
      AccountBackend.debugBuildBackend = () => null;
      expect(await AccountBackend.resolve(root, AccountBuild.own), isNull);
      // An official release has the build's.
      const build = BackendConfig(url: 'https://build.example', key: 'k', own: false);
      AccountBackend.debugBuildBackend = () => build;
      expect(await AccountBackend.resolve(root, AccountBuild.official), build);
      // A fork's own sharing.env only fills in the fields of an own build.
      expect(AccountBackend.isOfficial(build), isFalse, reason: 'a fork\'s own sharing.env');
      expect(await AccountBackend.resolve(root, AccountBuild.own), isNull);
      expect(AccountBackend.prefill, build);
      // The user's own wins, and is kept on this device only.
      await AccountBackend.keepOwn(root, const BackendConfig(url: 'mine.supabase.co/', key: ' pk ', own: true));
      final own = (await AccountBackend.resolve(root, AccountBuild.official))!;
      expect([own.url, own.key, own.own], ['https://mine.supabase.co', 'pk', true]);
      expect(own.address, 'mine.supabase.co');
    });
  });

  test('state hashes are stable whatever the key order', () {
    expect(hashOf({'a': 1, 'b': [2, {'d': 3, 'c': 4}]}), hashOf({'b': [2, {'c': 4, 'd': 3}], 'a': 1}));
  });
}

final _epoch = DateTime.utc(2026);

/// A backend whose functions are older than this app needs.
class _OldSchemaApi extends FakeHouseholdApi {
  _OldSchemaApi(super.household);

  @override
  Future<DateTime> now() async => throw const SyncException(SyncFailure.needsUpdate);

  @override
  Future<PushResult> push(String device, List<SyncChange> changes) async => throw const SyncException(SyncFailure.needsUpdate);

  @override
  Future<PullPage> pull(String device, int since, {int limit = 1000}) async =>
      throw const SyncException(SyncFailure.needsUpdate);
}

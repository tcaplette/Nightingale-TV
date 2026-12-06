// Account in the app (2026-11-29-household-sync tasks 4.5, 4.7, 4.8, 4.11): real
// households (Household, AppState) on the fake backend.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/backup/backup_archive.dart';
import 'package:nightingale_tv/backup/backup_restorer.dart';
import 'package:nightingale_tv/backup/undo_label.dart';
import 'package:nightingale_tv/data/app_storage.dart';
import 'package:nightingale_tv/account/backend.dart';
import 'package:nightingale_tv/account/account.dart';
import 'package:nightingale_tv/account/sync_schema.dart';
import 'package:nightingale_tv/playback/tuner.dart';
import 'package:nightingale_tv/profiles/profile.dart';

import '../backup_fixtures.dart';
import '../fake_playback.dart';
import '../fixtures.dart';
import 'fake_household_backend.dart';

const _backend = BackendConfig(url: 'https://fake.example', key: 'k', own: true);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeHousehold backend;
  final dirs = <Directory>[];
  final syncs = <Account>[];
  final library = fakeLibrary(shows: {'Alpha': 20, 'Beta': 20});

  setUp(() {
    backend = FakeHousehold();
    AccountBackend.debugBuildBackend = () => _backend;
  });

  tearDown(() async {
    for (final s in syncs) {
      await s.engine?.close();
      final h = s.household;
      await h.app?.close();
      s.dispose();
    }
    syncs.clear();
    AppStorage.onWritten = null;
    AccountBackend.debugBuildBackend = null;
    await AppStorage.flushAll();
    for (final d in dirs) {
      // Server mode stays connected: a last write can still land while the
      // folder goes, on a busy machine. Tried again for up to 2 s.
      for (var i = 0; await d.exists(); i++) {
        try {
          await d.delete(recursive: true);
        } on FileSystemException {
          if (i >= 20) rethrow;
          await Future<void>.delayed(const Duration(milliseconds: 100));
        }
      }
    }
    dirs.clear();
  });

  /// A device: its own data folder with [profiles] (none: a new install),
  /// its household started, and Account loaded (signed out).
  Future<Account> device(List<Profile> profiles, {bool serverMode = false}) async {
    final dir = await Directory.systemTemp.createTemp('acct_app');
    dirs.add(dir);
    if (profiles.isNotEmpty) await writeHousehold(dir, profiles, library);
    final h = await openHousehold(dir);
    // The server uses only its own backend (D18).
    // The household's own Supabase (an own build, or the server, D1).
    await AccountBackend.keepOwn(h.root, BackendConfig(url: _backend.url, key: _backend.key, own: true));
    final apis = <FakeHouseholdApi>[];
    final s = Account(household: h, serverMode: serverMode, apiFor: (b, store) {
      final api = FakeHouseholdApi(backend);
      apis.add(api);
      return api;
    });
    h.account = s;
    await s.load();
    syncs.add(s);
    return s;
  }

  /// [s]'s engine reports writes (one device at a time in these tests).
  void watching(Account s) => AppStorage.onWritten = s.engine!.written;

  Future<List<String>> profileNames(Account s) async => [for (final p in s.household.profiles) p.name];

  group('joining (4.8)', () {
    test('the account\'s first sign-in uploads this household', () async {
      final a = await device(momAndKids());
      expect(a.stage, AccountStage.signedOut);
      await a.signedInForTest('sam@example.org');
      expect(a.stage, AccountStage.signedIn);
      final live = backend.live;
      expect(live.keys.where((k) => k.startsWith('profile|')), hasLength(2));
      expect(live.keys.any((k) => k.startsWith('channel|mom0000000000001/')), isTrue);
    });

    test('a new device takes the account\'s household without asking, and no undo point is saved', () async {
      final a = await device(momAndKids());
      await a.signedInForTest('sam@example.org');
      final b = await device(const []);
      await b.signedInForTest('sam@example.org');
      expect(b.stage, AccountStage.signedIn);
      expect(await profileNames(b), ['Mom', 'Kids']);
      expect(await b.household.backups!.store.undo(), isNull);
      final hint = await (await b.household.storageFor(b.household.profiles.first)).readRaw(SyncSchema.signInHintFile);
      expect(hint, isA<Map>(), reason: 'Mom\'s sign-in screen names her server and user');
    });

    test('a device with its own setup is asked; Use the household from your account saves "Undo joining the household"',
        () async {
      final a = await device(momAndKids());
      await a.signedInForTest('sam@example.org');
      final tv = await device([Profile(id: 'test000000000003', name: 'Test')]);
      await tv.signedInForTest('sam@example.org');
      expect(tv.stage, AccountStage.choosingJoin);
      expect(tv.joinChoice!.accountProfiles, unorderedEquals(['Mom', 'Kids']));
      expect(tv.joinChoice!.localProfiles, ['Test']);
      await tv.joinUseAccount();
      expect(await profileNames(tv), ['Mom', 'Kids']);
      final undo = (await tv.household.backups!.store.undo())!;
      expect(undo.reason, BackupReason.beforeJoining);
      expect(undoLabel(undo.reason, undo.archive.subject), 'Undo joining the household');
      // Undoing it brings Test back, signed out of Account.
      await BackupRestorer(tv.household).restore(await File(undo.file.path).readAsBytes());
      expect(await profileNames(tv), ['Test']);
      expect(tv.stage, AccountStage.signedOut);
      expect(await tv.store.read(), isNull);
    });

    test('Replace it with this TV\'s setup: the other devices end up with only Test', () async {
      final a = await device(momAndKids());
      await a.signedInForTest('sam@example.org');
      final tv = await device([Profile(id: 'test000000000003', name: 'Test')]);
      await tv.signedInForTest('sam@example.org');
      await tv.joinReplace();
      expect((await tv.household.backups!.store.undo())!.reason, BackupReason.beforeJoining);
      await a.syncNow();
      expect(await profileNames(a), ['Test']);
      expect((await a.household.backups!.store.undo())!.reason, BackupReason.beforeDelete,
          reason: 'the deletes from the other device saved an undo point first');
    });
  });

  group('in place (4.5)', () {
    test('a rename on one device shows in the other\'s open profile; what\'s playing keeps its program', () async {
      final a = await device(momAndKids());
      await a.signedInForTest('sam@example.org');
      final b = await device(const []);
      await b.signedInForTest('sam@example.org');
      final mom = b.household.profiles.first;
      // Mom signs in to her server on B and scans it (a profile that arrives
      // by sync asks to sign in on each device).
      final aMom = await a.household.storageFor(a.household.profiles.first);
      final bMom = await b.household.storageFor(mom);
      for (final f in ['session.json', 'library.json']) {
        await File(aMom.pathOf(f)).copy(bMom.pathOf(f));
      }
      await b.household.select(mom);
      final app = b.household.app!..client = FakeClient([]);
      final tuner = Tuner(app, player: FakePlayer([]))
        ..prefetch = false
        ..preload = false;
      addTearDown(tuner.dispose);
      final ch = app.channels.firstWhere((c) => !c.isLive && !c.isMusic);
      await tuner.tune(ch);
      final playing = tuner.segment?.item?.id;

      // A renames the channel and changes its playlist.
      final aStorage = await a.household.storageFor(a.household.profiles.first);
      final channels = (await aStorage.readRaw(SyncSchema.channelsFile))! as List;
      final edited = [
        for (final c in channels.cast<Map<String, Object?>>())
          c['id'] == ch.id ? {...c, 'name': 'Renamed', 'playlist': [...(c['playlist']! as List).reversed]} : c,
      ];
      watching(a);
      await aStorage.writeJson(SyncSchema.channelsFile, edited);
      await a.engine!.syncNow();
      watching(b);
      await b.syncNow();

      expect(app.channels.firstWhere((c) => c.id == ch.id).name, 'Renamed', reason: 'no restart');
      expect(tuner.segment?.item?.id, playing, reason: 'the program on screen keeps playing');
      await tuner.retune();
      expect(app.scheduleFor(app.channels.firstWhere((c) => c.id == ch.id)), isNotNull);
      await tuner.stop();
    });
  });

  test('undo labels for changes from other devices (4.7)', () {
    expect(undoLabel(BackupReason.beforeJoining, null), 'Undo joining the household');
    expect(undoLabel(BackupReason.beforeRemoteChanges, 'Living room'), 'Undo changes from Living room');
    expect(undoLabel(BackupReason.beforeDelete, 'Kids'), 'Undo deleting Kids');
    expect(undoLabel(BackupReason.beforeReset, null), 'Undo lineup reset');
  });

  group('lifecycle and traffic (4.11)', () {
    test('signed out: nothing exists, and no request is ever made', () async {
      final a = await device(momAndKids());
      expect(a.engine, isNull);
      expect(AppStorage.onWritten, isNull);
      final s = await a.household.storageFor(a.household.profiles.first);
      await s.writeJson(SyncSchema.channelsFile, const <Object?>[]);
      await a.resumed();
      await a.paused();
      expect(backend.calls, isEmpty);
    });

    test('in the background and asleep: no connection, nothing scheduled, nothing sent; waking catches up', () async {
      final a = await device(momAndKids());
      await a.signedInForTest('sam@example.org');
      await a.resumed();
      watching(a);
      await a.paused();
      expect(a.engine!.connected, isFalse);
      final calls = backend.calls.length;
      final s = await a.household.storageFor(a.household.profiles.first);
      await s.writeJson(SyncSchema.channelsFile, const <Object?>[]);
      expect(a.engine!.hasTimers, isFalse, reason: 'nothing will run while hidden');
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(backend.calls.length, calls, reason: 'no request in the background');

      // Back in front, then asleep for the night.
      await a.resumed();
      expect(a.engine!.outbox.isEmpty, isTrue, reason: 'the change waiting was sent on waking');
      a.asleep = true;
      await Future<void>.delayed(const Duration(milliseconds: 50));
      final night = backend.calls.length;
      expect(a.engine!.connected, isFalse);
      expect(a.engine!.hasTimers, isFalse, reason: '8 hours asleep would send nothing');
      a.asleep = false;
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(backend.calls.length, greaterThan(night), reason: 'it catches up when it wakes');
    });

    test('server mode stays connected in the background', () async {
      final s = await device(momAndKids(), serverMode: true);
      await s.signedInForTest('admin@example.org');
      await s.paused();
      expect(s.engine!.connected, isTrue);
    });
  });

  group('the files kept before the rename (account D8)', () {
    /// A device signed in before the rename: its files in `household_sync/`.
    Future<Directory> signedInBefore(String folder, {bool serverMode = false}) async {
      final a = await device(momAndKids(), serverMode: serverMode);
      await a.signedInForTest('sam@example.org');
      await a.syncNow();
      await Future<void>.delayed(const Duration(milliseconds: 100));
      // This device is put away before its folder is opened again.
      syncs.remove(a);
      await a.engine?.close();
      await a.household.app?.close();
      a.dispose();
      await AppStorage.flushAll();
      final root = a.household.root.root;
      final now = Directory('${root.path}/account');
      if (folder != 'account') await now.rename('${root.path}/$folder');
      return root;
    }

    Future<Account> reopen(Directory root, {bool serverMode = false}) async {
      final h = await openHousehold(root);
      final s = Account(household: h, serverMode: serverMode, apiFor: (b, store) => FakeHouseholdApi(backend));
      h.account = s;
      await s.load();
      syncs.add(s);
      return s;
    }

    for (final serverMode in [false, true]) {
      final where = serverMode ? 'server mode' : 'the app';
      test('$where: only the old folder: it becomes account/, and the device comes up signed in', () async {
        final root = await signedInBefore('household_sync', serverMode: serverMode);
        final s = await reopen(root, serverMode: serverMode);
        expect(Directory('${root.path}/household_sync').existsSync(), isFalse);
        expect(File('${root.path}/account/session.json').existsSync(), isTrue);
        expect(s.stage, AccountStage.signedIn);
        expect(s.email, 'sam@example.org');
      });
    }

    test('only the new folder: nothing moves', () async {
      final root = await signedInBefore('account');
      final s = await reopen(root);
      expect(Directory('${root.path}/household_sync').existsSync(), isFalse);
      expect(s.stage, AccountStage.signedIn);
    });

    test('both folders: account/ wins and the old one is deleted', () async {
      final root = await signedInBefore('account');
      final old = Directory('${root.path}/household_sync')..createSync();
      File('${old.path}/session.json').writeAsStringSync('{"session":"{}","userId":"old","email":"old@example.org"}');
      final s = await reopen(root);
      expect(old.existsSync(), isFalse);
      expect(s.email, 'sam@example.org');
      expect(s.stage, AccountStage.signedIn);
    });
  });
}

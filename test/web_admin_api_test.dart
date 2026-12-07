import 'account/fake_household_backend.dart';
import 'package:nightingale_tv/account/account.dart';
import 'package:nightingale_tv/account/backend.dart';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/playback/caption_style.dart';
import 'package:nightingale_tv/channels/schedule.dart';
import 'package:nightingale_tv/ondemand/on_demand_schedule.dart';
import 'package:nightingale_tv/app_state.dart';
import 'package:nightingale_tv/backup/backup_archive.dart';
import 'package:nightingale_tv/backup/backup_restorer.dart';
import 'package:nightingale_tv/backup/backup_scheduler.dart';
import 'package:nightingale_tv/backup/backup_store.dart';
import 'package:nightingale_tv/data/app_storage.dart';
import 'package:nightingale_tv/export/broadcast_art.dart';
import 'package:nightingale_tv/export/export_service.dart';
import 'package:nightingale_tv/export/export_streams.dart';
import 'package:nightingale_tv/export/hls_packager.dart';
import 'package:nightingale_tv/export/ssdp_responder.dart';
import 'package:nightingale_tv/profiles/household.dart';
import 'package:nightingale_tv/profiles/profile.dart';
import 'package:nightingale_tv/server/server_log.dart';
import 'package:nightingale_tv/setup/accounts.dart' hide Account;
import 'package:nightingale_tv/setup/api/routes.dart';
import 'package:nightingale_tv/setup/setup_server.dart';
import 'package:nightingale_tv/setup/web_files.dart';

import 'package:nightingale_tv/server/server_set.dart';
import 'package:nightingale_tv/server/sign_in_flow.dart';
import 'package:nightingale_tv/server/media_server.dart';
import 'package:nightingale_tv/server/youtube/google_sign_in.dart';
import 'package:nightingale_tv/server/youtube/youtube_api.dart';
import 'package:nightingale_tv/server/youtube/youtube_client_config.dart';

import '../integration_test/fake_google.dart';
import '../integration_test/fake_jellyfin.dart';
import 'backup_fixtures.dart';
import 'fixtures.dart';
import 'hls_fakes.dart';
import 'setup_client.dart';

/// The web admin's API beyond docker-server-core (docker-web-admin groups
/// 2–4): accounts over HTTP, access rules, PINs, revisions and borrowed
/// profile states.
void main() {
  late Directory dir;
  late Household household;
  late Accounts accounts;
  late SetupServer setup;
  late Client admin;
  final clients = <Client>[];
  final iterations = Accounts.iterations;
  final log = <String>[];

  setUpAll(() => Accounts.iterations = 1000);
  tearDownAll(() => Accounts.iterations = iterations);

  setUp(() async {
    BackupArchive.useIsolate = false;
    log.clear();
    ServerLog.output = log.add;
    dir = await Directory.systemTemp.createTemp('nightingale_tv_web_admin');
    household = Household(await AppStorage.at(dir), runAnalysis: false, serverMode: true);
    household.backups = BackupScheduler(household, BackupStore(Directory('${dir.path}/backups')));
    accounts = await Accounts.load(dir);
    setup = SetupServer(household, accounts, port: 0, web: WebFiles(Directory('${dir.path}/no_web')));
    await setup.start();
    await household.start();
    admin = Client(setup.boundPort!);
    clients.add(admin);
  });

  tearDown(() async {
    for (final c in clients) {
      c.close();
    }
    clients.clear();
    await setup.stop();
    for (final p in household.profiles) {
      final app = household.appFor(p.id);
      for (var i = 0; app != null && i < 200 && app.phase == AppPhase.starting; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    }
    await household.closeAll();
    accounts.close();
    await dir.delete(recursive: true);
    BackupArchive.useIsolate = true;
    ServerLog.reset();
  });

  Client newClient() => Client(setup.boundPort!)..let(clients.add);

  /// "sam", the first admin, signed in on [admin].
  Future<void> firstAdmin() async {
    final r = await admin.post('/api/v1/password', {'token': accounts.setupToken, 'name': 'sam', 'password': 'correct horse'});
    expect(r.status, 200, reason: '${r.json}');
  }

  /// Mom (PIN 2222), Dad (PIN 1111), Kim (PIN 3333) and the kid Ava, with
  /// "sam" signed in.
  Future<Map<String, Profile>> family() async {
    await firstAdmin();
    final mom = household.profiles.single
      ..name = 'Mom'
      ..setPin('2222');
    await household.saveProfile(mom);
    final dad = household.newProfile()
      ..name = 'Dad'
      ..setPin('1111');
    await household.saveProfile(dad);
    final kim = household.newProfile()
      ..name = 'Kim'
      ..setPin('3333');
    await household.saveProfile(kim);
    final ava = household.newProfile()
      ..name = 'Ava'
      ..kind = ProfileKind.kid;
    await household.saveProfile(ava);
    return {'mom': mom, 'dad': dad, 'kim': kim, 'ava': ava};
  }

  /// A user account [name] with [profiles], signed in on a new client.
  Future<Client> user(String name, Set<String> profiles) async {
    await accounts.addUser(name: name, role: Role.user, password: '$name password', profiles: profiles);
    final c = newClient();
    final r = await c.post('/api/v1/session', {'name': name, 'password': '$name password'});
    expect(r.status, 200, reason: '${r.json}');
    return c;
  }

  group('start fresh after a restart', () {
    test("a server restarted before it was set up still uses the install's empty profile", () async {
      await firstAdmin();
      final empty = household.profiles.single.id;
      await household.closeAll();
      household = Household(await AppStorage.at(dir), runAnalysis: false, serverMode: true);
      household.backups = BackupScheduler(household, BackupStore(Directory('${dir.path}/backups')));
      await setup.stop();
      setup = SetupServer(household, accounts, port: 0, web: WebFiles(Directory('${dir.path}/no_web')));
      await setup.start();
      await household.start();
      admin.close();
      admin = Client(setup.boundPort!);
      clients.add(admin);
      await admin.post('/api/v1/session', {'name': 'sam', 'password': 'correct horse'});
      final r = await admin.post('/api/v1/profiles', {'name': 'Home'});
      expect(r.status, 200, reason: '${r.json}');
      expect(household.profiles.map((p) => (p.id, p.name)), [(empty, 'Home')]);
    });
  });

  group('first run and reset over HTTP (2.3)', () {
    test('first start: without the token only health and sign-in answer', () async {
      expect((await admin.get('/health')).status, 200);
      expect((await admin.get('/api/v1/auth')).json, {'password': false, 'signedIn': false});
      for (final path in ['/api/v1/status', '/api/v1/profiles', '/api/v1/me', '/api/v1/users']) {
        expect((await admin.get(path)).status, 401, reason: path);
      }
      final withToken = await admin.get('/api/v1/auth?token=${accounts.setupToken}');
      expect((withToken.json! as Map)['setup'], 'first');
      final page = await admin.get('/setup?token=${accounts.setupToken}');
      expect(page.status, 200);
    });

    test('setting up: "sam" is an admin and signed in, and the token stops working', () async {
      final token = accounts.setupToken!;
      final r = await admin.post('/api/v1/password', {'token': token, 'name': 'sam', 'password': 'correct horse'});
      expect(r.status, 200);
      final me = (await admin.get('/api/v1/me')).json! as Map;
      expect(me['name'], 'sam');
      expect(me['role'], 'admin');
      final again = await newClient().post('/api/v1/password', {'token': token, 'name': 'eve', 'password': 'evil password'});
      expect(again.status, 403);
      expect((again.json! as Map)['error'], Accounts.setupLinkText);
      expect(accounts.users().map((a) => a.name), ['sam']);
    });

    test('forgotten password: a reset link sets a chosen admin\'s password and keeps everyone else', () async {
      final f = await family();
      final kim = await user('kim', {f['kim']!.id});
      accounts.close();
      accounts = await Accounts.load(dir, reset: true);
      await setup.stop();
      setup = SetupServer(household, accounts, port: 0, web: WebFiles(Directory('${dir.path}/no_web')));
      await setup.start();
      final browser = newClient();
      expect((await Client(setup.boundPort!).get('/api/v1/me')).status, 401);
      final auth = (await browser.get('/api/v1/auth?token=${accounts.setupToken}')).json! as Map;
      expect(auth['setup'], 'reset');
      final sam = (auth['admins']! as List).single as Map;
      expect(sam['name'], 'sam');
      final noToken = (await browser.get('/api/v1/auth')).json! as Map;
      expect(noToken.containsKey('admins'), isFalse);
      final r = await browser.post('/api/v1/password', {'token': accounts.setupToken, 'user': sam['id'], 'password': 'new password'});
      expect(r.status, 200, reason: '${r.json}');
      expect(((await browser.get('/api/v1/me')).json! as Map)['name'], 'sam');
      kim.cookie = null;
      expect((await Client(setup.boundPort!).post('/api/v1/session', {'name': 'kim', 'password': 'kim password'})).status, 200);
      expect(accounts.byName('kim')!.profiles, {f['kim']!.id});
    });
  });

  group('roles and access (3.2)', () {
    test("another member's profile: 403 and nothing about it", () async {
      final f = await family();
      final kim = await user('kim', {f['kim']!.id});
      final dad = f['dad']!.id;
      final r = await kim.get('/api/v1/profiles/$dad');
      expect(r.status, 403);
      expect(r.json, {'error': SetupServer.notYoursText});
      final list = (await kim.get('/api/v1/profiles')).json! as List;
      expect(list.map((p) => (p as Map)['name']), ['Kim']);
      final status = (await kim.get('/api/v1/status')).json! as Map;
      expect((status['profiles']! as List).map((p) => (p as Map)['name']), ['Kim']);
    });

    test('export, users, backups and restore are admin-only', () async {
      final f = await family();
      final kim = await user('kim', {f['kim']!.id});
      for (final (method, path) in [
        ('GET', '/api/v1/users'),
        ('POST', '/api/v1/users'),
        ('GET', '/api/v1/backup'),
        ('POST', '/api/v1/restore'),
        ('POST', '/api/v1/profiles'),
        ('PUT', '/api/v1/profiles/${f['kim']!.id}/export'),
        ('DELETE', '/api/v1/profiles/${f['kim']!.id}'),
      ]) {
        final r = await kim.call(method, path, body: const {}, headers: {'If-Match': '"h1"'});
        expect(r.status, 403, reason: '$method $path');
      }
      expect(household.profiles, hasLength(4));
    });

    test('a user restoring a backup is refused and nothing changes', () async {
      final f = await family();
      final kim = await user('kim', {f['kim']!.id});
      final backup = await admin.get('/api/v1/backup');
      final r = await kim.call('POST', '/api/v1/restore', bytes: backup.bytes);
      expect(r.status, 403);
    });

    test('profile deleted: the account has no profiles left', () async {
      final f = await family();
      final kim = await user('kim', {f['kim']!.id});
      final r = await admin.edit('DELETE', '/api/v1/profiles/${f['kim']!.id}', revisionOf: '/api/v1/profiles');
      expect(r.status, 200, reason: '${r.json}');
      expect(accounts.byName('kim')!.profiles, isEmpty);
      expect((await kim.get('/api/v1/profiles')).json, isEmpty);
    });

    test('disabled: the next request is 401', () async {
      final f = await family();
      final kim = await user('kim', {f['kim']!.id});
      final kimId = accounts.byName('kim')!.id;
      final r = await admin.edit('PUT', '/api/v1/users/$kimId', body: {'disabled': true}, revisionOf: '/api/v1/users');
      expect(r.status, 200, reason: '${r.json}');
      expect((await kim.get('/api/v1/profiles')).status, 401);
      expect((await newClient().post('/api/v1/session', {'name': 'kim', 'password': 'kim password'})).status, 403);
    });
  });

  group('kid profiles and PINs (3.3)', () {
    test("kid profile settings: a user needs a grown-up's PIN, once; Mom's works", () async {
      final f = await family();
      final ava = f['ava']!.id;
      final c = await user('lee', {ava});
      final rename = {'name': 'Ava B'};
      final refused = await c.edit('PUT', '/api/v1/profiles/$ava', body: rename);
      expect(refused.status, 403);
      expect(refused.json, {'error': SetupServer.grownUpText, 'needs': 'grownUp'});
      expect((await c.post('/api/v1/profiles/$ava/unlock', {'grownUp': '9999'})).status, 403);
      final unlocked = await c.post('/api/v1/profiles/$ava/unlock', {'grownUp': '2222'});
      expect((unlocked.json! as Map)['grownUp'], isTrue);
      final saved = await c.edit('PUT', '/api/v1/profiles/$ava', body: rename);
      expect(saved.status, 200, reason: '${saved.json}');
      expect(household.profileById(ava)!.name, 'Ava B');
    });

    test("a user can't change Ava's rating, kind or PIN; an admin can, with no PIN asked", () async {
      final f = await family();
      final ava = f['ava']!.id;
      final c = await user('lee', {ava});
      await c.post('/api/v1/profiles/$ava/unlock', {'grownUp': '2222'});
      for (final change in [
        {'rating': KidRating.older.name},
        {'kind': 'adult'},
        {'pin': '1234'},
      ]) {
        final r = await c.edit('PUT', '/api/v1/profiles/$ava', body: change);
        expect(r.status, 403, reason: '$change');
      }
      expect(household.profileById(ava)!.rating, KidRating.kids);
      final r = await admin.edit('PUT', '/api/v1/profiles/$ava', body: {'rating': KidRating.older.name});
      expect(r.status, 200, reason: '${r.json}');
      expect(household.profileById(ava)!.rating, KidRating.older);
    });

    test('a user renames their own profile after its PIN', () async {
      final f = await family();
      final kim = f['kim']!.id;
      final c = await user('kim', {kim});
      expect((await c.edit('PUT', '/api/v1/profiles/$kim', body: {'name': 'Kimmy'}, revisionOf: '/api/v1/profiles')).status,
          403);
      await c.post('/api/v1/profiles/$kim/unlock', {'pin': '3333'});
      final r = await c.edit('PUT', '/api/v1/profiles/$kim', body: {'name': 'Kimmy', 'color': 3});
      expect(r.status, 200, reason: '${r.json}');
      expect((r.json! as Map).containsKey('pinHash'), isFalse);
      expect(household.profileById(kim)!.name, 'Kimmy');
      expect(household.profileById(kim)!.color, 3);
    });

    test('wrong PINs count toward the lockout', () async {
      final f = await family();
      final c = await user('kim', {f['kim']!.id});
      for (var i = 0; i < 5; i++) {
        expect((await c.post('/api/v1/profiles/${f['kim']!.id}/unlock', {'pin': '000$i'})).status, 403);
      }
      expect((await c.post('/api/v1/profiles/${f['kim']!.id}/unlock', {'pin': '3333'})).status, 429);
    });

    test('profile and settings lists say what is locked', () async {
      final f = await family();
      final c = await user('lee', {f['ava']!.id, f['kim']!.id});
      final list = {for (final p in (await c.get('/api/v1/profiles')).json! as List) (p as Map)['name']: p};
      expect(list['Kim']!['locked'], isTrue);
      expect(list['Ava']!['locked'], isFalse);
      expect(list['Ava']!['needsGrownUp'], isTrue);
      final adminList = (await admin.get('/api/v1/profiles')).json! as List;
      expect(adminList.every((p) => (p as Map)['locked'] == false && p['needsGrownUp'] == false), isTrue);
    });
  });

  group('every route (3.4)', () {
    /// Every file under [dir] but the account database, with its contents.
    Map<String, String> disk() => {
          for (final f in dir.listSync(recursive: true).whereType<File>())
            if (!f.path.contains('nightingale.db'))
              f.path: String.fromCharCodes(f.readAsBytesSync()),
        };

    test('each route refuses a user with no profiles and a user assigned only to another profile', () async {
      final f = await family();
      final dad = f['dad']!.id;
      final none = await user('nobody', {});
      final other = await user('kim', {f['kim']!.id});
      final anonymous = newClient();
      final samId = accounts.byName('sam')!.id;
      final before = disk();
      var checked = 0;
      for (final route in setup.routes.all) {
        final path = '/api/v1/${route.pattern.replaceAll('{id}', dad).replaceAll('{uid}', samId).replaceAllMapped(
              RegExp(r'\{[a-z]+\}'),
              (_) => 'x',
            )}';
        if (route.access == Access.public) continue;
        final noSession = await anonymous.call(route.method, path, body: const {}, headers: {'If-Match': '"h1"'});
        expect(noSession.status, 401, reason: 'no session: $route');
        // Routes any account may call, none of them about another profile.
        if (route.access == Access.signedIn && !route.pattern.contains('{id}')) continue;
        for (final (name, c) in [('no profiles', none), ('another profile', other)]) {
          final r = await c.call(route.method, path, body: const {}, headers: {'If-Match': '"h1"'});
          expect(r.status, 403, reason: '$name: $route');
        }
        checked++;
      }
      expect(checked, greaterThan(5));
      expect(disk(), before, reason: 'nothing changed on disk');
    });

    test('every route about a profile checks it', () {
      for (final route in setup.routes.all) {
        if (route.pattern.contains('{id}')) {
          expect(route.access, isNot(Access.public), reason: '$route');
          if (route.access == Access.signedIn) expect(route.pattern, 'profiles/{id}/unlock');
        }
      }
    });
  });

  group('revisions (4.1)', () {
    test('two browsers: the first save is kept, the second is refused with 409 and the latest', () async {
      final f = await family();
      final kim = f['kim']!.id;
      final other = newClient()..cookie = admin.cookie;
      final etag = await admin.etag('/api/v1/profiles/$kim');
      final first = await admin.call('PUT', '/api/v1/profiles/$kim', body: {'name': 'First'}, headers: {'If-Match': etag});
      expect(first.status, 200);
      expect(first.headers.value(HttpHeaders.etagHeader), isNot(etag));
      final second = await other.call('PUT', '/api/v1/profiles/$kim', body: {'name': 'Second'}, headers: {'If-Match': etag});
      expect(second.status, 409);
      expect((second.json! as Map)['error'], SetupServer.conflictText);
      expect(((second.json! as Map)['current'] as Map)['name'], 'First');
      expect(second.headers.value(HttpHeaders.etagHeader), first.headers.value(HttpHeaders.etagHeader));
      expect(household.profileById(kim)!.name, 'First');
    });

    test('a missing If-Match changes nothing (428)', () async {
      final f = await family();
      final r = await admin.call('PUT', '/api/v1/profiles/${f['kim']!.id}', body: {'name': 'Blind'});
      expect(r.status, 428);
      expect(household.profileById(f['kim']!.id)!.name, 'Kim');
    });
  });

  group('borrowed states (4.2)', () {
    test('a profile that isn\'t exported is loaded for requests and let go 10 minutes after the last', () async {
      final f = await family();
      var now = DateTime(2026, 10, 24, 12);
      setup.clock = () => now;
      final kim = f['kim']!.id;
      final r = await admin.post('/api/v1/profiles/$kim/sign-in', {'action': 'start'});
      expect(r.status, 200);
      await admin.post('/api/v1/profiles/$kim/sign-in', {'action': 'cancel'});
      expect(setup.isBorrowed(kim), isTrue);
      now = now.add(const Duration(minutes: 9));
      await setup.releaseIdle();
      expect(setup.isBorrowed(kim), isTrue);
      now = now.add(const Duration(minutes: 2));
      await setup.releaseIdle();
      expect(setup.isBorrowed(kim), isFalse);
    });
  });

  group('me and users (4.3)', () {
    test('adding a household member: Kim signs in and sees only the profile "Kim"', () async {
      final f = await family();
      final r = await admin.post('/api/v1/users',
          {'name': 'kim', 'role': 'user', 'password': 'kims password', 'profiles': [f['kim']!.id]});
      expect(r.status, 200, reason: '${r.json}');
      expect((r.json! as Map).containsKey('pw_hash'), isFalse);
      final kim = newClient();
      expect((await kim.post('/api/v1/session', {'name': 'kim', 'password': 'kims password'})).status, 200);
      expect(((await kim.get('/api/v1/profiles')).json! as List).map((p) => (p as Map)['name']), ['Kim']);
      final users = (await admin.get('/api/v1/users')).json! as List;
      expect(users.map((u) => (u as Map)['name']), ['kim', 'sam']);
    });

    test('password changed: that browser stays signed in, the others sign in again', () async {
      final f = await family();
      final one = await user('kim', {f['kim']!.id});
      final two = newClient();
      await two.post('/api/v1/session', {'name': 'kim', 'password': 'kim password'});
      final wrong = await one.call('PUT', '/api/v1/me/password', body: {'current': 'nope', 'password': 'new password'});
      expect(wrong.status, 403);
      final r = await one.call('PUT', '/api/v1/me/password', body: {'current': 'kim password', 'password': 'new password'});
      expect(r.status, 200, reason: '${r.json}');
      expect((await one.get('/api/v1/me')).status, 200);
      expect((await two.get('/api/v1/me')).status, 401);
    });

    test("the last admin can't make themselves a user", () async {
      await firstAdmin();
      final samId = accounts.byName('sam')!.id;
      final r = await admin.edit('PUT', '/api/v1/users/$samId', body: {'role': 'user'});
      expect(r.status, 409);
      expect((r.json! as Map)['error'], Accounts.lastAdminText);
      expect(accounts.byName('sam')!.isAdmin, isTrue);
    });
  });

  group('accounts in backups (5.1–5.3, 2.5)', () {
    test('looking inside a server backup: both accounts with roles and profiles, no hash, salt or session', () async {
      final f = await family();
      final kim = await user('kim', {f['kim']!.id});
      final download = await admin.get('/api/v1/backup');
      expect(download.status, 200);
      final text = utf8.decode(BackupArchive.gunzip(download.bytes));
      final json = jsonDecode(text) as Map<String, Object?>;
      final users = ((json['server']! as Map)['users']! as List).cast<Map<String, Object?>>();
      expect(users, [
        {'name': 'kim', 'role': 'user', 'disabled': false, 'profiles': [f['kim']!.id]},
        {'name': 'sam', 'role': 'admin', 'disabled': false, 'profiles': <String>[]},
      ]);
      for (final row in accounts.db.db.select('SELECT pw_hash, pw_salt, id FROM users')) {
        expect(text, isNot(contains(row['pw_hash'] as String)));
        expect(text, isNot(contains(row['pw_salt'] as String)));
        expect(text, isNot(contains(row['id'] as String)));
      }
      for (final row in accounts.db.db.select('SELECT hash FROM sessions')) {
        expect(text, isNot(contains(row['hash'] as String)));
      }
      expect(text, isNot(contains(kim.cookie!)));
      for (final name in BackupArchive.neverBackedUp) {
        expect(text, isNot(contains(name)));
      }
    });

    test('adding a user counts as a change for the automatic backup', () async {
      await family();
      final first = await household.backups!.build(BackupReason.daily);
      await accounts.addUser(name: 'kim', role: Role.user, password: 'kims password');
      final second = await household.backups!.build(BackupReason.daily);
      expect(second.fingerprint, isNot(first.fingerprint));
    });

    test('moving to a new server: the restoring admin stays one; the others are added needing a password', () async {
      final f = await family();
      await user('kim', {f['kim']!.id});
      final backup = (await admin.get('/api/v1/backup')).bytes;

      final dir2 = await Directory.systemTemp.createTemp('nightingale_tv_web_admin_2');
      final household2 = Household(await AppStorage.at(dir2), runAnalysis: false, serverMode: true);
      household2.backups = BackupScheduler(household2, BackupStore(Directory('${dir2.path}/backups')));
      final accounts2 = await Accounts.load(dir2);
      final setup2 = SetupServer(household2, accounts2, port: 0, web: WebFiles(Directory('${dir2.path}/no_web')));
      await setup2.start();
      await household2.start();
      final lee = Client(setup2.boundPort!);
      addTearDown(() async {
        lee.close();
        await setup2.stop();
        await household2.closeAll();
        accounts2.close();
        await dir2.delete(recursive: true);
      });
      await lee.post('/api/v1/password', {'token': accounts2.setupToken, 'name': 'lee', 'password': 'lees password'});
      final upload = await lee.call('POST', '/api/v1/restore', bytes: backup);
      expect(upload.status, 200, reason: '${upload.json}');
      final restored = await lee.post('/api/v1/restore/${(upload.json! as Map)['id']}/confirm');
      expect(restored.status, 200, reason: '${restored.json}');

      final users = {for (final u in (await lee.get('/api/v1/users')).json! as List) (u as Map)['name']: u};
      expect(users.keys, containsAll(['lee', 'sam', 'kim']));
      expect((users['lee']!['role'], users['lee']!['needsPassword']), ('admin', false));
      expect((users['sam']!['role'], users['sam']!['needsPassword']), ('admin', true));
      expect((users['kim']!['role'], users['kim']!['needsPassword']), ('user', true));
      expect(users['kim']!['profiles'], [f['kim']!.id]);
      final kim = Client(setup2.boundPort!);
      addTearDown(kim.close);
      expect((await kim.post('/api/v1/session', {'name': 'kim', 'password': 'kim password'})).status, 403);
      final set = await lee.edit('PUT', '/api/v1/users/${users['kim']!['id']}/password',
          body: {'password': 'new kim pass'}, revisionOf: '/api/v1/users');
      expect(set.status, 200, reason: '${set.json}');
      expect((await kim.post('/api/v1/session', {'name': 'kim', 'password': 'new kim pass'})).status, 200);
      expect(((await kim.get('/api/v1/profiles')).json! as List).map((p) => (p as Map)['name']), ['Kim']);
    });

    test('a TV backup restored on the server leaves the accounts, dropping profiles that are gone', () async {
      final f = await family();
      await user('kim', {f['kim']!.id});
      // A TV's backup: no accounts, and no "Kim".
      final tv = await Directory.systemTemp.createTemp('nightingale_tv_pc');
      addTearDown(() => tv.delete(recursive: true));
      final h = Household(await AppStorage.at(tv), runAnalysis: false);
      await h.start();
      h.leave();
      await h.saveProfile(h.profiles.single..name = 'Living room');
      final built = await BackupArchive.build(tv, reason: BackupReason.manual, device: 'pc');
      await h.closeAll();
      expect(BackupArchive.decode(built.bytes).server, isNull);
      final upload = await admin.call('POST', '/api/v1/restore', bytes: built.bytes);
      final r = await admin.post('/api/v1/restore/${(upload.json! as Map)['id']}/confirm');
      expect(r.status, 200, reason: '${r.json}');
      expect(accounts.users().map((a) => a.name), ['kim', 'sam']);
      expect(accounts.byName('kim')!.profiles, isEmpty);
      expect(accounts.byName('sam')!.isAdmin, isTrue);
    });

    test('the TV app ignores the accounts: a server backup restores on Linux as before', () async {
      final f = await family();
      await user('kim', {f['kim']!.id});
      final backup = (await admin.get('/api/v1/backup')).bytes;
      final pc = await Directory.systemTemp.createTemp('nightingale_tv_pc');
      addTearDown(() => pc.delete(recursive: true));
      final h = Household(await AppStorage.at(pc), runAnalysis: false);
      await h.start();
      await BackupRestorer(h).restore(backup);
      expect(h.profiles.map((p) => p.name), ['Mom', 'Dad', 'Kim', 'Ava']);
      expect(File('${pc.path}/nightingale.db').existsSync(), isFalse);
      final again = await BackupArchive.build(pc, reason: BackupReason.manual, device: 'pc');
      expect(BackupArchive.decode(again.bytes).server, isNull, reason: 'the TV never writes accounts');
      await h.closeAll();
    });
  });
  group('YouTube on the server (docker-youtube 2.1, 2.2)', () {
    late FakeGoogle google;
    final mom = momAndKids().first;
    const ownBody = {'clientId': 'own-client', 'clientSecret': 'own-client-secret'};

    setUp(() async {
      google = await FakeGoogle.start();
      GoogleEndpoints.override = GoogleEndpoints(oauth: google.url, api: google.url);
      GoogleClient.ownOnlyOverride = true;
      for (var i = 0; i < 45; i++) {
        final id = 'UC${i.toString().padLeft(2, '0')}';
        google.channels[id] = FakeChannel(id, 'Channel ${i.toString().padLeft(2, '0')}',
            videos: [FakeVideo('v${i}a', length: const Duration(minutes: 10)), FakeVideo('v${i}b', length: const Duration(minutes: 12))]);
      }
      google.accounts['mom'] = FakeAccount('mom', title: 'Mom Cooks', subscriptions: [for (var i = 44; i >= 0; i--) 'UC${i.toString().padLeft(2, '0')}']);
      // Mom, signed in to a Jellyfin server, on a server-mode household.
      for (final c in clients) {
        c.close();
      }
      clients.clear();
      await setup.stop();
      await household.closeAll();
      accounts.close();
      await dir.delete(recursive: true);
      dir = await Directory.systemTemp.createTemp('nightingale_tv_web_admin_yt');
      await writeHousehold(dir, [mom], fakeLibrary());
      household = Household(await AppStorage.at(dir), runAnalysis: false, serverMode: true);
      household.backups = BackupScheduler(household, BackupStore(Directory('${dir.path}/backups')));
      accounts = await Accounts.load(dir);
      setup = SetupServer(household, accounts,
          port: 0,
          web: WebFiles(Directory('${dir.path}/no_web')),
          youTubeSignInFlow: (app, again) =>
              SignInFlow(app, adding: again == null && app.session != null, againKey: again)
                ..googleDelay = (_) => Future<void>.delayed(const Duration(milliseconds: 5)));
      await setup.start();
      await household.start();
      admin = Client(setup.boundPort!);
      clients.add(admin);
      await firstAdmin();
    });

    tearDown(() async {
      final app = household.appFor(mom.id) ?? await household.appForSetup(mom.id);
      for (var i = 0; app != null && i < 500 && app.refreshing; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      await google.close();
      GoogleEndpoints.override = null;
      GoogleClient.ownOnlyOverride = null;
    });

    String base() => '/api/v1/profiles/${mom.id}';

    Future<void> idle(AppState app) async {
      for (var i = 0; i < 1500 && app.refreshing; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    }

    /// Every file under the data folder but the encrypted secrets.
    String everyFile() => [
          for (final f in dir.listSync(recursive: true).whereType<File>())
            if (!f.path.endsWith('smb_secrets.json') && !f.path.endsWith('smb_key')) latin1.decode(f.readAsBytesSync())
        ].join('\n');

    /// Starts a sign-in with the own client and approves it as Mom: the
    /// server's key once the long wait says done.
    Future<({String run, String key, Map done})> signIn({bool keepColorStep = false}) async {
      final start = await admin.post('${base()}/youtube/start', ownBody);
      expect(start.status, 200, reason: '${start.json}');
      final run = (start.json! as Map)['run'] as String;
      google.approveAs = 'mom';
      final done = (await admin.get('${base()}/youtube/start/$run?code=${(start.json! as Map)['userCode']}')).json! as Map;
      expect(done['state'], 'done', reason: '$done');
      // Closed on the colour step: the server keeps its suggestion.
      if (!keepColorStep && done['color'] != null) await admin.call('DELETE', '${base()}/youtube/start/$run');
      return (run: run, key: done['serverKey'] as String, done: done);
    }

    test('a sign-in without a client is refused, and nothing goes to Google', () async {
      for (final body in [const <String, Object?>{}, {'clientId': 'own-client'}, {'clientId': ' ', 'clientSecret': 'x'}]) {
        final r = await admin.post('${base()}/youtube/start', body);
        expect(r.status, 400);
        expect(r.json, {'error': 'Server mode uses your own Google client.'});
      }
      expect(google.requests, isEmpty);
    });

    test('server mode: the code never offers Use my own Google client, and its route is refused', () async {
      final start = (await admin.post('${base()}/youtube/start', ownBody)).json! as Map;
      expect(start['ownClientOffered'], isFalse);
      final r = await admin.post('${base()}/youtube/start/${start['run']}/own-client', const <String, Object?>{});
      expect(r.status, 409);
      await admin.call('DELETE', '${base()}/youtube/start/${start['run']}');
    });

    test('with Nightingale TV\'s client (outside server mode): its code offers the own client, which stops the wait, '
        'and the own client then adds YouTube (youtube-unverified-signin 2.3)', () async {
      GoogleClient.ownOnlyOverride = false;
      GoogleClient.sharedOverride = const GoogleClient(id: 'shared-client', secret: 'shared-client-secret');
      addTearDown(() => GoogleClient.sharedOverride = null);
      final shared = (await admin.post('${base()}/youtube/start', const <String, Object?>{})).json! as Map;
      expect(shared['ownClientOffered'], isTrue);
      final own = await admin.post('${base()}/youtube/start/${shared['run']}/own-client', const <String, Object?>{});
      expect(own.status, 200, reason: '${own.json}');
      expect(own.json, {'state': 'client'});
      expect((await admin.get('${base()}/youtube/start/${shared['run']}')).status, 404, reason: 'no longer waited for');
      // Back: a new code from Nightingale TV's client.
      final again = (await admin.post('${base()}/youtube/start', const <String, Object?>{})).json! as Map;
      expect(again['userCode'], isNot(shared['userCode']));
      expect(again['ownClientOffered'], isTrue);
      // Use this client: the own client's code offers nothing more, and adds YouTube with it.
      final start = (await admin.post('${base()}/youtube/start', ownBody)).json! as Map;
      expect(start['ownClientOffered'], isFalse);
      google.approveAs = 'mom';
      final done = (await admin.get('${base()}/youtube/start/${start['run']}?code=${start['userCode']}')).json! as Map;
      expect(done['state'], 'done', reason: '$done');
      final app = (household.appFor(mom.id) ?? await household.appForSetup(mom.id))!;
      final yt = app.servers.byKey(done['serverKey'] as String)!;
      expect(yt.kind, ServerKind.youtube);
      expect(yt.session!.clientId, 'own-client');
      if (done['color'] != null) await admin.call('DELETE', '${base()}/youtube/start/${start['run']}');
    });

    test('a Desktop client is refused with Google\'s reason', () async {
      final r = await admin.post('${base()}/youtube/start', {'clientId': 'desktop-client', 'clientSecret': 'desktop-secret'});
      expect(r.status, 400);
      expect((r.json! as Map)['error'], "Google didn't accept this client. It must be of the type TVs and Limited Input devices.");
    });

    test('start gives the code; an expired code is replaced; cancel ends the wait', () async {
      google.codeLife = const Duration(milliseconds: 1);
      final start = (await admin.post('${base()}/youtube/start', ownBody)).json! as Map;
      expect(start['userCode'], isNotEmpty);
      expect(start['verificationUrl'], 'https://www.google.com/device');
      expect(DateTime.parse(start['expiresAt'] as String).isUtc, isTrue);
      google.codeLife = const Duration(minutes: 30);
      final expired = (await admin.get('${base()}/youtube/start/${start['run']}?code=${start['userCode']}')).json! as Map;
      expect(expired['state'], 'expired');
      expect(expired['userCode'], isNot(start['userCode']));
      expect((await admin.get('${base()}/youtube/start/nope?code=x')).status, 404);
      final cancelled = await admin.call('DELETE', '${base()}/youtube/start/${start['run']}');
      expect(cancelled.json, {'state': 'cancelled'});
      expect((await admin.get('${base()}/youtube/start/${start['run']}')).status, 404);
    });

    test('Deny on Google\'s page: the wait says cancelled', () async {
      final start = (await admin.post('${base()}/youtube/start', ownBody)).json! as Map;
      google.deny = true;
      final r = (await admin.get('${base()}/youtube/start/${start['run']}?code=${start['userCode']}')).json! as Map;
      expect(r['state'], 'cancelled');
      expect(r['error'], 'Sign-in was cancelled');
    });

    test('sign-in, 40 picks (no limit), the colour, a refresh on the own client, and what\'s on now; no secret anywhere',
        () async {
      final bodies = <String>[];
      final signedIn = await signIn(keepColorStep: true);
      final key = signedIn.key;
      expect(key, isNot('main'));
      final app = (await household.appForSetup(mom.id))!;
      expect(app.servers.byKey(key)!.session!.clientId, 'own-client');
      // The Servers page says it as the TV does: YouTube, on the user's own client.
      final listed = (((await admin.get('${base()}/servers')).json! as Map)['servers'] as List).cast<Map>();
      expect(listed.firstWhere((s) => s['key'] == key), allOf(containsPair('kindLabel', 'YouTube'), containsPair('googleClient', 'own')));
      expect(listed.firstWhere((s) => s['key'] == 'main').containsKey('googleClient'), isFalse);
      if (app.guideColorsOn) {
        expect((signedIn.done['color'] as Map)['key'], key);
        final c = await admin.post('${base()}/youtube/start/${signedIn.run}/color', {'name': 'wine'});
        expect(c.status, 200, reason: '${c.json}');
        expect(app.serverColors[key]!.name, 'wine');
      }
      final subs = await admin.get('${base()}/servers/$key/youtube/channels');
      bodies.add(utf8.decode(subs.bytes));
      final list = ((subs.json! as Map)['subscriptions'] as List).cast<Map>();
      expect(list, hasLength(45));
      expect(list.first['title'], 'Channel 00');
      expect(list.every((s) => s['checked'] == false), isTrue);
      final picks = [for (final s in list.take(40)) s['id']];
      final put = await admin.edit('PUT', '${base()}/servers/$key/youtube/channels',
          body: {'ids': picks}, revisionOf: '${base()}/logo');
      bodies.add(utf8.decode(put.bytes));
      expect(put.status, 200, reason: '${put.json}');
      expect((put.json! as Map)['channels'], hasLength(40));
      expect(app.youTubeChannels, hasLength(40));
      // The refresh the picks start fetches the videos on the own client.
      for (var i = 0; i < 1500 && (app.refreshing || app.library.youtubeVideos.isEmpty); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(app.library.youtubeVideos, isNotEmpty);
      final watch = await admin.get('${base()}/watch/channels');
      bodies.add(utf8.decode(watch.bytes));
      final channels = [for (final c in ((watch.json! as Map)['channels'] as List).cast<Map>()) if (c['kind'] == 'youtube') c];
      expect(channels, hasLength(40));
      final first = channels.firstWhere((c) => c['now'] != null);
      final now = await admin.get('${base()}/youtube/${first['id']}/now');
      bodies.add(utf8.decode(now.bytes));
      final on = now.json! as Map;
      expect(on['videoId'], matches(RegExp(r'^v\d+[ab]$')));
      expect(on['offsetSeconds'], isA<int>());
      expect(on['next'], isA<Map>());
      // Unchecking two: the rest stay.
      final again = await admin.edit('PUT', '${base()}/servers/$key/youtube/channels',
          body: {'ids': picks.skip(2).toList()}, revisionOf: '${base()}/logo');
      expect(((again.json! as Map)['channels'] as List), hasLength(38));
      // No refresh token or client secret in any answer, file or log line.
      final tokens = google.refreshTokens.keys.toList();
      expect(tokens, isNotEmpty);
      final everything = [...bodies, everyFile(), log.join('\n')].join('\n');
      for (final secret in [...tokens, 'own-client-secret']) {
        expect(everything, isNot(contains(secret)), reason: secret);
      }
      expect(File('${dir.path}/profiles/${mom.id}/smb_secrets.json').existsSync(), isTrue);
      expect(File('${dir.path}/profiles/${mom.id}/servers.json').readAsStringSync(), contains('"clientId":"own-client"'));
    });

    test("what's on now: the offset is how long ago the scheduled video started", () async {
      final signedIn = await signIn();
      final app = (await household.appForSetup(mom.id))!;
      await app.setYouTubePicks(signedIn.key, [const YouTubeSubscription(channelId: 'UC00', title: 'Channel 00')]);
      for (var i = 0; i < 1500 && (app.refreshing || app.library.youtubeVideos.isEmpty); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      final ch = app.youTubeChannels.single;
      final on = app.scheduleFor(ch)!.playbackAt(DateTime.now());
      final videoStart = on.start.subtract(on.itemFrom);
      setup.clock = () => videoStart.add(const Duration(seconds: 125));
      // Within the first video (10 or 12 minutes long), 125 s in.
      final r = (await admin.get('${base()}/youtube/${ch.id}/now')).json! as Map;
      expect(r['offsetSeconds'], 125);
      expect(r['videoId'], ServerSet.rawId(on.item!.sourceId));
      expect(DateTime.parse(r['endsAt'] as String), on.end.toUtc());
      expect((r['next'] as Map)['videoId'], isNot(r['videoId']));
      // Reported ended: the next one, from its start.
      final next = (await admin.get('${base()}/youtube/${ch.id}/now?ended=${r['videoId']}')).json! as Map;
      expect(next['videoId'], (r['next'] as Map)['videoId']);
    });

    test('a new client on the YouTube server signs it in again under the same key', () async {
      final signedIn = await signIn();
      final start = await admin.post('${base()}/servers/${signedIn.key}/youtube/client', ownBody);
      expect(start.status, 200, reason: '${start.json}');
      final run = (start.json! as Map)['run'];
      final done = (await admin.get('${base()}/youtube/start/$run?code=${(start.json! as Map)['userCode']}')).json! as Map;
      expect(done, containsPair('serverKey', signedIn.key));
      expect((await admin.post('${base()}/servers/main/youtube/client', ownBody)).status, 400);
      expect((await admin.post('${base()}/servers/s9/youtube/client', ownBody)).status, 404);
    });

    test("a restored YouTube server needs sign-in: Watch says so, and Sign in again asks for the own client", () async {
      final signedIn = await signIn();
      final app = (await household.appForSetup(mom.id))!;
      await idle(app);
      // Google ended the grant (as a restore's server does without a token).
      google.revokeAccount('mom');
      await app.youtube.serverOf(signedIn.key)!.checkSession().catchError((_) {});
      await app.refreshLibrary(background: true).catchError((_) {});
      for (var i = 0; i < 200 && app.servers.byKey(signedIn.key)!.state != ServerState.needsSignIn; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(app.servers.byKey(signedIn.key)!.state, ServerState.needsSignIn);
      final notes = ((await admin.get('${base()}/watch/channels')).json! as Map)['notes'] as List;
      expect(notes.single, containsPair('kind', 'signIn'));
      final picker = await admin.get('${base()}/servers/${signedIn.key}/youtube/channels');
      expect(picker.status, 409);
      expect((picker.json! as Map)['needs'], 'signIn');
      // The TV's own sign-in step for it opens the client form here.
      final step = (await admin.post('${base()}/servers/${signedIn.key}/sign-in', {'action': 'start'})).json! as Map;
      expect(step['stage'], 'youtubeClient');
    });

    test('the daily limit: the picker and Watch say so', () async {
      final signedIn = await signIn();
      google.quotaExceeded = true;
      final r = await admin.get('${base()}/servers/${signedIn.key}/youtube/channels');
      expect(r.status, 429);
      expect((r.json! as Map)['error'], "YouTube's daily limit is reached.");
      expect((r.json! as Map)['until'], isA<String>());
      final notes = ((await admin.get('${base()}/watch/channels')).json! as Map)['notes'] as List;
      expect(notes.single, containsPair('kind', 'dailyLimit'));
    });

    test("a kid profile's YouTube setup needs a grown-up's PIN", () async {
      final ava = household.newProfile()
        ..name = 'Ava'
        ..kind = ProfileKind.kid;
      await household.saveProfile(ava);
      final c = await user('lee', {ava.id});
      final r = await c.post('/api/v1/profiles/${ava.id}/youtube/start', ownBody);
      expect(r.status, 403);
      expect((r.json! as Map)['needs'], 'grownUp');
    });
  });

  // Watching in the browser (docker-web-player 1.3): a profile signed in to
  // a fake Jellyfin with captions, export streams fed by fakes, and the
  // HLS remux played by the test.
  group('watching (docker-web-player)', () {
    late FakeJellyfin jellyfin;
    late String id;
    late AppState app;
    late List<FakeFeed> feeds;
    late List<FakeRemux> remuxes;
    final schedules = <ProgramSchedule>[];
    var limit = 2;
    final bodies = <String>[];

    setUp(() async {
      jellyfin = await FakeJellyfin.start(
          fakeItems(shows: const {'Alpha': 10, 'Beta': 10, 'Gamma': 10, 'Delta': 10}, movies: 12))
        ..subtitles = true;
      await firstAdmin();
      id = household.profiles.single.id;
      final base = '/api/v1/profiles/$id/sign-in';
      await admin.post(base, {'action': 'start'});
      await admin.post(base, {'action': 'connect', 'address': jellyfin.url});
      await admin.post(base, {'action': 'choosePassword'});
      final step = (await admin.post(base, {'action': 'password', 'user': 'howard', 'password': FakeJellyfin.password}))
          .json! as Map;
      expect(step['finished'], isTrue, reason: '$step');
      app = (await household.appForSetup(id))!;
      for (var i = 0; i < 500 && (app.phase != AppPhase.ready || app.channels.length < 2); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(app.channels.length, greaterThan(1));
      feeds = [];
      remuxes = [];
      schedules.clear();
      limit = 2;
      bodies.clear();
      final export = household.export = ExportService(household,
          ssdp: () => SsdpResponder()..sendOverride = (_, _, _) {}, art: BroadcastArt(Directory('${dir.path}/cache')));
      // Streams in use: one per channel at live, one per viewer behind it,
      // until its packager lets go of it.
      final open = <String, FakeFeed>{};
      export.hls = HlsStreams(
        root: Directory('${dir.path}/hls'),
        open: (app, profileId, channel, {Duration behind = Duration.zero, String? viewer, ProgramSchedule? schedule}) async {
          final key = behind > Duration.zero || schedule != null ? '${channel.id}/$viewer' : channel.id;
          if (schedule != null) schedules.add(schedule);
          open.removeWhere((_, f) => f.sinks.isEmpty);
          if (open[key] case final running?) return running;
          if (open.length >= limit) throw const StreamsFullException();
          final f = open[key] = FakeFeed(DateTime.now().subtract(behind), behind: behind);
          feeds.add(f);
          return f;
        },
        start: (exe, args) async {
          final p = FakeRemux(args);
          remuxes.add(p);
          p.write(0, 2);
          return p;
        },
      );
    });

    tearDown(() async {
      await household.export?.stop();
      await jellyfin.close();
    });

    String w() => '/api/v1/profiles/$id/watch';

    /// A GET, keeping what came back for the token search.
    Future<Answer> fetch(Client c, String path) async {
      final r = await c.get(path);
      bodies.add('${r.headers} ${utf8.decode(r.bytes, allowMalformed: true)}');
      return r;
    }

    Future<Map> start(Client c, String channelId) async {
      final r = await c.post('${w()}/${Uri.encodeComponent(channelId)}/session');
      bodies.add('${r.headers} ${utf8.decode(r.bytes, allowMalformed: true)}');
      expect(r.status, 200, reason: '${r.json}');
      return r.json! as Map;
    }

    test('the list has every channel in guide order, its kind, what\'s on, and the tabs', () async {
      final list = (await fetch(admin, '${w()}/channels')).json! as Map;
      final channels = (list['channels'] as List).cast<Map>();
      expect([for (final c in channels) c['id']], [for (final c in app.channels) c.id]);
      expect(channels.every((c) => c['kind'] == 'stream'), isTrue);
      expect(channels.first['now'], isA<Map>());
      expect((channels.first['now'] as Map)['title'], isNotEmpty);
      expect(channels.first['next'], isA<Map>());
      final tabs = (list['tabs'] as List).cast<Map>();
      expect(tabs.first['id'], 'all');
      expect(tabs.first['channels'], [for (final c in app.channels) c.id]);
    });

    test('a session: playlist with schedule times, segments, now with captions, and the caption file', () async {
      final ch = app.channels.first;
      final s = await start(admin, ch.id);
      expect(s['behind'], 0);
      expect(s['timeshift'], isTrue);
      expect(s['playlist'], '${w()}/${s['session']}/s0/index.m3u8');
      final list = await fetch(admin, s['playlist'] as String);
      expect(list.status, 200);
      expect(list.headers.value('content-type'), 'application/vnd.apple.mpegurl');
      expect(list.headers.value('cache-control'), 'no-cache');
      final text = utf8.decode(list.bytes);
      expect(RegExp('#EXT-X-PROGRAM-DATE-TIME').allMatches(text), hasLength(3));
      final seg = await fetch(admin, '${w()}/${s['session']}/s0/seg-1.ts');
      expect(seg.status, 200);
      expect(seg.headers.value('content-type'), 'video/mp2t');
      expect(seg.headers.value('cache-control'), 'max-age=60');
      expect((await admin.get('${w()}/${s['session']}/s0/index.m3u8x')).status, 404);
      expect((await admin.get('${w()}/${s['session']}/s9/index.m3u8')).status, 404, reason: 'an old stream');
      // What's on, with its tracks: the PGS one isn't for the browser.
      final now = (await fetch(admin, '${w()}/${s['session']}/now')).json! as Map;
      final program = now['program'] as Map;
      expect(program['title'], isNotEmpty);
      expect(DateTime.parse(program['restart'] as String).isAfter(DateTime.parse(now['earliest'] as String)) ||
          program['restart'] == now['earliest'], isTrue);
      final piece = now['piece'] as Map;
      final item = piece['item'] as String;
      final tracks = (now['tracks'] as List).cast<Map>();
      expect(tracks.map((t) => (t['id'], t['text'])), [('2', true), ('3', false)]);
      expect(tracks.first['label'], 'English');
      // The profile's caption style, resolved: Default while it follows the
      // system's (there's none on the server), else its own.
      expect(now['captionStyle'], CaptionLook.standard.toJson());
      await app.setPlayback(app.settings.playback.copyWith(captionStyle: () => const CaptionStyle(CaptionPreset.yellowOnBlue)));
      final yellow = (await fetch(admin, '${w()}/${s['session']}/now')).json! as Map;
      expect(CaptionLook.fromJson(yellow['captionStyle']), CaptionStyle(CaptionPreset.yellowOnBlue).resolve(null));
      await app.setPlayback(app.settings.playback.copyWith(captionStyle: () => CaptionStyle.system));
      expect(((await fetch(admin, '${w()}/${s['session']}/now')).json! as Map)['captionStyle'], CaptionLook.standard.toJson());
      final vtt = await fetch(admin, '${w()}/${s['session']}/captions/${Uri.encodeComponent(item)}/2.vtt');
      expect(vtt.status, 200);
      expect(vtt.headers.value('content-type'), startsWith('text/vtt'));
      expect(utf8.decode(vtt.bytes), FakeJellyfin.englishVtt);
      expect((await admin.get('${w()}/${s['session']}/captions/${Uri.encodeComponent(item)}/3.vtt')).status, 404,
          reason: 'an image track');
      expect((await admin.get('${w()}/${s['session']}/captions/someone-else/2.vtt')).status, 404,
          reason: 'only items this session was told about');
      // No answer carries the server's token or address.
      final all = bodies.join('\n');
      expect(all, isNot(contains(FakeJellyfin.accessToken)));
      expect(all, isNot(contains(jellyfin.url)));
      expect(all, isNot(contains('127.0.0.1:${Uri.parse(jellyfin.url).port}')));
    });

    test('tracks a server is slow to list: now doesn\'t wait for them, and they come on a later ask', () async {
      jellyfin.subtitleDelay = const Duration(seconds: 5);
      final s = await start(admin, app.channels.first.id);
      final watch = Stopwatch()..start();
      final first = (await admin.get('${w()}/${s['session']}/now')).json! as Map;
      expect(watch.elapsed, lessThan(const Duration(seconds: 4)));
      expect(first['tracksPending'], isTrue);
      expect(first['tracks'], isEmpty);
      await Future<void>.delayed(const Duration(seconds: 3));
      final later = (await admin.get('${w()}/${s['session']}/now')).json! as Map;
      expect(later.containsKey('tracksPending'), isFalse);
      expect([for (final t in (later['tracks'] as List).cast<Map>()) t['id']], ['2', '3']);
    });

    test('a caption track the server is slow to pull out: waited for, asked of it once for every viewer', () async {
      final s = await start(admin, app.channels.first.id);
      final now = (await fetch(admin, '${w()}/${s['session']}/now')).json! as Map;
      final item = (now['piece'] as Map)['item'] as String;
      jellyfin.captionDelay = const Duration(seconds: 25);
      final asked = jellyfin.requests.length;
      final path = '${w()}/${s['session']}/captions/${Uri.encodeComponent(item)}/2.vtt';
      final both = await Future.wait([fetch(admin, path), fetch(admin, path)]);
      for (final r in both) {
        expect(r.status, 200);
        expect(utf8.decode(r.bytes), FakeJellyfin.englishVtt);
      }
      expect(jellyfin.requests.skip(asked).where((u) => u.path.endsWith('Stream.vtt')), hasLength(1));
    }, timeout: const Timeout(Duration(seconds: 90)));

    test('viewers at live share one stream; a full limit is 503 "streams"', () async {
      limit = 1;
      final a = await start(admin, app.channels[0].id);
      final b = await start(admin, app.channels[0].id);
      expect(a['session'], isNot(b['session']));
      expect(feeds, hasLength(1), reason: 'one stream');
      final full = await admin.post('${w()}/${app.channels[1].id}/session');
      expect(full.status, 503);
      expect(full.json, {'error': 'All streams are in use', 'reason': 'streams'});
    });

    test('a hidden or unknown channel is 404', () async {
      final ch = app.channels[1];
      await app.updateChannel(ch, hidden: true);
      expect((await admin.post('${w()}/${ch.id}/session')).status, 404);
      expect((await admin.post('${w()}/nope/session')).status, 404);
    });

    test('behind live: a stream of its own, clamped to the rewind window; Live goes back', () async {
      final ch = app.channels[0];
      final s = await start(admin, ch.id);
      final session = s['session'];
      final far = (await admin.post('${w()}/$session/seek', {'behind': 5 * 3600})).json! as Map;
      final window = DateTime.parse(far['now'] as String).difference(DateTime.parse(far['earliest'] as String));
      final startup = household.export!.streams.expectedStartup(id);
      expect(far['behind'], closeTo((window + startup).inMilliseconds / 1000, 1.5));
      expect(window, lessThanOrEqualTo(const Duration(hours: 4)));
      expect(far['playlist'], '${w()}/$session/s1/index.m3u8');
      expect(feeds.last.own, isTrue);
      expect(remuxes.first.killed, isTrue, reason: 'nobody else was on the shared stream');
      expect((await admin.get(far['playlist'] as String)).status, 200);
      expect((await admin.get('${w()}/$session/s0/index.m3u8')).status, 404);
      final live = (await admin.post('${w()}/$session/seek', {'live': true})).json! as Map;
      expect(live['behind'], 0);
      expect(live['playlist'], '${w()}/$session/s2/index.m3u8');
      expect(feeds.last.own, isFalse);
      expect(remuxes[1].killed, isTrue, reason: 'its own stream stopped');
    });

    test('behind live with every stream in use: stays live and says so', () async {
      limit = 1;
      final s = await start(admin, app.channels[0].id);
      final r = (await admin.post('${w()}/${s['session']}/seek', {'behind': 10})).json! as Map;
      expect(r['full'], isTrue);
      expect(r['behind'], 0);
      expect(r['playlist'], s['playlist'], reason: 'still the shared stream');
      expect(remuxes.single.killed, isFalse);
    });

    test('another account\'s session is 403; so is a PIN profile not unlocked', () async {
      final s = await start(admin, app.channels[0].id);
      final kim = await user('kim', {id});
      for (final path in ['${s['playlist']}', '${w()}/${s['session']}/now', '${w()}/${s['session']}/s0/seg-0.ts']) {
        expect((await kim.get(path)).status, 403, reason: path);
      }
      expect((await kim.post('${w()}/${s['session']}/seek', {'live': true})).status, 403);
      expect((await kim.call('DELETE', '${w()}/${s['session']}')).status, 403);
      // A kid profile with a PIN, which Kim may use: nothing until it's
      // given.
      final me = household.profileById(id)!..setPin('1234');
      await household.saveProfile(me);
      final ava = household.newProfile()
        ..name = 'Ava'
        ..kind = ProfileKind.kid
        ..setPin('4444');
      await household.saveProfile(ava);
      final kimId = accounts.byName('kim')!.id;
      accounts.updateUser(kimId, profiles: {id, ava.id});
      final locked = await kim.get('/api/v1/profiles/${ava.id}/watch/channels');
      expect(locked.status, 403);
      expect((locked.json! as Map)['needs'], 'pin');
      expect((await kim.post('/api/v1/profiles/${ava.id}/watch/x/session')).status, 403);
    });

    test('leaving: DELETE, the page\'s beacon without the header, and nobody fetching', () async {
      final a = await start(admin, app.channels[0].id);
      expect((await admin.call('DELETE', '${w()}/${a['session']}')).status, 200);
      expect(remuxes.single.killed, isTrue);
      expect((await admin.get('${a['playlist']}')).status, 404);
      final b = await start(admin, app.channels[0].id);
      final beacon = await admin.call('POST', '${w()}/${b['session']}/leave', header: false);
      expect(beacon.status, 200);
      expect(remuxes[1].killed, isTrue);
      // Other changes still need the header.
      expect((await admin.call('POST', '${w()}/${app.channels[0].id}/session', header: false)).status, 403);
      final saved = HlsStreams.idle;
      HlsStreams.idle = const Duration(milliseconds: 600);
      addTearDown(() => HlsStreams.idle = saved);
      final c = await start(admin, app.channels[0].id);
      for (var i = 0; i < 40 && !remuxes.last.killed; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      expect(remuxes.last.killed, isTrue, reason: 'no playlist fetch for the idle time');
      await Future<void>.delayed(const Duration(seconds: 3));
      expect((await admin.get('${c['playlist']}')).status, 404, reason: 'the session ended');
    });

    group('on demand (on-demand-browse)', () {
      String od() => '/api/v1/profiles/$id/ondemand';

      test('the catalog: shows and movies A to Z, filters and search; no token anywhere', () async {
        final answer = await fetch(admin, od());
        expect(answer.status, 200, reason: '${answer.json}');
        final all = answer.json! as Map;
        expect([for (final t in (all['shows'] as List).cast<Map>()) t['name']], ['Alpha', 'Beta', 'Delta', 'Gamma']);
        expect((all['movies'] as List), hasLength(12));
        expect(all['continue'], isEmpty);
        final shows = (await fetch(admin, '${od()}?kind=shows')).json! as Map;
        expect(shows['movies'], isEmpty);
        final found = (await fetch(admin, '${od()}?q=gam')).json! as Map;
        expect([for (final t in (found['shows'] as List).cast<Map>()) t['name']], ['Gamma']);
        expect(found['movies'], isEmpty);
        final key = ((all['shows'] as List).first as Map)['id'] as String;
        final showAnswer = await fetch(admin, '${od()}/show?key=${Uri.encodeQueryComponent(key)}');
        expect(showAnswer.status, 200, reason: '$key: ${showAnswer.json}');
        final show = showAnswer.json! as Map;
        expect((show['episodes'] as List), hasLength(10));
        expect((show['main'] as Map)['id'], 'Alpha-e1');
        expect(show['channelNumber'], 999);
        final movie = (await fetch(admin, '${od()}/item/movie-3')).json! as Map;
        expect(movie['kind'], 'movie');
        final all2 = bodies.join('\n');
        expect(all2, isNot(contains(FakeJellyfin.accessToken)));
        expect(all2, isNot(contains(jellyfin.url)));
      });

      test('a session plays its own schedule from the point asked, seeks restart it, and Jellyfin hears where it stopped',
          () async {
        final r = await admin.post('${od()}/item/Alpha-e3/session', {'at': 860});
        expect(r.status, 200, reason: '${r.json}');
        final s = r.json! as Map;
        expect(s['onDemand'], isTrue);
        expect(feeds.last.own, isFalse, reason: 'the fake feed only knows behind');
        final played = schedules.last as OnDemandSchedule;
        expect([for (final e in played.items) e.id].take(3), ['Alpha-e3', 'Alpha-e4', 'Alpha-e5']);
        final start = played.positionAt(DateTime.now())!;
        expect(start.index, 0);
        expect(start.position.inSeconds, closeTo(860, 3));
        // The page's place: 14:20 into S1E3.
        final at = played.anchor.add(const Duration(minutes: 14, seconds: 20));
        final now = (await fetch(admin, '${w()}/${s['session']}/now?at=${Uri.encodeQueryComponent(at.toUtc().toIso8601String())}'))
            .json! as Map;
        expect((now['item'] as Map)['id'], 'Alpha-e3');
        expect((now['next'] as Map)['id'], 'Alpha-e4');
        // A far seek: a new stream with the target on now.
        final target = played.anchor.add(const Duration(minutes: 20));
        final moved = (await admin.post('${w()}/${s['session']}/seek', {'at': target.toUtc().toIso8601String()})).json! as Map;
        expect(moved['playlist'], '${w()}/${s['session']}/s1/index.m3u8');
        final again = schedules.last as OnDemandSchedule;
        expect(again.positionAt(DateTime.now().add(household.export!.streams.expectedStartup(id)))!.position.inMinutes, 20);
        expect((await admin.call('DELETE', '${w()}/${s['session']}')).status, 200);
        await Future<void>.delayed(const Duration(milliseconds: 300));
        final stopped = jellyfin.reports.where((p) => p.$1 == '/Sessions/Playing/Stopped').toList();
        expect(stopped, isNotEmpty);
        expect(stopped.last.$2['ItemId'], 'Alpha-e3');
        expect(stopped.last.$2['PositionTicks'], const Duration(minutes: 14, seconds: 20).inMicroseconds * 10);
        expect(app.onDemandHistory.markOf('Alpha-e3')!.position, const Duration(minutes: 14, seconds: 20));
        // Continue watching has it now.
        final cw = ((await admin.get(od())).json! as Map)['continue'] as List;
        expect((cw.first as Map)['id'], 'Alpha-e3');
      });

      test('with Update watch status off nothing is reported, and the history still has the place', () async {
        await app.setPlayback(app.settings.playback.copyWith(reportPlayback: false));
        final s = (await admin.post('${od()}/item/movie-2/session', {'at': 600})).json! as Map;
        final played = schedules.last as OnDemandSchedule;
        final at = played.anchor.add(const Duration(minutes: 10));
        await admin.get('${w()}/${s['session']}/now?at=${Uri.encodeQueryComponent(at.toUtc().toIso8601String())}');
        await admin.call('DELETE', '${w()}/${s['session']}');
        await Future<void>.delayed(const Duration(milliseconds: 300));
        expect(jellyfin.reports.where((p) => p.$2['ItemId'] == 'movie-2'), isEmpty);
        expect(app.onDemandHistory.markOf('movie-2')!.position, const Duration(minutes: 10));
      });

      test('Play on Live TV queues it on the On Demand channel, 999; another account without the profile is refused',
          () async {
        final r = await admin.call('PUT', '${od()}/queue', body: {'item': 'Beta-e4'});
        expect(r.status, 200, reason: '${r.json}');
        expect((r.json! as Map)['message'], 'Queued on the On Demand channel, 999.');
        expect(app.onDemandQueue!.itemIds.first, 'Beta-e4');
        final q = (await admin.get('${od()}/queue')).json! as Map;
        expect((q['queued'] as Map)['id'], 'Beta-e4');
        expect(q['note'], "Everyone watching this profile's On Demand channel sees the same queue.");
        final other = household.newProfile()..name = 'Other';
        await household.saveProfile(other);
        final lee = await user('lee', {other.id});
        expect((await lee.get(od())).status, 403);
        expect((await lee.call('PUT', '${od()}/queue', body: {'item': 'Beta-e4'})).status, 403);
      });

      test('a kid profile: nothing above its limit is listed, and asking for it is 404', () async {
        await household.saveProfile(household.profileById(id)!..setPin('1234'));
        final ava = household.newProfile()
          ..name = 'Ava'
          ..kind = ProfileKind.kid;
        await household.saveProfile(ava);
        final base = '/api/v1/profiles/${ava.id}/sign-in';
        await admin.post(base, {'action': 'start'});
        await admin.post(base, {'action': 'connect', 'address': jellyfin.url});
        await admin.post(base, {'action': 'choosePassword'});
        await admin.post(base, {'action': 'password', 'user': 'howard', 'password': FakeJellyfin.password});
        final kid = (await household.appForSetup(ava.id))!;
        for (var i = 0; i < 500 && kid.phase != AppPhase.ready; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
        final k = '/api/v1/profiles/${ava.id}/ondemand';
        final cat = (await admin.get(k)).json! as Map;
        expect(cat['shows'], isEmpty, reason: 'unrated shows are above every limit');
        expect(cat['movies'], isEmpty);
        final started = await admin.post('$k/item/movie-1/session', {'at': 0});
        expect(started.status, 404);
        expect(schedules, isEmpty, reason: 'no stream started');
        expect((await admin.get('$k/item/movie-1')).status, 404);
        expect((await admin.call('PUT', '$k/queue', body: {'item': 'movie-1'})).status, 404);
      });
    });
  });
  group('Account (account 6.2, 6.3)', () {
    late FakeHousehold backend;
    const official = BackendConfig(url: 'https://official.example', key: 'sb_publishable_OFFICIAL', own: false);

    setUp(() async {
      backend = FakeHousehold();
      // Even a server built with the official sharing.env never offers it.
      AccountBackend.debugBuildBackend = () => official;
      AccountBackend.debugOfficialUrl = official.url;
      AccountBackend.debugCheck = (url, key) async => url == 'https://mine.supabase.co' ? null : BackendProblem.notSetUp;
      final sync = household.account = Account(
          household: household, serverMode: true, apiFor: (b, store) => FakeHouseholdApi(backend)..store = store);
      await sync.load();
    });

    tearDown(() async {
      await household.account?.engine?.close();
      household.account = null;
      AccountBackend.debugBuildBackend = null;
      AccountBackend.debugOfficialUrl = null;
      AccountBackend.debugCheck = null;
      AppStorage.onWritten = null;
    });

    test('admins only: a user account is refused every route', () async {
      final f = await family();
      final kim = await user('kim', {f['kim']!.id});
      for (final (method, path) in [
        ('GET', '/api/v1/account'),
        ('PUT', '/api/v1/account/backend'),
        ('POST', '/api/v1/account/sign-in/password'),
        ('POST', '/api/v1/account/onboarding'),
        ('POST', '/api/v1/account/join'),
        ('GET', '/api/v1/account/devices'),
        ('DELETE', '/api/v1/account/devices/x'),
        ('POST', '/api/v1/account/sync-now'),
        ('POST', '/api/v1/account/sign-out'),
        ('POST', '/api/v1/account/delete'),
      ]) {
        final r = await kim.call(method, path, body: const {});
        expect(r.status, 403, reason: '$method $path');
      }
      final r = await admin.get('/api/v1/account');
      expect(r.status, 200);
      expect((r.json! as Map)['stage'], 'noBackend', reason: 'the official backend is never offered in server mode');
      expect((r.json! as Map)['onboardingDue'], isTrue, reason: 'a new server');
      expect(jsonEncode(r.json), isNot(contains('official.example')));
      // The old address is gone.
      expect((await admin.get('/api/v1/household-sync')).status, 404);
    });

    test('Skip records the answer in the server\'s account/onboarding.json', () async {
      await family();
      var r = await admin.call('POST', '/api/v1/account/onboarding', body: {'skip': true});
      expect(r.status, 200);
      expect((r.json! as Map)['onboardingDue'], isFalse);
      await AppStorage.flushAll();
      expect(File('${household.root.root.path}/account/onboarding.json').existsSync(), isTrue);
      r = await admin.get('/api/v1/account');
      expect((r.json! as Map)['onboardingDue'], isFalse, reason: 'not again');
    });

    test('own backend, sign-in, the first upload, status, devices and sign-out; no key or token in any answer', () async {
      await family();
      final answers = <String>[];
      Future<Answer> call(String method, String path, [Object? body]) async {
        final r = await admin.call(method, path, body: body ?? const {});
        answers.add(utf8.decode(r.bytes));
        return r;
      }

      var r = await call('PUT', '/api/v1/account/backend', {'url': 'https://mine.supabase.co', 'key': 'sb_secret_SECRETKEY'});
      expect(r.status, 400);
      expect((r.json! as Map)['error'], 'Use the publishable key, never the secret key.');
      r = await call('PUT', '/api/v1/account/backend', {'url': 'https://empty.supabase.co', 'key': 'sb_publishable_KEYVALUE'});
      expect((r.json! as Map)['error'], 'This Supabase project isn\'t set up for Nightingale TV. SELF_HOSTING.md says how.');
      r = await call('PUT', '/api/v1/account/backend', {'url': 'mine.supabase.co', 'key': 'sb_publishable_KEYVALUE'});
      expect(r.status, 200, reason: '${r.json}');
      expect((r.json! as Map)['backend'], {'address': 'mine.supabase.co', 'own': true});
      Future<Answer> password(String email, String pw, {bool create = false}) =>
          call('POST', '/api/v1/account/sign-in/password', {'email': email, 'password': pw, 'create': create});
      r = await password('not an email', 'long enough');
      expect(r.status, 400);
      r = await password('admin@example.org', 'seven77', create: true);
      expect((r.json! as Map)['error'], 'Use at least 8 characters.');
      r = await password('admin@example.org', 'PASSWORDVALUE', create: true);
      expect(r.status, 200, reason: '${r.json}');
      expect((r.json! as Map)['stage'], 'signedIn');
      expect(backend.calls, isNot(contains('sendCode')), reason: 'no email is sent');
      expect(backend.live.keys.where((k) => k.startsWith('profile|')), hasLength(4), reason: 'the server\'s household went up');
      r = await call('POST', '/api/v1/account/sync-now');
      expect(((r.json! as Map)['status'] as Map)['text'], 'Synced just now');
      r = await call('GET', '/api/v1/account/devices');
      final devices = ((r.json! as Map)['devices'] as List).cast<Map>();
      expect(devices.single['thisDevice'], isTrue);
      expect(devices.single['kindText'], 'Docker server');
      r = await call('POST', '/api/v1/account/sign-out');
      expect((r.json! as Map)['stage'], 'signedOut');
      for (final a in answers) {
        expect(a, isNot(contains('KEYVALUE')), reason: 'the key');
        expect(a, isNot(contains('SECRETKEY')));
        expect(a, isNot(contains('session')), reason: 'no sign-in token');
        expect(a, isNot(contains('PASSWORDVALUE')), reason: 'never the password');
      }
    });

    test('a profile deleted on another device leaves the accounts\' assignments', () async {
      final f = await family();
      await user('kim', {f['kim']!.id, f['dad']!.id});
      // Account wrote profiles.json without Dad, and reloads.
      await household.root.writeJson(
          'profiles.json', [for (final p in household.profiles) if (p.id != f['dad']!.id) p.toJson()],
          fromSync: true);
      await household.applySyncedProfiles(deleted: {f['dad']!.id});
      final kim = accounts.byName('kim')!;
      expect(kim.profiles, {f['kim']!.id});
    });
  });
}

extension<T> on T {
  void let(void Function(T) f) => f(this);

}

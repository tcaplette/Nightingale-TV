// crash-visibility: the session record, previous-session reports, the
// start-up trail and its watchdog, memory crumbs, the library path, and the
// live-check hooks.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fake_async/fake_async.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/data/app_storage.dart';
import 'package:nightingale_tv/library/index_builder.dart';
import 'package:nightingale_tv/server/media_server.dart';
import 'package:nightingale_tv/platform/platform_info.dart';
import 'package:nightingale_tv/reporting/error_reports.dart';
import 'package:nightingale_tv/reporting/memory_watch.dart';
import 'package:nightingale_tv/reporting/report_switch.dart';
import 'package:nightingale_tv/reporting/session_record.dart';
import 'package:nightingale_tv/reporting/startup_trail.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

import 'fake_playback.dart';
import 'fixtures.dart';

class _Sent implements Transport {
  final envelopes = <SentryEnvelope>[];

  @override
  Future<SentryId?> send(SentryEnvelope envelope) async {
    envelopes.add(envelope);
    return envelope.header.eventId;
  }

  Future<List<Map<String, Object?>>> events() async => [
        for (final e in envelopes)
          for (final item in e.items)
            if (item.header.type == 'event') jsonDecode(utf8.decode(await item.dataFactory())) as Map<String, Object?>,
      ];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('live-check hooks', () {
    test('hook names are parsed; unknown or unset is none', () {
      expect(ForcedCheck.parse('native'), ForcedCheck.native);
      expect(ForcedCheck.parse('exit'), ForcedCheck.exit);
      expect(ForcedCheck.parse('slowstart'), ForcedCheck.slowstart);
      expect(ForcedCheck.parse('dart'), ForcedCheck.dart);
      expect(ForcedCheck.parse(null), isNull);
      expect(ForcedCheck.parse(''), isNull);
      expect(ForcedCheck.parse('segv'), isNull);
    });

    test('nothing is armed unless a hook is set', () {
      fakeAsync((async) {
        ForcedCheck? armed = ForcedCheck.dart;
        ErrorReports.forceErrorForChecks(read: () => null).then((c) => armed = c);
        async.flushMicrotasks();
        expect(armed, isNull);
        expect(async.pendingTimers, isEmpty);
      });
    });

    test('native arms one fault, 5 s after start-up (not fired here)', () {
      fakeAsync((async) {
        ForcedCheck? armed;
        ErrorReports.forceErrorForChecks(read: () => 'native').then((c) => armed = c);
        async.flushMicrotasks();
        expect(armed, ForcedCheck.native);
        expect(async.pendingTimers, hasLength(1));
        expect(async.pendingTimers.single.duration, const Duration(seconds: 5));
      });
    });

    test('slowstart holds start-up only when set', () async {
      await ErrorReports.debugReset();
      final watch = Stopwatch()..start();
      await ErrorReports.holdForChecks(hold: const Duration(seconds: 5));
      expect(watch.elapsed, lessThan(const Duration(seconds: 1)));
    });
  });

  group('session record', () {
    late Directory dir;
    late AppStorage storage;
    late _Sent sent;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('crash_visibility');
      storage = await AppStorage.at(dir);
      sent = _Sent();
      await ErrorReports.debugReset();
      ReportSwitch.instance.reset();
      ErrorReports.debugDsn = 'https://public@reports.invalid/2';
      ErrorReports.debugTransport = sent;
      ErrorReports.debugInstallHandlers = false;
    });
    tearDown(() async {
      await pumpEventQueue();
      await storage.flush();
      await ErrorReports.debugReset();
      ReportSwitch.instance.reset();
      PlatformInfo.debugBootId = null;
      PlatformInfo.debugUptime = null;
      await dir.delete(recursive: true);
    });

    SessionRecord previous(
        {bool foreground = true,
        bool cleanExit = false,
        bool recording = true,
        String? boot,
        int? uptime,
        List<String> steps = const ['storage open', 'ready']}) {
      final started = DateTime.now().subtract(const Duration(minutes: 10));
      return SessionRecord(
        id: 'aaaabbbbcccc',
        version: '1.2.6+5008',
        platform: 'android-tv',
        started: started,
        boot: boot,
        uptime: uptime,
        recording: recording,
        foreground: foreground,
        cleanExit: cleanExit,
        stage: steps.isEmpty ? null : steps.last,
        steps: [for (final (i, s) in steps.indexed) StartupStep(s, started.add(Duration(seconds: i)))],
        trail: [
          TrailEntry(at: started.add(const Duration(minutes: 1)), category: 'tune', message: 'Tuned 3'),
          TrailEntry(at: started.add(const Duration(minutes: 2)), category: 'memory', message: 'Memory trim: RUNNING_LOW'),
        ],
        memory: MemorySample(
            at: started, available: 300 << 20, total: 2000 << 20, threshold: 200 << 20, lowMemory: false, rss: 400 << 20),
        reports: [RecentReport(kind: 'test', at: started, id: '11112222333344445555666677778888')],
      );
    }

    Future<void> launchAfter(SessionRecord? before) async {
      if (before != null) await storage.writeJson(SessionRecord.file, before.toJson());
      await storage.flush();
      await ErrorReports.startApp(storage);
      await pumpEventQueue();
      for (var i = 0; i < 5; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    }

    Future<List<String?>> messages() async => [
          for (final e in await sent.events())
            ((e['message'] as Map?)?['formatted'] ?? (e['message'] as Map?)?['message']) as String?,
        ];

    test('in front with no clean exit: "Unexpected exit" with the trail and memory', () async {
      await launchAfter(previous());
      final events = await sent.events();
      expect(await messages(), ['Unexpected exit']);
      final e = events.single;
      expect(e['level'], 'fatal');
      final tags = (e['tags']! as Map).cast<String, Object?>();
      expect(tags['area'], 'exit');
      expect(tags['previous_session'], 'aaaabbbbcccc');
      expect(tags['session'], ErrorReports.session!.id, reason: 'every event carries this launch\'s session');
      expect(tags['stage'], 'ready');
      final crumbs = [for (final b in e['breadcrumbs']! as List) (b as Map)['message']];
      expect(crumbs, ['Tuned 3', 'Memory trim: RUNNING_LOW'], reason: 'the previous trail, not this launch\'s');
      final contexts = (e['contexts']! as Map).cast<String, Object?>();
      expect((contexts['memory']! as Map)['available_mb'], 300);
      // The new record keeps the recent reports and adds this one.
      expect([for (final r in ErrorReports.session!.reports) r.kind], ['test', 'exit']);
    });

    group('servers context (multi-server-memory D6)', () {
      late Directory profile;
      setUp(() => profile = Directory.systemTemp.createTempSync('servers_context'));
      tearDown(() => profile.deleteSync(recursive: true));

      ServerSession session(String name, ServerKind kind) => ServerSession(
          kind: kind,
          serverUrl: 'http://$name.example',
          serverName: name,
          serverId: name,
          userId: 'u',
          userName: 'dad',
          accessToken: 'secret-token-$name',
          deviceId: 'd');

      test('every event carries the profile\'s servers by kind and its library counts, numbers only', () async {
        final app = await signedInApp(profile, fakeLibrary(movies: 3));
        addTearDown(app.close);
        for (final (name, kind) in [
          ('Basement', ServerKind.jellyfin),
          ('Plex box', ServerKind.plex),
          ('nas-media', ServerKind.smb),
          ('nas-archive', ServerKind.smb),
        ]) {
          await app.addServer(session(name, kind), FakeClient([], serverUrl: 'http://$name.example'), refresh: false);
        }
        ErrorReports.serversContext = app.serversReport;
        await launchAfter(null);
        ErrorReports.capture(StateError('boom'), StackTrace.current, area: 'playback');
        for (var i = 0; i < 10 && (await sent.events()).isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
        final servers = ((await sent.events()).single['contexts']! as Map)['servers']! as Map;
        expect(servers, {
          'jellyfin': 2,
          'emby': 0,
          'plex': 1,
          'smb': 2,
          'youtube': 0,
          'episodes': app.library.episodes.length,
          'movies': 3,
          'songs': 0,
          'musicVideos': 0,
        });
        expect(servers.values.whereType<String>(), isEmpty);
        // Kept with the session record, for an exit report about this run.
        ErrorReports.serversChanged();
        expect(ErrorReports.session!.servers, servers);
        expect(SessionRecord.fromJson(jsonDecode(jsonEncode(ErrorReports.session!.toJson())))!.servers, servers);
      });

      test('"Unexpected exit" carries the dying session\'s servers, not this one\'s', () async {
        const dying = {'jellyfin': 2, 'emby': 0, 'plex': 1, 'smb': 2, 'youtube': 0, 'episodes': 9000, 'movies': 1500, 'songs': 0, 'musicVideos': 0};
        ErrorReports.serversContext = () => const {'jellyfin': 1, 'emby': 0, 'plex': 0, 'smb': 0, 'youtube': 0, 'episodes': 5, 'movies': 0, 'songs': 0, 'musicVideos': 0};
        await launchAfter(previous()..servers = dying);
        expect(await messages(), ['Unexpected exit']);
        final contexts = ((await sent.events()).single['contexts']! as Map).cast<String, Object?>();
        expect(contexts['servers'], dying);
      });
    });

    test('in the background, or a clean exit: nothing', () async {
      await launchAfter(previous(foreground: false));
      expect(await messages(), isEmpty);
      await ErrorReports.debugReset();
      ErrorReports.debugDsn = 'https://public@reports.invalid/2';
      ErrorReports.debugTransport = sent;
      await launchAfter(previous(cleanExit: true));
      expect(await messages(), isEmpty);
    });

    test('Android\'s clean-exit mark for that session counts as a clean exit', () async {
      final before = previous();
      await File('${dir.path}/${SessionRecord.cleanExitFile}').create(recursive: true);
      await File('${dir.path}/${SessionRecord.cleanExitFile}').writeAsString(before.id);
      await launchAfter(before);
      expect(await messages(), isEmpty);
      expect(File('${dir.path}/${SessionRecord.cleanExitFile}').existsSync(), isFalse, reason: 'used once');
    });

    test('a session recorded with reporting off is never reported', () async {
      await launchAfter(previous(recording: false));
      expect(await messages(), isEmpty);
    });

    test('crumbs arriving while the SDK starts don\'t break the replay of the early trail', () async {
      await ErrorReports.openApp(storage);
      for (var i = 0; i < 5; i++) {
        ErrorReports.breadcrumb('startup', 'step $i');
      }
      // Crumbs from other work between the replay's awaits: microtask
      // chains, restarted on every event-loop turn.
      var n = 0;
      void chain(int left) {
        if (left == 0) return;
        ErrorReports.breadcrumb('memory', 'crumb ${n++}');
        scheduleMicrotask(() => chain(left - 1));
      }

      chain(50);
      final more = Timer.periodic(Duration.zero, (_) => chain(50));
      await ErrorReports.startReporting();
      more.cancel();
      expect(ErrorReports.running, isTrue);
      // Every crumb reached the SDK once: early ones replayed, later ones
      // sent as they came.
      late List<String?> sdk;
      await Sentry.configureScope((scope) => sdk = [for (final b in scope.breadcrumbs) b.message]);
      expect(sdk.toSet().length, sdk.length, reason: 'no crumb twice');
    });

    test('a previous launch\'s trail survives the SDK putting this launch\'s on the event', () async {
      await ErrorReports.openApp(storage);
      final event = SentryEvent(message: SentryMessage('Unexpected exit'), tags: {'area': 'exit'});
      ErrorReports.keepTrail(event.eventId, [Breadcrumb(category: 'tune', message: 'Tuned 3')]);
      // What Android's LoadContextsIntegration does to every event.
      event.breadcrumbs = [Breadcrumb(category: 'startup', message: 'ready')];
      final out = ErrorReports.filter(event, Hint());
      expect([for (final b in out!.breadcrumbs!) b.message], ['Tuned 3']);
    });

    test('exits the user asked for are not reported', () {
      final p = previous();
      expect(ErrorReports.wasUnexpectedExit(p), isTrue);
      expect(ErrorReports.wasUnexpectedExit(p, exitReason: 'low_memory'), isTrue);
      expect(ErrorReports.wasUnexpectedExit(p, exitReason: 'signaled'), isTrue);
      expect(ErrorReports.wasUnexpectedExit(p, exitReason: 'user_requested'), isFalse);
      expect(ErrorReports.wasUnexpectedExit(p, exitReason: 'user_stopped'), isFalse);
    });

    group('device restart (boot-time-exit-filter)', () {
      void bootNow(String? id) => PlatformInfo.debugBootId = () async => id;

      test('same boot: "Unexpected exit" as before', () async {
        bootNow('android:7');
        await launchAfter(previous(boot: 'android:7'));
        expect(await messages(), ['Unexpected exit']);
        expect(ErrorReports.session!.boot, 'android:7', reason: 'the new record carries this boot');
        expect([for (final t in ErrorReports.session!.trail) t.message], isNot(contains(ErrorReports.restartCrumb)));
      });

      test('another boot with no exit reason: nothing sent, and the restart crumb leads the trail', () async {
        bootNow('android:8');
        await launchAfter(previous(boot: 'android:7'));
        expect(await messages(), isEmpty);
        final trail = ErrorReports.session!.trail;
        expect(trail.first.category, 'lifecycle');
        expect(trail.first.message, ErrorReports.restartCrumb);
        expect([for (final t in trail) t.message].where((m) => m == ErrorReports.restartCrumb), hasLength(1));
        // The SDK got it first too, through the early trail's replay.
        late List<String?> sdk;
        await Sentry.configureScope((scope) => sdk = [for (final b in scope.breadcrumbs) b.message]);
        expect(sdk.first, ErrorReports.restartCrumb);
        // Saved with the record.
        await ErrorReports.session!.saveNow();
        final saved = SessionRecord.fromJson(await storage.readJson(SessionRecord.file))!;
        expect(saved.trail.first.message, ErrorReports.restartCrumb);
      });

      Future<void> mark(String text) async {
        await File('${dir.path}/${SessionRecord.cleanExitFile}').create(recursive: true);
        await File('${dir.path}/${SessionRecord.cleanExitFile}').writeAsString(text);
      }

      List<String?> trail() => [for (final t in ErrorReports.session!.trail) t.message];

      Future<void> relaunch() async {
        await ErrorReports.debugReset();
        ErrorReports.debugDsn = 'https://public@reports.invalid/2';
        ErrorReports.debugTransport = sent;
      }

      test('Android\'s shutdown broadcast marked it clean: nothing sent, the crumb leads, in front or paused', () async {
        bootNow('android:8');
        for (final front in [true, false]) {
          final before = previous(boot: 'android:7', foreground: front);
          await mark('${before.id}\nshutdown');
          await launchAfter(before);
          expect(await messages(), isEmpty);
          expect(ErrorReports.session!.trail.first.message, ErrorReports.restartCrumb, reason: 'foreground $front');
          expect(trail().where((m) => m == ErrorReports.restartCrumb), hasLength(1));
          await relaunch();
        }
      });

      test('no crumb after a quit (a plain mark), in the background, or on the same boot', () async {
        bootNow('android:8');
        final quit = previous(boot: 'android:7', foreground: false);
        await mark(quit.id);
        await launchAfter(quit);
        expect(await messages(), isEmpty);
        expect(trail(), isNot(contains(ErrorReports.restartCrumb)), reason: 'Back quit, then a restart');
        await relaunch();
        await launchAfter(previous(boot: 'android:7', foreground: false));
        expect(await messages(), isEmpty);
        expect(trail(), isNot(contains(ErrorReports.restartCrumb)), reason: 'in the background');
        await relaunch();
        await launchAfter(previous(boot: 'android:8', cleanExit: true));
        expect(await messages(), isEmpty);
        expect(trail(), isNot(contains(ErrorReports.restartCrumb)), reason: 'same boot');
      });

      test('a shutdown mark for another session is ignored', () async {
        bootNow('android:7');
        await mark('ffffeeeedddd\nshutdown');
        await launchAfter(previous(boot: 'android:7'));
        expect(await messages(), ['Unexpected exit']);
        expect(trail(), isNot(contains(ErrorReports.restartCrumb)));
      });

      test('a Linux PC restarted: nothing sent', () async {
        bootNow('linux:22222222-2222-2222-2222-222222222222');
        await launchAfter(previous(boot: 'linux:11111111-1111-1111-1111-111111111111'));
        expect(await messages(), isEmpty);
        expect(ErrorReports.session!.trail.first.message, ErrorReports.restartCrumb);
      });

      test('another boot: only a failure Android recorded is reported', () {
        final p = previous(boot: 'android:7');
        for (final reason in [null, 'signaled', 'other', 'exit_self', 'unknown', 'freezer']) {
          expect(ErrorReports.wasUnexpectedExit(p, exitReason: reason, restarted: true), isFalse, reason: '$reason');
          expect(ErrorReports.wasUnexpectedExit(p, exitReason: reason), isTrue, reason: '$reason without a restart');
        }
        for (final reason in ['crash', 'crash_native', 'anr', 'low_memory', 'excessive_resource_usage']) {
          expect(ErrorReports.wasUnexpectedExit(p, exitReason: reason, restarted: true), isTrue, reason: reason);
        }
        expect(ErrorReports.wasUnexpectedExit(p, exitReason: 'user_stopped', restarted: true), isFalse);
        expect(ErrorReports.wasUnexpectedExit(previous(cleanExit: true), exitReason: 'crash', restarted: true), isFalse);
      });

      test('restarted only when both boots are known and differ', () {
        SessionRecord now(String? boot) =>
            SessionRecord(id: 'ddddeeeeffff', version: '1.2.8+5010', platform: 'android-tv', started: DateTime.now(), boot: boot);
        expect(ErrorReports.restartedSince(previous(boot: 'android:7'), now('android:8')), isTrue);
        expect(ErrorReports.restartedSince(previous(boot: 'android:7'), now('android:7')), isFalse);
        expect(ErrorReports.restartedSince(previous(), now('android:8')), isFalse);
        expect(ErrorReports.restartedSince(previous(boot: 'android:7'), now(null)), isFalse);
        expect(ErrorReports.restartedSince(previous(boot: 'android:7'), null), isFalse);
      });

      test('a record from an older version (no boot): "Unexpected exit" as before', () async {
        bootNow('android:8');
        final json = previous().toJson()..remove('boot');
        await storage.writeJson(SessionRecord.file, json);
        await launchAfter(null);
        expect(await messages(), ['Unexpected exit']);
      });

      test('this boot unreadable: "Unexpected exit" as before', () async {
        bootNow(null);
        await launchAfter(previous(boot: 'android:7'));
        expect(await messages(), ['Unexpected exit']);
        expect(ErrorReports.session!.boot, isNull);
      });

      test('boot round-trips through the saved record; an old record reads without it', () {
        final p = previous(boot: 'linux:abc');
        expect(SessionRecord.fromJson(jsonDecode(jsonEncode(p.toJson())))!.boot, 'linux:abc');
        final old = p.toJson()..remove('boot');
        final read = SessionRecord.fromJson(old)!;
        expect(read.boot, isNull);
        expect(read.id, p.id);
      });

      group('time since boot (show-remap-exit-diagnosis D4)', () {
        void uptimeNow(int? ms) => PlatformInfo.debugUptime = () async => ms;
        Future<Map<String, Object?>> exitEvent() async => (await sent.events()).single;
        String? bootCheckOf(Map<String, Object?> e) =>
            ((e['contexts']! as Map)['previous_session']! as Map)['boot_check'] as String?;

        test('same boot count with a lower uptime: nothing sent, and the restart crumb leads', () async {
          bootNow('android:7');
          uptimeNow(40000);
          await launchAfter(previous(boot: 'android:7', uptime: 900000));
          expect(await messages(), isEmpty);
          expect(ErrorReports.session!.trail.first.message, ErrorReports.restartCrumb);
          expect(ErrorReports.session!.uptime, 40000, reason: 'the new record carries this launch\'s uptime');
        });

        test('same boot count with a higher uptime: reported, boot count + uptime', () async {
          bootNow('android:7');
          uptimeNow(950000);
          await launchAfter(previous(boot: 'android:7', uptime: 900000));
          expect(await messages(), ['Unexpected exit']);
          expect(bootCheckOf(await exitEvent()), 'boot count + uptime');
        });

        test('unknown boot count with a higher uptime: reported, uptime', () async {
          bootNow(null);
          uptimeNow(950000);
          await launchAfter(previous(uptime: 900000));
          expect(await messages(), ['Unexpected exit']);
          expect(bootCheckOf(await exitEvent()), 'uptime');
        });

        test('unknown boot count with a lower uptime: nothing sent', () async {
          bootNow(null);
          uptimeNow(40000);
          await launchAfter(previous(uptime: 900000));
          expect(await messages(), isEmpty);
          expect(ErrorReports.session!.trail.first.message, ErrorReports.restartCrumb);
        });

        test('neither known: reported, unknown', () async {
          bootNow(null);
          await launchAfter(previous());
          expect(await messages(), ['Unexpected exit']);
          expect(bootCheckOf(await exitEvent()), 'unknown');
        });

        test('the same boot count alone: boot count', () async {
          bootNow('linux:abc');
          await launchAfter(previous(boot: 'linux:abc'));
          expect(bootCheckOf(await exitEvent()), 'boot count');
        });

        test('a lower uptime with each failure Android 11+ recorded: reported', () {
          SessionRecord now(int uptime) => SessionRecord(
              id: 'ddddeeeeffff', version: '1.2.9+5011', platform: 'android-tv', started: DateTime.now(), boot: 'android:7', uptime: uptime);
          final p = previous(boot: 'android:7', uptime: 900000);
          final restarted = ErrorReports.restartedSince(p, now(40000));
          expect(restarted, isTrue);
          expect(ErrorReports.restartedSince(p, now(950000)), isFalse);
          for (final reason in ErrorReports.failureReasons) {
            expect(ErrorReports.wasUnexpectedExit(p, exitReason: reason, restarted: restarted), isTrue, reason: reason);
          }
          expect(ErrorReports.wasUnexpectedExit(p, exitReason: 'signaled', restarted: restarted), isFalse);
        });

        test('uptime round-trips; an old record reads null; a lower sample never lowers it', () {
          final p = previous(uptime: 900000);
          expect(SessionRecord.fromJson(jsonDecode(jsonEncode(p.toJson())))!.uptime, 900000);
          final old = SessionRecord.fromJson(p.toJson()..remove('uptime'))!;
          expect(old.uptime, isNull);
          old.setMemory(MemorySample(at: DateTime.now(), rss: 1, uptime: 1000));
          expect(old.uptime, 1000, reason: 'a sample sets it');
          old.setMemory(MemorySample(at: DateTime.now(), rss: 1, uptime: 500));
          expect(old.uptime, 1000, reason: 'a lower sample never lowers it');
          old.setMemory(MemorySample(at: DateTime.now(), rss: 1, uptime: 2000));
          expect(old.uptime, 2000);
          final sample = MemorySample(at: DateTime.utc(2026), rss: 1, uptime: 1234);
          expect(MemorySample.fromJson(jsonDecode(jsonEncode(sample.toJson())))!.uptime, 1234);
          expect(MemorySample.fromJson(sample.toJson()..remove('uptime'))!.uptime, isNull);
        });
      });

      test('Linux reads the kernel boot id', () async {
        final id = await PlatformInfo.bootId();
        expect(id, 'linux:${File('/proc/sys/kernel/random/boot_id').readAsStringSync().trim()}');
      });
    });

    group('work in progress (show-remap-exit-diagnosis D3)', () {
      test('busy round-trips through the saved record; an old record reads it empty', () {
        final p = previous()..busy.addAll([BusyWork('libraryScan', DateTime.utc(2026, 12, 8, 20)), BusyWork('channelRebuild', DateTime.utc(2026, 12, 8, 20, 1))]);
        final read = SessionRecord.fromJson(jsonDecode(jsonEncode(p.toJson())))!;
        expect([for (final b in read.busy) (b.kind, b.since)],
            [('libraryScan', DateTime.utc(2026, 12, 8, 20)), ('channelRebuild', DateTime.utc(2026, 12, 8, 20, 1))]);
        expect(SessionRecord.fromJson(p.toJson()..remove('busy'))!.busy, isEmpty);
      });

      test('two marks of one kind overlap: ending one leaves the other', () async {
        await launchAfter(null);
        final record = ErrorReports.session!;
        final a = await ErrorReports.startWork(WorkKind.channelRebuild);
        final b = await ErrorReports.startWork(WorkKind.channelRebuild);
        expect(record.busy, hasLength(2));
        await a.end();
        expect(record.busy, hasLength(1));
        await a.end();
        expect(record.busy, hasLength(1), reason: 'ending twice removes nothing more');
        await b.end();
        expect(record.busy, isEmpty);
      });

      test('the file on disk holds the work as soon as startWork returns, and loses it at end', () async {
        await launchAfter(null);
        Future<List<Object?>> saved() async =>
            (jsonDecode(await File(storage.pathOf(SessionRecord.file)).readAsString()) as Map)['busy'] as List;
        final mark = await ErrorReports.startWork(WorkKind.libraryScan, counts: {'servers': 2});
        expect([for (final b in await saved()) (b as Map)['kind']], ['libraryScan']);
        await mark.end();
        expect(await saved(), isEmpty);
      });
    });

    group('exit fields and tags (show-remap-exit-diagnosis D5, D6)', () {
      /// A session last alive at [alive]: its newest crumb then.
      SessionRecord dying(DateTime alive,
          {List<BusyWork> busy = const [], MemorySample? memory, bool sample = true, List<TrailEntry> trail = const []}) {
        final started = alive.subtract(const Duration(minutes: 5));
        return SessionRecord(
          id: 'aaaabbbbcccc',
          version: '1.2.9+5011',
          platform: 'android-tv',
          started: started,
          stage: 'ready',
          steps: [StartupStep('ready', started)],
          trail: [...trail, TrailEntry(at: alive, category: 'tune', message: 'Tuned 3')],
          memory: memory ??
              (sample
                  ? MemorySample(
                      at: alive.subtract(const Duration(seconds: 10)),
                      available: 900 << 20,
                      total: 2000 << 20,
                      threshold: 200 << 20,
                      lowMemory: false,
                      rss: 300 << 20)
                  : null),
          busy: [...busy],
        );
      }

      Future<(Map<String, Object?>, Map<String, Object?>)> exitEvent() async {
        final e = (await sent.events()).single;
        return (
          (e['tags']! as Map).cast<String, Object?>(),
          ((e['contexts']! as Map)['previous_session']! as Map).cast<String, Object?>(),
        );
      }

      test('killed 20 s into a channel rebuild, reopened 25 s later', () async {
        final alive = DateTime.now().subtract(const Duration(seconds: 25));
        await launchAfter(dying(alive, busy: [BusyWork('channelRebuild', alive.subtract(const Duration(seconds: 20)))]));
        final (tags, session) = await exitEvent();
        expect(session['busy'], ['channel rebuild for 20 s']);
        expect(session['relaunch_after_s'], 25);
        expect(session['last_alive'], alive.toUtc().toIso8601String());
        expect(tags['busy_at_exit'], 'channel rebuild');
      });

      test('a scan and its rebuild: both, in start order', () async {
        final alive = DateTime.now().subtract(const Duration(seconds: 5));
        await launchAfter(dying(alive, busy: [
          BusyWork('libraryScan', alive.subtract(const Duration(seconds: 50))),
          BusyWork('channelRebuild', alive.subtract(const Duration(seconds: 3))),
        ]));
        final (tags, session) = await exitEvent();
        expect(tags['busy_at_exit'], 'library scan, channel rebuild');
        expect(session['busy'], ['library scan for 50 s', 'channel rebuild for 3 s']);
      });

      test('last alive is the newest of the trail, the memory sample and the start-up steps', () {
        final t = DateTime.utc(2026, 12, 8, 20);
        final r = dying(t, memory: MemorySample(at: t.add(const Duration(seconds: 7)), rss: 1));
        expect(r.lastAlive, t.add(const Duration(seconds: 7)));
        r.steps.add(StartupStep('library read', t.add(const Duration(seconds: 9))));
        expect(r.lastAlive, t.add(const Duration(seconds: 9)));
        r.trail.add(TrailEntry(at: t.add(const Duration(seconds: 11)), category: 'navigation'));
        expect(r.lastAlive, t.add(const Duration(seconds: 11)));
      });

      test('a clock that went backwards leaves relaunch_after_s out', () async {
        await launchAfter(dying(DateTime.now().add(const Duration(hours: 1))));
        final (_, session) = await exitEvent();
        expect(session.containsKey('relaunch_after_s'), isFalse);
        expect(session['last_alive'], isNotNull);
      });

      test('an old record (no busy, no uptime): busy_at_exit none, last_alive from its trail', () async {
        final alive = DateTime.now().subtract(const Duration(seconds: 40));
        final json = dying(alive).toJson()
          ..remove('busy')
          ..remove('uptime');
        await storage.writeJson(SessionRecord.file, json);
        await launchAfter(null);
        final (tags, session) = await exitEvent();
        expect(tags['busy_at_exit'], 'none');
        expect(session['busy'], isEmpty);
        expect(session['last_alive'], alive.toUtc().toIso8601String());
        expect(session['relaunch_after_s'], 40);
      });

      group('memory_at_exit', () {
        final t = DateTime.utc(2026, 12, 8, 20);
        TrailEntry trim(String level, Duration before) =>
            TrailEntry(at: t.subtract(before), category: 'memory', message: 'Memory trim: $level', data: {'level': level});
        MemorySample sample({bool low = false, int availableMb = 900}) => MemorySample(
            at: t.subtract(const Duration(seconds: 10)),
            available: availableMb << 20,
            total: 2000 << 20,
            threshold: 200 << 20,
            lowMemory: low,
            rss: 300 << 20);

        test('a low sample: low', () {
          expect(ErrorReports.memoryAtExit(dying(t, memory: sample(low: true))), 'low');
        });

        test('RUNNING_CRITICAL inside the 2-minute window: low; just outside: the sample\'s own value', () {
          expect(ErrorReports.memoryWarningWindow, const Duration(minutes: 2));
          const inside = Duration(minutes: 1, seconds: 59), outside = Duration(minutes: 2, seconds: 1);
          expect(ErrorReports.memoryAtExit(dying(t, trail: [trim('RUNNING_CRITICAL', inside)])), 'low');
          expect(ErrorReports.memoryAtExit(dying(t, trail: [trim('RUNNING_CRITICAL', outside)])), 'ok');
          expect(ErrorReports.memoryAtExit(dying(t, memory: sample(availableMb: 300), trail: [trim('RUNNING_CRITICAL', outside)])),
              'near_low');
        });

        test('COMPLETE inside the window: low; a milder level: not', () {
          expect(ErrorReports.memoryAtExit(dying(t, trail: [trim('COMPLETE', const Duration(seconds: 30))])), 'low');
          expect(ErrorReports.memoryAtExit(dying(t, trail: [trim('RUNNING_LOW', const Duration(seconds: 30))])), 'ok');
        });

        test('an old warning the samples since recovered from: ok', () {
          expect(ErrorReports.memoryAtExit(dying(t, trail: [trim('RUNNING_CRITICAL', const Duration(minutes: 10))])), 'ok');
        });

        test('near low, ample, and no sample', () {
          expect(ErrorReports.memoryAtExit(dying(t, memory: sample(availableMb: 300))), 'near_low');
          expect(ErrorReports.memoryAtExit(dying(t, memory: sample())), 'ok');
          expect(ErrorReports.memoryAtExit(dying(t, sample: false)), 'unknown');
        });

        test('on the event: a critical trim before the death gives tag low', () async {
          final alive = DateTime.now().subtract(const Duration(seconds: 30));
          await launchAfter(dying(alive, trail: [
            TrailEntry(at: alive.subtract(const Duration(seconds: 50)), category: 'memory', data: {'level': 'RUNNING_CRITICAL'}),
          ]));
          final (tags, _) = await exitEvent();
          expect(tags['memory_at_exit'], 'low');
          expect(tags['busy_at_exit'], 'none');
        });
      });

      test('the new fields pass the real scrubber unchanged and carry no names, addresses or paths', () async {
        const names = ['Living Room NAS', 'Den Jellyfin', 'alex'];
        final path = '${dir.path}/media/TV/Maple Street (1987)';
        final alive = DateTime.now().subtract(const Duration(seconds: 25));
        final p = dying(alive,
            busy: [
              BusyWork('libraryScan', alive.subtract(const Duration(seconds: 90))),
              BusyWork('channelRebuild', alive.subtract(const Duration(seconds: 20))),
            ],
            trail: [
              TrailEntry(at: alive.subtract(const Duration(seconds: 90)), category: 'work', message: 'Library scan started (2 servers)',
                  data: {'kind': 'libraryScan', 'servers': 2}),
              TrailEntry(at: alive.subtract(const Duration(seconds: 80)), category: 'server',
                  message: 'Living Room NAS at smb://192.168.1.20/Media read $path; Den Jellyfin http://10.0.0.5:8096 for alex'),
              TrailEntry(at: alive.subtract(const Duration(seconds: 20)), category: 'work', message: 'Channel rebuild started (43489 episodes, 12 movies, 40 channels)',
                  data: {'kind': 'channelRebuild', 'episodes': 43489, 'movies': 12, 'channels': 40}),
            ])
          ..servers = {'jellyfin': 1, 'smb': 1, 'episodes': 43489, 'movies': 12};
        await storage.writeJson(SessionRecord.file, p.toJson());
        await storage.flush();
        await ErrorReports.openApp(storage);
        ErrorReports.setNames(names);
        await ErrorReports.startReporting();
        for (var i = 0; i < 5; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
        final event = (await sent.events()).single;
        final (tags, session) = await exitEvent();
        expect(tags['busy_at_exit'], 'library scan, channel rebuild');
        expect(tags['memory_at_exit'], 'ok');
        expect(session['busy'], ['library scan for 90 s', 'channel rebuild for 20 s']);
        expect(session['relaunch_after_s'], 25);
        expect(session['boot_check'], 'unknown');
        expect(session['last_alive'], alive.toUtc().toIso8601String());
        final crumbs = [for (final b in event['breadcrumbs']! as List) (b as Map)['message']];
        expect(crumbs, containsAll(['Library scan started (2 servers)', 'Channel rebuild started (43489 episodes, 12 movies, 40 channels)']));
        final all = jsonEncode(event);
        for (final leak in [...names, '192.168.1.20', '10.0.0.5', 'Maple Street', dir.path]) {
          expect(all, isNot(contains(leak)), reason: '$leak in the event');
        }
      });
    });

    group('workexit hook (show-remap-exit-diagnosis D7)', () {
      late int kills;
      late List<List<Object?>> busyAtKill;

      Future<void> armed(String? hook) async {
        ErrorReports.debugForced = hook;
        kills = 0;
        busyAtKill = [];
        ErrorReports.debugKill = () {
          kills++;
          busyAtKill.add((jsonDecode(File(storage.pathOf(SessionRecord.file)).readAsStringSync()) as Map)['busy'] as List);
        };
      }

      test('fires once, right after the first channel rebuild mark is saved, in front', () async {
        await launchAfter(null);
        await armed('workexit');
        expect(ForcedCheck.parse('workexit'), ForcedCheck.workexit);
        await (await ErrorReports.startWork(WorkKind.libraryScan)).end();
        expect(kills, 0, reason: 'a scan alone');
        final mark = await ErrorReports.startWork(WorkKind.channelRebuild);
        expect(kills, 1);
        expect([for (final b in busyAtKill.single) (b as Map)['kind']], ['channelRebuild'], reason: 'the record held the mark');
        await mark.end();
        await (await ErrorReports.startWork(WorkKind.channelRebuild)).end();
        expect(kills, 1, reason: 'once');
      });

      test('never unarmed, or in the background', () async {
        await launchAfter(null);
        await armed(null);
        await (await ErrorReports.startWork(WorkKind.channelRebuild)).end();
        await armed('exit');
        await (await ErrorReports.startWork(WorkKind.channelRebuild)).end();
        expect(kills, 0);
        await armed('workexit');
        ErrorReports.session!.setForeground(false);
        await (await ErrorReports.startWork(WorkKind.channelRebuild)).end();
        expect(kills, 0, reason: 'in the background');
      });
    });

    test('the trail keeps the last 40, in order', () {
      final r = SessionRecord.start(version: 'v', platform: 'linux', recording: true);
      for (var i = 0; i < 55; i++) {
        r.addCrumb(TrailEntry(at: DateTime(2026, 1, 1, 0, 0, i), category: 'tune', message: 'Tuned $i'));
      }
      expect(r.trail, hasLength(40));
      expect([for (final t in r.trail) t.message], [for (var i = 15; i < 55; i++) 'Tuned $i']);
      r.dispose();
    });

    test('the stored trail is scrubbed: no address, token or name reaches the file', () async {
      ErrorReports.setNames(['Grandma Jo']);
      await ErrorReports.startApp(storage);
      ErrorReports.breadcrumb('server', 'Grandma Jo signed in to http://192.168.1.20:8096/web?api_key=0123456789abcdef0123',
          data: {'url': 'https://jelly.example.org/Items', 'token': 'X-Emby-Token=a1b2c3d4e5f6a7b8c9d0e1f2'});
      await ErrorReports.session!.saveNow();
      await storage.flush();
      final text = await File('${dir.path}/${SessionRecord.file}').readAsString();
      expect(text, contains('signed in to <server>'));
      for (final secret in ['Grandma', '192.168', 'jelly.example', '0123456789abcdef', 'a1b2c3d4e5f6']) {
        expect(text, isNot(contains(secret)), reason: secret);
      }
    });

    test('the previous launch never reached a usable screen: "Slow start" from this one, once', () async {
      await launchAfter(previous(foreground: false, steps: const ['storage open', 'household started', 'settings read']));
      expect(await messages(), ['Slow start']);
      final e = (await sent.events()).single;
      final tags = (e['tags']! as Map).cast<String, Object?>();
      expect(tags['area'], 'startup');
      expect(tags['slow_start'], 'previousLaunch');
      expect(tags['stage'], 'settings read');
      final steps = ((e['contexts']! as Map)['startup']! as Map)['steps'] as List;
      expect(steps, ['0.0 s storage open', '1.0 s household started', '2.0 s settings read']);

      // This launch reaches the TV: the next launch reports nothing about it.
      final trail = StartupTrail(ErrorReports.session!, launchedAt: DateTime.now(), onSlowStart: (_) {});
      trail
        ..add('storage open')
        ..add('ready');
      trail.dispose();
      await ErrorReports.markCleanExit();
      await storage.flush();
      sent.envelopes.clear();
      await ErrorReports.debugReset();
      ErrorReports.debugDsn = 'https://public@reports.invalid/2';
      ErrorReports.debugTransport = sent;
      await launchAfter(null);
      expect(await messages(), isEmpty);
    });

    test('a launch that sent its own "Slow start" isn\'t reported again', () async {
      final p = previous(foreground: false, steps: const ['storage open'])..slowStartSent = true;
      await launchAfter(p);
      expect(await messages(), isEmpty);
    });
  });

  group('start-up watchdog', () {
    SessionRecord record(DateTime start, DateTime Function() now) =>
        SessionRecord(id: 'x', version: 'v', platform: 'android-tv', started: start, now: now);

    test('fires once at 60 s without a usable screen', () {
      fakeAsync((async) {
        final start = async.getClock(DateTime(2026, 11, 18)).now();
        final r = record(start, () => async.getClock(DateTime(2026, 11, 18)).now());
        final fired = <SlowStartReason>[];
        final trail = StartupTrail(r, launchedAt: start, onSlowStart: fired.add)..start();
        trail.add('storage open');
        async.elapse(const Duration(seconds: 59));
        expect(fired, isEmpty);
        async.elapse(const Duration(seconds: 2));
        expect(fired, [SlowStartReason.noScreen]);
        trail.add('syncing');
        async.elapse(const Duration(minutes: 5));
        expect(fired, hasLength(1), reason: 'once per launch');
        trail.dispose();
      });
    });

    test('fires at 3 minutes of a launch library download', () {
      fakeAsync((async) {
        final clock = async.getClock(DateTime(2026, 11, 18));
        final start = clock.now();
        final r = record(start, clock.now);
        final fired = <SlowStartReason>[];
        final trail = StartupTrail(r, launchedAt: start, onSlowStart: fired.add)..start();
        trail
          ..add('storage open')
          ..add('library read', detail: 'unreadable (FormatException)')
          ..add('syncing');
        expect(r.library, 'unreadable (FormatException)');
        async.elapse(const Duration(minutes: 2, seconds: 59));
        expect(fired, isEmpty, reason: 'the download screen is usable');
        async.elapse(const Duration(seconds: 2));
        expect(fired, [SlowStartReason.libraryDownload]);
        trail.dispose();
      });
    });

    test('a step\'s immediate save carries its crumb', () async {
      final dir = await Directory.systemTemp.createTemp('step_save');
      addTearDown(() => dir.delete(recursive: true));
      final storage = await AppStorage.at(dir);
      final r = SessionRecord(id: 'x', version: 'v', platform: 'android-tv', started: DateTime.now());
      await r.attach(storage);
      final trail = StartupTrail(r,
          launchedAt: r.started,
          onSlowStart: (_) {},
          onCrumb: (m, _) => r.addCrumb(TrailEntry(at: DateTime.now(), category: 'startup', message: m)));
      trail.add('first picture');
      await storage.flush();
      final saved = SessionRecord.fromJson(jsonDecode(await File('${dir.path}/${SessionRecord.file}').readAsString()));
      expect([for (final t in saved!.trail) t.message], ['first picture'], reason: 'no wait for the 3 s throttle');
      r.dispose();
      trail.dispose();
    });

    test('a quick start sends nothing', () {
      fakeAsync((async) {
        final clock = async.getClock(DateTime(2026, 11, 18));
        final start = clock.now();
        final r = record(start, clock.now);
        final fired = <SlowStartReason>[];
        final trail = StartupTrail(r, launchedAt: start, onSlowStart: fired.add)..start();
        trail.add('storage open');
        async.elapse(const Duration(seconds: 2));
        trail.add('syncing');
        async.elapse(const Duration(seconds: 40));
        trail.add('ready');
        expect(trail.closed, isTrue);
        trail.add('settings read');
        expect(r.steps.last.name, 'ready', reason: 'no steps after the launch is done');
        trail.add('first picture');
        expect(r.stage, 'first picture');
        async.elapse(const Duration(minutes: 10));
        expect(fired, isEmpty);
        trail.dispose();
      });
    });
  });

  group('library path', () {
    late Directory dir;
    setUp(() async {
      dir = await Directory.systemTemp.createTemp('library_path');
      IndexBuilder.useIsolate = false;
    });
    tearDown(() async {
      IndexBuilder.useIsolate = true;
      await dir.delete(recursive: true);
    });

    test('missing, corrupt, and a file LibraryIndex.fromJson rejects', () async {
      final path = '${dir.path}/library.json';
      expect((await IndexBuilder.savedRead(path)).path, 'missing');
      await File(path).writeAsString('{"fetchedAt": "2026-11-18T00:00:00Z", "series": [');
      final corrupt = await IndexBuilder.savedRead(path);
      expect(corrupt.path, 'unreadable (FormatException)');
      expect(corrupt.index, isNull, reason: 'treated as missing, as before');
      await File(path).writeAsString('{"series": 5}');
      final rejected = await IndexBuilder.savedRead(path);
      expect(rejected.path, startsWith('unreadable ('));
      expect(rejected.path, isNot(contains('series')), reason: 'the type, never the content');
      expect(() => rejected.index, throwsA(anything), reason: 'still thrown, as before');
    });
  });

  group('memory crumbs', () {
    final t = DateTime(2026, 11, 18);
    MemorySample s({required int availMb, bool low = false}) =>
        MemorySample(at: t, available: availMb << 20, total: 2000 << 20, threshold: 200 << 20, lowMemory: low, rss: 300 << 20);

    test('steady memory: no crumb', () {
      expect(MemoryWatch.crumbFor(null, s(availMb: 900)), isNull);
      expect(MemoryWatch.crumbFor(s(availMb: 900), s(availMb: 850)), isNull);
    });

    test('one crumb when lowMemory flips, each way', () {
      expect(MemoryWatch.crumbFor(s(availMb: 900), s(availMb: 180, low: true)), startsWith('Device low on memory'));
      expect(MemoryWatch.crumbFor(s(availMb: 180, low: true), s(availMb: 170, low: true)), isNull);
      expect(MemoryWatch.crumbFor(s(availMb: 180, low: true), s(availMb: 900)), startsWith('Device memory recovered'));
    });

    test('one crumb when free memory falls under twice the threshold', () {
      expect(MemoryWatch.crumbFor(s(availMb: 900), s(availMb: 390)), startsWith('Device memory near low'));
      expect(MemoryWatch.crumbFor(s(availMb: 390), s(availMb: 350)), isNull, reason: 'not again while under');
    });

    test('Linux: /proc/meminfo', () {
      const meminfo = 'MemTotal:       16000000 kB\nMemFree:          500000 kB\nMemAvailable:    4000000 kB\n';
      final sample = MemoryWatch.linuxSample(meminfo, rss: 1 << 20, at: t);
      expect(sample.total, 16000000 * 1024);
      expect(sample.available, 4000000 * 1024);
      expect(sample.threshold, 16000000 * 1024 ~/ 20);
      expect(sample.lowMemory, isFalse);
    });

    test('a sample every 30 s while in front only', () {
      fakeAsync((async) {
        var samples = 0;
        final crumbs = <String>[];
        final watch = MemoryWatch(
            onSample: (_) => samples++,
            onCrumb: (m, _) => crumbs.add(m),
            sample: () async => s(availMb: 900));
        watch.start();
        async.flushMicrotasks();
        async.elapse(const Duration(seconds: 61));
        expect(samples, 3);
        watch.stop();
        async.elapse(const Duration(minutes: 2));
        expect(samples, 3);
        expect(crumbs, isEmpty);
      });
    });
  });

  test('foreground follows the lifecycle; Android counts only resumed', () async {
    await ErrorReports.debugReset();
    final r = ErrorReports.debugSession = SessionRecord.start(version: 'v', platform: 'linux', recording: true);
    ErrorReports.lifecycleChanged(AppLifecycleState.inactive);
    expect(r.foreground, isTrue, reason: 'a PC window without focus is still in front');
    ErrorReports.lifecycleChanged(AppLifecycleState.hidden);
    expect(r.foreground, isFalse);
    ErrorReports.lifecycleChanged(AppLifecycleState.resumed);
    expect(r.foreground, isTrue);
    expect([for (final t in r.trail) t.message], ['inactive', 'hidden', 'resumed'], reason: 'kept even before the SDK is up');
    await ErrorReports.debugReset();
  });
}

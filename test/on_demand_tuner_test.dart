import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/app_state.dart';
import 'package:nightingale_tv/channels/schedule.dart';
import 'package:nightingale_tv/ondemand/on_demand_schedule.dart';
import 'package:nightingale_tv/playback/tuner.dart';
import 'package:nightingale_tv/server/media_server.dart';

import 'fake_playback.dart';
import 'fixtures.dart';

/// The tuner's on-demand mode (on-demand D1, D6), beside the party mode.
void main() {
  late Directory dir;
  late AppState app;
  late List<String> log;
  late FakeClient client;
  late FakePlayer player;
  late Tuner tuner;
  late DateTime now;

  final library = fakeLibrary(
    // Five channels of a day each (lineup-rewrite): All Shows (India and
    // Juliet), then 2000s Comedy, Drama, Kids and Mystery & Thrills TV.
    shows: {
      'Alpha': 59, 'Beta': 59, 'Gamma': 59, 'Delta': 59, 'Echo': 59, 'Fox': 59, 'Golf': 59, 'Hotel': 59, //
      'India': 50, 'Juliet': 50,
    },
    genres: {
      'Alpha': ['Comedy'],
      'Beta': ['Comedy'],
      'Gamma': ['Drama'],
      'Delta': ['Drama'],
      'Echo': ['Kids'],
      'Fox': ['Kids'],
      'Golf': ['Mystery'],
      'Hotel': ['Mystery'],
    },
    movies: 1,
  );

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('nightingale_tv_on_demand');
    app = await signedInApp(dir, library);
    log = [];
    client = FakeClient(log);
    app.client = client;
    player = FakePlayer(log);
    now = DateTime.now();
    tuner = Tuner(app, player: player, clock: () => now)
      ..prefetch = false
      ..preload = false
      ..sampleEvery = const Duration(hours: 1)
      ..stoppedReportDelay = Duration.zero;
  });

  tearDown(() async {
    tuner.dispose();
    await app.close();
    await app.storage.flush();
    await dir.delete(recursive: true);
  });

  Future<void> settle() => pumpEventQueue();
  Future<void> debounced() => Future<void>.delayed(Tuner.seekDebounce + const Duration(milliseconds: 60));
  OnDemandSchedule from(String id) => OnDemandSchedule.from(app.library, app.library[id]!, now: now);
  List<PlaybackReport> stoppedOf(String id) =>
      [for (final (kind, r) in client.reports) if (kind == 'stopped' && r.itemId == id) r];

  Future<void> onDemand(String id, {Duration at = Duration.zero}) async {
    await tuner.tune(app.channels.first);
    await settle();
    await tuner.playOnDemand(from(id), at: at);
    await settle();
    // The fake player's position stays where it was put.
    player.position = at;
    expect(tuner.status, TunerStatus.playing);
  }

  test('plays from the chosen point, exactly, on its own channel', () async {
    await onDemand('Alpha-e3', at: const Duration(minutes: 5));
    expect(tuner.onDemand, isTrue);
    expect(tuner.channel!.id, Tuner.onDemandChannelId);
    expect(tuner.segment!.item!.id, 'Alpha-e3');
    expect(player.opens.last.start, const Duration(minutes: 5));
    expect(player.opens.last.exact, isTrue);
    expect(tuner.inBreak, isFalse);
  });

  test('the next episode follows with no break', () async {
    await onDemand('Alpha-e3');
    now = tuner.segment!.end;
    await tuner.debugSegmentEnded();
    await settle();
    expect(tuner.segment!.item!.id, 'Alpha-e4');
    expect(tuner.segment!.isBreak, isFalse);
    expect(player.opens.last.start, Duration.zero);
  });

  test('a pause of hours resumes at the paused place (no 4-hour cap), reopening', () async {
    await onDemand('Alpha-e2', at: const Duration(minutes: 10));
    final at = tuner.segment!.positionAt(tuner.viewNow());
    await tuner.pause();
    now = now.add(const Duration(hours: 5));
    final opens = player.opens.length;
    await tuner.resume();
    await settle();
    expect(tuner.onDemand, isTrue);
    expect(player.opens.length, opens + 1, reason: 'a pause of 2 minutes or more reopens');
    expect(player.opens.last.start, at);
    expect(tuner.behind, Duration.zero, reason: 'the anchor moved; nothing is behind');
  });

  test('a short pause resumes the same stream', () async {
    await onDemand('Alpha-e2');
    await tuner.pause();
    now = now.add(const Duration(seconds: 30));
    final opens = player.opens.length;
    await tuner.resume();
    await settle();
    expect(player.opens.length, opens);
    expect(player.paused, isFalse);
  });

  test('seeking anywhere in the item, forward too, moves the anchor', () async {
    await onDemand('Alpha-e2');
    await tuner.onDemandSeek(const Duration(minutes: 18));
    await settle();
    expect(player.seeks.last, const Duration(minutes: 18), reason: 'inside the open file: a plain seek');
    expect(tuner.segment!.positionAt(now), const Duration(minutes: 18));
    // The seek bar covers the whole item.
    final t = tuner.timeline;
    expect(t.to.difference(t.from), app.library['Alpha-e2']!.runtime);
    // Restart goes back to its start.
    await tuner.restart();
    await settle();
    expect(tuner.segment!.positionAt(now), Duration.zero);
  });

  test('skip keys move within the item', () async {
    await onDemand('Alpha-e2', at: const Duration(minutes: 1));
    tuner.skip(const Duration(seconds: 30));
    await debounced();
    await settle();
    expect(tuner.segment!.positionAt(now), const Duration(minutes: 1, seconds: 30));
  });

  test('a paused transcode stops its job after 30 s', () async {
    await app.setPlayback(const PlaybackSettings(transcodeIfNeeded: true, maxKbps: 4000));
    await onDemand('Alpha-e2');
    tuner.pausedJobStop = const Duration(milliseconds: 20);
    await tuner.pause();
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(client.stopped, isNotEmpty);
  });

  test('leaving returns to the channel left, at its live point', () async {
    final ch = app.channels[1];
    await tuner.tune(ch);
    await settle();
    await tuner.playOnDemand(from('Beta-e1'));
    await settle();
    expect(tuner.onDemandReturn!.id, ch.id);
    await tuner.leaveOnDemand();
    await settle();
    expect(tuner.onDemand, isFalse);
    expect(tuner.channel!.id, ch.id);
    expect(tuner.shifted, isFalse);
  });

  test('a channel key leaves on demand', () async {
    await onDemand('Beta-e1');
    final other = app.channels[2];
    await tuner.tune(other);
    await settle();
    expect(tuner.onDemand, isFalse);
    expect(tuner.channel!.id, other.id);
    expect(tuner.previousChannel!.id, app.channels.first.id, reason: 'Last channel goes to the one before on demand');
  });

  test('after the last item the finished event fires', () async {
    await onDemand('movie-1');
    final done = Completer<void>();
    final sub = tuner.onDemandFinished.listen((_) => done.complete());
    now = tuner.segment!.end;
    await tuner.debugSegmentEnded();
    await settle();
    expect(done.isCompleted, isTrue);
    await sub.cancel();
  });

  test('a stop and the app coming back resumes on demand at the same place', () async {
    final ch = app.channels[1];
    await tuner.tune(ch);
    await settle();
    await tuner.playOnDemand(from('Alpha-e2'), at: const Duration(minutes: 7));
    await settle();
    final place = tuner.place!;
    final on = tuner.channel!;
    await tuner.stop();
    now = now.add(const Duration(minutes: 30));
    await tuner.tune(on, at: place);
    await settle();
    expect(tuner.onDemand, isTrue);
    expect(tuner.segment!.item!.id, 'Alpha-e2');
    expect(player.opens.last.start!.inSeconds, closeTo(7 * 60, 1));
    expect(tuner.onDemandReturn!.id, ch.id);
  });

  group('reports (D6)', () {
    test('stopping on demand at 14:20 reports 14:20, not the earlier resume point', () async {
      client.resumeFor = (_) => const Duration(minutes: 3);
      await onDemand('Alpha-e2', at: const Duration(minutes: 14, seconds: 20));
      await tuner.leaveOnDemand();
      await settle();
      await tuner.flushReports();
      final stopped = stoppedOf('Alpha-e2');
      expect(stopped, hasLength(1));
      expect(stopped.single.position.inSeconds, 14 * 60 + 20);
      expect(client.resumeReads, isNot(contains('Alpha-e2')), reason: 'nothing to read on demand');
      expect(app.onDemandHistory.markOf('Alpha-e2')!.position.inSeconds, 14 * 60 + 20);
    });

    test('a channel viewing stopped part way keeps the earlier resume point', () async {
      client.resumeFor = (_) => const Duration(minutes: 3);
      await tuner.tune(app.channels.first);
      await settle();
      // A minute into the program, whatever the time of day: near its end
      // the viewing would count as watched and report the end instead.
      now = tuner.segment!.layoutStart.add(const Duration(minutes: 1));
      await tuner.tune(app.channels[1]);
      await settle();
      await tuner.tune(app.channels.first);
      await settle();
      final id = tuner.segment!.item!.id;
      now = now.add(const Duration(seconds: 30));
      await tuner.tune(app.channels[1]);
      await settle();
      await tuner.flushReports();
      expect(stoppedOf(id).last.position, const Duration(minutes: 3));
    });

    test('played to the end on demand: reported at its end (watched)', () async {
      await onDemand('Alpha-e2');
      now = tuner.segment!.end;
      await tuner.debugSegmentEnded();
      await settle();
      await tuner.flushReports();
      final r = stoppedOf('Alpha-e2').single;
      expect(r.position.inMilliseconds, greaterThanOrEqualTo(r.runtime!.inMilliseconds * 0.9));
      expect(app.onDemandHistory.markOf('Alpha-e2')!.watched, isTrue);
    });

    test('with reporting off nothing is sent, and the local history still has the place', () async {
      await app.setPlayback(const PlaybackSettings(reportPlayback: false));
      await onDemand('Alpha-e2', at: const Duration(minutes: 14, seconds: 20));
      await tuner.leaveOnDemand();
      await settle();
      await tuner.flushReports();
      expect([for (final (_, r) in client.reports) if (r.itemId == 'Alpha-e2') r], isEmpty);
      expect(app.onDemandHistory.markOf('Alpha-e2')!.position.inSeconds, 14 * 60 + 20);
    });
  });

  test('ScheduledProgram identity survives a seek, so a seek is the same viewing', () async {
    await onDemand('Alpha-e2');
    final starts = client.reports.where((r) => r.$1 == 'start').length;
    await tuner.onDemandSeek(const Duration(minutes: 15));
    await settle();
    expect(client.reports.where((r) => r.$1 == 'start').length, starts);
    expect(tuner.segment, isA<ScheduledProgram>());
  });
}

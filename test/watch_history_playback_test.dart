// lineup-rewrite 6.2 (design D7): the playback path records what played
// past 90%, on a channel and on demand, whatever "Update watch status" is;
// channel surfing and music aren't recorded.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/app_state.dart';
import 'package:nightingale_tv/channels/channel.dart';
import 'package:nightingale_tv/channels/schedule.dart';
import 'package:nightingale_tv/library/library_index.dart';
import 'package:nightingale_tv/ondemand/on_demand_schedule.dart';
import 'package:nightingale_tv/playback/tuner.dart';

import 'fake_playback.dart';
import 'fixtures.dart';
import 'lineup_fixture.dart';

void main() {
  late Directory dir;
  late AppState app;
  late FakeClient client;
  late FakePlayer player;
  late Tuner tuner;
  late DateTime now;

  // Laugh Track, Drama Central, Movie Channel and Music Radio.
  LibraryIndex library() {
    final lib = ScenarioLibrary();
    for (var i = 1; i <= 2; i++) {
      lib.show('Com $i', minutes: 22, year: null, genres: const ['Comedy']);
      lib.show('Dra $i', minutes: 22, year: null, genres: const ['Drama']);
    }
    lib.movies('film', 20);
    lib.music('song', 450);
    return lib.build();
  }

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('nightingale_tv_watched');
    app = await signedInApp(dir, library());
    final log = <String>[];
    client = FakeClient(log);
    app.client = client;
    player = FakePlayer(log);
    now = DateTime.now();
    tuner = Tuner(app, player: player, clock: () => now)
      ..prefetch = false
      ..preload = false
      ..sampleEvery = const Duration(hours: 1);
  });

  tearDown(() async {
    tuner.dispose();
    await app.close();
    await app.storage.flush();
    await dir.delete(recursive: true);
  });

  Future<void> settle() => pumpEventQueue();
  Channel channel(String id) => app.channelById(id)!;
  ChannelSchedule scheduleOf(Channel ch) => app.scheduleFor(ch)! as ChannelSchedule;

  /// Tunes [ch] [into] its program on now, which plays from there.
  Future<MediaEntry> tuneInto(Channel ch, {Duration into = const Duration(seconds: 10)}) async {
    final on = scheduleOf(ch).playbackAt(now);
    now = on.start.add(into);
    await tuner.tune(ch);
    await settle();
    return tuner.segment!.item!;
  }

  /// Plays on to the next program, as when the one playing ends.
  Future<void> playToTheEnd() async {
    final next = scheduleOf(tuner.channel!).playbackAt(tuner.segment!.end);
    now = next.start.add(const Duration(milliseconds: 500));
    await tuner.debugSegmentEnded();
    await settle();
  }

  test('a movie watched to the end is recorded, at the time it ended', () async {
    final movie = await tuneInto(channel('auto:movies'));
    expect(movie.kind, MediaKind.movie);
    await playToTheEnd();
    await settle();
    expect(app.watchHistory.at(movie.id), now.toUtc());
    expect(app.lastWatchedOf(movie), now.toUtc());
  });

  test('channel surfing at 10 of 22 minutes is not recorded', () async {
    final episode = await tuneInto(channel('auto:genre:Comedy'), into: const Duration(minutes: 10));
    await tuner.tune(channel('auto:genre:Drama'));
    await settle();
    await tuner.stop();
    await settle();
    expect(app.watchHistory.at(episode.id), isNull);
    expect(app.watchHistory.length, 0);
  });

  test('with watch status off, an episode played to the end is recorded and nothing reaches the server', () async {
    await app.setPlayback(const PlaybackSettings(reportPlayback: false));
    final episode = await tuneInto(channel('auto:genre:Comedy'));
    expect(episode.kind, MediaKind.episode);
    await playToTheEnd();
    await tuner.stop();
    await tuner.flushReports();
    await settle();
    expect(app.watchHistory.at(episode.id), isNotNull);
    expect(client.reports, isEmpty);
    expect(client.resumeReads, isEmpty);
  });

  test('a song played to the end is not recorded', () async {
    final song = await tuneInto(channel('auto:radio'));
    expect(song.kind, MediaKind.song);
    await playToTheEnd();
    await tuner.stop();
    await settle();
    expect(app.watchHistory.at(song.id), isNull);
    expect(app.watchHistory.length, 0);
  });

  test('on demand: stopped past 90% is recorded; stopped before is not', () async {
    await tuner.tune(channel('auto:genre:Comedy'));
    await settle();
    final films = app.library.movies;
    await tuner.playOnDemand(OnDemandSchedule.from(app.library, films[0], now: now), at: const Duration(minutes: 115));
    await settle();
    player.position = const Duration(minutes: 115);
    await tuner.stop();
    await settle();
    expect(app.watchHistory.at(films[0].id), isNotNull);
    await tuner.tune(channel('auto:genre:Comedy'));
    await settle();
    await tuner.playOnDemand(OnDemandSchedule.from(app.library, films[1], now: now), at: const Duration(minutes: 30));
    await settle();
    player.position = const Duration(minutes: 30);
    await tuner.stop();
    await settle();
    expect(app.watchHistory.at(films[1].id), isNull);
  });
}

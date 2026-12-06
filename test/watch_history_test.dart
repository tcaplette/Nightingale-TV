// lineup-rewrite 6 (design D7, D8): what the profile watched, from its
// servers, its SMB shares and the device.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/account/record_codec.dart';
import 'package:nightingale_tv/account/sync_schema.dart';
import 'package:nightingale_tv/app_state.dart';
import 'package:nightingale_tv/backup/backup_archive.dart';
import 'package:nightingale_tv/backup/backup_restorer.dart';
import 'package:nightingale_tv/channels/channel.dart';
import 'package:nightingale_tv/channels/program_block.dart';
import 'package:nightingale_tv/channels/schedule.dart';
import 'package:nightingale_tv/data/app_storage.dart';
import 'package:nightingale_tv/library/watch_history.dart';
import 'package:nightingale_tv/library/library_index.dart';
import 'package:nightingale_tv/library/library_merge.dart';
import 'package:nightingale_tv/server/plex/plex_library.dart';
import 'package:nightingale_tv/server/server_set.dart';
import 'package:nightingale_tv/server/smb/smb_history.dart';
import 'package:nightingale_tv/server/smb/smb_index.dart';
import 'package:nightingale_tv/server/smb/smb_library.dart';
import 'package:nightingale_tv/server/smb/smb_probe.dart';

import 'backup_fixtures.dart';
import 'fixtures.dart';
import 'lineup_fixture.dart';
import 'smb/smb_fakes.dart';

void main() {
  group('last played from the scans (6.1)', () {
    final yesterday = DateTime.utc(2026, 12, 3, 21, 45);

    Map<String, Object?> jellyfinMovie(String id, {Map<String, Object?>? userData, Map<String, String>? ids}) => {
          'Id': id,
          'Name': 'Movie $id',
          'Type': 'Movie',
          'RunTimeTicks': const Duration(minutes: 100).inMicroseconds * 10,
          'LocationType': 'FileSystem',
          'UserData': ?userData,
          'ProviderIds': ?ids,
        };

    test('Jellyfin and Emby: UserData.LastPlayedDate', () {
      final index = LibraryIndex.fromJellyfinItems(seriesItems: [
        {'Id': 's1', 'Name': 'Show', 'Type': 'Series'},
      ], episodeItems: [
        {
          'Id': 'e1', 'Name': 'Pilot', 'Type': 'Episode', 'SeriesId': 's1', 'SeriesName': 'Show', 'IndexNumber': 1,
          'RunTimeTicks': const Duration(minutes: 22).inMicroseconds * 10, 'LocationType': 'FileSystem',
          'UserData': {'PlayCount': 1, 'Played': true, 'LastPlayedDate': '2026-12-03T21:45:00.0000000Z'},
        },
      ], movieItems: [
        // Emby writes it without the fraction.
        jellyfinMovie('m1', userData: {'PlayCount': 2, 'LastPlayedDate': '2026-12-03T21:45:00Z'}),
        // Marked played by hand: played, but when isn't known.
        jellyfinMovie('m2', userData: {'Played': true}),
        jellyfinMovie('m3'),
      ]);
      expect(index['e1']!.lastPlayed!.toUtc(), yesterday);
      expect(index['m1']!.lastPlayed!.toUtc(), yesterday);
      expect((index['m2']!.playCount, index['m2']!.lastPlayed), (1, null));
      expect(index['m3']!.lastPlayed, isNull);
    });

    test('Plex: lastViewedAt', () {
      Map<String, Object?> media() => {
            'Media': [
              {
                'Part': [
                  {'id': 1, 'key': '/library/parts/1/file.mkv'}
                ]
              }
            ]
          };
      final index = libraryIndexFromPlex(movies: [
        {'ratingKey': '9', 'title': 'Heat', 'year': 1995, 'duration': 6000000, 'viewCount': 1,
          'lastViewedAt': yesterday.millisecondsSinceEpoch ~/ 1000, ...media()},
        {'ratingKey': '10', 'title': 'Alien', 'year': 1979, 'duration': 6000000, ...media()},
      ], episodes: [
        {'ratingKey': '20', 'title': 'Pilot', 'grandparentTitle': 'Show', 'grandparentRatingKey': '2', 'parentIndex': 1,
          'index': 1, 'duration': 1320000, 'viewCount': 1, 'lastViewedAt': yesterday.millisecondsSinceEpoch ~/ 1000},
      ], fetchedAt: DateTime(2026));
      expect(index['9']!.lastPlayed!.toUtc(), yesterday);
      expect(index['10']!.lastPlayed, isNull);
      expect(index['20']!.lastPlayed!.toUtc(), yesterday);
    });

    test("SMB: the share history's last watched time, not a part-way stop", () async {
      final dir = await Directory.systemTemp.createTemp('nightingale_tv_smb_last');
      addTearDown(() => dir.delete(recursive: true));
      final history = SmbHistory(await AppStorage.at(dir), serverId: 'nas', deviceFileId: 'tv1');
      await history.record('m|heat|1995', const Duration(minutes: 99), const Duration(minutes: 100), now: yesterday);
      await history.record('m|alien|1979', const Duration(minutes: 20), const Duration(minutes: 100), now: yesterday);
      expect(history.watchedOf('m|heat|1995'), yesterday);
      expect(history.watchedOf('m|alien|1979'), isNull, reason: 'stopped part-way');

      final scan = await SmbScanner(FakeShare({'Movies/Heat (1995).mkv': 1, 'Movies/Alien (1979).mkv': 1}),
          const [SmbMapping('Movies', SmbFolderType.movies)]).scan();
      final items = SmbIndexItems(scan, {
        for (final i in scan.items) i.id: SmbProbe(size: 1, modified: i.modified, duration: const Duration(minutes: 100)),
      }, serverId: 'nas', plays: (i) => i.title == 'Heat' ? 1 : 0, watched: (i) => i.title == 'Heat' ? yesterday : null);
      final index = LibraryIndex.fromJellyfinItems(seriesItems: items.series, episodeItems: items.episodes, movieItems: items.movies);
      expect(index.movies.firstWhere((m) => m.title == 'Heat').lastPlayed!.toUtc(), yesterday);
      expect(index.movies.firstWhere((m) => m.title == 'Alien').lastPlayed, isNull);
    });

    test("several servers: a title's copies keep the newest date", () {
      LibraryIndex part(String? key, String date) {
        final index = LibraryIndex.fromJellyfinItems(seriesItems: const [], episodeItems: const [], movieItems: [
          jellyfinMovie('m1', userData: {'PlayCount': 1, 'LastPlayedDate': date}, ids: const {'Tmdb': '949'}),
        ]);
        return key == null ? index : index.withServerKey((id) => ServerSet.globalId(key, id));
      }

      final merged = mergeLibraries([part(null, '2025-01-01T00:00:00Z'), part('s2', '2026-12-03T21:45:00Z')]);
      expect(merged.movies, hasLength(1));
      expect(merged.movies.single.lastPlayed!.toUtc(), yesterday);
    });

    test('saved as "last"; a library.json from before it loads with none', () {
      final entry = MediaEntry(
          id: 'm1', kind: MediaKind.movie, title: 'M', runtime: const Duration(minutes: 90), playCount: 1, lastPlayed: yesterday);
      final json = entry.toJson();
      expect(json['last'], '2026-12-03T21:45:00.000Z');
      expect(MediaEntry.fromJson(json).lastPlayed!.toUtc(), yesterday);
      final old = {...json}..remove('last');
      expect(MediaEntry.fromJson(old).lastPlayed, isNull);
      expect(MediaEntry.fromJson(old).playCount, 1);
    });
  });

  group('the device history (6.2)', () {
    test('kept per item, the newest time; capped at the newest 20,000', () {
      final dir = Directory.systemTemp.createTempSync('nightingale_tv_history');
      addTearDown(() => dir.deleteSync(recursive: true));
      final history = WatchHistory(AppStorage.existing(dir));
      const movie = MediaEntry(id: 'm1', kind: MediaKind.movie, title: 'M', runtime: Duration(minutes: 90));
      expect(history.record(movie, DateTime.utc(2026, 12, 3)), isTrue);
      expect(history.record(movie, DateTime.utc(2026, 12, 1)), isFalse, reason: 'older');
      expect(history.at('m1'), DateTime.utc(2026, 12, 3));
      for (var i = 0; i < WatchHistory.maxEntries + 5; i++) {
        history.record(MediaEntry(id: 'e$i', kind: MediaKind.episode, title: 'E', runtime: const Duration(minutes: 22)),
            DateTime.utc(2026, 12, 4).add(Duration(seconds: i)));
      }
      expect(history.length, WatchHistory.maxEntries);
      expect(history.at('m1'), isNull, reason: 'the oldest went');
      expect(history.at('e${WatchHistory.maxEntries + 4}'), isNotNull);
    });

    test('last watched is the newer of the device and the server', () {
      final history = WatchHistory(AppStorage.existing(Directory.systemTemp));
      final server = DateTime.utc(2023, 1, 1);
      final movie = MediaEntry(id: 'm1', kind: MediaKind.movie, title: 'M', runtime: const Duration(minutes: 90), lastPlayed: server);
      expect(lastWatched(history, movie), server, reason: 'watched long ago, on the server');
      history.record(movie, DateTime.utc(2026, 12, 3));
      expect(lastWatched(history, movie), DateTime.utc(2026, 12, 3));
    });
  });

  group('Clear watch history (6.3)', () {
    late Directory dir;
    setUp(() async => dir = await Directory.systemTemp.createTemp('nightingale_tv_clear'));
    tearDown(() async => dir.delete(recursive: true));

    test("clearing Mom's history leaves Kids', and server dates still count", () async {
      final lib = ScenarioLibrary()..movies('film', 3);
      final index = lib.build();
      final served = LibraryIndex(
          series: const [],
          episodes: const [],
          movies: [
            for (final m in index.movies)
              MediaEntry(
                  id: m.id,
                  kind: m.kind,
                  title: m.title,
                  runtime: m.runtime,
                  // Rated, so the Kids profile has them too.
                  officialRating: 'G',
                  lastPlayed: m.id == 'film-2' ? DateTime.utc(2026, 11, 1) : null),
          ],
          fetchedAt: DateTime(2026));
      await writeHousehold(dir, momAndKids(), served);
      final h = await openHousehold(dir);
      addTearDown(() async {
        final app = h.app;
        h.leave();
        h.backups?.dispose();
        await app?.close();
      });
      final mom = h.profiles.firstWhere((p) => p.name == 'Mom'), kids = h.profiles.firstWhere((p) => p.name == 'Kids');
      await h.select(kids);
      await h.app!.recordWatched(h.app!.library['film-0']!, DateTime.now());
      await h.select(mom);
      final app = h.app!;
      await app.recordWatched(app.library['film-0']!, DateTime.now());
      await app.recordWatched(app.library['film-2']!, DateTime.now());
      await app.clearWatchHistory();
      expect(app.watchHistory.length, 0);
      expect(app.lastWatchedOf(app.library['film-0']!), isNull);
      expect(app.lastWatchedOf(app.library['film-2']!), DateTime.utc(2026, 11, 1), reason: "the server's date stays");
      expect(app.settings.watchHistoryClearedAt, isNotNull);
      expect(RecordCodec.settings(mom.id, app.settings.toJson()).keys,
          contains(recordId(SyncSchema.setting, '${mom.id}/watchHistoryClearedAt')),
          reason: 'it syncs to the other devices');
      await h.select(kids);
      expect(h.app!.watchHistory.at('film-0'), isNotNull, reason: "Kids' history is untouched");
    });

    test("an offline device's older entries are ignored when they arrive, and pruned", () async {
      final app = await signedInApp(dir, (ScenarioLibrary()..movies('film', 3)).build());
      addTearDown(app.close);
      await app.clearWatchHistory();
      final cleared = app.settings.watchHistoryClearedAt!;
      // Synced from a device that was offline: one from before the clear,
      // one after.
      final arriving = RecordCodec.applySeen(await app.storage.readRaw(WatchHistory.fileName), {
        recordId(SyncSchema.seen, 'p/film-0'): {'at': cleared.subtract(const Duration(hours: 1)).toIso8601String()},
        recordId(SyncSchema.seen, 'p/film-1'): {'at': cleared.add(const Duration(minutes: 1)).toIso8601String()},
      });
      await app.storage.writeJson(WatchHistory.fileName, arriving, fromSync: true);
      await app.reloadSynced({WatchHistory.fileName});
      expect(app.watchHistory.at('film-0'), isNull);
      expect(app.watchHistory.at('film-1'), isNotNull);
      final saved = WatchHistory.decode(await app.storage.readRaw(WatchHistory.fileName));
      expect(saved.keys, ['film-1'], reason: 'the older one is pruned, everywhere it syncs');
    });
  });

  group('backups (6.5)', () {
    test("a backup restores last week's watch history", () async {
      final dir = await Directory.systemTemp.createTemp('nightingale_tv_history_backup');
      addTearDown(() => dir.delete(recursive: true));
      BackupArchive.useIsolate = false;
      addTearDown(() => BackupArchive.useIsolate = true);
      final library = (ScenarioLibrary()..movies('film', 3)).build();
      await writeHousehold(dir, momAndKids(), library);
      final h = await openHousehold(dir);
      addTearDown(() async {
        final app = h.app;
        h.leave();
        h.backups?.dispose();
        await app?.close();
      });
      await h.select(h.profiles.first);
      final lastWeek = DateTime.now().subtract(const Duration(days: 7));
      await h.app!.recordWatched(h.app!.library['film-1']!, lastWeek);
      final bytes = (await h.backups!.build(BackupReason.manual)).bytes;
      expect(BackupArchive.check(bytes).profiles[h.profiles.first.id]!.watchHistory, isNotNull);
      await h.app!.clearWatchHistory();
      await h.app!.storage.writeJson(WatchHistory.fileName, WatchHistory.encode(const {}));
      await BackupRestorer(h, signOut: (s) async {}).restore(bytes);
      await pumpEventQueue();
      await h.select(h.profiles.first);
      expect(h.app!.watchHistory.at('film-1'), lastWeek.toUtc());
    });
  });

  group('reordering for watched programs (7)', () {
    late Directory dir;
    late AppState app;
    setUp(() async {
      dir = await Directory.systemTemp.createTemp('nightingale_tv_reorder');
      // Records don't start a reorder by themselves here.
      AppState.reorderDelay = const Duration(days: 1);
    });
    tearDown(() async {
      AppState.reorderDelay = const Duration(minutes: 5);
      await app.close();
      await app.storage.flush();
      await dir.delete(recursive: true);
    });

    ChannelSchedule scheduleOf(Channel ch) => app.scheduleFor(ch)! as ChannelSchedule;
    List<ScheduledProgram> guide(Channel ch, DateTime from, DateTime to) =>
        [for (final p in scheduleOf(ch).programsBetween(from, to)) if (p.item != null) p];
    String text(List<ScheduledProgram> programs) => [for (final p in programs) '${p.start} ${p.item!.id}'].join('\n');

    /// 40 movies of 2 hours: an 80-hour rotation on Movie Channel.
    Future<Channel> movieChannel() async {
      app = await signedInApp(dir, (ScenarioLibrary()..movies('film', 40)).build());
      return app.channelById('auto:movies')!;
    }

    test('a movie watched last night airs only after the channel\'s other 39', () async {
      final ch = await movieChannel();
      final now = DateTime.now();
      final hold = now.add(AppState.reorderHold);
      final before = guide(ch, now, now.add(const Duration(days: 4)));
      // One that would air again in about 3 days.
      final movie = before.lastWhere((p) => p.start.isAfter(now.add(const Duration(days: 2)))).item!;
      await app.recordWatched(movie, now.subtract(const Duration(hours: 12)));
      await app.reorderForWatched([ch], now: now);
      final after = guide(ch, now, now.add(const Duration(days: 5)));
      expect(text(after.where((p) => p.start.isBefore(hold)).toList()), text(before.where((p) => p.start.isBefore(hold)).toList()),
          reason: 'the program on the air and the next 6 hours keep their times');
      final next = after.indexWhere((p) => p.item!.id == movie.id && !p.start.isBefore(hold));
      expect(next, greaterThan(0));
      expect({for (final p in after.take(next)) p.item!.id}, hasLength(39), reason: 'every other movie first');
    });

    test('nothing recent leaves the channel untouched', () async {
      final ch = await movieChannel();
      final playlist = [...ch.playlist], anchor = ch.anchor;
      await app.reorderForWatched([ch]);
      expect(ch.playlist, playlist);
      expect(ch.anchor, anchor);
    });

    test('everything recent: oldest watched first', () async {
      final ch = await movieChannel();
      final now = DateTime.now();
      final ids = [...ch.playlist];
      // Watched within the week, in reverse playlist order.
      for (final (i, id) in ids.indexed) {
        await app.recordWatched(app.library[id]!, now.subtract(Duration(hours: 1 + i * 3)));
      }
      await app.reorderForWatched([ch], now: now);
      final hold = now.add(AppState.reorderHold);
      final rest = [
        for (final p in guide(ch, hold, hold.add(const Duration(days: 3))))
          if (!p.start.isBefore(hold)) p.item!,
      ];
      final watched = [for (final e in rest.take(30)) app.lastWatchedOf(e)!];
      for (var i = 1; i < watched.length; i++) {
        expect(watched[i].isAfter(watched[i - 1]), isTrue, reason: 'at $i');
      }
    });

    test('episodes 4 and 5 watched: the channel airs 3, then 6; 4 and 5 come back at the end of the show\'s turn', () async {
      // 90s TV: two shows in airing order, no dayparts.
      app = await signedInApp(dir, (ScenarioLibrary()
            ..show('One', episodes: 80, minutes: 22, year: 1995)
            ..show('Two', episodes: 80, minutes: 22, year: 1996))
          .build());
      final ch = app.channelById('auto:decade:1990')!;
      expect(ch.order, PlaybackOrder.cyclic);
      final now = DateTime.now();
      final hold = now.add(AppState.reorderHold);
      List<String> ones(DateTime from) => [
            for (final p in guide(ch, from, from.add(const Duration(days: 5))))
              if (p.item!.seriesKey == 'one|1995' && !p.start.isBefore(from)) p.item!.id,
          ];
      final upcoming = ones(hold);
      final (e3, e4, e5, e6) = (upcoming[0], upcoming[1], upcoming[2], upcoming[3]);
      final yesterday = now.subtract(const Duration(days: 1));
      await app.recordWatched(app.library[e4]!, yesterday);
      await app.recordWatched(app.library[e5]!, yesterday.add(const Duration(minutes: 30)));
      final before = guide(ch, now, hold);
      await app.reorderForWatched([ch], now: now);
      expect(text(guide(ch, now, hold)), text(before), reason: 'nothing changes before the hold');
      final after = ones(hold);
      expect(after.take(2), [e3, e6]);
      final rotation = app.library.episodesBySeries['one|1995']!.length;
      expect(after.indexOf(e4), greaterThan(after.indexOf(e6)));
      expect(after.indexOf(e5), after.indexOf(e4) + 1, reason: 'oldest watched first');
      expect(after.indexOf(e4), lessThan(rotation), reason: "at the end of the show's turn in this rotation");
    });

    test('watched at 8 PM: tonight\'s airing within 6 hours stays; the one after them moves', () async {
      // A custom channel of 40 movies, with the user's block tonight that
      // plays the western among them too.
      final lib = ScenarioLibrary()
        ..movies('film', 39)
        ..movies('western', 1, genres: const ['Western']);
      app = await signedInApp(dir, lib.build());
      final ch = await app.createCustomChannel('Mine', const ChannelSource(includeEpisodes: false, includeMovies: true));
      final today = DateTime.now();
      final now = DateTime(today.year, today.month, today.day, 20);
      await app.saveBlock(ProgramBlock(
        id: 'westerns',
        title: 'Westerns',
        channelId: ch.id,
        days: {1, 2, 3, 4, 5, 6, 7},
        startMinute: 23 * 60,
        endMinute: 0,
        source: const ChannelSource(genres: ['Western'], includeEpisodes: false, includeMovies: true),
        order: PlaybackOrder.random,
        playlist: const [],
        anchor: DateTime(today.year, today.month, today.day),
      ));
      final hold = now.add(AppState.reorderHold);
      final western = app.library['western-0']!;
      // Where the loop has it after the hold, if it's there within 3 days.
      final before = guide(ch, now, now.add(const Duration(days: 3)));
      final tonight = before.firstWhere((p) => p.item!.id == western.id && p.blockTitle != null);
      expect(tonight.start, DateTime(today.year, today.month, today.day, 23));
      final loop = before.firstWhere((p) => p.item!.id == western.id && p.blockTitle == null && !p.start.isBefore(hold),
          orElse: () => before.last);
      await app.recordWatched(western, now);
      await app.reorderForWatched([ch], now: now);
      final after = guide(ch, now, now.add(const Duration(days: 3)));
      expect(after.firstWhere((p) => p.start == tonight.start).item!.id, western.id, reason: '11 PM: within the hold, stays');
      if (loop.item!.id == western.id) {
        expect(after.firstWhere((p) => p.start == loop.start).item!.id, isNot(western.id), reason: 'after the hold: replaced');
      }
      // In the loop it airs only after the other 39.
      final ahead = [for (final p in after) if (p.blockTitle == null && !p.start.isBefore(hold)) p.item!.id];
      final at = ahead.indexOf(western.id);
      expect(at < 0 || {...ahead.take(at)}.length == 39, isTrue);
    });

    test('an Evening block reorders from its first airing after the hold; the ones before stay', () async {
      final lib = ScenarioLibrary();
      for (var i = 1; i <= 3; i++) {
        lib.show('Comedy $i', year: null, genres: const ['Comedy']);
      }
      lib.show('Drama 1', year: null, genres: const ['Drama']);
      lib.show('Drama 2', year: null, genres: const ['Drama']);
      lib.movies('comedy', 80, genres: const ['Comedy']);
      app = await signedInApp(dir, lib.build());
      // The generated blocks are made with the lineup.
      await app.resetChannels();
      final ch = app.channelById('auto:genre:Comedy')!;
      final evening = app.blocks.firstWhere((b) => b.id == 'lineup:evening:auto:genre:Comedy');
      final today = DateTime.now();
      final now = DateTime(today.year, today.month, today.day, 15);
      final hold = now.add(AppState.reorderHold);
      List<ScheduledProgram> movies(DateTime from, int days) =>
          [for (final p in guide(ch, from, from.add(Duration(days: days)))) if (p.item!.kind == MediaKind.movie) p];
      final before = movies(now, 1);
      // A movie of tomorrow evening's.
      final tomorrow = DateTime(today.year, today.month, today.day + 1, 18);
      final movie = movies(tomorrow, 1).first.item!;
      await app.recordWatched(movie, now.subtract(const Duration(days: 1)));
      await app.reorderForWatched([ch], now: now);
      expect(text(movies(now, 1).where((p) => p.start.isBefore(tomorrow)).toList()),
          text(before.where((p) => p.start.isBefore(tomorrow)).toList()),
          reason: "tonight's evening (it starts before the hold) stays");
      // From tonight's evening on, every other movie of the evening airs
      // before it does again.
      final ahead = movies(now, 30);
      final next = ahead.indexWhere((p) => p.item!.id == movie.id);
      expect({for (final p in ahead.take(next)) p.item!.id}.length, evening.playlist.length - 1,
          reason: 'every other movie of the evening first');
      expect(hold.isBefore(tomorrow), isTrue);
    });

    test("a Daytime lineup keeps its show order and skips a show's recent episodes", () async {
      final lib = ScenarioLibrary();
      lib.show('Big', episodes: 80, minutes: 22, year: null, genres: const ['Drama']);
      lib.show('Small', episodes: 30, minutes: 22, year: null, genres: const ['Drama']);
      lib.show('Other', episodes: 70, minutes: 22, year: null, genres: const ['Drama']);
      app = await signedInApp(dir, lib.build());
      await app.resetChannels();
      final ch = app.channelById('auto:genre:Drama')!;
      final daytime = app.blocks.firstWhere((b) => b.id == 'lineup:daytime:auto:genre:Drama');
      expect(daytime.lineup, isNotEmpty);
      final show = daytime.lineup.first.seriesKey;
      final today = DateTime.now();
      final now = DateTime(today.year, today.month, today.day, 3);
      final tomorrow = DateTime(today.year, today.month, today.day + 1, 6);
      List<ScheduledProgram> day(DateTime at) => [
            for (final p in guide(ch, at, at.add(const Duration(hours: 12))))
              if (p.blockTitle != null) p,
          ];
      final todayBefore = day(DateTime(today.year, today.month, today.day, 6));
      // Tomorrow's episodes of the show that today's Daytime doesn't show
      // (the one its end cuts off airs in full tomorrow, where it is).
      final todayIds = {for (final p in todayBefore) p.item!.id};
      final planned = [for (final p in day(tomorrow)) if (p.item!.seriesKey == show && !todayIds.contains(p.item!.id)) p.item!];
      await app.recordWatched(planned[0], now.subtract(const Duration(days: 1)));
      await app.recordWatched(planned[1], now.subtract(const Duration(days: 1)));
      await app.reorderForWatched([ch], now: now);
      expect(text(day(DateTime(today.year, today.month, today.day, 6))), text(todayBefore),
          reason: "today's Daytime starts within the hold: unchanged");
      final after = day(tomorrow);
      expect({for (final p in after) p.item!.seriesKey}, {for (final s in daytime.lineup) s.seriesKey},
          reason: 'the same shows, in their slots');
      final shown = [for (final p in after) if (p.item!.seriesKey == show && !todayIds.contains(p.item!.id)) p.item!.id];
      expect(shown.first, planned[2].id, reason: 'the recent episodes are skipped');
      expect(shown, isNot(contains(planned[0].id)));
      expect(shown, isNot(contains(planned[1].id)));
    });

    test("shared and music channels aren't reordered", () async {
      final lib = ScenarioLibrary()..movies('film', 40)..music('song', 450);
      app = await signedInApp(dir, lib.build());
      final shared = await app.createCustomChannel('Friend', const ChannelSource(includeEpisodes: false, includeMovies: true));
      shared.share = const ShareLink(id: 'share-1', role: ShareRole.incoming);
      final radio = app.channelById('auto:radio')!;
      final now = DateTime.now();
      for (final id in shared.playlist) {
        await app.recordWatched(app.library[id]!, now.subtract(const Duration(hours: 1)));
      }
      app.watchHistory.record(app.library[radio.playlist.last]!, now);
      final shared0 = [...shared.playlist], radio0 = [...radio.playlist];
      final anchors = (shared.anchor, radio.anchor);
      await app.reorderForWatched([shared, radio], now: now);
      expect(shared.playlist, shared0);
      expect(radio.playlist, radio0);
      expect((shared.anchor, radio.anchor), anchors);
      expect(app.channelById('auto:movies')!.playlist, isNotEmpty);
    });

    test('two records within 5 minutes give one reorder; a synced record from another device gives none', () async {
      final ch = await movieChannel();
      AppState.reorderDelay = const Duration(milliseconds: 100);
      final now = DateTime.now();
      await app.recordWatched(app.library[ch.playlist[20]]!, now);
      await app.recordWatched(app.library[ch.playlist[30]]!, now);
      await Future<void>.delayed(const Duration(milliseconds: 400));
      expect(app.debugReorders, 1);
      // Another device's record arrives.
      final arriving = RecordCodec.applySeen(await app.storage.readRaw(WatchHistory.fileName), {
        recordId(SyncSchema.seen, 'p/${ch.playlist[10]}'): {'at': now.toUtc().toIso8601String()},
      });
      await app.storage.writeJson(WatchHistory.fileName, arriving, fromSync: true);
      await app.reloadSynced({WatchHistory.fileName});
      await Future<void>.delayed(const Duration(milliseconds: 400));
      expect(app.watchHistory.at(ch.playlist[10]), isNotNull, reason: 'counted');
      expect(app.debugReorders, 1, reason: 'no reorder for it here');
    });
  });
}

// multi-server-memory: an added server is scanned on its own (D1), parts are
// saved by the build's worker and merged in a worker from disk (D2),
// library.json is streamed (D3), and timed refreshes wait while memory is
// short (D4).
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/app_state.dart';
import 'package:nightingale_tv/data/app_storage.dart';
import 'package:nightingale_tv/channels/channel.dart';
import 'package:nightingale_tv/library/index_builder.dart';
import 'package:nightingale_tv/library/library_index.dart';
import 'package:nightingale_tv/l10n/tr.dart';
import 'package:nightingale_tv/library/library_merge.dart';
import 'package:nightingale_tv/library/pool_root.dart';
import 'package:nightingale_tv/platform/memory_pressure.dart';
import 'package:nightingale_tv/profiles/profile.dart' show ratingRank;
import 'package:nightingale_tv/server/plex/plex_library.dart';
import 'package:nightingale_tv/server/server_set.dart';

import 'fixtures.dart';
import 'library_merge_reference.dart';
import 'lineup_fixture.dart';
import 'multi_server_fakes.dart';

String s2(String id) => ServerSet.globalId('s2', id);

/// An index as saved, without the time it was built.
String _saved(LibraryIndex index) => jsonEncode({...index.toJson()}..remove('fetchedAt'));

/// [items] as a server's index, with provider ids for [ids]' items.
LibraryIndex _index(FakeItems items, {Map<String, String> tvdb = const {}}) => LibraryIndex.fromJellyfinItems(
      seriesItems: items.series,
      episodeItems: [
        for (final e in items.episodes) {...e, if (tvdb[e['Id']] case final t?) 'ProviderIds': {'Tvdb': t}}
      ],
      movieItems: items.movies,
      fetchedAt: DateTime(2026),
    );

/// A random server part for the merge's equivalence (seeded): shows and
/// movies drawn from a shared pool of titles, so parts overlap the way
/// mirrors and partial copies do, with provider ids that agree, disagree or
/// are missing, and home videos.
LibraryIndex _randomPart(Random r, String key) {
  const shows = ['Alpha', 'Beta', 'Gamma', 'Delta', 'Echo', 'Foxtrot', 'Golf', 'Hotel'];
  const titles = ['Heat', 'Alien', 'Up', 'Big', 'Jaws', 'Fargo', 'Clue', 'Rocky', 'Tron', 'Speed'];
  final series = <Map<String, Object?>>[];
  final episodes = <Map<String, Object?>>[];
  final movies = <Map<String, Object?>>[];
  for (final show in shows) {
    if (r.nextInt(3) == 0) continue;
    final year = r.nextInt(4) == 0 ? null : 2000 + r.nextInt(2);
    series.add({
      'Id': '$key-series-$show',
      'Name': show,
      'Type': 'Series',
      'ProductionYear': ?year,
      'Genres': [if (r.nextBool()) 'Comedy' else 'Drama'],
      if (r.nextBool()) 'ProviderIds': {'Tvdb': 'show-$show'},
    });
    for (var i = 1; i <= 1 + r.nextInt(8); i++) {
      episodes.add({
        'Id': '$key-$show-e$i',
        'Name': '$show $i',
        'Type': 'Episode',
        'SeriesId': '$key-series-$show',
        'SeriesName': show,
        'ParentIndexNumber': r.nextInt(5) == 0 ? null : 1,
        'IndexNumber': r.nextInt(5) == 0 ? null : i,
        'RunTimeTicks': const Duration(minutes: 22).inMicroseconds * 10,
        'LocationType': 'FileSystem',
        'UserData': {'PlayCount': r.nextInt(4)},
        'DateCreated': '2024-0${1 + r.nextInt(9)}-01T00:00:00.0000000Z',
        if (r.nextInt(3) > 0) 'ProviderIds': {'Tvdb': r.nextInt(6) == 0 ? 'other-$key-$show-$i' : '$show-$i'},
      });
    }
  }
  for (final title in titles) {
    if (r.nextBool()) continue;
    movies.add({
      'Id': '$key-movie-$title',
      'Name': title,
      'Type': 'Movie',
      'ProductionYear': r.nextInt(4) == 0 ? null : 1980 + r.nextInt(2),
      'RunTimeTicks': const Duration(minutes: 95).inMicroseconds * 10,
      'LocationType': 'FileSystem',
      if (r.nextBool()) 'ProviderIds': {'Tmdb': r.nextInt(5) == 0 ? 'x-$key-$title' : 'tmdb-$title'},
    });
  }
  final index = LibraryIndex.fromJellyfinItems(
      seriesItems: series, episodeItems: episodes, movieItems: movies, fetchedAt: DateTime(2026, 1, 1 + r.nextInt(20)));
  return key == ServerSet.mainKey ? index : index.withServerKey((id) => ServerSet.globalId(key, id));
}

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('multi_scans'));
  tearDown(() {
    // A test that made the parts folder read-only gives it back first.
    final parts = Directory('${dir.path}/library_parts');
    if (parts.existsSync()) Process.runSync('chmod', ['755', parts.path]);
    dir.deleteSync(recursive: true);
  });

  final alpha = fakeItems(shows: const {'Alpha': 30, 'Beta': 24}, movies: 2);

  Future<(AppState, FakeServer)> start({MemoryPressure? pressure, Duration libraryAge = Duration.zero}) async {
    final home = FakeServer('Home', items: alpha, serverId: 'home');
    final app = await signedInApp(dir, _index(alpha), libraryAge: libraryAge);
    app.client = home.client;
    app.session = home.session;
    return (app, home);
  }

  group('an added server is scanned on its own (D1)', () {
    test('a mirror added by its own scan becomes alternates; ids and programs stay', () async {
      final (app, home) = await start();
      addTearDown(app.close);
      final now = DateTime.now();
      String? onAir(DateTime t) => app.scheduleFor(app.channels.first)?.programAt(t).item?.id;
      final times = [for (var m = 0; m < 600; m += 37) now.add(Duration(minutes: m))];
      final before = [for (final t in times) onAir(t)];
      final mirror = FakeServer('Mirror', items: renamed(alpha, 'x'), url: 'https://mirror.example', serverId: 'mirror');
      final status = <String>[];
      void listen() => status.add(app.syncStatus);
      app.addListener(listen);
      await app.addServer(mirror.session, mirror.client);
      await app.scansDone;
      app.removeListener(listen);
      expect(home.requests, isEmpty, reason: 'only the added server is scanned');
      expect(mirror.requests.where((r) => r.startsWith('/Items')), isNotEmpty);
      expect(app.library.episodes.length, 54);
      expect(app.library['Alpha-e1']!.alternates.single.id, 's2~xAlpha-e1');
      expect([for (final t in times) onAir(t)], before);
      // The scan status names the added server only.
      expect(status.where((s) => s.contains('Mirror')), isNotEmpty);
      expect(status.where((s) => s.contains('Home') || s.contains(' of ')), isEmpty);
    });

    test('a server with no saved part adds nothing to another server\'s scan', () async {
      final (app, home) = await start();
      addTearDown(app.close);
      final never = FakeServer('Never', items: renamed(fakeItems(shows: const {'Zed': 4}), 'n'), url: 'https://n.example', serverId: 'n');
      await app.addServer(never.session, never.client, refresh: false);
      final third = FakeServer('Third', items: renamed(fakeItems(shows: const {'Delta': 3}), 'd'), url: 'https://d.example', serverId: 'd');
      await app.addServer(third.session, third.client);
      await app.scansDone;
      expect(never.requests, isEmpty);
      expect(home.requests, isEmpty);
      expect(app.library.episodes.where((e) => e.id.startsWith('s2~')), isEmpty);
      expect(app.library['s3~dDelta-e1'], isNotNull);
      expect(app.library['Alpha-e1'], isNotNull, reason: "the main server's items, from its saved part");
    });

    test('a server added during a refresh is scanned after it', () async {
      final (app, home) = await start();
      addTearDown(app.close);
      final second = FakeServer('Second', items: renamed(fakeItems(shows: const {'Gamma': 4}), 'g'), url: 'https://g.example', serverId: 'g');
      await app.addServer(second.session, second.client);
      await app.scansDone;
      home.delay = const Duration(milliseconds: 40);
      final refresh = app.refreshLibrary(background: true);
      expect(app.isRefreshingLibrary, isTrue);
      final third = FakeServer('Third', items: renamed(fakeItems(shows: const {'Delta': 3}), 'd'), url: 'https://d.example', serverId: 'd');
      await app.addServer(third.session, third.client);
      // The refresh under way didn't list it: its scan waits for it.
      expect(third.requests, isEmpty);
      await refresh;
      await app.scansDone;
      expect(third.requests.where((r) => r.startsWith('/Items')), isNotEmpty);
      expect(app.library['s3~dDelta-e1'], isNotNull);
      expect(app.library['s2~gGamma-e1'], isNotNull);
      expect(app.library['Alpha-e1'], isNotNull);
    });

    test('a server removed during a refresh is gone from the library once the refreshes end', () async {
      final (app, home) = await start();
      addTearDown(app.close);
      final other = FakeServer('Plex', items: renamed(fakeItems(shows: const {'Zed': 4}), 'p'), url: 'https://plex.example', serverId: 'p');
      await app.addServer(other.session, other.client);
      await app.scansDone;
      expect(app.library['s2~pZed-e1'], isNotNull);
      // A refresh over both servers has merged them, and is building the
      // channels, when Plex is removed.
      Future<void>? removing;
      var scanned = false;
      void building() {
        if (app.syncStatus != tr.buildingChannels) scanned = true;
        if (scanned && removing == null && app.syncStatus == tr.buildingChannels) removing = app.removeServer('s2');
      }

      app.addListener(building);
      final refresh = app.refreshLibrary(background: true);
      await refresh;
      app.removeListener(building);
      expect(removing, isNotNull, reason: 'removed while channels were built');
      await removing;
      await app.scansDone;
      expect(app.servers.multiple, isFalse);
      expect(app.library.episodes.where((e) => e.id.startsWith('s2~')), isEmpty);
      expect(app.allChannels.expand((c) => c.playlist).where((id) => id.startsWith('s2~')), isEmpty);
    });

    test('removing a server whose folders are in a pool and a channel leaves the main server scanning on its own', () async {
      final (app, home) = await start();
      addTearDown(app.close);
      final other = FakeServer('Plex', items: renamed(fakeItems(shows: const {'Zed': 4}), 'p'), url: 'https://plex.example', serverId: 'p')
        ..collection = ['pZed-e1', 'pZed-e2'];
      await app.addServer(other.session, other.client);
      await app.scansDone;
      // A pool and a custom channel from both servers.
      final pool = await app.createPool();
      await app.setPoolRoots(pool, const [
        PoolRoot(itemId: 's2~ads', libraryId: 's2~tv', label: 'Plex ads'),
        PoolRoot(itemId: 'box', libraryId: 'tv', label: 'Home box'),
      ]);
      await app.scansDone;
      final custom = await app.createCustomChannel(
          'Both',
          ChannelSource(roots: const [
            PoolRoot(itemId: 's2~box', libraryId: 's2~tv', label: 'Plex box'),
            PoolRoot(itemId: 'series-Alpha', libraryId: 'tv', label: 'Alpha'),
          ]));
      expect(custom.playlist.where((id) => id.startsWith('s2~')), isNotEmpty);
      await app.removeServer('s2');
      await app.scansDone;
      expect(app.syncError, isNull, reason: 'the main server is asked only about its own folders');
      expect(app.library.episodes.where((e) => e.id.startsWith('s2~')), isEmpty);
      expect(app.allChannels.expand((c) => c.playlist).where((id) => id.startsWith('s2~')), isEmpty);
      expect(home.requests.where((r) => r.contains('~') || r.contains('%7E')), isEmpty);
      // Its folders show as not found; the main server's don't.
      expect(app.rootMissing(const PoolRoot(itemId: 's2~box', libraryId: 's2~tv', label: 'Plex box')), isTrue);
      expect(app.library.missingRoots, isNot(contains('Alpha-e1')));
      expect(app.rootMissing(const PoolRoot(itemId: 'Alpha-e1', libraryId: 'tv', label: 'Alpha 1')), isFalse);
    });

    test('Refresh library asked for during an added server\'s scan runs after it, over every server', () async {
      final (app, home) = await start();
      addTearDown(app.close);
      final second = FakeServer('Second', items: renamed(fakeItems(shows: const {'Gamma': 4}), 'g'), url: 'https://g.example', serverId: 'g')
        ..delay = const Duration(milliseconds: 30);
      await app.addServer(second.session, second.client);
      await app.refreshLibrary();
      expect(home.requests.where((r) => r.startsWith('/Items')), isNotEmpty);
      expect(app.isRefreshingLibrary, isFalse);
    });
  });

  group('parts saved by the worker, merged in a worker (D2)', () {
    final fixture = FixtureLibrary.standard().copyWith(movies: {'Comedy': 3});

    for (final key in [null, 's2']) {
      test('a Jellyfin part saved by the worker is byte-identical to the old path (${key ?? 'main'})', () async {
        final j = fixture.jellyfin();
        final path = '${dir.path}/library_parts/${key ?? 'main'}.json';
        final target = IndexFinish(partPath: path, key: key);
        final roots = (found: {'box': {j.episodes.first['Id']! as String}}, missing: {'gone'});
        final index = await IndexBuilder.jellyfin(
            seriesItems: j.series, episodeItems: j.episodes, movieItems: j.movies, roots: roots, finish: target);
        expect(target.written, isTrue);
        expect(index.roots, {'box'}, reason: 'roots applied in the worker');
        final old = key == null ? index : index.withServerKey((id) => ServerSet.globalId(key, id));
        expect(File(path).readAsBytesSync(), utf8.encode(jsonEncode(old.toJson())));
      });
    }

    test('a scan\'s rating limit and availability, applied by its worker, equal the main isolate\'s', () async {
      final j = fixture.jellyfin();
      final at = DateTime(2026, 12, 3, 20);
      final direct = LibraryIndex.fromJellyfinItems(seriesItems: j.series, episodeItems: j.episodes, movieItems: j.movies);
      final known = {direct.episodes.first.id: DateTime.utc(2025, 1, 2), direct.episodes.last.id: DateTime(2025, 3, 4)};
      final had = LibraryIndex(
          series: const [],
          episodes: [for (final e in direct.episodes) if (known[e.id] case final t?) e.withAvailableAt(t)],
          movies: const [],
          fetchedAt: at);
      for (final rank in [null, ratingRank('TV-PG')!]) {
        for (final first in [true, false]) {
          final finish = IndexFinish(
              maxRank: rank,
              scanTime: at,
              availability: first ? null : (ids: known.keys.toList(), times: known.values.toList()));
          final index =
              await IndexBuilder.jellyfin(seriesItems: j.series, episodeItems: j.episodes, movieItems: j.movies, finish: finish);
          expect(finish.applied, isTrue);
          expect(finish.written, isFalse, reason: 'no part asked for');
          var main = rank == null ? direct : direct.restrictedTo(rank);
          main = main.withAvailability(first ? null : had, at);
          expect(_saved(index), _saved(main), reason: 'rank $rank, first scan $first');
        }
      }
    });

    test('a Plex part too', () async {
      final p = fixture.plex();
      final path = '${dir.path}/library_parts/s3.json';
      final target = IndexFinish(partPath: path, key: 's3');
      final index = await IndexBuilder.plex(shows: p.shows, episodes: p.episodes, movies: p.movies, finish: target);
      expect(index.episodes.first.id.contains('~'), isFalse, reason: "the scan keeps the server's own ids");
      expect(File(path).readAsBytesSync(),
          utf8.encode(jsonEncode(index.withServerKey((id) => ServerSet.globalId('s3', id)).toJson())));
      expect(_saved(libraryIndexFromPlex(shows: p.shows, episodes: p.episodes, movies: p.movies)), _saved(index));
    });

    test('a part the worker can\'t write is reported, and the file before stands', () async {
      final j = fixture.jellyfin();
      final folder = Directory('${dir.path}/library_parts')..createSync();
      final path = '${folder.path}/s2.json';
      File(path).writeAsStringSync('{"before":true}');
      Process.runSync('chmod', ['555', folder.path]);
      final target = IndexFinish(partPath: path, key: 's2');
      await IndexBuilder.jellyfin(seriesItems: j.series, episodeItems: j.episodes, movieItems: j.movies, finish: target);
      expect(target.written, isFalse);
      expect(target.writeError, contains('Permission denied'));
      expect(File(path).readAsStringSync(), '{"before":true}');
    });

    Future<String> write(LibraryIndex part, String name) async {
      final path = '${dir.path}/$name.json';
      await File(path).writeAsString(jsonEncode(part.toJson()));
      return path;
    }

    test('the merge worker equals mergeLibraries on the multi-server fixtures', () async {
      final a = _index(alpha, tvdb: {'Alpha-e3': '33'});
      final b = _index(renamed(alpha, 'x'), tvdb: {'xAlpha-e3': '33'}).withServerKey(s2);
      final c = _index(renamed(fakeItems(shows: const {'Gamma': 4, 'Alpha': 3}), 'p'))
          .withServerKey((id) => ServerSet.globalId('s3', id));
      final paths = [await write(a, 'main'), await write(b, 's2'), await write(c, 's3')];
      final read = [for (final p in paths) (await IndexBuilder.saved(p, rekey: true))!];
      for (final kept in [null, keptIds(b), <String>{}]) {
        final merged = await IndexBuilder.merge(paths, kept: kept?.toList());
        final reference = referenceMerge(read, kept: kept);
        expect(_saved(merged!), _saved(reference), reason: 'kept: ${kept?.length}');
        expect(_saved(mergeLibraries(read, kept: kept)), _saved(reference));
      }
      // The rating limit and availability, applied in the worker, as on
      // the main isolate.
      final at = DateTime(2026, 12, 3, 20);
      final known = {'Alpha-e1': DateTime.utc(2025, 1, 2), 'Beta-e2': DateTime(2025, 3, 4)};
      final had = LibraryIndex(
          series: const [],
          episodes: [
            for (final e in a.episodes) if (known[e.id] case final t?) e.withAvailableAt(t),
          ],
          movies: const [],
          fetchedAt: at);
      for (final rank in [null, ratingRank('TV-PG')!]) {
        final worker = await IndexBuilder.merge(paths,
            kept: keptIds(a).toList(), maxRank: rank, scanTime: at, availability: (ids: known.keys.toList(), times: known.values.toList()));
        var main = referenceMerge(read, kept: keptIds(a));
        if (rank != null) main = main.restrictedTo(rank);
        main = main.withAvailability(had, at);
        expect(_saved(worker!), _saved(main), reason: 'rank $rank');
        final first = await IndexBuilder.merge(paths, scanTime: at);
        expect(_saved(first!), _saved(referenceMerge(read).withAvailability(null, at)));
      }
      // A YouTube catalog in memory goes in as it is, in its place.
      final yt = LibraryIndex(series: const [], episodes: const [], movies: const [], fetchedAt: DateTime(2026), youtubeVideos: [
        const MediaEntry(id: 's4~vid1', kind: MediaKind.youtubeVideo, title: 'Clip', runtime: Duration(minutes: 3), seriesKey: 'yt:c1'),
      ]);
      final withYt = await IndexBuilder.merge([paths[0], yt, paths[1]], kept: keptIds(a).toList());
      expect(_saved(withYt!), _saved(mergeLibraries([read[0], yt, read[1]], kept: keptIds(a))));
      // Missing parts are left out; none at all is null.
      expect(_saved((await IndexBuilder.merge([paths[0], '${dir.path}/none.json']))!), _saved(read[0]));
      expect(await IndexBuilder.merge(['${dir.path}/none.json']), isNull);
    });

    test('the merge worker equals mergeLibraries on 50 random multi-part libraries', () async {
      IndexBuilder.chunk = 13;
      addTearDown(() => IndexBuilder.chunk = 1000);
      for (var seed = 0; seed < 50; seed++) {
        final r = Random(seed);
        final keys = ['main', for (var k = 2; k < 2 + 1 + r.nextInt(4); k++) 's$k']..shuffle(r);
        final parts = [for (final k in keys) _randomPart(r, k)];
        final paths = [for (final (i, p) in parts.indexed) await write(p, 'r$seed-$i')];
        final read = [for (final p in paths) (await IndexBuilder.saved(p, rekey: true))!];
        final all = {for (final p in parts) ...keptIds(p)}.toList()..shuffle(r);
        final kept = switch (seed % 3) { 0 => null, 1 => <String>{}, _ => all.take(all.length ~/ 2).toSet() };
        final merged = await IndexBuilder.merge(paths, kept: kept?.toList());
        final reference = referenceMerge(read, kept: kept);
        expect(_saved(merged!), _saved(reference), reason: 'seed $seed');
        expect(_saved(mergeLibraries(read, kept: kept)), _saved(reference), reason: 'seed $seed');
      }
    });

    test('a part that can\'t be saved fails only that server\'s scan; its last part is used', () async {
      final (app, home) = await start();
      addTearDown(app.close);
      final other = FakeServer('Plex', items: renamed(fakeItems(shows: const {'Zed': 4}), 'p'), url: 'https://plex.example', serverId: 'p');
      await app.addServer(other.session, other.client);
      await app.scansDone;
      expect(app.library['s2~pZed-e1'], isNotNull);
      // A new episode on the added server, and parts that can't be saved.
      other.items = renamed(fakeItems(shows: const {'Zed': 5}), 'p');
      Process.runSync('chmod', ['555', '${dir.path}/library_parts']);
      await app.refreshLibrary(background: true);
      expect(app.syncError, isNull);
      expect(app.library['s2~pZed-e4'], isNotNull);
      expect(app.library['s2~pZed-e5'], isNull, reason: 'the previous part stands');
      expect(app.servers.byKey('s2')!.state, ServerState.ok, reason: 'it answered');
      // Writable again: the next refresh saves and uses it.
      Process.runSync('chmod', ['755', '${dir.path}/library_parts']);
      await app.refreshLibrary(background: true);
      expect(app.library['s2~pZed-e5'], isNotNull);
      expect(home.requests, isNotEmpty);
    });
  });

  group('library.json streamed (D3)', () {
    Future<List<int>> streamed(LibraryIndex index) async {
      final storage = await AppStorage.at(dir);
      await storage.writeStream('library.json', index.writeJson);
      return File('${dir.path}/library.json').readAsBytesSync();
    }

    test('writeJson is byte-identical to jsonEncode(toJson()) on the fixtures', () async {
      final f = FixtureLibrary.standard().copyWith(movies: {'Comedy': 3});
      final j = f.jellyfin();
      final index = LibraryIndex.fromJellyfinItems(seriesItems: j.series, episodeItems: j.episodes, movieItems: j.movies)
          .withRoots({'box': {j.episodes.first['Id']! as String}}, missing: {'gone'});
      expect(await streamed(index), utf8.encode(jsonEncode(index.toJson())));
      final a = _index(alpha);
      final merged = mergeLibraries([a, _index(renamed(alpha, 'x')).withServerKey(s2)], previous: a);
      expect(await streamed(merged), utf8.encode(jsonEncode(merged.toJson())));
      expect(await streamed(LibraryIndex.empty), utf8.encode(jsonEncode(LibraryIndex.empty.toJson())));
    });

    test('and on a generated 20,000-show, 200,000-episode index, which loads back as saved', () async {
      final series = [
        for (var s = 0; s < 20000; s++)
          SeriesEntry(key: 'show $s|2000', id: 'series-$s', name: 'Show "$s" — ünïcode', genres: const ['Drama'], providerIds: ['tvdb:$s'])
      ];
      final episodes = [
        for (var i = 0; i < 200000; i++)
          MediaEntry(
              id: 'ep-$i',
              kind: MediaKind.episode,
              title: 'Episode $i\twith a tab',
              runtime: const Duration(minutes: 22),
              seriesKey: 'show ${i ~/ 10}|2000',
              seriesId: 'series-${i ~/ 10}',
              season: 1,
              episode: i % 10 + 1,
              playCount: i % 3)
      ];
      final index = LibraryIndex(
        series: series,
        episodes: episodes,
        movies: [for (var m = 0; m < 3000; m++) MediaEntry(id: 'm-$m', kind: MediaKind.movie, title: 'Movie $m', runtime: const Duration(minutes: 95))],
        songs: [const MediaEntry(id: 'song-1', kind: MediaKind.song, title: 'Song', runtime: Duration(minutes: 3))],
        youtubeVideos: [const MediaEntry(id: 's9~v', kind: MediaKind.youtubeVideo, title: 'Clip', runtime: Duration(minutes: 3), seriesKey: 'yt:c')],
        fetchedAt: DateTime(2026, 12, 3, 10, 30),
        rootsByItem: {for (var i = 0; i < 1200; i++) 'ep-$i': ['box', 'folder-${i % 7}']},
        roots: {'box', for (var f = 0; f < 7; f++) 'folder-$f'},
        missingRoots: {'gone'},
      );
      final bytes = await streamed(index);
      expect(bytes, utf8.encode(jsonEncode(index.toJson())));
      final read = await IndexBuilder.savedRead('${dir.path}/library.json');
      expect(read.path, 'saved');
      expect(read.index!.episodes.length, 200000);
      expect(_saved(read.index!), _saved(index));
    }, timeout: const Timeout(Duration(minutes: 3)));

    test('a refresh saves library.json that loads back as the library', () async {
      final (app, _) = await start();
      addTearDown(app.close);
      await app.refreshLibrary(background: true);
      await app.storage.flush();
      final read = await IndexBuilder.savedRead('${dir.path}/library.json');
      expect(_saved(read.index!), _saved(app.library));
    });
  });

  group('timed refreshes wait while memory is short (D4)', () {
    late MemoryPressure pressure;
    setUp(() => pressure = MemoryPressure());

    Future<(AppState, FakeServer)> startWith(MemoryPressure pressure, {Duration libraryAge = Duration.zero}) async {
      final storage = await AppStorage.at(dir);
      final home = FakeServer('Home', items: alpha, serverId: 'home');
      // As signedInApp, with the pressure given.
      final app0 = await signedInApp(dir, _index(alpha), libraryAge: libraryAge);
      await app0.close();
      final app = AppState(storage, memoryPressure: pressure);
      await app.start();
      app.client = home.client;
      app.session = home.session;
      return (app, home);
    }

    test('a timed refresh under memory pressure scans nothing until it clears, then runs', () async {
      final interval = AppState.staleCheckInterval;
      AppState.staleCheckInterval = const Duration(milliseconds: 30);
      addTearDown(() => AppState.staleCheckInterval = interval);
      final (app, home) = await startWith(pressure, libraryAge: const Duration(hours: 7));
      addTearDown(app.close);
      pressure.short.value = true;
      await app.setBackground(true);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(home.requests, isEmpty);
      expect(app.isRefreshingLibrary, isFalse);
      pressure.short.value = false;
      for (var i = 0; i < 100 && home.requests.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      expect(home.requests.where((r) => r.startsWith('/Items')), isNotEmpty);
      await app.scansDone;
      expect(DateTime.now().difference(app.library.fetchedAt), lessThan(const Duration(minutes: 1)));
    });

    test('Refresh library and an added server\'s scan run at once while memory is short', () async {
      final (app, home) = await startWith(pressure);
      addTearDown(app.close);
      pressure.short.value = true;
      await app.refreshLibrary();
      expect(home.requests.where((r) => r.startsWith('/Items')), isNotEmpty);
      final other = FakeServer('Plex', items: renamed(fakeItems(shows: const {'Zed': 4}), 'p'), url: 'https://plex.example', serverId: 'p');
      await app.addServer(other.session, other.client);
      await app.scansDone;
      expect(app.library['s2~pZed-e1'], isNotNull);
      // A deferrable one waits.
      final count = home.requests.length;
      final waiting = app.refreshLibrary(background: true, deferrable: true);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(home.requests.length, count);
      pressure.short.value = false;
      await waiting;
      expect(home.requests.length, greaterThan(count));
    });

    test('a first sign-in scans at once while memory is short', () async {
      final storage = await AppStorage.at(dir);
      final app = AppState(storage, memoryPressure: pressure);
      addTearDown(app.close);
      await app.start();
      pressure.short.value = true;
      final home = FakeServer('Home', items: alpha, serverId: 'home');
      await app.completeSignIn(home.session, home.client);
      expect(home.requests.where((r) => r.startsWith('/Items')), isNotEmpty);
      expect(app.library['Alpha-e1'], isNotNull);
    });
  });
}

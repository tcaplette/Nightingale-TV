import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/app_state.dart';
import 'package:nightingale_tv/channels/channel.dart';
import 'package:nightingale_tv/channels/channel_generator.dart';
import 'package:nightingale_tv/channels/lineup_allocator.dart';
import 'package:nightingale_tv/channels/program_block.dart';
import 'package:nightingale_tv/channels/show_key_remap.dart';
import 'package:nightingale_tv/commercials/break_plan.dart';
import 'package:nightingale_tv/commercials/commercial_pool.dart';
import 'package:nightingale_tv/data/app_storage.dart';
import 'package:nightingale_tv/library/index_builder.dart';
import 'package:nightingale_tv/library/library_index.dart';
import 'package:nightingale_tv/live/live_data.dart';
import 'package:nightingale_tv/live/live_source.dart';
import 'package:nightingale_tv/reporting/error_reports.dart';
import 'package:nightingale_tv/reporting/session_record.dart';
import 'package:nightingale_tv/server/media_server.dart';

import 'fixtures.dart';
import 'lineup_fixture.dart';

/// [index] with [series] (and their [episodes]) added.
LibraryIndex withShows(LibraryIndex index, List<SeriesEntry> series, {List<MediaEntry> episodes = const []}) => LibraryIndex(
    series: [...index.series, ...series],
    episodes: [...index.episodes, ...episodes],
    movies: index.movies,
    fetchedAt: index.fetchedAt);

/// A server whose scan is [index] as it is.
class _IndexServer implements MediaServer {
  _IndexServer(this.index, {this.error});

  final LibraryIndex index;

  /// The scan fails with this instead.
  final Object? error;

  @override
  Future<LibraryIndex> fetchLibraryIndex(
          {List<CommercialPool> pools = const [],
          Set<String> channelRoots = const {},
          bool providerIds = false,
          void Function(String status)? onStatus,
          void Function(List<ServerLibrary> libraries)? onLibraries,
          IndexFinish? finish}) async =>
      error == null ? index : throw error!;

  @override
  void close() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// What breaks the lineup rules (lineup-rewrite, generated-lineup): a
/// title airing on two generated channels, their loops and generated blocks
/// counted, or in a generated channel and an Evening block the user edited;
/// a show split across channels; a title with no home; a channel playing
/// the other side's titles outside a genre channel's Evening; a generated
/// source that isn't exact (D1); an empty channel; a channel or Evening
/// under a day, other than its side's only channel; a show group under 2
/// shows; two generated channels with one name.
List<String> lineupProblems(LibraryIndex library, List<Channel> channels, [List<ProgramBlock> blocks = const []]) {
  final problems = <String>[];
  final names = <String, String>{};
  final generated = [
    for (final c in channels)
      if (c.auto && !c.isLive && !c.blockOnly && c.youtube == null && !c.isSharedCopy && c.id.startsWith('auto:')) c,
  ];
  String sideOf(String id) => id.startsWith('auto:movies')
      ? 'movies'
      : id.startsWith('auto:music-videos')
          ? 'videos'
          : id.startsWith('auto:radio')
              ? 'songs'
              : 'shows';
  String sideOfItem(MediaEntry e) => switch (e.kind) {
        MediaKind.movie => 'movies',
        MediaKind.musicVideo => 'videos',
        MediaKind.song => 'songs',
        _ => 'shows',
      };
  final homeOf = <String, String>{};
  void air(String id, String home) {
    final e = library[id];
    if (e == null) return;
    final key = e.kind == MediaKind.episode ? 'show:${e.seriesKey}' : id;
    final other = homeOf[key];
    if (other != null && other != home) problems.add('$key airs on $other and $home');
    homeOf[key] = home;
  }

  int minutes(Iterable<String> ids) => ids.fold(0, (n, id) => n + (library[id]?.runtime.inSeconds ?? 0)) ~/ 60;
  int showMinutes(Iterable<String> keys) =>
      keys.fold(0, (n, k) => n + (library.episodesBySeries[k] ?? const <MediaEntry>[]).fold(0, (m, e) => m + e.runtime.inSeconds)) ~/
      60;
  final evenings = [for (final b in blocks) if (b.generated == Daypart.evening) b];
  for (final b in blocks) {
    if (b.generated == null && b.id.startsWith('lineup:evening:')) {
      for (final id in b.playlist) {
        air(id, 'edited ${b.id}');
      }
    }
  }
  for (final c in generated) {
    if (names[c.name.toLowerCase()] case final other?) problems.add('"${c.name}" is ${c.id} and $other');
    names[c.name.toLowerCase()] = c.id;
    if (c.playlist.isEmpty) problems.add('${c.name} (${c.id}) is empty');
    if (!c.source.exact) problems.add('${c.id} is not exact');
    final side = sideOf(c.id);
    final members = [for (final k in c.source.seriesKeys) ...?library.episodesBySeries[k]?.map((e) => e.id), ...c.source.items];
    for (final id in {...c.playlist, ...members}) {
      air(id, c.id);
      if (library[id] case final e? when sideOfItem(e) != side) problems.add('${c.id} plays ${e.id}');
    }
    for (final b in blocks.where((b) => b.channelId == c.id && b.generated != null)) {
      for (final id in b.playlist) {
        air(id, c.id);
        final want = b.generated == Daypart.evening ? 'movies' : 'shows';
        if (library[id] case final e? when sideOfItem(e) != want) problems.add('${b.id} plays ${e.id}');
      }
    }
    final ofSide = generated.where((o) => sideOf(o.id) == side).length +
        (side == 'movies' ? evenings.where((b) => generated.any((o) => o.id == b.channelId)).length : 0);
    final length = showMinutes(c.source.seriesKeys) + minutes(c.source.items);
    if (ofSide > 1 && length < 24 * 60) problems.add('${c.id} holds ${length ~/ 60} hours');
    if (c.id.startsWith('auto:genre:') || c.id.startsWith('auto:decade:')) {
      final named = c.source.seriesKeys.where((k) => !(library.seriesByKey[k]?.isUnknown ?? true)).length;
      if (named < 2) problems.add('${c.id} holds $named shows');
    }
  }
  for (final b in evenings) {
    if (!b.source.exact) problems.add('${b.id} is not exact');
    if (minutes(b.source.items) < 24 * 60) problems.add('${b.id} holds ${minutes(b.source.items) ~/ 60} hours');
  }
  bool hasSide(String side) => generated.any((c) => sideOf(c.id) == side);
  final titles = [
    for (final s in library.series)
      if (library.episodesBySeries[s.key]?.isNotEmpty ?? false) 'show:${s.key}',
    for (final m in library.movies) m.id,
    if (hasSide('songs')) for (final m in library.songs) m.id,
    if (hasSide('videos')) for (final m in library.musicVideos) m.id,
  ];
  final homeless = [for (final t in titles) if (!homeOf.containsKey(t)) t];
  if (homeless.isNotEmpty) problems.add('no home: ${homeless.take(3).join(', ')} (${homeless.length})');
  return problems;
}

/// What a refresh may not change without a reason: ids, numbers, names,
/// sources and playlists.
String snapshot(List<Channel> channels) => [
      for (final c in channels)
        '${c.id} ${c.number} ${c.name} ${c.hidden} ${jsonEncode(c.source.toJson())} ${c.playlist.join(',')}',
    ].join('\n');

FixtureLibrary withItem(FixtureLibrary l, String id, FixtureItem? Function(FixtureItem s) change) =>
    l.copyWith(items: [for (final s in l.items) ?(s.id == id ? change(s) : s)]);

void main() {
  group('a fresh lineup', () {
    for (final shape in ServerShape.values) {
      test('keeps the rules on ${shape.name}', () {
        final library = FixtureLibrary.standard().index(shape);
        final channels = ChannelGenerator(library, anchor: DateTime(2026)).generate();
        expect(lineupProblems(library, channels), isEmpty);
        expect(channels.map((c) => c.number), [for (var i = 1; i <= channels.length; i++) i]);
        expect(channels.where((c) => c.id.startsWith('auto:show:') && c.source.seriesKeys.contains(SeriesEntry.unknownKey)), isEmpty);
        // Unnamed episodes air whole on one generated channel.
        final unnamed = {for (final e in library.episodesBySeries[SeriesEntry.unknownKey]!) e.id};
        final airing = [for (final c in channels) if (c.playlist.any(unnamed.contains)) c];
        expect(airing, hasLength(1));
        expect(airing.single.playlist.toSet().containsAll(unnamed), isTrue);
      });
    }

    test('a show named like another channel adds its kind', () {
      final library = FixtureLibrary(items: [
        FixtureItem('x', 'Comedy Movies', year: 2000, genres: ['Drama'], episodes: seasons(1, 3, 25)),
        // Two show channels of a day each, and a day of comedy movies.
        FixtureItem('y', 'Other', year: 2001, genres: ['Drama'], episodes: seasons(1, 4, 20)),
      ], movies: {'Comedy': 40}).index(ServerShape.jellyfin);
      final names = ChannelGenerator(library,
              anchor: DateTime(2026), options: const GeneratorOptions(showsPerShowChannel: 1))
          .generate()
          .map((c) => c.name)
          .toList();
      expect(names, containsAll(['Comedy Movies (Show)', 'Comedy Movies']));
    });
  });

  test('a show group left thin by a refresh retires, and its shows move, each to one channel', () {
    // Laugh Track and Drama Central; then all but one comedy show leave.
    final before = ScenarioLibrary();
    final after = ScenarioLibrary();
    for (final lib in [before, after]) {
      lib.show('Comedy 0', year: null, genres: const ['Comedy']);
      for (var i = 0; i < 3; i++) {
        lib.show('Drama $i', year: null, genres: const ['Drama']);
      }
    }
    for (var i = 1; i < 3; i++) {
      before.show('Comedy $i', year: null, genres: const ['Comedy']);
    }
    final first = ChannelGenerator(before.build(), anchor: DateTime(2026)).generate();
    expect(first.map((c) => c.id), containsAll(['auto:genre:Comedy', 'auto:genre:Drama']));
    final library = after.build();
    final allocation = LineupAllocator(library, current: {
      for (final c in first) c.id: (shows: c.source.seriesKeys, items: c.source.items),
    }).allocate();
    final channels = [
      for (final (i, a) in allocation.channels.indexed) ChannelGenerator.channelFor(library, a, number: i + 1, anchor: DateTime(2026)),
    ];
    expect(channels.map((c) => c.id), isNot(contains('auto:genre:Comedy')));
    expect(lineupProblems(library, channels), isEmpty);
  });

  group('saved show keys follow merged shows', () {
    final standard = FixtureLibrary.standard();
    final old = standard.legacyIndex();
    final fresh = standard.index(ServerShape.jellyfin);

    test('by their episodes, else by name', () {
      final remap = ShowKeyRemap(fresh, previous: old);
      expect(remap.resolve('show b season 1 [1080p ai 10bit|'), 'show b|2009');
      expect(remap.resolve('show b season 3|2009'), 'show b|2009');
      expect(remap.resolve('show a|'), 'show a|2001');
      expect(remap.resolve('show d|1978'), 'show d|1978');
      final byName = ShowKeyRemap(fresh);
      expect(byName.resolve('show a|'), 'show a|2001');
      expect(byName.resolve('show c (complete cartoon series in mp4 format)|2014'), 'show c|2014');
      expect(byName.resolve('show d|'), isNull, reason: 'two years: ambiguous');
      expect(byName.resolve('gone|1990'), isNull);
      expect(byName.map('movie-Comedy-1'), 'movie-Comedy-1');
    });

    test('in channel and block sources, block lineups and show channel ids', () {
      Channel channel(String id, ChannelSource source) => Channel(
          id: id,
          number: 1,
          name: id,
          icon: const ChannelIcon.builtin('tv'),
          source: source,
          order: PlaybackOrder.cyclic,
          playlist: const [],
          anchor: DateTime(2026));
      final custom = channel(
          'custom',
          const ChannelSource(
              seriesKeys: ['show a|', 'show a|2001', 'show c (complete cartoon series in mp4 format)|2014', 'gone|1990'],
              excluded: ['show b season 3|2009', 'show b season 04|', 'movie-Comedy-1']));
      final show = channel('auto:show:show a|', const ChannelSource(seriesKeys: ['show a|']));
      final block = ProgramBlock(
          id: 'b',
          title: 'b',
          channelId: 'custom',
          days: {1},
          startMinute: 0,
          endMinute: 60,
          source: const ChannelSource(seriesKeys: ['show b season 4|']),
          order: PlaybackOrder.cyclic,
          playlist: const [],
          anchor: DateTime(2026),
          lineup: [LineupSlot(seriesKey: 'show a|', count: 2), LineupSlot(seriesKey: 'show a|2001')]);
      final renames = ShowKeyRemap(fresh, previous: old).apply([custom, show], [block]);
      expect(custom.source.seriesKeys, ['show a|2001', 'show c|2014', 'gone|1990']);
      expect(custom.source.excluded, ['show b|2009', 'movie-Comedy-1']);
      expect(show.source.seriesKeys, ['show a|2001']);
      expect(renames, {'auto:show:show a|': 'auto:show:show a|2001'});
      expect(block.source.seriesKeys, ['show b|2009']);
      expect([for (final s in block.lineup) '${s.seriesKey}×${s.count}'], ['show a|2001×2', 'show a|2001×1']);
    });

    group('keys without a year part (show-remap-exit-diagnosis D1, D2)', () {
      final mixed = withShows(fresh, const [
        SeriesEntry(key: 'home:x:y', id: 'home-y', name: 'Summer 2019'),
        SeriesEntry(key: 'yt:abc', id: 'yt-abc', name: 'A channel'),
      ]);

      test('the name match skips home videos and YouTube channels', () {
        final remap = ShowKeyRemap(mixed, previous: old);
        expect(remap.resolve('gone|1990'), isNull);
        expect(remap.resolve('show a|'), 'show a|2001');
        expect(remap.resolve('home:x:y'), 'home:x:y');
        expect(remap.map('yt:abc'), 'yt:abc');
        expect(ShowKeyRemap(mixed).resolve('gone|1990'), isNull, reason: 'without a previous index');
      });

      test('a key that fails to resolve changes nothing', () {
        final custom = Channel(
            id: 'custom',
            number: 1,
            name: 'custom',
            icon: const ChannelIcon.builtin('tv'),
            source: const ChannelSource(seriesKeys: ['show a|', 'gone|1990'], excluded: ['show b season 3|2009']),
            order: PlaybackOrder.cyclic,
            playlist: const [],
            anchor: DateTime(2026));
        final show = Channel(
            id: 'auto:show:show a|',
            number: 2,
            name: 'Show A',
            icon: const ChannelIcon.builtin('tv'),
            auto: true,
            source: const ChannelSource(seriesKeys: ['show a|']),
            order: PlaybackOrder.cyclic,
            playlist: const [],
            anchor: DateTime(2026));
        final block = ProgramBlock(
            id: 'b',
            title: 'b',
            channelId: 'custom',
            days: {1},
            startMinute: 0,
            endMinute: 60,
            source: const ChannelSource(seriesKeys: ['show b season 4|']),
            order: PlaybackOrder.cyclic,
            playlist: const [],
            anchor: DateTime(2026),
            lineup: [LineupSlot(seriesKey: 'show a|', count: 2), LineupSlot(seriesKey: 'broken|')]);
        final sources = (custom.source, show.source, block.source, block.lineup);
        final error = StateError('resolve failed');
        final remap = ShowKeyRemap(mixed, previous: old)..debugResolve = (k) => k == 'broken|' ? throw error : null;
        expect(() => remap.apply([custom, show], [block]), throwsA(same(error)));
        expect((custom.source, show.source, block.source, block.lineup), sources, reason: 'nothing half-remapped');
        expect(custom.source.seriesKeys, ['show a|', 'gone|1990']);
        expect(show.id, 'auto:show:show a|');
      });
    });
  });

  group('refreshes', () {
    late Directory dir;
    late AppState app;
    setUp(() async => dir = await Directory.systemTemp.createTemp('nightingale_tv_lineup'));
    tearDown(() async {
      await app.close();
      await dir.delete(recursive: true);
    });

    Future<void> addLive() async {
      final source = LiveSource(id: 'iptv', kind: LiveSourceKind.m3u, name: 'IPTV', playlistUrl: 'http://127.0.0.1:9/x.m3u');
      await app.live.addSource(source, [LiveChannelInfo(key: 'k0', name: 'Live 0', number: '2.1', url: 'http://p/0.ts')]);
      await app.chooseLiveChannels(source, {'k0'});
    }

    Future<void> refresh(FixtureLibrary library) async {
      app.client = library.jellyfinServer();
      await app.refreshLibrary(background: true);
    }

    /// A share's home videos, or a subscribed YouTube channel, beside
    /// Jellyfin's shows; a custom channel's show leaves and Show F gains a
    /// season (show-remap-exit-diagnosis 1.4).
    Future<void> showLeavesBeside(SeriesEntry other) async {
      final library = FixtureLibrary.standard();
      MediaEntry clip(int i) => MediaEntry(
          id: '${other.id}-$i', kind: MediaKind.episode, title: 'Clip $i', runtime: const Duration(minutes: 20),
          seriesKey: other.key, seriesId: other.id, seriesName: other.name, season: 1, episode: i);
      LibraryIndex withOther(LibraryIndex index) => withShows(index, [other], episodes: [for (var i = 1; i <= 6; i++) clip(i)]);
      final before = withOther(library.index(ServerShape.jellyfin));
      final gone = before.series.firstWhere((s) => s.name == 'Show E').key;
      final grows = before.series.firstWhere((s) => s.name == 'Show F').key;
      expect(gone, contains('|'));
      app = await signedInApp(dir, before, editChannels: (channels) {
        channels.add({
          ...channels.firstWhere((c) => (c['id'] as String).startsWith('auto:show:')),
          'id': 'custom:gone',
          'number': 40,
          'name': 'Gone show',
          'auto': false,
          'source': ChannelSource(seriesKeys: [gone], includeEpisodes: true).toJson(),
        });
      });
      final f = library.items.firstWhere((i) => i.name == 'Show F');
      final after = library.copyWith(items: [
        for (final i in library.items)
          if (i.name == 'Show E') ...[] else if (i == f) f.withEpisodes([...f.episodes, for (var e = 1; e <= 10; e++) (9, e)]) else i,
      ]);
      final fresh = withOther(after.index(ServerShape.jellyfin));
      final added = [for (final e in fresh.episodes) if (e.seriesKey == grows && e.season == 9) e.id];
      expect(added, hasLength(10));
      app.client = _IndexServer(fresh);
      await app.refreshLibrary(background: true);
      expect(app.syncError, isNull);
      expect(app.library.seriesByKey.containsKey(gone), isFalse);
      expect(app.library.seriesByKey.containsKey(other.key), isTrue);
      expect(app.channelById('custom:gone')!.source.seriesKeys, [gone], reason: 'kept as it was');
      final airing = {for (final c in app.allChannels) if (!c.isLive) ...c.playlist};
      expect(airing, containsAll(added), reason: 'the new episodes are on their channels');
      expect(lineupProblems(app.library, app.allChannels, app.blocks), isEmpty);
      await AppStorage.flushAll();
      final storage = await AppStorage.at(dir);
      final saved = LibraryIndex.fromJson((await storage.readJson('library.json'))! as Map<String, Object?>);
      expect({for (final e in saved.episodes) e.id}, containsAll(added), reason: 'the library file is written');
      final channels = (await storage.readJson('channels.json'))! as List;
      final custom = channels.cast<Map<String, Object?>>().firstWhere((c) => c['id'] == 'custom:gone');
      expect(ChannelSource.fromJson(custom['source']! as Map<String, Object?>).seriesKeys, [gone]);
      final playlists = {for (final c in channels.cast<Map<String, Object?>>()) ...?(c['playlist'] as List?)?.cast<String>()};
      expect(playlists, containsAll(added), reason: 'the channels file is written');
    }

    test('home videos on a share, a custom channel\'s show gone, new episodes: the refresh completes', () async {
      await showLeavesBeside(const SeriesEntry(key: 'home:smb1:Summer 2019', id: 'home-summer', name: 'Summer 2019'));
    });

    test('a YouTube channel in the library, a custom channel\'s show gone, new episodes: the refresh completes', () async {
      await showLeavesBeside(const SeriesEntry(key: 'yt:UCabcdefghijklmnop', id: 'yt-UCabc', name: 'A channel'));
    });

    test('five refreshes keep the rules; user-built and live channels stay; a repeat changes nothing', () async {
      var library = FixtureLibrary.standard();
      app = await signedInApp(dir, library.index(ServerShape.jellyfin), editChannels: (channels) {
        channels.add({
          ...channels.firstWhere((c) => (c['id'] as String).startsWith('auto:show:')),
          'id': 'custom:mine',
          'number': 30,
          'name': 'Mine',
          'auto': false,
        });
      });
      await addLive();
      Channel custom() => app.channelById('custom:mine')!;
      Channel live() => app.allChannels.firstWhere((c) => c.isLive);
      expect(live().number, 100);
      final steps = <String, FixtureLibrary Function(FixtureLibrary)>{
        'a show added': (l) => l.copyWith(items: [
              ...l.items,
              FixtureItem('i1', 'Show I', year: 2018, genres: ['Comedy'], episodes: seasons(1, 5, 14)),
            ]),
        'a show removed': (l) => withItem(l, 'f1', (_) => null),
        'matched copies listed bare': (l) => withItem(withItem(l, 'a1', (s) => s.bare()), 'b3', (s) => s.bare()),
        'season folders appear': (l) => l.copyWith(items: [
              ...l.items,
              FixtureItem('i2', 'Show I Season 6 [720p', episodes: seasons(1, 1, 10)),
              FixtureItem('e3', 'Show E S04', episodes: seasons(4, 4, 8)),
            ]),
        'bare copies matched again': (l) => withItem(
            withItem(l, 'a1', (s) => s.matched(year: 2001, genres: ['Comedy'], providerIds: {'Tvdb': '100'})),
            'b3',
            (s) => s.matched(year: 2009, genres: ['Animation', 'Comedy'])),
      };
      for (final MapEntry(key: what, value: change) in steps.entries) {
        library = change(library);
        await refresh(library);
        expect(lineupProblems(app.library, app.allChannels, app.blocks), isEmpty, reason: what);
        expect((custom().number, custom().name, custom().auto, custom().playlist.isNotEmpty), (30, 'Mine', false, true),
            reason: what);
        expect(live().number, 100, reason: what);
        final after = snapshot(app.allChannels);
        await refresh(library);
        expect(snapshot(app.allChannels), after, reason: '$what: a repeat refresh changes nothing');
      }
    });

    test('a show that falls below the threshold loses its channel and airs on one other channel', () async {
      final library = FixtureLibrary.standard();
      app = await signedInApp(dir, library.index(ServerShape.jellyfin));
      const id = 'auto:show:show d|2004';
      expect(app.channelById(id), isNotNull);
      await refresh(withItem(library, 'd2', (s) => s.withEpisodes(seasons(1, 2, 20))));
      expect(app.channelById(id), isNull);
      final airing = [
        for (final c in app.allChannels)
          if (c.auto && c.playlist.any((e) => app.library[e]?.seriesKey == 'show d|2004')) c.id,
      ];
      expect(airing, hasLength(1));
      expect(lineupProblems(app.library, app.allChannels, app.blocks), isEmpty);
    });

    test('a healthy show channel outranked by a growing show stays', () async {
      // 16 named shows: room for two show channels.
      final library = FixtureLibrary(items: [
        for (var i = 1; i <= 2; i++)
          FixtureItem('s$i', 'Big $i', year: 2000 + i, genres: ['Drama'], episodes: seasons(1, 3, 25 + i)),
        FixtureItem('s7', 'Big 7', year: 2010, genres: ['Drama'], episodes: seasons(1, 2, 20)),
        for (var i = 1; i <= 13; i++)
          FixtureItem('q$i', 'Small $i', year: 1980 + i, genres: ['History'], episodes: seasons(1, 1, 4)),
      ]);
      app = await signedInApp(dir, library.index(ServerShape.jellyfin));
      final ids = {for (final c in app.allChannels) c.id};
      expect(ids.where((id) => id.startsWith('auto:show:')), hasLength(2));
      await refresh(withItem(library, 's7', (s) => s.withEpisodes(seasons(1, 5, 20))));
      expect({for (final c in app.allChannels) c.id}, ids, reason: '${[for (final c in app.allChannels) c.id]}');
    });

    test("a show's second channel merges into its first, keeping the user's settings", () async {
      // Saved before show identity: Show A's matched and bare copies each
      // have a channel.
      final library = FixtureLibrary(items: [
        FixtureItem('a1', 'Show A', year: 2001, genres: ['Comedy'], logo: true, episodes: seasons(1, 4, 20)),
        FixtureItem('a2', 'Show A', episodes: seasons(4, 9, 20)),
        FixtureItem('f1', 'Show F', year: 2010, genres: ['Drama'], episodes: seasons(1, 3, 12)),
        // Room for two show channels (one per 8 named shows).
        for (var i = 1; i <= 13; i++)
          FixtureItem('q$i', 'Small $i', year: 1980 + i, genres: ['History'], episodes: seasons(1, 1, 4)),
      ]);
      app = await signedInApp(dir, library.legacyIndex());
      final first = app.channelById('auto:show:show a|2001')!;
      final second = app.channelById('auto:show:show a|')!;
      final lower = first.number < second.number ? first.number : second.number;
      second
        ..favorite = true
        ..hidden = true
        ..name = 'My A'
        ..icon = const ChannelIcon(kind: ChannelIconKind.custom, value: 'a.png')
        ..logoMode = LogoMode.always
        ..retro = const ChannelRetro(crt: CrtStyle.off)
        ..commercialPlan = BreakPlan.off;
      final group = await app.createGroup('Mine');
      await app.setInGroup(group, second, true);
      await app.setLastChannel(second);
      await refresh(library);

      expect(app.allChannels.where((c) => c.source.seriesKeys.contains('show a|2001') && c.auto), hasLength(1));
      expect(app.channelById('auto:show:show a|'), isNull);
      final a = app.channelById('auto:show:show a|2001')!;
      expect(a.favorite, isTrue);
      expect(a.hidden, isFalse, reason: 'hidden only if both were');
      expect((a.name, a.icon.value, a.logoMode, a.retro.crt, a.commercialPlan), ('My A', 'a.png', LogoMode.always, CrtStyle.off, BreakPlan.off));
      expect(a.number, lower);
      expect(app.settings.groups.single.channelIds, ['auto:show:show a|2001']);
      expect(app.settings.lastChannelId, a.id);
      expect(app.currentChannelId('auto:show:show a|'), a.id);
      expect(a.playlist.toSet(), {for (final e in app.library.episodesBySeries['show a|2001']!) e.id});
      expect(app.scheduleFor(a)!.programAt(DateTime.now()).item, isNotNull);
      expect(lineupProblems(app.library, app.allChannels, app.blocks), isEmpty);
    });
  });

  group('work marks (show-remap-exit-diagnosis D3)', () {
    late Directory dir;
    late AppState app;
    late SessionRecord record;
    setUp(() async => dir = await Directory.systemTemp.createTemp('nightingale_tv_work'));
    tearDown(() async {
      ErrorReports.debugSession = null;
      await app.close();
      await dir.delete(recursive: true);
    });

    /// The app's work crumbs from now on.
    Future<void> watch() async {
      app = await signedInApp(dir, FixtureLibrary.standard().index(ServerShape.jellyfin));
      record = ErrorReports.debugSession =
          SessionRecord(id: 'aaaabbbbcccc', version: '1.2.9', platform: 'linux', started: DateTime.now());
    }

    List<String?> work() => [for (final t in record.trail) if (t.category == 'work') t.message];

    test('a refresh: scan started with its servers, the rebuild inside it, then the scan done', () async {
      await watch();
      final library = FixtureLibrary.standard();
      app.client = library.jellyfinServer();
      await app.refreshLibrary(background: true);
      expect(work(), [
        'Library scan started (1 server)',
        matches(RegExp(r'^Channel rebuild started \(\d+ episodes, \d+ movies, \d+ channels\)$')),
        'Channel rebuild done in 0 s',
        'Library scan done in 0 s',
      ]);
      expect(record.busy, isEmpty);
    });

    test('a refresh that ends in a ServerException ends the scan as failed', () async {
      await watch();
      app.client = _IndexServer(LibraryIndex(series: const [], episodes: const [], movies: const [], fetchedAt: DateTime(2026)), error: ServerException('Server unreachable', statusCode: 500));
      await app.refreshLibrary(background: true);
      expect(app.syncError, isNotNull);
      expect(work(), ['Library scan started (1 server)', 'Library scan failed after 0 s']);
      expect(record.busy, isEmpty);
    });

    test('the Channels setting: one channel rebuild', () async {
      await watch();
      await app.setChannelLimit(app.minChannelLimit);
      expect(work(), [startsWith('Channel rebuild started ('), 'Channel rebuild done in 0 s']);
      expect(record.busy, isEmpty);
    });

    test('a break-plan change: one break plan change', () async {
      await watch();
      final n = app.allChannels.length;
      await app.setGlobalPlan(app.settings.commercialPlan == BreakPlan.off ? BreakPlan.automatic : BreakPlan.off);
      expect(work(), ['Break plan change started ($n channels)', 'Break plan change done in 0 s']);
      await app.setChannelPlan(app.allChannels.first, BreakPlan.automatic);
      expect(work(), hasLength(4));
      expect(record.busy, isEmpty);
    });
  });

  group('the one-time cleanup', () {
    late Directory dir;
    setUp(() async => dir = await Directory.systemTemp.createTemp('nightingale_tv_cleanup'));
    tearDown(() async => dir.delete(recursive: true));

    final library = FixtureLibrary.standard().copyWith(items: [
      ...FixtureLibrary.standard().items.map((s) => switch (s.id) {
            'a1' => s.withEpisodes(seasons(1, 4, 20)),
            // Big enough for a channel named with its release tags.
            'c1' => s.withEpisodes(seasons(1, 7, 10)),
            _ => s,
          }),
      FixtureItem('k1', 'Show K', year: 2011, genres: ['Western'], episodes: seasons(1, 2, 20)),
      // Room for four show channels before show identity, three after.
      for (var i = 1; i <= 11; i++)
        FixtureItem('q$i', 'Show Q$i', year: 1980 + i, genres: ['History'], episodes: seasons(1, 1, 4)),
    ]);

    /// A profile saved like the test server's: generated 2 and up, two
    /// channels for one show, a one-show genre channel, an empty "Unknown
    /// show", a custom channel at 30 and a live one at 100. Lineup version 0.
    Future<AppStorage> savedProfile() async {
      final legacy = library.legacyIndex();
      final app = await signedInApp(dir, legacy, editChannels: (channels) {
        for (final c in channels) {
          c['number'] = (c['number'] as int) + 1;
        }
        Map<String, Object?> copy(String id, Map<String, Object?> changes) =>
            {...channels.firstWhere((c) => (c['id'] as String).startsWith('auto:show:')), 'id': id, ...changes};
        final top = channels.fold(0, (n, c) => c['number'] as int > n ? c['number'] as int : n);
        channels.addAll([
          copy('auto:genre:Western', {
            'number': top + 1,
            'name': 'Frontier TV',
            'source': const ChannelSource(genres: ['Western']).toJson(),
            'playlist': [for (final e in legacy.episodesBySeries['show k|2011']!) e.id],
          }),
          copy('auto:show:unknown show|', {
            'number': top + 2,
            'name': 'Unknown show',
            'source': const ChannelSource(seriesKeys: ['unknown show|']).toJson(),
            'playlist': <String>[],
          }),
          copy('custom:mine', {'number': 30, 'name': 'Mine', 'auto': false}),
        ]);
        channels.firstWhere((c) => c['id'] == 'auto:show:show a|')['favorite'] = true;
      });
      final source = LiveSource(id: 'iptv', kind: LiveSourceKind.m3u, name: 'IPTV', playlistUrl: 'http://127.0.0.1:9/x.m3u');
      await app.live.addSource(source, [LiveChannelInfo(key: 'k0', name: 'Live 0', number: '2.1', url: 'http://p/0.ts')]);
      await app.chooseLiveChannels(source, {'k0'});
      expect(app.allChannels.firstWhere((c) => c.isLive).number, 100);
      expect(app.allChannels.where((c) => c.id.startsWith('auto:show:show a|')), hasLength(2));
      await app.close();
      final storage = await AppStorage.at(dir);
      final settings = (await storage.readJson('settings.json') as Map<String, Object?>)..remove('lineupVersion');
      await storage.writeJson('settings.json', settings);
      return storage;
    }

    Future<AppState> launch(AppStorage storage, List<String> backups, {bool backupFails = false}) async {
      final app = AppState(storage, runAnalysis: false, saveUndoPoint: (reason) async {
        if (backupFails) throw const FileSystemException('disk full');
        backups.add(reason);
      });
      await app.start();
      return app;
    }

    test('numbers generated channels from 1 with no gaps and removes duplicates, once', () async {
      final storage = await savedProfile();
      final backups = <String>[];
      final app = await launch(storage, backups);
      expect(backups, ['before-lineup-rewrite']);
      expect(app.settings.lineupVersion, AppSettings.currentLineupVersion);
      expect(lineupProblems(app.library, app.allChannels, app.blocks), isEmpty);
      final generated = [for (final c in app.allChannels) if (c.auto && !c.isLive) c.number];
      final expected = <int>[];
      for (var n = 1; expected.length < generated.length; n++) {
        if (n != 30 && n != 100) expected.add(n);
      }
      expect(generated, expected);
      expect(app.channelById('custom:mine')!.number, 30);
      expect(app.allChannels.firstWhere((c) => c.isLive).number, 100);
      expect(app.channelById('auto:genre:Western'), isNull);
      expect(app.channelById('auto:show:unknown show|'), isNull);
      final showA = [for (final c in app.allChannels) if (c.auto && c.source.seriesKeys.contains('show a|2001')) c];
      expect(showA, hasLength(1));
      expect(showA.single.favorite, isTrue, reason: "the duplicate's favorite carries over");
      expect(app.channelById('auto:show:show c|2014')!.name, 'Show C', reason: 'the generated name loses its tags');
      final saved = await File('${dir.path}/channels.json').readAsString();
      await app.close();

      final again = await launch(storage, backups);
      expect(backups, ['before-lineup-rewrite'], reason: 'a second launch does nothing');
      expect(await File('${dir.path}/channels.json').readAsString(), saved);
      await again.close();
    });

    test('a failed backup leaves everything as it was and tries again next launch', () async {
      final storage = await savedProfile();
      final channelsBefore = await File('${dir.path}/channels.json').readAsString();
      final libraryBefore = await File('${dir.path}/library.json').readAsString();
      final failed = await launch(storage, [], backupFails: true);
      expect(failed.settings.lineupVersion, 0);
      await failed.close();
      expect(await File('${dir.path}/channels.json').readAsString(), channelsBefore);
      expect(await File('${dir.path}/library.json').readAsString(), libraryBefore);
      expect((jsonDecode(await File('${dir.path}/settings.json').readAsString()) as Map)['lineupVersion'], isNull);

      final backups = <String>[];
      final next = await launch(storage, backups);
      expect(backups, ['before-lineup-rewrite']);
      expect(next.settings.lineupVersion, AppSettings.currentLineupVersion);
      expect(next.allChannels.where((c) => c.auto && !c.isLive).first.number, 1);
      await next.close();
    });
  });
}

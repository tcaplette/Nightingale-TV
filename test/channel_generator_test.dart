import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/channels/channel.dart';
import 'package:nightingale_tv/channels/channel_generator.dart';
import 'package:nightingale_tv/channels/lineup_allocator.dart';
import 'package:nightingale_tv/commercials/break_plan.dart';
import 'package:nightingale_tv/commercials/commercial_pool.dart';
import 'package:nightingale_tv/library/library_index.dart';

import 'fixtures.dart';
import 'lineup_dedup_test.dart' show lineupProblems;

void main() {
  List<Channel> generate(LibraryIndex library) => ChannelGenerator(library, anchor: DateTime(2026, 10, 20)).generate();
  List<String> music(List<Channel> channels) => [for (final c in channels) if (c.isMusic) c.name];

  group('music genres and decades', () {
    test('common spellings merge', () {
      expect(normalizeMusicGenre('Hip Hop'), 'Hip-Hop');
      expect(normalizeMusicGenre('Rap'), 'Hip-Hop');
      expect(normalizeMusicGenre('Hip Hop/Rap'), 'Hip-Hop');
      expect(normalizeMusicGenre('RnB'), 'R&B');
      expect(normalizeMusicGenre('R&B'), 'R&B');
      expect(normalizeMusicGenre('rock'), 'Rock');
      expect(normalizeMusicGenre('Synthwave'), 'Synthwave');
    });

    test('decades run from the 1900s: 1900s, 1910s, 20s to 90s, then 2000s', () {
      expect(decadeOf(1987), 1980);
      expect(decadeOf(1927), 1920);
      expect(decadeName(decadeOf(1927)!), '20s');
      expect(decadeOf(1949), 1940);
      expect((decadeOf(1989), decadeOf(1990)), (1980, 1990));
      expect(decadeOf(1899), isNull);
      expect(decadeOf(2100), isNull);
      expect(decadeOf(null), isNull);
      expect([for (final d in [1900, 1910, 1920, 1950, 1980, 1990, 2000, 2010, 2020, 2090]) decadeName(d)],
          ['1900s', '1910s', '20s', '50s', '80s', '90s', '2000s', '2010s', '2020s', '2090s']);
    });

    test("an episode's decade is its own year's, else its show's", () {
      final library = LibraryIndex(
          series: const [SeriesEntry(key: 's', id: 's', name: 'S', year: 1994)],
          episodes: [
            MediaEntry(id: 'e1', kind: MediaKind.episode, title: 'e1', runtime: const Duration(minutes: 22), seriesKey: 's', year: 1989),
            MediaEntry(id: 'e2', kind: MediaKind.episode, title: 'e2', runtime: const Duration(minutes: 22), seriesKey: 's'),
          ],
          movies: [MediaEntry(id: 'm', kind: MediaKind.movie, title: 'm', runtime: const Duration(minutes: 90))],
          fetchedAt: DateTime(2026));
      expect(itemDecade(library, library['e1']!), 1980);
      expect(itemDecade(library, library['e2']!), 1990);
      expect(itemDecade(library, library['m']!), isNull);
    });
  });

  group('music channels', () {
    test('an 80s-heavy library (900 songs, 52 hours): every song on one radio channel, after the movies', () {
      final library = fakeLibrary(movies: 6, songs: [
        ...fakeMusic(300, prefix: 'rock80', year: 1984, genres: ['Rock']),
        ...fakeMusic(100, prefix: 'pop80', year: 1986, genres: ['Pop']),
        ...fakeMusic(500, prefix: 'pop90', year: 1995, genres: ['Pop']),
      ]);
      final channels = generate(library);
      final radio = [for (final c in channels) if (c.id.startsWith('auto:radio')) c];
      expect(radio, isNotEmpty);
      final movies = channels.indexWhere((c) => c.id == 'auto:movies');
      expect(channels.indexWhere((c) => c.isMusic), greaterThan(movies));
      for (final c in radio) {
        expect(c.icon.value, 'radio');
        expect(c.order, PlaybackOrder.random);
        expect(c.commercialPlan, BreakPlan.off);
      }
      final homes = <String, String>{};
      for (final c in radio) {
        for (final id in c.source.items) {
          expect(homes[id], isNull, reason: '$id is on ${homes[id]} and ${c.name}');
          homes[id] = c.name;
        }
      }
      expect(homes, hasLength(900));
      expect(lineupProblems(library, channels), isEmpty);
    });

    test('a genre that is nearly the whole library is not a copy of Music Radio', () {
      final library = fakeLibrary(songs: [
        ...fakeMusic(900, prefix: 'rock', genres: ['Rock']),
        ...fakeMusic(50, prefix: 'jazz', genres: ['Jazz'], year: 1962),
      ]);
      // Rock and the 80s are 95% of everything: each song still airs once.
      final channels = generate(library);
      final members = [for (final c in channels) if (c.isMusic) ...c.source.items];
      expect(members, hasLength(950));
      expect(members.toSet(), hasLength(950));
      expect(lineupProblems(library, channels), isEmpty);
    });

    test('music videos: Music Videos plus genre and decade channels of a day or more', () {
      final library = fakeLibrary(musicVideos: [
        ...fakeMusic(350, prefix: 'mv-pop80', videos: true, genres: ['Pop'], year: 1984),
        ...fakeMusic(250, prefix: 'mv-pop90', videos: true, genres: ['Pop'], year: 1995),
        ...fakeMusic(250, prefix: 'mv-rap80', videos: true, genres: ['Rap'], year: 1988),
        ...fakeMusic(250, prefix: 'mv-rap90', videos: true, genres: ['Hip Hop'], year: 1999),
      ]);
      final channels = generate(library);
      final videos = [for (final c in channels) if (c.id.startsWith('auto:music-videos')) c];
      expect(videos.length, greaterThan(1));
      for (final c in videos) {
        expect(c.icon.value, 'music_video');
      }
      expect(lineupProblems(library, channels), isEmpty);
      // Under a day of music videos: Music Videos alone holds them all.
      final small = fakeLibrary(musicVideos: [
        ...fakeMusic(35, prefix: 'mv-pop80', videos: true, genres: ['Pop'], year: 1984),
        ...fakeMusic(25, prefix: 'mv-rap90', videos: true, genres: ['Hip Hop'], year: 1999),
      ]);
      expect(music(generate(small)), ['Music Videos']);
    });

    test('a small collection: 10 music videos and 100 songs make the two all-music channels only', () {
      final library = fakeLibrary(
          musicVideos: fakeMusic(10, prefix: 'mv', videos: true, genres: ['Pop']), songs: fakeMusic(100));
      expect(music(generate(library)), ['Music Videos', 'Music Radio']);
      expect(music(generate(fakeLibrary(musicVideos: fakeMusic(1, prefix: 'mv', videos: true)))), ['Music Videos']);
      expect(music(generate(fakeLibrary())), isEmpty, reason: 'no music, no music channels');
    });

    test('a huge library: 3,000 songs, the same 3,000 every time', () {
      final songs = fakeMusic(8000, artists: 400);
      Channel biggest(List<Channel> channels) =>
          (channels.where((c) => c.isMusic).toList()..sort((a, b) => b.source.items.length.compareTo(a.source.items.length))).first;
      final channels = generate(fakeLibrary(songs: songs));
      final first = biggest(channels);
      final again = biggest(generate(fakeLibrary(songs: songs)));
      expect(first.playlist, hasLength(maxMusicPlaylist));
      expect(again.playlist, first.playlist);
      // Most of the sample survives a library that grows: its songs keep
      // their home at a refresh (lineup-rewrite D4).
      final bigger = fakeLibrary(songs: [...songs, ...fakeMusic(200, prefix: 'new')]);
      final refreshed = LineupAllocator(bigger, current: {
        for (final c in channels) c.id: (shows: c.source.seriesKeys, items: c.source.items),
      }).allocate();
      final grown = refreshed.channels.firstWhere((a) => a.id == first.id);
      expect(grown.items.toSet().containsAll(first.source.items), isTrue);
      final sample = buildPlaylist(bigger, ChannelGenerator.sourceFor(grown), first.order, seed: first.seed);
      expect(sample.toSet().intersection(first.playlist.toSet()).length, greaterThan(2800));
    });

    test('never the same artist twice in a row', () {
      for (final artists in [2, 3, 7, 40]) {
        final library = fakeLibrary(songs: fakeMusic(300, artists: artists));
        final ids = generate(library).firstWhere((c) => c.name == 'Music Radio').playlist;
        final names = [for (final id in ids) library[id]!.artist];
        for (var i = 1; i < names.length; i++) {
          expect(names[i], isNot(names[i - 1]), reason: '$artists artists, at $i');
        }
      }
    });

    test('a kid profile with unrated music gets no radio channels', () {
      final library = fakeLibrary(songs: fakeMusic(400)).restrictedTo(2);
      expect(music(generate(library)), isEmpty);
      expect(library.songs, isEmpty);
      final rated = fakeLibrary(songs: fakeMusic(400, rating: 'G')).restrictedTo(2);
      expect(music(generate(rated)), ['Music Radio']);
    });

    test('buildPlaylist honours songs, music videos and decades', () {
      final library = fakeLibrary(
        songs: [...fakeMusic(20, year: 1981), ...fakeMusic(20, prefix: 's90', year: 1992)],
        musicVideos: fakeMusic(10, prefix: 'mv', videos: true, year: 1983),
      );
      List<String> ids(ChannelSource s) => buildPlaylist(library, s, PlaybackOrder.random, seed: 1);
      expect(ids(const ChannelSource(includeEpisodes: false, includeSongs: true)), hasLength(40));
      expect(ids(const ChannelSource(includeEpisodes: false, includeMusicVideos: true)), hasLength(10));
      expect(ids(const ChannelSource(includeEpisodes: false, includeSongs: true, includeMusicVideos: true, decades: [1980])),
          hasLength(30));
      expect(ids(const ChannelSource()).any((id) => id.startsWith('song')), isFalse, reason: 'shows never get music');
    });
  });

  group('custom channel sources and Least watched first', () {
    // 100 movies: 50 never watched, 50 watched 3 or more times each.
    LibraryIndex movies() => LibraryIndex.fromJellyfinItems(
          seriesItems: const [],
          episodeItems: const [],
          movieItems: [
            for (var i = 1; i <= 100; i++)
              {
                'Id': 'm$i',
                'Name': 'Movie $i',
                'ProductionYear': 1900 + i,
                'RunTimeTicks': const Duration(minutes: 95).inMicroseconds * 10,
                if (i > 50) 'UserData': {'PlayCount': 3 + i % 4},
              },
          ],
        );
    const all = ChannelSource(includeEpisodes: false, includeMovies: true);

    test('unwatched comes first: over half of the first 20, averaged over 20 seeds', () {
      final library = movies();
      var unwatched = 0;
      for (var seed = 0; seed < 20; seed++) {
        final playlist = buildPlaylist(library, all, PlaybackOrder.weighted, seed: stableHash('user:$seed'));
        unwatched += playlist.take(20).where((id) => library[id]!.playCount == 0).length;
      }
      expect(unwatched / 20, greaterThan(10));
    });

    test('the same seed and counts give the same playlist, every item once', () {
      final library = movies();
      final a = buildPlaylist(library, all, PlaybackOrder.weighted, seed: 7);
      expect(buildPlaylist(library, all, PlaybackOrder.weighted, seed: 7), a);
      expect(buildPlaylist(library, all, PlaybackOrder.weighted, seed: 8), isNot(a));
      expect(a.toSet(), hasLength(100));
      expect(a, hasLength(100));
    });

    test('no show twice in a row where another can go between', () {
      final library = fakeLibrary(shows: {'Alpha': 20, 'Beta': 20, 'Gamma': 20});
      for (var seed = 0; seed < 10; seed++) {
        final playlist = buildPlaylist(library, const ChannelSource(), PlaybackOrder.weighted, seed: seed);
        expect(playlist, hasLength(60));
        for (var i = 1; i < playlist.length - 2; i++) {
          expect(library[playlist[i]]!.seriesKey, isNot(library[playlist[i - 1]]!.seriesKey),
              reason: 'seed $seed, position $i');
        }
      }
    });

    test('roots add to shows and movies; roots alone play only themselves', () {
      final base = fakeLibrary(shows: {'Alpha': 10, 'Beta': 4, 'Gamma': 6}, movies: 4);
      final library = base.withRoots({
        'box': {'Alpha-e1', 'Alpha-e2', 'movie-1'},
      });
      const root = PoolRoot(itemId: 'box', libraryId: 'tv', label: 'Box');
      final rootsOnly = buildPlaylist(library, const ChannelSource(roots: [root]), PlaybackOrder.cyclic, seed: 1);
      expect(rootsOnly.toSet(), {'Alpha-e1', 'Alpha-e2', 'movie-1'});
      final mixed = buildPlaylist(
          library, const ChannelSource(roots: [root], seriesKeys: ['beta|2000']), PlaybackOrder.random, seed: 1);
      expect(mixed.toSet(), {'Alpha-e1', 'Alpha-e2', 'movie-1', 'Beta-e1', 'Beta-e2', 'Beta-e3', 'Beta-e4'});
      final withMovies = buildPlaylist(library, const ChannelSource(roots: [root], includeMovies: true),
          PlaybackOrder.random, seed: 1);
      expect(withMovies.toSet(), {'Alpha-e1', 'Alpha-e2', 'movie-1', 'movie-2', 'movie-3', 'movie-4'});
      // Without roots, nothing changes for generated channels.
      expect(buildPlaylist(library, const ChannelSource(), PlaybackOrder.cyclic, seed: 1), hasLength(20));
    });
  });
}

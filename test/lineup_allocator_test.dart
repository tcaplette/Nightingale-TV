// lineup-rewrite 3.1–3.5: the allocator (design D2, D3, D5) places every
// title in one home, the most specific active channel it fits, with every
// channel holding a day of programming.
import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/channels/channel.dart';
import 'package:nightingale_tv/channels/channel_generator.dart';
import 'package:nightingale_tv/channels/lineup_allocator.dart';
import 'package:nightingale_tv/library/library_index.dart';

import 'lineup_fixture.dart';

LineupAllocation allocate(LibraryIndex lib,
        {int? limit, bool music = true, Map<String, LineupMembers> current = const {}, Set<String> frozen = const {}}) =>
    LineupAllocator(lib, limit: limit, music: music, current: current, frozen: frozen).allocate();

Map<String, AllocatedChannel> byId(LineupAllocation a) => {for (final c in a.channels) c.id: c};

/// Every title's homes: `show:<key>` and item ids → channel ids, an Evening
/// block as `evening:<channel id>`.
Map<String, List<String>> homesOf(LineupAllocation a) {
  final homes = <String, List<String>>{};
  for (final c in a.channels) {
    for (final s in c.shows) {
      homes.putIfAbsent('show:$s', () => []).add(c.id);
    }
    for (final i in c.items) {
      homes.putIfAbsent(i, () => []).add(c.id);
    }
    for (final i in c.evening) {
      homes.putIfAbsent(i, () => []).add('evening:${c.id}');
    }
  }
  return homes;
}

/// The lineup [a] as a refresh reads it back from its channels (D4).
Map<String, LineupMembers> currentOf(LineupAllocation a) => {
      for (final c in a.channels) ...{
        c.id: (shows: c.shows, items: c.items),
        if (c.evening.isNotEmpty) LineupAllocator.eveningId(c.id): (shows: const <String>[], items: c.evening),
      },
    };

/// Every title of [lib] has exactly one home, every channel and Evening
/// block holds a day (unless it's its side's only channel), and show
/// groups hold 2 shows.
void expectRules(LibraryIndex lib, LineupAllocation a, {bool music = true}) {
  final homes = homesOf(a);
  final titles = [
    for (final s in lib.series)
      if (lib.episodesBySeries[s.key]?.isNotEmpty ?? false) 'show:${s.key}',
    for (final m in lib.movies) m.id,
    if (music) ...[for (final m in lib.songs) m.id, for (final m in lib.musicVideos) m.id],
  ];
  for (final t in titles) {
    expect(homes[t], hasLength(1), reason: '$t has one home: ${homes[t]}');
  }
  expect(homes.length, titles.length, reason: 'nothing else is placed');
  int length(Iterable<String> ids) => ids.fold(0, (n, id) => n + (lib[id]?.runtime.inSeconds ?? 0)) ~/ 60;
  int showLength(Iterable<String> keys) =>
      keys.fold(0, (n, k) => n + lib.episodesBySeries[k]!.fold(0, (m, e) => m + e.runtime.inSeconds)) ~/ 60;
  bool onlyOfSide(AllocatedChannel c) {
    bool sameSide(AllocatedChannel o) => _side(o.id) == _side(c.id);
    return a.channels.where(sameSide).length == 1 && a.channels.where(sameSide).every((o) => o.evening.isEmpty);
  }

  for (final c in a.channels) {
    expect(c.shows.isNotEmpty || c.items.isNotEmpty, isTrue, reason: '${c.id} holds titles');
    final minutes = showLength(c.shows) + length(c.items);
    if (!onlyOfSide(c)) expect(minutes, greaterThanOrEqualTo(24 * 60), reason: '${c.id} holds a day');
    if (c.evening.isNotEmpty) expect(length(c.evening), greaterThanOrEqualTo(24 * 60), reason: '${c.id} Evening holds a day');
    final group = c.id.startsWith('auto:genre:') || c.id.startsWith('auto:decade:');
    if (group) {
      final named = c.shows.where((k) => !(lib.seriesByKey[k]?.isUnknown ?? true)).length;
      expect(named, greaterThanOrEqualTo(2), reason: '${c.id} holds 2 shows');
    }
  }
}

String _side(String id) => id.startsWith('auto:movies')
    ? 'movies'
    : id.startsWith('auto:music-videos')
        ? 'videos'
        : id.startsWith('auto:radio')
            ? 'songs'
            : 'shows';

void main() {
  group('units (3.1)', () {
    test("a show's main decade is the decade of most of its episodes, the earlier on a tie", () {
      final lib = ScenarioLibrary();
      final across = lib.show('Across', episodes: 180, year: 1987, yearOf: (e) => e < 30 ? 1987 + e % 3 : 1990 + e % 7);
      final tie = lib.show('Tie', episodes: 20, year: 1995, yearOf: (e) => e < 10 ? 1995 : 2003);
      final none = lib.show('None', episodes: 5, year: null);
      final index = lib.build();
      expect(mainDecade(index.seriesByKey[across]!, index.episodesBySeries[across]!), 1990);
      expect(mainDecade(index.seriesByKey[tie]!, index.episodesBySeries[tie]!), 1990, reason: 'the earlier on a tie');
      expect(mainDecade(index.seriesByKey[none]!, index.episodesBySeries[none]!), isNull);
    });

    test('a show across decades airs whole on its main decade channel', () {
      final lib = ScenarioLibrary();
      final across = lib.show('Across', episodes: 180, minutes: 22, year: 1987, yearOf: (e) => e < 30 ? 1987 + e % 3 : 1990 + e % 7);
      lib.show('Nineties', episodes: 60, year: 1993);
      for (var i = 0; i < 2; i++) {
        lib.show('Eighties $i', episodes: 40, year: 1984);
      }
      // Four named shows: no room for a show channel of its own.
      final index = lib.build();
      final a = allocate(index);
      expectRules(index, a);
      expect(byId(a)['auto:decade:1990']!.shows, contains(across));
      expect(byId(a)['auto:decade:1980']?.shows ?? const [], isNot(contains(across)));
    });

    test('music genres are normalized: "Hip Hop" and "Rap" make one channel', () {
      final lib = ScenarioLibrary();
      final hipHop = lib.music('hh', 300, genres: const ['Hip Hop']);
      final rap = lib.music('rap', 300, genres: const ['Rap']);
      lib.music('other', 500);
      final index = lib.build();
      final a = allocate(index);
      expectRules(index, a);
      final id = 'auto:radio:genre:${normalizeMusicGenre('Rap')}';
      expect(normalizeMusicGenre('Hip Hop'), normalizeMusicGenre('Rap'));
      expect(byId(a)[id]!.items.toSet(), {...hipHop, ...rap});
    });

    test('the Unknown show never gets a show channel, and airs on one channel', () {
      final lib = ScenarioLibrary();
      lib.unnamed(240, minutes: 44);
      for (var i = 0; i < 8; i++) {
        lib.show('Show $i', episodes: 30);
      }
      final index = lib.build();
      final a = allocate(index);
      expectRules(index, a);
      expect(a.channels.where((c) => c.id == 'auto:show:${SeriesEntry.unknownKey}'), isEmpty);
      expect(homesOf(a)['show:${SeriesEntry.unknownKey}'], hasLength(1));
    });
  });

  group('placement, prune and mix (3.2)', () {
    test('a 1994 comedy show goes to 90s Comedy TV, not Laugh Track or 90s TV', () {
      final lib = ScenarioLibrary();
      final comedy94 = lib.show('Comedy 94', year: 1994, genres: const ['Comedy']);
      lib.show('Comedy 96', year: 1996, genres: const ['Comedy']);
      lib.show('Comedy 75', year: 1975, genres: const ['Comedy']);
      lib.show('Comedy 78', year: 1978, genres: const ['Comedy']);
      lib.show('Drama 91', year: 1991, genres: const ['Drama']);
      lib.show('Drama 92', year: 1992, genres: const ['Drama']);
      // 90s TV and Laugh Track each keep shows only they fit.
      lib.show('Western 93', year: 1993, genres: const ['Western']);
      lib.show('Comedy 05', year: 2005, genres: const ['Comedy']);
      final index = lib.build();
      final a = allocate(index);
      expectRules(index, a);
      expect(homesOf(a)['show:$comedy94'], ['auto:decade:1990:Comedy']);
    });

    test('a show with two genres goes to the less full genre channel', () {
      final lib = ScenarioLibrary();
      for (var i = 0; i < 3; i++) {
        lib.show('Comedy $i', year: null, genres: const ['Comedy']);
      }
      for (var i = 0; i < 2; i++) {
        lib.show('Drama $i', year: null, genres: const ['Drama']);
      }
      final both = lib.show('Both', episodes: 20, year: null, genres: const ['Comedy', 'Drama']);
      final index = lib.build();
      final a = allocate(index);
      expectRules(index, a);
      expect(homesOf(a)['show:$both'], ['auto:genre:Drama']);
    });

    test('Action and Adventure as the same shows: each show airs once, a second channel only with its own day', () {
      for (final (shows, episodes) in [(4, 20), (3, 27)]) {
        final lib = ScenarioLibrary();
        final keys = [
          for (var i = 0; i < shows; i++) lib.show('Twin $i', episodes: episodes, year: null, genres: const ['Action', 'Adventure']),
        ];
        final index = lib.build();
        final a = allocate(index);
        expectRules(index, a);
        final made = [for (final c in a.channels) if (c.id == 'auto:genre:Action' || c.id == 'auto:genre:Adventure') c];
        expect(made, isNotEmpty);
        expect({for (final c in made) ...c.shows}, keys.toSet());
        if (shows == 3) expect(made, hasLength(1), reason: 'a split would leave one side under its minimums');
      }
    });

    test('8 westerns (15 hours) get no Western Movies; each airs on one other movie channel', () {
      final lib = ScenarioLibrary();
      final westerns = lib.movies('western', 8, hours: 1.875, genres: const ['Western', 'Drama']);
      lib.movies('drama', 15, genres: const ['Drama']);
      lib.movies('plain', 15);
      final index = lib.build();
      final a = allocate(index);
      expectRules(index, a);
      expect(byId(a).containsKey('auto:movies:Western'), isFalse);
      for (final w in westerns) {
        expect(homesOf(a)[w], hasLength(1));
      }
    });

    test('a tiny movie collection gets Movie Channel only', () {
      final lib = ScenarioLibrary();
      final movies = [
        ...lib.movies('comedy', 3, hours: 11 / 6, genres: const ['Comedy'], year: 1985),
        ...lib.movies('horror', 3, hours: 11 / 6, genres: const ['Horror'], year: 1985),
      ];
      final index = lib.build();
      final a = allocate(index);
      expectRules(index, a);
      final movieChannels = [for (final c in a.channels) if (c.id.startsWith('auto:movies')) c.id];
      expect(movieChannels, ['auto:movies']);
      expect(byId(a)['auto:movies']!.items.toSet(), movies.toSet());
    });

    test('movies with no genre or year fold the smallest genre channel into Movie Channel', () {
      final lib = ScenarioLibrary();
      final bare = lib.movies('bare', 10);
      final small = lib.movies('western', 13, genres: const ['Western']);
      lib.movies('drama', 20, genres: const ['Drama']);
      final index = lib.build();
      final a = allocate(index);
      expectRules(index, a);
      expect(byId(a).containsKey('auto:movies:Western'), isFalse);
      expect(byId(a)['auto:movies']!.items.toSet(), {...bare, ...small});
      expect(byId(a).containsKey('auto:movies:Drama'), isTrue);
    });

    test('everything has a home: no All Shows', () {
      final lib = ScenarioLibrary();
      for (var i = 0; i < 2; i++) {
        lib.show('Comedy $i', year: null, genres: const ['Comedy']);
        lib.show('Drama $i', year: null, genres: const ['Drama']);
      }
      final index = lib.build();
      final a = allocate(index);
      expectRules(index, a);
      expect(byId(a).containsKey('auto:all-shows'), isFalse);
    });

    test('95% 80s horror: 80s Horror Movies, and no Horror Movies', () {
      final lib = ScenarioLibrary();
      final eighties = lib.movies('horror80', 40, genres: const ['Horror'], year: 1984);
      lib.movies('horror00', 3, genres: const ['Horror'], year: 2004);
      lib.movies('plain', 15);
      final index = lib.build();
      final a = allocate(index);
      expectRules(index, a);
      expect(byId(a)['auto:movies:decade:1980:Horror']!.items.toSet(), eighties.toSet());
      expect(byId(a).containsKey('auto:movies:Horror'), isFalse);
    });

    test('nine qualifying decade + genre pairs all get channels', () {
      final lib = ScenarioLibrary();
      for (final d in [1970, 1980, 1990]) {
        for (final g in ['Action', 'Comedy', 'Drama']) {
          lib.movies('$g$d', 15, genres: [g], year: d + 5);
        }
      }
      final index = lib.build();
      final a = allocate(index);
      expectRules(index, a);
      for (final d in [1970, 1980, 1990]) {
        for (final g in ['Action', 'Comedy', 'Drama']) {
          expect(byId(a)['auto:movies:decade:$d:$g']!.items, hasLength(15));
        }
      }
    });

    test('80s action movies go to 80s Action Movies, not Action Movies or 80s Movies', () {
      final lib = ScenarioLibrary();
      final eighties = lib.movies('action80', 40, genres: const ['Action'], year: 1985);
      lib.movies('action', 80, genres: const ['Action'], year: 2010);
      lib.movies('other80', 20, year: 1982);
      final index = lib.build();
      final a = allocate(index);
      expectRules(index, a);
      for (final m in eighties) {
        expect(homesOf(a)[m], ['auto:movies:decade:1980:Action']);
      }
    });

    test('the same library twice gives the same placement', () {
      final first = allocate(syntheticLarge());
      final second = allocate(syntheticLarge());
      expect(homesOf(second), homesOf(first));
      expect([for (final c in second.channels) c.id], [for (final c in first.channels) c.id]);
    });

    test('every fixture library follows the rules', () {
      for (final lib in [syntheticLarge(), syntheticNoGenres(), syntheticTiny(), syntheticMusicOnly(), syntheticLibrary(unnamed: 70)]) {
        expectRules(lib, allocate(lib));
      }
    });

    test('a show genre channel with every major genre: 12 show and 12 movie genre channels', () {
      const genres = ['Action', 'Adventure', 'Comedy', 'Drama', 'Horror', 'Sci-Fi', 'Fantasy', 'Romance',
          thrillerAndMystery, 'Western', 'Documentary', 'Animation'];
      final lib = ScenarioLibrary();
      for (final g in genres) {
        for (var i = 0; i < 5; i++) {
          lib.show('$g $i', episodes: 40, minutes: 30, year: null, genres: [g]);
        }
        lib.movies('m-$g', 40, genres: [g]);
      }
      final index = lib.build();
      final a = allocate(index);
      expectRules(index, a);
      for (final g in genres) {
        expect(byId(a).containsKey('auto:genre:$g'), isTrue, reason: g);
        expect(byId(a).containsKey('auto:movies:$g'), isTrue, reason: g);
      }
    });

    test('a genre outside the 12: Crime Movies and Crime & Justice', () {
      final lib = ScenarioLibrary();
      lib.movies('crime', 14, genres: const ['Crime']);
      for (var i = 0; i < 3; i++) {
        lib.show('Crime $i', episodes: i == 0 ? 18 : 16, minutes: 44, year: null, genres: const ['Crime']);
      }
      lib.movies('other', 20);
      final index = lib.build();
      final a = allocate(index);
      expectRules(index, a);
      expect(byId(a).containsKey('auto:movies:Crime'), isTrue);
      expect(byId(a).containsKey('auto:genre:Crime'), isTrue);
      expect(generatedTheme('auto:genre:Crime')!.name, 'Crime & Justice');
    });

    test('a 90s-heavy library with no genres: 90s Movies and 90s TV', () {
      final lib = ScenarioLibrary();
      lib.movies('m90', 40, year: 1995);
      for (var i = 0; i < 5; i++) {
        lib.show('Show $i', episodes: 40, minutes: 30, year: 1993);
      }
      lib.movies('m70', 20, year: 1975);
      for (var i = 0; i < 3; i++) {
        lib.show('Old $i', episodes: 40, minutes: 30, year: 1965);
      }
      final index = lib.build();
      final a = allocate(index);
      expectRules(index, a);
      expect(byId(a).containsKey('auto:movies:decade:1990'), isTrue);
      expect(byId(a).containsKey('auto:decade:1990'), isTrue);
    });
  });

  group('the Channels limit and capacity (3.3)', () {
    test('34 generated channels set to 25: the smallest retire, their titles move, each to one', () {
      final lib = syntheticLarge();
      final before = allocate(lib, limit: 34);
      expect(before.channels, hasLength(34));
      final after = allocate(lib, limit: 25, current: currentOf(before));
      expectRules(lib, after);
      expect(after.channels, hasLength(25));
      final kept = {for (final c in after.channels) c.id};
      final beforeIds = {for (final c in before.channels) c.id};
      expect(beforeIds.containsAll(kept), isTrue, reason: 'no channel is added');
      // Mixes and show channels stay; the smallest of the rest went first.
      bool retirable(String id) => !id.startsWith('auto:show:') && !['auto:all-shows', 'auto:movies', 'auto:radio', 'auto:music-videos'].contains(id);
      final gone = beforeIds.difference(kept);
      expect(gone.every(retirable), isTrue);
      final smallest = ([for (final c in before.channels) if (retirable(c.id)) c]..sort((a, b) => a.hours.compareTo(b.hours))).first;
      expect(gone, contains(smallest.id));
    });

    test('the lineup never has more channels than the capacity', () {
      for (final lib in [syntheticLarge(), syntheticNoGenres(), syntheticTiny()]) {
        final a = allocate(lib, limit: 150);
        expect(a.channels.length, lessThanOrEqualTo(a.capacity));
        expect(a.channels, hasLength(a.capacity), reason: 'with room for all, it has all');
      }
    });

    test('a library that fills 90 on Automatic gets 60, and says up to 90', () {
      final lib = syntheticHugeMusic();
      final a = allocate(lib);
      expect(a.capacity, greaterThanOrEqualTo(90));
      expect(a.channels, hasLength(LineupAllocator.automaticLimit));
      expectRules(lib, a);
    });
  });

  group('Evening blocks as homes (3.4)', () {
    ScenarioLibrary comedyShows() {
      final lib = ScenarioLibrary();
      for (var i = 0; i < 3; i++) {
        lib.show('Comedy $i', year: null, genres: const ['Comedy']);
      }
      lib.show('Drama 0', year: null, genres: const ['Drama']);
      lib.show('Drama 1', year: null, genres: const ['Drama']);
      return lib;
    }

    test('Laugh Track and 60 comedy movies (120 hours): some in its Evening, the rest on Comedy Movies, none in both', () {
      final lib = comedyShows();
      final movies = lib.movies('comedy', 60, genres: const ['Comedy']);
      final index = lib.build();
      final a = allocate(index);
      expectRules(index, a);
      final evening = byId(a)['auto:genre:Comedy']!.evening;
      final channel = byId(a)['auto:movies:Comedy']!.items;
      expect(evening, isNotEmpty);
      expect(channel, isNotEmpty);
      expect({...evening, ...channel}, movies.toSet());
      expect(evening.toSet().intersection(channel.toSet()), isEmpty);
    });

    test('a movie tagged Comedy and Horror is in one Evening block or one movie channel', () {
      final lib = comedyShows();
      for (var i = 0; i < 2; i++) {
        lib.show('Horror $i', year: null, genres: const ['Horror']);
      }
      lib.movies('comedy', 60, genres: const ['Comedy']);
      lib.movies('horror', 60, genres: const ['Horror']);
      final both = lib.movies('both', 4, genres: const ['Comedy', 'Horror']);
      final index = lib.build();
      final a = allocate(index);
      expectRules(index, a);
      for (final m in both) {
        expect(homesOf(a)[m], hasLength(1));
      }
    });

    test('too few movies (3 documentaries, 5 hours): no Evening, and each airs on one other movie channel', () {
      final lib = ScenarioLibrary();
      lib.show('Docs 0', year: null, genres: const ['Documentary']);
      lib.show('Docs 1', year: null, genres: const ['Documentary']);
      final docs = lib.movies('doc', 3, hours: 5 / 3, genres: const ['Documentary']);
      lib.movies('plain', 20);
      final index = lib.build();
      final a = allocate(index);
      expectRules(index, a);
      expect(byId(a)['auto:genre:Documentary']!.evening, isEmpty);
      for (final m in docs) {
        expect(homesOf(a)[m], ['auto:movies']);
      }
    });

    test("an edited Evening block's movies are placed nowhere else; released when it's gone", () {
      final lib = comedyShows();
      final movies = lib.movies('comedy', 60, genres: const ['Comedy']);
      final index = lib.build();
      final first = allocate(index);
      final evening = byId(first)['auto:genre:Comedy']!.evening.toSet();
      final edited = allocate(index, current: {
        for (final MapEntry(:key, :value) in currentOf(first).entries)
          if (key != LineupAllocator.eveningId('auto:genre:Comedy')) key: value,
      }, frozen: evening);
      final placed = homesOf(edited);
      for (final m in evening) {
        expect(placed[m], isNull, reason: 'the edited block is its home');
      }
      final released = allocate(index, current: currentOf(edited));
      expectRules(index, released);
      expect(movies.every((m) => homesOf(released)[m]?.length == 1), isTrue);
    });
  });

  group('music placement (3.5)', () {
    test('an 80s-heavy music library: every song on one radio channel', () {
      final lib = ScenarioLibrary();
      lib.music('rock80', 200, genres: const ['Rock'], year: 1985);
      lib.music('pop80', 200, genres: const ['Pop'], year: 1983);
      lib.music('rock90', 100, genres: const ['Rock'], year: 1995);
      lib.music('other', 400, year: 2005);
      final index = lib.build();
      final a = allocate(index);
      expectRules(index, a);
      expect(a.channels.where((c) => c.id.startsWith('auto:radio')), isNotEmpty);
    });

    test('a jazz-age collection: 40s Radio with the 500 1940s songs', () {
      final lib = ScenarioLibrary();
      final forties = lib.music('forties', 500, seconds: 194, year: 1945);
      lib.music('mixed', 500, seconds: 194, genres: const ['Pop']);
      final index = lib.build();
      final a = allocate(index);
      expectRules(index, a);
      expect(byId(a)['auto:radio:decade:1940']!.items.toSet(), forties.toSet());
    });

    test('a small collection: Music Videos with all 10, nothing else', () {
      final lib = ScenarioLibrary();
      final videos = lib.music('mv', 10, genres: const ['Rock'], year: 1985, videos: true);
      final index = lib.build();
      final a = allocate(index);
      expect([for (final c in a.channels) c.id], ['auto:music-videos']);
      expect(a.channels.single.items.toSet(), videos.toSet());
    });

    test('60,000 songs: each on one radio channel, playlists at most 3,000 and the same every time', () {
      final lib = syntheticHugeMusic();
      final a = allocate(lib);
      expectRules(lib, a);
      final playlists = <String, List<String>>{};
      for (final c in a.channels.where((c) => c.id.startsWith('auto:radio'))) {
        final source = ChannelGenerator.sourceFor(c);
        final playlist = buildPlaylist(lib, source, PlaybackOrder.random, seed: 7);
        expect(playlist.length, lessThanOrEqualTo(maxMusicPlaylist));
        expect(c.items.toSet().containsAll(playlist), isTrue, reason: 'a sample of its own members');
        expect(buildPlaylist(lib, source, PlaybackOrder.random, seed: 7), playlist);
        playlists[c.id] = playlist;
      }
      final seen = <String>{};
      for (final p in playlists.values) {
        for (final id in p) {
          expect(seen.add(id), isTrue, reason: '$id on two radio channels');
        }
      }
    });

    test('Music channels off: no generated music channel', () {
      final lib = ScenarioLibrary();
      lib.music('song', 5000, genres: const ['Rock'], year: 1985);
      lib.show('Show', episodes: 60);
      final index = lib.build();
      final a = allocate(index, music: false);
      expect(a.channels.where((c) => c.id.startsWith('auto:radio') || c.id.startsWith('auto:music-videos')), isEmpty);
      expectRules(index, a, music: false);
    });
  });

  group('refreshes keep homes (D4, 4.1)', () {
    test('3 new comedy movies: every movie keeps its channel, and each new one gets one', () {
      ScenarioLibrary build(int comedies) {
        final lib = ScenarioLibrary();
        lib.movies('comedy', comedies, genres: const ['Comedy']);
        lib.movies('comedy80', 15, genres: const ['Comedy'], year: 1985);
        lib.movies('drama', 20, genres: const ['Drama', 'Comedy']);
        lib.movies('plain', 15);
        return lib;
      }

      final before = build(30).build();
      final first = allocate(before);
      final after = build(33).build();
      final again = allocate(after, current: currentOf(first));
      expectRules(after, again);
      final homesBefore = homesOf(first), homesAfter = homesOf(again);
      for (final MapEntry(key: id, value: home) in homesBefore.entries) {
        expect(homesAfter[id], home, reason: id);
      }
      for (final id in ['comedy-30', 'comedy-31', 'comedy-32']) {
        expect(homesAfter[id], hasLength(1));
      }
    });

    test('six healthy show channels stay when a seventh show grows past one of them', () {
      ScenarioLibrary build(int grown) {
        final lib = ScenarioLibrary();
        for (var i = 0; i < 6; i++) {
          lib.show('Big $i', episodes: 70 + i, year: null, genres: const ['Drama']);
        }
        lib.show('Grower', episodes: grown, year: null, genres: const ['Comedy']);
        for (var i = 0; i < 41; i++) {
          lib.show('Small $i', episodes: 6, year: null, genres: const ['History']);
        }
        // All Shows holds a day of its own either way.
        for (var i = 0; i < 4; i++) {
          lib.show('Plain $i', episodes: 20, year: null);
        }
        return lib;
      }

      final first = allocate(build(20).build());
      final shows = {for (final c in first.channels) if (c.id.startsWith('auto:show:')) c.id};
      expect(shows, hasLength(6));
      final grown = build(90).build();
      final again = allocate(grown, current: currentOf(first));
      expect({for (final c in again.channels) if (c.id.startsWith('auto:show:')) c.id}, shows);
      expect({for (final c in again.channels) c.id}, {for (final c in first.channels) c.id}, reason: 'none added or removed');
      expectRules(grown, again);
    });

    test('a show channel whose show falls to 40 episodes retires; the show airs on one other channel', () {
      ScenarioLibrary build(int episodes) {
        final lib = ScenarioLibrary();
        lib.show('Big', episodes: episodes, year: null, genres: const ['Comedy']);
        for (var i = 0; i < 7; i++) {
          lib.show('Other $i', episodes: 30, year: null, genres: const ['Comedy']);
        }
        return lib;
      }

      final first = allocate(build(100).build());
      expect(byId(first).containsKey('auto:show:big|'), isTrue);
      final shrunk = build(40).build();
      final again = allocate(shrunk, current: currentOf(first));
      expect(byId(again).containsKey('auto:show:big|'), isFalse);
      expect(homesOf(again)['show:big|'], hasLength(1));
      expectRules(shrunk, again);
    });

    test('70s Movies left with 16 hours retires; each of its movies moves to one other movie channel', () {
      ScenarioLibrary build(int seventies) {
        final lib = ScenarioLibrary();
        lib.movies('m70', seventies, year: 1975);
        lib.movies('m90', 20, year: 1995);
        lib.movies('plain', 15);
        return lib;
      }

      final first = allocate(build(20).build());
      expect(byId(first).containsKey('auto:movies:decade:1970'), isTrue);
      final shrunk = build(8).build();
      final again = allocate(shrunk, current: currentOf(first));
      expect(byId(again).containsKey('auto:movies:decade:1970'), isFalse);
      for (var i = 0; i < 8; i++) {
        expect(homesOf(again)['m70-$i'], hasLength(1));
      }
      expectRules(shrunk, again);
    });

    test('the library grows into 70s Movies on Automatic: it is added', () {
      ScenarioLibrary build(int seventies) {
        final lib = ScenarioLibrary();
        lib.movies('m70', seventies, year: 1975);
        lib.movies('m90', 20, year: 1995);
        lib.movies('plain', 15);
        return lib;
      }

      final first = allocate(build(8).build());
      expect(byId(first).containsKey('auto:movies:decade:1970'), isFalse);
      final grown = build(20).build();
      final again = allocate(grown, current: currentOf(first));
      expect(byId(again)['auto:movies:decade:1970']!.items, hasLength(20));
      expectRules(grown, again);
    });

    test('a refresh with no changes changes nothing, on every fixture', () {
      for (final lib in [syntheticLarge(), syntheticNoGenres(), syntheticTiny(), syntheticMusicOnly(), syntheticHugeMusic()]) {
        final first = allocate(lib);
        final again = allocate(lib, current: currentOf(first));
        expect(homesOf(again), homesOf(first));
      }
    });
  });
}

import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nightingale_tv/jellyfin/jellyfin_client.dart';
import 'package:nightingale_tv/library/library_index.dart';
import 'package:nightingale_tv/server/plex/plex_library.dart';

/// Libraries shaped like real ones (lineup-dedup D8), as Jellyfin, Emby and
/// Plex list them: matched and bare copies of a show, season folders,
/// release tags, remakes, sequels and episodes with no show. Names are
/// synthetic; tests check properties, never titles.

/// One item a server lists for a show, and the episodes under it.
class FixtureItem {
  const FixtureItem(this.id, this.name,
      {this.year, this.genres = const [], this.logo = false, this.providerIds = const {}, this.episodes = const []});

  final String id;
  final String name;
  final int? year;
  final List<String> genres;
  final bool logo;

  /// Provider → id (`{'Tvdb': '100'}`).
  final Map<String, String> providerIds;

  /// (season, episode) numbers; either can be null.
  final List<(int?, int?)> episodes;

  /// This item with its metadata gone (a bare copy) or [genres] given.
  FixtureItem bare() => FixtureItem(id, name, episodes: episodes);

  FixtureItem matched({required int year, required List<String> genres, Map<String, String> providerIds = const {}}) =>
      FixtureItem(id, name, year: year, genres: genres, logo: true, providerIds: providerIds, episodes: episodes);

  FixtureItem withEpisodes(List<(int?, int?)> episodes) =>
      FixtureItem(id, name, year: year, genres: genres, logo: logo, providerIds: providerIds, episodes: episodes);

  String episodeId(int i) => '$id-x$i';
}

/// Seasons [from]..[to], [perSeason] episodes each.
List<(int?, int?)> seasons(int from, int to, int perSeason) => [
      for (var s = from; s <= to; s++)
        for (var e = 1; e <= perSeason; e++) (s, e),
    ];

class FixtureLibrary {
  const FixtureLibrary({required this.items, this.unnamed = 0, this.movies = const {}, this.namedMovies = const []});

  final List<FixtureItem> items;

  /// Episodes with no show at all.
  final int unnamed;

  /// Movie count by genre; each movie has one genre.
  final Map<String, int> movies;

  /// Movies by name, with their genres in the server's order.
  final List<(String name, List<String> genres)> namedMovies;

  FixtureLibrary copyWith({List<FixtureItem>? items, int? unnamed, Map<String, int>? movies}) => FixtureLibrary(
      items: items ?? this.items, unnamed: unnamed ?? this.unnamed, movies: movies ?? this.movies, namedMovies: namedMovies);

  /// The library the lineup-dedup tests start from.
  static FixtureLibrary standard() => FixtureLibrary(
        items: [
          // A matched copy holding one season, a bare copy holding all nine.
          FixtureItem('a1', 'Show A',
              year: 2001, genres: ['Comedy'], logo: true, providerIds: {'Tvdb': '100'}, episodes: seasons(8, 8, 20)),
          FixtureItem('a2', 'Show A', episodes: seasons(1, 9, 20)),
          // Season folders, numbered as the folder says, as season 1, or not at all.
          FixtureItem('b1', 'Show B Season 1 [1080p AI 10bit', episodes: seasons(1, 1, 12)),
          FixtureItem('b3', 'Show B Season 3',
              year: 2009, genres: ['Animation', 'Comedy'], logo: true, episodes: seasons(1, 1, 12)),
          FixtureItem('b4', 'Show B SEASON 04', episodes: [for (var e = 1; e <= 12; e++) (null, e)]),
          // Release tags.
          FixtureItem('c1', 'Show C (Complete cartoon series in MP4 format)',
              year: 2014, genres: ['Animation', 'Comedy'], episodes: seasons(1, 4, 10)),
          // A remake pair.
          FixtureItem('d1', 'Show D', year: 1978, genres: ['Science Fiction'], episodes: seasons(1, 2, 12)),
          FixtureItem('d2', 'Show D', year: 2004, genres: ['Science Fiction', 'Drama'], episodes: seasons(1, 4, 18)),
          // A sequel pair.
          FixtureItem('e1', 'Show E', year: 1996, genres: ['Crime'], episodes: seasons(1, 3, 10)),
          FixtureItem('e2', 'Show E II', year: 2020, genres: ['Crime'], episodes: seasons(1, 2, 12)),
          // Plain shows.
          FixtureItem('f1', 'Show F', year: 2010, genres: ['Drama'], episodes: seasons(1, 3, 12)),
          FixtureItem('g1', 'Show G', year: 2012, genres: ['Drama', 'Crime'], episodes: seasons(1, 3, 12)),
          FixtureItem('h1', 'Show H & Friends', year: 2015, genres: ['Animation'], episodes: seasons(1, 2, 13)),
          FixtureItem('h2', 'Show H and Friends', episodes: seasons(3, 3, 10)),
          // Small shows, so the library has room for two show channels (one
          // per 8 named shows, cable-lineup D2).
          for (var i = 1; i <= 6; i++)
            FixtureItem('p$i', 'Show P$i', year: 1990 + i, genres: ['Documentary'], episodes: seasons(1, 1, 6)),
        ],
        unnamed: 70,
        movies: {'Comedy': 14, 'Action': 13, 'Drama': 12, 'Horror': 4},
      );

  static const _episodeTicks = 22 * 60 * 10000000;
  static const _movieTicks = 95 * 60 * 10000000;

  List<Map<String, Object?>> get _movieList => [
        for (final MapEntry(key: g, value: n) in movies.entries)
          for (var i = 1; i <= n; i++) {'id': 'movie-$g-$i', 'name': '$g Film $i', 'genres': [g], 'year': 1990 + i},
        for (final (i, (name, genres)) in namedMovies.indexed)
          {'id': 'movie-n$i', 'name': name, 'genres': genres, 'year': 1980 + i % 40},
      ];

  /// As Jellyfin lists it.
  ({List<Map<String, Object?>> series, List<Map<String, Object?>> episodes, List<Map<String, Object?>> movies})
      jellyfin({bool emby = false}) => (
            series: [
              for (final s in items)
                {
                  'Id': s.id,
                  'Name': s.name,
                  'Type': 'Series',
                  'ProductionYear': ?s.year,
                  'Genres': s.genres,
                  // Emby leaves out what an item doesn't have.
                  if (s.logo) 'ImageTags': {'Logo': 'tag'} else if (!emby) 'ImageTags': <String, Object?>{},
                  if (s.providerIds.isNotEmpty || !emby) 'ProviderIds': s.providerIds,
                },
            ],
            episodes: [
              for (final s in items)
                for (final (i, (season, number)) in s.episodes.indexed)
                  {
                    'Id': s.episodeId(i),
                    'Name': 'Episode ${number ?? i}',
                    'Type': 'Episode',
                    'SeriesId': s.id,
                    'SeriesName': s.name,
                    'ParentIndexNumber': ?season,
                    'IndexNumber': ?number,
                    'RunTimeTicks': _episodeTicks,
                    if (!emby) 'LocationType': 'FileSystem',
                  },
              for (var i = 1; i <= unnamed; i++)
                {'Id': 'unnamed-$i', 'Name': 'Clip $i', 'Type': 'Episode', 'RunTimeTicks': _episodeTicks},
            ],
            movies: [
              for (final m in _movieList)
                {
                  'Id': m['id'],
                  'Name': m['name'],
                  'Type': 'Movie',
                  'ProductionYear': m['year'],
                  'Genres': m['genres'],
                  'RunTimeTicks': _movieTicks,
                },
            ],
          );

  /// As Plex lists it.
  ({List<Map<String, Object?>> shows, List<Map<String, Object?>> episodes, List<Map<String, Object?>> movies})
      plex() => (
            shows: [
              for (final s in items)
                {
                  'ratingKey': s.id,
                  'title': s.name,
                  'year': ?s.year,
                  'Genre': [for (final g in s.genres) {'tag': g}],
                  if (s.logo) 'Image': [{'type': 'clearLogo'}],
                  'Guid': [for (final MapEntry(:key, :value) in s.providerIds.entries) {'id': '${key.toLowerCase()}://$value'}],
                },
            ],
            episodes: [
              for (final s in items)
                for (final (i, (season, number)) in s.episodes.indexed)
                  {
                    'ratingKey': s.episodeId(i),
                    'title': 'Episode ${number ?? i}',
                    'grandparentRatingKey': s.id,
                    'grandparentTitle': s.name,
                    'parentIndex': ?season,
                    'index': ?number,
                    'duration': _episodeTicks ~/ 10000,
                  },
              for (var i = 1; i <= unnamed; i++)
                {'ratingKey': 'unnamed-$i', 'title': 'Clip $i', 'duration': _episodeTicks ~/ 10000},
            ],
            movies: [
              for (final m in _movieList)
                {
                  'ratingKey': m['id'],
                  'title': m['name'],
                  'year': m['year'],
                  'Genre': [for (final g in m['genres']! as List<String>) {'tag': g}],
                  'duration': _movieTicks ~/ 10000,
                },
            ],
          );

  /// The index each server type's scan makes of it.
  LibraryIndex index(ServerShape shape, {DateTime? fetchedAt}) {
    switch (shape) {
      case ServerShape.jellyfin || ServerShape.emby:
        final j = jellyfin(emby: shape == ServerShape.emby);
        return LibraryIndex.fromJellyfinItems(
            seriesItems: j.series, episodeItems: j.episodes, movieItems: j.movies, fetchedAt: fetchedAt ?? DateTime(2026));
      case ServerShape.plex:
        final p = plex();
        return libraryIndexFromPlex(
            shows: p.shows, episodes: p.episodes, movies: p.movies, fetchedAt: fetchedAt ?? DateTime(2026));
    }
  }

  /// The index a scan made before show identity: shows keyed `name|year`
  /// as listed, episodes under their item's key with the season they say.
  LibraryIndex legacyIndex({DateTime? fetchedAt}) {
    final scanned = index(ServerShape.jellyfin, fetchedAt: fetchedAt);
    String keyOf(FixtureItem s) => '${s.name.trim().toLowerCase()}|${s.year ?? ''}';
    final series = <String, SeriesEntry>{};
    for (final s in items) {
      series.putIfAbsent(
          keyOf(s),
          () => SeriesEntry(
              key: keyOf(s), id: s.id, name: s.name, year: s.year, genres: s.genres, hasLogo: s.logo));
    }
    const unknown = 'unknown show|';
    final episodes = <MediaEntry>[];
    final seen = <String>{};
    final byId = {for (final e in scanned.episodes) e.id: e};
    for (final s in items) {
      for (final (i, (season, number)) in s.episodes.indexed) {
        final key = keyOf(s);
        if (!seen.add(season != null && number != null ? '$key|$season|$number' : '$key|Episode ${number ?? i}')) continue;
        final e = byId[s.episodeId(i)] ?? scannedCopy(s, i);
        episodes.add(e.withShow(key, series[key]!.name, season));
      }
    }
    for (var i = 1; i <= unnamed; i++) {
      episodes.add(byId['unnamed-$i']!.withShow(unknown, 'Unknown show', null));
    }
    if (unnamed > 0) series[unknown] = const SeriesEntry(key: unknown, id: unknown, name: 'Unknown show');
    return LibraryIndex(
        series: series.values.toList(), episodes: episodes, movies: scanned.movies, fetchedAt: scanned.fetchedAt);
  }

  /// [s]'s [i]th episode as an entry (one the new scan dropped as a copy).
  MediaEntry scannedCopy(FixtureItem s, int i) => MediaEntry(
      id: s.episodeId(i),
      kind: MediaKind.episode,
      title: 'Episode ${s.episodes[i].$2 ?? i}',
      runtime: const Duration(minutes: 22),
      seriesId: s.id,
      seriesName: s.name,
      season: s.episodes[i].$1,
      episode: s.episodes[i].$2);

  /// A Jellyfin server with this library in one "TV Shows" library.
  JellyfinClient jellyfinServer() {
    final j = jellyfin();
    return JellyfinClient(
      serverUrl: 'https://jf.example',
      deviceId: 'd',
      deviceName: 'pc',
      accessToken: 't',
      userId: 'u',
      httpClient: MockClient((r) async {
        if (r.url.path == '/UserViews') {
          return http.Response(
              jsonEncode({
                'Items': [
                  {'Id': 'tv', 'Name': 'TV Shows', 'CollectionType': 'tvshows'},
                ]
              }),
              200);
        }
        final q = r.url.queryParameters;
        final all = switch ((q['ParentId'], q['IncludeItemTypes'])) {
          ('tv', 'Series') => j.series,
          ('tv', 'Episode') => j.episodes,
          ('tv', 'Movie') => j.movies,
          _ => const <Map<String, Object?>>[],
        };
        final start = int.parse(q['StartIndex'] ?? '0'), limit = int.parse(q['Limit'] ?? '500');
        return http.Response(
            jsonEncode({'Items': all.skip(start).take(limit).toList(), 'TotalRecordCount': all.length}), 200);
      }),
    );
  }
}

enum ServerShape { jellyfin, emby, plex }

/// A synthetic library shaped like the lineup-rewrite baseline (design D11):
/// show and movie genres at the rates a typical server tags them, years
/// leaning recent from 1965, 22- or 44-minute episodes in 13-episode seasons
/// a year apart, 85–150 minute movies, songs and music videos in ten music
/// genres. [unnamed] episodes have no show (the Unknown show). With
/// [tagged] false nothing has a genre. The same arguments give the same
/// library.
LibraryIndex syntheticLibrary(
    {int seed = 42, int shows = 120, int movies = 500, int songs = 3000, int videos = 300, int unnamed = 0, bool tagged = true}) {
  final rng = Random(seed);
  const showGenres = <(String, double)>[
    ('Comedy', .38), ('Drama', .36), ('Action', .14), ('Adventure', .14), ('Crime', .16), ('Science Fiction', .1),
    ('Fantasy', .08), ('Animation', .12), ('Thriller', .1), ('Mystery', .1), ('Horror', .05), ('Romance', .08),
    ('Documentary', .08), ('Family', .08), ('Reality', .06), ('Kids', .05), ('Western', .02), ('War', .02),
    ('History', .03),
  ];
  const movieGenres = <(String, double)>[
    ('Comedy', .34), ('Drama', .42), ('Action', .26), ('Adventure', .2), ('Crime', .16), ('Science Fiction', .14),
    ('Fantasy', .1), ('Animation', .06), ('Thriller', .24), ('Mystery', .08), ('Horror', .12), ('Romance', .14),
    ('Documentary', .04), ('Family', .1), ('Western', .03), ('War', .04), ('History', .04), ('Music', .03),
  ];
  // Drawn whether or not they're kept, so [tagged] changes nothing else.
  List<String> pickGenres(List<(String, double)> pool) {
    final g = [for (final (name, p) in pool) if (rng.nextDouble() < p) name];
    final picked = g.isEmpty ? [pool[rng.nextInt(4)].$1] : g.take(4).toList();
    return tagged ? picked : const [];
  }

  int year() => 1965 + (pow(rng.nextDouble(), .55) * 58).round();
  final series = <SeriesEntry>[];
  final episodes = <MediaEntry>[];
  for (var s = 0; s < shows; s++) {
    final y = year();
    final key = 'show $s|$y';
    final genres = pickGenres(showGenres);
    series.add(SeriesEntry(key: key, id: 's$s', name: 'Show $s', year: y, genres: genres));
    final count = 6 + (pow(rng.nextDouble(), 2.2) * 240).round();
    final runtime = Duration(minutes: rng.nextBool() ? 22 : 44);
    for (var e = 0; e < count; e++) {
      final season = e ~/ 13 + 1;
      episodes.add(MediaEntry(
          id: 's$s-e$e',
          kind: MediaKind.episode,
          title: 'S$s E$e',
          runtime: runtime,
          seriesKey: key,
          seriesId: 's$s',
          seriesName: 'Show $s',
          season: season,
          episode: e % 13 + 1,
          year: min(2025, y + season - 1),
          genres: genres));
    }
  }
  if (unnamed > 0) {
    series.add(SeriesEntry(key: SeriesEntry.unknownKey, id: SeriesEntry.unknownKey, name: SeriesEntry.unknownName));
    for (var e = 0; e < unnamed; e++) {
      episodes.add(MediaEntry(
          id: 'u-e$e',
          kind: MediaKind.episode,
          title: 'Unnamed $e',
          runtime: const Duration(minutes: 30),
          seriesKey: SeriesEntry.unknownKey,
          seriesName: SeriesEntry.unknownName,
          year: 1990 + e % 20));
    }
  }
  final movieList = [
    for (var m = 0; m < movies; m++)
      MediaEntry(
          id: 'm$m',
          kind: MediaKind.movie,
          title: 'Movie $m',
          runtime: Duration(minutes: 85 + rng.nextInt(65)),
          year: year(),
          genres: pickGenres(movieGenres)),
  ];
  const musicGenres = ['Rock', 'Pop', 'Hip-Hop', 'R&B', 'Country', 'Electronic', 'Jazz', 'Alternative', 'Metal', 'Soul'];
  List<String> mg() {
    final g = [musicGenres[rng.nextInt(musicGenres.length)], if (rng.nextDouble() < .3) musicGenres[rng.nextInt(10)]];
    return tagged ? g : const [];
  }

  final songList = [
    for (var i = 0; i < songs; i++)
      MediaEntry(
          id: 'song$i',
          kind: MediaKind.song,
          title: 'Song $i',
          runtime: Duration(seconds: 150 + rng.nextInt(150)),
          year: 1960 + rng.nextInt(64),
          artist: 'Artist ${rng.nextInt(400)}',
          genres: mg()),
  ];
  final videoList = [
    for (var i = 0; i < videos; i++)
      MediaEntry(
          id: 'mv$i',
          kind: MediaKind.musicVideo,
          title: 'Video $i',
          runtime: Duration(seconds: 180 + rng.nextInt(120)),
          year: 1980 + rng.nextInt(44),
          artist: 'Artist ${rng.nextInt(150)}',
          genres: mg()),
  ];
  return LibraryIndex(
      series: series, episodes: episodes, movies: movieList, songs: songList, musicVideos: videoList, fetchedAt: DateTime(2026));
}

/// The baseline's large library: 120 shows, 500 movies, 3,000 songs and
/// 300 music videos.
LibraryIndex syntheticLarge({int seed = 42}) => syntheticLibrary(seed: seed);

/// The large library with no genre tags anywhere.
LibraryIndex syntheticNoGenres({int seed = 42}) => syntheticLibrary(seed: seed, tagged: false);

/// A tiny library: 3 shows, 6 movies, 40 songs, 10 music videos.
LibraryIndex syntheticTiny({int seed = 42}) => syntheticLibrary(seed: seed, shows: 3, movies: 6, songs: 40, videos: 10);

/// Music only: 3,000 songs and 300 music videos, nothing else.
LibraryIndex syntheticMusicOnly({int seed = 42}) => syntheticLibrary(seed: seed, shows: 0, movies: 0);

/// The large library with 60,000 songs.
LibraryIndex syntheticHugeMusic({int seed = 42}) => syntheticLibrary(seed: seed, songs: 60000);

/// A library built title by title for the lineup-rewrite scenarios: shows
/// with episode years, movies, songs and music videos with their genres,
/// years and lengths.
class ScenarioLibrary {
  final _series = <SeriesEntry>[];
  final _episodes = <MediaEntry>[];
  final _movies = <MediaEntry>[];
  final _songs = <MediaEntry>[];
  final _videos = <MediaEntry>[];

  /// A show of [episodes] episodes, [minutes] each, from [year], or each
  /// episode's year from [yearOf]; returns its key.
  String show(String name,
      {int episodes = 40, int minutes = 44, List<String> genres = const [], int? year = 2000, int? Function(int e)? yearOf}) {
    final key = '${name.toLowerCase()}|${year ?? ''}';
    final id = 'series-${name.toLowerCase().replaceAll(' ', '-')}';
    _series.add(SeriesEntry(key: key, id: id, name: name, year: year, genres: genres, hasLogo: true));
    for (var e = 0; e < episodes; e++) {
      _episodes.add(MediaEntry(
          id: '$id-e$e',
          kind: MediaKind.episode,
          title: '$name $e',
          runtime: Duration(minutes: minutes),
          seriesKey: key,
          seriesId: id,
          seriesName: name,
          season: e ~/ 20 + 1,
          episode: e % 20 + 1,
          year: yearOf?.call(e) ?? year,
          genres: genres));
    }
    return key;
  }

  /// [count] episodes with no show, [minutes] each.
  void unnamed(int count, {int minutes = 30, int? year}) {
    if (!_series.any((s) => s.isUnknown)) {
      _series.add(SeriesEntry(key: SeriesEntry.unknownKey, id: SeriesEntry.unknownKey, name: SeriesEntry.unknownName));
    }
    for (var e = 0; e < count; e++) {
      _episodes.add(MediaEntry(
          id: 'unnamed-e$e',
          kind: MediaKind.episode,
          title: 'Unnamed $e',
          runtime: Duration(minutes: minutes),
          seriesKey: SeriesEntry.unknownKey,
          seriesName: SeriesEntry.unknownName,
          year: year));
    }
  }

  /// [count] movies `<prefix>-<n>`, [hours] each; returns their ids.
  List<String> movies(String prefix, int count, {double hours = 2, List<String> genres = const [], int? year}) => [
        for (var i = 0; i < count; i++)
          (_movies..add(MediaEntry(
                  id: '$prefix-$i',
                  kind: MediaKind.movie,
                  title: '$prefix $i',
                  runtime: Duration(minutes: (hours * 60).round()),
                  year: year,
                  genres: genres)))
              .last
              .id,
      ];

  /// [count] songs (or music videos) `<prefix>-<n>`, [seconds] each, by
  /// [artists] artists in turn; returns their ids.
  List<String> music(String prefix, int count,
          {int seconds = 200, List<String> genres = const [], int? year, bool videos = false, int artists = 40}) =>
      [
        for (var i = 0; i < count; i++)
          ((videos ? _videos : _songs)
                ..add(MediaEntry(
                    id: '$prefix-$i',
                    kind: videos ? MediaKind.musicVideo : MediaKind.song,
                    title: '$prefix $i',
                    runtime: Duration(seconds: seconds),
                    year: year,
                    artist: '$prefix artist ${i % artists}',
                    genres: genres)))
              .last
              .id,
      ];

  LibraryIndex build() => LibraryIndex(
      series: [..._series],
      episodes: [..._episodes],
      movies: [..._movies],
      songs: [..._songs],
      musicVideos: [..._videos],
      fetchedAt: DateTime(2026));
}

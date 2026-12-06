// lineup-rewrite 1.3: the synthetic libraries the lineup tests use (design
// D11) have the counts asked for, and the same seed gives the same library.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/library/library_index.dart';

import 'lineup_fixture.dart';

void main() {
  String json(LibraryIndex lib) => jsonEncode(lib.toJson());

  test('the large library: 120 shows, 500 movies, 3,000 songs, 300 music videos, all tagged, years 1965–2025', () {
    final lib = syntheticLarge();
    expect(lib.series, hasLength(120));
    expect(lib.movies, hasLength(500));
    expect(lib.songs, hasLength(3000));
    expect(lib.musicVideos, hasLength(300));
    expect(lib.episodes.length, greaterThan(120 * 6));
    expect(lib.series.every((s) => s.genres.isNotEmpty), isTrue);
    expect(lib.movies.every((m) => m.genres.isNotEmpty), isTrue);
    for (final e in [...lib.episodes, ...lib.movies]) {
      expect(e.year, inInclusiveRange(1965, 2025), reason: e.id);
    }
    // Seasons a year apart: a show's later seasons can reach a later decade.
    final spans = {
      for (final s in lib.series)
        s.key: {for (final e in lib.episodesBySeries[s.key]!) e.year! ~/ 10}.length,
    };
    expect(spans.values.any((n) => n > 1), isTrue);
  });

  test('the same seed gives the same library; another seed a different one', () {
    expect(json(syntheticLarge()), json(syntheticLarge()));
    expect(json(syntheticLarge(seed: 7)), isNot(json(syntheticLarge())));
  });

  test('variants: no genres, tiny, music only, 60,000 songs, unnamed episodes', () {
    final bare = syntheticNoGenres();
    expect(bare.series.every((s) => s.genres.isEmpty), isTrue);
    expect([...bare.movies, ...bare.songs, ...bare.musicVideos].every((m) => m.genres.isEmpty), isTrue);
    // Only the tags differ from the large library.
    expect(bare.episodes.length, syntheticLarge().episodes.length);
    expect([for (final m in bare.movies) m.year], [for (final m in syntheticLarge().movies) m.year]);

    final tiny = syntheticTiny();
    expect((tiny.series.length, tiny.movies.length, tiny.songs.length, tiny.musicVideos.length), (3, 6, 40, 10));
    final movieHours = tiny.movies.fold(Duration.zero, (t, m) => t + m.runtime).inMinutes / 60;
    expect(movieHours, lessThan(24), reason: 'a tiny movie collection is under a day');

    final music = syntheticMusicOnly();
    expect((music.series.length, music.episodes.length, music.movies.length), (0, 0, 0));
    expect((music.songs.length, music.musicVideos.length), (3000, 300));

    expect(syntheticHugeMusic().songs, hasLength(60000));

    final withUnknown = syntheticLibrary(shows: 4, movies: 0, songs: 0, videos: 0, unnamed: 70);
    expect(withUnknown.series.where((s) => s.isUnknown), hasLength(1));
    expect(withUnknown.episodesBySeries[SeriesEntry.unknownKey], hasLength(70));
  });
}

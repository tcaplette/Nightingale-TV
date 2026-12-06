// lineup-rewrite 2.1: ChannelSource.items and exact (design D1). An exact
// source plays its whole shows and placed items only; a filter source is
// unchanged; old JSON loads as it did.
import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/channels/channel.dart';
import 'package:nightingale_tv/channels/channel_generator.dart';

import 'lineup_fixture.dart';

void main() {
  final lib = syntheticLarge();
  final comedy = [for (final m in lib.movies) if (titleGenres(m.genres).contains('Comedy')) m.id];
  final drama = [for (final m in lib.movies) if (!titleGenres(m.genres).contains('Comedy')) m.id];

  test('an exact movie source plays only its items, whatever its genres say', () {
    final placed = [...drama.take(5)];
    final source = ChannelSource(genres: const ['Comedy'], includeEpisodes: false, includeMovies: true, items: placed, exact: true);
    final playlist = buildPlaylist(lib, source, PlaybackOrder.random, seed: 1);
    expect(playlist.toSet(), placed.toSet());
  });

  test('an exact show source plays its whole shows and no episode of another, decades and genres aside', () {
    final show = lib.series.firstWhere((s) => (lib.episodesBySeries[s.key]?.length ?? 0) > 30);
    final source = ChannelSource(genres: const ['Western'], decades: const [1900], seriesKeys: [show.key], exact: true);
    final playlist = buildPlaylist(lib, source, PlaybackOrder.cyclic, seed: 1);
    expect(playlist, [for (final e in lib.episodesBySeries[show.key]!) e.id], reason: 'every episode, in airing order');
  });

  test('a filter source (not exact) plays everything it matches, as before; items alone add nothing', () {
    const filter = ChannelSource(genres: ['Comedy'], includeEpisodes: false, includeMovies: true);
    expect(buildPlaylist(lib, filter, PlaybackOrder.random, seed: 1).toSet(), comedy.toSet());
    final withItems = filter.copyWith(items: drama.take(3).toList());
    expect(buildPlaylist(lib, withItems, PlaybackOrder.random, seed: 1).toSet(), comedy.toSet());
  });

  test('an exact music source plays its placed songs only', () {
    final songs = [for (final s in lib.songs.take(40)) s.id];
    final source = ChannelSource(genres: const ['Jazz'], includeEpisodes: false, includeSongs: true, items: songs, exact: true);
    expect(buildPlaylist(lib, source, PlaybackOrder.random, seed: 1).toSet(), songs.toSet());
  });

  test('JSON: written only when set, read back equal; old JSON loads unchanged', () {
    const old = {'genres': ['Comedy'], 'episodes': false, 'movies': true};
    final read = ChannelSource.fromJson(old);
    expect(read.exact, isFalse);
    expect(read.items, isEmpty);
    expect(read.toJson(), old);
    final exact = read.copyWith(items: const ['m1', 'm2'], exact: true);
    expect(exact.toJson(), {...old, 'items': ['m1', 'm2'], 'exact': true});
    expect(ChannelSource.fromJson(exact.toJson()), exact);
  });

  test('equality and copyWith cover every field', () {
    const a = ChannelSource(genres: ['Comedy'], seriesKeys: ['s|1'], items: ['m1'], exact: true);
    expect(a, const ChannelSource(genres: ['Comedy'], seriesKeys: ['s|1'], items: ['m1'], exact: true));
    expect(a.hashCode, const ChannelSource(genres: ['Comedy'], seriesKeys: ['s|1'], items: ['m1'], exact: true).hashCode);
    expect(a.copyWith(exact: false), isNot(a));
    expect(a.copyWith(items: const ['m2']), isNot(a));
    expect(a.copyWith(genres: const ['Drama']).items, ['m1']);
    expect(a.copyWith(genres: const ['Drama']).exact, isTrue);
    expect(const ChannelSource(includeSongs: true), isNot(const ChannelSource(includeMusicVideos: true)));
  });
}

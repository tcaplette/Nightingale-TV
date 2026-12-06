// lineup-rewrite 2.2: a generated channel's name, icon, order and theme come
// from its id, and an exact source's summary line from that theme.
import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/channels/channel.dart';
import 'package:nightingale_tv/channels/channel_generator.dart';
import 'package:nightingale_tv/channels/source_summary.dart';

void main() {
  test('every generated id form: name, icon, order and the filter of its theme', () {
    final cases = <String, (String, String, PlaybackOrder, List<String>, List<int>, String)>{
      'auto:all-shows': ('All Shows', 'tv', PlaybackOrder.random, [], [], 'shows'),
      'auto:movies': ('Movie Channel', 'movie', PlaybackOrder.random, [], [], 'movies'),
      'auto:genre:Comedy': ('Laugh Track', 'theater_comedy', PlaybackOrder.cyclic, ['Comedy'], [], 'shows'),
      'auto:genre:Bollywood': ('Bollywood', 'live_tv', PlaybackOrder.cyclic, ['Bollywood'], [], 'shows'),
      'auto:decade:1990': ('90s TV', 'tv', PlaybackOrder.cyclic, [], [1990], 'shows'),
      'auto:decade:1990:Comedy': ('90s Comedy TV', 'theater_comedy', PlaybackOrder.cyclic, ['Comedy'], [1990], 'shows'),
      'auto:movies:Horror': ('Horror Movies', 'nightlight', PlaybackOrder.random, ['Horror'], [], 'movies'),
      'auto:movies:Bollywood': ('Bollywood Movies', 'local_movies', PlaybackOrder.random, ['Bollywood'], [], 'movies'),
      'auto:movies:decade:1980': ('80s Movies', 'local_movies', PlaybackOrder.random, [], [1980], 'movies'),
      'auto:movies:decade:1980:Action': ('80s Action Movies', 'bolt', PlaybackOrder.random, ['Action'], [1980], 'movies'),
      'auto:movies:decade:2000:Sci-Fi': ('2000s Sci-Fi Movies', 'rocket_launch', PlaybackOrder.random, ['Sci-Fi'], [2000], 'movies'),
      'auto:radio': ('Music Radio', 'radio', PlaybackOrder.random, [], [], 'songs'),
      'auto:radio:genre:Rock': ('Rock Radio', 'radio', PlaybackOrder.random, ['Rock'], [], 'songs'),
      'auto:radio:decade:1940': ('40s Radio', 'radio', PlaybackOrder.random, [], [1940], 'songs'),
      'auto:music-videos': ('Music Videos', 'music_video', PlaybackOrder.random, [], [], 'videos'),
      'auto:music-videos:genre:Pop': ('Pop Music Videos', 'music_video', PlaybackOrder.random, ['Pop'], [], 'videos'),
      'auto:music-videos:decade:2010': ('2010s Music Videos', 'music_video', PlaybackOrder.random, [], [2010], 'videos'),
    };
    for (final MapEntry(key: id, value: (name, icon, order, genres, decades, plays)) in cases.entries) {
      final t = generatedTheme(id);
      expect(t, isNotNull, reason: id);
      expect((t!.name, t.icon.kind, t.icon.value, t.order), (name, ChannelIconKind.builtin, icon, order), reason: id);
      expect(t.source.genres, genres, reason: id);
      expect(t.source.decades, decades, reason: id);
      final s = t.source;
      expect(
          switch (plays) {
            'shows' => s.includeEpisodes && !s.includeMovies && !s.isMusic,
            'movies' => !s.includeEpisodes && s.includeMovies,
            'songs' => s.includeSongs && !s.includeMusicVideos && !s.includeEpisodes,
            _ => s.includeMusicVideos && !s.includeSongs && !s.includeEpisodes,
          },
          isTrue,
          reason: id);
    }
  });

  test('not a generated theme: show channels, user channels, live channels, garbage', () {
    for (final id in ['auto:show:cheers|1982', 'c:1234', 'live:abc', 'auto:decade:x', 'auto:movies:decade:', 'auto:radio:decade:x']) {
      expect(generatedTheme(id), isNull, reason: id);
    }
  });

  test('an exact source says what its theme plays', () {
    String summary(String id, {List<String> shows = const [], List<String> items = const []}) =>
        describeExact(generatedTheme(id)!.source.copyWith(seriesKeys: shows, items: items, exact: true));
    expect(summary('auto:decade:1990:Comedy', shows: ['a|1']), 'Plays 90s comedy shows.');
    expect(summary('auto:genre:Drama', shows: ['a|1']), 'Plays drama shows.');
    expect(summary('auto:all-shows', shows: ['a|1']), 'Plays shows.');
    expect(summary('auto:movies', items: ['m1']), 'Plays movies.');
    expect(summary('auto:movies:decade:1980:Action', items: ['m1']), 'Plays 80s action movies.');
    // A genre's Evening block plays the movies placed in it.
    expect(describeExact(const ChannelSource(genres: ['Comedy'], includeEpisodes: false, includeMovies: true, exact: true)),
        'Plays comedy movies.');
  });
}

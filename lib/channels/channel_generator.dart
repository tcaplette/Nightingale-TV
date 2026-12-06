import 'dart:math';

import 'package:flutter/foundation.dart';

import '../commercials/break_plan.dart';
import '../library/library_index.dart';
import '../playback/playback_diagnostics.dart';
import '../profiles/profile.dart';
import 'channel.dart';
import 'lineup_allocator.dart';
import 'program_block.dart';

/// The merged genre of thrillers, mysteries and suspense (genres-and-decades).
const thrillerAndMystery = 'Thriller & Mystery';

/// The genres one server tag counts as (genres-and-decades D1): the many
/// spellings providers use merge, and a combined tag ("Action & Adventure",
/// "Sci-Fi & Fantasy") counts as both of its genres.
Set<String> genresOf(String raw) {
  final g = raw.trim().toLowerCase();
  const map = <String, List<String>>{
    'action': ['Action'],
    'adventure': ['Adventure'],
    'action & adventure': ['Action', 'Adventure'],
    'action and adventure': ['Action', 'Adventure'],
    'science fiction': ['Sci-Fi'],
    'sci-fi': ['Sci-Fi'],
    'fantasy': ['Fantasy'],
    'sci-fi & fantasy': ['Sci-Fi', 'Fantasy'],
    'science fiction & fantasy': ['Sci-Fi', 'Fantasy'],
    'children': ['Kids'],
    'kids': ['Kids'],
    'animation': ['Animation'],
    'anime': ['Animation'],
    'comedy': ['Comedy'],
    'sitcom': ['Comedy'],
    'family': ['Family'],
    'drama': ['Drama'],
    'crime': ['Crime'],
    'mystery': [thrillerAndMystery],
    'thriller': [thrillerAndMystery],
    'suspense': [thrillerAndMystery],
    'horror': ['Horror'],
    'romance': ['Romance'],
    'documentary': ['Documentary'],
    'music': ['Music'],
    'musical': ['Music'],
    'reality': ['Reality'],
    'game show': ['Game Shows'],
    'western': ['Western'],
    'war': ['War'],
    'history': ['History'],
    'news': ['News'],
    'talk': ['Talk'],
    'soap': ['Soap'],
    'sport': ['Sports'],
    'sports': ['Sports'],
  };
  final mapped = map[g];
  if (mapped != null) return {...mapped};
  final kept = raw.trim();
  return kept.isEmpty ? {} : {kept};
}

/// A title's genres: every genre its [tags] count as, in the order the
/// server first lists them.
Set<String> titleGenres(Iterable<String> tags) => {for (final t in tags) ...genresOf(t)};

/// Saved genre names from before the 12 major genres, converted
/// (genres-and-decades D2): "Action & Adventure" is Action and Adventure,
/// "Sci-Fi & Fantasy" is Sci-Fi and Fantasy, Thriller and Mystery are
/// Thriller & Mystery. Without old names, [saved] comes back as it was.
List<String> migrateGenres(List<String> saved) {
  const old = {
    'Action & Adventure': ['Action', 'Adventure'],
    'Sci-Fi & Fantasy': ['Sci-Fi', 'Fantasy'],
    'Thriller': [thrillerAndMystery],
    'Mystery': [thrillerAndMystery],
  };
  if (!saved.any(old.containsKey)) return saved;
  return {for (final g in saved) ...(old[g] ?? [g])}.toList()..sort();
}

/// Merges the many spellings music metadata uses for the same genre
/// ("Hip Hop/Rap" and "Rap" are Hip-Hop).
String normalizeMusicGenre(String raw) {
  final g = raw.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  const map = {
    'hip hop': 'Hip-Hop',
    'hip-hop': 'Hip-Hop',
    'hiphop': 'Hip-Hop',
    'rap': 'Hip-Hop',
    'hip hop/rap': 'Hip-Hop',
    'hip-hop/rap': 'Hip-Hop',
    'rap/hip hop': 'Hip-Hop',
    'r&b': 'R&B',
    'rnb': 'R&B',
    'r and b': 'R&B',
    'r & b': 'R&B',
    'rhythm and blues': 'R&B',
    'rhythm & blues': 'R&B',
    'r&b/soul': 'R&B',
    'soul': 'Soul',
    'rock': 'Rock',
    'classic rock': 'Rock',
    'rock & roll': 'Rock',
    "rock 'n' roll": 'Rock',
    'rock and roll': 'Rock',
    'hard rock': 'Rock',
    'alternative': 'Alternative',
    'alternative rock': 'Alternative',
    'alt rock': 'Alternative',
    'alt-rock': 'Alternative',
    'indie': 'Indie',
    'indie rock': 'Indie',
    'indie pop': 'Indie',
    'pop': 'Pop',
    'pop rock': 'Pop',
    'dance': 'Dance',
    'dance-pop': 'Dance',
    'dance pop': 'Dance',
    'electronic': 'Electronic',
    'electronica': 'Electronic',
    'edm': 'Electronic',
    'metal': 'Metal',
    'heavy metal': 'Metal',
    'punk': 'Punk',
    'punk rock': 'Punk',
    'country': 'Country',
    'jazz': 'Jazz',
    'blues': 'Blues',
    'classical': 'Classical',
    'reggae': 'Reggae',
    'latin': 'Latin',
    'folk': 'Folk',
    'soundtrack': 'Soundtrack',
    'soundtracks': 'Soundtrack',
    'ost': 'Soundtrack',
    'score': 'Soundtrack',
    'oldies': 'Oldies',
  };
  return map[g] ?? raw.trim();
}

/// The decade (its first year) of [year], from the 1900s to the 2090s.
int? decadeOf(int? year) {
  if (year == null || year < 1900 || year >= 2100) return null;
  return year ~/ 10 * 10;
}

/// "1900s" and "1910s", then "20s" … "90s", then "2000s", "2010s" …
String decadeName(int decade) => decade >= 1920 && decade < 2000 ? '${decade % 100}s' : '${decade}s';

/// [item]'s decade: a movie's or song's by its year, an episode's by its
/// own year, or its show's when it has none (genres-and-decades).
int? itemDecade(LibraryIndex library, MediaEntry item) =>
    decadeOf(item.year ?? library.seriesByKey[item.seriesKey]?.year);

/// Cable-style names and icons for genre channels.
const _genreStyle = <String, (String name, String icon)>{
  'Kids': ('Kids Zone', 'child_care'),
  'Animation': ('Toon TV', 'animation'),
  'Comedy': ('Laugh Track', 'theater_comedy'),
  'Family': ('Family Room', 'family_restroom'),
  'Action': ('Action TV', 'bolt'),
  'Adventure': ('Adventure TV', 'public'),
  'Sci-Fi': ('Sci-Fi TV', 'rocket_launch'),
  'Fantasy': ('Fantasy TV', 'castle'),
  thrillerAndMystery: ('Mystery & Thrills', 'search'),
  'Drama': ('Drama Central', 'theaters'),
  'Crime': ('Crime & Justice', 'local_police'),
  'Horror': ('Fright Night', 'nightlight'),
  'Romance': ('Romance TV', 'favorite'),
  'Documentary': ('Discovery Zone', 'explore'),
  'Music': ('Music TV', 'music_note'),
  'Reality': ('Reality TV', 'videocam'),
  'Game Shows': ('Game Show TV', 'casino'),
  'Western': ('Frontier TV', 'landscape'),
  'History': ('History TV', 'account_balance'),
  'Sports': ('Sports TV', 'sports_football'),
  'News': ('News TV', 'newspaper'),
};

/// What a generated channel is, read from its id (lineup-rewrite 2.2): its
/// name, icon, play order, and the filter of its theme (genres, decades and
/// what it plays), which an exact source keeps for the summary line and for
/// older app versions. Show channels ("auto:show:") are named after their
/// show, so they have none; null for an id that isn't a generated theme.
({String name, ChannelIcon icon, ChannelSource source, PlaybackOrder order})? generatedTheme(String id) {
  if (!id.startsWith('auto:')) return null;
  final rest = id.substring('auto:'.length);
  ChannelSource movies({List<String> genres = const [], List<int> decades = const []}) =>
      ChannelSource(genres: genres, decades: decades, includeEpisodes: false, includeMovies: true);
  ChannelIcon genreIcon(String g, String fallback) => ChannelIcon.builtin(_genreStyle[g]?.$2 ?? fallback);
  // "1980" or "1980:Action": a decade, then maybe a genre (which may hold ':').
  (int, String?)? decadeAndGenre(String s) {
    final at = s.indexOf(':');
    final decade = int.tryParse(at < 0 ? s : s.substring(0, at));
    if (decade == null) return null;
    return (decade, at < 0 ? null : s.substring(at + 1));
  }

  switch (rest) {
    case 'all-shows':
      return (name: 'All Shows', icon: const ChannelIcon.builtin('tv'), source: const ChannelSource(), order: PlaybackOrder.random);
    case 'movies':
      return (name: 'Movie Channel', icon: const ChannelIcon.builtin('movie'), source: movies(), order: PlaybackOrder.random);
  }
  for (final videos in [true, false]) {
    final kind = videos ? 'music-videos' : 'radio';
    final icon = ChannelIcon.builtin(videos ? 'music_video' : 'radio');
    ChannelSource source({List<String> genres = const [], List<int> decades = const []}) => ChannelSource(
        genres: genres, decades: decades, includeEpisodes: false, includeSongs: !videos, includeMusicVideos: videos);
    String named(String what) => videos ? '$what Music Videos' : '$what Radio';
    if (rest == kind) {
      return (name: videos ? 'Music Videos' : 'Music Radio', icon: icon, source: source(), order: PlaybackOrder.random);
    }
    if (rest.startsWith('$kind:genre:')) {
      final g = rest.substring('$kind:genre:'.length);
      return (name: named(g), icon: icon, source: source(genres: [g]), order: PlaybackOrder.random);
    }
    if (rest.startsWith('$kind:decade:')) {
      final d = int.tryParse(rest.substring('$kind:decade:'.length));
      if (d == null) return null;
      return (name: named(decadeName(d)), icon: icon, source: source(decades: [d]), order: PlaybackOrder.random);
    }
  }
  if (rest.startsWith('movies:decade:')) {
    final (d, g) = decadeAndGenre(rest.substring('movies:decade:'.length)) ?? (null, null);
    if (d == null) return null;
    return g == null
        ? (name: '${decadeName(d)} Movies', icon: const ChannelIcon.builtin('local_movies'), source: movies(decades: [d]), order: PlaybackOrder.random)
        : (name: '${decadeName(d)} $g Movies', icon: genreIcon(g, 'local_movies'), source: movies(genres: [g], decades: [d]), order: PlaybackOrder.random);
  }
  if (rest.startsWith('movies:')) {
    final g = rest.substring('movies:'.length);
    return (name: '$g Movies', icon: genreIcon(g, 'local_movies'), source: movies(genres: [g]), order: PlaybackOrder.random);
  }
  if (rest.startsWith('genre:')) {
    final g = rest.substring('genre:'.length);
    final style = _genreStyle[g] ?? (g, 'live_tv');
    return (name: style.$1, icon: ChannelIcon.builtin(style.$2), source: ChannelSource(genres: [g]), order: PlaybackOrder.cyclic);
  }
  if (rest.startsWith('decade:')) {
    final (d, g) = decadeAndGenre(rest.substring('decade:'.length)) ?? (null, null);
    if (d == null) return null;
    return g == null
        ? (name: '${decadeName(d)} TV', icon: const ChannelIcon.builtin('tv'), source: ChannelSource(decades: [d]), order: PlaybackOrder.cyclic)
        : (name: '${decadeName(d)} $g TV', icon: genreIcon(g, 'live_tv'), source: ChannelSource(genres: [g], decades: [d]), order: PlaybackOrder.cyclic);
  }
  return null;
}

/// The rules of the generated lineup (lineup-rewrite D3), in hours.
class GeneratorOptions {
  const GeneratorOptions({
    this.minChannelHours = 24,
    this.minShowsPerGroup = 2,
    this.minEpisodesForShowChannel = 60,
    this.maxShowChannels = 6,
    this.showsPerShowChannel = 8,
  });

  /// What every generated channel and Evening block holds at least: the
  /// runtimes of its titles added up, so it doesn't repeat within a day.
  final int minChannelHours;

  /// What a show genre, decade or decade + genre channel holds at least.
  final int minShowsPerGroup;

  /// What a show needs for a channel of its own, which must also hold
  /// [minChannelHours].
  final int minEpisodesForShowChannel;
  final int maxShowChannels;

  /// One show channel for every this many named shows (cable-lineup D2),
  /// up to [maxShowChannels].
  final int showsPerShowChannel;

  /// How many show channels [library] has room for: one per
  /// [showsPerShowChannel] named shows, at most [maxShowChannels].
  int showChannelCap(LibraryIndex library) =>
      min(maxShowChannels, library.series.where((s) => !s.isUnknown).length ~/ showsPerShowChannel);
}

/// Builds the default lineup from the library, the way a cable company
/// would: mix channels, genre, decade and decade + genre channels, show
/// marathons, movie and music channels, with every title in one home
/// ([LineupAllocator], lineup-rewrite D2).
class ChannelGenerator {
  ChannelGenerator(this.library,
      {this.options = const GeneratorOptions(),
      DateTime? anchor,
      this.planOf,
      this.channelLimit,
      this.musicChannels = true,
      this.frozen = const {},
      this.noEvening = const {}})
      : anchor = anchor ?? _defaultAnchor();

  final LibraryIndex library;
  final GeneratorOptions options;
  final DateTime anchor;

  /// The break plan a channel will air with, which sizes its Daytime
  /// lineup; slots are runtimes without it.
  final BreakPlan Function(Channel channel)? planOf;

  /// The Channels setting (null: Automatic) and the Music channels
  /// setting (lineup-rewrite D6).
  final int? channelLimit;
  final bool musicChannels;

  /// Movies the user's edited Evening blocks play (D5): placed nowhere.
  final Set<String> frozen;

  /// Genre channels whose Evening block can't be made.
  final Set<String> noEvening;

  /// The generated Daytime and Evening blocks of the last [generate].
  List<ProgramBlock> blocks = const [];

  /// How many generated channels the library could fill, from the last
  /// [generate].
  int capacity = 0;

  /// The time a new lineup is anchored by. Tests whose screens are drawn
  /// at a fixed time set it, so the lineup doesn't depend on the day the
  /// test runs.
  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  /// Local midnight today, so the lineup "started" at a tidy time.
  static DateTime _defaultAnchor() {
    final now = clock();
    return DateTime(now.year, now.month, now.day);
  }

  List<Channel> generate() {
    final allocation = LineupAllocator(library,
            options: options, limit: channelLimit, music: musicChannels, frozen: frozen, noEvening: noEvening)
        .allocate();
    capacity = allocation.capacity;
    var number = 1;
    final channels = [
      for (final a in allocation.channels) channelFor(library, a, number: number++, anchor: anchor),
    ];
    nameApart(library, channels);
    PlaybackDiagnostics.note('LINEUP', 'generated (capacity ${allocation.capacity}): '
        '${[for (final c in channels) '${c.number} ${c.name} (${c.playlist.length})'].join(', ')}');
    blocks = dayparts(library, channels, evenings: allocation.evenings, anchor: anchor, planOf: planOf);
    for (final c in channels) {
      final daytime = blocks.where((b) => b.id == daypartId(c.id, Daypart.daytime)).firstOrNull;
      c.playlist = withoutDaytime(library, c.playlist, daytime);
    }
    return channels;
  }

  /// [playlist] (a channel's regular loop) without the shows of its
  /// [daytime] lineup, which air there instead (cable-dayparts, lineup-
  /// rewrite D5), so neither repeats the other within a day; unchanged
  /// without a Daytime that's on, or when nothing else would be left.
  static List<String> withoutDaytime(LibraryIndex library, List<String> playlist, ProgramBlock? daytime) {
    if (daytime == null || !daytime.enabled || !daytime.hasLineup) return playlist;
    final shows = {for (final s in daytime.lineup) s.seriesKey};
    final kept = [for (final id in playlist) if (!shows.contains(library[id]?.seriesKey)) id];
    return kept.isEmpty ? playlist : kept;
  }

  /// The exact source (lineup-rewrite D1) of allocated channel [a]: its
  /// members, with its theme's genres, decades and kinds kept for the
  /// summary line and older app versions.
  static ChannelSource sourceFor(AllocatedChannel a) {
    final theme = generatedTheme(a.id)?.source ?? const ChannelSource();
    return theme.copyWith(seriesKeys: a.shows, items: a.items, exact: true);
  }

  /// A new generated channel numbered [number] for allocated channel [a].
  static Channel channelFor(LibraryIndex library, AllocatedChannel a, {required int number, required DateTime anchor}) {
    final source = sourceFor(a);
    final theme = generatedTheme(a.id);
    final show = theme == null ? library.seriesByKey[a.shows.firstOrNull] : null;
    final order = theme?.order ?? PlaybackOrder.cyclic;
    return Channel(
      id: a.id,
      number: number,
      name: theme?.name ?? show?.name ?? a.id,
      icon: theme?.icon ??
          (show != null && show.hasLogo
              ? ChannelIcon(kind: ChannelIconKind.jellyfin, value: show.id)
              : const ChannelIcon.builtin('live_tv')),
      source: source,
      order: order,
      playlist: buildPlaylist(library, source, order, seed: stableHash(a.id)),
      anchor: anchor,
      // Automatic breaks pad slots for shows; a padded 3-minute song isn't radio.
      commercialPlan: source.isMusic ? BreakPlan.off : null,
    );
  }

  static const daytimeStart = 6 * 60, eveningStart = 18 * 60, eveningEnd = 0;

  /// The id of [channelId]'s generated [part] block.
  static String daypartId(String channelId, Daypart part) => 'lineup:${part.name}:$channelId';

  /// Whether [c] is a generated show genre channel, the only kind with
  /// dayparts.
  static bool isGenreChannel(Channel c) => c.auto && !c.isLive && c.id.startsWith('auto:genre:');

  /// The Daytime and Evening blocks (cable-dayparts) of [channels]'
  /// generated genre channels, airing from [anchor]. A channel's Evening
  /// plays the movies placed in it ([evenings], by channel id, from
  /// [LineupAllocator]); one with none placed gets no Evening.
  ///
  /// Daytime is a lineup of two-episode stacks of the channel's shows, the
  /// most episodes first, as many as fit 12 hours by their average slot
  /// under [planOf]'s plan. Its shows leave the regular loop, so neither
  /// repeats the other within a day (lineup-rewrite D5): a show joins only
  /// while the shows left for the loop hold a day, and only with at least
  /// as many episodes as the lineup airs of it in a day. A channel with no
  /// show that can join gets no Daytime.
  static List<ProgramBlock> dayparts(LibraryIndex library, List<Channel> channels,
      {required DateTime anchor,
      BreakPlan Function(Channel channel)? planOf,
      Map<String, List<String>> evenings = const {}}) {
    final day = DateTime(anchor.year, anchor.month, anchor.day);
    const everyDay = {1, 2, 3, 4, 5, 6, 7};
    final blocks = <ProgramBlock>[];
    for (final c in channels) {
      if (!isGenreChannel(c)) continue;
      final plan = planOf?.call(c) ?? BreakPlan.off;
      // Its members: the regular loop leaves the Daytime shows out.
      final shows = c.source.exact ? c.source.seriesKeys.toSet() : {for (final id in c.playlist) ?library[id]?.seriesKey};
      int episodesOf(String show) => library.episodesBySeries[show]?.length ?? 0;
      final biggest = [for (final k in shows) if (episodesOf(k) > 0) k]
        ..sort((a, b) {
          final bySize = episodesOf(b).compareTo(episodesOf(a));
          return bySize != 0 ? bySize : a.compareTo(b);
        });
      Duration averageSlot(String show) {
        final eps = library.episodesBySeries[show]!;
        final total = eps.fold(0, (n, e) => n + resolve(plan, e.runtime).slotLength.inMicroseconds);
        return Duration(microseconds: total ~/ eps.length);
      }

      Duration length(String show) => library.episodesBySeries[show]!.fold(Duration.zero, (t, e) => t + e.runtime);
      final lineup = <String>[];
      var used = Duration.zero;
      const daytime = Duration(hours: 12), wholeDay = Duration(hours: 24);
      var left = biggest.fold(Duration.zero, (t, k) => t + length(k));
      for (final show in biggest) {
        final stack = averageSlot(show) * 2;
        if (used + stack > daytime) break;
        if (left - length(show) < wholeDay) continue;
        lineup.add(show);
        used += stack;
        left -= length(show);
      }
      // Each pass airs two episodes of each show, as many passes as fit 12
      // hours: a show with fewer episodes than that would repeat in a day.
      for (;;) {
        final passes = used == Duration.zero ? 0 : (daytime.inMicroseconds / used.inMicroseconds).ceil();
        final short = lineup.where((k) => episodesOf(k) < 2 * passes).toList();
        if (short.isEmpty) break;
        final drop = short.reduce((a, b) => episodesOf(a) <= episodesOf(b) ? a : b);
        lineup.remove(drop);
        used -= averageSlot(drop) * 2;
      }
      if (lineup.isNotEmpty) {
        blocks.add(ProgramBlock(
          id: daypartId(c.id, Daypart.daytime),
          title: 'Daytime',
          channelId: c.id,
          days: {...everyDay},
          startMinute: daytimeStart,
          endMinute: eveningStart,
          source: c.source,
          order: c.order,
          lineup: [for (final k in lineup) LineupSlot(seriesKey: k, count: 2)],
          playlist: [
            for (final k in lineup)
              for (final e in library.episodesBySeries[k]!) e.id,
          ],
          anchor: day,
          generated: Daypart.daytime,
        ));
      }

      final movies = evenings[c.id];
      if (movies == null || movies.isEmpty) continue;
      final id = daypartId(c.id, Daypart.evening);
      final source = ChannelSource(
          genres: c.source.genres, includeEpisodes: false, includeMovies: true, items: movies, exact: true);
      final playlist = buildPlaylist(library, source, PlaybackOrder.random, seed: stableHash(id));
      blocks.add(ProgramBlock(
        id: id,
        title: 'Movie Night',
        channelId: c.id,
        days: {...everyDay},
        startMinute: eveningStart,
        endMinute: eveningEnd,
        source: source,
        order: PlaybackOrder.random,
        playlist: playlist,
        anchor: day,
        generated: Daypart.evening,
      ));
    }
    return blocks;
  }

  /// Gives generated [channels] that share a name their own (lineup-dedup
  /// D4): the first channel of the name that isn't a show's keeps it (one
  /// in [keep], the lineup's own, when there is one), the others add their
  /// kind ("Name (Show)"), or a show's year next to a show of the same name.
  static void nameApart(LibraryIndex library, List<Channel> channels, {Set<String> keep = const {}}) {
    final byName = <String, List<Channel>>{};
    for (final c in channels) {
      byName.putIfAbsent(c.name.toLowerCase(), () => []).add(c);
    }
    final taken = byName.keys.toSet();
    bool isShow(Channel c) => c.id.startsWith('auto:show:');
    for (final group in byName.values.where((g) => g.length > 1)) {
      final kept = group.where((c) => keep.contains(c.id)).firstOrNull ??
          group.where((c) => !isShow(c)).firstOrNull ??
          group.first;
      for (final c in group) {
        if (c == kept || keep.contains(c.id)) continue;
        final year = isShow(c) && isShow(kept) ? library.seriesByKey[c.source.seriesKeys.firstOrNull]?.year : null;
        final label = year?.toString() ?? _kindOf(c);
        var name = '${c.name} ($label)';
        for (var n = 2; taken.contains(name.toLowerCase()); n++) {
          name = '${c.name} ($label $n)';
        }
        taken.add(name.toLowerCase());
        c.name = name;
      }
    }
  }

  static String _kindOf(Channel c) => switch (c.id) {
        final id when id.startsWith('auto:show:') => 'Show',
        final id when id.startsWith('auto:movies') => 'Movies',
        final id when id.startsWith('auto:music-videos') => 'Music Videos',
        final id when id.startsWith('auto:radio') => 'Radio',
        _ => 'Shows',
      };

  /// Whether [c] is a decade + genre channel.
  static bool isPairChannel(Channel c) => c.source.decades.isNotEmpty && c.source.genres.isNotEmpty;
}

/// A music channel's playlist holds at most this many items: a fixed
/// sample, about 150 hours of songs.
const maxMusicPlaylist = 3000;

/// The [maxMusicPlaylist] items of [items] a music channel seeded with
/// [seed] keeps: the same ones for the same library, every time.
List<MediaEntry> musicSample(List<MediaEntry> items, int seed) {
  if (items.length <= maxMusicPlaylist) return items;
  final keyed = [for (final m in items) (stableHash('$seed|${m.id}'), m)]..sort((a, b) => a.$1.compareTo(b.$1));
  return [for (final k in keyed.take(maxMusicPlaylist)) k.$2];
}

/// Resolves [source] against the library and orders it.
List<String> buildPlaylist(LibraryIndex library, ChannelSource source, PlaybackOrder order,
    {required int seed}) {
  if (source.isMusic) {
    final genres = source.genres.toSet();
    final decades = source.decades.toSet();
    // An exact source (lineup-rewrite D1) plays its placed items only.
    final placed = source.exact ? source.items.toSet() : null;
    bool wanted(MediaEntry m) =>
        placed != null
            ? placed.contains(m.id)
            : (genres.isEmpty || m.genres.map(normalizeMusicGenre).any(genres.contains)) &&
                (decades.isEmpty || decades.contains(decadeOf(m.year)));
    final items = musicSample([
      if (source.includeMusicVideos) ...library.musicVideos.where(wanted),
      if (source.includeSongs) ...library.songs.where(wanted),
    ], seed);
    // Music always shuffles, never the same artist twice in a row.
    return [for (final e in _spreadShuffle(items, Random(seed))) e.id];
  }

  final (:shows, :movies) = _select(library, source);
  return _ordered(shows, movies, order, seed);
}

/// [ids] (episodes and movies) in [order], as [buildPlaylist] orders a
/// source's: a shared channel's copy reordered or reshuffled by its
/// receiver (channel-sharing). Ids the library doesn't have are left out.
List<String> orderItems(LibraryIndex library, Iterable<String> ids, PlaybackOrder order, {required int seed}) {
  final wanted = ids.toSet();
  final shows = <String, List<MediaEntry>>{};
  final movies = <MediaEntry>[];
  for (final s in library.series) {
    final eps = [for (final e in library.episodesBySeries[s.key] ?? const <MediaEntry>[]) if (wanted.contains(e.id)) e];
    if (eps.isNotEmpty) shows[s.key] = eps;
  }
  for (final m in library.movies) {
    if (wanted.contains(m.id)) movies.add(m);
  }
  return _ordered(shows, movies, order, seed);
}

List<String> _ordered(Map<String, List<MediaEntry>> shows, List<MediaEntry> movies, PlaybackOrder order, int seed) {
  final rng = Random(seed);
  final List<MediaEntry> ordered;
  switch (order) {
    case PlaybackOrder.cyclic:
      ordered = _interleave(shows, rng);
      // Movies have no airing order; slot them in shuffled.
      if (movies.isNotEmpty) {
        final shuffled = [...movies]..shuffle(rng);
        ordered.addAll(shuffled);
      }
    case PlaybackOrder.random:
      ordered = _spreadShuffle([for (final eps in shows.values) ...eps, ...movies], rng);
    case PlaybackOrder.weighted:
      ordered = _spread(_weightedShuffle([for (final eps in shows.values) ...eps, ...movies], rng));
  }
  return [for (final e in ordered) e.id];
}

/// The episodes (by show, in airing order) and movies a show-and-movie
/// [source] plays, unordered.
({Map<String, List<MediaEntry>> shows, List<MediaEntry> movies}) _select(LibraryIndex library, ChannelSource source) {
  // An exact source (lineup-rewrite D1): its whole shows and its placed
  // movies, whatever their genres, decades or the include flags say.
  if (source.exact) {
    final keys = source.seriesKeys.toSet();
    final items = source.items.toSet();
    return (
      shows: {
        for (final s in library.series)
          if (keys.contains(s.key) && (library.episodesBySeries[s.key]?.isNotEmpty ?? false))
            s.key: library.episodesBySeries[s.key]!,
      },
      movies: [for (final m in library.movies) if (items.contains(m.id)) m],
    );
  }
  final genres = source.genres.toSet();
  final excluded = source.excluded.toSet();
  bool genreMatch(Iterable<String> itemGenres) => genres.isEmpty || titleGenres(itemGenres).any(genres.contains);
  // Decades narrow every choice, picked shows and roots included; an
  // episode goes by its own year, else its show's (genre-decade-channels D3).
  final decades = source.decades.toSet();
  bool decadeMatch(int? year) => decades.isEmpty || decades.contains(decadeOf(year));

  // With roots, the other choices add to them (custom-channels D2): roots
  // alone play only the roots, and no genre or decade no longer means
  // every show.
  final rooted = <String>{for (final r in source.roots) ...?library.itemsByRoot[r.itemId]};
  final byRootOnly = source.roots.isNotEmpty && genres.isEmpty && decades.isEmpty;
  // A minimum rating narrows everything, roots and picked shows included;
  // episodes go by their show's rating (late-night-drift D2).
  final floor = source.ratingFloor;
  bool rated(String? rating) {
    if (floor == null) return true;
    final rank = ratingRank(rating);
    return rank != null && rank >= floor.rank;
  }

  final shows = <String, List<MediaEntry>>{};
  for (final s in library.series) {
    if (!rated(s.officialRating)) continue;
    final eps = library.episodesBySeries[s.key];
    if (eps == null || eps.isEmpty) continue;
    final whole = source.includeEpisodes &&
        (source.seriesKeys.isNotEmpty
            ? source.seriesKeys.contains(s.key)
            : !byRootOnly && !excluded.contains(s.key) && genreMatch(s.genres));
    final picked = [
      for (final e in eps)
        if ((whole || rooted.contains(e.id)) && decadeMatch(e.year ?? s.year)) e,
    ];
    if (picked.isNotEmpty) shows[s.key] = picked;
  }
  final movies = [
    for (final m in library.movies)
      if (((source.includeMovies && genreMatch(m.genres) && !excluded.contains(m.id)) || rooted.contains(m.id)) &&
          rated(m.officialRating) &&
          decadeMatch(m.year))
        m,
  ];
  return (shows: shows, movies: movies);
}

/// Spreads each show's episodes evenly across the loop, in airing order.
/// A 175-episode show and a 6-episode show both play every episode exactly
/// once per loop, with the short show's episodes spaced out rather than
/// bunched up or endlessly repeated.
List<MediaEntry> _interleave(Map<String, List<MediaEntry>> shows, Random rng) {
  final keyed = <(double, double, MediaEntry)>[];
  for (final eps in shows.values) {
    final phase = rng.nextDouble();
    for (var i = 0; i < eps.length; i++) {
      keyed.add(((i + phase) / eps.length, rng.nextDouble(), eps[i]));
    }
  }
  keyed.sort((a, b) {
    final byPosition = a.$1.compareTo(b.$1);
    return byPosition != 0 ? byPosition : a.$2.compareTo(b.$2);
  });
  return [for (final k in keyed) k.$3];
}

/// A weighted random order (Efraimidis–Spirakis): each item's key is
/// `u^(1/w)` with `w = 1 / (1 + plays)` and `u` from [rng] in [items]'
/// order, highest key first. Every item is in it once; less played ones
/// tend to come earlier.
List<MediaEntry> _weightedShuffle(List<MediaEntry> items, Random rng) {
  final keyed = [
    for (final e in items) (pow(rng.nextDouble(), 1 + e.playCount).toDouble(), e),
  ]..sort((a, b) => b.$1.compareTo(a.$1));
  return [for (final k in keyed) k.$2];
}

/// Shuffle, then nudge items so the same show (or, for music, artist)
/// rarely airs back-to-back.
List<MediaEntry> _spreadShuffle(List<MediaEntry> items, Random rng) => _spread([...items]..shuffle(rng));

/// Nudges items of [list] (in place) so the same show (or, for music,
/// artist) rarely airs back-to-back.
List<MediaEntry> _spread(List<MediaEntry> list) {
  String groupOf(MediaEntry e) => e.seriesKey ?? (e.isMusic && e.artist != null ? 'artist:${e.artist}' : e.id);
  for (var i = 1; i < list.length; i++) {
    if (groupOf(list[i]) != groupOf(list[i - 1])) continue;
    for (var j = i + 1; j < list.length; j++) {
      if (groupOf(list[j]) != groupOf(list[i - 1])) {
        final t = list[i];
        list[i] = list[j];
        list[j] = t;
        break;
      }
    }
  }
  // Music: an artist left back-to-back at the end moves to the first place
  // earlier on between two other artists.
  for (var i = list.length - 1; i > 0; i--) {
    if (!list[i].isMusic || groupOf(list[i]) != groupOf(list[i - 1])) continue;
    final group = groupOf(list[i]);
    for (var j = 1; j < i - 1; j++) {
      if (groupOf(list[j - 1]) != group && groupOf(list[j]) != group) {
        list.insert(j, list.removeAt(i));
        i++;
        break;
      }
    }
  }
  return list;
}

/// [loop] with [added] worked in from index [start] on, wrapping around: a
/// new item, then a few old ones (three, fewer when there are many new
/// ones), so new items air from [start] and keep turning up rather than
/// waiting for the end of the loop. The result starts at [start]; a loop
/// has no start of its own.
List<String> spliceNew(List<String> loop, List<String> added, int start) {
  if (loop.isEmpty) return [...added];
  final gap = (loop.length ~/ (added.length + 1)).clamp(1, 3);
  final from = start % loop.length;
  final old = [...loop.sublist(from), ...loop.sublist(0, from)];
  final out = <String>[];
  var next = 0;
  for (var i = 0; i < old.length; i++) {
    if (i % gap == 0 && next < added.length) out.add(added[next++]);
    out.add(old[i]);
  }
  return out..addAll(added.skip(next));
}

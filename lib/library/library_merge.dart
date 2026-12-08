import 'library_index.dart';

/// Merges several servers' indexes into one library (multi-server D4).
///
/// [parts] are in Play from order, each already holding global ids. The
/// same title on several servers becomes one entry:
/// - when both copies have provider ids, a shared one decides (and none
///   shared means different titles);
/// - otherwise episodes match on show key, season and episode number,
///   movies on title and year, songs on artist, album and title, music
///   videos on artist and title. A title ending in the movie's year,
///   "Copper Moon (1991)" (Plex without a metadata agent names movies by
///   their file), matches as "Copper Moon", and gives the year when the
///   server gave none. Episodes without
///   numbers and movies without a year never match;
/// - commercials and home videos never merge.
///
/// A merged entry keeps the id it had in [previous] while that copy exists,
/// else the first copy's; the others become its alternates. Its play count
/// is the highest copy's and its added date the earliest. [kept] can stand
/// in for [previous]: the ids of its episodes, movies, songs and music
/// videos ([keptIds]), which is all the merge uses of it.
LibraryIndex mergeLibraries(List<LibraryIndex> parts, {LibraryIndex? previous, Set<String>? kept, DateTime? fetchedAt}) =>
    mergeLibraryParts(parts.length, (i) => parts[i],
        kept: kept ?? (previous == null ? null : keptIds(previous)), fetchedAt: fetchedAt)!;

/// [mergeLibraries] on parts read one at a time (multi-server-memory D2):
/// [load] gives part `i` of [count], in Play from order, or null when there
/// is none. Each part is asked for twice, once for its shows (every part's
/// shows decide which are the same show) and once to merge, and only one is
/// held at a time: of a part, the merge keeps one whole entry per title
/// and the few fields it takes from the other copies. Null when no part
/// loads.
LibraryIndex? mergeLibraryParts(int count, LibraryIndex? Function(int i) load, {Set<String>? kept, DateTime? fetchedAt}) {
  if (count == 1 && kept == null) return load(0);
  // Pass 1: every part's shows, and whether it's the main server's.
  final shows = <({List<SeriesEntry> series, bool main})>[];
  final present = <int>[];
  for (var i = 0; i < count; i++) {
    final part = load(i);
    if (part == null) continue;
    present.add(i);
    shows.add((series: part.series, main: _isMain(part)));
  }
  if (present.isEmpty) return null;
  if (present.length == 1 && kept == null) return load(present.single);
  final keys = _showKeys(shows);

  // Pass 2: each part merged into the groups, then let go.
  final merge = _Merge(kept ?? const {});
  for (final (n, i) in present.indexed) {
    merge.add(_rekeyed(load(i)!, keys[n]));
  }
  return merge.result(fetchedAt ?? DateTime.now());
}

/// The ids [mergeLibraries] keeps from the library before: its episodes',
/// movies', songs' and music videos'.
Set<String> keptIds(LibraryIndex previous) =>
    {for (final e in [...previous.episodes, ...previous.movies, ...previous.songs, ...previous.musicVideos]) e.id};

String _norm(String s) => s.trim().toLowerCase();

final _titleYear = RegExp(r'^(.*\S)\s*\((\d{4})\)$');

/// [m]'s merge key: its title and year. A title ending in its year, "Copper
/// Moon (1991)", counts as "Copper Moon"; with no year given, that one is
/// the year.
String? _movieKey(MediaEntry m) {
  final named = _titleYear.firstMatch(m.title.trim());
  final year = m.year ?? int.tryParse(named?.group(2) ?? '');
  if (year == null) return null;
  final title = named != null && int.parse(named.group(2)!) == year ? named.group(1)! : m.title;
  return '${_norm(title)}|$year';
}

/// The merge so far, as parts are added in Play from order.
class _Merge {
  _Merge(this.kept);

  final Set<String> kept;
  final series = <String, SeriesEntry>{};
  final episodes = _Groups((e) {
    if (e.seriesKey == null || e.season == null || e.episode == null) return null;
    return '${e.seriesKey}|${e.season}|${e.episode}';
  });
  final movies = _Groups(_movieKey);
  final songs = _Groups((s) => s.artist == null ? null : '${_norm(s.artist!)}|${_norm(s.album ?? '')}|${_norm(s.title)}');
  final musicVideos = _Groups((m) => m.artist == null ? null : '${_norm(m.artist!)}|${_norm(m.title)}');
  final commercials = <MediaEntry>[];
  final youtubeVideos = <MediaEntry>[];
  final rootsByPart = <Map<String, List<String>>>[];
  final roots = <String>{};
  final missingRoots = <String>{};

  void add(LibraryIndex part) {
    for (final s in part.series) {
      final existing = series[s.key];
      if (existing == null) {
        series[s.key] = s;
      } else {
        // Artwork from the first copy with a logo.
        final useNew = !existing.hasLogo && s.hasLogo;
        series[s.key] = existing.withId(useNew ? s.id : existing.id,
            hasLogo: existing.hasLogo || s.hasLogo,
            genres: {...existing.genres, ...s.genres}.toList(),
            providerIds: {...existing.providerIds, ...s.providerIds}.toList());
      }
    }
    episodes.addAll(part.episodes, kept);
    movies.addAll(part.movies, kept);
    songs.addAll(part.songs, kept);
    musicVideos.addAll(part.musicVideos, kept);
    commercials.addAll(part.commercials);
    // Each YouTube server's own videos; never merged with another copy.
    youtubeVideos.addAll(part.youtubeVideos);
    rootsByPart.add(part.rootsByItem);
    roots.addAll(part.roots);
    missingRoots.addAll(part.missingRoots);
  }

  LibraryIndex result(DateTime fetchedAt) {
    final mergedEpisodes = episodes.entries();
    final mergedMovies = movies.entries();
    // Roots stay per server; a merged item is under every root any copy is.
    final primaryOf = <String, String>{
      for (final e in [...mergedEpisodes, ...mergedMovies])
        for (final c in e.copies) c.id: e.id,
    };
    final rootsByItem = <String, List<String>>{};
    for (final part in rootsByPart) {
      part.forEach((id, roots) {
        final primary = primaryOf[id] ?? id;
        final list = rootsByItem.putIfAbsent(primary, () => []);
        for (final r in roots) {
          if (!list.contains(r)) list.add(r);
        }
      });
    }
    final withEpisodes = {for (final e in mergedEpisodes) e.seriesKey};
    return LibraryIndex(
      series: [for (final s in series.values) if (withEpisodes.contains(s.key)) s],
      episodes: mergedEpisodes,
      movies: mergedMovies,
      commercials: commercials,
      songs: songs.entries(),
      musicVideos: musicVideos.entries(),
      youtubeVideos: youtubeVideos,
      fetchedAt: fetchedAt,
      rootsByItem: rootsByItem,
      roots: roots,
      missingRoots: missingRoots,
    );
  }
}

/// One kind's titles, grouped as parts are added.
class _Groups {
  _Groups(this.ruleKey);

  final String? Function(MediaEntry) ruleKey;
  final groups = <_Group>[];
  final byProvider = <String, int>{};
  final byRule = <String, int>{};

  void addAll(List<MediaEntry> entries, Set<String> kept) {
    for (final e in entries) {
      // Nobody else has a home video.
      if (e.isHome) {
        groups.add(_Group(e, kept));
        continue;
      }
      int? group;
      for (final p in e.providerIds) {
        group ??= byProvider[p];
      }
      if (group == null) {
        final rule = ruleKey(e);
        final candidate = rule == null ? null : byRule[rule];
        // Both known to providers, under different ids: not the same title.
        if (candidate != null && !groups[candidate].disagrees(e)) group = candidate;
      }
      // One copy per server in a group: a server's own duplicates were
      // already settled by its scan.
      if (group != null && groups[group].hasServerOf(e.id)) group = null;
      if (group == null) {
        group = groups.length;
        groups.add(_Group(e, kept));
        if (ruleKey(e) case final rule?) byRule.putIfAbsent(rule, () => group!);
      } else {
        groups[group].add(e, kept);
      }
      for (final p in e.providerIds) {
        byProvider.putIfAbsent(p, () => group!);
      }
    }
  }

  List<MediaEntry> entries() => [for (final g in groups) g.entry()];
}

/// A title's copies, in Play from order. Only the entries that can become
/// the merged one are kept whole (the first copy, and the first copy the
/// library had before); of every copy, what the merged entry takes.
class _Group {
  _Group(this.first, Set<String> kept) {
    add(first, kept);
  }

  final MediaEntry first;
  MediaEntry? _kept;
  int _keptAt = 0;
  final _copies = <MediaCopy>[];
  final _servers = <String>[];
  final _providers = <List<String>>[];
  int _plays = 0;
  DateTime? _lastPlayed;
  DateTime? _added;
  final _providerIds = <String>{};

  void add(MediaEntry e, Set<String> kept) {
    if (_kept == null && kept.contains(e.id)) {
      _kept = e;
      _keptAt = _copies.length;
    }
    if (_copies.isEmpty || e.playCount > _plays) _plays = e.playCount;
    // The newest of the copies' last-played dates (lineup-rewrite D7).
    if (e.lastPlayed case final l? when _lastPlayed == null || l.isAfter(_lastPlayed!)) _lastPlayed = l;
    _copies.add(e.copy);
    _servers.add(_key(e.id));
    _providers.add(e.providerIds);
    if (e.added case final a? when _added == null || a.isBefore(_added!)) _added = a;
    _providerIds.addAll(e.providerIds);
  }

  bool hasServerOf(String id) => _servers.contains(_key(id));

  /// Every copy that has provider ids shares none with [e]'s.
  bool disagrees(MediaEntry e) {
    if (e.providerIds.isEmpty) return false;
    final mine = e.providerIds.toSet();
    final known = [for (final p in _providers) if (p.isNotEmpty) p];
    return known.isNotEmpty && known.every((p) => !p.any(mine.contains));
  }

  MediaEntry entry() {
    if (_copies.length == 1) return first;
    final primary = _kept ?? first;
    return primary.merged(
      primary: _copies[_keptAt],
      alternates: [for (final (i, c) in _copies.indexed) if (i != _keptAt) c],
      playCount: _plays,
      lastPlayed: _lastPlayed,
      added: _added,
      providerIds: _providerIds.toList(),
    );
  }
}

/// Each part's show keys to the merged library's ([ShowIdentity]), from
/// every part's shows ([parts], in Play from order): a shared provider id
/// decides; otherwise the cleaned names match and a year missing on one
/// server is filled in from another (one server's metadata knows the year,
/// the other's doesn't), so their episodes match. The main server's key
/// wins, else the first part's; shows with two different years stay apart.
List<Map<String, String>> _showKeys(List<({List<SeriesEntry> series, bool main})> parts) {
  String name(SeriesEntry s) => ShowIdentity.of(s.name, year: s.year).key;
  bool yearless(String key) => key.endsWith('|');
  final byName = <String, SeriesEntry>{};
  // The main server's part (ids without a key) first.
  final ranked = [...parts]..sort((a, b) => (a.main ? 0 : 1).compareTo(b.main ? 0 : 1));
  final mainKeys = {for (final s in ranked.first.series) s.key};
  for (final part in ranked) {
    for (final s in part.series) {
      if (s.isHome) continue;
      final known = byName[name(s)];
      if (known == null || yearless(known.key) && !yearless(s.key) && !mainKeys.contains(known.key)) {
        byName[name(s)] = s;
      }
    }
  }
  String byNameRule(SeriesEntry s) {
    if (s.isHome) return s.key;
    final known = byName[name(s)];
    if (known == null || known.key == s.key) return s.key;
    if (ShowIdentity.providersAgree(known.providerIds, s.providerIds) == false) return s.key;
    // Only a missing year is filled in; two different years are two shows.
    return yearless(s.key) || yearless(known.key) ? known.key : s.key;
  }

  // A shared provider id wins over names, the higher-ranked server's key
  // first.
  final byProvider = <String, String>{};
  for (final part in ranked) {
    for (final s in part.series) {
      for (final p in s.providerIds) {
        byProvider.putIfAbsent(p, () => byNameRule(s));
      }
    }
  }
  String canonical(SeriesEntry s) => s.providerIds.map((p) => byProvider[p]).nonNulls.firstOrNull ?? byNameRule(s);

  return [
    for (final part in parts) {for (final s in part.series) s.key: canonical(s)},
  ];
}

/// [part] with its shows under [keys] (each show's key to its new one).
LibraryIndex _rekeyed(LibraryIndex part, Map<String, String> keys) {
  if (keys.entries.every((e) => e.key == e.value)) return part;
  return LibraryIndex(
    series: [for (final s in part.series) s.withKey(keys[s.key]!)],
    episodes: [
      for (final e in part.episodes) e.seriesKey == null ? e : e.withSeriesKey(keys[e.seriesKey!] ?? e.seriesKey!)
    ],
    movies: part.movies,
    commercials: part.commercials,
    songs: part.songs,
    musicVideos: part.musicVideos,
    youtubeVideos: part.youtubeVideos,
    fetchedAt: part.fetchedAt,
    rootsByItem: part.rootsByItem,
    roots: part.roots,
    missingRoots: part.missingRoots,
  );
}

bool _isMain(LibraryIndex part) =>
    [...part.episodes, ...part.movies, ...part.series.map((s) => s.id)].map((e) => e is MediaEntry ? e.id : e as String).any((id) => !id.contains('~'));

String _key(String id) {
  final i = id.indexOf('~');
  return i < 0 ? '' : id.substring(0, i);
}

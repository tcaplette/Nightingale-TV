import 'dart:isolate';
import 'dart:math';

import '../library/library_index.dart';
import 'channel.dart' show stableHash;
import 'channel_generator.dart';
import 'program_block.dart' show Daypart;

/// The sides of a library; each has its own channels and its own mix.
enum LineupSide { shows, movies, videos, songs }

/// One title the allocator places whole (lineup-rewrite D2): a named show
/// (all its episodes), the "Unknown show" episodes, a movie, a song or a
/// music video.
class LineupUnit {
  LineupUnit._(this.id, this.side, this.length, this.genres, this.decade, {this.named = false, this.episodes = 0})
      : key = '${side.index}|$id';

  /// The show's key, or the item's id.
  final String id;
  final LineupSide side;

  /// Unique across sides.
  final String key;

  /// Runtime, in microseconds: a show's episodes added up.
  final int length;
  final Set<String> genres;

  /// A show's main decade ([mainDecade]); an item's by its year.
  final int? decade;

  /// A show with a name (not the "Unknown show" episodes): only those count
  /// toward a show group's 2 shows and get a channel of their own.
  final bool named;
  final int episodes;

  /// The candidates this unit matches, mixes and show channels aside.
  final List<_Candidate> _matches = [];
}

/// A show's main decade (lineup-rewrite D2): the decade most of its
/// episodes aired in, each by its own year or else the show's, the earlier
/// on a tie; null with no year at all.
int? mainDecade(SeriesEntry show, List<MediaEntry> episodes) {
  final count = <int, int>{};
  for (final e in episodes) {
    if (decadeOf(e.year ?? show.year) case final d?) count[d] = (count[d] ?? 0) + 1;
  }
  int? best;
  for (final MapEntry(key: d, value: n) in count.entries) {
    if (best == null || n > count[best]! || (n == count[best]! && d < best)) best = d;
  }
  return best;
}

/// What a generated channel or Evening block holds now: its whole shows
/// and its items (movies, songs, music videos), as its exact source says.
typedef LineupMembers = ({List<String> shows, List<String> items});

/// One generated channel of an allocation, in lineup order.
class AllocatedChannel {
  const AllocatedChannel(this.id, {required this.shows, required this.items, this.evening = const [], required this.hours});

  /// The channel's id, which says its theme (`auto:genre:Comedy`).
  final String id;

  /// Its whole shows (series keys) and its items, sorted.
  final List<String> shows;
  final List<String> items;

  /// The movies placed in its Evening block (show genre channels only);
  /// empty when it gets none.
  final List<String> evening;

  /// The runtime placed on it, in hours.
  final double hours;
}

/// The result of [LineupAllocator.allocate].
class LineupAllocation {
  const LineupAllocation(this.channels, {required this.capacity});

  /// The generated channels in lineup order: show side (All Shows, genres,
  /// decades, decade + genre, show channels), then movies, music videos and
  /// songs.
  final List<AllocatedChannel> channels;

  /// How many generated channels the library could fill with no limit, at
  /// most [LineupAllocator.maxCapacity].
  final int capacity;

  /// Each Evening block's movies, by its channel's id.
  Map<String, List<String>> get evenings => {for (final c in channels) if (c.evening.isNotEmpty) c.id: c.evening};
}

/// Places every title of a library in one home (lineup-rewrite D2): the
/// most specific active channel it fits, the least full on a tie, with
/// every channel holding at least [GeneratorOptions.minChannelHours].
/// Pure and deterministic: the same input always gives the same lineup.
class LineupAllocator {
  LineupAllocator(
    this.library, {
    this.options = const GeneratorOptions(),
    this.limit,
    this.music = true,
    this.current = const {},
    this.frozen = const {},
    this.pinned = const {},
    this.noEvening = const {},
  });

  final LibraryIndex library;
  final GeneratorOptions options;

  /// The Channels setting: null is Automatic, up to [automaticLimit].
  final int? limit;

  /// The Music channels setting: off makes no music channel.
  final bool music;

  /// The current lineup for a refresh (D4), by channel or Evening block id
  /// (`lineup:evening:auto:genre:Comedy`): kept homes stay. Empty for a
  /// fresh lineup. An id with no members still counts as in the lineup.
  final Map<String, LineupMembers> current;

  /// Movies a user-edited Evening block plays (D5): placed nowhere.
  final Set<String> frozen;

  /// Channels in [current] that carry the user's own blocks: they stay
  /// whatever they hold, and keep their titles.
  final Set<String> pinned;

  /// Genre channels whose Evening block can't be made: the user deleted
  /// it, or their own block holds its id or its hours.
  final Set<String> noEvening;

  /// The Channels setting's Automatic.
  static const automaticLimit = 60;

  /// The most channels a library is said to fill.
  static const maxCapacity = 150;

  static const _week = Duration(hours: 168);
  static const _evening = Duration(hours: 42);

  late final int _minimum = Duration(hours: options.minChannelHours).inMicroseconds;
  late final List<LineupUnit> _units = _buildUnits();
  final _candidates = <String, _Candidate>{};
  final _mixes = <LineupSide, _Candidate>{};

  /// The id of [channelId]'s Evening block, as a candidate.
  static String eveningId(String channelId) => ChannelGenerator.daypartId(channelId, Daypart.evening);

  /// Libraries with more titles than this are placed off the main
  /// isolate (D12), so a 1 GB TV's interface doesn't stall; below it,
  /// copying the library to an isolate costs more than placing it.
  static int backgroundTitles = 2000;

  /// Whether [library] is big enough to be placed off the main isolate.
  static bool runsInBackground(LibraryIndex library) =>
      library.episodes.length + library.movies.length + library.songs.length + library.musicVideos.length >
      backgroundTitles;

  /// [allocate], through [Isolate.run] for a library over
  /// [backgroundTitles] (or [background] when given): the same result.
  Future<LineupAllocation> allocateInBackground({bool? background}) async {
    if (!(background ?? runsInBackground(library))) return allocate();
    return Isolate.run(allocate, debugName: 'lineup');
  }

  LineupAllocation allocate() {
    _buildCandidates();
    final fresh = _converge(const {}, const {}, null);
    var capacity = fresh.count;
    final _Result result;
    final cap = min(limit ?? automaticLimit, maxCapacity);
    if (current.isEmpty && fresh.count <= cap) {
      result = fresh;
    } else {
      final homes = <String, String>{};
      for (final MapEntry(key: id, value: m) in current.entries) {
        final side = _sideOf(id);
        if (side == null) continue;
        for (final k in m.shows) {
          homes['${LineupSide.shows.index}|$k'] = id;
        }
        for (final i in m.items) {
          homes['${side.index}|$i'] = id;
        }
      }
      result = _converge(homes, current.keys.toSet(), cap);
      capacity = max(capacity, result.count);
    }
    return LineupAllocation(_ordered(result), capacity: min(capacity, maxCapacity));
  }

  /// The side a channel or Evening id holds titles of.
  LineupSide? _sideOf(String id) {
    if (id.startsWith('lineup:evening:') || id.startsWith('auto:movies')) return LineupSide.movies;
    if (id.startsWith('auto:music-videos')) return LineupSide.videos;
    if (id.startsWith('auto:radio')) return LineupSide.songs;
    if (id.startsWith('auto:')) return LineupSide.shows;
    return null;
  }

  List<LineupUnit> _buildUnits() {
    LineupUnit item(MediaEntry m, LineupSide side, Set<String> genres) =>
        LineupUnit._(m.id, side, m.runtime.inMicroseconds, genres, decadeOf(m.year));
    final units = <LineupUnit>[
      for (final s in library.series)
        if (library.episodesBySeries[s.key] case final eps? when eps.isNotEmpty)
          LineupUnit._(s.key, LineupSide.shows, eps.fold(0, (n, e) => n + e.runtime.inMicroseconds),
              titleGenres(s.genres), mainDecade(s, eps),
              named: !s.isUnknown, episodes: eps.length),
      for (final m in library.movies)
        if (!frozen.contains(m.id)) item(m, LineupSide.movies, titleGenres(m.genres)),
      if (music) ...[
        for (final m in library.musicVideos) item(m, LineupSide.videos, {...m.genres.map(normalizeMusicGenre)}),
        for (final m in library.songs) item(m, LineupSide.songs, {...m.genres.map(normalizeMusicGenre)}),
      ],
    ];
    // Largest first, then by key (D2 step 3).
    units.sort((a, b) {
      final byLength = b.length.compareTo(a.length);
      return byLength != 0 ? byLength : a.key.compareTo(b.key);
    });
    return units;
  }

  void _buildCandidates() {
    _Candidate add(String id, LineupSide side, int specificity, {String? genre, int? decade, String? parent}) =>
        _candidates.putIfAbsent(
            id, () => _Candidate(id, side, specificity, genre: genre, decade: decade, parent: parent, airtime: parent == null ? _week : _evening));
    _mixes[LineupSide.shows] = add('auto:all-shows', LineupSide.shows, 1)..mix = true;
    _mixes[LineupSide.movies] = add('auto:movies', LineupSide.movies, 1)..mix = true;
    _mixes[LineupSide.videos] = add('auto:music-videos', LineupSide.videos, 1)..mix = true;
    _mixes[LineupSide.songs] = add('auto:radio', LineupSide.songs, 1)..mix = true;
    final showGenres = <String>{};
    for (final u in _units.where((u) => u.side == LineupSide.shows)) {
      final d = u.decade;
      for (final g in u.genres) {
        u._matches.add(add('auto:genre:$g', u.side, 2, genre: g));
        showGenres.add(g);
        if (d != null) u._matches.add(add('auto:decade:$d:$g', u.side, 3, genre: g, decade: d));
      }
      if (d != null) u._matches.add(add('auto:decade:$d', u.side, 2, decade: d));
      final qualifies = u.named && u.episodes >= options.minEpisodesForShowChannel && u.length >= _minimum;
      if (qualifies || pinned.contains('auto:show:${u.id}')) {
        add('auto:show:${u.id}', u.side, 0)
          ..marathon = u
          ..qualifies = qualifies;
      }
    }
    for (final u in _units.where((u) => u.side != LineupSide.shows)) {
      final d = u.decade;
      final prefix = switch (u.side) {
        LineupSide.movies => 'auto:movies:',
        LineupSide.videos => 'auto:music-videos:',
        _ => 'auto:radio:',
      };
      final movie = u.side == LineupSide.movies;
      for (final g in u.genres) {
        u._matches.add(add(movie ? '$prefix$g' : '${prefix}genre:$g', u.side, 2, genre: g));
        if (movie && d != null) u._matches.add(add('${prefix}decade:$d:$g', u.side, 3, genre: g, decade: d));
        if (movie && showGenres.contains(g) && !noEvening.contains('auto:genre:$g')) {
          u._matches.add(add(eveningId('auto:genre:$g'), u.side, 2, genre: g, parent: 'auto:genre:$g'));
        }
      }
      if (d != null) u._matches.add(add('${prefix}decade:$d', u.side, 2, decade: d));
    }
    for (final c in _candidates.values) {
      if (c.parent != null) c.parentCandidate = _candidates[c.parent];
    }
  }

  /// Runs passes until one changes nothing, so the lineup it gives is one
  /// a refresh with no changes keeps as it is (D4).
  _Result _converge(Map<String, String> homes, Set<String> inLineup, int? cap) {
    var result = _pass(homes, inLineup, cap);
    for (var i = 0; i < 6; i++) {
      final next = _pass(result.homes, result.ids, cap);
      if (_same(next.homes, result.homes)) return next;
      result = next;
    }
    return result;
  }

  static bool _same(Map<String, String> a, Map<String, String> b) {
    if (a.length != b.length) return false;
    for (final MapEntry(:key, :value) in a.entries) {
      if (b[key] != value) return false;
    }
    return true;
  }

  /// One run of D2's steps, keeping [homes] where D4 says to.
  _Result _pass(Map<String, String> homes, Set<String> inLineup, int? cap) {
    for (final c in _candidates.values) {
      c.reset();
    }
    final homeOf = <LineupUnit, _Candidate>{};

    void put(LineupUnit u, _Candidate c) {
      homeOf[u] = c;
      c.units.add(u);
      c.placed += u.length;
      if (u.named) c.shows++;
    }

    void take(LineupUnit u) {
      final c = homeOf.remove(u);
      if (c == null) return;
      c.units.remove(u);
      c.placed -= u.length;
      if (u.named) c.shows--;
    }

    _Candidate? best(LineupUnit u) {
      _Candidate? best;
      var bestHash = 0;
      for (final c in u._matches) {
        if (!c.live) continue;
        if (best == null) {
          best = c;
          bestHash = -1;
          continue;
        }
        if (c.specificity != best.specificity) {
          if (c.specificity > best.specificity) (best, bestHash) = (c, -1);
          continue;
        }
        final fill = c.fill, bestFill = best.fill;
        if (fill != bestFill) {
          if (fill < bestFill) (best, bestHash) = (c, -1);
          continue;
        }
        if (bestHash == -1) bestHash = stableHash('${u.id}|${best.id}');
        final hash = stableHash('${u.id}|${c.id}');
        if (hash < bestHash || (hash == bestHash && c.id.compareTo(best.id) < 0)) (best, bestHash) = (c, hash);
      }
      return best;
    }

    void place(LineupUnit u) => put(u, best(u) ?? _mixes[u.side]!);

    void kill(_Candidate c) {
      c.dead = true;
      final moving = [...c.units];
      for (final u in moving) {
        take(u);
      }
      // A show genre channel's Evening block goes with it.
      for (final e in _candidates.values) {
        if (e.parentCandidate == c && e.active && !e.dead) kill(e);
      }
      moving.sort(_byLengthThenKey);
      for (final u in moving) {
        place(u);
      }
    }

    // 1. Show channels: the ones in the lineup whose show still holds one,
    // then the biggest shows, up to the room for them.
    final marathons = [for (final c in _candidates.values) if (c.marathon != null) c];
    final kept = [for (final c in marathons) if (inLineup.contains(c.id)) c];
    final room = min(options.maxShowChannels, _units.where((u) => u.named).length ~/ options.showsPerShowChannel) - kept.length;
    final biggest = [for (final c in marathons) if (!inLineup.contains(c.id) && c.qualifies) c]
      ..sort((a, b) {
        final bySize = b.marathon!.episodes.compareTo(a.marathon!.episodes);
        return bySize != 0 ? bySize : a.marathon!.id.compareTo(b.marathon!.id);
      });
    for (final c in [...kept, ...biggest.take(max(0, room))]) {
      c
        ..active = true
        ..existing = inLineup.contains(c.id);
      put(c.marathon!, c);
    }

    // A side under a day in all gets only its mix.
    final sideLength = <LineupSide, int>{};
    for (final u in _units) {
      sideLength[u.side] = (sideLength[u.side] ?? 0) + u.length;
    }
    bool tiny(LineupSide side) => (sideLength[side] ?? 0) < _minimum;

    // 2. Activate: channels in the lineup stay; a new one needs its
    // minimums from the units that may move to it.
    for (final c in _candidates.values) {
      if (c.mix || c.marathon != null || tiny(c.side)) continue;
      if (inLineup.contains(c.id)) c.active = c.existing = true;
    }
    for (final e in _candidates.values) {
      if (e.parent != null && e.active && !(e.parentCandidate?.active ?? false)) e.active = e.existing = false;
    }
    _Candidate? keptHome(LineupUnit u) {
      final home = _candidates[homes[u.key]];
      if (home == null || homeOf.containsKey(u)) return null;
      if (home.mix) return home.side == u.side ? home : null;
      return home.active && home.existing && home.marathon == null && u._matches.contains(home) ? home : null;
    }

    final stay = <LineupUnit, _Candidate>{};
    for (final u in _units) {
      if (keptHome(u) case final home?) stay[u] = home;
    }
    for (final evenings in [false, true]) {
      final potential = <_Candidate, (int, int)>{};
      for (final u in _units) {
        if (homeOf.containsKey(u) || tiny(u.side)) continue;
        final home = stay[u];
        for (final c in u._matches) {
          if (c.active || (c.parent != null) != evenings) continue;
          if (evenings && !(c.parentCandidate?.active ?? false)) continue;
          if (home != null && home.specificity >= c.specificity) continue;
          final (length, shows) = potential[c] ?? (0, 0);
          potential[c] = (length + u.length, shows + (u.named ? 1 : 0));
        }
      }
      for (final MapEntry(key: c, value: (length, shows)) in potential.entries) {
        if (length >= _minimum && (!c.groupOfShows || shows >= options.minShowsPerGroup)) c.active = true;
      }
    }

    // 3. Place: kept homes first, unless a new, more specific channel takes
    // the unit; then the rest, largest first.
    final rest = <LineupUnit>[];
    for (final u in _units) {
      if (homeOf.containsKey(u)) continue;
      if (tiny(u.side)) {
        put(u, _mixes[u.side]!);
        continue;
      }
      final home = stay[u];
      if (home != null && !u._matches.any((c) => c.live && !c.existing && c.specificity > home.specificity)) {
        put(u, home);
      } else {
        rest.add(u);
      }
    }
    for (final u in rest) {
      place(u);
    }

    // 4. Prune and 5. mix, until both hold.
    void settle() {
      for (;;) {
        _Candidate? thin;
        for (final c in _candidates.values) {
          if (!c.live || c.mix || c.marathon != null || pinned.contains(c.id)) continue;
          if (c.placed >= _minimum && (!c.groupOfShows || c.shows >= options.minShowsPerGroup)) continue;
          if (thin == null || c.placed < thin.placed || (c.placed == thin.placed && c.id.compareTo(thin.id) < 0)) thin = c;
        }
        if (thin != null) {
          kill(thin);
          continue;
        }
        _Candidate? folded;
        for (final side in LineupSide.values) {
          final mix = _mixes[side]!;
          if (mix.units.isEmpty || mix.placed >= _minimum) continue;
          _Candidate? smallest;
          for (final c in _candidates.values) {
            if (c.side != side || !c.live || c.mix || c.units.isEmpty || pinned.contains(c.id)) continue;
            if (smallest == null || _smaller(c, smallest)) smallest = c;
          }
          if (smallest == null) continue;
          folded = smallest;
          break;
        }
        if (folded == null) return;
        // Its units go to the mix; its Evening block's go to their next home.
        final mix = _mixes[folded.side]!;
        final moving = [...folded.units];
        for (final u in moving) {
          take(u);
        }
        kill(folded);
        for (final u in moving) {
          put(u, mix);
        }
      }
    }

    settle();
    final count = _count();

    // 6. The Channels limit: the smallest channel goes, new ones first, then
    // show channels when only they and the mixes are left.
    if (cap != null) {
      while (_count() > cap) {
        _Candidate? victim;
        for (final c in _candidates.values) {
          if (!c.live || c.mix || c.parent != null || c.units.isEmpty || c.marathon != null || pinned.contains(c.id)) continue;
          if (victim == null || _retiresBefore(c, victim)) victim = c;
        }
        if (victim == null) {
          for (final c in _candidates.values) {
            if (!c.live || c.marathon == null || pinned.contains(c.id)) continue;
            if (victim == null || _retiresBefore(c, victim)) victim = c;
          }
        }
        if (victim == null) break;
        kill(victim);
        settle();
      }
    }

    return _Result({for (final MapEntry(key: u, value: c) in homeOf.entries) u.key: c.id}, count,
        {for (final c in _candidates.values) if (c.live && c.units.isNotEmpty) c.id}, {
      for (final c in _candidates.values)
        if (c.live && c.units.isNotEmpty) c.id: [...c.units],
    });
  }

  static int _byLengthThenKey(LineupUnit a, LineupUnit b) {
    final byLength = b.length.compareTo(a.length);
    return byLength != 0 ? byLength : a.key.compareTo(b.key);
  }

  /// Which of two channels folds into the mix first: one that isn't a show
  /// channel, then the fewest hours, then by id.
  static bool _smaller(_Candidate a, _Candidate b) {
    if ((a.marathon == null) != (b.marathon == null)) return a.marathon == null;
    return a.placed < b.placed || (a.placed == b.placed && a.id.compareTo(b.id) < 0);
  }

  /// Which of two channels the limit retires first: one new to the lineup,
  /// then the fewest hours, then by id.
  static bool _retiresBefore(_Candidate a, _Candidate b) {
    if (a.existing != b.existing) return !a.existing;
    return a.placed < b.placed || (a.placed == b.placed && a.id.compareTo(b.id) < 0);
  }

  /// Generated channels holding titles: Evening blocks aren't channels.
  int _count() => _candidates.values.where((c) => c.live && c.parent == null && c.units.isNotEmpty).length;

  List<AllocatedChannel> _ordered(_Result result) {
    final members = result.members;
    double hours(String id) => members[id]!.fold(0, (n, u) => n + u.length) / Duration.microsecondsPerHour;
    List<String> sorted(Iterable<String> ids) => [...ids]..sort();
    int byHours(String a, String b) {
      final by = hours(b).compareTo(hours(a));
      return by != 0 ? by : a.compareTo(b);
    }

    int byDecade(String a, String b) => _candidates[a]!.decade!.compareTo(_candidates[b]!.decade!);
    final out = <AllocatedChannel>[];
    void add(String id) {
      final units = members[id]!;
      final evening = members[eveningId(id)];
      out.add(AllocatedChannel(
        id,
        shows: sorted([for (final u in units) if (u.side == LineupSide.shows) u.id]),
        items: sorted([for (final u in units) if (u.side != LineupSide.shows) u.id]),
        evening: evening == null || !id.startsWith('auto:genre:') ? const [] : sorted([for (final u in evening) u.id]),
        hours: hours(id),
      ));
    }

    List<String> of(LineupSide side, bool Function(_Candidate c) test) => [
          for (final id in members.keys)
            if (_candidates[id]! case final c when c.side == side && c.parent == null && test(c)) id,
        ];
    bool genre(_Candidate c) => !c.mix && c.marathon == null && c.genre != null && c.decade == null;
    bool decade(_Candidate c) => !c.mix && c.genre == null && c.decade != null;
    bool pair(_Candidate c) => c.genre != null && c.decade != null;
    for (final side in LineupSide.values) {
      if (members.containsKey(_mixes[side]!.id)) add(_mixes[side]!.id);
      (of(side, genre)..sort(byHours)).forEach(add);
      (of(side, decade)..sort(byDecade)).forEach(add);
      (of(side, pair)..sort(byHours)).forEach(add);
      final shows = of(side, (c) => c.marathon != null)
        ..sort((a, b) {
          final by = _candidates[b]!.marathon!.episodes.compareTo(_candidates[a]!.marathon!.episodes);
          return by != 0 ? by : a.compareTo(b);
        });
      shows.forEach(add);
    }
    return out;
  }
}

class _Result {
  _Result(this.homes, this.count, this.ids, this.members);

  /// Unit key → its channel or Evening block's id.
  final Map<String, String> homes;

  /// Generated channels before the limit.
  final int count;
  final Set<String> ids;
  final Map<String, List<LineupUnit>> members;
}

class _Candidate {
  _Candidate(this.id, this.side, this.specificity, {this.genre, this.decade, this.parent, required Duration airtime})
      : airtime = airtime.inMicroseconds;

  final String id;
  final LineupSide side;

  /// 3 for decade + genre, 2 for genre, decade and Evening, 1 for a mix.
  final int specificity;
  final String? genre;
  final int? decade;

  /// An Evening block's channel id.
  final String? parent;
  _Candidate? parentCandidate;
  final int airtime;
  bool mix = false;

  /// A show channel's show, and whether it holds a channel of its own (a
  /// pinned one may not).
  LineupUnit? marathon;
  bool qualifies = false;

  bool active = false, dead = false, existing = false;
  final units = <LineupUnit>{};
  int placed = 0;
  int shows = 0;

  /// Show genre, decade and decade + genre channels need 2 shows too.
  bool get groupOfShows => side == LineupSide.shows && !mix && marathon == null;

  bool get live => (active || mix) && !dead;
  double get fill => placed / airtime;

  void reset() {
    active = dead = existing = false;
    units.clear();
    placed = shows = 0;
  }
}

import '../library/library_index.dart';
import 'on_demand_schedule.dart';

/// What the On Demand filter bar picks (on-demand D4).
enum OnDemandKind { all, shows, movies }

/// One title on the On Demand screen: a show (with its episodes in order) or
/// a movie.
class OnDemandTitle {
  OnDemandTitle.show(this.series, this.episodes)
      : movie = null,
        id = series!.key;
  OnDemandTitle.movie(MediaEntry this.movie)
      : series = null,
        episodes = const [],
        id = movie.id;

  /// The show's key, or the movie's id.
  final String id;
  final SeriesEntry? series;
  final MediaEntry? movie;
  final List<MediaEntry> episodes;

  bool get isShow => series != null;
  String get name => series?.name ?? movie!.title;
  int? get year => series?.year ?? movie?.year ?? episodes.map((e) => e.year).nonNulls.firstOrNull;
  List<String> get genres => series?.genres ?? movie!.genres;
  String? get overview => movie?.overview ?? episodes.map((e) => e.overview).nonNulls.firstOrNull;

  /// The item whose artwork shows it: the show (its id) or the movie.
  String get artworkId => series?.id ?? movie!.id;

  /// The decade it's from (1990 for 1994), if its year is known.
  int? get decade => switch (year) { final y? => y - y % 10, null => null };
}

/// The profile's on-demand catalog (on-demand D4): its shows and movies
/// from the library index only, A to Z. A kid profile's index holds only
/// what its rating limit allows, so nothing above it is ever listed.
class OnDemandCatalog {
  OnDemandCatalog(LibraryIndex library) {
    final byShow = <String, List<MediaEntry>>{};
    for (final e in library.episodes) {
      if (e.seriesKey case final key?) byShow.putIfAbsent(key, () => []).add(e);
    }
    shows = [
      // Not the episodes with no show name (often a commercials folder):
      // they're no show to browse, as they get no show channel.
      for (final s in library.series)
        if (!s.isUnknown)
          if (byShow[s.key] case final eps? when eps.isNotEmpty) OnDemandTitle.show(s, eps..sort(OnDemandSchedule.compareEpisodes)),
    ]..sort(_byName);
    movies = [for (final m in library.movies) OnDemandTitle.movie(m)]..sort(_byName);
  }

  late final List<OnDemandTitle> shows;
  late final List<OnDemandTitle> movies;

  static int _byName(OnDemandTitle a, OnDemandTitle b) => _sortName(a.name).compareTo(_sortName(b.name));

  /// Sorted without a leading article, ignoring case.
  static String _sortName(String name) => name.toLowerCase().replaceFirst(RegExp(r'^(the|a|an)\s+'), '');

  bool get isEmpty => shows.isEmpty && movies.isEmpty;

  /// The show with [seriesKey], or the movie with [id].
  OnDemandTitle? byId(String id) =>
      shows.where((s) => s.id == id).firstOrNull ?? movies.where((m) => m.id == id).firstOrNull;

  /// Every genre, A to Z.
  List<String> get genres => {for (final t in [...shows, ...movies]) ...t.genres}.toList()..sort();

  /// Every decade, oldest first.
  List<int> get decades => {for (final t in [...shows, ...movies]) ?t.decade}.toList()..sort();

  /// What the filter bar leaves: [kind], [genre], [decade] and [search] (a
  /// title match, ignoring case and accents' absence).
  ({List<OnDemandTitle> shows, List<OnDemandTitle> movies}) filtered(
      {OnDemandKind kind = OnDemandKind.all, String? genre, int? decade, String search = ''}) {
    final words = _fold(search).split(' ').where((w) => w.isNotEmpty).toList();
    bool keep(OnDemandTitle t) {
      if (genre != null && !t.genres.contains(genre)) return false;
      if (decade != null && t.decade != decade) return false;
      if (words.isEmpty) return true;
      final name = _fold(t.name);
      return words.every(name.contains);
    }

    return (
      shows: kind == OnDemandKind.movies ? const [] : shows.where(keep).toList(),
      movies: kind == OnDemandKind.shows ? const [] : movies.where(keep).toList(),
    );
  }

  static String _fold(String s) => s.toLowerCase().replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ').trim();
}

import '../library/library_index.dart';
import '../playback/report_plan.dart' show watchedShare;
import 'on_demand_schedule.dart';

/// One item started on demand and how far it got.
class OnDemandMark {
  const OnDemandMark({required this.itemId, required this.position, required this.runtime, required this.at, this.seriesKey});

  final String itemId;

  /// The show's key, for episodes.
  final String? seriesKey;
  final Duration position;
  final Duration runtime;

  /// When it was last watched.
  final DateTime at;

  /// Watched to (nearly) the end.
  bool get watched => runtime > Duration.zero && position.inMilliseconds >= runtime.inMilliseconds * watchedShare;

  Map<String, Object?> toJson() => {
        'id': itemId,
        if (seriesKey != null) 'show': seriesKey,
        'pos': position.inMilliseconds,
        'len': runtime.inMilliseconds,
        'at': at.toUtc().toIso8601String(),
      };

  static OnDemandMark? fromJson(Object? j) {
    if (j is! Map) return null;
    final id = j['id'], pos = j['pos'], len = j['len'], at = DateTime.tryParse('${j['at']}');
    if (id is! String || pos is! int || len is! int || at == null) return null;
    return OnDemandMark(
        itemId: id,
        seriesKey: j['show'] as String?,
        position: Duration(milliseconds: pos),
        runtime: Duration(milliseconds: len),
        at: at.toLocal());
  }
}

/// What Continue watching offers: [item] from [position].
typedef ContinueItem = ({MediaEntry item, Duration position});

/// This profile's on-demand history on this device (on-demand D5): the last
/// [limit] items started on demand, newest first, with their positions.
/// Kept whatever the watch status setting, saved with the profile's
/// settings, so it's in backups.
class OnDemandHistory {
  OnDemandHistory([List<OnDemandMark>? marks]) : _marks = marks ?? [];

  static const limit = 20;

  final List<OnDemandMark> _marks;

  List<OnDemandMark> get marks => List.unmodifiable(_marks);

  bool get isEmpty => _marks.isEmpty;

  /// [item] got to [position] at [at]: it moves to the front.
  void record(MediaEntry item, Duration position, DateTime at) {
    _marks.removeWhere((m) => m.itemId == item.id);
    _marks.insert(
        0, OnDemandMark(itemId: item.id, seriesKey: item.seriesKey, position: position, runtime: item.runtime, at: at));
    if (_marks.length > limit) _marks.removeRange(limit, _marks.length);
  }

  /// [itemId]'s mark, if it's in the history.
  OnDemandMark? markOf(String itemId) => _marks.where((m) => m.itemId == itemId).firstOrNull;

  /// Continue watching, newest first: a movie or episode until it's 90%
  /// watched; a show (once per show) at its next episode after one watched,
  /// until its last episode is. What [library] doesn't have is left out.
  List<ContinueItem> continueWatching(LibraryIndex library) {
    final out = <ContinueItem>[];
    final shows = <String>{};
    for (final m in _marks) {
      final item = library[m.itemId];
      if (item == null) continue;
      final show = item.kind == MediaKind.episode ? item.seriesKey : null;
      if (show != null) {
        if (!shows.add(show)) continue;
        if (!m.watched) {
          out.add((item: item, position: m.position));
          continue;
        }
        final next = nextEpisode(library, item);
        if (next != null) out.add((item: next, position: _resumeOf(next)));
        continue;
      }
      if (!m.watched) out.add((item: item, position: m.position));
    }
    return out;
  }

  Duration _resumeOf(MediaEntry e) {
    final m = markOf(e.id);
    return m == null || m.watched ? Duration.zero : m.position;
  }

  /// The episode after [episode] in its show's order (specials only after a
  /// special), if any.
  static MediaEntry? nextEpisode(LibraryIndex library, MediaEntry episode) {
    final after = OnDemandSchedule.itemsFrom(library, episode);
    return after.length > 1 ? after[1] : null;
  }

  List<Object?> toJson() => [for (final m in _marks) m.toJson()];

  static OnDemandHistory fromJson(Object? j) =>
      OnDemandHistory([for (final m in (j is List ? j : const [])) ?OnDemandMark.fromJson(m)]);
}

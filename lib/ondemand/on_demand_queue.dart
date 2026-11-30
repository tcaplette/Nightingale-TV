import '../channels/channel.dart';
import '../library/library_index.dart';
import 'on_demand_schedule.dart';

/// A profile's On Demand export channel queue (lineup-export, on-demand
/// D9): what Play on Live TV queued, and the position reached in its first
/// item. The channel plays it from there when tuned; when its stream stops,
/// the position is kept.
class OnDemandQueue {
  const OnDemandQueue({required this.itemIds, this.position = Duration.zero});

  /// [start] and what follows it (a show from an episode, or a movie).
  factory OnDemandQueue.from(LibraryIndex library, MediaEntry start) =>
      OnDemandQueue(itemIds: [for (final e in OnDemandSchedule.itemsFrom(library, start)) e.id]);

  final List<String> itemIds;
  final Duration position;

  /// The export channel's id: never in the profile's own lineup or guide.
  static const channelId = 'on-demand-export';

  /// The number it takes: 999, or the first free one above.
  static const preferredNumber = 999;

  static int numberFor(Iterable<Channel> lineup) {
    final taken = {for (final c in lineup) c.number};
    var n = preferredNumber;
    while (taken.contains(n)) {
      n++;
    }
    return n;
  }

  /// The export channel, numbered among [lineup].
  static Channel channelFor(Iterable<Channel> lineup, {required String name}) => Channel(
        id: channelId,
        number: numberFor(lineup),
        name: name,
        icon: const ChannelIcon.builtin('movie'),
        source: const ChannelSource(includeEpisodes: false),
        order: PlaybackOrder.cyclic,
        playlist: const [],
        anchor: DateTime.fromMillisecondsSinceEpoch(0),
        auto: false,
        logoMode: LogoMode.off,
        premieres: false,
      );

  /// What it plays from [at], with what [library] still holds (and, for a
  /// kid profile, allows); null when that's nothing.
  OnDemandSchedule? scheduleAt(LibraryIndex library, DateTime at) {
    final items = [for (final id in itemIds) ?library[id]];
    if (items.isEmpty) return null;
    // The saved position belongs to the first item; it may have gone.
    final first = items.first.id == itemIds.first ? position : Duration.zero;
    return OnDemandSchedule(items: items, anchor: at.subtract(first));
  }

  /// The queue as [schedule] left it at [t]: from the item on then, at its
  /// place; null when it played to its end.
  static OnDemandQueue? reached(OnDemandSchedule schedule, DateTime t) {
    final at = schedule.positionAt(t);
    if (at == null) return null;
    return OnDemandQueue(itemIds: [for (final e in schedule.items.skip(at.index)) e.id], position: at.position);
  }

  Map<String, Object?> toJson() => {'items': itemIds, 'positionMs': position.inMilliseconds};

  static OnDemandQueue? fromJson(Object? j) {
    if (j is! Map) return null;
    final items = [for (final id in (j['items'] as List? ?? const [])) if (id is String) id];
    if (items.isEmpty) return null;
    return OnDemandQueue(itemIds: items, position: Duration(milliseconds: (j['positionMs'] as num?)?.toInt() ?? 0));
  }
}

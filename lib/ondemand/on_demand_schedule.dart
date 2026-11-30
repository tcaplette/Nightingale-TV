import '../channels/schedule.dart';
import '../library/library_index.dart';

/// What plays on demand (on-demand D1): one movie, or a show's episodes from
/// the chosen one on, one after another with no breaks, from [anchor]: the
/// time position 0 of the first item plays. The tuner plays it like any
/// schedule; seeking and resuming after a pause move the anchor
/// ([withAnchor]).
class OnDemandSchedule implements ProgramSchedule {
  OnDemandSchedule({required List<MediaEntry> items, required this.anchor, DateTime? origin})
      : items = [for (final e in items) if (e.runtime > Duration.zero) e],
        origin = origin ?? anchor {
    var total = Duration.zero;
    for (final e in this.items) {
      _offsets.add(total);
      total += e.runtime;
    }
    length = total;
  }

  /// [start] and what follows it, from [position] in [start], at [now].
  factory OnDemandSchedule.from(LibraryIndex library, MediaEntry start,
          {Duration position = Duration.zero, required DateTime now}) =>
      OnDemandSchedule(items: itemsFrom(library, start), anchor: now.subtract(position));

  /// What plays from [start] on: a movie alone; an episode and the show's
  /// later episodes by season, then episode. Specials (season 0) only
  /// follow a special it started from, and then season 1 comes next.
  static List<MediaEntry> itemsFrom(LibraryIndex library, MediaEntry start) {
    if (start.kind != MediaKind.episode || start.seriesKey == null) return [start];
    final show = showEpisodes(library, start.seriesKey!);
    final i = show.indexWhere((e) => e.id == start.id);
    if (i < 0) return [start];
    if (_isSpecial(start)) {
      return [...show.skip(i).where(_isSpecial), ...show.where((e) => !_isSpecial(e))];
    }
    return [...show.skip(i).where((e) => !_isSpecial(e))];
  }

  /// A show's episodes in order: season, then episode (specials first).
  static List<MediaEntry> showEpisodes(LibraryIndex library, String seriesKey) =>
      [for (final e in library.episodes) if (e.seriesKey == seriesKey) e]..sort(compareEpisodes);

  static bool _isSpecial(MediaEntry e) => e.season == 0;

  /// Season, then episode; unnumbered ones last, by title.
  static int compareEpisodes(MediaEntry a, MediaEntry b) {
    int nums(int? x, int? y) => x == null ? (y == null ? 0 : 1) : (y == null ? -1 : x.compareTo(y));
    final s = nums(a.season, b.season);
    if (s != 0) return s;
    final e = nums(a.episode, b.episode);
    return e != 0 ? e : a.title.compareTo(b.title);
  }

  /// In order; none of them empty.
  final List<MediaEntry> items;

  /// When position 0 of the first item plays.
  final DateTime anchor;

  /// The first anchor: each item's [ScheduledProgram.layoutStart] counts from
  /// it, so a viewing stays the same viewing across seeks (play-reporting).
  final DateTime origin;

  final _offsets = <Duration>[];

  /// All items, end to end.
  late final Duration length;

  bool get isEmpty => items.isEmpty;

  /// When the last item ends.
  DateTime get endsAt => anchor.add(length);

  /// The same items, moved so position 0 of the first plays at [to].
  OnDemandSchedule withAnchor(DateTime to) => OnDemandSchedule(items: items, anchor: to, origin: origin);

  /// The same items, moved so [index]'s [position] plays at [at].
  OnDemandSchedule movedTo(int index, Duration position, DateTime at) =>
      withAnchor(at.subtract(_offsets[index] + position));

  /// Where in which item [t] is: the first item's start before it, null
  /// after the last ends.
  ({int index, Duration position})? positionAt(DateTime t) {
    final d = t.difference(anchor);
    if (d.isNegative) return items.isEmpty ? null : (index: 0, position: Duration.zero);
    for (var i = items.length - 1; i >= 0; i--) {
      if (d >= _offsets[i]) return d < _offsets[i] + items[i].runtime ? (index: i, position: d - _offsets[i]) : null;
    }
    return null;
  }

  /// The [index]th item's whole slot.
  ScheduledProgram slotOf(int index) {
    final start = anchor.add(_offsets[index]);
    return ScheduledProgram(
      item: items[index],
      start: start,
      end: start.add(items[index].runtime),
      layoutStart: origin.add(_offsets[index]),
      itemFrom: Duration.zero,
    );
  }

  /// The item after [item], if any.
  MediaEntry? after(MediaEntry item) {
    final i = items.indexWhere((e) => e.id == item.id);
    return i < 0 || i + 1 >= items.length ? null : items[i + 1];
  }

  /// After the last item: nothing more to play.
  ScheduledProgram _ended(DateTime t) {
    final end = endsAt;
    final from = t.isBefore(end) ? t : end;
    return ScheduledProgram(item: null, start: from, end: t.add(const Duration(hours: 1)), offline: true);
  }

  @override
  bool get hasBreaks => false;

  @override
  ScheduledProgram playbackAt(DateTime t) => programAt(t);

  @override
  ScheduledProgram programAt(DateTime t) {
    final at = positionAt(t);
    return at == null ? _ended(t) : slotOf(at.index);
  }

  @override
  ScheduledProgram next(ScheduledProgram p) => programAt(p.end);

  @override
  List<ScheduledProgram> programsBetween(DateTime from, DateTime to) {
    final out = <ScheduledProgram>[];
    var p = programAt(from);
    while (p.start.isBefore(to) && p.item != null) {
      out.add(p);
      p = programAt(p.end);
    }
    return out;
  }

  @override
  ScheduledProgram guideProgramAt(DateTime t) => programAt(t);

  @override
  List<ScheduledProgram> guideProgramsBetween(DateTime from, DateTime to) => programsBetween(from, to);

  @override
  ({String title, DateTime start})? nextBlockAiring(DateTime t) => null;

  @override
  bool isLastPart(ScheduledProgram slot, ScheduledProgram segment) => true;

  @override
  DateTime? programEndAt(DateTime t) {
    final at = positionAt(t);
    return at == null ? null : slotOf(at.index).end;
  }
}

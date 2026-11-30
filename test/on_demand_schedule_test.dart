import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/library/library_index.dart';
import 'package:nightingale_tv/ondemand/on_demand_catalog.dart';
import 'package:nightingale_tv/ondemand/on_demand_offer.dart';
import 'package:nightingale_tv/ondemand/on_demand_schedule.dart';

MediaEntry ep(String id, int? season, int? episode, {Duration runtime = const Duration(minutes: 22), String show = 'cheers'}) =>
    MediaEntry(
        id: id,
        kind: MediaKind.episode,
        title: id,
        runtime: runtime,
        seriesKey: show,
        seriesName: show,
        season: season,
        episode: episode);

void main() {
  final now = DateTime(2026, 11, 27, 20);
  final library = LibraryIndex(
    series: const [],
    episodes: [
      // Out of order on purpose.
      ep('s3e7', 3, 7),
      ep('s1e1', 1, 1),
      ep('sp2', 0, 2),
      ep('s3e6', 3, 6),
      ep('sp1', 0, 1),
      ep('s1e2', 1, 2),
      ep('s3e5', 3, 5),
      ep('other', 1, 1, show: 'frasier'),
    ],
    movies: const [MediaEntry(id: 'm', kind: MediaKind.movie, title: 'Movie', runtime: Duration(minutes: 95))],
    fetchedAt: DateTime(2026),
  );
  List<String> ids(List<MediaEntry> l) => [for (final e in l) e.id];

  group('order', () {
    test('a movie plays alone', () {
      expect(ids(OnDemandSchedule.itemsFrom(library, library['m']!)), ['m']);
    });

    test('an episode and the later ones by season and episode, no specials', () {
      expect(ids(OnDemandSchedule.itemsFrom(library, library['s3e5']!)), ['s3e5', 's3e6', 's3e7']);
      expect(ids(OnDemandSchedule.itemsFrom(library, library['s1e1']!)), ['s1e1', 's1e2', 's3e5', 's3e6', 's3e7']);
    });

    test('starting on a special plays the specials after it, then season 1', () {
      expect(ids(OnDemandSchedule.itemsFrom(library, library['sp1']!)),
          ['sp1', 'sp2', 's1e1', 's1e2', 's3e5', 's3e6', 's3e7']);
      expect(ids(OnDemandSchedule.itemsFrom(library, library['sp2']!)), ['sp2', 's1e1', 's1e2', 's3e5', 's3e6', 's3e7']);
    });
  });

  group('timeline', () {
    test('items follow one another with no gap or break', () {
      final s = OnDemandSchedule.from(library, library['s3e5']!, now: now);
      expect(s.hasBreaks, isFalse);
      final first = s.playbackAt(now);
      expect(first.item!.id, 's3e5');
      expect(first.itemFrom, Duration.zero);
      expect(first.isBreak, isFalse);
      final second = s.next(first);
      expect(second.item!.id, 's3e6');
      expect(second.start, first.end, reason: 'hand-over with no gap');
      expect(s.next(second).item!.id, 's3e7');
      final after = s.playbackAt(s.endsAt);
      expect(after.item, isNull, reason: 'nothing after the last');
      expect(s.programEndAt(s.endsAt), isNull);
    });

    test('starting at a resume point', () {
      final s = OnDemandSchedule.from(library, library['s3e6']!, position: const Duration(minutes: 14, seconds: 20), now: now);
      final on = s.playbackAt(now);
      expect(on.item!.id, 's3e6');
      expect(on.positionAt(now), const Duration(minutes: 14, seconds: 20));
    });

    test('seeking moves the anchor, and the viewing keeps its identity', () {
      final s = OnDemandSchedule.from(library, library['s3e5']!, now: now);
      final before = s.playbackAt(now);
      final moved = s.movedTo(0, const Duration(minutes: 20), now);
      final at = moved.playbackAt(now);
      expect(at.item!.id, 's3e5');
      expect(at.positionAt(now), const Duration(minutes: 20));
      expect(at.layoutStart, before.layoutStart, reason: 'the same viewing for reports');
      // Into the next episode.
      final later = s.movedTo(1, const Duration(minutes: 3), now);
      expect(later.positionAt(now), (index: 1, position: const Duration(minutes: 3)));
      expect(later.playbackAt(now).layoutStart, s.slotOf(1).layoutStart);
      // A pause of an hour moves the anchor by an hour.
      final resumed = s.withAnchor(s.anchor.add(const Duration(hours: 1)));
      expect(resumed.positionAt(now.add(const Duration(hours: 1))), (index: 0, position: Duration.zero));
    });
  });

  test('episodes with no show name (a commercials folder) are not on demand', () {
    final clip = MediaEntry(
        id: 'ad1',
        kind: MediaKind.episode,
        title: '90s Commercials - S01.E1',
        runtime: const Duration(seconds: 30),
        seriesKey: SeriesEntry.unknownKey,
        seriesName: SeriesEntry.unknownName);
    final withClips = LibraryIndex(
      series: [
        const SeriesEntry(key: 'cheers', id: 'cheers', name: 'Cheers'),
        SeriesEntry(key: SeriesEntry.unknownKey, id: SeriesEntry.unknownKey, name: SeriesEntry.unknownName),
      ],
      episodes: [ep('s1e1', 1, 1), clip],
      movies: const [],
      fetchedAt: DateTime(2026),
    );
    expect([for (final t in OnDemandCatalog(withClips).shows) t.name], ['Cheers']);
    expect(playableOnDemand(clip), isFalse, reason: 'no More of this show for it');
    expect(playableOnDemand(withClips['s1e1']), isTrue);
  });
}

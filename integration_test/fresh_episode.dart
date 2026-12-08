// A new episode for the premiere checks on a real server, whatever the
// server's files' ages: the latest episode of a show, as a scan that found it
// an hour ago would have it (added and available then). Only this test's copy
// of the library changes; the server doesn't.
import 'package:nightingale_tv/app_state.dart';
import 'package:nightingale_tv/channels/premieres.dart';
import 'package:nightingale_tv/library/library_index.dart';

/// Marks the latest episode of a show as added an hour ago, and returns it.
/// The show is one from the premiere channel playing the fewest shows, other
/// than the first channel (which the tests move about for breaks and logos):
/// its premiere slot then airs there, out of their way. Call before setting
/// the premiere settings, which rebuild the premiere plan.
MediaEntry markEpisodeJustAdded(AppState app) {
  final library = app.library;
  Set<String> showsOn(String channelId) {
    final c = app.channels.firstWhere((c) => c.id == channelId);
    return {
      for (final id in c.playlist)
        if (library[id] case final e? when e.kind == MediaKind.episode && e.seriesName != SeriesEntry.unknownName)
          PremierePlan.showOf(e),
    };
  }

  final first = app.channels.first;
  final candidates = [
    for (final c in app.channels)
      if (c.id != first.id && c.premieres && !c.isMusic && !c.blockOnly && showsOn(c.id).isNotEmpty) c,
  ]..sort((a, b) => showsOn(a.id).length.compareTo(showsOn(b.id).length));
  final show = showsOn(candidates.first.id).first;
  final latest =
      ([for (final e in library.episodes) if (PremierePlan.showOf(e) == show) e]..sort(LibraryIndex.compareEpisodes)).last;
  final at = DateTime.now().subtract(const Duration(hours: 1));
  app.library = library.withShows(library.series,
      [for (final e in library.episodes) e.id == latest.id ? e.withAdded(at).withAvailableAt(at) : e],
      scanNotes: library.scanNotes);
  return app.library[latest.id]!;
}

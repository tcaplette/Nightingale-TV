import '../l10n/generated_names.dart';
import '../l10n/tr.dart';
import 'channel.dart';
import 'channel_generator.dart';

/// "80s or 90s comedy": [source]'s decades and genres, as the summary line
/// says them; empty with neither.
String sourceKind(ChannelSource source) {
  String either(List<String> words) =>
      words.length <= 1 ? words.join() : tr.or(words.sublist(0, words.length - 1).join(tr.listSeparator), words.last);
  final genres = [for (final g in source.genres) displayGenre(g).toLowerCase()];
  final decades = [for (final d in [...source.decades]..sort()) displayDecade(decadeName(d))];
  return decades.isNotEmpty && genres.isNotEmpty
      ? tr.decadesGenres(either(decades), either(genres))
      : decades.isNotEmpty ? either(decades) : either(genres);
}

/// "Plays 90s comedy shows.": what an exact source (lineup-rewrite D1)
/// plays, from the theme it keeps, not its members: the shows or movies
/// placed on its generated channel or Evening block.
String describeExact(ChannelSource source) {
  final kind = sourceKind(source);
  final picks = [
    if (source.includeEpisodes && (source.seriesKeys.isNotEmpty || !source.includeMovies))
      kind.isEmpty ? tr.placedShows2 : tr.placedShows(kind),
    if (source.includeMovies) kind.isEmpty ? tr.placedMovies2 : tr.placedMovies(kind),
  ];
  return picks.isEmpty ? tr.pickSomethingTo : tr.playsList(joinNames(picks));
}

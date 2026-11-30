import 'package:flutter/foundation.dart';

import '../app_state.dart';
import '../library/library_index.dart';
import '../server/media_server.dart';
import '../server/server_set.dart';
import 'on_demand_history.dart';
import 'on_demand_schedule.dart';

/// Show [seriesKey]'s episodes' watch status, by entry id (on-demand D5):
/// each from the server of the copy that would play (multi-server). A
/// server that can't answer leaves its episodes out.
Future<Map<String, EpisodeProgress>> serverShowProgress(AppState app, String seriesKey) async {
  final episodes = OnDemandSchedule.showEpisodes(app.library, seriesKey);
  // Each server's id for the show, from the episodes it holds.
  final seriesIds = <String, String>{};
  for (final e in episodes) {
    if (e.seriesId case final id?) seriesIds.putIfAbsent(ServerSet.keyOf(id), () => id);
  }
  final picks = {for (final e in episodes) e.id: app.copyToPlay(e)};
  final keys = {for (final p in picks.values) ?p?.key};
  final answers = <String, Map<String, EpisodeProgress>>{};
  Future<void> ask(String key, String seriesId, MediaServer client) async {
    try {
      answers[key] = await client.showProgress(seriesId);
    } on Object catch (e) {
      debugPrint('Show progress from $key unread: $e');
    }
  }

  await Future.wait([
    for (final key in keys)
      if (seriesIds[key] case final seriesId?)
        if (app.servers.clientFor(seriesId) case final client?) ask(key, seriesId, client),
  ]);
  return combineProgress(episodes, (e) => picks[e.id] == null ? null : (key: picks[e.id]!.key, id: picks[e.id]!.item.id), answers);
}

/// Each of [episodes]' status from the answer of the server its copy
/// [pick] plays from.
@visibleForTesting
Map<String, EpisodeProgress> combineProgress(List<MediaEntry> episodes, ({String key, String id})? Function(MediaEntry) pick,
    Map<String, Map<String, EpisodeProgress>> answers) {
  final out = <String, EpisodeProgress>{};
  for (final e in episodes) {
    final p = pick(e);
    if (p == null) continue;
    if (answers[p.key]?[p.id] case final progress?) out[e.id] = progress;
  }
  return out;
}

/// [episodes]' status from this device's on-demand history (watch status
/// off, on-demand D5).
Map<String, EpisodeProgress> localProgress(OnDemandHistory history, Iterable<MediaEntry> episodes) => {
      for (final e in episodes)
        if (history.markOf(e.id) case final m?)
          e.id: (played: m.watched, resume: m.watched ? Duration.zero : m.position, last: m.at),
    };

/// Before any answer: the index's play counts.
Map<String, EpisodeProgress> indexProgress(Iterable<MediaEntry> episodes) => {
      for (final e in episodes)
        if (e.playCount > 0) e.id: (played: true, resume: Duration.zero, last: null),
    };

/// The episode a show page plays next (on-demand D4), from the episode
/// watched most recently: its resume point when it has one, else the
/// episode after it (S1E1 when none is watched), skipping specials. Marks
/// without a time (the index's play counts) count as older than any with
/// one, and among them the latest in show order counts. Channels mark
/// episodes in any order, so show order alone would jump ahead. With
/// [after], the one after that episode instead (More of this show). Null
/// when the show has none left.
({MediaEntry episode, Duration resume})? nextToPlay(List<MediaEntry> showEpisodes, Map<String, EpisodeProgress> progress,
    {MediaEntry? after}) {
  final regular = [for (final e in showEpisodes) if (e.season != 0) e];
  if (regular.isEmpty) return null;
  Duration resumeOf(MediaEntry e) {
    final p = progress[e.id];
    return p == null || p.played ? Duration.zero : p.resume;
  }

  if (after != null) {
    final i = showEpisodes.indexWhere((e) => e.id == after.id);
    final rest = after.season == 0 ? showEpisodes.skip(i + 1) : showEpisodes.skip(i + 1).where((e) => e.season != 0);
    final next = i < 0 ? null : rest.firstOrNull;
    return next == null ? null : (episode: next, resume: resumeOf(next));
  }
  // The episode with the newest mark: a resume point there resumes it;
  // watched, the next one plays.
  var last = -1;
  DateTime? lastAt;
  for (var i = 0; i < regular.length; i++) {
    final p = progress[regular[i].id];
    if (p == null || !(p.played || p.resume > Duration.zero)) continue;
    final at = p.last;
    if (at == null ? lastAt == null : lastAt == null || !at.isBefore(lastAt)) {
      last = i;
      lastAt = at;
    }
  }
  if (last < 0) return (episode: regular.first, resume: Duration.zero);
  final e = regular[last];
  if (!(progress[e.id]?.played ?? false)) return (episode: e, resume: resumeOf(e));
  if (last + 1 >= regular.length) return null;
  final next = regular[last + 1];
  return (episode: next, resume: resumeOf(next));
}

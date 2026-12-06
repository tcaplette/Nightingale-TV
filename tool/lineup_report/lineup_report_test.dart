// Repetition in a saved profile's lineup (lineup-rewrite D11): the
// measurements in the proposal's table, from the real generator and schedule
// code, over a 7-day guide of every generated channel. Not part of the suite
// (it isn't under test/). Run it on a profile folder:
//
//   flutter test tool/lineup_report --dart-define=LINEUP_PROFILE=<profile dir>
//
// It reports the saved lineup as it is (A), and a fresh lineup from the same
// library (B, what Reset channel lineup would make).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/channels/channel.dart';
import 'package:nightingale_tv/channels/channel_generator.dart';
import 'package:nightingale_tv/channels/program_block.dart';
import 'package:nightingale_tv/channels/schedule.dart';
import 'package:nightingale_tv/library/library_index.dart';

const _profile = String.fromEnvironment('LINEUP_PROFILE');

void _say(String s) => stdout.writeln(s);

typedef _Airing = ({String channel, String item, String? show, DateTime start, DateTime end, bool movie});

/// The kind of a generated channel, from its id.
String _kindOf(String id) {
  final parts = id.split(':');
  if (id == 'auto:all-shows' || id == 'auto:movies') return 'mix';
  if (id.startsWith('auto:show:')) return 'show';
  if (id.startsWith('auto:genre:')) return 'show genre';
  if (id.startsWith('auto:decade:')) return parts.length == 4 ? 'show decade+genre' : 'show decade';
  if (id.startsWith('auto:movies:decade:')) return parts.length == 5 ? 'movie decade+genre' : 'movie decade';
  if (id.startsWith('auto:movies:')) return 'movie genre';
  return 'music';
}

String _pct(int a, int b) => b == 0 ? '-' : '${(100 * a / b).toStringAsFixed(1)}%';

void _measure(String label, LibraryIndex lib, List<Channel> all, List<ProgramBlock> blocks, DateTime from) {
  final channels = [for (final c in all) if (c.auto && !c.isLive) c];
  _say('\n=== $label');
  _say('library: ${lib.series.length} shows, ${lib.episodes.length} episodes, ${lib.movies.length} movies, '
      '${lib.songs.length} songs, ${lib.musicVideos.length} music videos');
  final kinds = <String, int>{};
  for (final c in channels) {
    kinds[_kindOf(c.id)] = (kinds[_kindOf(c.id)] ?? 0) + 1;
  }
  _say('generated channels: ${channels.length}  $kinds');

  // On how many generated channels (loop or generated block) each title can
  // air, and each channel's own hours.
  final homes = <String, Set<String>>{};
  final hours = <String, Duration>{};
  final byChannel = {for (final c in channels) c.id: c};
  void home(String channel, String id) {
    final e = lib[id];
    if (e == null) return;
    homes.putIfAbsent(e.seriesKey != null ? 'show:${e.seriesKey}' : '${e.kind.name}:${e.id}', () => {}).add(channel);
  }

  for (final c in channels) {
    final seen = <String>{};
    for (final id in c.playlist) {
      home(c.id, id);
      if (seen.add(id)) hours[c.id] = (hours[c.id] ?? Duration.zero) + (lib[id]?.runtime ?? Duration.zero);
    }
  }
  for (final b in blocks) {
    if (!byChannel.containsKey(b.channelId) || b.generated == null) continue;
    for (final id in b.playlist) {
      home(b.channelId, id);
    }
  }
  void dist(String what, Iterable<MapEntry<String, Set<String>>> es) {
    final list = es.toList();
    if (list.isEmpty) return;
    final d = <int, int>{};
    for (final e in list) {
      d[e.value.length] = (d[e.value.length] ?? 0) + 1;
    }
    final keys = d.keys.toList()..sort();
    final multi = list.where((e) => e.value.length > 1).length;
    final avg = list.fold(0, (n, e) => n + e.value.length) / list.length;
    _say('  $what: ${list.length} titles, on 2+ channels: $multi (${_pct(multi, list.length)}), '
        'avg channels per title ${avg.toStringAsFixed(2)}, by channel count ${{for (final k in keys) k: d[k]}}');
  }

  _say('titles by number of generated channels they can air on:');
  dist('shows', homes.entries.where((e) => e.key.startsWith('show:')));
  dist('movies', homes.entries.where((e) => e.key.startsWith('movie:')));
  dist('songs', homes.entries.where((e) => e.key.startsWith('song:')));
  dist('music videos', homes.entries.where((e) => e.key.startsWith('musicVideo:')));
  final under = [for (final c in channels) if ((hours[c.id] ?? Duration.zero) < const Duration(hours: 24)) c];
  final shortest = channels.isEmpty
      ? Duration.zero
      : channels.map((c) => hours[c.id] ?? Duration.zero).reduce((a, b) => a < b ? a : b);
  _say('channels under 24 hours of their own: ${under.length}'
      '${under.isEmpty ? '' : ' (${[for (final c in under) '${c.name} ${((hours[c.id] ?? Duration.zero).inMinutes / 60).toStringAsFixed(1)} h'].join(', ')})'}'
      ', shortest ${(shortest.inMinutes / 60).toStringAsFixed(1)} h');

  // The guide: 7 days of every generated channel.
  final to = from.add(const Duration(days: 7));
  final airings = <_Airing>[];
  for (final c in channels) {
    if (c.isMusic) continue;
    final s = ChannelSchedule.build(c, lib, blocks);
    if (s == null) continue;
    for (final p in s.programsBetween(from, to)) {
      final e = p.item;
      if (e == null || e.kind == MediaKind.commercial) continue;
      airings.add((channel: c.id, item: e.id, show: e.seriesKey, start: p.start, end: p.end, movie: e.kind == MediaKind.movie));
    }
  }
  airings.sort((a, b) => a.start.compareTo(b.start));
  _say('7-day guide: ${airings.length} airings on ${channels.where((c) => !c.isMusic).length} non-music channels');

  final byItem = <String, List<_Airing>>{};
  for (final a in airings) {
    byItem.putIfAbsent(a.item, () => []).add(a);
  }
  var cross24 = 0, cross24Movies = 0, movieAirings = 0, sameChannelWeek = 0, onTwo = 0;
  for (final list in byItem.values) {
    if (list.map((a) => a.channel).toSet().length > 1) onTwo += list.length;
    for (var i = 0; i < list.length; i++) {
      final a = list[i];
      if (a.movie) movieAirings++;
      final other = list.any((b) => b.channel != a.channel && b.start.difference(a.start).abs() < const Duration(hours: 24));
      if (other) {
        cross24++;
        if (a.movie) cross24Movies++;
      }
      if (list.take(i).any((b) => b.channel == a.channel)) sameChannelWeek++;
    }
  }
  final episodesMulti = byItem.entries.where((e) => !e.value.first.movie && e.value.map((a) => a.channel).toSet().length > 1).length;
  final episodesAired = byItem.values.where((l) => !l.first.movie).length;
  final moviesMulti = byItem.entries.where((e) => e.value.first.movie && e.value.map((a) => a.channel).toSet().length > 1).length;
  final moviesAired = byItem.values.where((l) => l.first.movie).length;
  _say('  airings of a title that also airs on another generated channel this week: $onTwo of ${airings.length} '
      '(${_pct(onTwo, airings.length)})');
  _say('  airings repeated on ANOTHER channel within 24 h: $cross24 of ${airings.length} (${_pct(cross24, airings.length)})');
  _say('    movies only: $cross24Movies of $movieAirings (${_pct(cross24Movies, movieAirings)})');
  _say('  episodes airing on 2+ channels in the week: $episodesMulti of $episodesAired (${_pct(episodesMulti, episodesAired)})');
  _say('  movies airing on 2+ channels in the week: $moviesMulti of $moviesAired (${_pct(moviesMulti, moviesAired)})');
  _say('  airings repeating on the SAME channel within the week: $sameChannelWeek (${_pct(sameChannelWeek, airings.length)})');

  // The same show (or movie) on two channels at the same moment, every 30 min.
  var samples = 0, clash = 0;
  for (var t = from; t.isBefore(to); t = t.add(const Duration(minutes: 30))) {
    samples++;
    final on = <String, Set<String>>{};
    for (final a in airings) {
      if (a.start.isAfter(t)) break;
      if (!a.end.isAfter(t)) continue;
      on.putIfAbsent(a.show ?? a.item, () => {}).add(a.channel);
    }
    if (on.values.any((chs) => chs.length > 1)) clash++;
  }
  _say('  half-hours with the same show or movie on 2+ channels at once: $clash of $samples (${_pct(clash, samples)})');

  // Distinct channels a show airs on per day, averaged over shows and days.
  final perDay = <(String, int), Set<String>>{};
  for (final a in airings) {
    if (a.show == null) continue;
    perDay.putIfAbsent((a.show!, a.start.difference(from).inDays), () => {}).add(a.channel);
  }
  if (perDay.isNotEmpty) {
    final avg = perDay.values.fold(0, (n, s) => n + s.length) / perDay.length;
    final multi = perDay.values.where((s) => s.length > 1).length;
    _say('  show-days on 2+ channels: $multi of ${perDay.length} (${_pct(multi, perDay.length)}), '
        'avg channels per show per day ${avg.toStringAsFixed(2)}');
  }
}

List<Map<String, Object?>> _list(String file) {
  final f = File('$_profile/$file');
  if (!f.existsSync()) return const [];
  return (jsonDecode(f.readAsStringSync()) as List).cast<Map<String, Object?>>();
}

void main() {
  test('lineup report', () {
    final lib = LibraryIndex.fromJson(jsonDecode(File('$_profile/library.json').readAsStringSync()) as Map<String, Object?>);
    final saved = [for (final j in _list('channels.json')) Channel.fromJson(j)];
    final savedBlocks = [for (final j in _list('blocks.json')) ProgramBlock.fromJson(j)];
    final from = DateTime.now();
    final day = DateTime(from.year, from.month, from.day);
    _measure('A. The saved lineup ($_profile)', lib, saved, savedBlocks, day);

    final gen = ChannelGenerator(lib, anchor: day.subtract(const Duration(days: 1)));
    final fresh = gen.generate();
    _measure('B. A fresh lineup from the same library (Reset channel lineup)', lib, fresh, gen.blocks, day);
  }, skip: _profile.isEmpty ? 'needs --dart-define=LINEUP_PROFILE=<profile dir>' : null, timeout: const Timeout(Duration(minutes: 10)));
}

// lineup-rewrite 3.7 (design D11): the rules proven on the guide itself.
// The 7-day guide of every generated channel, built with ChannelSchedule as
// the TV shows it, on several library shapes: no title airs on two
// generated channels, no show or movie is on two channels in the same
// half-hour, every channel holds a day, and no channel repeats a title
// within 24 hours when its side holds a day.
import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/channels/channel.dart';
import 'package:nightingale_tv/channels/channel_generator.dart';
import 'package:nightingale_tv/channels/lineup_allocator.dart';
import 'package:nightingale_tv/channels/program_block.dart';
import 'package:nightingale_tv/channels/schedule.dart';
import 'package:nightingale_tv/commercials/break_plan.dart';
import 'package:nightingale_tv/library/library_index.dart';

import 'cable_fixture.dart';
import 'lineup_fixture.dart';

/// Monday, 7 December 2026, midnight.
final start = DateTime(2026, 12, 7);
final end = start.add(const Duration(days: 7));

/// A lineup and its generated blocks.
typedef Lineup = ({List<Channel> channels, List<ProgramBlock> blocks});

Lineup generate(LibraryIndex library, {int? limit, bool music = true}) {
  final generator = ChannelGenerator(library,
      anchor: start, planOf: (_) => BreakPlan.automatic, channelLimit: limit, musicChannels: music);
  return (channels: generator.generate(), blocks: generator.blocks);
}

/// [lineup] after a refresh on [library] (design D4): the allocator keeps
/// the current homes, channels it made keep their ids and get their new
/// members, new ones are added.
Lineup refresh(LibraryIndex library, Lineup lineup) {
  final allocation = LineupAllocator(library, current: {
    for (final c in lineup.channels) c.id: (shows: c.source.seriesKeys, items: c.source.items),
    for (final b in lineup.blocks)
      if (b.generated == Daypart.evening) b.id: (shows: const <String>[], items: b.source.items),
  }).allocate();
  final channels = [
    for (final (i, a) in allocation.channels.indexed) ChannelGenerator.channelFor(library, a, number: i + 1, anchor: start),
  ];
  final blocks = ChannelGenerator.dayparts(library, channels,
      anchor: start, planOf: (_) => BreakPlan.automatic, evenings: allocation.evenings);
  // A Daytime lineup's shows leave the regular loop, as the app does.
  for (final c in channels) {
    final daytime = blocks.where((b) => b.id == ChannelGenerator.daypartId(c.id, Daypart.daytime)).firstOrNull;
    c.playlist = ChannelGenerator.withoutDaytime(library, c.playlist, daytime);
  }
  return (channels: channels, blocks: blocks);
}

/// One airing in the guide.
typedef Airing = ({String channel, String title, String item, DateTime start, DateTime end});

/// Every airing of [lineup]'s channels over the week.
List<Airing> guide(LibraryIndex library, Lineup lineup) {
  final airings = <Airing>[];
  for (final c in lineup.channels) {
    final s = ChannelSchedule.build(c, library, lineup.blocks, const BreakContext(plan: BreakPlan.automatic));
    if (s == null) continue;
    for (final p in s.programsBetween(start, end)) {
      final item = p.item;
      if (item == null || item.kind == MediaKind.commercial) continue;
      final title = item.kind == MediaKind.episode ? 'show:${item.seriesKey}' : item.id;
      airings.add((channel: c.id, title: title, item: item.id, start: p.start, end: p.end));
    }
  }
  return airings;
}

/// What breaks the guide-level rules for [lineup].
List<String> guideProblems(LibraryIndex library, Lineup lineup) {
  final problems = <String>[];
  final airings = guide(library, lineup);
  // One home per title, in the guide.
  final channelOf = <String, String>{};
  for (final a in airings) {
    final other = channelOf.putIfAbsent(a.title, () => a.channel);
    if (other != a.channel) problems.add('${a.title} airs on $other and ${a.channel}');
  }
  // No half-hour with a show or movie on two channels.
  final onAir = <(DateTime, String), String>{};
  for (final a in airings) {
    for (var t = a.start; t.isBefore(a.end); t = t.add(const Duration(minutes: 30))) {
      final half = DateTime(t.year, t.month, t.day, t.hour, t.minute < 30 ? 0 : 30);
      final other = onAir.putIfAbsent((half, a.title), () => a.channel);
      if (other != a.channel) problems.add('${a.title} on $other and ${a.channel} at $half');
    }
  }
  // Every channel holds a day, unless it's its side's only channel.
  String side(String id) => id.startsWith('auto:movies')
      ? 'movies'
      : id.startsWith('auto:music-videos')
          ? 'videos'
          : id.startsWith('auto:radio')
              ? 'songs'
              : 'shows';
  Duration length(Channel c) => [
        for (final k in c.source.seriesKeys) ...?library.episodesBySeries[k],
        for (final id in c.source.items) ?library[id],
      ].fold(Duration.zero, (t, e) => t + e.runtime);
  final sideLength = <String, Duration>{};
  for (final e in [...library.episodes, ...library.movies, ...library.songs, ...library.musicVideos]) {
    final s = switch (e.kind) {
      MediaKind.movie => 'movies',
      MediaKind.song => 'songs',
      MediaKind.musicVideo => 'videos',
      _ => 'shows',
    };
    sideLength[s] = (sideLength[s] ?? Duration.zero) + e.runtime;
  }
  const day = Duration(hours: 24);
  for (final c in lineup.channels) {
    final alone = lineup.channels.where((o) => side(o.id) == side(c.id)).length == 1 &&
        !lineup.blocks.any((b) => b.generated == Daypart.evening && side(c.id) == 'movies');
    if (!alone && length(c) < day) problems.add('${c.id} holds ${length(c).inHours} hours');
  }
  // No repeat on a channel within 24 hours when its side holds a day.
  final last = <(String, String), DateTime>{};
  for (final a in [...airings]..sort((x, y) => x.start.compareTo(y.start))) {
    if ((sideLength[side(a.channel)] ?? Duration.zero) < day) continue;
    final before = last[(a.channel, a.item)];
    if (before != null && a.start.difference(before) < day) {
      problems.add('${a.item} repeats on ${a.channel} at ${a.start}, ${a.start.difference(before).inHours} hours after');
    }
    last[(a.channel, a.item)] = a.start;
  }
  return problems;
}

void expectNoProblems(List<String> problems) =>
    expect(problems, isEmpty, reason: '${problems.length} problems: ${problems.take(5).join('; ')}');

void main() {
  final shapes = <String, LibraryIndex Function()>{
    'the test server': () => testServerLibrary().index(ServerShape.jellyfin),
    'the test server with no show years': () => testServerGenreLibrary().index(ServerShape.jellyfin),
    'Laugh Track with a Movie Night': () => eveningLibrary().index(ServerShape.jellyfin),
    'synthetic large': syntheticLarge,
    'no genre tags': syntheticNoGenres,
    'tiny': syntheticTiny,
    'music only': syntheticMusicOnly,
    'unnamed episodes': () => syntheticLibrary(unnamed: 70),
  };

  group('a fresh lineup', () {
    for (final MapEntry(key: name, value: build) in shapes.entries) {
      test(name, () {
        final library = build();
        expectNoProblems(guideProblems(library, generate(library)));
      });
    }

    test('60,000 songs', () {
      final library = syntheticHugeMusic();
      expectNoProblems(guideProblems(library, generate(library)));
    });

    test('a Channels limit and music off', () {
      final library = syntheticLarge();
      final limited = generate(library, limit: 20);
      expect(limited.channels, hasLength(20));
      expectNoProblems(guideProblems(library, limited));
      final quiet = generate(library, music: false);
      expect(quiet.channels.where((c) => c.isMusic), isEmpty);
      expectNoProblems(guideProblems(library, quiet));
    });

    test('the same library twice gives the same guide', () {
      final library = syntheticLarge();
      String text(Lineup l) => [for (final a in guide(library, l)) '${a.channel} ${a.item} ${a.start}'].join('\n');
      expect(text(generate(library)), text(generate(library)));
    });
  });

  group('refreshes (4.1)', () {
    test('five refreshes with shows and movies added, removed and listed again keep the rules', () {
      // Five libraries drawn from the same seed: each drops and re-adds a
      // different slice of shows and movies.
      final full = syntheticLibrary(seed: 7, shows: 80, movies: 300, songs: 800, videos: 100);
      LibraryIndex without(int step) {
        bool keep(String id) => stableHash('$step|$id') % 7 != 0;
        final series = [for (final s in full.series) if (keep(s.key)) s];
        final keys = {for (final s in series) s.key};
        return LibraryIndex(
            series: series,
            episodes: [for (final e in full.episodes) if (keys.contains(e.seriesKey)) e],
            movies: [for (final m in full.movies) if (keep(m.id)) m],
            songs: full.songs,
            musicVideos: full.musicVideos,
            fetchedAt: DateTime(2026));
      }

      var lineup = generate(full);
      for (var step = 1; step <= 5; step++) {
        final library = step.isOdd ? without(step) : full;
        lineup = refresh(library, lineup);
        expectNoProblems(guideProblems(library, lineup));
        // A refresh with no changes changes nothing.
        final again = refresh(library, lineup);
        expect([for (final c in again.channels) '${c.id} ${c.playlist}'],
            [for (final c in lineup.channels) '${c.id} ${c.playlist}'],
            reason: 'step $step: a repeat refresh');
      }
    });
  });
}

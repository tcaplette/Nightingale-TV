// lineup-rewrite 4.2 (design D10): a lineup saved by an older version is
// rebuilt once for one home per title, after an undo point; channels the
// rebuild doesn't make hand their settings to the channel that took most of
// their titles, and generated channels are numbered from 1 again.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/app_state.dart';
import 'package:nightingale_tv/channels/channel.dart';
import 'package:nightingale_tv/channels/channel_generator.dart';
import 'package:nightingale_tv/data/app_storage.dart';
import 'package:nightingale_tv/library/library_index.dart';
import 'package:nightingale_tv/live/live_data.dart';
import 'package:nightingale_tv/live/live_source.dart';

import 'cable_fixture.dart';
import 'fixtures.dart';
import 'lineup_dedup_test.dart' show lineupProblems;
import 'lineup_fixture.dart';

/// A generated channel as an older version saved it: a filter source,
/// every title it matches in its playlist.
Map<String, Object?> filterChannel(LibraryIndex library, String id, int number, ChannelSource source,
        {PlaybackOrder order = PlaybackOrder.random, bool favorite = false}) =>
    Channel(
      id: id,
      number: number,
      name: generatedTheme(id)?.name ?? id,
      icon: generatedTheme(id)?.icon ?? const ChannelIcon.builtin('tv'),
      source: source,
      order: order,
      playlist: buildPlaylist(library, source, order, seed: stableHash(id)),
      anchor: DateTime(2026),
      favorite: favorite,
    ).toJson();

void main() {
  late Directory dir;
  setUp(() async => dir = await Directory.systemTemp.createTemp('nightingale_tv_rewrite'));
  tearDown(() async => dir.delete(recursive: true));

  Future<AppState> launch(AppStorage storage, List<String> backups) async {
    final app = AppState(storage, runAnalysis: false, saveUndoPoint: (reason) async => backups.add(reason));
    await app.start();
    return app;
  }

  /// [old] saved as a version 3 profile, with a live channel at 100.
  Future<AppStorage> savedProfile(LibraryIndex library, List<Map<String, Object?>> old) async {
    final app = await signedInApp(dir, library, editChannels: (channels) => channels
      ..clear()
      ..addAll(old));
    final source = LiveSource(id: 'iptv', kind: LiveSourceKind.m3u, name: 'IPTV', playlistUrl: 'http://127.0.0.1:9/x.m3u');
    await app.live.addSource(source, [LiveChannelInfo(key: 'k0', name: 'Live 0', number: '2.1', url: 'http://p/0.ts')]);
    await app.chooseLiveChannels(source, {'k0'});
    expect(app.allChannels.firstWhere((c) => c.isLive).number, 100);
    await app.close();
    final storage = await AppStorage.at(dir);
    final settings = (await storage.readJson('settings.json') as Map<String, Object?>)
      ..['lineupVersion'] = 3
      ..remove('lineupRewriteNotice');
    await storage.writeJson('settings.json', settings);
    return storage;
  }

  test('30 filter channels become one home per title, numbered from 1 with no gaps; live and user channels keep theirs',
      () async {
    final library = testServerLibrary().index(ServerShape.jellyfin);
    const show = ['Comedy', 'Drama', 'Action', 'Adventure', 'Fantasy', 'Crime', 'Sci-Fi', thrillerAndMystery, 'Romance', 'Animation', 'Documentary'];
    const decades = [1990, 2000, 2010, 2020];
    const movies = ['Comedy', 'Action', 'Drama', 'Adventure', 'Crime', 'Sci-Fi', 'Fantasy', 'Romance', 'Horror', 'Family'];
    var n = 0;
    final old = [
      filterChannel(library, 'auto:all-shows', ++n, const ChannelSource()),
      for (final g in show) filterChannel(library, 'auto:genre:$g', ++n, ChannelSource(genres: [g]), order: PlaybackOrder.cyclic),
      for (final d in decades) filterChannel(library, 'auto:decade:$d', ++n, ChannelSource(decades: [d]), order: PlaybackOrder.cyclic),
      filterChannel(library, 'auto:show:seinfeld|1989', ++n, const ChannelSource(seriesKeys: ['seinfeld|1989']),
          order: PlaybackOrder.cyclic),
      filterChannel(library, 'auto:movies', ++n, const ChannelSource(includeEpisodes: false, includeMovies: true)),
      for (final g in movies)
        filterChannel(library, 'auto:movies:$g', ++n, ChannelSource(genres: [g], includeEpisodes: false, includeMovies: true)),
      filterChannel(library, 'auto:movies:decade:1980', ++n,
          const ChannelSource(decades: [1980], includeEpisodes: false, includeMovies: true)),
      filterChannel(library, 'auto:decade:1990:Crime', ++n, const ChannelSource(genres: ['Crime'], decades: [1990]),
          order: PlaybackOrder.cyclic),
      {...filterChannel(library, 'user:mine', 50, const ChannelSource(genres: ['Comedy'])), 'auto': false},
    ];
    expect(n, 30);
    final storage = await savedProfile(library, old);
    final backups = <String>[];
    final app = await launch(storage, backups);
    expect(backups, ['before-lineup-rewrite']);
    expect(app.settings.lineupVersion, AppSettings.currentLineupVersion);
    expect(app.settings.lineupRewriteNotice, isTrue);
    expect(lineupProblems(app.library, app.allChannels, app.blocks), isEmpty);
    final generated = [for (final c in app.allChannels) if (c.auto && !c.isLive) c.number]..sort();
    expect(generated.length, lessThan(30));
    expect(generated, [for (var i = 1; i <= generated.length; i++) i]);
    expect(app.allChannels.firstWhere((c) => c.isLive).number, 100);
    expect(app.channelById('user:mine')!.number, 50);
    expect(app.channelById('user:mine')!.playlist, isNotEmpty, reason: "a user's channel isn't changed");
    for (final c in app.allChannels.where((c) => c.auto && !c.isLive)) {
      expect(c.source.exact, isTrue, reason: c.id);
    }
    final saved = await File('${dir.path}/channels.json').readAsString();
    await app.close();

    final again = await launch(storage, backups);
    expect(backups, ['before-lineup-rewrite'], reason: 'the rebuild runs once');
    expect(await File('${dir.path}/channels.json').readAsString(), saved);
    await again.close();
  });

  test('a favorite 2020s Action TV that the rebuild does not make hands its favorite to Action TV', () async {
    final lib = ScenarioLibrary();
    lib.show('Act 21', episodes: 20, year: 2021, genres: const ['Action']);
    lib.show('Act 22', episodes: 10, year: 2022, genres: const ['Action']);
    lib.show('Act 05', episodes: 40, year: 2005, genres: const ['Action']);
    lib.show('Act 95', episodes: 40, year: 1995, genres: const ['Action']);
    final library = lib.build();
    final storage = await savedProfile(library, [
      filterChannel(library, 'auto:all-shows', 1, const ChannelSource()),
      filterChannel(library, 'auto:genre:Action', 2, const ChannelSource(genres: ['Action']), order: PlaybackOrder.cyclic),
      filterChannel(library, 'auto:decade:2020:Action', 3, const ChannelSource(genres: ['Action'], decades: [2020]),
          order: PlaybackOrder.cyclic, favorite: true),
    ]);
    final app = await launch(storage, []);
    expect(app.channelById('auto:decade:2020:Action'), isNull, reason: 'under a day');
    final action = app.channelById('auto:genre:Action')!;
    expect(action.favorite, isTrue);
    expect(action.source.seriesKeys, hasLength(4));
    expect(app.currentChannelId('auto:decade:2020:Action'), action.id);
    expect(lineupProblems(app.library, app.allChannels, app.blocks), isEmpty);
    await app.close();
  });

  test('a new profile is made with the current rules: no rebuild and no notice', () async {
    final backups = <String>[];
    final app = await signedInApp(dir, testServerLibrary().index(ServerShape.jellyfin));
    expect(app.settings.lineupVersion, AppSettings.currentLineupVersion);
    expect(app.settings.lineupRewriteNotice, isFalse);
    expect(backups, isEmpty);
    await app.close();
  });
}

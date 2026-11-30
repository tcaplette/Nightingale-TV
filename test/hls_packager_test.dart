import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/app_state.dart';
import 'package:nightingale_tv/channels/channel.dart';
import 'package:nightingale_tv/channels/schedule.dart';
import 'package:nightingale_tv/export/export_streams.dart';
import 'package:nightingale_tv/export/hls_packager.dart';

import 'fixtures.dart';
import 'hls_fakes.dart';

void main() {
  late Directory dir;
  final remuxes = <FakeRemux>[];

  Future<Process> start(String exe, List<String> args) async {
    expect(exe, 'ffmpeg');
    final p = FakeRemux(args);
    remuxes.add(p);
    return p;
  }

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('nightingale_tv_hls');
    remuxes.clear();
  });

  tearDown(() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  test('the remux copies 2 s segments into a 60 s list, deleting older ones', () {
    final args = HlsPackager.args('/c/hls/p/ch/live-0');
    String after(String flag) => args[args.indexOf(flag) + 1];
    expect(after('-c'), 'copy', reason: 'no second encode');
    expect(after('-f'), 'mpegts');
    expect(args, containsAllInOrder(['-f', 'hls']));
    expect(after('-hls_time'), '2');
    expect(after('-hls_list_size'), '30');
    expect(after('-hls_flags').split('+'), containsAll(['delete_segments', 'independent_segments', 'temp_file']));
    expect(after('-hls_segment_filename'), '/c/hls/p/ch/live-0/seg-%d.ts');
    expect(args.last, '/c/hls/p/ch/live-0/index.m3u8');
    expect(args, contains('-copyts'), reason: 'segments keep the stream\'s timestamps');
  });

  test('each segment gets its first frame\'s schedule time', () async {
    final zero = DateTime.utc(2026, 11, 26, 20, 0, 0, 250);
    final feed = FakeFeed(zero);
    final p = HlsPackager(dir: Directory('${dir.path}/live-0'), feed: feed, start: start);
    await p.run();
    expect(feed.sinks, hasLength(1), reason: 'a client of the stream');
    remuxes.single.write(3, 5);
    final text = (await p.playlist())!;
    final dates = RegExp(r'#EXT-X-PROGRAM-DATE-TIME:(.+)').allMatches(text).map((m) => m[1]).toList();
    expect(dates, ['2026-11-26T20:00:06.250Z', '2026-11-26T20:00:08.250Z', '2026-11-26T20:00:10.250Z']);
    // Each date comes right before its segment's EXTINF.
    final lines = const LineSplitter().convert(text);
    expect(lines[lines.indexOf('seg-3.ts') - 2], startsWith('#EXT-X-PROGRAM-DATE-TIME'));
    expect(p.segment('seg-4.ts'), isNotNull);
    await p.stop();
  });

  test('a playlist waits for the first segment; none in time is null', () async {
    final feed = FakeFeed(DateTime.utc(2026));
    final p = HlsPackager(dir: Directory('${dir.path}/live-0'), feed: feed, start: start);
    await p.run();
    Timer(const Duration(milliseconds: 300), () => remuxes.single.write(0, 0));
    expect(await p.playlist(), contains('seg-0.ts'));
    final empty = HlsPackager(dir: Directory('${dir.path}/live-1'), feed: FakeFeed(DateTime.utc(2026)), start: start);
    await empty.run();
    final saved = HlsPackager.firstWait;
    HlsPackager.firstWait = const Duration(milliseconds: 300);
    addTearDown(() => HlsPackager.firstWait = saved);
    expect(await empty.playlist(), isNull);
    await p.stop();
    await empty.stop();
  });

  test('only its own segment names are served', () async {
    final p = HlsPackager(dir: Directory('${dir.path}/live-0'), feed: FakeFeed(DateTime.utc(2026)), start: start);
    await p.run();
    remuxes.single.write(0, 1);
    for (final name in ['index.m3u8', '../seg-0.ts', 'seg-0.ts.tmp', 'seg-x.ts', 'seg-9.ts']) {
      expect(p.segment(name), isNull, reason: name);
    }
    expect(p.segment('seg-1.ts'), isNotNull);
    await p.stop();
  });

  test('stopping ends the remux, leaves the stream and deletes the folder and its empty parents', () async {
    final feed = FakeFeed(DateTime.utc(2026));
    final folder = Directory('${dir.path}/hls/p1/ch1/live-0');
    final p = HlsPackager(dir: folder, feed: feed, start: start);
    await p.run();
    remuxes.single.write(0, 2);
    await p.stop();
    expect(remuxes.single.killed, isTrue);
    expect(feed.sinks, isEmpty);
    expect(await folder.exists(), isFalse);
    expect(await Directory('${dir.path}/hls/p1').exists(), isFalse);
    expect(await Directory('${dir.path}/hls').exists(), isTrue, reason: 'the root stays');
  });

  test('the stream ending stops it', () async {
    final feed = FakeFeed(DateTime.utc(2026));
    final p = HlsPackager(dir: Directory('${dir.path}/live-0'), feed: feed, start: start);
    await p.run();
    feed.end();
    await p.done.timeout(const Duration(seconds: 5));
    expect(p.running, isFalse);
    expect(await p.dir.exists(), isFalse);
  });

  group('HlsStreams', () {
    late AppState app;
    late HlsStreams hls;
    late List<FakeFeed> feeds;
    var full = false;

    setUp(() async {
      app = await signedInApp(dir, fakeLibrary(shows: {'Alpha': 10, 'Beta': 10}, movies: 6));
      expect(app.channels.length, greaterThan(1));
      feeds = [];
      full = false;
      hls = HlsStreams(
        root: Directory('${dir.path}/hls'),
        start: start,
        open: (app, profileId, channel, {Duration behind = Duration.zero, String? viewer, ProgramSchedule? schedule}) async {
          if (full) throw const StreamsFullException();
          final f = FakeFeed(DateTime.utc(2026), behind: behind);
          feeds.add(f);
          return f;
        },
      );
    });

    tearDown(() async {
      await hls.stopAll();
      await app.close();
    });

    Channel ch(int i) => app.channels[i];

    test('viewers at live share one packager per channel', () async {
      final both = await Future.wait([hls.shared(app, 'p1', ch(0)), hls.shared(app, 'p1', ch(0))]);
      expect(identical(both[0], both[1]), isTrue);
      expect(identical(await hls.shared(app, 'p1', ch(0)), both[0]), isTrue);
      expect(feeds, hasLength(1));
      final other = await hls.shared(app, 'p1', ch(1));
      expect(identical(other, both[0]), isFalse);
      expect(feeds, hasLength(2));
    });

    test('a viewer\'s own packager replaces its earlier one', () async {
      final a = await hls.own(app, 'p1', ch(0), const Duration(minutes: 2), 'v1');
      final b = await hls.own(app, 'p1', ch(0), const Duration(minutes: 5), 'v1');
      expect(a.running, isFalse);
      expect(await a.dir.exists(), isFalse);
      expect(b.running, isTrue);
      expect(b.feed.behind, const Duration(minutes: 5));
      expect(a.dir.path == b.dir.path, isFalse, reason: 'a folder each');
    });

    test('seeks in quick succession leave one stream running, the last one asked', () async {
      final made = await Future.wait([
        for (var i = 1; i <= 4; i++) hls.own(app, 'p1', ch(0), Duration(minutes: i), 'v1'),
      ]);
      expect(hls.running, hasLength(1));
      expect(made.where((p) => p.running), hasLength(1));
      expect(made.last.running, isTrue);
      expect(made.last.feed.behind, const Duration(minutes: 4));
    });

    test('the last viewer leaving stops it at once', () async {
      final p = await hls.shared(app, 'p1', ch(0));
      p.viewers.addAll(['v1', 'v2']);
      await hls.leave(p, 'v1');
      expect(p.running, isTrue);
      await hls.leave(p, 'v2');
      expect(p.running, isFalse);
      expect(await p.dir.exists(), isFalse);
    });

    test('nobody fetching for the idle time stops it', () async {
      final saved = HlsStreams.idle;
      HlsStreams.idle = const Duration(milliseconds: 1200);
      addTearDown(() => HlsStreams.idle = saved);
      final kept = await hls.shared(app, 'p1', ch(0));
      final left = await hls.shared(app, 'p1', ch(1));
      for (var i = 0; i < 8; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 300));
        kept.touch();
      }
      expect(left.running, isFalse);
      expect(kept.running, isTrue);
    });

    test('a full stream limit is passed on', () async {
      full = true;
      expect(() => hls.shared(app, 'p1', ch(0)), throwsA(isA<StreamsFullException>()));
      expect(() => hls.own(app, 'p1', ch(0), const Duration(minutes: 1), 'v1'), throwsA(isA<StreamsFullException>()));
    });

    test('clearing on start deletes what an earlier run left', () async {
      final left = Directory('${dir.path}/hls/p1/ch/live-0');
      await left.create(recursive: true);
      await File('${left.path}/seg-1.ts').writeAsString('x');
      await hls.clear();
      expect(await Directory('${dir.path}/hls').exists(), isFalse);
    });
  });
}

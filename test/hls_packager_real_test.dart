// Real-time: ffmpeg encodes a channel live for 3 minutes, so it needs the
// CPU to itself. Run apart from a wide parallel run (dart_test.yaml).
@Tags(['realtime'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/app_state.dart';
import 'package:nightingale_tv/commercials/analysis/stream_proxy.dart';
import 'package:nightingale_tv/export/broadcast_art.dart';
import 'package:nightingale_tv/export/card_chunks.dart';
import 'package:nightingale_tv/export/encode_args.dart';
import 'package:nightingale_tv/export/export_settings.dart';
import 'package:nightingale_tv/export/export_streams.dart';
import 'package:nightingale_tv/export/hls_packager.dart';

import 'fixtures.dart';

/// The real thing for about 3 minutes (docker-web-player 1.2): a channel's
/// export stream (cards, encoders on a test clip, the muxer) remuxed to HLS
/// by ffmpeg, with a browser fetching the playlist every 2 s.
void main() {
  testWidgets('a real channel as HLS: a 60 s list of 2 s segments with schedule times', (tester) async {
    await tester.runAsync(() async {
      final ok = await () async {
        try {
          return (await Process.run('ffmpeg', ['-version'])).exitCode == 0;
        } on ProcessException {
          return false;
        }
      }();
      if (!ok) {
        markTestSkipped('ffmpeg is not installed');
        return;
      }
      final dir = await Directory.systemTemp.createTemp('nightingale_tv_hls_real');
      late AppState app;
      HttpServer? files;
      ExportStreams? streams;
      HlsStreams? hls;
      try {
        app = await signedInApp(
            dir, fakeLibrary(shows: {'Alpha': 10, 'Beta': 10}, episodeLength: const Duration(seconds: 40)));
        final clip = File('${dir.path}/episode.mp4');
        final make = await Process.run('ffmpeg', [
          '-hide_banner', '-loglevel', 'error', '-f', 'lavfi', '-i', 'testsrc2=s=320x240:r=24', '-f', 'lavfi',
          '-i', 'sine=f=440:r=44100', '-t', '42', '-c:v', 'libx264', '-preset', 'ultrafast', '-c:a', 'aac',
          clip.path,
        ]);
        expect(make.exitCode, 0, reason: '${make.stderr}');
        // The "media server": the clip, with ranges.
        files = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        files.listen((r) async {
          final bytes = await clip.readAsBytes();
          final range = RegExp(r'bytes=(\d+)-(\d*)').firstMatch(r.headers.value(HttpHeaders.rangeHeader) ?? '');
          r.response.headers
            ..contentType = ContentType('video', 'mp4')
            ..set(HttpHeaders.acceptRangesHeader, 'bytes');
          if (range == null) {
            r.response.contentLength = bytes.length;
            r.response.add(bytes);
          } else {
            final from = int.parse(range[1]!);
            final to = range[2]!.isEmpty ? bytes.length - 1 : int.parse(range[2]!);
            r.response
              ..statusCode = HttpStatus.partialContent
              ..headers.set(HttpHeaders.contentRangeHeader, 'bytes $from-$to/${bytes.length}')
              ..contentLength = to - from + 1
              ..add(bytes.sublist(from, to + 1));
          }
          await r.response.close();
        });
        final port = files.port;
        streams = ExportStreams(
          policy: StreamPolicy(
              limit: () => 2, quality: () => ExportQuality.p720, encoder: () async => VideoEncoder.x264),
          chunks: CardChunks(BroadcastArt(Directory('${dir.path}/cache'))),
          streaming: ValueNotifier(false),
          proxyFor: (app) => LoopbackStreamProxy(
              upstream: (id) => Uri.parse('http://127.0.0.1:$port/episode.mp4'), headers: () => const {}),
        );
        hls = HlsStreams(open: streams.feed, root: Directory('${dir.path}/hls'));
        final channel = app.channels.first;
        final started = DateTime.now();
        final p = await hls.shared(app, 'p1', channel);
        String? text;
        while (DateTime.now().difference(started) < const Duration(seconds: 185)) {
          text = await p.playlist();
          await Future<void>.delayed(const Duration(seconds: 2));
        }
        text = await p.playlist();
        expect(text, isNotNull);
        final lines = const LineSplitter().convert(text!);
        final names = [for (final l in lines) if (l.endsWith('.ts')) l];
        final lengths = [for (final l in lines) if (l.startsWith('#EXTINF:')) double.parse(l.substring(8).split(',').first)];
        final dates = [
          for (final l in lines)
            if (l.startsWith('#EXT-X-PROGRAM-DATE-TIME:')) DateTime.parse(l.substring(25)),
        ];
        debugPrint('HLS after 3 min: ${names.length} listed, ${names.first}..${names.last}, '
            'lengths ${lengths.reduce((a, b) => a < b ? a : b)}–${lengths.reduce((a, b) => a > b ? a : b)} s');
        expect(names.length, inInclusiveRange(29, 30), reason: 'about the last 60 s');
        expect(lengths.every((s) => s > 1.5 && s < 2.6), isTrue, reason: '2 s segments: $lengths');
        expect(dates, hasLength(names.length), reason: 'every segment has a date');
        for (var i = 1; i < dates.length; i++) {
          final step = dates[i].difference(dates[i - 1]).inMilliseconds / 1000;
          expect((step - lengths[i - 1]).abs(), lessThan(0.15), reason: 'dates follow the segments ($i: $step s)');
        }
        // The newest segment shows about now on the schedule.
        final newest = dates.last.add(Duration(milliseconds: (lengths.last * 1000).round()));
        expect(DateTime.now().difference(newest).inSeconds.abs(), lessThan(8));
        final onDisk = p.dir.listSync().whereType<File>().where((f) => f.path.endsWith('.ts')).length;
        expect(onDisk, lessThanOrEqualTo(32), reason: 'older segments are deleted ($onDisk on disk)');
        // A segment is H.264 and AAC, as the browser needs.
        final probe = await Process.run('ffprobe', [
          '-v', 'error', '-show_entries', 'stream=codec_name', '-of', 'csv=p=0', '${p.dir.path}/${names[names.length - 3]}',
        ]);
        expect({for (final l in '${probe.stdout}'.split('\n')) if (l.trim().isNotEmpty) l.trim()}, {'h264', 'aac'});
        final folder = p.dir;
        await hls.stopAll();
        expect(await folder.exists(), isFalse);
      } finally {
        await hls?.stopAll();
        await streams?.stopAll();
        await files?.close(force: true);
        await app.close();
        await dir.delete(recursive: true);
      }
    });
  }, timeout: const Timeout(Duration(minutes: 5)));
}

// Reproduces GlitchTip issue 33's mechanism without the TV
// (smb-probe-cache-memory 4.1): a 60,000-entry probe-shaped cache with
// Arabic titles, saved the old way (jsonEncode + writeAsString) or the new
// way (UTF-8 chunks), under a small Dart heap.
//
//   dart --old_gen_heap_size=<MB> tool/json_memory_check.dart old|new [entries]
//
// (A VM flag, so `dart` runs the file itself: `dart run` refuses it.) At
// 200 MB the old way throws OutOfMemoryError in `_concatRangeNative` under
// `StringBuffer.toString`, the stack of issue 33; the new way completes
// down to 140 MB.
//
// The old way needs the whole file as one string (two bytes a character with
// Arabic in it) and then a UTF-8 copy; the new way never holds more than one
// 64 KB piece beyond what it has already encoded. The cache is dropped
// before it's read back, so the peak is the save's, as on the TV.
import 'dart:convert';
import 'dart:io';

import 'package:nightingale_tv/data/json_chunks.dart';

Map<String, Object?> _entry(int i) => {
      'size': 734003200 + i,
      'm': 1700000000000 + i * 1000,
      'ms': 1320500 + i,
      'container': 'matroska,webm',
      'rate': 4500000,
      'video': {'codec': 'h264', 'profile': 'High', 'w': 1920, 'h': 1080, 'fps': 23.976},
      'audio': [
        ['ac3', 6],
        ['aac', 2],
      ],
      'chapters': [0, 300000, 600500, 900000],
      'tags': {
        'title': 'الحلقة رقم $i من المسلسل الطويل جداً',
        'show': 'مسلسل عربي قديم ${i ~/ 30}',
        'description': 'وصف الحلقة: ${'كلمات كثيرة ' * 12}',
      },
    };

Future<void> main(List<String> args) async {
  final way = args.isEmpty ? 'new' : args.first;
  final n = args.length > 1 ? int.parse(args[1]) : 60000;
  var cache = {for (var i = 0; i < n; i++) 'f${i.toRadixString(36)}': _entry(i)};
  final dir = Directory.systemTemp.createTempSync('json_memory_check');
  final file = File('${dir.path}/probe.json');
  final clock = Stopwatch()..start();
  try {
    final Map<String, Object?> read;
    switch (way) {
      case 'old':
        await file.writeAsString(jsonEncode(cache), flush: true);
        cache = const {};
        read = jsonDecode(await file.readAsString()) as Map<String, Object?>;
      case 'new':
        await writeChunks(file, encodeJsonChunks(cache));
        cache = const {};
        read = await readJsonFile(file) as Map<String, Object?>;
      default:
        stderr.writeln('old or new');
        exitCode = 64;
        return;
    }
    stdout.writeln('$way: wrote and read ${read.length} entries, ${file.lengthSync()} bytes, '
        'in ${clock.elapsedMilliseconds} ms; peak RSS ${ProcessInfo.maxRss >> 20} MB');
  } on OutOfMemoryError catch (e, st) {
    stdout.writeln('$way: $e');
    stdout.writeln(st.toString().split('\n').take(8).join('\n'));
    exitCode = 1;
  } finally {
    dir.deleteSync(recursive: true);
  }
}

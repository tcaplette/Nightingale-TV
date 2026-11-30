import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/data/app_storage.dart';
import 'package:nightingale_tv/data/json_chunks.dart';

/// A probe-shaped cache entry, like the SMB file-info cache holds.
Map<String, Object?> probeEntry(int i) => {
      'size': 734003200 + i,
      'modified': 1700000000000 + i * 1000,
      'duration': 1320.5 + i,
      'container': 'matroska,webm',
      'title': 'الحلقة رقم $i — مسلسل',
      'video': {'codec': 'h264', 'profile': 'High', 'width': 1920, 'height': 1080, 'fps': 23.976},
      'audio': [
        {'codec': 'ac3', 'channels': 6, 'language': 'ara'},
        {'codec': 'aac', 'channels': 2, 'language': 'eng'},
      ],
      'chapters': [0, 300.0, 600.5],
      'damaged': false,
      'decodes': null,
    };

Map<String, Object?> bigCache([int n = 60000]) => {for (var i = 0; i < n; i++) 'f${i.toRadixString(36)}': probeEntry(i)};

Uint8List joined(List<Uint8List> chunks) {
  final out = BytesBuilder(copy: false);
  for (final c in chunks) {
    out.add(c);
  }
  return out.takeBytes();
}

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('json_chunks_test'));
  tearDown(() => dir.deleteSync(recursive: true));

  group('encodeJsonChunks', () {
    final shapes = <String, Object?>{
      'map': {'a': 1, 'b': 'two'},
      'list': [1, 2, 3, 'x'],
      'nested': {
        'servers': [
          {'id': 's1', 'channels': [{'n': 2, 'name': 'Two'}], 'extra': {'deep': {'deeper': true}}},
        ],
      },
      'arabic': {'title': 'مسلسل عربي'},
      'cjk': {'title': '日本語のタイトル 中文標題 한국어'},
      'emoji': {'title': '📺🎬 TV 🍿', 'pair': '\u{1F600}'},
      'escapes': {'q': 'a "quote" \\ back\nslash\ttab \u0001'},
      'numbers': [0, -1, 1.5, 1e21, 123456789012345, -0.25],
      'null': null,
      'true': true,
      'false': false,
      'empty map': <String, Object?>{},
      'empty list': <Object?>[],
      'string': 'just text',
    };
    for (final e in shapes.entries) {
      test('bytes equal the old writer for ${e.key}', () {
        expect(joined(encodeJsonChunks(e.value)), utf8.encode(jsonEncode(e.value)));
      });
    }

    test('objects with toJson are encoded like jsonEncode does', () {
      final data = {'a': _Probe(1), 'b': _Probe(2)};
      expect(joined(encodeJsonChunks(data)), utf8.encode(jsonEncode(data)));
    });

    test('a 60,000-entry cache comes in pieces of at most 64 KB and reads back equal', () async {
      final cache = bigCache();
      final chunks = encodeJsonChunks(cache);
      expect(chunks.length, greaterThan(100));
      for (final c in chunks) {
        expect(c.length, lessThanOrEqualTo(chunkSize));
      }
      expect(joined(chunks), utf8.encode(jsonEncode(cache)));
      final file = File('${dir.path}/big.json');
      await writeChunks(file, chunks);
      expect(await readJsonFile(file), cache);
    });
  });

  group('AppStorage', () {
    late AppStorage storage;
    setUp(() async => storage = await AppStorage.at(Directory('${dir.path}/root')));

    test('writes the same bytes as the old writer, and reads them back', () async {
      final data = bigCache(2000);
      await storage.writeJson('smb_probe/x.json', data);
      final file = File(storage.pathOf('smb_probe/x.json'));
      expect(file.readAsBytesSync(), utf8.encode(jsonEncode(data)));
      expect(await storage.readJson('smb_probe/x.json'), data);
    });

    test('reads a file the old writer made', () async {
      final data = {'title': 'مسلسل', 'n': [1, 2.5, null, true]};
      File(storage.pathOf('old.json')).writeAsStringSync(jsonEncode(data));
      expect(await storage.readJson('old.json'), data);
    });

    test('a cut-off file reads as null', () async {
      final text = jsonEncode(bigCache(50));
      File(storage.pathOf('cut.json')).writeAsStringSync(text.substring(0, text.length ~/ 2));
      expect(await storage.readJson('cut.json'), isNull);
    });

    test('an empty file reads as null', () async {
      File(storage.pathOf('empty.json')).writeAsStringSync('');
      expect(await storage.readJson('empty.json'), isNull);
    });

    test('a change to the caller\'s map after writeJson still saves the snapshot', () async {
      final data = <String, Object?>{'a': 1, 'list': [1, 2]};
      final write = storage.writeJson('snap.json', data);
      data['a'] = 2;
      (data['list']! as List).add(3);
      data['b'] = 'later';
      await write;
      expect(await storage.readJson('snap.json'), {'a': 1, 'list': [1, 2]});
    });

    test('queued writes land in order', () async {
      final writes = [for (var i = 0; i < 5; i++) storage.writeJson('q.json', {'i': i})];
      await Future.wait(writes);
      expect(await storage.readJson('q.json'), {'i': 4});
      expect(dir.listSync(recursive: true).where((f) => f.path.endsWith('.tmp')), isEmpty);
    });
  });
}

class _Probe {
  _Probe(this.n);
  final int n;
  Map<String, Object?> toJson() => {'n': n, 'title': 'عنوان $n'};
}

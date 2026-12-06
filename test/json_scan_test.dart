import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nightingale_tv/data/json_scan.dart';
import 'package:nightingale_tv/library/library_index.dart';

import 'lineup_fixture.dart';

/// A saved index read an entry at a time (multi-server-memory D2) is the
/// index `fromJson(jsonDecode(…))` gives, and fails the same ways.
void main() {
  Uint8List bytes(String s) => utf8.encode(s);
  String saved(LibraryIndex index) => jsonEncode(index.toJson());

  LibraryIndex sample() {
    final j = FixtureLibrary.standard().copyWith(movies: {'Comedy': 3}).jellyfin();
    return LibraryIndex.fromJellyfinItems(seriesItems: j.series, episodeItems: j.episodes, movieItems: j.movies)
        .withRoots({'box': {j.episodes.first['Id']! as String}}, missing: {'gone'})
        .withYouTubeVideos([
      const MediaEntry(id: 's3~v"1', kind: MediaKind.youtubeVideo, title: 'Tab\there, "quoted", ünïcode ✓ 🎬', runtime: Duration(minutes: 3), seriesKey: 'yt:c'),
    ]);
  }

  test('the same index as fromJson on the fixtures, compact or pretty-printed', () {
    final index = sample();
    final json = index.toJson();
    for (final text in [jsonEncode(json), const JsonEncoder.withIndent('  ').convert(json), ' \n${jsonEncode(json)}\t\r\n']) {
      expect(saved(LibraryIndex.fromJsonBytes(bytes(text))), saved(LibraryIndex.fromJson(jsonDecode(text) as Map<String, Object?>)));
    }
  });

  test('empty arrays, missing optional keys, unknown keys and keys in any order', () {
    for (final text in [
      '{"fetchedAt":"2026-11-18T00:00:00.000Z","series":[],"episodes":[],"movies":[]}',
      '{"movies":[],"unknown":[1,2,{"a":[3]}],"episodes":[],"series":[],"fetchedAt":"2026-11-18T00:00:00.000","x":{"y":"]}"}}',
      '{"fetchedAt":"2026-11-18T00:00:00.000Z","series":[],"episodes":[],"movies":[],"roots":["a\\"b"],"missingRoots":[],"rootsByItem":{"e":["a\\"b"]}}',
    ]) {
      expect(saved(LibraryIndex.fromJsonBytes(bytes(text))), saved(LibraryIndex.fromJson(jsonDecode(text) as Map<String, Object?>)));
    }
  });

  test('corrupt JSON is a FormatException, as jsonDecode has it', () {
    for (final text in [
      '',
      '   ',
      '{"fetchedAt": "2026-11-18T00:00:00Z", "series": [',
      '{"series":[{"a":1}',
      '{"series":[1,]}',
      '{"series":[1] "x":2}',
      '{"a":1}}',
      '{"a":"unterminated}',
      '{"a":tru}',
    ]) {
      expect(() => jsonDecode(text), throwsFormatException, reason: text);
      expect(() => LibraryIndex.fromJsonBytes(bytes(text)), throwsFormatException, reason: text);
    }
  });

  test('valid JSON that isn\'t an object says what it is', () {
    for (final text in ['[1,2]', '5', '"x"', 'null']) {
      expect(() => LibraryIndex.fromJsonBytes(bytes(text)),
          throwsA(isA<NotAJsonObject>().having((e) => e.value.runtimeType, 'type', jsonDecode(text).runtimeType)));
    }
  });

  test('what fromJson rejects is rejected with its error', () {
    for (final text in ['{"series": 5}', '{"fetchedAt":"nope","series":[],"episodes":[],"movies":[]}', '{"fetchedAt":"2026-11-18T00:00:00Z","series":[5],"episodes":[],"movies":[]}']) {
      Object? expected;
      try {
        LibraryIndex.fromJson(jsonDecode(text) as Map<String, Object?>);
      } on Object catch (e) {
        expected = e;
      }
      expect(expected, isNotNull, reason: text);
      expect(() => LibraryIndex.fromJsonBytes(bytes(text)),
          throwsA(isA<IndexJsonRejected>().having((e) => e.error.runtimeType, 'error', expected.runtimeType)),
          reason: text);
    }
  });

  test('scanJsonObject hands over each array element and decodes the rest', () {
    final seen = <List<Object?>>[];
    final rest = scanJsonObject(bytes('{"a":[1,{"b":[2,"]"]},"c\\u0041"],"d":{"e":[3]},"f":"g","h":[]}'), (k, e) => seen.add([k, e]));
    expect(seen, [
      ['a', 1],
      ['a', {'b': [2, ']']}],
      ['a', 'cA'],
    ]);
    expect(rest, {'d': {'e': [3]}, 'f': 'g', 'h': const <Object?>[]});
  });
}

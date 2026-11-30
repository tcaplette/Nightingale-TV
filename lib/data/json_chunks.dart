import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// State files without a whole-file string or byte block (smb-probe-cache-memory
/// D1, D2): JSON is encoded straight to UTF-8 in pieces of [chunkSize] bytes,
/// written piece by piece, and read back by decoding the file's bytes as they
/// arrive. The bytes are the same as `utf8.encode(jsonEncode(data))`.
const chunkSize = 64 * 1024;

/// [data] as UTF-8 JSON, in pieces of at most [chunkSize] bytes, encoded now
/// (a snapshot: later changes to [data] aren't in it). Objects that aren't
/// JSON are encoded through their `toJson()`, one at a time.
List<Uint8List> encodeJsonChunks(Object? data) {
  final sink = _ChunkSink();
  JsonUtf8Encoder(null, null, chunkSize).startChunkedConversion(sink).add(data);
  return sink.chunks;
}

/// Writes [chunks] to [file] one after another, then flushes.
Future<void> writeChunks(File file, List<Uint8List> chunks) async {
  final out = await file.open(mode: FileMode.writeOnly);
  try {
    for (final c in chunks) {
      await out.writeFrom(c);
    }
    await out.flush();
  } finally {
    await out.close();
  }
}

/// [file]'s JSON, decoded from its bytes as they are read. Throws a
/// [FormatException] when it isn't JSON (an empty or cut-off file too).
Future<Object?> readJsonFile(File file) async {
  final values = await file.openRead().transform(utf8.decoder.fuse(json.decoder)).toList();
  if (values.isEmpty) throw const FormatException('Empty JSON file');
  return values.single;
}

/// Keeps each piece as it comes. The SDK's UTF-8 JSON writer never reuses
/// a piece's buffer, so a view is enough.
class _ChunkSink extends ByteConversionSink {
  final chunks = <Uint8List>[];

  @override
  void add(List<int> chunk) => chunks.add(chunk is Uint8List ? chunk : Uint8List.fromList(chunk));

  @override
  void addSlice(List<int> chunk, int start, int end, bool isLast) {
    if (end > start) {
      chunks.add(chunk is Uint8List ? Uint8List.sublistView(chunk, start, end) : Uint8List.fromList(chunk.sublist(start, end)));
    }
    if (isLast) close();
  }

  @override
  void close() {}
}

import 'dart:convert';
import 'dart:typed_data';

/// Reads a JSON object's arrays an element at a time (multi-server-memory
/// D2): a saved library index decoded whole is a map tree several times
/// the size of the index it becomes, and a merge reads every server's part.
///
/// [bytes] is a UTF-8 JSON object. Each element of an array that is one of
/// its values goes to [onElement] with its key, decoded on its own, and is
/// let go; every other value is decoded and returned by key. JSON's
/// structural characters are ASCII and never part of a multi-byte UTF-8
/// character, so the bytes are split without decoding them first.
///
/// Throws [FormatException] for anything `jsonDecode` refuses, and
/// [NotAJsonObject] (with the value) when the JSON is valid but isn't an
/// object.
Map<String, Object?> scanJsonObject(Uint8List bytes, void Function(String key, Object? element) onElement) =>
    _Scanner(bytes).object(onElement);

/// The JSON was valid but not an object.
class NotAJsonObject implements Exception {
  NotAJsonObject(this.value);
  final Object? value;
}

final _decoder = const Utf8Decoder().fuse(const JsonDecoder());

class _Scanner {
  _Scanner(this.bytes);

  final Uint8List bytes;
  var i = 0;

  static const _quote = 0x22, _backslash = 0x5c, _comma = 0x2c, _colon = 0x3a;
  static const _openBrace = 0x7b, _closeBrace = 0x7d, _openBracket = 0x5b, _closeBracket = 0x5d;

  Never _fail(String what) => throw FormatException(what, bytes, i);

  void _space() {
    while (i < bytes.length) {
      final b = bytes[i];
      if (b != 0x20 && b != 0x0a && b != 0x0d && b != 0x09) return;
      i++;
    }
  }

  void _expect(int b) {
    _space();
    if (i >= bytes.length || bytes[i] != b) _fail('Expected ${String.fromCharCode(b)}');
    i++;
  }

  Object? _decode(int start, int end) => _decoder.convert(Uint8List.sublistView(bytes, start, end));

  /// Past the string starting at [i] (its opening quote).
  void _string() {
    i++;
    while (i < bytes.length) {
      final b = bytes[i++];
      if (b == _backslash) {
        i++;
      } else if (b == _quote) {
        return;
      }
    }
    _fail('Unterminated string');
  }

  /// Past the value starting at [i]; checked when it's decoded.
  void _value() {
    _space();
    if (i >= bytes.length) _fail('Expected a value');
    final b = bytes[i];
    if (b == _quote) return _string();
    if (b == _openBrace || b == _openBracket) {
      var depth = 0;
      while (i < bytes.length) {
        final c = bytes[i];
        if (c == _quote) {
          _string();
          continue;
        }
        i++;
        if (c == _openBrace || c == _openBracket) {
          depth++;
        } else if (c == _closeBrace || c == _closeBracket) {
          if (--depth == 0) return;
        }
      }
      _fail('Unterminated value');
    }
    // A number, true, false or null.
    while (i < bytes.length) {
      final c = bytes[i];
      if (c == _comma || c == _closeBrace || c == _closeBracket || c == 0x20 || c == 0x0a || c == 0x0d || c == 0x09) break;
      i++;
    }
  }

  Map<String, Object?> object(void Function(String key, Object? element) onElement) {
    _space();
    if (i >= bytes.length || bytes[i] != _openBrace) {
      // Not an object: what it is, as jsonDecode has it (or its error).
      throw NotAJsonObject(_decoder.convert(bytes));
    }
    i++;
    final rest = <String, Object?>{};
    _space();
    if (i < bytes.length && bytes[i] == _closeBrace) {
      i++;
    } else {
      while (true) {
        _space();
        if (i >= bytes.length || bytes[i] != _quote) _fail('Expected a key');
        final keyStart = i;
        _string();
        final key = _decode(keyStart, i)! as String;
        _expect(_colon);
        _space();
        if (i < bytes.length && bytes[i] == _openBracket) {
          i++;
          _space();
          if (i < bytes.length && bytes[i] == _closeBracket) {
            i++;
            rest[key] = const <Object?>[];
          } else {
            rest.remove(key);
            while (true) {
              _space();
              final start = i;
              _value();
              onElement(key, _decode(start, i));
              _space();
              if (i >= bytes.length) _fail('Unterminated array');
              final c = bytes[i++];
              if (c == _closeBracket) break;
              if (c != _comma) _fail('Expected , or ]');
            }
          }
        } else {
          final start = i;
          _value();
          rest[key] = _decode(start, i);
        }
        _space();
        if (i >= bytes.length) _fail('Unterminated object');
        final c = bytes[i++];
        if (c == _closeBrace) break;
        if (c != _comma) _fail('Expected , or }');
      }
    }
    _space();
    if (i != bytes.length) _fail('Unexpected character');
    return rest;
  }
}

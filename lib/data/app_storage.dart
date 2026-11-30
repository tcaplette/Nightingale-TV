import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:path_provider/path_provider.dart';

import '../platform/platform_info.dart';
import 'json_chunks.dart';

/// Reads and writes the app's JSON state files and custom logos under
/// `~/.local/share/<app id>/`.
class AppStorage {
  AppStorage._(this.root, [Directory? logosDir, Directory? analysisDir])
      : logosDir = logosDir ?? Directory('${root.path}/logos'),
        analysisDir = analysisDir ?? Directory('${root.path}/analysis');

  final Directory root;

  /// Custom channel icons; shared by every profile.
  final Directory logosDir;

  /// Media analysis results, one file per Jellyfin server; shared by every
  /// profile.
  final Directory analysisDir;

  /// The app's data folder before it was renamed from Retro TV.
  static const legacyAppId = 'com.coffeehauslabs.retro_tv';

  static Future<AppStorage> open() async {
    final dir = await getApplicationSupportDirectory();
    await adoptLegacyData(Directory('${dir.parent.path}/$legacyAppId'), dir);
    final home = Platform.environment['HOME'];
    if (Platform.isLinux && home != null) {
      unawaited(removeUserCopies(home, Platform.resolvedExecutable));
    }
    final storage = AppStorage._(dir);
    await storage.logosDir.create(recursive: true);
    return storage;
  }

  /// Moves [legacy] (the data folder from before the rename) to [current],
  /// unless [current] already holds data. A rename, so nothing is copied or
  /// lost, and it only ever happens once.
  static Future<void> adoptLegacyData(Directory legacy, Directory current) async {
    if (!await legacy.exists()) return;
    if (await current.exists()) {
      if (!await current.list().isEmpty) return;
      await current.delete();
    }
    await legacy.rename(current.path);
  }

  /// The Linux package's install folder.
  static const packageDir = '/opt/nightingale-tv/';

  /// Deletes the copy of the app an older `tool/install.sh` put in [home],
  /// whose menu entry hides the package's one, when the app is running from
  /// the package ([executable] under [packageDir]). Only those three paths;
  /// never the data folder. Errors are ignored: start-up never fails here.
  static Future<void> removeUserCopies(String home, String executable) async {
    if (!executable.startsWith(packageDir)) return;
    const id = 'com.coffeehauslabs.nightingale_tv';
    final apps = '$home/.local/share/applications';
    final copies = <FileSystemEntity>[
      Directory('$home/.local/opt/nightingale-tv'),
      File('$apps/$id.desktop'),
      File('$home/.local/share/icons/hicolor/scalable/apps/$id.svg'),
    ];
    var removed = false;
    for (final copy in copies) {
      try {
        if (await copy.exists()) {
          await copy.delete(recursive: true);
          removed = true;
        }
      } on FileSystemException {
        // Left in place; the menu keeps working either way.
      }
    }
    if (!removed) return;
    try {
      await Process.run('update-desktop-database', [apps]);
    } on ProcessException {
      // Not installed; the menu notices the change on its own.
    }
  }

  /// Storage rooted at [dir] (a profile's folder, or a temp folder in
  /// tests), optionally keeping logos and analysis results somewhere else.
  static Future<AppStorage> at(Directory dir, {Directory? logosDir, Directory? analysisDir}) async {
    final storage = AppStorage._(dir, logosDir, analysisDir);
    await dir.create(recursive: true);
    await storage.logosDir.create(recursive: true);
    return storage;
  }

  /// Moves a state file from [from]'s folder into this one, if it exists.
  Future<void> adopt(AppStorage from, String name) async {
    final file = from._file(name);
    if (await file.exists()) await file.rename(_file(name).path);
  }

  /// Storage over [dir] as it is, creating nothing (reading a data folder
  /// for a backup).
  factory AppStorage.existing(Directory dir) => AppStorage._(dir);

  File _file(String name) => File('${root.path}/$name');

  /// Where state file [name] is, for reading it in another isolate (a
  /// saved library index, library-scan-anr D2).
  String pathOf(String name) => _file(name).path;

  /// A state file's JSON as saved, without parsing it into a model; null
  /// when it's missing or unreadable.
  Future<Object?> readRaw(String name) => readJson(name);

  Future<Object?> readJson(String name) async {
    final file = _file(name);
    if (!await file.exists()) return null;
    try {
      return await readJsonFile(file);
    } on FormatException {
      // A corrupt file is treated as missing rather than crashing startup.
      return null;
    }
  }

  /// Told of every write and delete of a state file, with the data written
  /// (null for a delete), unless it came from Account itself
  /// (2026-11-29-household-sync design D8): the engine turns them into changes to send.
  /// Set once, at start-up, when the household is signed in.
  static void Function(AppStorage storage, String name, Object? data)? onWritten;

  /// The last write queued for each file.
  final _writes = <String, Future<void>>{};

  /// Every storage's writes still under way, for [flushAll].
  static final _pending = <Future<void>>{};

  static void _track(Future<void> write) {
    _pending.add(write);
    write.whenComplete(() => _pending.remove(write)).ignore();
  }

  /// Waits for every write asked for so far, in every storage, and those
  /// queued meanwhile (quitting on a PC, where the process then ends).
  static Future<void> flushAll() async {
    while (_pending.isNotEmpty) {
      await Future.wait([for (final w in _pending.toList()) w.catchError((Object _) {})]);
    }
  }

  /// Whether any write is still under way (widget tests pump until none is).
  @visibleForTesting
  static bool get writesPending => _pending.isNotEmpty;

  static var _tmpCounter = 0;

  /// Writes atomically (temp file + rename) so a crash mid-write never leaves
  /// a truncated state file behind. Writes to the same file happen one after
  /// another, in the order they were asked for. [data] is encoded now, in
  /// small UTF-8 pieces (smb-probe-cache-memory D1), so the caller may change
  /// it while the write waits its turn. [fromSync]: written by Account,
  /// so [onWritten] isn't told (it would be sent back).
  Future<void> writeJson(String name, Object? data, {bool private = false, bool fromSync = false}) {
    final chunks = encodeJsonChunks(data);
    if (!fromSync) onWritten?.call(this, name, data);
    final previous = _writes[name] ?? Future<void>.value();
    final write = previous.catchError((Object _) {}).then((_) => _write(name, chunks, private));
    _writes[name] = write;
    _track(write);
    write.whenComplete(() {
      if (identical(_writes[name], write)) _writes.remove(name);
    }).ignore();
    return write;
  }

  /// Waits for every write asked for so far, and those queued meanwhile.
  Future<void> flush() async {
    while (_writes.isNotEmpty) {
      await Future.wait([for (final w in _writes.values) w.catchError((Object _) {})]);
    }
  }

  Future<void> _write(String name, List<Uint8List> chunks, bool private) async {
    final file = _file(name);
    // Files in a folder of their own (multi-server's library parts).
    if (name.contains('/')) await file.parent.create(recursive: true);
    final tmp = File('${file.path}.${pid}_${_tmpCounter++}.tmp');
    try {
      await writeChunks(tmp, chunks);
      // On Android the app's folder is already private to the app.
      if (private && !PlatformInfo.isAndroid) {
        await Process.run('chmod', ['600', tmp.path]);
      }
      await tmp.rename(file.path);
    } on Object {
      if (await tmp.exists()) await tmp.delete();
      rethrow;
    }
  }

  /// Deletes [name] after the writes to it asked for so far, in the same
  /// queue, so a write still under way can't bring it back. A file that
  /// isn't there is already deleted. [fromSync] as for [writeJson].
  Future<void> delete(String name, {bool fromSync = false}) {
    if (!fromSync) onWritten?.call(this, name, null);
    final previous = _writes[name] ?? Future<void>.value();
    final op = previous.catchError((Object _) {}).then((_) async {
      try {
        await _file(name).delete();
      } on PathNotFoundException {
        // Already gone.
      }
    });
    _writes[name] = op;
    _track(op);
    op.whenComplete(() {
      if (identical(_writes[name], op)) _writes.remove(name);
    }).ignore();
    return op;
  }
}

import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

import '../backup/backup_archive.dart';
import '../data/app_storage.dart';
import 'record_codec.dart';
import 'sync_api.dart';
import 'sync_schema.dart';
import 'sync_state.dart';

/// What a pull changed on this device, for the in-place reloads (design D8).
class SyncApplied {
  SyncApplied();

  /// `profiles.json` changed.
  bool profiles = false;

  /// Profiles deleted elsewhere.
  final deletedProfiles = <String>{};

  /// Each profile's files that changed.
  final files = <String, Set<String>>{};

  /// Custom logos changed.
  bool logos = false;

  bool get isEmpty => !profiles && deletedProfiles.isEmpty && files.isEmpty && !logos;

  void file(String pid, String name) => files.putIfAbsent(pid, () => {}).add(name);
}

/// Undo points for changes from other devices (design D15).
enum RemoteUndo { profileDeleted, lineupReset, channelsRemoved }

/// What the app does for the engine: reload what a pull changed, save undo
/// points, and sign out when the backend says so.
abstract class SyncHost {
  /// Reloads, in place, what a pull wrote (Household.applySyncedProfiles,
  /// AppState.reloadSynced).
  Future<void> applied(SyncApplied what);

  /// Saves an undo point before a change from another device; false when it
  /// couldn't be saved (the batch then waits for the next catch-up).
  Future<bool> saveUndoPoint(RemoteUndo why, {required String subject});

  /// The backend signed this device out (removed from Devices, the household
  /// deleted, or the sign-in turned down). The setup stays.
  void signedOut(SyncFailure why);
}

/// Where Account stands, for its screen.
enum SyncPhase { idle, sending, unreachable, full, waitingForUndo, needsUpdate, signedOut }

@immutable
class SyncStatus {
  const SyncStatus({this.phase = SyncPhase.idle, this.waiting = 0, this.syncedAt, this.full});

  final SyncPhase phase;

  /// Changes waiting to be sent.
  final int waiting;
  final DateTime? syncedAt;

  /// Which limit, while [phase] is full.
  final SyncFailure? full;

  @override
  bool operator ==(Object other) =>
      other is SyncStatus && other.phase == phase && other.waiting == waiting && other.syncedAt == syncedAt && other.full == full;

  @override
  int get hashCode => Object.hash(phase, waiting, syncedAt, full);
}

/// Account on this device (design D7, D8, D9, D15): turns the data
/// folder's writes into changes, sends them, pulls the household's changes
/// and writes them into the files, which stay the source of truth.
class SyncEngine {
  SyncEngine({
    required this.root,
    required this.api,
    required this.deviceId,
    required this.householdId,
    required this.host,
    DateTime Function()? clock,
    this.debounce = const Duration(seconds: 2),
  })  : _clock = clock ?? DateTime.now,
        state = SyncState(root),
        outbox = Outbox(root);

  final AppStorage root;
  final SyncApi api;
  final String deviceId;
  final String householdId;
  final SyncHost host;
  final DateTime Function() _clock;
  final Duration debounce;

  final SyncState state;
  final Outbox outbox;
  final status = ValueNotifier(const SyncStatus());

  /// Names of the household's devices, for "Undo changes from &lt;device&gt;".
  final _deviceNames = <String, String>{};

  static const _minBackoff = Duration(seconds: 5);
  static const _maxBackoff = Duration(minutes: 1);
  static const safetyPull = Duration(minutes: 5);
  static const touchEvery = Duration(minutes: 5);
  static const offsetEvery = Duration(minutes: 10);
  static const limitRetry = Duration(minutes: 30);

  bool _connected = false;

  /// A pulled batch is waiting for its undo point (D15).
  bool _waitingForUndo = false;
  bool _closed = false;
  Timer? _sendTimer, _pullTimer, _retryTimer;
  StreamSubscription<void>? _head;
  Duration _backoff = _minBackoff;
  DateTime? _touchedAt;
  final _dirty = <({String? pid, String name})>{};
  Future<void> _work = Future.value();

  Directory get _dir => root.root;
  String _profileDir(String pid) => '${_dir.path}/profiles/$pid';
  AppStorage _profileStorage(String pid) => AppStorage.existing(Directory(_profileDir(pid)));

  DateTime get _now => _clock().add(state.offset);

  Future<void> load() async {
    await state.load();
    if (state.householdId != householdId) state.clear(householdId: householdId);
    await outbox.load();
    _setStatus();
  }

  // ---- Watching writes (D8) ------------------------------------------------------

  /// [AppStorage.onWritten]: a write of a synced file queues its changes.
  void written(AppStorage storage, String name, Object? data) {
    if (_closed) return;
    final path = storage.root.path;
    if (path == _dir.path) {
      if (name != SyncSchema.profilesFile) return;
      _dirty.add((pid: null, name: name));
    } else {
      final prefix = '${_dir.path}/profiles/';
      if (!path.startsWith(prefix)) return;
      final pid = path.substring(prefix.length);
      if (pid.contains('/') || !SyncSchema.syncsProfileFile(name)) return;
      _dirty.add((pid: pid, name: name));
    }
    _schedule();
  }

  /// Sends after [debounce], only while connected: in the background or
  /// asleep the change waits, and the next connect sends it (D17).
  void _schedule() {
    if (!_connected) return;
    _sendTimer?.cancel();
    _sendTimer = Timer(debounce, () => unawaited(syncNow(pull: false)));
  }

  /// Whether any timer is armed (tests: nothing runs in the background).
  @visibleForTesting
  bool get hasTimers =>
      (_sendTimer?.isActive ?? false) || (_pullTimer?.isActive ?? false) || (_retryTimer?.isActive ?? false);

  /// Logos and picked Live TV files changed outside AppStorage.
  void filesChanged() {
    if (_closed) return;
    _dirty.add((pid: null, name: '*files'));
    _schedule();
  }

  /// Turns the dirty files into outbox changes. A file whose changes
  /// couldn't be collected (a file upload failed) stays dirty.
  Future<void> _collect() async {
    if (_dirty.isEmpty) return;
    final dirty = [..._dirty];
    _dirty.clear();
    try {
      await _collectDirty(dirty);
    } on Object {
      _dirty.addAll(dirty);
      await outbox.save();
      rethrow;
    }
  }

  Future<void> _collectDirty(List<({String? pid, String name})> dirty) async {
    final done = <String>{};
    for (final d in dirty) {
      final tag = '${d.pid}/${d.name}';
      if (!done.add(tag)) continue;
      if (d.name == '*files') {
        await _collectFiles();
        continue;
      }
      final pid = d.pid;
      if (pid == null) {
        final profiles = RecordCodec.profiles(await root.readRaw(SyncSchema.profilesFile));
        _diff(profiles, RecordCodec.profilesScope());
        // A profile deleted here takes everything it had with it, so nothing
        // of it is left on the backend.
        for (final id in state.records.keys.toList()) {
          final (:kind, :key) = splitRecordId(id);
          if (kind != SyncSchema.profile || profiles.containsKey(id) || state.records[id]!.hash == _deletedHash) continue;
          _deleteEverythingOf(key);
        }
        continue;
      }
      if (!await Directory(_profileDir(pid)).exists()) continue;
      final (records, scope) = await _encodeProfileFile(pid, d.name);
      if (scope != null) _diff(records, scope, deletes: d.name != SyncSchema.sessionFile && d.name != SyncSchema.signInHintFile && d.name != SyncSchema.serversFile);
    }
    await outbox.save();
  }

  Future<(Map<String, Object?>, RecordScope?)> _encodeProfileFile(String pid, String name) async {
    final s = _profileStorage(pid);
    switch (name) {
      case SyncSchema.settingsFile:
        return (RecordCodec.settings(pid, await s.readRaw(name)), RecordCodec.settingsScope(pid));
      case SyncSchema.channelsFile:
        return (RecordCodec.channels(pid, await s.readRaw(name)), RecordCodec.scopeOf(pid, SyncSchema.channel));
      case SyncSchema.blocksFile:
        return (RecordCodec.blocks(pid, await s.readRaw(name)), RecordCodec.scopeOf(pid, SyncSchema.block));
      case SyncSchema.liveSourcesFile:
        return (RecordCodec.liveSources(pid, await s.readRaw(name)), RecordCodec.scopeOf(pid, SyncSchema.liveSource));
      case SyncSchema.smbSharesFile:
        return (RecordCodec.smbShares(pid, await s.readRaw(name)), RecordCodec.scopeOf(pid, SyncSchema.smbShare));
      case SyncSchema.watchHistoryFile:
        return (RecordCodec.seen(pid, await s.readRaw(name)), RecordCodec.scopeOf(pid, SyncSchema.seen));
      case SyncSchema.serversFile || SyncSchema.sessionFile || SyncSchema.signInHintFile:
        return (
          RecordCodec.serverSet(pid,
              session: await s.readRaw(SyncSchema.sessionFile),
              hint: await s.readRaw(SyncSchema.signInHintFile),
              servers: await s.readRaw(SyncSchema.serversFile)),
          RecordCodec.serverSetScope(pid),
        );
    }
    if (name.startsWith('${SyncSchema.smbHistoryFolder}/')) {
      final file = name.substring(SyncSchema.smbHistoryFolder.length + 1);
      return (RecordCodec.smbPlay(pid, file, await s.readRaw(name), deviceId), RecordCodec.smbPlayScope(pid, file, deviceId));
    }
    return (const <String, Object?>{}, null);
  }

  /// Queues what changed between [records] (a file's whole encoding) and
  /// what was last synced in [scope]; with [deletes], items gone from the
  /// file are deleted.
  void _diff(Map<String, Object?> records, RecordScope scope, {bool deletes = true}) {
    for (final e in records.entries) {
      final (:kind, :key) = splitRecordId(e.key);
      final last = state.records[e.key];
      final data = _withExtra(kind, e.value, last);
      if (last != null && last.hash == hashOf(data)) {
        // Back to what was synced: nothing to send, and an older change
        // waiting for it is moot.
        outbox.remove(e.key);
        continue;
      }
      outbox.add(SyncChange(kind: kind, key: key, data: data, madeAt: _now));
    }
    if (!deletes) return;
    for (final id in state.records.keys) {
      if (records.containsKey(id) || !scope.any(id.startsWith)) continue;
      final (:kind, :key) = splitRecordId(id);
      if (state.records[id]!.hash == _deletedHash) continue;
      outbox.add(SyncChange(kind: kind, key: key, data: null, madeAt: _now));
    }
    // Changes waiting for items no longer in the file.
    for (final c in outbox.changes.toList()) {
      if (c.data != null && !records.containsKey(c.id) && scope.any(c.id.startsWith) && !state.records.containsKey(c.id)) {
        outbox.remove(c.id);
      }
    }
  }

  static final _deletedHash = hashOf(null);

  /// Deletion markers for every record of profile [pid].
  void _deleteEverythingOf(String pid) {
    for (final id in state.records.keys) {
      final (:kind, :key) = splitRecordId(id);
      if (kind == SyncSchema.profile || state.records[id]!.hash == _deletedHash) continue;
      final owned = key == pid || key.startsWith('$pid/') || (kind == SyncSchema.file && key.startsWith('live/$pid/'));
      if (owned) outbox.add(SyncChange(kind: kind, key: key, data: null, madeAt: _now));
    }
  }

  /// Compares the whole data folder with what was synced and sends the
  /// difference (after a restore, which replaces the files without writing
  /// them through AppStorage).
  Future<void> resyncAll() async {
    _dirty.add((pid: null, name: SyncSchema.profilesFile));
    for (final pid in await _profileIds()) {
      for (final name in SyncSchema.profileFiles) {
        _dirty.add((pid: pid, name: name));
      }
      final history = Directory('${_profileDir(pid)}/${SyncSchema.smbHistoryFolder}');
      if (await history.exists()) {
        await for (final f in history.list()) {
          _dirty.add((pid: pid, name: '${SyncSchema.smbHistoryFolder}/${f.uri.pathSegments.last}'));
        }
      }
    }
    _dirty.add((pid: null, name: '*files'));
    await syncNow();
  }

  /// [data] with the keys a newer version wrote, as last pulled (D10).
  static Object? _withExtra(String kind, Object? data, SyncedRecord? last) {
    if (last == null || last.extra.isEmpty || data is! Map<String, Object?> || !SyncSchema.keepsUnknownKeys(kind)) {
      return data;
    }
    return {...last.extra, ...data};
  }

  // ---- Files: logos and picked Live TV files (D12) ------------------------------

  final _shaCache = <String, (int, DateTime, String)>{};

  Future<String> _sha(File f) async {
    final st = await f.stat();
    final cached = _shaCache[f.path];
    if (cached != null && cached.$1 == st.size && cached.$2 == st.modified) return cached.$3;
    final sha = sha256.convert(await f.readAsBytes()).toString();
    _shaCache[f.path] = (st.size, st.modified, sha);
    return sha;
  }

  /// The household's files on this device: `logo/<name>` and
  /// `live/<pid>/<name>` (picked Live TV files of at most 5 MB).
  Future<Map<String, (File, Object?)>> _localFiles() async {
    final out = <String, (File, Object?)>{};
    final logos = Directory('${_dir.path}/logos');
    if (await logos.exists()) {
      await for (final f in logos.list()) {
        final name = f.uri.pathSegments.last;
        if (f is File && BackupArchive.logoName.hasMatch(name)) {
          out[recordId(SyncSchema.file, 'logo/$name')] = (f, {'sha256': await _sha(f), 'size': await f.length()});
        }
      }
    }
    for (final pid in await _profileIds()) {
      final live = Directory('${_profileDir(pid)}/live_files');
      if (!await live.exists()) continue;
      await for (final f in live.list()) {
        final name = f.uri.pathSegments.last;
        if (f is! File || !ProfileBackup.liveFileName.hasMatch(name)) continue;
        final size = await f.length();
        // Bigger files stay on each device; the others ask for them.
        if (size > SyncSchema.maxFileBytes) continue;
        out[recordId(SyncSchema.file, 'live/$pid/$name')] = (f, {'sha256': await _sha(f), 'size': size});
      }
    }
    return out;
  }

  Future<List<String>> _profileIds() async => [
        for (final p in RecordCodec.profiles(await root.readRaw(SyncSchema.profilesFile)).keys) splitRecordId(p).key,
      ];

  /// Queues file changes; the bytes go up first, so a file record never
  /// names a file the backend doesn't have.
  Future<void> _collectFiles() async {
    final local = await _localFiles();
    for (final e in local.entries) {
      final (file, data) = e.value;
      final last = state.records[e.key];
      if (last != null && last.hash == hashOf(data)) continue;
      final sha = (data! as Map)['sha256'] as String;
      await api.upload(await file.readAsBytes(), sha);
      final (:kind, :key) = splitRecordId(e.key);
      outbox.add(SyncChange(kind: kind, key: key, data: data, madeAt: _now));
    }
    for (final id in state.records.keys) {
      if (!id.startsWith('${SyncSchema.file}|') || local.containsKey(id) || state.records[id]!.hash == _deletedHash) continue;
      final (:kind, :key) = splitRecordId(id);
      // A big picked file is kept per device: not a delete.
      if (key.startsWith('live/') && await File(_fileTarget(key)).exists()) continue;
      outbox.add(SyncChange(kind: kind, key: key, data: null, madeAt: _now));
    }
  }

  String _fileTarget(String key) {
    if (key.startsWith('logo/')) return '${_dir.path}/logos/${key.substring(5)}';
    final parts = key.split('/');
    return '${_profileDir(parts[1])}/live_files/${parts.sublist(2).join('/')}';
  }

  // ---- Sending and pulling (D6, D7) -----------------------------------------------

  /// Sends what's waiting and, with [pull], catches up. Runs one at a time.
  Future<void> syncNow({bool pull = true}) {
    final next = _work.then((_) => _sync(pull: pull));
    _work = next.catchError((Object _) {});
    return next;
  }

  Future<void> _sync({required bool pull}) async {
    if (_closed) return;
    try {
      // Local work first: a change is kept even while the backend is away.
      await _collect();
      await _measureOffset();
      await _send();
      if (pull) await _pull();
      await _touch();
      _backoff = _minBackoff;
      // Closed while this sync ran (signed out, the profile closed): its
      // folder may be gone, and nothing more is written.
      if (_closed) return;
      state.syncedAt = _clock();
      await state.save();
      _setStatus();
    } on SyncException catch (e) {
      await _failed(e);
    }
  }

  Future<void> _measureOffset() async {
    final at = state.offsetAt;
    if (at != null && _clock().difference(at) < offsetEvery) return;
    final sent = _clock();
    final server = await api.now();
    final rtt = _clock().difference(sent);
    state.offset = server.add(rtt ~/ 2).difference(_clock());
    state.offsetAt = _clock();
  }

  Future<void> _send() async {
    while (!outbox.isEmpty) {
      _setStatus(sending: true);
      final batch = {for (final c in outbox.changes.take(500)) c.id: c};
      final r = await api.push(deviceId, batch.values.toList());
      for (final e in batch.entries) {
        if (r.applied.containsKey(e.key)) {
          final last = state.records[e.key];
          state.records[e.key] = SyncedRecord(hash: hashOf(e.value.data), createdAt: last?.createdAt, extra: last?.extra ?? const {});
        }
      }
      outbox.sent(batch);
      await outbox.save();
      await state.save();
    }
  }

  Future<void> _pull() async {
    var reset = false;
    final rows = <SyncRow>[];
    var since = state.cursor;
    for (;;) {
      final page = await api.pull(deviceId, since);
      if (page.reset) {
        // Away longer than deletion markers are kept: everything again, and
        // what isn't in it was deleted (D7).
        reset = true;
        rows.clear();
        since = 0;
        continue;
      }
      rows.addAll(page.rows);
      if (page.rows.isNotEmpty) since = page.rows.last.seq;
      if (!page.more || page.rows.isEmpty) break;
    }
    if (reset) {
      final live = {for (final r in rows) r.id};
      for (final id in state.records.keys) {
        if (live.contains(id) || state.records[id]!.hash == _deletedHash) continue;
        final (:kind, :key) = splitRecordId(id);
        rows.add(SyncRow(
            kind: kind, key: key, data: null, changedAt: _now, changedBy: '', createdAt: _now, seq: since));
      }
    }
    if (rows.isEmpty) {
      if (reset) state.cursor = since;
      return;
    }
    if (!await _undoBefore(rows)) {
      _waitingForUndo = true;
      return;
    }
    _waitingForUndo = false;
    await apply(rows);
    state.cursor = max(state.cursor, since);
    if (reset) state.cursor = since;
  }

  Future<void> _touch() async {
    final at = _touchedAt;
    if (at != null && _clock().difference(at) < touchEvery) return;
    await api.touch(deviceId);
    _touchedAt = _clock();
  }

  Future<void> _failed(SyncException e) async {
    switch (e.failure) {
      // Too many tries (Auth's 429, on a sign-in refresh) waits like an outage.
      case SyncFailure.unreachable || SyncFailure.badAnswer || SyncFailure.tooManyTries:
        _setStatus(unreachable: true);
        _retry(_backoff);
        _backoff = Duration(milliseconds: min(_backoff.inMilliseconds * 2, _maxBackoff.inMilliseconds));
      case SyncFailure.limitRecords || SyncFailure.limitFiles || SyncFailure.limitDevices:
        // The change stays waiting; tried again on the next change or later.
        _setStatus(full: e.failure);
        _retry(limitRetry);
      case SyncFailure.needsUpdate:
        _setStatus(needsUpdate: true);
      case SyncFailure.deviceRemoved || SyncFailure.signedOut:
        _setStatus(signedOut: true);
        await close();
        host.signedOut(e.failure);
    }
  }

  void _retry(Duration after) {
    _retryTimer?.cancel();
    if (!_connected || _closed) return;
    _retryTimer = Timer(after, () => unawaited(syncNow()));
  }

  /// The backoff the next failure waits (tests).
  @visibleForTesting
  Duration get backoff => _backoff;

  // ---- Undo points for changes from other devices (D15) --------------------------

  Future<bool> _undoBefore(List<SyncRow> rows) async {
    final profilesNow = {
      for (final p in (await root.readRaw(SyncSchema.profilesFile) as List? ?? const []).whereType<Map>()) '${p['id']}': '${p['name']}',
    };
    for (final r in rows) {
      if (r.kind == SyncSchema.profile && r.data == null && profilesNow.containsKey(r.key)) {
        return host.saveUndoPoint(RemoteUndo.profileDeleted, subject: profilesNow[r.key]!);
      }
    }
    for (final r in rows) {
      if (r.kind == SyncSchema.setting && r.key.endsWith('/${SyncSchema.lineupResetAt}')) {
        final pid = r.key.split('/').first;
        final local = await _profileStorage(pid).readRaw(SyncSchema.settingsFile);
        final mine = local is Map ? local[SyncSchema.lineupResetAt] : null;
        if (profilesNow.containsKey(pid) && r.data != null && r.data != mine) {
          return host.saveUndoPoint(RemoteUndo.lineupReset, subject: profilesNow[pid] ?? '');
        }
      }
    }
    final removed = <String, List<SyncRow>>{};
    for (final r in rows) {
      if (r.kind == SyncSchema.channel && r.data == null && state.records.containsKey(r.id)) {
        removed.putIfAbsent(r.key.split('/').first, () => []).add(r);
      }
    }
    for (final list in removed.values) {
      if (list.length > 5) {
        final by = list.last.changedBy;
        return host.saveUndoPoint(RemoteUndo.channelsRemoved, subject: _deviceNames[by] ?? '');
      }
    }
    return true;
  }

  /// Remembers the household's devices' names (Devices, and undo labels).
  void knowDevices(Iterable<SyncDevice> devices) {
    for (final d in devices) {
      _deviceNames[d.id] = d.name;
    }
  }

  // ---- Applying pulled rows (D8, D9) ----------------------------------------------

  /// Writes [rows] into the files and reloads what changed. Changes still
  /// waiting here win until they're sent (the backend then settles them).
  @visibleForTesting
  Future<void> apply(List<SyncRow> rows) async {
    final applied = SyncApplied();
    final byFile = <String, Map<String, Object?>>{};
    final profileOrder = <String>[];
    final fileRows = <SyncRow>[];
    for (final r in rows) {
      if (outbox.has(r.id)) continue;
      if (state.records[r.id]?.hash == hashOf(r.data) && r.changedBy == deviceId) {
        _remember(r);
        continue;
      }
      _remember(r);
      switch (r.kind) {
        case SyncSchema.profile:
          (byFile['profiles'] ??= {})[r.key] = r.data;
          if (r.data != null) profileOrder.add(r.key);
        case SyncSchema.setting || SyncSchema.pool || SyncSchema.group || SyncSchema.watch:
          (byFile['${r.key.split('/').first}/${SyncSchema.settingsFile}'] ??= {})[r.id] = r.data;
        case SyncSchema.channel:
          (byFile['${r.key.split('/').first}/${SyncSchema.channelsFile}'] ??= {})[r.id] = r.data;
        case SyncSchema.block:
          (byFile['${r.key.split('/').first}/${SyncSchema.blocksFile}'] ??= {})[r.id] = r.data;
        case SyncSchema.liveSource:
          (byFile['${r.key.split('/').first}/${SyncSchema.liveSourcesFile}'] ??= {})[r.id] = r.data;
        case SyncSchema.smbShare:
          (byFile['${r.key.split('/').first}/${SyncSchema.smbSharesFile}'] ??= {})[r.id] = r.data;
        case SyncSchema.seen:
          (byFile['${r.key.split('/').first}/${SyncSchema.watchHistoryFile}'] ??= {})[r.id] = r.data;
        case SyncSchema.serverSet:
          (byFile['${r.key}/${SyncSchema.serversFile}'] ??= {})[r.id] = r.data;
        case SyncSchema.smbPlay:
          final parts = r.key.split('/');
          if (parts.length != 3 || parts[2] == deviceId) continue;
          (byFile['${parts[0]}/${SyncSchema.smbHistoryFolder}/${parts[1]}'] ??= {})[parts[2]] = r.data;
        case SyncSchema.file:
          fileRows.add(r);
      }
    }
    // Files first: a channel arriving with its logo finds it there.
    for (final r in fileRows) {
      await _applyFile(r, applied);
    }
    if (byFile.remove('profiles') case final changes?) {
      final before = await root.readRaw(SyncSchema.profilesFile);
      await root.writeJson(SyncSchema.profilesFile, RecordCodec.applyProfiles(before, changes, order: profileOrder),
          fromSync: true);
      applied.profiles = true;
      for (final e in changes.entries) {
        if (e.value == null) applied.deletedProfiles.add(e.key);
      }
    }
    for (final e in byFile.entries) {
      final slash = e.key.indexOf('/');
      final pid = e.key.substring(0, slash), name = e.key.substring(slash + 1);
      if (applied.deletedProfiles.contains(pid)) continue;
      final s = AppStorage.existing(Directory(_profileDir(pid)));
      await Directory(_profileDir(pid)).create(recursive: true);
      final local = await s.readRaw(name);
      final Object? next = switch (name) {
        SyncSchema.settingsFile => RecordCodec.applySettings(pid, local, e.value),
        SyncSchema.channelsFile => RecordCodec.applyById(pid, SyncSchema.channel, local, e.value),
        SyncSchema.blocksFile => RecordCodec.applyById(pid, SyncSchema.block, local, e.value),
        SyncSchema.liveSourcesFile => RecordCodec.applyLiveSources(pid, local, e.value),
        SyncSchema.smbSharesFile => RecordCodec.applySmbShares(pid, local, e.value),
        SyncSchema.watchHistoryFile => RecordCodec.applySeen(local, e.value),
        SyncSchema.serversFile => RecordCodec.applyServers(local, e.value.values.firstOrNull as Map<String, Object?>?),
        _ => RecordCodec.applySmbPlay(local, e.value),
      };
      if (name == SyncSchema.serversFile) {
        await _applyMainServer(pid, s, e.value.values.firstOrNull);
        if (next == null) {
          await s.delete(name, fromSync: true);
        } else {
          await s.writeJson(name, next, private: true, fromSync: true);
        }
      } else {
        await s.writeJson(name, next, private: name == SyncSchema.liveSourcesFile, fromSync: true);
      }
      applied.file(pid, name);
    }
    await state.save();
    await _mergeRules(applied);
    if (!applied.isEmpty) await host.applied(applied);
  }

  /// A profile that has no sign-in on this device takes the synced main
  /// server as its sign-in hint, as after a restore.
  Future<void> _applyMainServer(String pid, AppStorage s, Object? synced) async {
    if (synced is! Map || synced['main'] is! Map) return;
    if (await s.readRaw(SyncSchema.sessionFile) != null) return;
    await s.writeJson(SyncSchema.signInHintFile, synced['main'], fromSync: true);
  }

  Future<void> _applyFile(SyncRow r, SyncApplied applied) async {
    final target = File(_fileTarget(r.key));
    if (r.data == null) {
      if (await target.exists()) await target.delete();
    } else {
      final sha = (r.data! as Map)['sha256'] as String;
      if (!await target.exists() || await _sha(target) != sha) {
        final bytes = await api.download(householdId, sha);
        await target.parent.create(recursive: true);
        final tmp = File('${target.path}.sync.tmp');
        await tmp.writeAsBytes(bytes, flush: true);
        await tmp.rename(target.path);
      }
    }
    if (r.key.startsWith('logo/')) {
      applied.logos = true;
    } else {
      applied.file(r.key.split('/')[1], SyncSchema.liveSourcesFile);
    }
  }

  void _remember(SyncRow r) {
    final data = r.data;
    final known = SyncSchema.knownKeys[r.kind];
    final extra = data is Map<String, Object?> && known != null && SyncSchema.keepsUnknownKeys(r.kind)
        ? {for (final e in data.entries) if (!known.contains(e.key)) e.key: e.value}
        : const <String, Object?>{};
    state.records[r.id] = SyncedRecord(hash: hashOf(data), createdAt: r.createdAt, extra: extra);
  }

  /// D9: after applying, every device moves the same channels and trims the
  /// same marks, as ordinary local changes (identical pushes are harmless).
  Future<void> _mergeRules(SyncApplied applied) async {
    for (final e in applied.files.entries) {
      final s = _profileStorage(e.key);
      if (e.value.contains(SyncSchema.channelsFile)) {
        final channels = await s.readRaw(SyncSchema.channelsFile);
        final fixed = uniqueNumbers(e.key, channels, state.records);
        if (fixed != null) {
          await s.writeJson(SyncSchema.channelsFile, fixed);
          written(s, SyncSchema.channelsFile, fixed);
        }
      }
      if (e.value.contains(SyncSchema.settingsFile)) {
        final settings = await s.readRaw(SyncSchema.settingsFile);
        final trimmed = trimMarks(settings);
        if (trimmed != null) await s.writeJson(SyncSchema.settingsFile, trimmed);
      }
    }
  }

  /// Channels sharing a number: the one first made on the backend (then the
  /// lower key) keeps it, the others move to the next free numbers. Null when
  /// no number is shared.
  static List<Object?>? uniqueNumbers(String pid, Object? channels, Map<String, SyncedRecord> records) {
    if (channels is! List) return null;
    final list = [for (final c in channels) c is Map<String, Object?> ? {...c} : c];
    final byNumber = <int, List<Map<String, Object?>>>{};
    for (final c in list.whereType<Map<String, Object?>>()) {
      if (c['number'] case final int n) byNumber.putIfAbsent(n, () => []).add(c);
    }
    if (byNumber.values.every((l) => l.length < 2)) return null;
    final taken = byNumber.keys.toSet();
    DateTime made(Map<String, Object?> c) =>
        records[recordId(SyncSchema.channel, '$pid/${c['id']}')]?.createdAt ?? DateTime.utc(9999);
    for (final n in (byNumber.keys.toList()..sort())) {
      final same = byNumber[n]!;
      if (same.length < 2) continue;
      same.sort((a, b) {
        final c = made(a).compareTo(made(b));
        return c != 0 ? c : '${a['id']}'.compareTo('${b['id']}');
      });
      for (final c in same.skip(1)) {
        var next = n + 1;
        while (taken.contains(next)) {
          next++;
        }
        taken.add(next);
        c['number'] = next;
      }
    }
    return list;
  }

  /// Continue watching's newest marks only (D9). Null when within the limit.
  static Map<String, Object?>? trimMarks(Object? settings) {
    if (settings is! Map<String, Object?>) return null;
    final marks = settings['onDemandHistory'];
    if (marks is! List || marks.length <= SyncSchema.watchMarks) return null;
    final sorted = [...marks.whereType<Map<String, Object?>>()]..sort((a, b) => '${b['at']}'.compareTo('${a['at']}'));
    return {...settings, 'onDemandHistory': sorted.take(SyncSchema.watchMarks).toList()};
  }

  // ---- Joining (D14) -----------------------------------------------------------------

  /// Every record of this device's household, as a first upload sends it.
  Future<Map<String, Object?>> snapshot() async {
    final out = <String, Object?>{};
    out.addAll(RecordCodec.profiles(await root.readRaw(SyncSchema.profilesFile)));
    for (final pid in await _profileIds()) {
      for (final name in SyncSchema.profileFiles) {
        if (name == SyncSchema.sessionFile || name == SyncSchema.signInHintFile) continue;
        out.addAll((await _encodeProfileFile(pid, name)).$1);
      }
      final history = Directory('${_profileDir(pid)}/${SyncSchema.smbHistoryFolder}');
      if (await history.exists()) {
        await for (final f in history.list()) {
          final name = '${SyncSchema.smbHistoryFolder}/${f.uri.pathSegments.last}';
          out.addAll((await _encodeProfileFile(pid, name)).$1);
        }
      }
    }
    for (final e in (await _localFiles()).entries) {
      final (file, data) = e.value;
      await api.upload(await file.readAsBytes(), (data! as Map)['sha256'] as String);
      out[e.key] = data;
    }
    return out;
  }

  /// The first upload: this device's whole household, every change stamped
  /// with one time. Returns that time.
  Future<DateTime> uploadAll() async {
    await _measureOffset();
    final at = _now;
    final all = await snapshot();
    outbox.clear();
    for (final e in all.entries) {
      final (:kind, :key) = splitRecordId(e.key);
      outbox.add(SyncChange(kind: kind, key: key, data: e.value, madeAt: at));
    }
    await outbox.save();
    await _send();
    return at;
  }

  /// Replace it with this TV's setup: everything up, then every other item
  /// of the household deleted, in one transaction (acct_replace).
  Future<void> replaceHousehold() async {
    final at = await uploadAll();
    final keep = [for (final id in state.records.keys) splitRecordId(id)];
    await api.replace(deviceId, keep, at);
    state.cursor = 0;
    await _pull();
    await state.save();
  }

  /// Use the household from your account: the whole household, written
  /// into the files (the caller reloads the household after).
  Future<void> takeHousehold() async {
    state.clear(householdId: householdId);
    outbox.clear();
    await outbox.save();
    final rows = <SyncRow>[];
    var since = 0;
    for (;;) {
      final page = await api.pull(deviceId, since);
      rows.addAll(page.rows);
      if (page.rows.isNotEmpty) since = page.rows.last.seq;
      if (!page.more || page.rows.isEmpty) break;
    }
    // This device's own profiles go: only the account's household is kept.
    final mine = await _profileIds();
    final incoming = {for (final r in rows) if (r.kind == SyncSchema.profile) r.key};
    await root.writeJson(SyncSchema.profilesFile, const <Object?>[], fromSync: true);
    for (final pid in mine) {
      if (incoming.contains(pid)) continue;
      final dir = Directory(_profileDir(pid));
      if (await dir.exists()) await dir.delete(recursive: true);
    }
    await apply(rows);
    state.cursor = since;
    await state.save();
  }

  // ---- Lifecycle (D17) -----------------------------------------------------------------

  /// Connects (opened, woken, back in front): catches up, then live updates
  /// and the 5-minute safety pull.
  Future<void> connect() async {
    if (_closed || _connected) return;
    _connected = true;
    _head = api.headChanges(householdId).listen((_) => unawaited(syncNow()));
    _pullTimer = Timer.periodic(safetyPull, (_) => unawaited(syncNow()));
    await syncNow();
  }

  /// Disconnects (paused, asleep): sends what's waiting for at most 5 s,
  /// then closes Realtime and every timer. Nothing more is sent until
  /// [connect].
  Future<void> disconnect({Duration flushFor = const Duration(seconds: 5)}) async {
    if (!_connected) return;
    _connected = false;
    _sendTimer?.cancel();
    _pullTimer?.cancel();
    _retryTimer?.cancel();
    await _head?.cancel();
    _head = null;
    try {
      await syncNow(pull: false).timeout(flushFor);
    } on TimeoutException {
      // Sent at the next connect.
    }
    await api.disconnect();
  }

  bool get connected => _connected;

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _connected = false;
    _sendTimer?.cancel();
    _pullTimer?.cancel();
    _retryTimer?.cancel();
    await _head?.cancel();
    _head = null;
  }

  void _setStatus({bool sending = false, bool unreachable = false, SyncFailure? full, bool waitingForUndo = false,
      bool needsUpdate = false, bool signedOut = false}) {
    final phase = signedOut
        ? SyncPhase.signedOut
        : needsUpdate
            ? SyncPhase.needsUpdate
            : full != null
                ? SyncPhase.full
                : unreachable
                    ? SyncPhase.unreachable
                    : waitingForUndo || _waitingForUndo
                        ? SyncPhase.waitingForUndo
                        : sending
                            ? SyncPhase.sending
                            : SyncPhase.idle;
    status.value = SyncStatus(phase: phase, waiting: outbox.length, syncedAt: state.syncedAt, full: full);
  }
}

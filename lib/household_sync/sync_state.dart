import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../data/app_storage.dart';
import 'backend.dart';
import 'sync_api.dart';

/// A record as last synced: the hash of its data, when it was first made on
/// the backend, and the keys of its last remote data this version doesn't
/// know (household-sync design D8, D10).
class SyncedRecord {
  const SyncedRecord({required this.hash, this.createdAt, this.extra = const {}});

  final String hash;
  final DateTime? createdAt;
  final Map<String, Object?> extra;

  Map<String, Object?> toJson() => {
        'h': hash,
        if (createdAt != null) 'c': createdAt!.toUtc().toIso8601String(),
        if (extra.isNotEmpty) 'x': extra,
      };

  static SyncedRecord? fromJson(Object? j) {
    if (j is! Map || j['h'] is! String) return null;
    return SyncedRecord(
      hash: j['h'] as String,
      createdAt: DateTime.tryParse('${j['c']}'),
      extra: j['x'] is Map ? Map<String, Object?>.from(j['x'] as Map) : const {},
    );
  }
}

/// The hash a record's data is compared by: canonical JSON (sorted keys), so
/// the same data always hashes the same.
String hashOf(Object? data) => sha256.convert(utf8.encode(jsonEncode(canonicalJson(data)))).toString();

Object? canonicalJson(Object? j) => switch (j) {
      final Map<dynamic, dynamic> m => {for (final k in (m.keys.map((k) => '$k').toList()..sort())) k: canonicalJson(m[k])},
      final List<dynamic> l => [for (final x in l) canonicalJson(x)],
      _ => j,
    };

/// What this device last synced (`household_sync/state.json`): the pull
/// cursor, each record's hash, and the clock offset.
class SyncState {
  SyncState(this.storage);

  static const file = '${HouseholdBackend.folder}/state.json';

  final AppStorage storage;

  /// The highest seq pulled; 0 before the first fetch.
  int cursor = 0;

  /// The backend's clock minus this device's (design D6).
  Duration offset = Duration.zero;
  DateTime? offsetAt;

  /// When the last sync finished.
  DateTime? syncedAt;

  /// The household this state belongs to; another one starts from nothing.
  String householdId = '';

  final records = <String, SyncedRecord>{};

  Future<void> load() async {
    final j = await storage.readJson(file);
    if (j is! Map) return;
    cursor = (j['cursor'] as num?)?.toInt() ?? 0;
    offset = Duration(milliseconds: (j['offsetMs'] as num?)?.toInt() ?? 0);
    offsetAt = DateTime.tryParse('${j['offsetAt']}');
    syncedAt = DateTime.tryParse('${j['syncedAt']}');
    householdId = j['householdId'] as String? ?? '';
    records.clear();
    for (final e in ((j['records'] as Map?) ?? const {}).entries) {
      if (SyncedRecord.fromJson(e.value) case final r?) records['${e.key}'] = r;
    }
  }

  Future<void> save() => storage.writeJson(
      file,
      {
        'cursor': cursor,
        'offsetMs': offset.inMilliseconds,
        if (offsetAt != null) 'offsetAt': offsetAt!.toUtc().toIso8601String(),
        if (syncedAt != null) 'syncedAt': syncedAt!.toUtc().toIso8601String(),
        'householdId': householdId,
        'records': {for (final e in records.entries) e.key: e.value.toJson()},
      },
      fromSync: true);

  /// Starts again from nothing (a reset, or another household).
  void clear({String householdId = ''}) {
    cursor = 0;
    records.clear();
    this.householdId = householdId;
  }

  Future<void> delete() async {
    clear();
    await storage.delete(file, fromSync: true);
  }
}

/// Changes made on this device and not yet sent (`household_sync/outbox.json`),
/// kept across restarts. A later change to the same item replaces the earlier
/// one: only the newest is sent.
class Outbox {
  Outbox(this.storage);

  static const file = '${HouseholdBackend.folder}/outbox.json';

  final AppStorage storage;
  final _changes = <String, SyncChange>{};

  int get length => _changes.length;
  bool get isEmpty => _changes.isEmpty;
  Iterable<SyncChange> get changes => _changes.values;
  bool has(String id) => _changes.containsKey(id);
  SyncChange? operator [](String id) => _changes[id];

  Future<void> load() async {
    final j = await storage.readJson(file);
    _changes.clear();
    for (final c in (j is Map ? j['changes'] as List? ?? const [] : const [])) {
      if (SyncChange.fromJson(c) case final change?) _changes[change.id] = change;
    }
  }

  void add(SyncChange c) {
    _changes.remove(c.id);
    _changes[c.id] = c;
  }

  /// Removes [ids], when what was sent is still what's waiting.
  void sent(Map<String, SyncChange> ids) {
    for (final e in ids.entries) {
      if (identical(_changes[e.key], e.value)) _changes.remove(e.key);
    }
  }

  void remove(String id) => _changes.remove(id);

  void clear() => _changes.clear();

  Future<void> save() =>
      storage.writeJson(file, {'changes': [for (final c in _changes.values) c.toJson()]}, fromSync: true);

  Future<void> delete() async {
    _changes.clear();
    await storage.delete(file, fromSync: true);
  }
}

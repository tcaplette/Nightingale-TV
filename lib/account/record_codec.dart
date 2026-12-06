import '../backup/backup_archive.dart';
import 'sync_schema.dart';

/// A record's id: its kind and key.
String recordId(String kind, String key) => '$kind|$key';

({String kind, String key}) splitRecordId(String id) {
  final i = id.indexOf('|');
  return (kind: id.substring(0, i), key: id.substring(i + 1));
}

/// Which records a file holds: the ids it owns start with one of [prefixes]
/// (a record missing from a new encoding of the file was deleted).
typedef RecordScope = List<String>;

/// The single source of what syncs (2026-11-29-household-sync design D5): the household's
/// JSON files as records, and records back into the files. It reuses the
/// backup's strip functions ([ProfileBackup.hintFrom], [ProfileBackup.serversFrom],
/// [BackupArchive.withoutYouTubeData]), so what never syncs can't drift from what
/// a backup never holds.
abstract final class RecordCodec {
  // ---- Scopes --------------------------------------------------------------

  static RecordScope profilesScope() => [recordId(SyncSchema.profile, '')];

  static RecordScope settingsScope(String pid) => [
        for (final k in [SyncSchema.setting, SyncSchema.pool, SyncSchema.group, SyncSchema.watch]) recordId(k, '$pid/'),
      ];

  static RecordScope scopeOf(String pid, String kind) => [recordId(kind, '$pid/')];

  static RecordScope serverSetScope(String pid) => [recordId(SyncSchema.serverSet, pid)];

  // ---- Encoding --------------------------------------------------------------

  /// `profiles.json`: one record per profile, without its rescan flag (which
  /// is this device's library state).
  static Map<String, Object?> profiles(Object? json) => {
        for (final p in _objects(json))
          if (p['id'] case final String id) recordId(SyncSchema.profile, id): {...p}..remove('needsRescan'),
      };

  /// `settings.json`: every synced setting (one record each, split ones by
  /// field), the pools, the groups and Continue watching's marks.
  static Map<String, Object?> settings(String pid, Object? json) {
    if (json is! Map<String, Object?>) return const {};
    final out = <String, Object?>{};
    for (final e in json.entries) {
      if (SyncSchema.settingsNotSynced.contains(e.key)) continue;
      final value = e.value;
      if (SyncSchema.splitSettings.contains(e.key) && value is Map<String, Object?>) {
        for (final f in value.entries) {
          out[recordId(SyncSchema.setting, '$pid/${e.key}.${f.key}')] = f.value;
        }
      } else {
        out[recordId(SyncSchema.setting, '$pid/${e.key}')] = value;
      }
    }
    for (final p in _objects(json['commercialPools'])) {
      if (p['id'] case final String id) out[recordId(SyncSchema.pool, '$pid/$id')] = p;
    }
    for (final g in _objects(json['groups'])) {
      if (g['id'] case final String id) out[recordId(SyncSchema.group, '$pid/$id')] = g;
    }
    for (final m in _objects(json['onDemandHistory'])) {
      if (m['id'] case final String id) out[recordId(SyncSchema.watch, '$pid/$id')] = m;
    }
    return out;
  }

  /// `channels.json`: each channel as a backup keeps it (a YouTube channel
  /// without its videos).
  static Map<String, Object?> channels(String pid, Object? json) => {
        for (final c in _objects(json))
          if (c['id'] case final String id)
            recordId(SyncSchema.channel, '$pid/$id'): BackupArchive.withoutYouTubeData(c),
      };

  static Map<String, Object?> blocks(String pid, Object? json) => _byId(SyncSchema.block, pid, json);

  static Map<String, Object?> liveSources(String pid, Object? json) =>
      _byId(SyncSchema.liveSource, pid, json is Map ? json['sources'] : null);

  /// `smb_shares.json`: each share's folders and history settings, by its
  /// server id; never a password (they're in the secret store, not here).
  static Map<String, Object?> smbShares(String pid, Object? json) => {
        if (json is Map<String, Object?>)
          for (final e in ((json['shares'] as Map?) ?? const {}).entries)
            if (e.value is Map) recordId(SyncSchema.smbShare, '$pid/${e.key}'): e.value,
      };

  /// The profile's servers as a backup keeps them: the main server's sign-in
  /// hint and the added servers' hints (multi-server), never a token.
  static Map<String, Object?> serverSet(String pid, {Object? session, Object? hint, Object? servers}) {
    final main = ProfileBackup.hintFrom(session) ?? ProfileBackup.hintFrom(hint);
    final added = ProfileBackup.serversFrom(servers);
    if (main == null && added == null) return const {};
    return {
      recordId(SyncSchema.serverSet, pid): {'main': ?main, 'servers': ?added},
    };
  }

  /// `watch_history.json` (lineup-rewrite D8): one record per watched
  /// program, `<pid>/<item id>` → `{at, show}`.
  static Map<String, Object?> seen(String pid, Object? json) {
    final seen = json is Map ? json['seen'] : null;
    if (seen is! Map) return const {};
    return {
      for (final MapEntry(:key, :value) in seen.entries)
        if (value is Map && value['at'] is String) recordId(SyncSchema.seen, '$pid/$key'): {...value},
    };
  }

  /// `watch_history.json` with [changes] (record id → data, null to delete):
  /// a program keeps the newer of the two times; a delete (pruned on the
  /// other device) removes it.
  static Map<String, Object?> applySeen(Object? local, Map<String, Object?> changes) {
    final seen = {...((local is Map ? local['seen'] : null) as Map? ?? const {}).cast<String, Object?>()};
    for (final e in changes.entries) {
      final key = splitRecordId(e.key).key;
      final id = key.substring(key.indexOf('/') + 1);
      final incoming = e.value;
      if (incoming is! Map) {
        seen.remove(id);
        continue;
      }
      final mine = seen[id];
      final newer = mine is! Map || '${incoming['at']}'.compareTo('${mine['at']}') > 0;
      if (newer) seen[id] = {...incoming};
    }
    return {'seen': seen};
  }

  /// A share's history file (`smb_history/<name>`): this device's own
  /// viewings, only when the history stays on the device (a read-only share,
  /// or Keep history on this device): history on a writable share is shared
  /// through the share already (design D9).
  static Map<String, Object?> smbPlay(String pid, String fileName, Object? json, String deviceId) {
    if (json is! Map<String, Object?> || !ProfileBackup.smbHistoryName.hasMatch(fileName)) return const {};
    if (json['place'] != 'device' && json['place'] != 'readOnly') return const {};
    final mine = json['mine'];
    if (mine is! Map || mine.isEmpty) return const {};
    return {recordId(SyncSchema.smbPlay, '$pid/$fileName/$deviceId'): {'mine': mine}};
  }

  static RecordScope smbPlayScope(String pid, String fileName, String deviceId) =>
      [recordId(SyncSchema.smbPlay, '$pid/$fileName/$deviceId')];

  // ---- Applying ----------------------------------------------------------------

  /// `profiles.json` with [changes] (record key → data, null to delete):
  /// kept profiles in their order, new ones after them in [order] (their
  /// first sync, so every device lists them the same).
  static List<Object?> applyProfiles(Object? local, Map<String, Object?> changes, {List<String> order = const []}) =>
      _applyList(_objects(local), changes, (p) => p['id'] as String?, (key) => key, order: order,
          keepLocal: (old, incoming) => {...incoming, if (old['needsRescan'] == true) 'needsRescan': true});

  /// `settings.json` with [changes] (record id → data, null to delete) of
  /// its settings, pools, groups and marks. Per-device settings stay.
  static Map<String, Object?> applySettings(String pid, Object? local, Map<String, Object?> changes) {
    final out = local is Map<String, Object?> ? {...local} : <String, Object?>{};
    final pools = <String, Object?>{}, groups = <String, Object?>{}, marks = <String, Object?>{};
    for (final e in changes.entries) {
      final (:kind, :key) = splitRecordId(e.key);
      if (!key.startsWith('$pid/')) continue;
      final rest = key.substring(pid.length + 1);
      switch (kind) {
        case SyncSchema.setting:
          final dot = rest.indexOf('.');
          if (dot > 0 && SyncSchema.splitSettings.contains(rest.substring(0, dot))) {
            final name = rest.substring(0, dot), field = rest.substring(dot + 1);
            final map = out[name] is Map<String, Object?> ? {...out[name] as Map<String, Object?>} : <String, Object?>{};
            if (e.value == null) {
              map.remove(field);
            } else {
              map[field] = e.value;
            }
            out[name] = map;
          } else if (!SyncSchema.settingsNotSynced.contains(rest)) {
            if (e.value == null) {
              out.remove(rest);
            } else {
              out[rest] = e.value;
            }
          }
        case SyncSchema.pool:
          pools[rest] = e.value;
        case SyncSchema.group:
          groups[rest] = e.value;
        case SyncSchema.watch:
          marks[rest] = e.value;
      }
    }
    if (pools.isNotEmpty) out['commercialPools'] = _applyList(_objects(out['commercialPools']), pools, _id, (k) => k);
    if (groups.isNotEmpty) out['groups'] = _applyList(_objects(out['groups']), groups, _id, (k) => k);
    if (marks.isNotEmpty) {
      // Newest first, as Continue watching lists them.
      final merged = _applyList(_objects(out['onDemandHistory']), marks, _id, (k) => k).cast<Map<String, Object?>>()
        ..sort((a, b) => '${b['at']}'.compareTo('${a['at']}'));
      out['onDemandHistory'] = merged;
    }
    return out;
  }

  /// A list file (channels, blocks) of profile [pid] with [changes].
  static List<Object?> applyById(String pid, String kind, Object? local, Map<String, Object?> changes) =>
      _applyList(_objects(local), _keysUnder(pid, kind, changes), _id, (k) => k);

  /// `live_sources.json` with [changes]; anything else in the file stays.
  static Map<String, Object?> applyLiveSources(String pid, Object? local, Map<String, Object?> changes) {
    final out = local is Map<String, Object?> ? {...local} : <String, Object?>{};
    out['sources'] = _applyList(_objects(out['sources']), _keysUnder(pid, SyncSchema.liveSource, changes), _id, (k) => k);
    return out;
  }

  /// `smb_shares.json` with [changes]; this device's own entries (its history
  /// file id) stay.
  static Map<String, Object?> applySmbShares(String pid, Object? local, Map<String, Object?> changes) {
    final out = local is Map<String, Object?> ? {...local} : <String, Object?>{};
    final shares = {...((out['shares'] as Map?) ?? const {}).cast<String, Object?>()};
    for (final e in _keysUnder(pid, SyncSchema.smbShare, changes).entries) {
      if (e.value == null) {
        shares.remove(e.key);
      } else {
        shares[e.key] = e.value;
      }
    }
    out['shares'] = shares;
    return out;
  }

  /// `servers.json` with a synced server set (D5): servers this device signed
  /// in to keep their sign-in; new ones arrive as hints that ask for sign-in,
  /// as after a restore; removed ones go. Null when the profile has no added
  /// servers any more.
  static Map<String, Object?>? applyServers(Object? local, Map<String, Object?>? synced) {
    final remote = synced?['servers'];
    if (remote is! Map<String, Object?>) return null;
    final localServers = {
      for (final s in _objects(local is Map ? local['servers'] : null))
        if (s['key'] case final String key) key: s,
    };
    final servers = <Object?>[];
    for (final hint in _objects(remote['servers'])) {
      final key = hint['key'];
      if (key is! String) continue;
      final mine = localServers[key];
      final mineHint = ProfileBackup.hintFrom(mine?['session']) ?? ProfileBackup.hintFrom(mine?['hint']);
      if (mine != null && mineHint?['serverId'] == hint['serverId'] && mineHint?['serverUrl'] == hint['serverUrl']) {
        // Signed in here already: keep this device's sign-in, take the
        // quality limit the household set.
        servers.add({...mine}
          ..remove('qualityLimit')
          ..addAll({if (hint['qualityLimit'] != null) 'qualityLimit': hint['qualityLimit']}));
      } else {
        final h = {...hint}..remove('key')..remove('qualityLimit');
        servers.add({'key': key, 'hint': h, if (hint['qualityLimit'] != null) 'qualityLimit': hint['qualityLimit']});
      }
    }
    return {
      ...(local is Map<String, Object?> ? local : const <String, Object?>{}),
      'servers': servers,
      'order': remote['order'],
      if (remote['nextKey'] != null) 'nextKey': remote['nextKey'],
      if (remote['mainQualityLimit'] != null) 'mainQualityLimit': remote['mainQualityLimit'],
    };
  }

  /// A share's history file with other synced devices' viewings ([device] →
  /// their own entries, null when a device's record was deleted). This
  /// device's own entries and what it read from the share stay.
  static Map<String, Object?> applySmbPlay(Object? local, Map<String, Object?> changes) {
    final out = local is Map<String, Object?> ? {...local} : <String, Object?>{};
    final household = {...((out['household'] as Map?) ?? const {}).cast<String, Object?>()};
    for (final e in changes.entries) {
      final mine = e.value is Map ? (e.value as Map)['mine'] : null;
      if (mine is Map) {
        household[e.key] = mine;
      } else {
        household.remove(e.key);
      }
    }
    out['household'] = household;
    return out;
  }

  // ---- Helpers -----------------------------------------------------------------

  static Iterable<Map<String, Object?>> _objects(Object? json) =>
      json is List ? json.whereType<Map<String, Object?>>() : const [];

  static String? _id(Map<String, Object?> m) => m['id'] as String?;

  static Map<String, Object?> _byId(String kind, String pid, Object? list) => {
        for (final x in _objects(list))
          if (x['id'] case final String id) recordId(kind, '$pid/$id'): x,
      };

  /// [changes] of [kind] under profile [pid], by the item's own id.
  static Map<String, Object?> _keysUnder(String pid, String kind, Map<String, Object?> changes) => {
        for (final e in changes.entries)
          if (e.key.startsWith(recordId(kind, '$pid/'))) e.key.substring(recordId(kind, '$pid/').length): e.value,
      };

  /// [local] with [changes] (item key → data, null to delete): kept items in
  /// their order, new ones after them, in [order] then key order.
  static List<Object?> _applyList(Iterable<Map<String, Object?>> local, Map<String, Object?> changes,
      String? Function(Map<String, Object?>) idOf, String Function(String key) keyToId,
      {List<String> order = const [],
      Map<String, Object?> Function(Map<String, Object?> old, Map<String, Object?> incoming)? keepLocal}) {
    final byId = {for (final e in changes.entries) keyToId(e.key): e.value};
    final out = <Object?>[];
    final seen = <String>{};
    for (final item in local) {
      final id = idOf(item);
      if (id == null || !byId.containsKey(id)) {
        out.add(item);
      } else if (byId[id] case final Map<String, Object?> incoming) {
        out.add(keepLocal?.call(item, incoming) ?? incoming);
      }
      if (id != null) seen.add(id);
    }
    final added = [
      for (final e in byId.entries)
        if (!seen.contains(e.key) && e.value is Map<String, Object?>) e,
    ]..sort((a, b) {
        final ia = order.indexOf(a.key), ib = order.indexOf(b.key);
        if (ia != ib) return (ia < 0 ? 1 << 30 : ia).compareTo(ib < 0 ? 1 << 30 : ib);
        return a.key.compareTo(b.key);
      });
    out.addAll([for (final e in added) e.value]);
    return out;
  }
}

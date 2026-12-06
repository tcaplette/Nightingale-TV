import '../data/app_storage.dart';
import 'library_index.dart';

/// When a program was watched on a device, and its show (episodes).
typedef Seen = ({DateTime at, String? show});

/// What a profile watched on its devices (lineup-rewrite D7): each episode
/// or movie played past 90%, and when, kept in `watch_history.json` (the
/// newest [maxEntries]) and shared with the household's other devices as
/// `seen` records (D8). It's recorded whatever "Update watch status" is, and
/// never sent to a media server. Server and share dates are on the library's
/// entries ([MediaEntry.lastPlayed]).
class WatchHistory {
  WatchHistory(this._storage);

  static const fileName = 'watch_history.json';

  /// The newest this many are kept.
  static const maxEntries = 20000;

  final AppStorage _storage;
  final _seen = <String, Seen>{};

  /// Clear watch history (D7), a synced setting: entries at or before it
  /// don't count, whichever device recorded them, and are pruned.
  DateTime? clearedAt;

  int get length => _seen.length;

  /// Every entry, by item id.
  Map<String, Seen> get entries => Map.unmodifiable(_seen);

  Future<void> load() async {
    _seen
      ..clear()
      ..addAll(decode(await _storage.readJson(fileName)));
  }

  Future<void> save() => _storage.writeJson(fileName, encode(_seen));

  /// `{"seen": {"<item id>": {"at": "<UTC time>", "show": "<show key>"}}}`.
  static Map<String, Object?> encode(Map<String, Seen> seen) => {
        'seen': {
          for (final MapEntry(key: id, value: s) in seen.entries)
            id: {'at': s.at.toUtc().toIso8601String(), 'show': ?s.show},
        },
      };

  static Map<String, Seen> decode(Object? json) => {
        if (json is Map && json['seen'] is Map)
          for (final MapEntry(:key, :value) in (json['seen'] as Map).entries) '$key': ?seenFrom(value),
      };

  /// One entry's JSON (also a `seen` record's data), or null when it isn't
  /// one.
  static Seen? seenFrom(Object? json) => switch (json) {
        {'at': final String at} when DateTime.tryParse(at) != null => (
            at: DateTime.parse(at).toUtc(),
            show: json['show'] is String ? json['show'] as String : null,
          ),
        _ => null,
      };

  /// [item] (an episode or movie, by its library id) was watched at [at].
  /// Returns whether that's new: a later time than this device knew.
  bool record(MediaEntry item, DateTime at) {
    final utc = at.toUtc();
    if (clearedAt case final cleared? when !utc.isAfter(cleared)) return false;
    final before = _seen[item.id];
    if (before != null && !utc.isAfter(before.at)) return false;
    _seen[item.id] = (at: utc, show: item.seriesKey);
    _cap();
    return true;
  }

  /// When this profile's devices last watched [id]; null when they haven't
  /// since Clear watch history.
  DateTime? at(String id) {
    final s = _seen[id];
    if (s == null) return null;
    if (clearedAt case final cleared? when !s.at.isAfter(cleared)) return null;
    return s.at;
  }

  /// Drops what Clear watch history removed, and what's past the newest
  /// [maxEntries]. Returns whether anything went.
  bool prune() {
    final before = _seen.length;
    if (clearedAt case final cleared?) _seen.removeWhere((_, s) => !s.at.isAfter(cleared));
    _cap();
    return _seen.length != before;
  }

  void _cap() {
    if (_seen.length <= maxEntries) return;
    final newest = (_seen.entries.toList()..sort((a, b) => b.value.at.compareTo(a.value.at))).take(maxEntries).toList();
    _seen
      ..clear()
      ..addEntries(newest);
  }
}

/// When [item] was last watched: the newest of this profile's devices'
/// record and its server or share's last-played date (lineup-rewrite D7).
DateTime? lastWatched(WatchHistory history, MediaEntry item) {
  final device = history.at(item.id);
  final server = item.lastPlayed?.toUtc();
  if (device == null) return server;
  if (server == null) return device;
  return device.isAfter(server) ? device : server;
}

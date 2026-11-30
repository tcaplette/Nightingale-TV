import 'dart:typed_data';

/// Why a Account call failed (2026-11-29-household-sync design D7, D11).
enum SyncFailure {
  /// The backend couldn't be reached; changes wait on the device.
  unreachable,

  /// This device was removed from Devices, or the household was deleted:
  /// it signs out and keeps its setup.
  deviceRemoved,

  /// The household's channels and settings are full.
  limitRecords,

  /// The household's logos and files are full (or a file is over 5 MB).
  limitFiles,

  /// The household has 10 devices.
  limitDevices,

  /// The sign-in was turned down (a refused refresh): signed out.
  signedOut,

  /// The backend's schema is older than this app needs.
  needsUpdate,

  /// The backend answered something this app doesn't understand.
  badAnswer,

  /// Too many sign-in codes or tries for now (Auth's HTTP 429).
  tooManyTries,
}

class SyncException implements Exception {
  const SyncException(this.failure, [this.detail]);

  final SyncFailure failure;
  final Object? detail;

  bool get isLimit =>
      failure == SyncFailure.limitRecords || failure == SyncFailure.limitFiles || failure == SyncFailure.limitDevices;

  /// The failure an `acct_*` error message names, if it names one.
  static SyncFailure? fromMessage(String message) {
    if (message.contains('acct_device_removed')) return SyncFailure.deviceRemoved;
    if (message.contains('acct_limit:records')) return SyncFailure.limitRecords;
    if (message.contains('acct_limit:files')) return SyncFailure.limitFiles;
    if (message.contains('acct_limit:devices')) return SyncFailure.limitDevices;
    return null;
  }

  @override
  String toString() => 'SyncException(${failure.name}${detail == null ? '' : ': $detail'})';
}

/// One change sent to the backend: [data] null deletes the item. [madeAt] is
/// this device's clock plus its measured offset (design D6).
class SyncChange {
  const SyncChange({required this.kind, required this.key, required this.data, required this.madeAt});

  final String kind;
  final String key;
  final Object? data;
  final DateTime madeAt;

  String get id => '$kind|$key';

  Map<String, Object?> toJson() => {'kind': kind, 'key': key, 'data': data, 'made_at': madeAt.toUtc().toIso8601String()};

  static SyncChange? fromJson(Object? j) {
    if (j is! Map) return null;
    final kind = j['kind'], key = j['key'], at = DateTime.tryParse('${j['made_at']}');
    if (kind is! String || key is! String || at == null) return null;
    return SyncChange(kind: kind, key: key, data: j['data'], madeAt: at);
  }
}

/// One row as pulled: the item's newest change.
class SyncRow {
  const SyncRow({
    required this.kind,
    required this.key,
    required this.data,
    required this.changedAt,
    required this.changedBy,
    required this.createdAt,
    required this.seq,
  });

  final String kind;
  final String key;
  final Object? data;
  final DateTime changedAt;
  final String changedBy;
  final DateTime createdAt;
  final int seq;

  String get id => '$kind|$key';

  static SyncRow fromJson(Map<String, Object?> j) => SyncRow(
        kind: j['kind'] as String,
        key: j['key'] as String,
        data: j['data'],
        changedAt: DateTime.parse(j['changed_at'] as String),
        changedBy: j['changed_by'] as String,
        createdAt: DateTime.parse(j['created_at'] as String),
        seq: (j['seq'] as num).toInt(),
      );
}

class PullPage {
  const PullPage({required this.rows, required this.more, required this.head, required this.reset});

  final List<SyncRow> rows;
  final bool more;
  final int head;

  /// The device is behind the purge: it fetches everything again (D7).
  final bool reset;
}

class PushResult {
  const PushResult({required this.applied, required this.ignored, required this.head});

  /// Change ids the backend kept, with their seq.
  final Map<String, int> applied;

  /// Change ids a newer change already beat; the next pull brings it.
  final Set<String> ignored;
  final int head;
}

class RegisterResult {
  const RegisterResult({required this.householdId, required this.created, required this.head, required this.liveCount});

  final String householdId;

  /// This sign-in made the household (the account's first).
  final bool created;
  final int head;

  /// How many live items the household holds.
  final int liveCount;
}

class SyncDevice {
  const SyncDevice({required this.id, required this.name, required this.kind, required this.lastSeen, this.appVersion = ''});

  final String id;
  final String name;

  /// tv, phone, linux or server.
  final String kind;
  final DateTime lastSeen;
  final String appVersion;

  static SyncDevice fromJson(Map<String, Object?> j) => SyncDevice(
        id: j['id'] as String,
        name: j['name'] as String,
        kind: j['kind'] as String,
        lastSeen: DateTime.parse(j['last_seen'] as String),
        appVersion: j['app_version'] as String? ?? '',
      );
}

/// Signing in with an email code (Supabase Auth in the app; a fake in tests).
/// How a password sign-in on the user's own Supabase went (account D14).
enum PasswordOutcome {
  signedIn,

  /// Supabase's `invalid_credentials`: "That email and password don't match."
  wrongPassword,

  /// `user_already_exists`: "This email already has an account. Sign in instead."
  emailTaken,

  /// `weak_password`: "Use at least 8 characters."
  weakPassword,

  /// A sign-up that made the user but no session: the project still confirms
  /// emails. "Check your email to confirm the account, then sign in."
  confirmEmail,
}

abstract interface class SyncSignIn {
  Future<void> sendCode(String email);

  /// True when [code] was right; the sign-in is then kept.
  Future<bool> verifyCode(String email, String code);

  /// Signs in with an email and password (own Supabase only, D14); the
  /// sign-in is kept when it worked.
  Future<PasswordOutcome> signInWithPassword(String email, String password);

  /// Makes the account with an email and password (own Supabase only).
  Future<PasswordOutcome> createAccount(String email, String password);
}

/// The backend calls Account makes (the `acct_*` functions, the file
/// functions and Realtime), signed in. [AccountClient] talks to Supabase;
/// tests use a fake with the same rules.
abstract class SyncApi {
  /// Signs this device in to the household, making it on the first sign-in.
  Future<RegisterResult> register({required String device, required String name, required String kind, String appVersion});

  /// The backend's clock (design D6).
  Future<DateTime> now();

  /// Sends up to 500 changes; all or nothing.
  Future<PushResult> push(String device, List<SyncChange> changes);

  Future<PullPage> pull(String device, int since, {int limit = 1000});

  /// Deletion markers for every live item not in [keep], older than [at] (D14).
  Future<int> replace(String device, List<({String kind, String key})> keep, DateTime at);

  Future<void> touch(String device, {String? appVersion});

  Future<List<SyncDevice>> devices(String device);

  Future<void> removeDevice(String device, String target);

  /// Stores a file by its content; true when it was sent, false when the
  /// household had it already.
  Future<bool> upload(Uint8List bytes, String sha256);

  Future<Uint8List> download(String householdId, String sha256);

  /// Delete account data (design D16): true when the account went too.
  Future<bool> deleteAccountData();

  /// Each change of the household's head, while connected (D7).
  Stream<void> headChanges(String householdId);

  /// Closes the Realtime connection and timers; sign-in kept.
  Future<void> disconnect();
}

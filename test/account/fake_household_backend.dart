// An Account backend in memory with the rules of the acct_* functions
// (supabase/migrations/20261201000010_household_functions.sql), for tests
// (2026-11-29-household-sync design D19): newest-wins with the 60 s clamp and device-id
// ties, seq order, limits, purge and reset, removed devices, files.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:nightingale_tv/account/session_store.dart';
import 'package:nightingale_tv/account/sync_api.dart';

class _Row {
  _Row(this.kind, this.key, this.data, this.changedAt, this.changedBy, this.createdAt, this.seq);

  final String kind, key;
  Object? data;
  DateTime changedAt;
  String changedBy;
  final DateTime createdAt;
  int seq;

  int get size => data == null ? 0 : utf8.encode(jsonEncode(data)).length;
}

/// One household on a fake backend, shared by every [FakeHouseholdApi] that
/// signs in to it.
class FakeHousehold {
  FakeHousehold({DateTime Function()? clock}) : clock = clock ?? DateTime.now;

  DateTime Function() clock;
  final rows = <String, _Row>{};
  final devices = <String, SyncDevice>{};
  final files = <String, Uint8List>{};
  int _seq = 0;
  int purgedSeq = 0;
  bool deleted = false;

  /// The next code request fails with this (Auth's 429 is tooManyTries).
  SyncFailure? sendCodeFails;

  /// Accounts made with a password (own Supabase, account D14): email → password.
  final passwords = <String, String>{};

  /// The project still confirms emails: Create account makes no session.
  bool confirmsEmails = false;

  // The limits (design D11); tests lower them.
  int maxRecords = 50000;
  int maxRecordBytes = 20 * 1024 * 1024;
  int maxFiles = 300;
  int maxFileBytes = 50 * 1024 * 1024;
  int maxDevices = 10;

  /// Calls made, by name, for tests that count requests (D17).
  final calls = <String>[];
  final _heads = StreamController<void>.broadcast();

  /// Every live item: kind|key → data.
  Map<String, Object?> get live => {
        for (final r in rows.values)
          if (r.data != null) '${r.kind}|${r.key}': r.data,
      };

  int get head => rows.values.fold(0, (m, r) => r.seq > m ? r.seq : m);

  /// Deletes markers older than [age] (acct_purge).
  void purge(Duration age) {
    final cutoff = clock().subtract(age);
    rows.removeWhere((_, r) {
      final gone = r.data == null && r.changedAt.isBefore(cutoff);
      if (gone && r.seq > purgedSeq) purgedSeq = r.seq;
      return gone;
    });
  }

  void _checkDevice(String device) {
    if (deleted || !devices.containsKey(device)) throw const SyncException(SyncFailure.deviceRemoved);
  }

  int? _apply(String device, String kind, String key, Object? data, DateTime at) {
    final id = '$kind|$key';
    final old = rows[id];
    if (old != null) {
      final c = old.changedAt.compareTo(at);
      if (c > 0 || (c == 0 && old.changedBy.compareTo(device) > 0)) return null;
    }
    final seq = ++_seq;
    if (old == null) {
      rows[id] = _Row(kind, key, data, at, device, clock(), seq);
    } else {
      old
        ..data = data
        ..changedAt = at
        ..changedBy = device
        ..seq = seq;
    }
    return seq;
  }

  void _nudge() => _heads.add(null);
}

/// One device's connection to a [FakeHousehold].
class FakeHouseholdApi implements SyncApi, SyncSignIn {
  FakeHouseholdApi(this.household);

  final FakeHousehold household;

  /// While true, every call fails as unreachable.
  bool offline = false;

  /// This device's clock is this far off the backend's.
  Duration skew = Duration.zero;
  int disconnects = 0;

  void _call(String name) {
    household.calls.add(name);
    if (offline) throw const SyncException(SyncFailure.unreachable);
  }

  /// The code this fake's email says.
  static const code = '123456';
  final codesSent = <String>[];

  /// Set by the Account under test, to keep the sign-in as the real
  /// client does.
  AccountSessionStore? store;

  @override
  Future<void> sendCode(String email) async {
    _call('sendCode');
    if (household.sendCodeFails case final failure?) {
      household.sendCodeFails = null;
      throw SyncException(failure);
    }
    codesSent.add(email);
  }

  @override
  Future<bool> verifyCode(String email, String code) async {
    _call('verifyCode');
    if (code != FakeHouseholdApi.code) return false;
    await store?.write(AccountSignIn(session: '{}', userId: 'u-$email', email: email, householdId: ''));
    return true;
  }

  @override
  Future<PasswordOutcome> signInWithPassword(String email, String password) async {
    _call('signInWithPassword');
    if (household.passwords[email.trim()] != password) return PasswordOutcome.wrongPassword;
    await store?.write(AccountSignIn(session: '{}', userId: 'u-${email.trim()}', email: email.trim(), householdId: ''));
    return PasswordOutcome.signedIn;
  }

  @override
  Future<PasswordOutcome> createAccount(String email, String password) async {
    _call('createAccount');
    if (household.passwords.containsKey(email.trim())) return PasswordOutcome.emailTaken;
    if (password.length < 8) return PasswordOutcome.weakPassword;
    household.passwords[email.trim()] = password;
    if (household.confirmsEmails) return PasswordOutcome.confirmEmail;
    await store?.write(AccountSignIn(session: '{}', userId: 'u-${email.trim()}', email: email.trim(), householdId: ''));
    return PasswordOutcome.signedIn;
  }

  @override
  Future<RegisterResult> register({required String device, required String name, required String kind, String appVersion = ''}) async {
    _call('register');
    final h = household;
    final created = h.devices.isEmpty && h.rows.isEmpty && !h.deleted;
    if (!h.devices.containsKey(device) && h.devices.length >= h.maxDevices) {
      throw const SyncException(SyncFailure.limitDevices);
    }
    h.deleted = false;
    h.devices[device] = SyncDevice(id: device, name: name, kind: kind, lastSeen: h.clock(), appVersion: appVersion);
    return RegisterResult(householdId: 'fake-household', created: created, head: h.head, liveCount: h.live.length);
  }

  @override
  Future<DateTime> now() async {
    _call('now');
    return household.clock();
  }

  @override
  Future<PushResult> push(String device, List<SyncChange> changes) async {
    _call('push');
    final h = household.._checkDevice(device);
    // All or nothing: work on a copy of the rows.
    final before = {for (final e in h.rows.entries) e.key: _Row(e.value.kind, e.value.key, e.value.data, e.value.changedAt, e.value.changedBy, e.value.createdAt, e.value.seq)};
    final seqBefore = h._seq;
    final applied = <String, int>{};
    final ignored = <String>{};
    final limit = h.clock().add(const Duration(seconds: 60));
    for (final c in changes) {
      final at = c.madeAt.isAfter(limit) ? limit : c.madeAt;
      final seq = h._apply(device, c.kind, c.key, c.data, at);
      if (seq == null) {
        ignored.add(c.id);
      } else {
        applied[c.id] = seq;
      }
    }
    final bytes = h.rows.values.fold(0, (s, r) => s + r.size);
    if (h.rows.length > h.maxRecords || bytes > h.maxRecordBytes) {
      h.rows
        ..clear()
        ..addAll(before);
      h._seq = seqBefore;
      throw const SyncException(SyncFailure.limitRecords);
    }
    if (applied.isNotEmpty) h._nudge();
    return PushResult(applied: applied, ignored: ignored, head: h.head);
  }

  @override
  Future<PullPage> pull(String device, int since, {int limit = 1000}) async {
    _call('pull');
    final h = household.._checkDevice(device);
    if (since > 0 && since < h.purgedSeq) return PullPage(rows: const [], more: false, head: h.head, reset: true);
    final all = [
      for (final r in h.rows.values)
        if (r.seq > since && (since > 0 || r.data != null)) r,
    ]..sort((a, b) => a.seq.compareTo(b.seq));
    final page = all.take(limit).toList();
    return PullPage(
      rows: [
        for (final r in page)
          SyncRow(
              kind: r.kind,
              key: r.key,
              data: r.data,
              changedAt: r.changedAt,
              changedBy: r.changedBy,
              createdAt: r.createdAt,
              seq: r.seq),
      ],
      more: all.length > page.length,
      head: h.head,
      reset: false,
    );
  }

  @override
  Future<int> replace(String device, List<({String kind, String key})> keep, DateTime at) async {
    _call('replace');
    final h = household.._checkDevice(device);
    final kept = {for (final k in keep) '${k.kind}|${k.key}'};
    var n = 0;
    for (final r in h.rows.values.toList()) {
      if (r.data == null || kept.contains('${r.kind}|${r.key}')) continue;
      if (h._apply(device, r.kind, r.key, null, at) != null) n++;
    }
    h._nudge();
    return n;
  }

  @override
  Future<void> touch(String device, {String? appVersion}) async {
    _call('touch');
    household._checkDevice(device);
  }

  @override
  Future<List<SyncDevice>> devices(String device) async {
    _call('devices');
    household._checkDevice(device);
    return household.devices.values.toList();
  }

  @override
  Future<void> removeDevice(String device, String target) async {
    _call('removeDevice');
    household._checkDevice(device);
    household.devices.remove(target);
  }

  @override
  Future<bool> upload(Uint8List bytes, String sha) async {
    _call('upload');
    final h = household;
    if (sha256.convert(bytes).toString() != sha) throw const SyncException(SyncFailure.badAnswer, 'hash');
    if (bytes.length > 5 * 1024 * 1024) throw const SyncException(SyncFailure.limitFiles);
    if (h.files.containsKey(sha)) return false;
    final total = h.files.values.fold(0, (s, b) => s + b.length);
    if (h.files.length + 1 > h.maxFiles || total + bytes.length > h.maxFileBytes) {
      throw const SyncException(SyncFailure.limitFiles);
    }
    h.files[sha] = bytes;
    return true;
  }

  @override
  Future<Uint8List> download(String householdId, String sha) async {
    _call('download');
    return household.files[sha] ?? (throw const SyncException(SyncFailure.badAnswer, 'no file'));
  }

  @override
  Future<bool> deleteAccountData() async {
    _call('deleteAccountData');
    household
      ..rows.clear()
      ..devices.clear()
      ..files.clear()
      ..deleted = true;
    return true;
  }

  @override
  Stream<void> headChanges(String householdId) {
    _call('headChanges');
    return household._heads.stream;
  }

  @override
  Future<void> disconnect() async {
    disconnects++;
  }
}

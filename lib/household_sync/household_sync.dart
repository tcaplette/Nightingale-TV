import 'dart:async';

import 'package:flutter/foundation.dart';

import '../app_version.dart';
import '../backup/backup_archive.dart';
import '../backup/backup_restorer.dart';
import '../data/app_storage.dart';
import '../platform/platform_info.dart';
import '../profiles/household.dart';
import 'backend.dart';
import 'household_sync_client.dart';
import 'record_codec.dart';
import 'session_store.dart';
import 'sync_api.dart';
import 'sync_engine.dart';
import 'sync_schema.dart';
import 'sync_state.dart';

/// Where Household sync is on this device.
enum HouseholdSyncStage {
  /// No backend: the build has none, and none was entered (Use my own backend).
  noBackend,

  /// A backend, nobody signed in: nothing leaves the device.
  signedOut,

  /// Signed in to an account with a household while this device has its own
  /// setup: Use the household from your account, or Replace it (D14).
  choosingJoin,

  /// Signed in and syncing.
  signedIn,
}

/// Why the device was signed out without asking (shown once on the screen).
enum SignedOutBecause { refused, removed }

/// The two sides of the join choice (D14): each side's profiles and channels.
@immutable
class JoinChoice {
  const JoinChoice({
    required this.accountProfiles,
    required this.accountChannels,
    required this.localProfiles,
    required this.localChannels,
  });

  final List<String> accountProfiles;
  final int accountChannels;
  final List<String> localProfiles;
  final int localChannels;
}

/// Household sync on this device (household-sync design D1–D18): the backend,
/// the sign-in, joining, and the engine while signed in. Every screen and the
/// web admin go through it. No engine, no connection and no request exist
/// while signed out (D17).
class HouseholdSync extends ChangeNotifier implements SyncHost {
  HouseholdSync({
    required this.household,
    this.serverMode = false,
    @visibleForTesting this._apiFor,
    @visibleForTesting this.clock,
  });

  final Household household;
  final bool serverMode;
  final SyncApi Function(BackendConfig backend, HouseholdSessionStore store)? _apiFor;
  final DateTime Function()? clock;

  AppStorage get root => household.root;
  late final store = HouseholdSessionStore(root);

  BackendConfig? _backend;
  BackendConfig? get backend => _backend;

  SyncApi? _api;
  HouseholdSyncClient? get _client => _api is HouseholdSyncClient ? _api as HouseholdSyncClient : null;
  SyncEngine? _engine;
  SyncEngine? get engine => _engine;

  HouseholdSignIn? _signIn;
  String? get email => _signIn?.email;

  HouseholdSyncStage _stage = HouseholdSyncStage.noBackend;
  HouseholdSyncStage get stage => _stage;

  JoinChoice? _join;
  JoinChoice? get joinChoice => _join;

  SignedOutBecause? signedOutBecause;

  /// Out of sight (another app, Home, minimized) or asleep (idle-power):
  /// nothing is sent and nothing stays open (D17).
  bool _hidden = false;
  bool _asleep = false;
  bool get _foreground => !_hidden && !_asleep;

  /// The status, while signed in.
  ValueListenable<SyncStatus>? get status => _engine?.status;

  /// The backend's name as the screens show it: "Nightingale TV's backend"
  /// on official builds, else its address.
  bool get usesOfficialBackend => _backend != null && !_backend!.own && HouseholdBackend.isOfficial(_backend!);

  /// Whether this build offers its own backend beside Use my own backend.
  bool get buildOffersBackend => !serverMode && HouseholdBackend.buildBackend != null;

  // ---- Start-up --------------------------------------------------------------

  /// The backend: the own one, else the build's (never in server mode, D2).
  Future<BackendConfig?> _resolve() async =>
      serverMode ? HouseholdBackend.own(root) : HouseholdBackend.resolve(root);

  Future<void> load() async {
    _backend = await _resolve();
    _signIn = await store.read();
    BackupRestorer.onRestored = _restored;
    if (_backend == null) {
      _stage = HouseholdSyncStage.noBackend;
    } else if (_signIn == null || _signIn!.householdId.isEmpty) {
      _stage = HouseholdSyncStage.signedOut;
    } else {
      _stage = HouseholdSyncStage.signedIn;
      await _startEngine(_signIn!.householdId);
    }
    notifyListeners();
  }

  SyncApi _newApi(BackendConfig b) => _apiFor?.call(b, store) ?? (HouseholdSyncClient(b, store)..onSignedOut = _refused);

  /// [connect]: off while joining, so nothing is pulled before the choice
  /// has been carried out.
  Future<void> _startEngine(String householdId, {bool connect = true}) async {
    final api = _api ??= _newApi(_backend!);
    final engine = _engine = SyncEngine(
        root: root, api: api, deviceId: await store.deviceId(), householdId: householdId, host: this, clock: clock);
    await engine.load();
    engine.status.addListener(notifyListeners);
    AppStorage.onWritten = engine.written;
    if (connect && (serverMode || _foreground)) unawaited(_connect());
  }

  Future<void> _connect() async {
    final engine = _engine;
    if (engine == null) return;
    try {
      await _client?.resume();
      try {
        engine.knowDevices(await _api!.devices(engine.deviceId));
      } on SyncException {
        // Names are only for undo labels.
      }
      await engine.connect();
    } on SyncException catch (e) {
      if (e.failure == SyncFailure.signedOut || e.failure == SyncFailure.deviceRemoved) {
        signedOut(e.failure);
      }
    }
  }

  // ---- Lifecycle (D17) ---------------------------------------------------------

  /// The app is shown again: connect and catch up, unless asleep.
  Future<void> resumed() async {
    _hidden = false;
    await _apply();
  }

  /// The app went out of sight: send what's waiting (5 s at most), then
  /// close the connection and every timer. Not in server mode.
  Future<void> paused() async {
    _hidden = true;
    await _apply();
  }

  /// Asleep (idle-power) counts as out of sight; waking catches up.
  set asleep(bool value) {
    if (_asleep == value) return;
    _asleep = value;
    unawaited(_apply());
  }

  Future<void> _apply() async {
    final engine = _engine;
    if (engine == null) return;
    if (serverMode || _foreground) {
      if (!engine.connected) await _connect();
    } else {
      await engine.disconnect();
    }
  }

  // ---- The backend (D2) --------------------------------------------------------

  /// Checks and keeps the user's own backend. While signed in, the caller has
  /// confirmed that this device stops syncing with the current backend: it
  /// signs out first, keeping its setup; nothing is deleted on the old one.
  Future<BackendProblem?> useOwnBackend(String url, String key) async {
    final problem = await HouseholdBackend.check(url, key);
    if (problem != null) return problem;
    await _leave();
    await HouseholdBackend.keepOwn(root, BackendConfig(url: url, key: key, own: true));
    _backend = await _resolve();
    _stage = HouseholdSyncStage.signedOut;
    notifyListeners();
    return null;
  }

  /// Back to the build's backend (forgets the own one).
  Future<void> useBuildBackend() async {
    await _leave();
    await HouseholdBackend.forgetOwn(root);
    _backend = await _resolve();
    _stage = _backend == null ? HouseholdSyncStage.noBackend : HouseholdSyncStage.signedOut;
    notifyListeners();
  }

  // ---- Signing in (D3, D14) --------------------------------------------------------

  Future<void> sendCode(String email) async {
    final api = _api ??= _newApi(_backend!);
    signedOutBecause = null;
    if (api is SyncSignIn) await (api as SyncSignIn).sendCode(email);
  }

  /// Signs in with [code]; true when it was right. Then the device joins:
  /// the account's first sign-in uploads this household; an empty device
  /// takes the account's; a device with its own setup is asked (D14).
  Future<bool> verifyCode(String email, String code) async {
    final api = _api ??= _newApi(_backend!);
    if (api is SyncSignIn && !await (api as SyncSignIn).verifyCode(email, code)) return false;
    _signIn = await store.read();
    await _afterSignIn();
    return true;
  }

  /// For tests and the web admin's fake: signs in without a code.
  @visibleForTesting
  Future<void> signedInForTest(String email) async {
    await store.write(HouseholdSignIn(session: '{}', userId: 'test', email: email, householdId: ''));
    _signIn = await store.read();
    _api ??= _newApi(_backend!);
    await _afterSignIn();
  }

  Future<void> _afterSignIn() async {
    final api = _api!;
    final deviceId = await store.deviceId();
    final r = await api.register(
        device: deviceId, name: PlatformInfo.deviceName, kind: _deviceKind, appVersion: appVersion);
    _signIn = (_signIn ?? await store.read())?.copyWith(householdId: r.householdId);
    if (_signIn != null) await store.write(_signIn!);
    if (r.created || r.liveCount == 0) {
      // The account's first device: this household goes up.
      await _startEngine(r.householdId, connect: false);
      await _engine!.uploadAll();
      _stage = HouseholdSyncStage.signedIn;
      if (serverMode || _foreground) unawaited(_connect());
    } else if (await household.hasNothingToKeep()) {
      // A new device: it takes the account's household without asking.
      await _takeAccountHousehold(r.householdId);
    } else {
      _join = await _joinChoice(r.householdId, deviceId);
      _pendingHousehold = r.householdId;
      _stage = HouseholdSyncStage.choosingJoin;
    }
    notifyListeners();
  }

  String? _pendingHousehold;

  String get _deviceKind => serverMode
      ? 'server'
      : PlatformInfo.isTelevision
          ? 'tv'
          : PlatformInfo.isAndroid
              ? 'phone'
              : 'linux';

  Future<JoinChoice> _joinChoice(String householdId, String deviceId) async {
    final names = <String>[];
    var channels = 0;
    var since = 0;
    for (;;) {
      final page = await _api!.pull(deviceId, since);
      for (final r in page.rows) {
        if (r.kind == SyncSchema.profile && r.data is Map) names.add('${(r.data! as Map)['name']}');
        if (r.kind == SyncSchema.channel) channels++;
      }
      if (page.rows.isNotEmpty) since = page.rows.last.seq;
      if (!page.more || page.rows.isEmpty) break;
    }
    var localChannels = 0;
    for (final p in household.profiles) {
      final ch = await (await household.storageFor(p)).readRaw(SyncSchema.channelsFile);
      if (ch is List) localChannels += ch.length;
    }
    return JoinChoice(
      accountProfiles: names,
      accountChannels: channels,
      localProfiles: [for (final p in household.profiles) p.name],
      localChannels: localChannels,
    );
  }

  Future<void> _takeAccountHousehold(String householdId) async {
    await _startEngine(householdId, connect: false);
    final engine = _engine!;
    // Nothing reads or writes the files while they're replaced.
    await household.reload(() async {
      AppStorage.onWritten = null;
      try {
        await engine.takeHousehold();
      } finally {
        AppStorage.onWritten = engine.written;
      }
    });
    _stage = HouseholdSyncStage.signedIn;
    if (serverMode || _foreground) unawaited(_connect());
  }

  /// Use the household from your account: an undo point first ("Undo joining
  /// the household"; throws [BackupException] when it can't be saved), then
  /// the account's household replaces this device's.
  Future<void> joinUseAccount() async {
    final id = _pendingHousehold;
    if (id == null) return;
    await household.backups?.saveUndoPoint(BackupReason.beforeJoining);
    await _takeAccountHousehold(id);
    _join = null;
    _pendingHousehold = null;
    notifyListeners();
  }

  /// Replace it with this TV's setup: an undo point first, then this device's
  /// setup replaces the household's on every device.
  Future<void> joinReplace() async {
    final id = _pendingHousehold;
    if (id == null) return;
    await household.backups?.saveUndoPoint(BackupReason.beforeJoining);
    await _startEngine(id, connect: false);
    await _engine!.replaceHousehold();
    _stage = HouseholdSyncStage.signedIn;
    if (serverMode || _foreground) unawaited(_connect());
    _join = null;
    _pendingHousehold = null;
    notifyListeners();
  }

  /// Back out of the join choice: signed out, nothing changed.
  Future<void> cancelJoin() async {
    await _leave(removeDevice: true);
    _join = null;
    _pendingHousehold = null;
    _stage = HouseholdSyncStage.signedOut;
    notifyListeners();
  }

  // ---- Signed in ------------------------------------------------------------------

  Future<void> syncNow() async => _engine?.syncNow();

  Future<List<SyncDevice>> devices() async {
    final engine = _engine;
    if (engine == null) return const [];
    final list = await _api!.devices(engine.deviceId);
    engine.knowDevices(list);
    // This device first, then by when each last synced.
    return list..sort((a, b) => a.id == engine.deviceId ? -1 : b.id == engine.deviceId ? 1 : b.lastSeen.compareTo(a.lastSeen));
  }

  String? get deviceId => _engine?.deviceId;

  /// Devices → Remove: that device signs out on its next contact.
  Future<void> removeDevice(String id) async {
    final engine = _engine;
    if (engine == null) return;
    await _api!.removeDevice(engine.deviceId, id);
    if (id == engine.deviceId) await signOut();
  }

  /// Changes waiting to be sent (Sign out's confirmation says how many).
  int get waiting => _engine?.outbox.length ?? 0;

  /// Sign out: this device stops syncing and keeps its setup; changes still
  /// waiting are dropped (the caller confirmed). The household's other
  /// devices keep syncing.
  Future<void> signOut() async {
    await _leave(removeDevice: true);
    _stage = _backend == null ? HouseholdSyncStage.noBackend : HouseholdSyncStage.signedOut;
    notifyListeners();
  }

  /// Delete household data (D16): the household's records, files and devices
  /// go from the backend, and the account too when it holds no Sharing data.
  /// Every device signs out on its next contact; this one now.
  Future<void> deleteHouseholdData() async {
    await _api?.deleteHousehold();
    await _leave();
    _stage = HouseholdSyncStage.signedOut;
    notifyListeners();
  }

  /// Stops syncing here and forgets the sign-in, the device id, what was
  /// synced and what was waiting. The setup stays.
  Future<void> _leave({bool removeDevice = false}) async {
    final engine = _engine;
    if (engine != null) {
      if (removeDevice) {
        try {
          await _api!.removeDevice(engine.deviceId, engine.deviceId);
        } on SyncException {
          // Offline or already removed: Devices shows it until it's removed there.
        }
      }
      await engine.close();
      engine.status.removeListener(notifyListeners);
      await engine.state.delete();
      await engine.outbox.delete();
    } else {
      await SyncState(root).delete();
      await Outbox(root).delete();
    }
    _engine = null;
    if (AppStorage.onWritten != null) AppStorage.onWritten = null;
    final client = _client;
    if (client != null) {
      await client.signOutHere();
      await client.dispose();
    } else {
      await store.clear();
    }
    _api = null;
    _signIn = null;
    await store.forgetDeviceId();
  }

  void _refused() => signedOut(SyncFailure.signedOut);

  // ---- SyncHost ----------------------------------------------------------------

  @override
  Future<void> applied(SyncApplied what) async {
    if (what.profiles) await household.applySyncedProfiles(deleted: what.deletedProfiles);
    for (final e in what.files.entries) {
      for (final app in household.openStatesOf(e.key)) {
        await app.reloadSynced(e.value);
      }
    }
    if (what.logos) household.notifyListeners();
  }

  @override
  Future<bool> saveUndoPoint(RemoteUndo why, {required String subject}) async {
    final backups = household.backups;
    if (backups == null) return true;
    try {
      await switch (why) {
        RemoteUndo.profileDeleted => backups.saveUndoPoint(BackupReason.beforeDelete, subject: subject),
        RemoteUndo.lineupReset => backups.saveUndoPoint(BackupReason.beforeReset),
        RemoteUndo.channelsRemoved =>
          backups.saveUndoPoint(BackupReason.beforeRemoteChanges, subject: subject.isEmpty ? null : subject),
      };
      return true;
    } on BackupException {
      return false;
    }
  }

  @override
  void signedOut(SyncFailure why) {
    signedOutBecause = why == SyncFailure.deviceRemoved ? SignedOutBecause.removed : SignedOutBecause.refused;
    unawaited(_leave().whenComplete(() {
      _stage = _backend == null ? HouseholdSyncStage.noBackend : HouseholdSyncStage.signedOut;
      notifyListeners();
    }));
  }

  /// After a restore (BackupRestorer.onRestored): undoing a join signs out of
  /// Household sync, since the undo point predates the sign-in (D14); any
  /// other restore on a signed-in device syncs the restored setup.
  Future<void> _restored(String reason) async {
    if (reason == BackupReason.beforeJoining) {
      await signOut();
    } else {
      await _engine?.resyncAll();
    }
  }

  /// The ids of records a full upload would hold (tests).
  @visibleForTesting
  Future<Set<String>> snapshotIds() async => {...(await _engine!.snapshot()).keys};

  @override
  void dispose() {
    if (BackupRestorer.onRestored == _restored) BackupRestorer.onRestored = null;
    unawaited(_engine?.close());
    super.dispose();
  }

  /// For screens: a record id's profile id.
  static String profileOf(String recordId) => splitRecordId(recordId).key.split('/').first;
}

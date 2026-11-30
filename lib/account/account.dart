import 'dart:async';

import 'package:flutter/foundation.dart';

import '../app_version.dart';
import '../backup/backup_archive.dart';
import '../backup/backup_restorer.dart';
import '../data/app_storage.dart';
import '../platform/platform_info.dart';
import '../profiles/household.dart';
import 'account_build.dart';
import 'backend.dart';
import 'account_client.dart';
import 'record_codec.dart';
import 'session_store.dart';
import 'sync_api.dart';
import 'sync_engine.dart';
import 'sync_schema.dart';
import 'sync_state.dart';

/// Where Account is on this device.
enum AccountStage {
  /// No backend: the build has none, and none was entered (Use your own
  /// Supabase).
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

/// Account on this device (2026-11-29-household-sync design D1–D18): the backend,
/// the sign-in, joining, and the engine while signed in. Every screen and the
/// web admin go through it. No engine, no connection and no request exist
/// while signed out (D17).
class Account extends ChangeNotifier implements SyncHost {
  Account({
    required this.household,
    this.serverMode = false,
    AccountBuild? kind,
    @visibleForTesting this._apiFor,
    @visibleForTesting this.clock,
  }) : kind = serverMode ? AccountBuild.own : kind ?? AccountBuild.current;

  final Household household;
  final bool serverMode;

  /// Which kind of build this is (account D1): which screens the onboarding
  /// offers, whether it can be skipped, and which backends are used.
  final AccountBuild kind;
  final SyncApi Function(BackendConfig backend, AccountSessionStore store)? _apiFor;
  final DateTime Function()? clock;

  AppStorage get root => household.root;
  late final store = AccountSessionStore(root);

  BackendConfig? _backend;
  BackendConfig? get backend => _backend;

  SyncApi? _api;
  AccountClient? get _client => _api is AccountClient ? _api as AccountClient : null;
  SyncEngine? _engine;
  SyncEngine? get engine => _engine;

  AccountSignIn? _signIn;
  String? get email => _signIn?.email;

  AccountStage _stage = AccountStage.noBackend;
  AccountStage get stage => _stage;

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
  bool get usesOfficialBackend => _backend != null && !_backend!.own && AccountBackend.isOfficial(_backend!);

  /// How this backend signs in (D14): an email and password on the user's
  /// own Supabase, the emailed code on Nightingale TV's. Never a password on
  /// Nightingale TV's backend, so nobody can set one there.
  bool get usesPassword => _backend != null && !AccountBackend.isOfficial(_backend!);

  /// Whether the build's backend (Nightingale TV's) is offered beside Use your
  /// own Supabase: official builds only.
  bool get buildOffersBackend => kind == AccountBuild.official && AccountBackend.buildBackend != null;

  /// Whether Account offers Backend (not on Play, D5).
  bool get offersBackendChoice => kind != AccountBuild.play;

  // ---- Onboarding (D2) -------------------------------------------------------

  /// Whether the onboarding was answered (Skip, or a sign-in): outside every
  /// profile and in no backup, like the sign-in.
  static const onboardingFile = '${AccountBackend.folder}/onboarding.json';

  bool _answered = false;
  bool _loaded = false;

  /// Whether [load] has finished: until then nobody knows whether the
  /// onboarding is due.
  bool get loaded => _loaded;

  /// Whether the onboarding modal shows now (D2, D5): on Play whenever this
  /// device isn't signed in; elsewhere until it signs in or skips, once.
  bool get onboardingDue {
    if (!_loaded) return false;
    if (_stage == AccountStage.signedIn) return false;
    return kind == AccountBuild.play || !_answered;
  }

  /// Skip (not on Play): nothing is sent anywhere, and the modal doesn't
  /// come back on this device.
  Future<void> skipOnboarding() async {
    if (!kind.canSkip || _answered) return;
    // The modal closes at once; the answer is saved behind it.
    _answered = true;
    notifyListeners();
    await _saveAnswer();
  }

  Future<void> _answer() async {
    if (_answered) return;
    _answered = true;
    await _saveAnswer();
  }

  Future<void> _saveAnswer() =>
      root.writeJson(onboardingFile, {'answered': true, 'at': DateTime.now().toUtc().toIso8601String()}, private: true);

  // ---- Start-up --------------------------------------------------------------

  /// The backend for this kind of build: never the build's in server mode or
  /// on own builds, never `backend.json` on Play (D1, D5).
  Future<BackendConfig?> _resolve() async =>
      serverMode ? AccountBackend.own(root) : AccountBackend.resolve(root, kind);

  Future<void> load() async {
    await AccountBackend.moveOldFolder(root);
    _answered = (await root.readJson(onboardingFile) as Map?)?['answered'] == true;
    _backend = await _resolve();
    _signIn = await store.read();
    BackupRestorer.onRestored = _restored;
    if (_backend == null) {
      _stage = AccountStage.noBackend;
    } else if (_signIn == null || _signIn!.householdId.isEmpty) {
      _stage = AccountStage.signedOut;
    } else {
      _stage = AccountStage.signedIn;
      await _startEngine(_signIn!.householdId);
    }
    _loaded = true;
    notifyListeners();
  }

  SyncApi _newApi(BackendConfig b) => _apiFor?.call(b, store) ?? (AccountClient(b, store)..onSignedOut = _refused);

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
    if (!kind.offersOwn) return BackendProblem.unreachable;
    if (kind == AccountBuild.own &&
        AccountBackend.isOfficial(BackendConfig(url: AccountBackend.normalizeUrl(url), key: key, own: true))) {
      return BackendProblem.official;
    }
    final problem = await AccountBackend.check(url, key);
    if (problem != null) return problem;
    await _leave();
    await AccountBackend.keepOwn(root, BackendConfig(url: url, key: key, own: true));
    _backend = await _resolve();
    _stage = AccountStage.signedOut;
    notifyListeners();
    return null;
  }

  /// Back to the build's backend (forgets the own one): official builds only.
  Future<void> useBuildBackend() async {
    if (!buildOffersBackend) return;
    await _leave();
    await AccountBackend.forgetOwn(root);
    _backend = await _resolve();
    _stage = _backend == null ? AccountStage.noBackend : AccountStage.signedOut;
    notifyListeners();
  }

  // ---- Signing in (D3, D14) --------------------------------------------------------

  Future<void> sendCode(String email) async {
    if (usesPassword) throw StateError('an own backend signs in with a password');
    final api = _api ??= _newApi(_backend!);
    signedOutBecause = null;
    if (api is SyncSignIn) await (api as SyncSignIn).sendCode(email);
  }

  /// Signs in with [code]; true when it was right. Then the device joins:
  /// the account's first sign-in uploads this household; an empty device
  /// takes the account's; a device with its own setup is asked (D14).
  Future<bool> verifyCode(String email, String code) async {
    if (usesPassword) throw StateError('an own backend signs in with a password');
    final api = _api ??= _newApi(_backend!);
    if (api is SyncSignIn && !await (api as SyncSignIn).verifyCode(email, code)) return false;
    _signIn = await store.read();
    await _afterSignIn();
    return true;
  }

  /// Signs in on the user's own Supabase with an email and password (D14),
  /// or makes the account there when [create]. Then the device joins as after
  /// a code. Never on Nightingale TV's backend.
  Future<PasswordOutcome> signInWithPassword(String email, String password, {bool create = false}) async {
    if (!usesPassword) throw StateError('Nightingale TV\'s backend signs in with a code');
    final api = _api ??= _newApi(_backend!);
    signedOutBecause = null;
    if (api is! SyncSignIn) return PasswordOutcome.wrongPassword;
    final sign = api as SyncSignIn;
    final outcome = create ? await sign.createAccount(email, password) : await sign.signInWithPassword(email, password);
    if (outcome != PasswordOutcome.signedIn) return outcome;
    _signIn = await store.read();
    await _afterSignIn();
    return outcome;
  }

  /// For tests and the web admin's fake: signs in without a code.
  @visibleForTesting
  Future<void> signedInForTest(String email) async {
    await store.write(AccountSignIn(session: '{}', userId: 'test', email: email, householdId: ''));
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
      _stage = AccountStage.signedIn;
      if (serverMode || _foreground) unawaited(_connect());
    } else if (await household.hasNothingToKeep()) {
      // A new device: it takes the account's household without asking.
      await _takeAccountHousehold(r.householdId);
    } else {
      _join = await _joinChoice(r.householdId, deviceId);
      _pendingHousehold = r.householdId;
      _stage = AccountStage.choosingJoin;
    }
    // Answered once signed in: backing out of the join choice asks again.
    if (_stage == AccountStage.signedIn) await _answer();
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
    _stage = AccountStage.signedIn;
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
    await _answer();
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
    _stage = AccountStage.signedIn;
    if (serverMode || _foreground) unawaited(_connect());
    _join = null;
    _pendingHousehold = null;
    await _answer();
    notifyListeners();
  }

  /// Back out of the join choice: signed out, nothing changed.
  Future<void> cancelJoin() async {
    await _leave(removeDevice: true);
    _join = null;
    _pendingHousehold = null;
    _stage = AccountStage.signedOut;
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
    _stage = _backend == null ? AccountStage.noBackend : AccountStage.signedOut;
    notifyListeners();
  }

  /// Delete account data (D16): the household's records, files and devices
  /// go from the backend, and the account too when it holds no Sharing data.
  /// Every device signs out on its next contact; this one now.
  Future<void> deleteAccountData() async {
    await _api?.deleteAccountData();
    await _leave();
    _stage = AccountStage.signedOut;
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
      _stage = _backend == null ? AccountStage.noBackend : AccountStage.signedOut;
      notifyListeners();
    }));
  }

  /// After a restore (BackupRestorer.onRestored): undoing a join signs out of
  /// Account, since the undo point predates the sign-in (D14); any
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
    // The client stops refreshing too: a refresh after this would use up the
    // session's refresh token, and whatever reads the saved sign-in next
    // (another Account on the same folder) would be turned down.
    unawaited(_client?.dispose());
    super.dispose();
  }

  /// For screens: a record id's profile id.
  static String profileOf(String recordId) => splitRecordId(recordId).key.split('/').first;
}

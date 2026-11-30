import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:supabase/supabase.dart';

import 'backend.dart';
import 'session_store.dart';
import 'sync_api.dart';

/// Account's connection to its backend (2026-11-29-household-sync design D3): the
/// only place in the app that talks to it, and the only file here that
/// imports Supabase. One client per device, separate from Sharing's
/// per-profile clients, so signing in or out of one never touches the other.
class AccountClient implements SyncApi, SyncSignIn {
  AccountClient(this.backend, this._store, {http.Client? httpClient})
      : _sb = SupabaseClient(backend.url, backend.key,
            httpClient: httpClient, authOptions: const AuthClientOptions(authFlowType: AuthFlowType.implicit)) {
    _sb.auth.stopAutoRefresh();
    _authEvents = _sb.auth.onAuthStateChange.listen(_onAuth, onError: (Object _) {});
  }

  final BackendConfig backend;
  final AccountSessionStore _store;
  final SupabaseClient _sb;
  late final StreamSubscription<AuthState> _authEvents;
  AccountSignIn? _signIn;
  bool _recovered = false;
  bool _disposed = false;

  /// A refused refresh signed this device out (the engine stops).
  void Function()? onSignedOut;

  AccountSignIn? get signIn => _signIn;
  String? get email => _signIn?.email;

  /// Restores the saved sign-in, a request only when it has to be refreshed.
  /// Throws [SyncException] signedOut when it's turned down.
  Future<void> resume() async {
    await _ready();
    _sb.auth.startAutoRefresh();
  }

  Future<void>? _recovering;

  /// The saved sign-in, restored once before the first call that needs it:
  /// a call made before then would go out without it, and the backend would
  /// turn it down as if this device were signed out.
  Future<void> _ready() {
    if (_recovered) return Future.value();
    return _recovering ??= _recover().whenComplete(() => _recovering = null);
  }

  Future<void> _recover() async {
    _signIn ??= await _store.read();
    final saved = _signIn;
    if (saved == null) throw const SyncException(SyncFailure.signedOut);
    if (_recovered) return;
    await _call(() => _sb.auth.recoverSession(saved.session));
    _recovered = true;
  }

  /// Stops refreshing and closes Realtime (paused, asleep); the sign-in stays.
  @override
  Future<void> disconnect() async {
    _sb.auth.stopAutoRefresh();
    await _closeHead();
    // Removing the channel leaves Realtime's socket open: close it, so nothing
    // stays connected in the background (D13). The next subscribe opens it.
    await _sb.realtime.disconnect();
  }

  /// Safe to call more than once (sign-out and the controller's own disposal
  /// can both get here).
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await disconnect();
    await _authEvents.cancel();
    await _sb.dispose();
  }

  void _onAuth(AuthState state) {
    if (_disposed) return;
    final session = state.session;
    switch (state.event) {
      case AuthChangeEvent.signedIn || AuthChangeEvent.tokenRefreshed || AuthChangeEvent.userUpdated:
        final current = _signIn;
        if (session == null || current == null) return;
        _signIn = current.copyWith(session: jsonEncode(session.toJson()));
        unawaited(_store.write(_signIn!));
      default:
    }
  }

  // ---- Signing in ---------------------------------------------------------

  /// Sends a 6-digit code to [email], making the account on first use.
  @override
  Future<void> sendCode(String email) =>
      _call(() => _sb.auth.signInWithOtp(email: email.trim(), shouldCreateUser: true));

  /// Signs in with [code]: true when it was right. The sign-in is saved.
  @override
  Future<bool> verifyCode(String email, String code) => _call(() async {
        try {
          final r = await _sb.auth.verifyOTP(type: OtpType.email, email: email.trim(), token: code.trim());
          final session = r.session;
          if (session == null) return false;
          _signIn = AccountSignIn(
              session: jsonEncode(session.toJson()),
              userId: session.user.id,
              email: session.user.email ?? email.trim(),
              householdId: '');
          _recovered = true;
          await _store.write(_signIn!);
          _sb.auth.startAutoRefresh();
          return true;
        } on AuthApiException catch (e) {
          if (e.code == 'otp_expired' || e.code == 'validation_failed' || e.statusCode == '403') return false;
          rethrow;
        }
      });

  /// Signs in with [email] and [password] on the user's own Supabase (D14).
  /// Wrong passwords rely on Auth's own rate limit ("Too many tries").
  @override
  Future<PasswordOutcome> signInWithPassword(String email, String password) => _call(() async {
        try {
          final r = await _sb.auth.signInWithPassword(email: email.trim(), password: password);
          return await _keep(r.session, email) ? PasswordOutcome.signedIn : PasswordOutcome.wrongPassword;
        } on AuthApiException catch (e) {
          if (e.code == 'email_not_confirmed') return PasswordOutcome.confirmEmail;
          if (e.code == 'invalid_credentials' || e.statusCode == '400') return PasswordOutcome.wrongPassword;
          rethrow;
        }
      });

  /// Makes the account: the first device of a household on its own Supabase.
  /// A project still confirming emails makes the user without a session.
  @override
  Future<PasswordOutcome> createAccount(String email, String password) => _call(() async {
        try {
          final r = await _sb.auth.signUp(email: email.trim(), password: password);
          return await _keep(r.session, email) ? PasswordOutcome.signedIn : PasswordOutcome.confirmEmail;
        } on AuthApiException catch (e) {
          if (e.code == 'user_already_exists' || e.code == 'email_exists') return PasswordOutcome.emailTaken;
          if (e.code == 'weak_password') return PasswordOutcome.weakPassword;
          rethrow;
        } on AuthWeakPasswordException {
          return PasswordOutcome.weakPassword;
        }
      });

  /// Keeps [session] as this device's sign-in; false when there is none.
  Future<bool> _keep(Session? session, String email) async {
    if (session == null) return false;
    _signIn = AccountSignIn(
        session: jsonEncode(session.toJson()), userId: session.user.id, email: session.user.email ?? email.trim(), householdId: '');
    _recovered = true;
    await _store.write(_signIn!);
    _sb.auth.startAutoRefresh();
    return true;
  }

  /// Signs this device out (this device only), forgetting the sign-in.
  Future<void> signOutHere() async {
    try {
      if (_recovered) await _sb.auth.signOut(scope: SignOutScope.local);
    } on Object catch (e) {
      debugPrint('Account sign-out: $e');
    }
    _signIn = null;
    _recovered = false;
    await _store.clear();
  }

  // ---- The acct_* functions -------------------------------------------------

  Future<T> _rpc<T>(String name, Map<String, Object?> params) async {
    await _ready();
    return _call(() async => await _sb.rpc(name, params: params) as T);
  }

  @override
  Future<RegisterResult> register({required String device, required String name, required String kind, String appVersion = ''}) async {
    final r = Map<String, Object?>.from(await _rpc<Map>('acct_register_device',
        {'p_device': device, 'p_name': name, 'p_kind': kind, 'p_app_version': appVersion}));
    final result = RegisterResult(
      householdId: r['household_id'] as String,
      created: r['created'] == true,
      head: (r['head'] as num? ?? 0).toInt(),
      liveCount: (r['live_count'] as num? ?? 0).toInt(),
    );
    if (_signIn case final s? when s.householdId != result.householdId) {
      _signIn = s.copyWith(householdId: result.householdId);
      await _store.write(_signIn!);
    }
    return result;
  }

  @override
  Future<DateTime> now() async => DateTime.parse(await _rpc<String>('acct_now', const {}));

  @override
  Future<PushResult> push(String device, List<SyncChange> changes) async {
    final r = Map<String, Object?>.from(await _rpc<Map>('acct_push', {
      'p_device': device,
      'p_changes': [for (final c in changes) c.toJson()],
    }));
    return PushResult(
      applied: {
        for (final a in (r['applied'] as List).cast<Map>()) '${a['kind']}|${a['key']}': (a['seq'] as num).toInt(),
      },
      ignored: {for (final a in (r['ignored'] as List).cast<Map>()) '${a['kind']}|${a['key']}'},
      head: (r['head'] as num).toInt(),
    );
  }

  @override
  Future<PullPage> pull(String device, int since, {int limit = 1000}) async {
    final r = Map<String, Object?>.from(
        await _rpc<Map>('acct_pull', {'p_device': device, 'p_since': since, 'p_limit': limit}));
    return PullPage(
      rows: [for (final row in (r['rows'] as List).cast<Map>()) SyncRow.fromJson(Map<String, Object?>.from(row))],
      more: r['more'] == true,
      head: (r['head'] as num? ?? 0).toInt(),
      reset: r['reset'] == true,
    );
  }

  @override
  Future<int> replace(String device, List<({String kind, String key})> keep, DateTime at) async {
    final r = Map<String, Object?>.from(await _rpc<Map>('acct_replace', {
      'p_device': device,
      'p_keep': [for (final k in keep) [k.kind, k.key]],
      'p_at': at.toUtc().toIso8601String(),
    }));
    return (r['deleted'] as num).toInt();
  }

  @override
  Future<void> touch(String device, {String? appVersion}) =>
      _rpc<void>('acct_touch', {'p_device': device, 'p_app_version': appVersion});

  @override
  Future<List<SyncDevice>> devices(String device) async => [
        for (final d in (await _rpc<List>('acct_devices_list', {'p_device': device})).cast<Map>())
          SyncDevice.fromJson(Map<String, Object?>.from(d)),
      ];

  @override
  Future<void> removeDevice(String device, String target) =>
      _rpc<void>('acct_remove_device', {'p_device': device, 'p_target': target});

  // ---- Files -------------------------------------------------------------------

  @override
  Future<bool> upload(Uint8List bytes, String sha256) => _call(() async {
        await _ready();
        await _sb.auth.getSession();
        final token = _sb.auth.currentSession?.accessToken;
        final r = await http.post(Uri.parse('${backend.url}/functions/v1/account-upload'),
            headers: {
              'Authorization': 'Bearer $token',
              'apikey': backend.key,
              'x-sha256': sha256,
              'Content-Type': 'application/octet-stream',
            },
            body: bytes);
        final body = jsonDecode(r.body);
        if (r.statusCode == 200) return body is Map && body['status'] == 'stored';
        final failure = SyncException.fromMessage('${body is Map ? body['error'] : r.body}');
        if (failure != null) throw SyncException(failure);
        if (r.statusCode == 401) throw const SyncException(SyncFailure.signedOut);
        throw SyncException(SyncFailure.unreachable, 'upload ${r.statusCode}');
      });

  @override
  Future<Uint8List> download(String householdId, String sha256) async {
    await _ready();
    return _call(() => _sb.storage.from('account-files').download('$householdId/$sha256'));
  }

  @override
  Future<bool> deleteAccountData() => _call(() async {
        await _ready();
        await _sb.auth.getSession();
        final r = await _sb.functions.invoke('account-delete-data');
        final data = r.data is String ? jsonDecode(r.data as String) : r.data;
        return data is Map && data['account_deleted'] == true;
      });

  // ---- Realtime ------------------------------------------------------------------

  RealtimeChannel? _head;
  StreamController<void>? _headEvents;

  @override
  Stream<void> headChanges(String householdId) {
    final events = _headEvents ??= StreamController<void>.broadcast(onCancel: () => unawaited(_closeHead()));
    if (_head == null) unawaited(_openHead(householdId, events));
    return events.stream;
  }

  Future<void> _openHead(String householdId, StreamController<void> events) async {
    try {
      await _ready();
      final token = _sb.auth.currentSession?.accessToken;
      if (token != null) await _sb.realtime.setAuth(token);
      _head = _sb
          .channel('acct-head-$householdId')
          .onPostgresChanges(
            event: PostgresChangeEvent.update,
            schema: 'public',
            table: 'acct_heads',
            filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'household_id', value: householdId),
            callback: (_) {
              if (!events.isClosed) events.add(null);
            },
          )
          .subscribe();
    } on Object catch (e) {
      // Realtime is a nudge only: the 5-minute pull still catches up.
      debugPrint('Account: no live updates: $e');
    }
  }

  Future<void> _closeHead() async {
    final head = _head;
    _head = null;
    final events = _headEvents;
    _headEvents = null;
    if (head != null) await _sb.removeChannel(head);
    await events?.close();
  }

  // ---- Errors ----------------------------------------------------------------------

  Future<T> _call<T>(Future<T> Function() request) async {
    try {
      return await request();
    } on SyncException {
      rethrow;
    } on PostgrestException catch (e) {
      final failure = SyncException.fromMessage(e.message);
      if (failure != null) throw SyncException(failure);
      if (e.code == 'PGRST202') throw SyncException(SyncFailure.needsUpdate, e.message);
      if (e.code == 'PGRST301' || e.code == '401' || e.code == '42501') throw SyncException(SyncFailure.signedOut, e.message);
      throw SyncException(SyncFailure.badAnswer, e.message);
    } on StorageException catch (e) {
      throw SyncException(SyncFailure.unreachable, e.message);
    } on AuthRetryableFetchException catch (e) {
      throw SyncException(SyncFailure.unreachable, e);
    } on AuthException catch (e) {
      if (_isSignInRejected(e)) {
        _signIn = null;
        _recovered = false;
        await _store.clear();
        onSignedOut?.call();
        throw SyncException(SyncFailure.signedOut, e.message);
      }
      if (e is AuthApiException && e.statusCode == '429') throw SyncException(SyncFailure.tooManyTries, e.message);
      throw SyncException(SyncFailure.unreachable, e);
    } on FunctionException catch (e) {
      if (e.status == 401) throw const SyncException(SyncFailure.signedOut);
      throw SyncException(SyncFailure.unreachable, e);
    } on SocketException catch (e) {
      throw SyncException(SyncFailure.unreachable, e);
    } on http.ClientException catch (e) {
      throw SyncException(SyncFailure.unreachable, e);
    } on TimeoutException catch (e) {
      throw SyncException(SyncFailure.unreachable, e);
    } on HandshakeException catch (e) {
      throw SyncException(SyncFailure.unreachable, e);
    }
  }

  /// The backend turned the sign-in down (not a network or server failure).
  static bool _isSignInRejected(AuthException e) =>
      e is AuthSessionMissingException ||
      {'refresh_token_not_found', 'refresh_token_already_used', 'session_not_found', 'session_expired', 'user_not_found',
              'bad_jwt'}
          .contains(e.code) ||
      (e is AuthApiException && (e.statusCode == '400' || e.statusCode == '401' || e.statusCode == '403'));
}

part of '../setup_server.dart';

/// Account in the web admin (account; 2026-11-29-household-sync D18), admins
/// only. The server's own Supabase only (server mode never uses the build's),
/// signed in with an email and password (account D14), the same joining
/// choices, status, devices, sign-out and delete as the TV, and the
/// onboarding's answer. No answer ever holds a token, a password or the
/// backend's key.
extension _AccountApi on SetupServer {
  List<ApiRoute> get _accountPageRoutes => [
        ApiRoute('GET', 'account', Access.admin, (r) async => _accountJson()),
        ApiRoute('PUT', 'account/backend', Access.admin, _accountBackend),
        ApiRoute('POST', 'account/sign-in/password', Access.admin, _accountPassword),
        ApiRoute('POST', 'account/onboarding', Access.admin, (r) async {
          await _sync.skipOnboarding();
          ServerLog.info('${r.account!.name} skipped the Account onboarding.');
          return _accountJson();
        }),
        ApiRoute('POST', 'account/join', Access.admin, _accountJoin),
        ApiRoute('GET', 'account/devices', Access.admin, (r) => _accountDevices()),
        ApiRoute('DELETE', 'account/devices/{device}', Access.admin, _accountRemoveDevice),
        ApiRoute('POST', 'account/sync-now', Access.admin, (r) async {
          await _sync.syncNow();
          return _accountJson();
        }),
        ApiRoute('POST', 'account/sign-out', Access.admin, (r) async {
          await _sync.signOut();
          ServerLog.info('${r.account!.name} signed the server out of its account.');
          return _accountJson();
        }),
        ApiRoute('POST', 'account/delete', Access.admin, (r) async {
          await _guarded(_sync.deleteAccountData);
          ServerLog.info('${r.account!.name} deleted the account data.');
          return _accountJson();
        }),
      ];

  feature.Account get _sync =>
      household.account ?? (throw ApiError(HttpStatus.notFound, tr.account));

  Future<T> _guarded<T>(Future<T> Function() work) async {
    try {
      return await work();
    } on SyncException catch (e) {
      throw ApiError(HttpStatus.conflict, switch (e.failure) {
        SyncFailure.unreachable || SyncFailure.badAnswer => tr.accountOffline,
        final f => accountFailureText(f, ownBackend: true),
      });
    } on BackupException catch (e) {
      throw ApiError(HttpStatus.conflict, e.message);
    }
  }

  Map<String, Object?> _accountJson() {
    final s = _sync;
    final st = s.status?.value;
    final join = s.joinChoice;
    return {
      'stage': s.stage.name,
      'onboardingDue': s.onboardingDue,
      if (s.backend case final b?) 'backend': {'address': b.address, 'own': b.own},
      'email': ?s.email,
      if (s.signedOutBecause case final why?) 'signedOut': why.name,
      if (st != null)
        'status': {
          'phase': st.phase.name,
          'waiting': st.waiting,
          if (st.syncedAt case final at?) 'syncedAt': at.toUtc().toIso8601String(),
          'text': accountStatusText(st, ownBackend: s.backend?.own ?? true),
        },
      if (join != null)
        'join': {
          'accountProfiles': join.accountProfiles,
          'accountChannels': join.accountChannels,
          'localProfiles': join.localProfiles,
          'localChannels': join.localChannels,
        },
    };
  }

  Future<Object?> _accountBackend(ApiRequest r) async {
    final body = await r.body();
    final problem = await _guarded(() => _sync.useOwnBackend(body.string('url') ?? '', body.string('key') ?? ''));
    if (problem != null) throw ApiError(HttpStatus.badRequest, accountBackendProblem(problem));
    ServerLog.info('${r.account!.name} set the server\'s Account backend.');
    return _accountJson();
  }

  /// Sign in, or make the account with `create` (D14). A project that still
  /// confirms emails answers a note instead of signing in.
  Future<Object?> _accountPassword(ApiRequest r) async {
    final body = await r.body();
    final email = body.string('email')?.trim() ?? '';
    final password = body.string('password') ?? '';
    final create = body['create'] == true;
    if (!SignInAttempt.looksLikeEmail(email)) throw ApiError(HttpStatus.badRequest, tr.sharingNotAnEmail);
    if (create && password.length < 8) throw ApiError(HttpStatus.badRequest, tr.accountWeakPassword);
    if (_sync.backend == null) throw ApiError(HttpStatus.conflict, tr.accountNoBackend);
    final outcome = await _guarded(() => _sync.signInWithPassword(email, password, create: create));
    switch (outcome) {
      case PasswordOutcome.signedIn:
        ServerLog.info('${r.account!.name} signed the server in to its account.');
        return _accountJson();
      case PasswordOutcome.confirmEmail:
        return {..._accountJson(), 'note': tr.accountConfirmEmail};
      case PasswordOutcome.wrongPassword:
        throw ApiError(HttpStatus.badRequest, tr.accountWrongPassword);
      case PasswordOutcome.emailTaken:
        throw ApiError(HttpStatus.conflict, tr.accountEmailTaken);
      case PasswordOutcome.weakPassword:
        throw ApiError(HttpStatus.badRequest, tr.accountWeakPassword);
    }
  }

  Future<Object?> _accountJoin(ApiRequest r) async {
    final choice = (await r.body()).string('choice');
    await _guarded(() => switch (choice) {
          'account' => _sync.joinUseAccount(),
          'replace' => _sync.joinReplace(),
          'cancel' => _sync.cancelJoin(),
          _ => throw ApiError(HttpStatus.badRequest, tr.shouldBeText('choice')),
        });
    return _accountJson();
  }

  Future<Object?> _accountDevices() async {
    final me = _sync.deviceId;
    return {
      'devices': [
        for (final d in await _guarded(_sync.devices))
          {
            'id': d.id,
            'name': d.name,
            'kind': d.kind,
            'kindText': accountDeviceKind(d.kind),
            'lastSeen': d.lastSeen.toUtc().toIso8601String(),
            'lastSeenText': accountWhen(d.lastSeen),
            'thisDevice': d.id == me,
          },
      ],
    };
  }

  Future<Object?> _accountRemoveDevice(ApiRequest r) async {
    await _guarded(() => _sync.removeDevice(r['device']));
    return _accountDevices();
  }

  /// Profiles deleted on another device leave every account's assignments,
  /// as a delete here does (D18).
  void _profilesChanged() {
    final ids = {for (final p in household.profiles) p.id};
    if (_knownProfiles != null && _knownProfiles!.difference(ids).isNotEmpty) accounts.keepProfiles(ids);
    _knownProfiles = ids;
  }
}

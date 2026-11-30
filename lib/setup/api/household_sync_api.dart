part of '../setup_server.dart';

/// Household sync in the web admin (household-sync D18), admins only. The
/// server's own backend only (server mode never uses the build's), the same
/// sign-in, joining choices, status, devices, sign-out and delete as the TV.
/// No answer ever holds a token or the backend's key.
extension _HouseholdSyncApi on SetupServer {
  List<ApiRoute> get _householdSyncRoutes => [
        ApiRoute('GET', 'household-sync', Access.admin, (r) async => _householdSyncJson()),
        ApiRoute('PUT', 'household-sync/backend', Access.admin, _householdSyncBackend),
        ApiRoute('POST', 'household-sync/sign-in/start', Access.admin, _householdSyncStart),
        ApiRoute('POST', 'household-sync/sign-in/verify', Access.admin, _householdSyncVerify),
        ApiRoute('POST', 'household-sync/join', Access.admin, _householdSyncJoin),
        ApiRoute('GET', 'household-sync/devices', Access.admin, (r) => _householdSyncDevices()),
        ApiRoute('DELETE', 'household-sync/devices/{device}', Access.admin, _householdSyncRemoveDevice),
        ApiRoute('POST', 'household-sync/sync-now', Access.admin, (r) async {
          await _sync.syncNow();
          return _householdSyncJson();
        }),
        ApiRoute('POST', 'household-sync/sign-out', Access.admin, (r) async {
          await _sync.signOut();
          ServerLog.info('${r.account!.name} signed the server out of Household sync.');
          return _householdSyncJson();
        }),
        ApiRoute('POST', 'household-sync/delete', Access.admin, (r) async {
          await _guarded(_sync.deleteHouseholdData);
          ServerLog.info('${r.account!.name} deleted the household data from Household sync.');
          return _householdSyncJson();
        }),
      ];

  HouseholdSync get _sync =>
      household.householdSync ?? (throw ApiError(HttpStatus.notFound, tr.householdSync));

  Future<T> _guarded<T>(Future<T> Function() work) async {
    try {
      return await work();
    } on SyncException catch (e) {
      throw ApiError(HttpStatus.conflict, switch (e.failure) {
        SyncFailure.limitDevices => tr.householdSyncFullDevices,
        SyncFailure.limitFiles => tr.householdSyncFullFiles,
        SyncFailure.limitRecords => tr.householdSyncFullRecords,
        SyncFailure.needsUpdate => '${tr.householdSyncNeedsUpdate} ${tr.householdSyncNeedsUpdateOwn}',
        SyncFailure.signedOut || SyncFailure.deviceRemoved => tr.householdSyncSignedOutRefused,
        SyncFailure.tooManyTries => tr.sharingTooManyTries,
        _ => tr.householdSyncUnreachable,
      });
    } on BackupException catch (e) {
      throw ApiError(HttpStatus.conflict, e.message);
    }
  }

  Map<String, Object?> _householdSyncJson() {
    final s = _sync;
    final st = s.status?.value;
    final join = s.joinChoice;
    return {
      'stage': s.stage.name,
      if (s.backend case final b?) 'backend': {'address': b.address, 'own': b.own},
      'email': ?s.email,
      if (s.signedOutBecause case final why?) 'signedOut': why.name,
      if (st != null)
        'status': {
          'phase': st.phase.name,
          'waiting': st.waiting,
          if (st.syncedAt case final at?) 'syncedAt': at.toUtc().toIso8601String(),
          'text': householdSyncStatusText(st, ownBackend: s.backend?.own ?? true),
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

  Future<Object?> _householdSyncBackend(ApiRequest r) async {
    final body = await r.body();
    final problem = await _guarded(() => _sync.useOwnBackend(body.string('url') ?? '', body.string('key') ?? ''));
    if (problem != null) throw ApiError(HttpStatus.badRequest, householdSyncBackendProblem(problem));
    ServerLog.info('${r.account!.name} set the server\'s Household sync backend.');
    return _householdSyncJson();
  }

  Future<Object?> _householdSyncStart(ApiRequest r) async {
    final email = (await r.body()).string('email')?.trim() ?? '';
    if (!SignInAttempt.looksLikeEmail(email)) throw ApiError(HttpStatus.badRequest, tr.sharingNotAnEmail);
    await _guarded(() => _sync.sendCode(email));
    return {'ok': true};
  }

  Future<Object?> _householdSyncVerify(ApiRequest r) async {
    final body = await r.body();
    final email = body.string('email')?.trim() ?? '';
    final code = (body.string('code') ?? '').replaceAll(RegExp(r'\s'), '');
    if (!RegExp(r'^\d{6}$').hasMatch(code) || !await _guarded(() => _sync.verifyCode(email, code))) {
      throw ApiError(HttpStatus.badRequest, tr.sharingWrongCode);
    }
    ServerLog.info('${r.account!.name} signed the server in to Household sync.');
    return _householdSyncJson();
  }

  Future<Object?> _householdSyncJoin(ApiRequest r) async {
    final choice = (await r.body()).string('choice');
    await _guarded(() => switch (choice) {
          'account' => _sync.joinUseAccount(),
          'replace' => _sync.joinReplace(),
          'cancel' => _sync.cancelJoin(),
          _ => throw ApiError(HttpStatus.badRequest, tr.shouldBeText('choice')),
        });
    return _householdSyncJson();
  }

  Future<Object?> _householdSyncDevices() async {
    final me = _sync.deviceId;
    return {
      'devices': [
        for (final d in await _guarded(_sync.devices))
          {
            'id': d.id,
            'name': d.name,
            'kind': d.kind,
            'kindText': householdSyncDeviceKind(d.kind),
            'lastSeen': d.lastSeen.toUtc().toIso8601String(),
            'lastSeenText': householdSyncWhen(d.lastSeen),
            'thisDevice': d.id == me,
          },
      ],
    };
  }

  Future<Object?> _householdSyncRemoveDevice(ApiRequest r) async {
    await _guarded(() => _sync.removeDevice(r['device']));
    return _householdSyncDevices();
  }

  /// Profiles deleted on another device leave every account's assignments,
  /// as a delete here does (D18).
  void _profilesChanged() {
    final ids = {for (final p in household.profiles) p.id};
    if (_knownProfiles != null && _knownProfiles!.difference(ids).isNotEmpty) accounts.keepProfiles(ids);
    _knownProfiles = ids;
  }
}

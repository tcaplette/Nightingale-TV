
part of '../setup_server.dart';

/// A profile's servers (multi-server, admin-api): the list with state and
/// item counts, adding one and signing one in again with the same steps as
/// `profiles/{id}/sign-in` (Plex link code included), removing one, the
/// Play from order and each server's quality limit. No token ever leaves
/// the server.
extension _ServersApi on SetupServer {
  List<ApiRoute> get _serverRoutes => [
        ApiRoute('GET', 'profiles/{id}/servers', Access.profile, (r) async => _serversJson(await _app(r['id'])),
            revision: Revision.none),
        ApiRoute('POST', 'profiles/{id}/servers', Access.profileSettings, _addServerStep, revision: Revision.none),
        ApiRoute('POST', 'profiles/{id}/servers/{key}/sign-in', Access.profileSettings, _serverSignInStep,
            revision: Revision.none),
        ApiRoute('DELETE', 'profiles/{id}/servers/{key}', Access.profileSettings, _removeServer),
        ApiRoute('PUT', 'profiles/{id}/servers/order', Access.profileSettings, _orderServers),
        ApiRoute('PATCH', 'profiles/{id}/servers/{key}', Access.profileSettings, _editServer),
      ];

  Map<String, Object?> _serversJson(AppState app) {
    // A profile not signed in yet has no servers: its main server is only
    // a placeholder until the first sign-in (Add a server signs it in).
    final signedIn = app.phase != AppPhase.signedOut && app.session != null;
    if (!signedIn) return {'signedIn': false, 'servers': const <Object?>[], 'order': const <String>[]};
    final counts = app.serverCounts();
    return {
      'signedIn': true,
      'servers': [
        for (final s in app.servers.ordered)
          {
            'key': s.key,
            'main': s.isMain,
            'name': s.name,
            'kind': s.kind.name,
            'kindLabel': s.kind.label,
            'url': s.serverUrl,
            'user': s.userName,
            'state': s.state.name,
            'stateLabel': s.state.label,
            'qualityLimitKbps': s.qualityLimitKbps,
            'episodes': counts[s.key]?.episodes ?? 0,
            'movies': counts[s.key]?.movies ?? 0,
            'songs': counts[s.key]?.songs ?? 0,
            if (s.kind == ServerKind.youtube) ...{
              'youtubeChannels': app.youTubeChannels.where((c) => c.youtube!.serverKey == s.key).length,
              // As the TV's Manage servers screen says it: the user's own client or Nightingale TV's.
              'googleClient': s.session?.clientId != null ? 'own' : 'shared',
            },
          }
      ],
      'order': app.servers.order,
    };
  }

  /// Add a server: `{"action": "start"}`, then the sign-in steps.
  Future<Object?> _addServerStep(ApiRequest r) {
    final id = r['id'];
    return _signInStepIn(r, '$id/add', (app) async {
      final flow = serverSignInFlow?.call(app, null) ?? SignInFlow(app, adding: true);
      return (flow: flow, onStep: (_SignIn s) => _onServerSignIn(id, s));
    });
  }

  /// Sign in again to `{key}`, pre-filled from what's known of it.
  Future<Object?> _serverSignInStep(ApiRequest r) {
    final id = r['id'], key = r['key'];
    return _signInStepIn(r, '$id/again/$key', (app) async {
      if (app.servers.byKey(key) == null) throw ApiError(HttpStatus.notFound, tr.noSuchServer);
      final flow = serverSignInFlow?.call(app, key) ?? SignInFlow(app, againKey: key);
      return (flow: flow, onStep: (_SignIn s) => _onServerSignIn(id, s));
    });
  }

  /// A server added or signed in again: its tokens never reach the log.
  void _onServerSignIn(String id, _SignIn s) {
    if (!s.flow.finished || s.done) return;
    s.done = true;
    for (final server in s.app.servers.all) {
      ServerLog.secret(server.session?.accessToken);
      ServerLog.secret(server.session?.accountToken);
    }
    ServerLog.info('${household.profileById(id)?.name}: servers now ${[for (final x in s.app.servers.ordered) x.name].join(', ')}.');
    _bumpProfile(id);
    unawaited(Future<void>(s.flow.dispose));
  }

  Future<Object?> _removeServer(ApiRequest r) async {
    final app = await _app(r['id'], library: true);
    final server = app.servers.byKey(r['key']) ?? (throw ApiError(HttpStatus.notFound, tr.noSuchServer));
    if (server.isMain) throw ApiError(HttpStatus.conflict, tr.signOutOf);
    await app.removeServer(server.key);
    return _serversJson(app);
  }

  /// `{"order": ["s2", "main"]}`: every key, in Play from order.
  Future<Object?> _orderServers(ApiRequest r) async {
    final app = await _app(r['id'], library: true);
    final order = (await r.body()).strings('order') ?? (throw ApiError(HttpStatus.badRequest, tr.orderIsMissing));
    if (order.length != app.servers.order.length || !order.toSet().containsAll(app.servers.order)) {
      throw ApiError(HttpStatus.badRequest, tr.orderShouldName);
    }
    for (final (i, key) in order.indexed) {
      await app.moveServer(key, i - app.servers.order.indexOf(key));
    }
    return _serversJson(app);
  }

  /// `{"qualityLimitKbps": 2000}`, or null for the profile's.
  Future<Object?> _editServer(ApiRequest r) async {
    final app = await _app(r['id'], library: true);
    final server = app.servers.byKey(r['key']) ?? (throw ApiError(HttpStatus.notFound, tr.noSuchServer));
    final body = await r.body();
    if (body.containsKey('qualityLimitKbps')) {
      final kbps = body.integer('qualityLimitKbps');
      if (kbps != null && kbps < 500) throw ApiError(HttpStatus.badRequest, tr.aQualityLimit);
      await app.setServerQualityLimit(server.key, kbps);
    }
    return _serversJson(app);
  }
}

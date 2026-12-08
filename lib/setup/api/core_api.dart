
part of '../setup_server.dart';

/// The docker-server-core endpoints: status, restore, start fresh, signing
/// profiles in and out, per-profile export and the backup download.
extension _CoreApi on SetupServer {
  List<ApiRoute> get _coreRoutes => [
        ApiRoute('GET', 'status', Access.signedIn, (r) => _status(r)),
        ApiRoute('POST', 'restore', Access.admin, _receiveBackup),
        ApiRoute('POST', 'restore/{upload}/confirm', Access.admin, (r) => _restoreUpload(r, r['upload'])),
        ApiRoute('GET', 'profiles/{id}/sign-in', Access.profile, (r) async => _signInJson(r['id']),
            revision: Revision.none),
        ApiRoute('POST', 'profiles/{id}/sign-in', Access.profile, _signInStep, revision: Revision.none),
        ApiRoute('DELETE', 'profiles/{id}/session', Access.profile, _signOutProfile,
            revision: Revision.none, checkIfMatch: false),
        ApiRoute('PUT', 'profiles/{id}/export', Access.admin, _setExport, revision: Revision.household),
        ApiRoute('GET', 'backup', Access.admin, _download),
      ];

  // ---- Status -----------------------------------------------------------------

  /// The host shown in URLs: `NTV_LAN_HOST`, else the one the browser used.
  String _hostFor(HttpRequest request) {
    if (lanHost case final host? when host.isNotEmpty) return host;
    final host = request.requestedUri.host;
    return host.isEmpty ? (household.export?.lanHost ?? 'localhost') : host;
  }

  /// The household's state, with the profiles [r]'s account may use.
  Future<Map<String, Object?>> _status(ApiRequest r) async {
    final export = household.export;
    final host = _hostFor(r.http);
    final profiles = <Map<String, Object?>>[];
    var anySignedIn = false;
    for (final p in household.profiles) {
      final signIn = await _signInState(p);
      if (signIn.signedIn) anySignedIn = true;
      if (r.account?.mayUse(p.id) != true) continue;
      final settings = export?.settings.profiles[p.id];
      final exported = settings?.exported ?? false;
      final port = export?.serverOf(p.id)?.port ?? settings?.port;
      final base = port == null ? null : 'http://${SetupServer._urlHost(host)}:$port';
      profiles.add({
        'id': p.id,
        'name': p.name,
        'kid': p.isKid,
        'hasPin': p.hasPin,
        'signedIn': signIn.signedIn,
        'server': signIn.server,
        'user': signIn.user,
        'kind': signIn.kind,
        'hint': signIn.hint,
        'signingIn': _signIns[p.id]?.flow.finished == false,
        'exported': exported,
        'port': port,
        if (exported && base != null) ...{
          'url': base,
          'm3u': '$base/lineup.m3u',
          'xmltv': '$base/xmltv.xml',
        },
        'problem': exported
            ? (export?.problemText(p.id) ?? (signIn.signedIn ? null : tr.signInToThis))
            : null,
      });
    }
    final running = export?.streams.running ?? const [];
    return {
      'started': household.started && !_restoring,
      'device': PlatformInfo.deviceName,
      'host': host,
      'profiles': profiles,
      'canStartFresh': !anySignedIn,
      'encoder': export?.encoderInUse?.label,
      'streams': running.length,
      'streamLimit': export?.streamLimit,
      'discovery': export == null || !export.discoveryUnavailable,
      'discoveryMessage': export != null && export.discoveryUnavailable
          ? tr.discoveryIsOff
          : null,
    };
  }

  /// Whether [p] is signed in, and where: from its loaded state, else its
  /// saved sign-in.
  Future<({bool signedIn, String? server, String? user, String? kind, Map<String, Object?>? hint})> _signInState(
      Profile p) async {
    final app = household.appFor(p.id) ?? _signIns[p.id]?.app;
    if (app != null && app.phase != AppPhase.starting) {
      final s = app.session;
      final signedIn = app.phase != AppPhase.signedOut && s != null;
      return (
        signedIn: signedIn,
        server: s?.serverName ?? s?.serverUrl,
        user: s?.userName,
        kind: s?.kind.name,
        hint: signedIn ? null : SetupServer._hintJson(app.signInHint),
      );
    }
    final storage = AppStorage.existing(Directory('${household.root.root.path}/profiles/${p.id}'));
    final session = await storage.readRaw('session.json');
    if (session is Map<String, Object?> && session['accessToken'] is String) {
      return (
        signedIn: true,
        server: (session['serverName'] ?? session['serverUrl']) as String?,
        user: session['userName'] as String?,
        kind: session['kind'] as String? ?? 'jellyfin',
        hint: null,
      );
    }
    return (
      signedIn: false,
      server: null,
      user: null,
      kind: null,
      hint: SetupServer._hintJson(await storage.readRaw(BackupArchive.signInHintFile)),
    );
  }

  // ---- Restore and backup -----------------------------------------------------

  Future<Object?> _receiveBackup(ApiRequest r) async {
    final bytes = await r.bytes(SetupServer.maxUpload, BackupArchive.tooBig);
    final BackupArchive archive;
    try {
      archive = BackupArchive.check(bytes);
    } on BackupException catch (e) {
      throw ApiError(HttpStatus.badRequest, e.message);
    }
    final plan = await BackupRestorer(household).plan(archive);
    final id = '${DateTime.now().microsecondsSinceEpoch}';
    _upload = (id: id, bytes: bytes);
    final s = archive.summary;
    return {
      'id': id,
      'createdAt': archive.createdAt.toIso8601String(),
      'when': formatMoment(archive.createdAt.toLocal()),
      'device': archive.device,
      'profiles': s.profiles,
      'channels': s.channels,
      'blocks': s.blocks,
      'logos': s.logos,
      'backsUpFirst': plan.backsUpFirst,
      'needSignIn': plan.needPassword,
    };
  }

  Future<Object?> _restoreUpload(ApiRequest r, String id) async {
    final upload = _upload;
    if (upload == null || upload.id != id) throw ApiError(HttpStatus.notFound, tr.uploadTheBackup);
    await _restoreBytes(upload.bytes, by: r.account);
    _upload = null;
    return _status(r);
  }

  /// Restores backup [bytes] (an upload or the undo point) through the
  /// core restore path, then its accounts (design D9), keeping [by] an
  /// admin.
  Future<void> _restoreBytes(Uint8List bytes, {Account? by}) async {
    if (_restoring) throw ApiError(HttpStatus.conflict, tr.aRestoreIs);
    _restoring = true;
    try {
      for (final s in _signIns.values) {
        s.flow.dispose();
      }
      _signIns.clear();
      _fresh.clear();
      _borrowed.clear();
      final archive = BackupArchive.check(bytes);
      await BackupRestorer(household).restore(bytes);
      accounts.restoreSection(archive.server, profiles: household.profiles.map((p) => p.id), keepAdmin: by?.id);
      ServerLog.info('Restored the backup from ${formatMoment(archive.createdAt.toLocal())} '
          '(${archive.device}): ${archive.summary.profiles.join(', ')}.');
    } on BackupException catch (e) {
      ServerLog.info("Couldn't restore the backup: ${e.message}");
      throw ApiError(HttpStatus.badRequest, e.message);
    } finally {
      _restoring = false;
      _bumpAll();
    }
    await rememberSecrets();
  }

  Future<Object?> _download(ApiRequest r) async {
    final backups = household.backups ?? (throw ApiError(HttpStatus.notFound));
    final built = await backups.build(BackupReason.manual, pickedFiles: PickedFiles.all);
    r.response.headers
      ..contentType = ContentType('application', 'octet-stream')
      ..set('Content-Disposition', 'attachment; filename="${TransferServer.fileName(built.createdAt)}"')
      ..contentLength = built.bytes.length;
    r.response.add(built.bytes);
    return ApiRequest.handled;
  }

  // ---- Profiles ---------------------------------------------------------------

  Future<Object?> _signOutProfile(ApiRequest r) async {
    final id = r['id'];
    _signIns.remove(id)?.flow.dispose();
    final app = await _app(id);
    await app.signOut();
    ServerLog.info('${household.profileById(id)?.name} was signed out.');
    return {'ok': true};
  }

  Future<Object?> _setExport(ApiRequest r) async {
    final id = r['id'];
    _profile(id);
    final export = household.export ?? (throw ApiError(HttpStatus.notFound, tr.liveTvExport));
    final body = await r.body();
    final on = body.boolean('exported');
    if (on != null && on != export.settings.isExported(id)) {
      await export.setProfileExported(id, on);
      // The export's own state replaces a borrowed one.
      if (on) _borrowed.remove(id);
    }
    final port = body.integer('port');
    if (port != null && port != export.settings.profiles[id]?.port) {
      final problem = await export.setPort(id, port);
      if (problem != null) throw ApiError(HttpStatus.conflict, problem);
    }
    return _status(r);
  }

  // ---- Signing a profile in ---------------------------------------------------

  /// [id]: a profile's sign-in, or another sign-in slot (adding a server,
  /// signing one in again: see `_ServersApi`).
  Map<String, Object?> _signInJson(String id) {
    final s = _signIns[id];
    if (s == null) return {'stage': null, 'finished': false};
    final step = s.flow.step;
    final hint = s.flow.hint;
    return {
      'stage': step.stage.name,
      'busy': step.busy,
      'error': step.error,
      'finished': s.flow.finished,
      'hint': hint == null ? null : {'server': hint.server, 'user': hint.user, 'plex': hint.plex},
      'server': step.info == null
          ? null
          : {'name': step.info!.name, 'kind': step.kind.label, 'version': step.info!.version, 'url': step.info!.url},
      'quickConnect': step.quickConnectAvailable,
      if (step.isSmb)
        'smb': {
          'hosts': [for (final h in step.smb.hosts) {'address': h.address, 'name': h.label}],
          'searching': step.smb.searching,
          'host': step.smb.host?.host,
          'shares': [for (final s in step.smb.shares) {'name': s.name, 'comment': s.comment}],
          'share': step.smb.share,
          'smb1': step.smb.smb1,
          'listedAsGuest': step.smb.listedAsGuest,
          'user': step.smb.user,
          'folder': step.smb.folder,
          'folders': step.smb.folders,
          'mappings': {for (final e in step.smb.mappings.entries) e.key: e.value.name},
          'historyName': step.smb.historyName,
          'keepLocal': step.smb.keepLocal,
          'writable': step.smb.writable,
        },
      // Adding a server, last: its guide colour (guide-server-colors).
      if (step.stage == SignInStage.color && step.colorKey != null) 'color': _colorStepJson(s.app, step.colorKey!),
      'quickConnectCode': step.quickConnectCode,
      'plexCode': step.plexCode,
      'homeUsers': [
        for (final u in step.homeUsers) {'id': u.id, 'title': u.title, 'protected': u.protected},
      ],
      'homeUser': step.homeUser?.title,
      'servers': [
        for (final r in step.servers ?? const [])
          {
            'id': r.clientIdentifier,
            'label': r.label,
            'online': r.online,
            // Adding a server: already in the profile, not pickable.
            if (step.added.contains(r.clientIdentifier) && !id.contains('/again/')) 'added': true,
          },
      ],
    };
  }

  /// The colour step: the added server, the colour it has now, and the
  /// fixed set (Default first) with the source using each colour.
  Map<String, Object?> _colorStepJson(AppState app, String key) {
    final colors = app.serverColors;
    return {
      'key': key,
      'name': app.sourceName(key),
      'selected': colors[key]?.name,
      'palette': [
        for (final c in [ServerColor.defaultColor, ...ServerColor.palette])
          {
            'name': c.name,
            'label': c.label,
            'hex': _SharesApi.colorHex(c),
            if (!c.isDefault)
            if (colors.entries.where((e) => e.key != key && e.value.name == c.name).firstOrNull case final e?)
              'usedBy': app.sourceName(e.key),
          },
      ],
    };
  }

  Future<Object?> _signInStep(ApiRequest r) => _signInStepIn(r, r['id'], (app) async {
        final flow = signInFlow?.call(app) ?? SignInFlow(app);
        return (flow: flow, onStep: (_SignIn s) => _onSignInStep(r['id'], s));
      });

  /// One step of the sign-in in [id] (a slot of [_signIns]); `start` makes
  /// its flow with [make].
  Future<Object?> _signInStepIn(ApiRequest r, String id,
      Future<({SignInFlow flow, void Function(_SignIn) onStep})> Function(AppState app) make) async {
    final body = await r.body();
    final action = body.string('action');
    var s = _signIns[id];
    if (action == 'start') {
      s?.flow.dispose();
      final app = await _app(r['id'], library: id != r['id']);
      final made = await make(app);
      final flow = made.flow;
      final signIn = s = _signIns[id] = _SignIn(app, flow);
      flow.state.addListener(() => made.onStep(signIn));
      if (flow.hint != null) await flow.startFromHint();
      return _signInJson(id);
    }
    if (s == null) throw ApiError(HttpStatus.conflict, tr.startSigningIn);
    final flow = s.flow;
    switch (action) {
      // The step as it is now: a search or a check under way changes it
      // by itself.
      case 'step':
        break;
      case 'connect':
        await flow.connect(body.string('address') ?? '');
      case 'choosePassword':
        flow.choosePassword();
      case 'password':
        final password = body.string('password') ?? '';
        ServerLog.secret(password);
        await flow.signInWithPassword(body.string('user') ?? '', password);
      case 'quickConnect':
        await flow.startQuickConnect();
      case 'plex':
        await flow.startPlex();
      case 'homeUser':
        final user = flow.step.homeUsers.where((u) => u.id == body['id']).firstOrNull;
        if (user == null) throw ApiError(HttpStatus.badRequest, tr.noSuchUser);
        await flow.pickUser(user);
      case 'homePin':
        await flow.enterHomePin(body.string('pin') ?? '');
      case 'server':
        final server = (flow.step.servers ?? const []).where((r) => r.clientIdentifier == body['id']).firstOrNull;
        if (server == null) throw ApiError(HttpStatus.badRequest, tr.noSuchServer);
        await flow.pickServer(server);
      // SMB shares (smb-sources).
      case 'smb':
        await flow.startSmb();
      case 'smbSearch':
        await flow.searchSmb();
      case 'smbAddress':
        await flow.smbConnect(body.string('address') ?? '');
      case 'smbHost':
        final host = flow.step.smb.hosts.where((h) => h.address == body['address']).firstOrNull;
        if (host == null) throw ApiError(HttpStatus.badRequest, tr.noSuchServer);
        await flow.pickSmbHost(host);
      case 'smbShare':
        await flow.pickSmbShare(body.string('share') ?? '');
      case 'smbSignIn':
        final password = body.string('password') ?? '';
        ServerLog.secret(password);
        await flow.smbSignIn(body.string('user') ?? '', password, domain: body.string('domain') ?? '');
      case 'smbGuest':
        await flow.smbAsGuest();
      // A list read as a guest: sign in and read it again.
      case 'smbSignInStep':
        flow.smbSignInToHost();
      case 'smbFolder':
        await flow.openSmbFolder(body.string('path') ?? '');
      case 'smbMap':
        flow.mapSmbFolder(body.string('path') ?? '', SmbFolderType.fromName(body['type']));
      case 'smbHistory':
        flow.setSmbHistory(name: body.string('historyName'), keepLocal: body.boolean('keepLocal'));
      case 'smbDone':
        await flow.finishSmb(historyName: body.string('historyName'));
      // The colour step's choice (an added server).
      case 'color':
        final name = body.string('name');
        if (flow.step.stage != SignInStage.color) throw ApiError(HttpStatus.conflict, tr.couldntDoThat);
        if (ServerColor.byName(name) == null) throw ApiError(HttpStatus.badRequest, tr.couldntDoThat);
        await flow.chooseColor(name!);
      case 'back':
        if (flow.step.stage == SignInStage.color) {
          await flow.keepColor();
        } else {
          flow.back();
        }
      case 'cancel':
        // Closed on the colour step: the server is added, and keeps the
        // colour it has.
        if (flow.step.stage == SignInStage.color) await flow.keepColor();
        _signIns.remove(id);
        flow.dispose();
      default:
        throw ApiError(HttpStatus.badRequest, tr.unknownAction);
    }
    return _signInJson(id);
  }

  /// A sign-in finished: its tokens never reach the log, and a Start fresh
  /// profile is exported (taking over the borrowed state).
  void _onSignInStep(String id, _SignIn s) {
    if (!s.flow.finished || s.done) return;
    s.done = true;
    final session = s.app.session;
    ServerLog.secret(session?.accessToken);
    ServerLog.secret(session?.accountToken);
    ServerLog.info('${household.profileById(id)?.name} signed in to ${session?.serverName ?? session?.serverUrl} '
        'as ${session?.userName}.');
    _bumpProfile(id);
    unawaited(() async {
      final export = household.export;
      if (_fresh.remove(id) && export != null && !export.settings.isExported(id)) {
        await export.setProfileExported(id, true);
        _borrowed.remove(id);
      }
      s.flow.dispose();
    }());
  }
}

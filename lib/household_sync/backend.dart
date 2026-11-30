import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../data/app_storage.dart';
import '../sharing/sharing.dart';
import 'sync_schema.dart';

/// A Supabase project Household sync talks to: its address and publishable
/// key. [own] when the user entered it (Use my own backend), else the build's.
@immutable
class BackendConfig {
  const BackendConfig({required this.url, required this.key, required this.own});

  final String url;
  final String key;
  final bool own;

  /// The address as the screens show it (no scheme, no trailing slash).
  String get address => url.replaceFirst(RegExp(r'^https?://'), '').replaceFirst(RegExp(r'/+$'), '');

  @override
  bool operator ==(Object other) => other is BackendConfig && other.url == url && other.key == key && other.own == own;

  @override
  int get hashCode => Object.hash(url, key, own);
}

/// Why an entered backend isn't kept (household-sync D2).
enum BackendProblem {
  /// A secret key (`sb_secret_…`, or a JWT with role service_role): refused
  /// before any request.
  secretKey,

  /// Nothing answered, or not as a Supabase project does.
  unreachable,

  /// A Supabase project without Household sync's tables.
  notSetUp,

  /// Household sync's tables are older than this app needs.
  needsUpdate,
}

/// Which backend Household sync uses (household-sync design D2):
/// 1. the user's own, when `household_sync/backend.json` exists (kept on this
///    device only: backups read only the files they name);
/// 2. else the build's, in release builds made with a `sharing.env`, never in
///    server mode (the same rule as YouTube's own client);
/// 3. else none: the screen asks for the user's own.
abstract final class HouseholdBackend {
  static const folder = 'household_sync';
  static const file = '$folder/backend.json';

  /// SHA-256 of the official project's address: the build's backend is
  /// "Nightingale TV's backend" exactly when it is that project, and the
  /// address itself is in no source file.
  static const _officialUrlSha256 = 'ed059a4bc6c027122ad884c7cffc62815caf2a9f2251faf9f814978fffb839d4';

  /// Tests set the build's backend (null: none) without a release build.
  @visibleForTesting
  static BackendConfig? Function()? debugBuildBackend;

  /// The build's backend, or null: debug and profile builds, release builds
  /// without a `sharing.env`, and server mode have none.
  static BackendConfig? get buildBackend {
    if (debugBuildBackend case final f?) return f();
    return buildBackendFor(release: kReleaseMode, serverMode: Sharing.serverMode, url: Sharing.url, key: Sharing.key);
  }

  /// The rule [buildBackend] applies: a release build, not server mode, with
  /// a `sharing.env` ([url] and [key]).
  @visibleForTesting
  static BackendConfig? buildBackendFor({required bool release, required bool serverMode, required String url, required String key}) {
    if (!release || serverMode || url.isEmpty || key.isEmpty) return null;
    return BackendConfig(url: url, key: key, own: false);
  }

  /// Tests name an address to stand for the official one.
  @visibleForTesting
  static String? debugOfficialUrl;

  /// Whether [c] is Nightingale TV's own backend (official builds).
  static bool isOfficial(BackendConfig c) =>
      debugOfficialUrl != null ? c.url == debugOfficialUrl : sha256.convert(utf8.encode(c.url)).toString() == _officialUrlSha256;

  /// The backend in use on this device, or null.
  static Future<BackendConfig?> resolve(AppStorage root) async => await own(root) ?? buildBackend;

  /// The user's own backend, when one was kept.
  static Future<BackendConfig?> own(AppStorage root) async {
    final j = await root.readJson(file);
    if (j is! Map<String, Object?>) return null;
    final url = j['url'], key = j['key'];
    if (url is! String || key is! String || url.isEmpty || key.isEmpty) return null;
    return BackendConfig(url: url, key: key, own: true);
  }

  static Future<void> keepOwn(AppStorage root, BackendConfig c) =>
      root.writeJson(file, {'url': normalizeUrl(c.url), 'key': c.key.trim()}, private: true);

  static Future<void> forgetOwn(AppStorage root) => root.delete(file);

  /// An address as typed, made a project URL: `https://` added when there is
  /// no scheme, trailing slashes and spaces gone.
  static String normalizeUrl(String typed) {
    var u = typed.trim().replaceFirst(RegExp(r'/+$'), '');
    if (u.isEmpty) return u;
    if (!u.contains('://')) u = 'https://$u';
    return u;
  }

  /// Why [key] can't be kept, before any request: a secret key.
  static BackendProblem? keyProblem(String key) {
    final k = key.trim();
    if (k.startsWith('sb_secret_')) return BackendProblem.secretKey;
    final parts = k.split('.');
    if (parts.length == 3) {
      try {
        final payload = jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))));
        if (payload is Map && payload['role'] == 'service_role') return BackendProblem.secretKey;
      } on Object {
        // Not a JWT: the backend will say whether it takes it.
      }
    }
    return null;
  }

  /// Checks a backend before it's kept: the key, then `hs_schema_version()`,
  /// which anyone may call. Null when it's ready for this app.
  /// Tests answer for the backend instead of the network.
  @visibleForTesting
  static Future<BackendProblem?> Function(String url, String key)? debugCheck;

  static Future<BackendProblem?> check(String url, String key, {http.Client? client}) async {
    if (keyProblem(key) case final p?) return p;
    if (debugCheck case final f?) return f(normalizeUrl(url), key.trim());
    final base = normalizeUrl(url);
    final uri = Uri.tryParse('$base/rest/v1/rpc/hs_schema_version');
    if (uri == null || !uri.hasAuthority || !(uri.scheme == 'https' || uri.scheme == 'http') ||
        base.contains(RegExp(r'\s')) || uri.host.contains('%')) {
      return BackendProblem.unreachable;
    }
    final c = client ?? http.Client();
    try {
      final r = await c
          .post(uri,
              headers: {'apikey': key.trim(), 'Authorization': 'Bearer ${key.trim()}', 'Content-Type': 'application/json'},
              body: '{}')
          .timeout(const Duration(seconds: 15));
      Object? body;
      try {
        body = jsonDecode(r.body);
      } on FormatException {
        return BackendProblem.unreachable;
      }
      if (r.statusCode == 200 && body is num) {
        return body.toInt() >= SyncSchema.requiredVersion ? null : BackendProblem.needsUpdate;
      }
      // PostgREST: function not found.
      if (body is Map && body['code'] == 'PGRST202') return BackendProblem.notSetUp;
      return BackendProblem.unreachable;
    } on SocketException {
      return BackendProblem.unreachable;
    } on TimeoutException {
      return BackendProblem.unreachable;
    } on http.ClientException {
      return BackendProblem.unreachable;
    } on HandshakeException {
      return BackendProblem.unreachable;
    } on FormatException {
      return BackendProblem.unreachable;
    } on ArgumentError {
      return BackendProblem.unreachable;
    } finally {
      if (client == null) c.close();
    }
  }
}

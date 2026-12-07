// Account's sign-in and session (2026-11-29-household-sync design D3; task 4.2),
// against a fake Supabase Auth.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nightingale_tv/data/app_storage.dart';
import 'package:nightingale_tv/account/backend.dart';
import 'package:nightingale_tv/account/account_client.dart';
import 'package:nightingale_tv/account/session_store.dart';
import 'package:nightingale_tv/account/sync_api.dart';
import 'package:nightingale_tv/sharing/share_client.dart' show CodeCheck, SignInAttempt;

const _backend = BackendConfig(url: 'https://test.supabase.example', key: 'sb_publishable_test', own: true);

/// An access token the way Supabase Auth makes one: a JWT whose `exp` is when
/// it expires (the client reads it from there). [tag] tells tokens apart.
String _jwt(int exp, String tag) {
  String part(Object o) => base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
  return '${part({'alg': 'HS256', 'typ': 'JWT'})}.${part({'exp': exp, 'sub': '11111111-1111-4111-8111-111111111111', 'tag': tag})}.sig';
}

Map<String, Object?> _session({required int expiresAt, String access = 'access-1', String refresh = 'refresh-1'}) => {
      'access_token': _jwt(expiresAt, access),
      'token_type': 'bearer',
      'expires_in': 3600,
      'expires_at': expiresAt,
      'refresh_token': refresh,
      'user': {
        'id': '11111111-1111-4111-8111-111111111111',
        'aud': 'authenticated',
        'role': 'authenticated',
        'email': 'sam@example.org',
        'app_metadata': {},
        'user_metadata': {},
        'created_at': '2026-11-01T00:00:00Z',
      },
    };

void main() {
  late Directory dir;
  late AppStorage storage;
  late AccountSessionStore store;
  final calls = <String>[];

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('acct_client');
    storage = await AppStorage.at(dir);
    store = AccountSessionStore(storage);
    calls.clear();
  });

  tearDown(() async {
    await storage.flush();
    await dir.delete(recursive: true);
  });

  AccountClient client(Future<http.Response> Function(http.Request r) answer) =>
      AccountClient(_backend, store, httpClient: MockClient((r) {
        calls.add('${r.method} ${r.url.path}${r.url.query.isEmpty ? '' : '?${r.url.query}'}');
        return answer(r);
      }));

  int inAnHour() => DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000;

  test('a right code signs in and keeps the sign-in on this device only', () async {
    final c = client((r) async => switch (r.url.path) {
          '/auth/v1/otp' => http.Response('{}', 200),
          '/auth/v1/verify' => http.Response(jsonEncode(_session(expiresAt: inAnHour())), 200),
          _ => http.Response('{}', 404),
        });
    await c.sendCode(' sam@example.org ');
    expect(await c.verifyCode('sam@example.org', '123456'), isTrue);
    final saved = await store.read();
    expect(saved?.email, 'sam@example.org');
    expect(saved?.session, contains('refresh-1'));
    expect(calls.first, startsWith('POST /auth/v1/otp'));
    await c.dispose();
  });

  test('a wrong code is "not right", and after 5 a new code is needed; a new code after 60 s', () async {
    final c = client((r) async => http.Response(
        jsonEncode({'code': 'otp_expired', 'msg': 'Token has expired or is invalid', 'error_code': 'otp_expired'}), 403));
    expect(await c.verifyCode('sam@example.org', '000000'), isFalse);
    expect(await store.read(), isNull);
    var now = DateTime(2026, 11, 29, 10);
    final attempt = SignInAttempt('sam@example.org', clock: () => now)..sent();
    expect(attempt.canResend, isFalse);
    for (var i = 0; i < 4; i++) {
      expect(attempt.wrongCode(), CodeCheck.wrong);
    }
    expect(attempt.wrongCode(), CodeCheck.newCodeNeeded);
    now = now.add(const Duration(seconds: 60));
    expect(attempt.canResend, isTrue);
    await c.dispose();
  });

  test('a code asked for too soon is "Too many tries", not an unreachable backend', () async {
    final c = client((r) async => http.Response(
        jsonEncode({
          'code': 429,
          'error_code': 'over_email_send_rate_limit',
          'msg': 'For security purposes, you can only request this after 40 seconds.'
        }),
        429));
    await expectLater(
        c.sendCode('sam@example.org'), throwsA(isA<SyncException>().having((e) => e.failure, 'failure', SyncFailure.tooManyTries)));
    await c.dispose();
  });

  test('an expired sign-in is refreshed without asking', () async {
    await store.write(AccountSignIn(
        session: jsonEncode(_session(expiresAt: 1000)), userId: 'u', email: 'sam@example.org', householdId: 'h'));
    final c = client((r) async => r.url.path == '/auth/v1/token'
        ? http.Response(jsonEncode(_session(expiresAt: inAnHour(), access: 'access-2', refresh: 'refresh-2')), 200)
        : http.Response('{}', 404));
    await c.resume();
    expect(calls.single, 'POST /auth/v1/token?grant_type=refresh_token');
    // The tokens are saved from the auth event, after resume returns: wait
    // for the save rather than a fixed time, which a loaded machine misses.
    final saved = DateTime.now().add(const Duration(seconds: 10));
    while (!(await store.read())!.session.contains('refresh-2') && DateTime.now().isBefore(saved)) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    expect((await store.read())!.session, contains('refresh-2'), reason: 'the new tokens are kept');
    expect((await store.read())!.householdId, 'h');
    await c.dispose();
  });

  test('a refused refresh signs out: "Signed out. Sign in again to keep syncing."', () async {
    await store.write(AccountSignIn(
        session: jsonEncode(_session(expiresAt: 1000)), userId: 'u', email: 'sam@example.org', householdId: 'h'));
    final c = client((r) async => http.Response(
        jsonEncode({'code': 400, 'error_code': 'refresh_token_not_found', 'msg': 'Invalid Refresh Token'}), 400));
    var told = false;
    c.onSignedOut = () => told = true;
    await expectLater(c.resume(), throwsA(isA<SyncException>().having((e) => e.failure, 'failure', SyncFailure.signedOut)));
    expect(told, isTrue);
    expect(await store.read(), isNull, reason: 'the sign-in is forgotten; the setup isn\'t touched');
    await c.dispose();
  });

  test('offline keeps the sign-in', () async {
    await store.write(AccountSignIn(
        session: jsonEncode(_session(expiresAt: 1000)), userId: 'u', email: 'sam@example.org', householdId: 'h'));
    final c = client((r) async => throw const SocketException('no network'));
    await expectLater(c.resume(), throwsA(isA<SyncException>().having((e) => e.failure, 'failure', SyncFailure.unreachable)));
    expect(await store.read(), isNotNull);
    await c.dispose();
  });

  test('the sync device id is a random UUID made once, never the installId', () async {
    final a = await store.deviceId();
    expect(AccountSessionStore.uuidShape.hasMatch(a), isTrue);
    expect(await store.deviceId(), a);
    await store.forgetDeviceId();
    expect(await store.deviceId(), isNot(a));
  });

  test('a call made before resume waits for the saved sign-in, and goes out signed in', () async {
    // Once: two readings of the clock can fall either side of a second.
    final expiresAt = inAnHour();
    await store.write(AccountSignIn(
        session: jsonEncode(_session(expiresAt: expiresAt, access: 'saved')),
        userId: '11111111-1111-4111-8111-111111111111',
        email: 'sam@example.org',
        householdId: 'h'));
    final auth = <String?>[];
    final c = client((r) async {
      if (r.url.path == '/rest/v1/rpc/acct_pull') {
        auth.add(r.headers['Authorization']);
        return http.Response(jsonEncode({'rows': [], 'more': false, 'head': 0}), 200,
            headers: {'content-type': 'application/json'}, request: r);
      }
      return http.Response('{}', 404);
    });
    // Straight after start: the engine may pull before resume() has run.
    await c.pull('d', 0);
    expect(auth.single, contains(_jwt(expiresAt, 'saved').split('.')[1]), reason: 'the user\'s token, not the publishable key');
    await c.dispose();
  });

  group('the backend\'s schema (account 3.7, D9)', () {
    /// A project answering the schema functions in [answers] (name → body).
    http.Client project(Map<String, Object?> answers) => MockClient((r) async {
          final name = r.url.pathSegments.last;
          if (answers.containsKey(name)) return http.Response(jsonEncode(answers[name]), 200);
          return http.Response(jsonEncode({'code': 'PGRST202', 'message': 'Could not find the function'}), 404);
        });

    test('acct_schema_version 2: ready', () async {
      expect(await AccountBackend.check('https://p.example', 'pk', client: project({'acct_schema_version': 2})), isNull);
    });

    test('only hs_schema_version (not yet renamed): needs updating, after one more probe', () async {
      final asked = <String>[];
      final client = MockClient((r) async {
        asked.add(r.url.pathSegments.last);
        if (r.url.pathSegments.last == 'hs_schema_version') return http.Response('1', 200);
        return http.Response(jsonEncode({'code': 'PGRST202'}), 404);
      });
      expect(await AccountBackend.check('https://p.example', 'pk', client: client), BackendProblem.needsUpdate);
      expect(asked, ['acct_schema_version', 'hs_schema_version']);
    });

    test('neither: not set up', () async {
      expect(await AccountBackend.check('https://p.example', 'pk', client: project({})), BackendProblem.notSetUp);
    });

    test('an older acct schema: needs updating', () async {
      expect(await AccountBackend.check('https://p.example', 'pk', client: project({'acct_schema_version': 1})),
          BackendProblem.needsUpdate);
    });

    test('the client calls the acct_* functions, the account-files bucket and the new function slugs', () {
      final src = File('lib/account/account_client.dart').readAsStringSync();
      for (final name in ["'acct_register_device'", "'acct_push'", "'acct_pull'", "'acct-head-", "'acct_heads'",
          "'account-files'", '/functions/v1/account-upload', "'account-delete-data'"]) {
        expect(src, contains(name));
      }
      for (final old in ["'hs_", "'hs-head", 'household-files', 'household-upload', 'delete-household']) {
        expect(src, isNot(contains(old)), reason: old);
      }
    });
  });
}

// Household sync's sign-in and session (household-sync design D3; task 4.2),
// against a fake Supabase Auth.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nightingale_tv/data/app_storage.dart';
import 'package:nightingale_tv/household_sync/backend.dart';
import 'package:nightingale_tv/household_sync/household_sync_client.dart';
import 'package:nightingale_tv/household_sync/session_store.dart';
import 'package:nightingale_tv/household_sync/sync_api.dart';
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
  late HouseholdSessionStore store;
  final calls = <String>[];

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('hs_client');
    storage = await AppStorage.at(dir);
    store = HouseholdSessionStore(storage);
    calls.clear();
  });

  tearDown(() async {
    await storage.flush();
    await dir.delete(recursive: true);
  });

  HouseholdSyncClient client(Future<http.Response> Function(http.Request r) answer) =>
      HouseholdSyncClient(_backend, store, httpClient: MockClient((r) {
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
    await store.write(HouseholdSignIn(
        session: jsonEncode(_session(expiresAt: 1000)), userId: 'u', email: 'sam@example.org', householdId: 'h'));
    final c = client((r) async => r.url.path == '/auth/v1/token'
        ? http.Response(jsonEncode(_session(expiresAt: inAnHour(), access: 'access-2', refresh: 'refresh-2')), 200)
        : http.Response('{}', 404));
    await c.resume();
    expect(calls.single, 'POST /auth/v1/token?grant_type=refresh_token');
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect((await store.read())!.session, contains('refresh-2'), reason: 'the new tokens are kept');
    expect((await store.read())!.householdId, 'h');
    await c.dispose();
  });

  test('a refused refresh signs out: "Signed out. Sign in again to keep syncing."', () async {
    await store.write(HouseholdSignIn(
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
    await store.write(HouseholdSignIn(
        session: jsonEncode(_session(expiresAt: 1000)), userId: 'u', email: 'sam@example.org', householdId: 'h'));
    final c = client((r) async => throw const SocketException('no network'));
    await expectLater(c.resume(), throwsA(isA<SyncException>().having((e) => e.failure, 'failure', SyncFailure.unreachable)));
    expect(await store.read(), isNotNull);
    await c.dispose();
  });

  test('the sync device id is a random UUID made once, never the installId', () async {
    final a = await store.deviceId();
    expect(HouseholdSessionStore.uuidShape.hasMatch(a), isTrue);
    expect(await store.deviceId(), a);
    await store.forgetDeviceId();
    expect(await store.deviceId(), isNot(a));
  });
}

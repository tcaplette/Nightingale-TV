import 'dart:math';

import '../data/app_storage.dart';
import 'backend.dart';

/// The household's sign-in on this device (household-sync design D3).
class HouseholdSignIn {
  const HouseholdSignIn({required this.session, required this.userId, required this.email, required this.householdId});

  /// The Supabase session as its JSON text (access and refresh tokens).
  final String session;
  final String userId;
  final String email;

  /// The household this account owns, once registered (empty before).
  final String householdId;

  HouseholdSignIn copyWith({String? session, String? householdId}) => HouseholdSignIn(
      session: session ?? this.session, userId: userId, email: email, householdId: householdId ?? this.householdId);

  Map<String, Object?> toJson() => {'session': session, 'userId': userId, 'email': email, 'householdId': householdId};

  static HouseholdSignIn? fromJson(Object? j) {
    if (j is! Map) return null;
    final s = j['session'], u = j['userId'], e = j['email'];
    if (s is! String || u is! String || e is! String) return null;
    return HouseholdSignIn(session: s, userId: u, email: e, householdId: j['householdId'] as String? ?? '');
  }
}

/// Household sync's files on this device, in `household_sync/` at the top of
/// the data folder: never in a profile's folder, so a backup (which reads
/// only the files it names) never holds them, and a restore (which replaces
/// `profiles/` and `logos/`) keeps them. Android system backup copies only
/// `backups/cloud/`, so they aren't there either.
///   session.json  the sign-in (private)
///   device.json   this device's sync id
///   backend.json  the user's own backend (HouseholdBackend)
///   state.json    what was last synced (SyncState)
///   outbox.json   changes waiting to be sent (Outbox)
class HouseholdSessionStore {
  HouseholdSessionStore(this.storage);

  static const sessionFile = '${HouseholdBackend.folder}/session.json';
  static const deviceFile = '${HouseholdBackend.folder}/device.json';

  final AppStorage storage;

  Future<HouseholdSignIn?> read() async => HouseholdSignIn.fromJson(await storage.readJson(sessionFile));

  Future<void> write(HouseholdSignIn signIn) => storage.writeJson(sessionFile, signIn.toJson(), private: true);

  Future<void> clear() => storage.delete(sessionFile);

  /// This device's sync id (a random UUID v4), made on first use. Never the
  /// profiles' media-server device id (`installId`), which stays on the device.
  Future<String> deviceId() async {
    final j = await storage.readJson(deviceFile);
    if (j is Map && j['id'] is String && uuidShape.hasMatch(j['id'] as String)) return j['id'] as String;
    final id = newUuid();
    await storage.writeJson(deviceFile, {'id': id});
    return id;
  }

  /// A new device id: signing out and in again joins as a new device.
  Future<void> forgetDeviceId() => storage.delete(deviceFile);

  static final uuidShape = RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$');

  static String newUuid([Random? random]) {
    final r = random ?? Random.secure();
    final b = List<int>.generate(16, (_) => r.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    final h = [for (final x in b) x.toRadixString(16).padLeft(2, '0')].join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
  }
}

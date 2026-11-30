import '../l10n/tr.dart';
import '../ui/format.dart';
import 'backend.dart';
import 'sync_api.dart';
import 'sync_engine.dart';

// What Household sync's screens and the web admin say (household-sync).

/// When something last synced, as the screens say it: "just now", "5 minutes
/// ago", "2 hours ago", else the date and time.
String householdSyncWhen(DateTime t, {DateTime? now}) {
  final age = (now ?? DateTime.now()).difference(t);
  if (age < const Duration(minutes: 1)) return tr.householdSyncJustNow;
  if (age < const Duration(hours: 1)) return tr.householdSyncMinutesAgo(age.inMinutes);
  if (age < const Duration(hours: 24)) return tr.householdSyncHoursAgo(age.inHours);
  return formatMoment(t.toLocal());
}

/// The status line while signed in (household-sync "Household sync status").
String householdSyncStatusText(SyncStatus st, {required bool ownBackend}) => switch (st.phase) {
      SyncPhase.idle => st.syncedAt == null ? tr.householdSyncNotYet : tr.householdSyncSynced(householdSyncWhen(st.syncedAt!)),
      SyncPhase.sending => tr.householdSyncSending(st.waiting),
      SyncPhase.unreachable => tr.householdSyncCantReach(st.waiting),
      SyncPhase.full => switch (st.full) {
          SyncFailure.limitFiles => tr.householdSyncFullFiles,
          SyncFailure.limitDevices => tr.householdSyncFullDevices,
          _ => tr.householdSyncFullRecords,
        },
      SyncPhase.waitingForUndo => tr.householdSyncWaitingUndo,
      SyncPhase.needsUpdate => ownBackend ? '${tr.householdSyncNeedsUpdate} ${tr.householdSyncNeedsUpdateOwn}' : tr.householdSyncNeedsUpdate,
      SyncPhase.signedOut => tr.householdSyncSignedOutRefused,
    };

/// Why an entered backend wasn't kept.
String householdSyncBackendProblem(BackendProblem p) => switch (p) {
      BackendProblem.secretKey => tr.householdSyncSecretKey,
      BackendProblem.unreachable => tr.householdSyncUnreachable,
      BackendProblem.notSetUp => tr.householdSyncNotSetUp,
      BackendProblem.needsUpdate => '${tr.householdSyncNeedsUpdate} ${tr.householdSyncNeedsUpdateOwn}',
    };

String householdSyncDeviceKind(String kind) => switch (kind) {
      'tv' => tr.householdSyncKindTv,
      'phone' => tr.householdSyncKindPhone,
      'server' => tr.householdSyncKindServer,
      _ => tr.householdSyncKindLinux,
    };

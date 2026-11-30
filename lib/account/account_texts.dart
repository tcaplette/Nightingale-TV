import '../l10n/tr.dart';
import '../ui/format.dart';
import 'backend.dart';
import 'sync_api.dart';
import 'sync_engine.dart';

// What Account's screens and the web admin say (account).

/// When something last synced, as the screens say it: "just now", "5 minutes
/// ago", "2 hours ago", else the date and time.
String accountWhen(DateTime t, {DateTime? now}) {
  final age = (now ?? DateTime.now()).difference(t);
  if (age < const Duration(minutes: 1)) return tr.accountJustNow;
  if (age < const Duration(hours: 1)) return tr.accountMinutesAgo(age.inMinutes);
  if (age < const Duration(hours: 24)) return tr.accountHoursAgo(age.inHours);
  return formatMoment(t.toLocal());
}

/// The status line while signed in (household-sync "Account status").
String accountStatusText(SyncStatus st, {required bool ownBackend}) => switch (st.phase) {
      SyncPhase.idle => st.syncedAt == null ? tr.accountNotYet : tr.accountSynced(accountWhen(st.syncedAt!)),
      SyncPhase.sending => tr.accountSending(st.waiting),
      SyncPhase.unreachable => tr.accountCantReach(st.waiting),
      SyncPhase.full => switch (st.full) {
          SyncFailure.limitFiles => tr.accountFullFiles,
          SyncFailure.limitDevices => tr.accountFullDevices,
          _ => tr.accountFullRecords,
        },
      SyncPhase.waitingForUndo => tr.accountWaitingUndo,
      SyncPhase.needsUpdate => ownBackend ? '${tr.accountNeedsUpdate} ${tr.accountNeedsUpdateOwn}' : tr.accountNeedsUpdate,
      SyncPhase.signedOut => tr.accountSignedOutRefused,
    };

/// What a failed Account request says (the screens and the web admin).
String accountFailureText(SyncFailure f, {required bool ownBackend}) => switch (f) {
      SyncFailure.limitDevices => tr.accountFullDevices,
      SyncFailure.limitFiles => tr.accountFullFiles,
      SyncFailure.limitRecords => tr.accountFullRecords,
      SyncFailure.needsUpdate => ownBackend ? '${tr.accountNeedsUpdate} ${tr.accountNeedsUpdateOwn}' : tr.accountNeedsUpdate,
      SyncFailure.signedOut || SyncFailure.deviceRemoved => tr.accountSignedOutRefused,
      SyncFailure.tooManyTries => tr.sharingTooManyTries,
      _ => tr.accountUnreachable,
    };

/// Why an entered backend wasn't kept.
String accountBackendProblem(BackendProblem p) => switch (p) {
      BackendProblem.secretKey => tr.accountSecretKey,
      BackendProblem.unreachable => tr.accountUnreachable,
      BackendProblem.notSetUp => tr.accountNotSetUp,
      BackendProblem.needsUpdate => '${tr.accountNeedsUpdate} ${tr.accountNeedsUpdateOwn}',
      BackendProblem.official => tr.accountNoBackend,
    };

String accountDeviceKind(String kind) => switch (kind) {
      'tv' => tr.accountKindTv,
      'phone' => tr.accountKindPhone,
      'server' => tr.accountKindServer,
      _ => tr.accountKindLinux,
    };

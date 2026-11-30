import 'package:flutter/widgets.dart';

import '../../account/account.dart';
import '../../account/account_build.dart';
import '../../account/account_texts.dart';
import '../../account/backend.dart';
import '../../account/sync_api.dart';
import '../../backup/backup_archive.dart';
import '../../l10n/tr.dart';
import '../../sharing/sign_in_attempt.dart';
import '../widgets/email_code_steps.dart';

/// The onboarding's two screens (account D4).
enum AccountPanel {
  /// Sign in: Nightingale TV's backend, with an email and a code.
  signIn,

  /// Your own Supabase: the project's URL and key, then an email and password.
  own,
}

/// Where a screen is: Sign in has email then code; Your own Supabase has
/// backend (URL and key) then password.
enum AccountStep { email, code, backend, password }

/// The steps of signing in, shared by the onboarding modal and the Account
/// screen while signed out (account D4): Continue does the step's next thing
/// (send the code, check the code, check the backend, sign in or make the
/// account), Back goes to the previous step. Join choices go to [account].
class AccountFlow extends ChangeNotifier {
  AccountFlow(this.account, {this.confirmLeave}) {
    panel = account.kind.offersSignIn && !(account.backend?.own ?? false) ? AccountPanel.signIn : AccountPanel.own;
    step = panel == AccountPanel.signIn ? AccountStep.email : AccountStep.backend;
    final b = account.backend?.own == true ? account.backend : AccountBackend.prefill;
    if (b != null) {
      url.text = b.url;
      key.text = b.key;
    }
  }

  final Account account;

  /// Asked before this device leaves the backend it's signed in to (Account →
  /// Backend while signed in): false keeps it.
  final Future<bool> Function()? confirmLeave;

  late AccountPanel panel;
  late AccountStep step;
  bool busy = false;

  /// What went wrong, in the error colour; [note] is what to know (Forgot
  /// your password?, Check your email).
  String? error;
  String? note;

  /// Create account rather than Sign in, on the password step.
  bool creating = false;

  late final codes = EmailCodeAttempt(onTick: notifyListeners);
  final url = TextEditingController();
  final key = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  final password2 = TextEditingController();

  /// Whether the other screen can be reached from this one ([switchPanel]):
  /// official builds, on a first step.
  bool get canSwitch =>
      account.kind == AccountBuild.official &&
      (step == AccountStep.email || step == AccountStep.backend) &&
      // Signed in on Nightingale TV's backend already: Backend offers only
      // the user's own.
      !(account.stage == AccountStage.signedIn && panel == AccountPanel.own && !(account.backend?.own ?? false));

  /// Whether Back goes to a previous step here.
  bool get canGoBack => step == AccountStep.code || step == AccountStep.password;

  /// Whether the last try couldn't reach the backend (Play's Try again).
  bool offline = false;

  /// Account → Backend: the Your own Supabase screen first.
  void startOnOwn() {
    panel = AccountPanel.own;
    step = AccountStep.backend;
    _clear();
    notifyListeners();
  }

  void switchPanel() {
    if (!canSwitch) return;
    panel = panel == AccountPanel.signIn ? AccountPanel.own : AccountPanel.signIn;
    step = panel == AccountPanel.signIn ? AccountStep.email : AccountStep.backend;
    _clear();
    notifyListeners();
  }

  /// Back to the previous step; false on a first step.
  bool back() {
    if (!canGoBack) return false;
    step = step == AccountStep.code ? AccountStep.email : AccountStep.backend;
    _clear();
    notifyListeners();
    return true;
  }

  void setCreating(bool value) {
    creating = value;
    password2.clear();
    _clear();
    notifyListeners();
  }

  /// The address and key pasted on a phone or computer: in the fields, kept
  /// only once Continue checks them.
  void entered(String typedUrl, String typedKey) {
    url.text = typedUrl;
    key.text = typedKey;
    _clear();
    notifyListeners();
  }

  void forgot() {
    error = null;
    note = tr.accountForgotBody;
    notifyListeners();
  }

  void _clear() {
    error = null;
    note = null;
    offline = false;
  }

  /// Continue.
  Future<void> next() => switch (step) {
        AccountStep.email => _sendCode(),
        AccountStep.code => _verify(),
        AccountStep.backend => _checkBackend(),
        AccountStep.password => _password(),
      };

  /// Sends a new code (the code step's Send a new code).
  Future<void> resend() => _sendCode();

  /// Use another email: back to the email step.
  void otherEmail() {
    step = AccountStep.email;
    _clear();
    notifyListeners();
  }

  Future<void> _run(Future<void> Function() work) async {
    if (busy) return;
    busy = true;
    _clear();
    notifyListeners();
    try {
      await work();
    } on SyncException catch (e) {
      offline = e.failure == SyncFailure.unreachable;
      error = failureText(e.failure);
    } on BackupException catch (e) {
      error = e.message;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  /// What a failed request says while signing in.
  String failureText(SyncFailure f) => switch (f) {
        SyncFailure.unreachable || SyncFailure.badAnswer => tr.accountOffline,
        SyncFailure.tooManyTries => tr.sharingTooManyTries,
        _ => accountFailureText(f, ownBackend: account.backend?.own ?? true),
      };

  Future<bool> _mayLeave() async =>
      account.stage != AccountStage.signedIn || (await confirmLeave?.call() ?? true);

  Future<void> _sendCode() async {
    if (codes.emailProblem() case final problem?) {
      error = problem;
      notifyListeners();
      return;
    }
    await _run(() async {
      // Nightingale TV's backend: an own one kept here goes first.
      if (account.backend?.own ?? false) {
        if (!await _mayLeave()) return;
        await account.useBuildBackend();
      }
      await account.sendCode(codes.typedEmail);
      codes.sent();
      step = AccountStep.code;
    });
  }

  Future<void> _verify() async {
    final attempt = codes.attempt;
    if (attempt == null || attempt.needsNewCode) return;
    final code = codes.typedCode;
    await _run(() async {
      final ok = code != null && await account.verifyCode(attempt.email, code);
      if (!ok) {
        error = codes.wrongCode();
        return;
      }
      codes.signedIn();
    });
  }

  Future<void> _checkBackend() async {
    if (account.stage == AccountStage.signedIn && !await _mayLeave()) return;
    await _run(() async {
      final problem = await account.useOwnBackend(url.text, key.text);
      if (problem != null) {
        error = accountBackendProblem(problem);
        return;
      }
      step = AccountStep.password;
    });
  }

  Future<void> _password() async {
    final e = email.text.trim();
    if (!SignInAttempt.looksLikeEmail(e)) {
      error = tr.sharingNotAnEmail;
      notifyListeners();
      return;
    }
    if (creating) {
      if (password.text.length < 8) {
        error = tr.accountWeakPassword;
        notifyListeners();
        return;
      }
      if (password.text != password2.text) {
        error = tr.accountPasswordsDiffer;
        notifyListeners();
        return;
      }
    }
    await _run(() async {
      final outcome = await account.signInWithPassword(e, password.text, create: creating);
      switch (outcome) {
        case PasswordOutcome.signedIn:
          // The modal may have closed (and disposed this) already.
          if (!_disposed) {
            password.clear();
            password2.clear();
          }
        case PasswordOutcome.wrongPassword:
          error = tr.accountWrongPassword;
        case PasswordOutcome.emailTaken:
          error = tr.accountEmailTaken;
          creating = false;
          password2.clear();
        case PasswordOutcome.weakPassword:
          error = tr.accountWeakPassword;
        case PasswordOutcome.confirmEmail:
          note = tr.accountConfirmEmail;
          creating = false;
          password2.clear();
      }
    });
  }

  /// Use the household from your account, or Replace it (D14 of the archived
  /// household-sync design): an undo point first.
  Future<void> join({required bool useAccount}) =>
      _run(() => useAccount ? account.joinUseAccount() : account.joinReplace());

  Future<void> cancelJoin() => _run(account.cancelJoin);

  bool _disposed = false;

  /// A sign-in closes the modal (and so disposes this) while its request is
  /// still finishing: nothing is redrawn after that.
  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    codes.dispose();
    for (final c in [url, key, email, password, password2]) {
      c.dispose();
    }
    super.dispose();
  }
}

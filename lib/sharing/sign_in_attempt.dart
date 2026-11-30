// No dart:io or Supabase here: the web admin imports it (household-sync).

enum CodeCheck { ok, wrong, newCodeNeeded }

/// The email-code step's rules (share-accounts, "Setting up sharing"):
/// "Send a new code" after 60 seconds, a new code after 5 wrong ones.
class SignInAttempt {
  SignInAttempt(this.email, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  static const resendAfter = Duration(seconds: 60);
  static const maxWrong = 5;

  final String email;
  final DateTime Function() _clock;
  DateTime? _sentAt;
  int _wrong = 0;

  int get wrong => _wrong;
  bool get needsNewCode => _wrong >= maxWrong;

  void sent() {
    _sentAt = _clock();
    _wrong = 0;
  }

  /// How long until "Send a new code" is available (zero when it is).
  Duration get resendIn {
    final at = _sentAt;
    if (at == null) return Duration.zero;
    final left = resendAfter - _clock().difference(at);
    return left.isNegative ? Duration.zero : left;
  }

  bool get canResend => resendIn == Duration.zero;

  CodeCheck wrongCode() {
    _wrong++;
    return needsNewCode ? CodeCheck.newCodeNeeded : CodeCheck.wrong;
  }

  /// A plausible email address: something@something.something.
  static bool looksLikeEmail(String s) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(s.trim());
}

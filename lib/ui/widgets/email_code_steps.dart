import 'dart:async';

import 'package:flutter/material.dart';

import '../../l10n/tr.dart';
import '../../sharing/share_client.dart' show CodeCheck, SignInAttempt;
import '../../theme/tv_theme.dart';
import 'directional_icons.dart';
import 'tv_focus.dart';

/// The email and 6-digit code steps that Sharing and Account both sign
/// in with (2026-11-29-household-sync design D3): the same rules (a new code after 60
/// seconds, a new code needed after 5 wrong ones), fields and buttons. Each
/// screen keeps its own steps and its own requests; this holds what the
/// steps share.
class EmailCodeAttempt {
  EmailCodeAttempt({required this.onTick});

  /// Redraws the screen while "Send a new code" counts down.
  final VoidCallback onTick;

  final email = TextEditingController();
  final code = TextEditingController();
  SignInAttempt? attempt;
  Timer? _ticker;

  /// Why the typed email can't be used, or null.
  String? emailProblem() => SignInAttempt.looksLikeEmail(email.text) ? null : tr.sharingNotAnEmail;

  String get typedEmail => email.text.trim();

  /// The code was sent to [typedEmail]: the code step, counting down.
  void sent() {
    final e = typedEmail;
    code.clear();
    attempt = (attempt?.email == e ? attempt : SignInAttempt(e))!..sent();
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (t) {
      if (attempt?.canResend ?? true) t.cancel();
      onTick();
    });
  }

  /// The typed code, without spaces, when it's six digits.
  String? get typedCode {
    final c = code.text.replaceAll(RegExp(r'\s'), '');
    return RegExp(r'^\d{6}$').hasMatch(c) ? c : null;
  }

  /// A wrong code: what to say.
  String wrongCode() => attempt!.wrongCode() == CodeCheck.newCodeNeeded ? tr.sharingTooManyWrong : tr.sharingWrongCode;

  void signedIn() => _ticker?.cancel();

  void reset() {
    _ticker?.cancel();
    attempt = null;
    email.clear();
    code.clear();
  }

  void dispose() {
    _ticker?.cancel();
    email.dispose();
    code.dispose();
  }
}

/// A line under a step: what went wrong, in the error colour.
class StepNote extends StatelessWidget {
  const StepNote(this.text, {super.key, this.error = false});

  final String text;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final g = context.guide;
    return Text(text, style: g.body(28, weight: error ? FontWeight.w600 : FontWeight.w500, color: error ? g.nowLine : g.textDim));
  }
}

/// "What's your email?": the field, Send a code and Cancel. With
/// [buttons] false (the onboarding modal), the footer's Continue sends it.
List<Widget> emailCodeEmailStep(BuildContext context, EmailCodeAttempt a,
    {required String? error,
    required VoidCallback onSend,
    required VoidCallback onCancel,
    String? prompt,
    bool buttons = true,
    bool autofocus = true}) {
  final g = context.guide;
  return [
    Text(prompt ?? tr.sharingEmailPrompt, style: g.body(30)),
    const SizedBox(height: 24),
    TvTextField(
      controller: a.email,
      leftToRight: true,
      label: tr.sharingEmailLabel,
      keyboardType: TextInputType.emailAddress,
      autofocus: autofocus,
      onSubmitted: (_) => onSend(),
    ),
    if (error != null) ...[const SizedBox(height: 16), StepNote(error, error: true)],
    if (buttons) ...[
      const SizedBox(height: 28),
      _StepButtons(children: [
        TvButton(label: tr.sharingSendCode, icon: Icons.send, onPressed: onSend),
        TvButton(label: tr.cancel, onPressed: onCancel),
      ]),
    ],
  ];
}

/// "We sent a code to …": the code field, Sign in, Send a new code (after
/// 60 s) and Use another email. With [signInButton] false (the onboarding
/// modal), the footer's Continue signs in.
List<Widget> emailCodeCodeStep(BuildContext context, EmailCodeAttempt a,
    {required String? error,
    required bool busy,
    required VoidCallback onVerify,
    required VoidCallback onSend,
    required VoidCallback onOtherEmail,
    bool signInButton = true,
    bool autofocus = true}) {
  final g = context.guide;
  final attempt = a.attempt!;
  final wait = attempt.resendIn.inSeconds;
  return [
    Text(tr.sharingCodeSent(attempt.email), style: g.body(30)),
    const SizedBox(height: 24),
    if (!attempt.needsNewCode)
      TvTextField(
        controller: a.code,
        leftToRight: true,
        label: tr.sharingCodeLabel,
        keyboardType: TextInputType.number,
        autofocus: autofocus,
        onSubmitted: (_) => onVerify(),
      ),
    if (error != null) ...[const SizedBox(height: 16), StepNote(error, error: true)],
    const SizedBox(height: 28),
    _StepButtons(children: [
      if (!attempt.needsNewCode && signInButton) TvButton(label: tr.signIn, icon: DirectionalIcons.login, onPressed: onVerify),
      TvButton(
        label: attempt.canResend ? tr.sharingSendNewCode : tr.sharingSendNewCodeIn(wait),
        icon: Icons.refresh,
        autofocus: attempt.needsNewCode && autofocus,
        onPressed: attempt.canResend ? onSend : null,
      ),
      TvButton(label: tr.sharingOtherEmail, onPressed: busy ? null : onOtherEmail),
    ]),
  ];
}

/// The steps' buttons, at the end, wrapping onto another line when they don't
/// fit (the code step's three, with a long translation, on a TV's canvas).
class _StepButtons extends StatelessWidget {
  const _StepButtons({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        child: Wrap(alignment: WrapAlignment.end, spacing: 20, runSpacing: 16, children: children),
      );
}

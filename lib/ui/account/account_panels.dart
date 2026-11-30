import 'dart:async';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../account/account.dart';
import '../../account/account_build.dart';
import '../../account/backend_form.dart';
import '../../l10n/tr.dart';
import '../../theme/tv_theme.dart';
import '../widgets/directional_icons.dart';
import '../widgets/email_code_steps.dart';
import '../widgets/screen_layout.dart';
import '../widgets/tv_focus.dart';
import 'account_flow.dart';

/// The onboarding's screens and the join choice (account D4), drawn from an
/// [AccountFlow]: the Sign in screen (Nightingale TV's backend, email and
/// code), the Your own Supabase screen (URL and key, then email and
/// password) and the join choice. The onboarding modal and the Account screen
/// (signed out) both show them, so the two can't drift apart. Every step
/// works with a D-pad, an air mouse and touch, and upright.
class AccountFlowView extends StatelessWidget {
  const AccountFlowView({super.key, required this.flow, required this.showSkip, this.onSkip});

  final AccountFlow flow;

  /// Skip in the footer (the modal, not on Play).
  final bool showSkip;
  final VoidCallback? onSkip;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([flow, flow.account]),
        builder: (context, _) {
          final joining = flow.account.stage == AccountStage.choosingJoin;
          final Widget panel = joining
              ? JoinPanel(flow: flow)
              : flow.panel == AccountPanel.signIn
                  ? SignInPanel(flow: flow)
                  : OwnSupabasePanel(flow: flow);
          // A new subtree per step, so its own field or button takes focus.
          return KeyedSubtree(
            key: ValueKey(joining ? 'join' : (flow.panel, flow.step, flow.creating)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              panel,
              if (!joining) ...[const SizedBox(height: 36), _footer(context)],
            ]),
          );
        },
      );

  /// Continue (focused), Skip (not on Play) and the way to the other screen
  /// (official builds only). On Play, a backend that can't be reached makes
  /// Continue "Try again".
  Widget _footer(BuildContext context) {
    final retry = flow.offline && flow.account.kind == AccountBuild.play;
    final codeLocked = flow.step == AccountStep.code && (flow.codes.attempt?.needsNewCode ?? false);
    return _Buttons(children: [
      TvButton(
        label: retry
            ? tr.onboardingTryAgain
            : flow.step == AccountStep.password
                ? (flow.creating ? tr.accountCreate : tr.signIn)
                : tr.onboardingContinue,
        icon: retry ? Icons.refresh : Icons.arrow_forward,
        autofocus: !codeLocked,
        onPressed: flow.busy || codeLocked ? null : flow.next,
      ),
      if (showSkip) TvButton(label: tr.onboardingSkip, onPressed: flow.busy ? null : onSkip),
      if (flow.canSwitch)
        TvButton(
          label: flow.panel == AccountPanel.signIn ? tr.accountUseOwnBackend : tr.accountUseOfficial,
          icon: flow.panel == AccountPanel.signIn ? Icons.dns : Icons.cloud,
          onPressed: flow.busy ? null : flow.switchPanel,
        ),
    ]);
  }
}

Widget _title(BuildContext context, String text) => Text(text, style: context.guide.display(44, weight: FontWeight.w800));

Widget _body(BuildContext context, String text, {bool dim = false, bool accent = false}) {
  final g = context.guide;
  return Text(text,
      style: g.body(28, weight: accent ? FontWeight.w700 : FontWeight.w500, color: accent ? g.accent : dim ? g.textDim : null));
}

/// What an account gives (the same four lines on both screens), where it's
/// stored ([own]: the user's own Supabase), and what never is.
List<Widget> _features(BuildContext context, AccountFlow flow, {required bool own}) {
  final g = context.guide;
  Widget line(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
              padding: const EdgeInsetsDirectional.only(top: 4, end: 16),
              child: Icon(Icons.check_circle, size: 30, color: g.accent)),
          Expanded(child: Text(text, style: g.body(28))),
        ]),
      );
  return [
    line(tr.accountFeatureEverywhere),
    line(tr.accountFeatureContinue),
    line(tr.accountFeatureNewTv),
    line(tr.accountFeatureLive),
    const SizedBox(height: 10),
    _body(context, own ? tr.accountStoredOwn : tr.accountStoredOfficial, dim: true),
    const SizedBox(height: 12),
    _body(context, tr.accountIntroNever, accent: true),
    if (flow.account.kind.canSkip) ...[const SizedBox(height: 12), _body(context, tr.accountOptOut, dim: true)],
  ];
}

/// Why the device was signed out without asking, once.
List<Widget> _signedOutNote(AccountFlow flow) => [
      if (flow.account.signedOutBecause case final why?) ...[
        StepNote(why == SignedOutBecause.removed ? tr.accountRemoved : tr.accountSignedOutRefused, error: true),
        const SizedBox(height: 20),
      ],
    ];

List<Widget> _notes(AccountFlow flow) => [
      if (flow.error != null) ...[const SizedBox(height: 16), StepNote(flow.error!, error: true)],
      if (flow.note != null) ...[const SizedBox(height: 16), StepNote(flow.note!)],
      if (flow.busy) ...[const SizedBox(height: 16), StepNote(tr.accountChecking)],
    ];

Widget _column(List<Widget> children) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);

/// The Sign in screen: what an account gives, "Stored on Nightingale TV's
/// backend…", then the email, then the 6-digit code sent to it.
class SignInPanel extends StatelessWidget {
  const SignInPanel({super.key, required this.flow});

  final AccountFlow flow;

  @override
  Widget build(BuildContext context) => _column(flow.step == AccountStep.code
      ? [
          _title(context, tr.accountSignInTitle),
          const SizedBox(height: 20),
          ...emailCodeCodeStep(context, flow.codes,
              error: flow.error,
              busy: flow.busy,
              onVerify: flow.next,
              onSend: flow.resend,
              onOtherEmail: flow.otherEmail,
              signInButton: false,
              autofocus: false),
        ]
      : [
          _title(context, tr.accountSignInTitle),
          const SizedBox(height: 20),
          ..._signedOutNote(flow),
          ..._features(context, flow, own: false),
          const SizedBox(height: 28),
          ...emailCodeEmailStep(context, flow.codes,
              error: flow.error, onSend: flow.next, onCancel: () {}, buttons: false, autofocus: false),
          if (flow.busy) ...[const SizedBox(height: 16), StepNote(tr.accountChecking)],
        ]);
}

/// The Your own Supabase screen: the same features, "Stored on your own
/// Supabase project…", the project's URL and publishable key (typed, or
/// pasted on a phone or computer), then an email and password on that
/// project (D14). No email is sent.
class OwnSupabasePanel extends StatelessWidget {
  const OwnSupabasePanel({super.key, required this.flow});

  final AccountFlow flow;

  @override
  Widget build(BuildContext context) => _column(flow.step == AccountStep.password ? _password(context) : _backend(context));

  List<Widget> _backend(BuildContext context) => [
        _title(context, tr.accountBackendTitle),
        const SizedBox(height: 20),
        ..._signedOutNote(flow),
        ..._features(context, flow, own: true),
        const SizedBox(height: 28),
        _body(context, tr.accountOwnBackendIntro),
        const SizedBox(height: 8),
        _body(context, tr.accountNoBackend, dim: true),
        const SizedBox(height: 24),
        TvTextField(controller: flow.url, leftToRight: true, label: tr.accountBackendAddress, keyboardType: TextInputType.url),
        const SizedBox(height: 16),
        TvTextField(controller: flow.key, leftToRight: true, label: tr.accountBackendKey, onSubmitted: (_) => flow.next()),
        ..._notes(flow),
        const SizedBox(height: 24),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TvButton(label: tr.useYourPhone, icon: Icons.phone_android, onPressed: () => _fromPhone(context)),
        ),
      ];

  Future<void> _fromPhone(BuildContext context) async {
    final entered = await showDialog<(String, String)>(
      context: context,
      barrierColor: Colors.black87,
      builder: (_) => const BackendFormDialog(),
    );
    if (entered != null) flow.entered(entered.$1, entered.$2);
  }

  /// Sign in by default; Create account asks for the password twice and 8
  /// characters; Forgot your password? says where to reset it.
  List<Widget> _password(BuildContext context) => [
        _title(context, tr.accountBackendTitle),
        const SizedBox(height: 20),
        _body(context, tr.accountPasswordIntro),
        if (flow.account.backend case final b?) ...[const SizedBox(height: 12), _body(context, tr.accountBackendIs(b.address), dim: true)],
        const SizedBox(height: 24),
        TvTextField(
            controller: flow.email, leftToRight: true, label: tr.sharingEmailLabel, keyboardType: TextInputType.emailAddress),
        const SizedBox(height: 16),
        TvTextField(
            controller: flow.password,
            leftToRight: true,
            obscure: true,
            label: tr.accountPassword,
            onSubmitted: flow.creating ? null : (_) => flow.next()),
        if (flow.creating) ...[
          const SizedBox(height: 16),
          TvTextField(
              controller: flow.password2,
              leftToRight: true,
              obscure: true,
              label: tr.accountPasswordAgain,
              onSubmitted: (_) => flow.next()),
        ],
        ..._notes(flow),
        const SizedBox(height: 24),
        _Buttons(children: [
          TvButton(
              label: flow.creating ? tr.accountHaveAccount : tr.accountCreate,
              icon: flow.creating ? DirectionalIcons.login : Icons.person_add,
              onPressed: flow.busy ? null : () => flow.setCreating(!flow.creating)),
          if (!flow.creating) TvButton(label: tr.accountForgot, icon: Icons.help_outline, onPressed: flow.forgot),
        ]),
      ];
}

/// "This TV has its own setup": Use the household from your account
/// (focused) or Replace it with this TV's setup, each side's profiles and
/// channels named, and Cancel.
class JoinPanel extends StatelessWidget {
  const JoinPanel({super.key, required this.flow});

  final AccountFlow flow;

  @override
  Widget build(BuildContext context) {
    final c = flow.account.joinChoice;
    final g = context.guide;
    final server = flow.account.serverMode;
    Widget side(String title, List<String> profiles, int channels, Widget button) => Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: g.cell,
            borderRadius: BorderRadius.circular(g.radius * 2),
            border: Border.all(color: g.cellBorder, width: 2),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: g.body(28, weight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text(tr.accountSide(profiles.join(', '), channels), style: g.body(26, color: g.textDim)),
            const SizedBox(height: 20),
            button,
          ]),
        );
    final replace = server ? tr.accountJoinReplaceServer : tr.accountJoinReplace;
    return _column([
      _title(context, tr.accountJoinTitle),
      const SizedBox(height: 20),
      _body(context, tr.accountJoinBody),
      if (flow.error != null) ...[const SizedBox(height: 16), StepNote(flow.error!, error: true)],
      const SizedBox(height: 28),
      if (c != null) ...[
        side(
            tr.accountJoinAccount,
            c.accountProfiles,
            c.accountChannels,
            TvButton(
                label: tr.accountJoinAccount,
                icon: Icons.cloud_download,
                autofocus: true,
                onPressed: flow.busy ? null : () => flow.join(useAccount: true))),
        const SizedBox(height: 20),
        side(replace, c.localProfiles, c.localChannels,
            TvButton(label: replace, icon: Icons.cloud_upload, onPressed: flow.busy ? null : () => flow.join(useAccount: false))),
      ],
      const SizedBox(height: 20),
      _body(context, tr.accountJoinUndoNote, dim: true),
      const SizedBox(height: 28),
      Align(
          alignment: AlignmentDirectional.centerStart,
          child: TvButton(label: tr.cancel, onPressed: flow.busy ? null : flow.cancelJoin)),
    ]);
  }
}

/// "Use your phone or computer" for the backend: a QR code and the page's
/// address; pops the pasted address and key.
class BackendFormDialog extends StatefulWidget {
  const BackendFormDialog({super.key});

  @override
  State<BackendFormDialog> createState() => _BackendFormDialogState();
}

class _BackendFormDialogState extends State<BackendFormDialog> {
  late final BackendFormServer _server = BackendFormServer(
    onEntered: (url, key) {
      if (mounted) Navigator.of(context).pop((url, key));
    },
    onIdle: () {
      if (mounted) setState(() => _error = tr.thePageStopped);
    },
  );
  Uri? _url;
  String? _error;

  @override
  void initState() {
    super.initState();
    _server.start().then((url) {
      if (mounted) setState(() => _url = url);
    }, onError: (Object e) {
      if (mounted) setState(() => _error = tr.couldntOpenANetwork);
    });
  }

  @override
  void dispose() {
    unawaited(_server.stop());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final g = context.guide;
    final url = _url;
    final portrait = ScreenLayout.of(context).isPortrait;
    final words = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(tr.onAPhone, style: g.body(28, color: g.textDim)),
      const SizedBox(height: 16),
      // physical: an address reads left to right in every language
      if (url != null) Text('$url', textDirection: TextDirection.ltr, style: g.display(40, weight: FontWeight.w800)),
      const SizedBox(height: 16),
      Text(tr.accountBackendPageIntro, style: g.body(26, color: g.textDim)),
      if (_error != null) ...[const SizedBox(height: 16), StepNote(_error!, error: true)],
      const SizedBox(height: 32),
      TvButton(label: tr.close, autofocus: true, onPressed: () => Navigator.pop(context)),
    ]);
    Widget code(double size) => Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(g.radius * 2)),
          child: QrImageView(data: '$url', size: size, backgroundColor: Colors.white),
        );
    return Dialog(
      backgroundColor: g.panel,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(g.radius * 2), side: BorderSide(color: g.cellBorder, width: 2)),
      child: Padding(
        padding: EdgeInsets.all(dialogPadding(context)),
        child: SizedBox(
          width: dialogWidth(context, 1300, padding: dialogPadding(context)),
          child: FocusTraversalGroup(
            child: dialogBody(
              context,
              Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr.useYourPhone, style: g.display(48, weight: FontWeight.w800)),
                const SizedBox(height: 24),
                if (portrait) ...[
                  words,
                  if (url != null) ...[const SizedBox(height: 32), Center(child: code(300))],
                ] else
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: words),
                    if (url != null) ...[const SizedBox(width: 48), code(360)],
                  ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Buttons in a row, wrapping onto more lines when a language or a long
/// backend name makes them too wide.
class _Buttons extends StatelessWidget {
  const _Buttons({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) =>
      SizedBox(width: double.infinity, child: Wrap(spacing: 20, runSpacing: 16, children: children));
}

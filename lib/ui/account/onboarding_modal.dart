import 'package:flutter/material.dart';

import '../../account/account.dart';
import '../../account/account_build.dart';
import '../../l10n/tr.dart';
import '../widgets/screen_layout.dart';
import '../widgets/tv_focus.dart';
import 'account_flow.dart';
import 'account_panels.dart';

/// The onboarding modal (account D3, D4): the screens for this kind of build
/// (Play: Sign in only, no Skip; official: Sign in, then Your own Supabase on
/// the switch link, with Skip; own: Your own Supabase only, with Skip), and
/// the join choice when the account already holds a household. It replaces
/// the home while it's due, so Back and focus can't get behind it. Back on a
/// first step does what Back does on any root screen; later, it goes to the
/// previous step.
class OnboardingModal extends StatefulWidget {
  const OnboardingModal({super.key, required this.account});

  final Account account;

  @override
  State<OnboardingModal> createState() => _OnboardingModalState();
}

class _OnboardingModalState extends State<OnboardingModal> {
  late final _flow = AccountFlow(widget.account);

  @override
  void dispose() {
    _flow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final layout = ScreenLayout.of(context);
    final account = widget.account;
    return ListenableBuilder(
      listenable: Listenable.merge([_flow, account]),
      builder: (context, _) {
        final joining = account.stage == AccountStage.choosingJoin;
        return TvPage(
          title: 'Nightingale TV',
          hints: tr.moveOkSelect,
          onBack: joining ? _flow.cancelJoin : _flow.canGoBack ? () => _flow.back() : null,
          child: FocusTraversalGroup(
            child: ListView(
              padding: layout.pagePadding(const EdgeInsetsDirectional.fromSTEB(120, 40, 120, 48)),
              children: [
                AccountFlowView(
                  flow: _flow,
                  showSkip: account.kind.canSkip,
                  onSkip: account.kind == AccountBuild.play ? null : account.skipOnboarding,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

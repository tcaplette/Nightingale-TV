import 'package:flutter/widgets.dart';

import '../../account/account.dart';
import 'onboarding_modal.dart';

/// Account before everything else (account D3): wraps every home (Welcome
/// back, the profile picker, the guide) outside the Play trial's gate, and
/// shows the onboarding modal in place of the home while it's due. On Play
/// that is whenever the device isn't signed in, so signing out, deleting the
/// account data, being removed or a refused refresh bring it back (D5).
class AccountGate extends StatelessWidget {
  const AccountGate({super.key, required this.account, required this.loading, required this.child});

  /// Null where the app runs no Account (most tests): the home shows.
  final Account? account;

  /// Shown until the account has loaded, so the home doesn't flash first.
  final Widget loading;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final account = this.account;
    if (account == null) return child;
    return ListenableBuilder(
      listenable: account,
      builder: (context, _) {
        if (!account.loaded) return loading;
        if (account.onboardingDue) return OnboardingModal(account: account);
        return child;
      },
    );
  }
}

import 'package:flutter/foundation.dart';

import '../platform/install_info.dart';
import '../store/play_install.dart';
import 'backend.dart';

/// Which kind of build this is, for Account (account design D1). It decides
/// which onboarding screens show, whether Skip is offered, whether Backend can
/// be changed and whether `backend.json` is read:
///
/// | | Sign in | Your own Supabase | Skip | Backend option | `backend.json` |
/// |---|---|---|---|---|---|
/// | play | yes | no | no | no | not read |
/// | official | yes (first) | yes | yes | yes | read |
/// | own | no | yes (only) | yes | yes | read |
enum AccountBuild {
  /// A Google Play install: Nightingale TV's backend only, and signing in is
  /// mandatory.
  play,

  /// The official free APK and Linux .deb: Nightingale TV's backend or the
  /// user's own Supabase, with Skip.
  official,

  /// The Docker server, debug and profile builds, and every build from
  /// source: the user's own Supabase only, with Skip.
  own;

  /// This install's kind, resolved once in `main.dart` before the first frame.
  static AccountBuild current = AccountBuild.own;

  /// `NTV_ACCOUNT_BUILD=play|official|own` stands in for a real Play install
  /// or official release while testing. Only debug and profile builds read
  /// it; `store_refuse_test_defines` in the build scripts refuses it.
  static const _override = String.fromEnvironment('NTV_ACCOUNT_BUILD');

  /// The kind [_override] names, in debug and profile builds only.
  static AccountBuild? get overridden => kReleaseMode ? null : overrideFor(_override);

  @visibleForTesting
  static AccountBuild? overrideFor(String name) => switch (name) {
        'play' => AccountBuild.play,
        'official' => AccountBuild.official,
        'own' => AccountBuild.own,
        _ => null,
      };

  /// The kind for this install (D1):
  /// - [play] when it's a Google Play install ([isPlayInstall], as the paid
  ///   unlock checks it);
  /// - else [official] when the build's backend is Nightingale TV's;
  /// - else [own]: server mode, debug and profile builds, and release builds
  ///   from source with or without a `sharing.env`.
  static Future<AccountBuild> resolve({
    required String? flavor,
    required Future<InstallInfo?> Function() info,
    required bool serverMode,
    required BackendConfig? buildBackend,
    AccountBuild? override,
  }) async {
    if (serverMode) return AccountBuild.own;
    if (override != null) return override;
    if (await isPlayInstall(flavor: flavor, info: info)) return AccountBuild.play;
    if (buildBackend != null && AccountBackend.isOfficial(buildBackend)) return AccountBuild.official;
    return AccountBuild.own;
  }

  /// Whether this kind offers the Sign in screen (Nightingale TV's backend).
  bool get offersSignIn => this != AccountBuild.own;

  /// Whether this kind offers the Your own Supabase screen.
  bool get offersOwn => this != AccountBuild.play;

  /// Whether the onboarding modal can be skipped.
  bool get canSkip => this != AccountBuild.play;
}

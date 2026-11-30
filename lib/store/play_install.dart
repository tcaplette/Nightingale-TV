import '../platform/install_info.dart';
import '../platform/platform_info.dart';

/// Whether this is a Google Play install: the play flavor on Android, and not
/// an own build (a build signed with someone else's key is `.selfbuilt`,
/// which isn't on Play). The paid unlock (play-unlock) and Account's build
/// kind (account D1) both ask this, so they always agree. An unknown install
/// ([info] null) isn't treated as Play.
Future<bool> isPlayInstall({required String? flavor, required Future<InstallInfo?> Function() info}) async {
  if (flavor != 'play' || !PlatformInfo.isAndroid) return false;
  final install = await info();
  return install != null && !install.ownBuild;
}

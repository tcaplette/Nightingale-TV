import 'dart:async';
import 'dart:io';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:media_kit/media_kit.dart';
import 'package:path_provider/path_provider.dart';
import 'package:window_manager/window_manager.dart';

import 'app_exit.dart';
import 'app_scope.dart';
import 'app_state.dart';
import 'backup/backup_scheduler.dart';
import 'backup/backup_store.dart';
import 'channels/channel.dart';
import 'channels/slot_layout.dart';
import 'data/app_storage.dart';
import 'export/broadcast_art.dart';
import 'convert/convert_helper.dart';
import 'export/export_service.dart';
import 'l10n/tr.dart';
import 'licenses.dart';
import 'platform/android_back_bridge.dart';
import 'platform/install_info.dart';
import 'platform/linux_wakelock.dart';
import 'platform/platform_info.dart';
import 'playback/device_effects.dart';
import 'playback/hdr_mark.dart';
import 'playback/playback_diagnostics.dart';
import 'playback/sleep_timer.dart';
import 'playback/still_watching.dart';
import 'playback/tuner.dart';
import 'profiles/household.dart';
import 'remote/remote_control.dart';
import 'reporting/error_reports.dart';
import 'reporting/video_report.dart';
import 'reporting/household_names.dart';
import 'reporting/report_breadcrumbs.dart';
import 'reporting/startup_trail.dart';
import 'server/server_log.dart';
import 'server/youtube/youtube_client_config.dart';
import 'setup/accounts.dart' hide Account;
import 'setup/server_db.dart';
import 'setup/setup_server.dart';
import 'setup/web_files.dart';
import 'account/account.dart';
import 'account/account_build.dart';
import 'account/backend.dart';
import 'sharing/share_service.dart';
import 'sharing/sharing.dart';
import 'store/unlock.dart';
import 'theme/tv_theme.dart';
import 'ui/backup_screen.dart';
import 'ui/install_switching.dart';
import 'ui/login_screen.dart';
import 'ui/profiles_screen.dart';
import 'ui/sharing_screen.dart';
import 'ui/sleep_overlay.dart';
import 'ui/sync_screen.dart';
import 'ui/tv_screen.dart';
import 'ui/unlock_screen.dart';
import 'ui/widgets/nightingale_mark.dart';
import 'ui/widgets/screen_layout.dart';
import 'ui/widgets/tv_canvas.dart';
import 'ui/account/account_gate.dart';

Future<void> main(List<String> args) async {
  if (serverModeRequested(args, Platform.environment)) return _serverMain();
  final launchedAt = DateTime.now();
  PlaybackDiagnostics.mark('main');
  if (PlaybackDiagnostics.enabled) SlotLayout.log = (line) => PlaybackDiagnostics.note('BREAKFILL', line);
  WidgetsFlutterBinding.ensureInitialized();
  registerBundledLicenses();
  // mpv plays everywhere but Android, which has ExoPlayer and no libmpv
  // (by the real OS, as TunerPlayer.create chooses).
  if (!Platform.isAndroid) MediaKit.ensureInitialized();
  // One screensaver hold for media_kit's players, released when they stop.
  SingleLinuxWakelock.install();
  await PlatformInfo.init();
  await languageDataReady;
  // The app's shared Google client for YouTube sign-in (youtube-shared-client
  // D1); server mode never loads it (D7).
  await GoogleClient.loadShared();
  if (PlatformInfo.isDesktop) {
    await _setUpWindow();
  } else if (PlatformInfo.isAndroid) {
    // Phones and tablets turn with the user's auto-rotate setting; the
    // canvas picks the layout and the system bars for the window
    // (portrait-layout).
    // TVs have a remote and maybe an air mouse, never touch: focus always
    // shows, and pointing at a button focuses it (Flutter's automatic mode
    // would treat an Android device as touch until a key is pressed).
    if (PlatformInfo.isTelevision) FocusManager.instance.highlightStrategy = FocusHighlightStrategy.alwaysTraditional;
    // Before runApp, so it sees Back before the Navigator does; and the
    // Back key itself, which some remotes send as well as the pop.
    final back = androidBack = AndroidBackBridge();
    WidgetsBinding.instance.addObserver(back);
    HardwareKeyboard.instance.addHandler(back.handleKey);
  }

  // Which renderer Android started with (android-playback, NVIDIA Shields).
  if (PlatformInfo.isAndroid) PlaybackDiagnostics.note('DEVICE', 'renderer: ${PlatformInfo.renderer ?? 'unknown'}');
  PlaybackDiagnostics.mark('platform ready');
  final storage = await AppStorage.open();
  // Error reports first (crash-visibility D6), in builds that carry the
  // address and while this device's switch is on (error-reporting): only
  // the switch and the previous launch's record are read here; the SDK
  // starts unawaited, so the first picture never waits for it. From here a
  // death in front, or a start that never gets going, is reported.
  await ErrorReports.openApp(storage, launchedAt: launchedAt);
  ErrorReports.watchApp(launchedAt: launchedAt);
  StartupTrail.step('storage open');
  // Quitting (window closed, Back, Quit) is a clean exit.
  exitHooks.add(ErrorReports.markCleanExit);
  final household = Household(storage);
  household.backups = BackupScheduler(household, BackupStore(Directory('${household.root.root.path}/backups')));
  // The household's names are kept out of every report.
  HouseholdNames(household);
  // Its servers and library, as counts (multi-server-memory D6).
  ErrorReports.serversContext = () => household.app?.serversReport();
  unawaited(ErrorReports.startReporting().then((_) async {
    await ErrorReports.forceErrorForChecks();
    // Video reports (Android): this version's automatic report armed.
    if (PlatformInfo.isAndroid) {
      await VideoReports.instance.load(household.root);
    }
  }));
  // Automatic follows the device's languages while the app runs.
  WidgetsBinding.instance.addObserver(household.language);
  await DeviceEffects.instance.load(household.root);
  await HdrMark.instance.load(household.root);
  // The Play version's free trial and unlock purchase (play-unlock); never
  // locked in the free flavor, own builds or on Linux. Before the first
  // screen, so an expired trial never shows the TV first.
  final unlock = household.unlock = await Unlock.forThisInstall(household.root);
  // Which kind of build this is for Account (account D1), once, before the
  // first frame: the onboarding modal shows for it from the first frame on.
  AccountBuild.current = await AccountBuild.resolve(
      flavor: appFlavor,
      info: () => InstallSwitching.info(),
      serverMode: false,
      buildBackend: AccountBackend.buildBackend,
      override: AccountBuild.overridden);
  // Account (account): made before the first frame so the onboarding modal
  // can wait for it; loaded once the household has started.
  final account = household.account = Account(household: household);
  await unlock.start();
  PlaybackDiagnostics.mark('storage open');
  // The phone remote is for a TV or a PC across the room; on a phone or
  // tablet the app is already in hand, so there's none (portrait-layout).
  final remote = household.remote =
      hasPhoneRemote ? RemoteControl(household, wake: PlatformInfo.isDesktop ? _wakeWindow : null) : null;
  if (PlatformInfo.isDesktop) {
    HardwareKeyboard.instance.addHandler(fullScreenKey);
  } else if (remote != null) {
    // Android may keep the process after the app closes; the remote's port
    // mustn't stay open.
    exitHooks.add(remote.stop);
    watchRemoteLifecycle(remote);
  }

  // Sharing (share-accounts), in release builds with a sharing backend only:
  // the device's share sign-ins, read before the first profile starts.
  final sharing = household.sharing = ShareService.forHousehold(household);
  await sharing?.load();
  // Closing the app takes down what it published (friend-presence).
  if (sharing != null) {
    // Closing the app leaves its party (a host's ends it).
    exitHooks.add(sharing.party.leaveBeforeStop);
    exitHooks.add(sharing.presence.clearBeforeStop);
  }

  // Converting share files for other TVs (smb-conversion D9), on a PC.
  if (PlatformInfo.isDesktop) {
    final helper = household.convertHelper = ConvertHelper(household.root,
        deviceName: PlatformInfo.deviceName, exportBusy: () => household.export?.streams.activeCount ?? 0);
    await helper.load();
    exitHooks.add(helper.stop);
  }
  runApp(NightingaleTvApp(household: household));
  // The `slowstart` live check holds start-up here (crash-visibility D7).
  await ErrorReports.holdForChecks();
  await household.start();
  PlaybackDiagnostics.mark('profile started');
  // Account: nothing exists while signed out; signed in, it connects while
  // the app is in front and awake (2026-11-29-household-sync D17).
  await account.load();
  AppLifecycleListener(onHide: () => unawaited(account.paused()), onShow: () => unawaited(account.resumed()));
  exitHooks.add(account.paused);
  await remote?.load();
  await startExport(household);
  PlaybackDiagnostics.mark('remote and export loaded');
  // The automatic backup's first check waits for the launch's picture;
  // going to the background checks too (backup-simplify D2).
  final backups = household.backups!..start();
  AppLifecycleListener(onStateChange: (state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) backups.wentToBackground();
  });
}

/// Server mode (server-mode): the Linux build started with `--server` or
/// `NIGHTINGALE_TV_SERVER=1`. Android ignores both.
@visibleForTesting
bool serverModeRequested(List<String> args, Map<String, String> env) =>
    Platform.isLinux && (args.contains('--server') || env['NIGHTINGALE_TV_SERVER'] == '1');

/// The household with nothing on screen: no TV UI, no playback (mpv isn't
/// initialized), no phone remote. The window stays black; it exists for
/// [OffscreenRenderer], which draws the stream cards and logos (design D2).
Future<void> _serverMain() async {
  ServerLog.install();
  FlutterError.onError = (details) => ServerLog.info('Error: ${details.exceptionAsString()}\n${details.stack ?? ''}');
  PlatformDispatcher.instance.onError = (error, stack) {
    ServerLog.info('Error: $error\n$stack');
    return true;
  };
  WidgetsFlutterBinding.ensureInitialized();
  await PlatformInfo.init();
  await languageDataReady;
  runApp(const ColoredBox(color: Colors.black));
  ServerLog.info('Nightingale TV server starting on ${PlatformInfo.deviceName} '
      '(time zone ${Platform.environment['TZ'] ?? DateTime.now().timeZoneName}, ${DateTime.now().timeZoneName}).');

  final env = Platform.environment;
  // No sharing in server mode or its web admin (share-accounts).
  Sharing.serverMode = true;
  // YouTube on the user's own Google client only (docker-youtube): the
  // shared client is never loaded.
  await GoogleClient.loadShared(serverMode: true);
  final household = Household(await AppStorage.open(), serverMode: true);
  final helper = household.convertHelper = ConvertHelper(household.root,
      deviceName: PlatformInfo.deviceName, exportBusy: () => household.export?.streams.activeCount ?? 0);
  await helper.load();
  exitHooks.add(helper.stop);
  household.backups = BackupScheduler(household, BackupStore(Directory('${household.root.root.path}/backups')));
  // Error reports (error-reporting): on unless NTV_ERROR_REPORTS=0, after
  // the server log in the error handlers.
  HouseholdNames(household);
  await ErrorReports.startServer(env, log: ServerLog.info, dataFolder: household.root.root.path, storage: household.root);
  // A stop is a clean exit; dying any other way is reported next start.
  exitHooks.add(ErrorReports.markCleanExit);
  unawaited(ErrorReports.forceErrorForChecks());
  final reset = env['NTV_RESET_PASSWORD'] == '1';
  final Accounts accounts;
  try {
    accounts = await Accounts.load(household.root.root, reset: reset, log: ServerLog.info);
  } on ServerDbException catch (e) {
    ServerLog.info(e.message);
    exit(1);
  }
  if (reset) ServerLog.info('Every session was ended (NTV_RESET_PASSWORD=1). Use the setup link to set an admin\'s password.');
  final lanHost = env['NTV_LAN_HOST']?.trim();
  final setup = SetupServer(household, accounts,
      port: int.tryParse(env['NTV_SETUP_PORT'] ?? '') ?? SetupServer.defaultPort,
      lanHost: lanHost,
      web: WebFiles.fromEnvironment(env));
  // Before the household, so /health answers (503) while it starts.
  try {
    await setup.start();
  } on SocketException {
    ServerLog.info('Setup port ${setup.port} is in use by another program.');
    exit(1);
  }
  exitHooks.add(setup.stop);
  watchServerSignals(household.closeAll);
  await household.start();
  // Account (2026-11-29-household-sync D18): the web admin's admins set it up;
  // signed in, it stays connected while the server runs.
  final account = household.account = Account(household: household, serverMode: true);
  await account.load();
  ServerLog.info('Household loaded: ${household.profiles.map((p) => p.name).join(', ')}.');
  await setup.rememberSecrets();
  await startExport(household);
  household.backups!.start();
  ServerLog.info('Web admin on port ${setup.port}.');
  setup.logSetupLink(lanHost != null && lanHost.isNotEmpty
      ? lanHost
      : await RemoteControl.lanAddress() ?? PlatformInfo.deviceName);
}

/// Sets up Live TV export, which needs ffmpeg and an always-on PC: on
/// desktop only. On Android there's no export service at all, whatever an
/// `export.json` says.
@visibleForTesting
Future<void> startExport(Household household, {Future<Directory> Function() cacheDir = getApplicationCacheDirectory}) async {
  if (!PlatformInfo.isDesktop) return;
  // Live TV export: its cards and logos are a cache, not settings.
  final cache = await cacheDir();
  final export = household.export =
      ExportService(household, art: BroadcastArt(Directory('${cache.path}/live_tv_export')));
  exitHooks.add(export.stop);
  await export.load();
}

/// Android's Back handling (main() sets it up), whose watcher goes above
/// every screen.
AndroidBackBridge? androidBack;

/// Whether this device offers the phone remote: TVs and PCs, not phones or
/// tablets.
bool get hasPhoneRemote => !PlatformInfo.isAndroid || PlatformInfo.isTelevision;

/// Android: the phone remote's port is closed while the app is in the
/// background, and opens again (if it's on) when the app is back in front.
/// Pairing closes too; the Phone remote screen reopens it on show. Null
/// elsewhere.
@visibleForTesting
AppLifecycleListener? watchRemoteLifecycle(RemoteControl remote) => PlatformInfo.isAndroid
    ? AppLifecycleListener(
        onHide: () {
          remote.closePairing();
          remote.stop();
        },
        onShow: remote.resume)
    : null;

/// Full screen (or a window), and closing it through [quitApp].
Future<void> _setUpWindow() async {
  await windowManager.ensureInitialized();

  // NIGHTINGALE_TV_WINDOWED=1 runs in a window (handy for development).
  final windowed = Platform.environment['NIGHTINGALE_TV_WINDOWED'] == '1';
  await windowManager.waitUntilReadyToShow(
    const WindowOptions(
      title: 'Nightingale TV',
      size: Size(1280, 720),
      minimumSize: Size(640, 360),
      center: true,
      backgroundColor: Colors.black,
    ),
    () async {
      await windowManager.show();
      await windowManager.focus();
      if (!windowed) await windowManager.setFullScreen(true);
    },
  );

  // Closing the window first stops anything the app started on the server.
  windowManager.addListener(_CloseHandler());
  await windowManager.setPreventClose(true);
}

/// A phone button should reach the TV even if another window has focus.
Future<void> _wakeWindow() async {
  if (!await windowManager.isFocused()) {
    await windowManager.show();
    await windowManager.focus();
    await Future<void>.delayed(const Duration(milliseconds: 150));
  }
}

/// Runs [exitHooks] before the window closes.
class _CloseHandler with WindowListener {
  @override
  void onWindowClose() => unawaited(quitApp());
}

class NightingaleTvApp extends StatelessWidget {
  const NightingaleTvApp({super.key, required this.household});

  final Household household;

  @override
  Widget build(BuildContext context) {
    return HouseholdScope(
      household: household,
      child: ListenableBuilder(
        listenable: household,
        builder: (context, _) {
          final app = household.app;
          if (app == null) {
            if (!household.started) return const _Starting();
            final welcome = household.welcomeBack;
            return _shell(welcome != null ? WelcomeBackScreen(backup: welcome) : const ProfilePickerScreen());
          }
          // A new session (and screen stack) per profile.
          return ProfileSession(key: ObjectKey(app), app: app, child: _shell(const _Root()));
        },
      ),
    );
  }

  Widget _shell(Widget home) => _Shell(household: household, home: home);
}

/// The app's [MaterialApp], with a navigator of its own per screen stack
/// (a new one per profile), which the setup handover's dialogs go on.
class _Shell extends StatefulWidget {
  const _Shell({required this.household, required this.home});

  final Household household;
  final Widget home;

  @override
  State<_Shell> createState() => _ShellState();
}

class _ShellState extends State<_Shell> {
  final _navigator = GlobalKey<NavigatorState>();

  /// Screens opened and closed, for the error reports' trail.
  final _reportRoutes = ReportRouteObserver();

  @override
  void initState() {
    super.initState();
    widget.household.language.addListener(_languageChanged);
  }

  @override
  void dispose() {
    widget.household.language.removeListener(_languageChanged);
    super.dispose();
  }

  /// Text reads [tr] with no widget dependency, so everything showing is
  /// rebuilt once; nothing is recreated, so focus, screens and playback
  /// carry on (design D5).
  void _languageChanged() {
    setState(() {});
    void rebuild(Element element) {
      element.markNeedsBuild();
      element.visitChildren(rebuild);
    }

    context.visitChildElements(rebuild);
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Nightingale TV',
        navigatorKey: _navigator,
        navigatorObservers: [_reportRoutes],
        locale: widget.household.language.locale,
        supportedLocales: [for (final l in supportedLanguages) localeOf(l)],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        debugShowCheckedModeBanner: false,
        theme: GuideTheme.cableGuide.toThemeData(),
        onNavigationNotification: PlatformInfo.isAndroid ? AndroidBackBridge.alwaysHandleBack : null,
        builder: (context, child) => TvCanvas(
            child: AutoHidePointer(
                child: HouseholdNotice(
                    household: widget.household,
                    // The other Nightingale TV app on this device (Android).
                    child: InstallSwitchingHost(
                        household: widget.household,
                        navigator: _navigator,
                        // Sharing invite links (share-accounts): Sharing
                        // opens on the code once a profile is watching.
                        child: SharingInviteHost(
                            household: widget.household,
                            navigator: _navigator,
                            // The sleep timer's warning and sleep screen, over
                            // every screen (none before a profile is watching).
                            child: SleepOverlay(
                                child: switch (androidBack) {
                              final back? => BackKeyWatcher(bridge: back, child: child!),
                              null => child!,
                            })))))),
        // The Unlock screen in place of the home screen once the Play
        // version's trial is over (play-unlock).
        // Account comes first (account D3): the onboarding modal in place of
        // the home while it's due, before Welcome back and the server step.
        home: AccountGate(
            account: widget.household.account,
            loading: const _Starting(inCanvas: true),
            child: UnlockGate(household: widget.household, child: widget.home)),
      );
}

/// While the household or a profile loads: the launch screen's bird on
/// black, the same size and place as Android's splash, so the hand-over
/// doesn't show. [inCanvas]: inside the [TvCanvas], whose scaling it undoes.
class _Starting extends StatelessWidget {
  const _Starting({this.inCanvas = false});

  final bool inCanvas;

  @override
  Widget build(BuildContext context) {
    var height = 120 / nightingaleMarkAspect;
    if (inCanvas) {
      final view = View.of(context);
      final window = view.physicalSize / view.devicePixelRatio;
      height /= TvCanvas.canvasScale(window, portrait: ScreenLayout.of(context).isPortrait);
    }
    return ColoredBox(
      color: Colors.black,
      child: Center(child: NightingaleMark(height: height, color: GuideTheme.cableGuide.accent)),
    );
  }
}

/// Owns the [Tuner] for one profile's [AppState] while it's watching.
class ProfileSession extends StatefulWidget {
  const ProfileSession({super.key, required this.app, required this.child});

  final AppState app;
  final Widget child;

  @override
  State<ProfileSession> createState() => _ProfileSessionState();
}

class _ProfileSessionState extends State<ProfileSession> {
  late final Tuner _tuner = Tuner(widget.app);
  late final SleepTimer _sleep = SleepTimer(_tuner);
  late final StillWatching _still = StillWatching(_tuner, _sleep);
  late final RemoteControl? _remote = HouseholdScope.read(context).remote;
  late final ShareService? _sharing = HouseholdScope.read(context).sharing;
  late final Account? _account = HouseholdScope.read(context).account;

  /// Android: stops playback in the background and tunes back in on return.
  AppLifecycleListener? _lifecycle;
  Future<void>? _hiding;
  Channel? _hiddenChannel;

  /// Where a viewer behind the schedule or paused was (timeshift D12).
  ViewingPlace? _hiddenPlace;

  @override
  void initState() {
    super.initState();
    _remote?.tuner = _tuner;
    // A phone-remote command is input (idle-power).
    _remote?.onCommand = _remoteCommand;
    exitHooks.add(_tuner.stopTranscodeForExit);
    // A live stream is closed at its server or provider (at most 2 s).
    exitHooks.add(_tuner.closeLiveForExit);
    // Viewings left behind are reported after the next picture; quitting
    // sends them at once.
    exitHooks.add(_tuner.flushReports);
    if (PlatformInfo.isAndroid) _lifecycle = AppLifecycleListener(onHide: _onHide, onShow: _onShow);
    // Asleep, sharing sends nothing either (share-accounts).
    _sharing?.presence.tuner = _tuner;
    _sharing?.party.tuner = _tuner;
    _account;
    _sleep.addListener(_sleepChanged);
  }

  void _sleepChanged() {
    final asleep = _sleep.phase == SleepPhase.asleep;
    _sharing?.asleep = asleep;
    // Asleep, Account sends nothing either (2026-11-29-household-sync D17).
    _account?.asleep = asleep;
  }

  /// Out of sight (Home, another app, screen off): nothing plays, transcodes
  /// or reports, since Android may end the process at any time from here.
  void _onHide() {
    if (_tuner.channel != null) _hiddenPlace = _tuner.place;
    // Asleep, the channel slept on comes back.
    _hiddenChannel ??= _tuner.channel ?? (_sleep.phase == SleepPhase.asleep ? _sleep.sleptOn : null);
    // The sleep timer isn't kept (sleep-timer spec).
    _sleep.cancel(by: 'hidden');
    _hiding = () async {
      await _tuner.stopTranscodeForExit();
      await _tuner.stop();
    }();
  }

  /// Back in front: the same channel, at what's airing now, or at the same
  /// place if the viewer was behind or paused.
  Future<void> _onShow() async {
    // The system caption size may have changed while the app was away.
    unawaited(widget.app.readSystemCaptions());
    await _hiding;
    // The trial ran out while away: the Unlock screen, not the TV.
    if (!mounted || unlockStateOf(HouseholdScope.read(context)).blocked) return;
    final channel = _hiddenChannel;
    final place = _hiddenPlace;
    _hiddenChannel = null;
    _hiddenPlace = null;
    if (channel != null && mounted && _tuner.channel == null) await _tuner.tune(channel, at: place);
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    exitHooks.remove(_tuner.stopTranscodeForExit);
    exitHooks.remove(_tuner.closeLiveForExit);
    exitHooks.remove(_tuner.flushReports);
    if (_remote?.tuner == _tuner) _remote?.tuner = null;
    if (_remote?.onCommand == _remoteCommand) _remote?.onCommand = null;
    _sleep.removeListener(_sleepChanged);
    if (identical(_sharing?.presence.tuner, _tuner)) _sharing?.presence.tuner = null;
    if (identical(_sharing?.party.tuner, _tuner)) _sharing?.party.tuner = null;
    _sharing?.asleep = false;
    _account?.asleep = false;
    _still.dispose();
    _sleep.dispose();
    final tuner = _tuner;
    tuner.stop().whenComplete(tuner.dispose);
    super.dispose();
  }

  void _remoteCommand() => _still.input('phone remote');

  @override
  Widget build(BuildContext context) =>
      AppScope(app: widget.app, tuner: _tuner, sleep: _sleep, stillWatching: _still, child: widget.child);
}

/// Picks the screen for the app's current phase.
class _Root extends StatelessWidget {
  const _Root();

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return switch (app.phase) {
      AppPhase.starting => const _Starting(inCanvas: true),
      AppPhase.signedOut => LoginScreen(key: const ValueKey('login'), message: app.syncError),
      AppPhase.syncing => const SyncScreen(),
      AppPhase.ready => const TvScreen(),
    };
  }
}

/// F11 switches full screen on desktop (the menu has no row for it): a
/// HardwareKeyboard handler, so it works on every screen.
bool fullScreenKey(KeyEvent event) {
  if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.f11) {
    windowManager.isFullScreen().then((full) => windowManager.setFullScreen(!full));
    return true;
  }
  return false;
}

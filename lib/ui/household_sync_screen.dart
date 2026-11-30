import 'dart:async';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../app_scope.dart';
import '../backup/backup_archive.dart';
import '../household_sync/backend.dart';
import '../household_sync/backend_form.dart';
import '../household_sync/household_sync.dart';
import '../household_sync/sync_api.dart';
import '../household_sync/sync_engine.dart';
import '../household_sync/sync_texts.dart';
import '../l10n/tr.dart';
import '../theme/tv_theme.dart';
import 'menu_screen.dart' show confirm, showMessage;
import 'widgets/directional_icons.dart';
import 'widgets/email_code_steps.dart';
import 'widgets/screen_layout.dart';
import 'widgets/tv_focus.dart';

enum _Step { overview, backend, email, code, devices }

/// Menu → Household sync (household-sync): signing the household in, the
/// backend, joining, status, devices, signing out and deleting. Every step
/// works with a D-pad, an air mouse and touch, and upright.
class HouseholdSyncScreen extends StatefulWidget {
  const HouseholdSyncScreen({super.key, this.signIn = false});

  /// First-run's Sign in to Household sync: the intro with Sign in focused,
  /// so what's stored and where (and Backend) come before the email; a build
  /// with no backend starts at Use my own backend.
  final bool signIn;

  @override
  State<HouseholdSyncScreen> createState() => _HouseholdSyncScreenState();
}

class _HouseholdSyncScreenState extends State<HouseholdSyncScreen> {
  late final HouseholdSync _sync = HouseholdScope.read(context).householdSync!;
  _Step _step = _Step.overview;
  bool _busy = false;
  String? _error;
  List<SyncDevice>? _devices;
  late final _signIn = EmailCodeAttempt(onTick: () {
    if (mounted) setState(() {});
  });
  final _url = TextEditingController();
  final _key = TextEditingController();

  @override
  void initState() {
    super.initState();
    _sync.addListener(_changed);
    if (widget.signIn && _sync.stage == HouseholdSyncStage.noBackend) _step = _Step.backend;
  }

  @override
  void dispose() {
    _sync.removeListener(_changed);
    _signIn.dispose();
    _url.dispose();
    _key.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _run(Future<void> Function() work) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await work();
    } on SyncException catch (e) {
      if (mounted) setState(() => _error = _failureText(e.failure));
    } on BackupException catch (e) {
      if (mounted) await showMessage(context, title: tr.householdSync, message: e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _failureText(SyncFailure f) => switch (f) {
        SyncFailure.limitDevices => tr.householdSyncFullDevices,
        SyncFailure.limitFiles => tr.householdSyncFullFiles,
        SyncFailure.limitRecords => tr.householdSyncFullRecords,
        SyncFailure.needsUpdate => _sync.backend?.own ?? true
            ? '${tr.householdSyncNeedsUpdate} ${tr.householdSyncNeedsUpdateOwn}'
            : tr.householdSyncNeedsUpdate,
        SyncFailure.signedOut || SyncFailure.deviceRemoved => tr.householdSyncSignedOutRefused,
        SyncFailure.tooManyTries => tr.sharingTooManyTries,
        _ => tr.householdSyncUnreachable,
      };

  String get _backendName {
    final b = _sync.backend;
    if (b == null) return '';
    return _sync.usesOfficialBackend ? tr.householdSyncOfficialBackend : b.address;
  }

  // ---- Signing in ----------------------------------------------------------------

  Future<void> _sendCode() async {
    if (_signIn.emailProblem() case final problem?) {
      setState(() => _error = problem);
      return;
    }
    await _run(() async {
      await _sync.sendCode(_signIn.typedEmail);
      if (!mounted) return;
      setState(() {
        _signIn.sent();
        _step = _Step.code;
      });
    });
  }

  Future<void> _verify() async {
    final attempt = _signIn.attempt!;
    if (attempt.needsNewCode) return;
    final code = _signIn.typedCode;
    await _run(() async {
      final ok = code != null && await _sync.verifyCode(attempt.email, code);
      if (!mounted) return;
      if (!ok) {
        setState(() => _error = _signIn.wrongCode());
        return;
      }
      _signIn.signedIn();
      setState(() => _step = _Step.overview);
    });
  }

  // ---- The backend -----------------------------------------------------------------

  Future<void> _checkBackend() async {
    if (_sync.stage == HouseholdSyncStage.signedIn &&
        !await confirm(context,
            title: tr.householdSyncChangeBackendTitle,
            message: tr.householdSyncChangeBackendBody,
            action: tr.householdSyncCheckBackend)) {
      return;
    }
    await _run(() async {
      final problem = await _sync.useOwnBackend(_url.text, _key.text);
      if (!mounted) return;
      if (problem != null) {
        setState(() => _error = householdSyncBackendProblem(problem));
      } else {
        setState(() => _step = _Step.overview);
      }
    });
  }

  Future<void> _useBuild() async {
    if (_sync.stage == HouseholdSyncStage.signedIn &&
        !await confirm(context,
            title: tr.householdSyncChangeBackendTitle,
            message: tr.householdSyncChangeBackendBody,
            action: tr.householdSyncUseBuild(tr.householdSyncOfficialBackend))) {
      return;
    }
    await _run(() async {
      await _sync.useBuildBackend();
      if (mounted) setState(() => _step = _Step.overview);
    });
  }

  Future<void> _fromPhone() async {
    final entered = await showDialog<(String, String)>(
      context: context,
      barrierColor: Colors.black87,
      builder: (_) => const _BackendFormDialog(),
    );
    if (entered == null || !mounted) return;
    setState(() {
      _url.text = entered.$1;
      _key.text = entered.$2;
      _error = null;
    });
  }

  // ---- Signed in --------------------------------------------------------------------

  Future<void> _openDevices() => _run(() async {
        final list = await _sync.devices();
        if (mounted) {
          setState(() {
            _devices = list;
            _step = _Step.devices;
          });
        }
      });

  Future<void> _remove(SyncDevice d) async {
    if (!await confirm(context,
        title: tr.householdSyncRemoveTitle(d.name), message: tr.householdSyncRemoveBody, action: tr.remove)) {
      return;
    }
    await _run(() async {
      await _sync.removeDevice(d.id);
      final list = _sync.stage == HouseholdSyncStage.signedIn ? await _sync.devices() : null;
      if (mounted) {
        setState(() {
          _devices = list;
          if (list == null) _step = _Step.overview;
        });
      }
    });
  }

  Future<void> _signOut() async {
    final waiting = _sync.waiting;
    if (!await confirm(context,
        title: tr.householdSyncSignOutTitle,
        message: [tr.householdSyncSignOutBody, if (waiting > 0) tr.householdSyncSignOutWaiting(waiting)].join('\n\n'),
        action: tr.signOut)) {
      return;
    }
    await _run(() async {
      await _sync.signOut();
      _signIn.reset();
    });
  }

  Future<void> _delete() async {
    if (!await confirm(context,
        title: tr.householdSyncDeleteTitle, message: tr.householdSyncDeleteBody, action: tr.householdSyncDelete)) {
      return;
    }
    var done = false;
    await _run(() async {
      await _sync.deleteHouseholdData();
      done = true;
    });
    if (!done || !mounted) return;
    // The screen has just turned to the intro, whose Sign in takes the focus
    // when it's built: let that happen first, so the message's OK keeps it.
    await WidgetsBinding.instance.endOfFrame;
    if (mounted) await showMessage(context, title: tr.householdSyncDelete, message: tr.householdSyncDeleted);
  }

  // ---- Layout -------------------------------------------------------------------------

  Object get _view => _sync.stage == HouseholdSyncStage.choosingJoin ? 'join' : (_sync.stage, _step);

  @override
  Widget build(BuildContext context) {
    final layout = ScreenLayout.of(context);
    final children = switch (_sync.stage) {
      HouseholdSyncStage.choosingJoin => _join(),
      _ => switch (_step) {
          _Step.backend => _backendStep(),
          _Step.email => emailCodeEmailStep(context, _signIn,
              error: _error,
              onSend: _sendCode,
              onCancel: () => setState(() {
                    _step = _Step.overview;
                    _error = null;
                  })),
          _Step.code => emailCodeCodeStep(context, _signIn,
              error: _error,
              busy: _busy,
              onVerify: _verify,
              onSend: _sendCode,
              onOtherEmail: () => setState(() {
                    _step = _Step.email;
                    _error = null;
                  })),
          _Step.devices => _devicesStep(),
          _Step.overview => switch (_sync.stage) {
              HouseholdSyncStage.noBackend => _noBackend(),
              HouseholdSyncStage.signedIn => _signedIn(),
              _ => _intro(),
            },
        },
    };
    return TvPage(
      title: tr.householdSync,
      hints: tr.moveOkSelectEsc,
      onBack: () {
        if (_step != _Step.overview && _sync.stage != HouseholdSyncStage.choosingJoin) {
          setState(() {
            _step = _Step.overview;
            _error = null;
          });
        } else {
          Navigator.of(context).pop();
        }
      },
      child: FocusTraversalGroup(
        child: ListView(
          padding: layout.pagePadding(const EdgeInsetsDirectional.fromSTEB(120, 40, 120, 48)),
          children: [
            // A new subtree per step, so its own field or button takes focus.
            KeyedSubtree(
              key: ValueKey(_view),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
            ),
          ],
        ),
      ),
    );
  }

  Widget _title(String text) => Text(text, style: context.guide.display(44, weight: FontWeight.w800));

  Widget _body(String text, {bool dim = false, bool accent = false}) {
    final g = context.guide;
    return Text(text, style: g.body(28, weight: accent ? FontWeight.w700 : FontWeight.w500, color: accent ? g.accent : dim ? g.textDim : null));
  }

  List<Widget> _noBackend() => [
        _title(tr.householdSyncIntroTitle),
        const SizedBox(height: 20),
        _body(tr.householdSyncIntroWhat),
        const SizedBox(height: 16),
        _body(tr.householdSyncNoBackend, dim: true),
        const SizedBox(height: 40),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TvButton(
              label: tr.householdSyncUseOwnBackend,
              icon: Icons.dns,
              autofocus: true,
              onPressed: () => setState(() => _step = _Step.backend)),
        ),
      ];

  List<Widget> _intro() => [
        _title(tr.householdSyncIntroTitle),
        const SizedBox(height: 20),
        if (_sync.signedOutBecause case final why?) ...[
          StepNote(why == SignedOutBecause.removed ? tr.householdSyncRemoved : tr.householdSyncSignedOutRefused, error: true),
          const SizedBox(height: 20),
        ],
        _body(tr.householdSyncIntroWhat),
        const SizedBox(height: 16),
        _body(tr.householdSyncIntroStored(_backendName), dim: true),
        const SizedBox(height: 16),
        _body(tr.householdSyncIntroNever, accent: true),
        const SizedBox(height: 16),
        _body(tr.householdSyncOptOut, dim: true),
        const SizedBox(height: 40),
        _Buttons(children: [
          TvButton(
              label: tr.signIn,
              icon: DirectionalIcons.login,
              autofocus: true,
              onPressed: () => setState(() {
                    _step = _Step.email;
                    _error = null;
                  })),
          TvButton(
              label: tr.householdSyncBackendIs(_backendName),
              icon: Icons.dns,
              onPressed: () => setState(() => _step = _Step.backend)),
        ]),
      ];

  List<Widget> _backendStep() {
    final own = _sync.backend?.own ?? false;
    return [
      _title(tr.householdSyncUseOwnBackend),
      const SizedBox(height: 20),
      _body(tr.householdSyncOwnBackendIntro),
      if (_sync.backend != null) ...[const SizedBox(height: 12), _body(tr.householdSyncBackendIs(_backendName), dim: true)],
      const SizedBox(height: 24),
      TvTextField(controller: _url, leftToRight: true, label: tr.householdSyncBackendAddress, autofocus: true),
      const SizedBox(height: 16),
      TvTextField(controller: _key, leftToRight: true, label: tr.householdSyncBackendKey, onSubmitted: (_) => _checkBackend()),
      if (_error != null) ...[const SizedBox(height: 16), StepNote(_error!, error: true)],
      if (_busy) ...[const SizedBox(height: 16), StepNote(tr.householdSyncChecking)],
      const SizedBox(height: 28),
      _Buttons(children: [
        TvButton(label: tr.householdSyncCheckBackend, icon: Icons.check, onPressed: _busy ? null : _checkBackend),
        TvButton(label: tr.useYourPhone, icon: Icons.phone_android, onPressed: _fromPhone),
      ]),
      const SizedBox(height: 20),
      _Buttons(children: [
        if (own && _sync.buildOffersBackend)
          TvButton(
              label: tr.householdSyncUseBuild(HouseholdBackend.buildBackend != null && HouseholdBackend.isOfficial(HouseholdBackend.buildBackend!)
                  ? tr.householdSyncOfficialBackend
                  : HouseholdBackend.buildBackend!.address),
              onPressed: _useBuild),
        TvButton(
            label: tr.cancel,
            onPressed: () => setState(() {
                  _step = _Step.overview;
                  _error = null;
                })),
      ]),
    ];
  }

  List<Widget> _join() {
    final c = _sync.joinChoice;
    final g = context.guide;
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
            Text(tr.householdSyncSide(profiles.join(', '), channels), style: g.body(26, color: g.textDim)),
            const SizedBox(height: 20),
            button,
          ]),
        );
    return [
      _title(tr.householdSyncJoinTitle),
      const SizedBox(height: 20),
      _body(tr.householdSyncJoinBody),
      if (_error != null) ...[const SizedBox(height: 16), StepNote(_error!, error: true)],
      const SizedBox(height: 28),
      if (c != null) ...[
        side(
            tr.householdSyncJoinAccount,
            c.accountProfiles,
            c.accountChannels,
            TvButton(
                label: tr.householdSyncJoinAccount,
                icon: Icons.cloud_download,
                autofocus: true,
                onPressed: _busy ? null : () => _run(_sync.joinUseAccount))),
        const SizedBox(height: 20),
        side(
            tr.householdSyncJoinReplace,
            c.localProfiles,
            c.localChannels,
            TvButton(
                label: tr.householdSyncJoinReplace,
                icon: Icons.cloud_upload,
                onPressed: _busy ? null : () => _run(_sync.joinReplace))),
      ],
      const SizedBox(height: 20),
      _body(tr.householdSyncJoinUndoNote, dim: true),
      const SizedBox(height: 28),
      Align(
          alignment: AlignmentDirectional.centerStart,
          child: TvButton(label: tr.cancel, onPressed: _busy ? null : () => _run(_sync.cancelJoin))),
    ];
  }

  List<Widget> _signedIn() {
    final status = _sync.status?.value ?? const SyncStatus();
    final problem = status.phase != SyncPhase.idle && status.phase != SyncPhase.sending;
    return [
      _title(tr.householdSync),
      const SizedBox(height: 20),
      _body(tr.householdSyncSignedInAs(_sync.email ?? '')),
      const SizedBox(height: 12),
      _body(tr.householdSyncBackendIs(_backendName), dim: true),
      const SizedBox(height: 20),
      StepNote(householdSyncStatusText(status, ownBackend: _sync.backend?.own ?? false), error: problem),
      if (_error != null) ...[const SizedBox(height: 16), StepNote(_error!, error: true)],
      const SizedBox(height: 36),
      _Buttons(children: [
        TvButton(label: tr.householdSyncSyncNow, icon: Icons.sync, autofocus: true, onPressed: _busy ? null : () => _run(_sync.syncNow)),
        TvButton(label: tr.householdSyncDevices, icon: Icons.devices, onPressed: _openDevices),
        TvButton(label: tr.householdSyncBackend, icon: Icons.dns, onPressed: () => setState(() => _step = _Step.backend)),
      ]),
      const SizedBox(height: 20),
      _Buttons(children: [
        TvButton(label: tr.signOut, icon: DirectionalIcons.logout, onPressed: _signOut),
        TvButton(label: tr.householdSyncDelete, icon: Icons.delete_forever, onPressed: _delete),
      ]),
    ];
  }

  List<Widget> _devicesStep() {
    final g = context.guide;
    final me = _sync.deviceId;
    return [
      _title(tr.householdSyncDevices),
      if (_error != null) ...[const SizedBox(height: 16), StepNote(_error!, error: true)],
      const SizedBox(height: 24),
      for (final (i, d) in (_devices ?? const <SyncDevice>[]).indexed) ...[
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          decoration: BoxDecoration(
            color: g.cell,
            borderRadius: BorderRadius.circular(g.radius * 2),
            border: Border.all(color: g.cellBorder, width: 2),
          ),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(d.id == me ? '${d.name} · ${tr.householdSyncThisDevice}' : d.name,
                    style: g.body(28, weight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text('${householdSyncDeviceKind(d.kind)} · ${tr.householdSyncLastSynced(householdSyncWhen(d.lastSeen))}',
                    style: g.body(24, color: g.textDim)),
              ]),
            ),
            const SizedBox(width: 20),
            TvButton(label: tr.remove, icon: Icons.remove_circle_outline, autofocus: i == 0, onPressed: () => _remove(d)),
          ]),
        ),
        const SizedBox(height: 16),
      ],
      const SizedBox(height: 12),
      Align(
          alignment: AlignmentDirectional.centerStart,
          child: TvButton(label: tr.back, onPressed: () => setState(() => _step = _Step.overview))),
    ];
  }
}

/// "Use your phone or computer" for the backend: a QR code and the page's
/// address; pops the pasted address and key.
class _BackendFormDialog extends StatefulWidget {
  const _BackendFormDialog();

  @override
  State<_BackendFormDialog> createState() => _BackendFormDialogState();
}

class _BackendFormDialogState extends State<_BackendFormDialog> {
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
      Text(tr.householdSyncBackendPageIntro, style: g.body(26, color: g.textDim)),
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

/// This screen's buttons: in a row, wrapping onto more lines when a language
/// or a long backend name makes them too wide.
class _Buttons extends StatelessWidget {
  const _Buttons({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) =>
      SizedBox(width: double.infinity, child: Wrap(spacing: 20, runSpacing: 16, children: children));
}

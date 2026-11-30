import 'package:flutter/material.dart';

import '../account/account.dart';
import '../account/account_texts.dart';
import '../account/sync_api.dart';
import '../account/sync_engine.dart';
import '../app_scope.dart';
import '../backup/backup_archive.dart';
import '../l10n/tr.dart';
import '../theme/tv_theme.dart';
import 'account/account_flow.dart';
import 'account/account_panels.dart';
import 'menu_screen.dart' show confirm, showMessage;
import 'widgets/directional_icons.dart';
import 'widgets/email_code_steps.dart';
import 'widgets/screen_layout.dart';
import 'widgets/tv_focus.dart';

enum _View { overview, backend, devices }

/// Menu → Account (account): signed out, the same screens as the onboarding
/// modal for this kind of build, without Skip; signed in, the email, the
/// backend and the status, with Sync now, Devices, Backend (not on Play),
/// Sign out and Delete account data. Every step works with a D-pad, an air
/// mouse and touch, and upright.
class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  late final Account _account = HouseholdScope.read(context).account!;
  late AccountFlow _flow = _newFlow();
  _View _view = _View.overview;
  bool _busy = false;
  String? _error;
  List<SyncDevice>? _devices;

  AccountFlow _newFlow() => AccountFlow(_account, confirmLeave: _confirmLeave);

  Future<bool> _confirmLeave() => confirm(context,
      title: tr.accountChangeBackendTitle, message: tr.accountChangeBackendBody, action: tr.onboardingContinue);

  @override
  void initState() {
    super.initState();
    _account.addListener(_changed);
  }

  @override
  void dispose() {
    _account.removeListener(_changed);
    _flow.dispose();
    super.dispose();
  }

  late AccountStage _lastStage = _account.stage;

  void _changed() {
    if (!mounted) return;
    final stage = _account.stage, was = _lastStage;
    _lastStage = stage;
    setState(() {
      if (stage == was) return;
      if (stage == AccountStage.signedIn) {
        // Signed in from the panels.
        _view = _View.overview;
      } else if (was == AccountStage.signedIn && _view != _View.backend) {
        // Signed out (Sign out, Delete account data, removed, refused): the
        // panels start over. Changing Backend keeps its place instead.
        _view = _View.overview;
        _flow.dispose();
        _flow = _newFlow();
      }
    });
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
      if (mounted) setState(() => _error = accountFailureText(e.failure, ownBackend: _account.backend?.own ?? true));
    } on BackupException catch (e) {
      if (mounted) await showMessage(context, title: tr.account, message: e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String get _backendName {
    final b = _account.backend;
    if (b == null) return '';
    return _account.usesOfficialBackend ? tr.accountOfficialBackend : b.address;
  }

  Future<void> _openDevices() => _run(() async {
        final list = await _account.devices();
        if (mounted) {
          setState(() {
            _devices = list;
            _view = _View.devices;
          });
        }
      });

  Future<void> _remove(SyncDevice d) async {
    if (!await confirm(context, title: tr.accountRemoveTitle(d.name), message: tr.accountRemoveBody, action: tr.remove)) {
      return;
    }
    await _run(() async {
      await _account.removeDevice(d.id);
      final list = _account.stage == AccountStage.signedIn ? await _account.devices() : null;
      if (mounted) {
        setState(() {
          _devices = list;
          if (list == null) _view = _View.overview;
        });
      }
    });
  }

  Future<void> _signOut() async {
    final waiting = _account.waiting;
    if (!await confirm(context,
        title: tr.accountSignOutTitle,
        message: [tr.accountSignOutBody, if (waiting > 0) tr.accountSignOutWaiting(waiting)].join('\n\n'),
        action: tr.signOut)) {
      return;
    }
    await _run(_account.signOut);
  }

  Future<void> _delete() async {
    if (!await confirm(context, title: tr.accountDeleteTitle, message: tr.accountDeleteBody, action: tr.accountDelete)) {
      return;
    }
    var done = false;
    await _run(() async {
      await _account.deleteAccountData();
      done = true;
    });
    if (!done || !mounted) return;
    // The screen has just turned to the sign-in panels, whose Continue takes
    // the focus when it's built: let that happen first, so the message's OK
    // keeps it.
    await WidgetsBinding.instance.endOfFrame;
    if (mounted) await showMessage(context, title: tr.accountDelete, message: tr.accountDeleted);
  }

  /// Backend, while signed in: the Your own Supabase screen (and, on official
  /// builds, the way back to Nightingale TV's backend); this device leaves
  /// the current backend only after confirming.
  void _changeBackend() => setState(() {
        _flow.dispose();
        _flow = _newFlow()..startOnOwn();
        _view = _View.backend;
      });

  @override
  Widget build(BuildContext context) {
    final layout = ScreenLayout.of(context);
    final signedIn = _account.stage == AccountStage.signedIn;
    final showFlow = !signedIn || _view == _View.backend;
    final List<Widget> children = showFlow
        ? [AccountFlowView(flow: _flow, showSkip: false)]
        : _view == _View.devices
            ? _devicesStep()
            : _signedIn();
    return TvPage(
      title: tr.account,
      hints: tr.moveOkSelectEsc,
      onBack: () {
        if (_account.stage == AccountStage.choosingJoin) {
          _flow.cancelJoin();
        } else if (showFlow && _flow.back()) {
          // A previous step.
        } else if (_view != _View.overview && signedIn) {
          setState(() {
            _view = _View.overview;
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
            KeyedSubtree(
              key: ValueKey((signedIn, _view)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
            ),
          ],
        ),
      ),
    );
  }

  Widget _title(String text) => Text(text, style: context.guide.display(44, weight: FontWeight.w800));

  Widget _body(String text, {bool dim = false}) {
    final g = context.guide;
    return Text(text, style: g.body(28, weight: FontWeight.w500, color: dim ? g.textDim : null));
  }

  List<Widget> _signedIn() {
    final status = _account.status?.value ?? const SyncStatus();
    final problem = status.phase != SyncPhase.idle && status.phase != SyncPhase.sending;
    return [
      _title(tr.account),
      const SizedBox(height: 20),
      _body(tr.accountSignedInAs(_account.email ?? '')),
      const SizedBox(height: 12),
      _body(tr.accountBackendIs(_backendName), dim: true),
      const SizedBox(height: 20),
      StepNote(accountStatusText(status, ownBackend: _account.backend?.own ?? false), error: problem),
      if (_error != null) ...[const SizedBox(height: 16), StepNote(_error!, error: true)],
      const SizedBox(height: 36),
      _Buttons(children: [
        TvButton(label: tr.accountSyncNow, icon: Icons.sync, autofocus: true, onPressed: _busy ? null : () => _run(_account.syncNow)),
        TvButton(label: tr.accountDevices, icon: Icons.devices, onPressed: _openDevices),
        if (_account.offersBackendChoice) TvButton(label: tr.accountBackend, icon: Icons.dns, onPressed: _changeBackend),
      ]),
      const SizedBox(height: 20),
      _Buttons(children: [
        TvButton(label: tr.signOut, icon: DirectionalIcons.logout, onPressed: _signOut),
        TvButton(label: tr.accountDelete, icon: Icons.delete_forever, onPressed: _delete),
      ]),
    ];
  }

  List<Widget> _devicesStep() {
    final g = context.guide;
    final me = _account.deviceId;
    return [
      _title(tr.accountDevices),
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
                Text(d.id == me ? '${d.name} · ${tr.accountThisDevice}' : d.name, style: g.body(28, weight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text('${accountDeviceKind(d.kind)} · ${tr.accountLastSynced(accountWhen(d.lastSeen))}',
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
          child: TvButton(label: tr.back, onPressed: () => setState(() => _view = _View.overview))),
    ];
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

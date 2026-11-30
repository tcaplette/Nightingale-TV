import 'package:flutter/material.dart';

import '../api_client.dart';
import '../app.dart';
import '../session.dart';
import '../widgets/common.dart';
import '../../l10n/tr.dart';
import '../../ui/widgets/directional_icons.dart';

/// Account (admin, account): the server's own Supabase (server mode never
/// uses a build's backend), its email and password sign-in (account D14),
/// the join choice, status, devices, sign-out and Delete account data.
class AccountPage extends StatefulWidget {
  const AccountPage({super.key});

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  bool _busy = false;
  bool _changingBackend = false;
  List<Map<String, Object?>>? _devices;

  Future<T?> _call<T>(Future<T> Function() call) async {
    setState(() => _busy = true);
    try {
      return await attempt(context, call);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _post(String path, Future<void> Function() reload) async {
    await _call(() => context.api.post(path));
    if (mounted) await reload();
  }

  Future<void> _loadDevices() async {
    final r = await _call(() => context.api.get('account/devices'));
    if (r is Map && mounted) setState(() => _devices = (r['devices'] as List).cast<Map<String, Object?>>());
  }

  @override
  Widget build(BuildContext context) => DataView<Map<String, Object?>>(
        load: () async => (await context.api.get('account'))! as Map<String, Object?>,
        builder: (context, data, reload) {
          final stage = data['stage'] as String;
          final backend = data['backend'] as Map<String, Object?>?;
          final backendName = '${backend?['address'] ?? ''}';
          Future<void> done() async {
            if (mounted) setState(() => _changingBackend = false);
            await reload();
          }

          return PageBody(title: tr.account, children: [
            Section(children: [Text(tr.accountServerIntro)]),
            if (data['signedOut'] case final String why)
              Section(children: [Text(why == 'removed' ? tr.accountRemoved : tr.accountSignedOutRefused)]),
            if (stage == 'noBackend' || stage == 'signedOut' || _changingBackend)
              Section(children: [
                OwnSupabaseForm(
                  account: data,
                  changingBackend: _changingBackend,
                  onChanged: done,
                  extra: [
                    if (_changingBackend)
                      TextButton(onPressed: () => setState(() => _changingBackend = false), child: Text(tr.cancel)),
                  ],
                ),
              ]),
            if (stage == 'choosingJoin') _join(data['join']! as Map<String, Object?>, reload),
            if (stage == 'signedIn' && !_changingBackend) ..._signedIn(data, backendName, reload),
          ]);
        },
      );

  Widget _join(Map<String, Object?> join, Future<void> Function() reload) {
    Future<void> choose(String choice) async {
      await _call(() => context.api.post('account/join', {'choice': choice}));
      if (mounted) await reload();
    }

    return Section(title: tr.accountJoinTitle, children: [
      Text(tr.accountJoinBody),
      const SizedBox(height: 12),
      Text(tr.accountSide(joinList(join['accountProfiles'] as List), join['accountChannels'] as int)),
      const SizedBox(height: 8),
      FilledButton(onPressed: _busy ? null : () => choose('account'), child: Text(tr.accountJoinAccount)),
      const SizedBox(height: 16),
      Text(tr.accountSide(joinList(join['localProfiles'] as List), join['localChannels'] as int)),
      const SizedBox(height: 8),
      OutlinedButton(onPressed: _busy ? null : () => choose('replace'), child: Text(tr.accountJoinReplaceServer)),
      const SizedBox(height: 12),
      Text(tr.accountJoinUndoNote),
      const SizedBox(height: 12),
      TextButton(onPressed: _busy ? null : () => choose('cancel'), child: Text(tr.cancel)),
      if (_busy) Busy(text: tr.accountChecking),
    ]);
  }

  List<Widget> _signedIn(Map<String, Object?> data, String backendName, Future<void> Function() reload) {
    final status = data['status'] as Map<String, Object?>?;
    final devices = _devices;
    return [
      Section(children: [
        Text(tr.accountSignedInAs('${data['email'] ?? ''}')),
        const SizedBox(height: 4),
        Text(tr.accountBackendIs(backendName)),
        const SizedBox(height: 8),
        Text('${status?['text'] ?? tr.accountNotYet}', style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          FilledButton.icon(
              icon: const Icon(Icons.sync),
              label: Text(tr.accountSyncNow),
              onPressed: _busy ? null : () => _post('account/sync-now', reload)),
          OutlinedButton.icon(icon: const Icon(Icons.devices), label: Text(tr.accountDevices), onPressed: _loadDevices),
          OutlinedButton.icon(
              icon: const Icon(Icons.dns_outlined),
              label: Text(tr.accountBackend),
              onPressed: () => setState(() => _changingBackend = true)),
        ]),
      ]),
      if (devices != null)
        Section(title: tr.accountDevices, children: [
          for (final d in devices)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(d['thisDevice'] == true ? '${d['name']} · ${tr.accountThisDevice}' : '${d['name']}'),
              subtitle: Text('${d['kindText']} · ${tr.accountLastSynced('${d['lastSeenText']}')}'),
              trailing: TextButton(
                onPressed: _busy
                    ? null
                    : () async {
                        if (!await confirm(context,
                            title: tr.accountRemoveTitle('${d['name']}'),
                            message: tr.accountRemoveBody,
                            action: tr.remove)) {
                          return;
                        }
                        final r = await _call(() => context.api.delete('account/devices/${d['id']}'));
                        if (r is Map && mounted) setState(() => _devices = (r['devices'] as List).cast<Map<String, Object?>>());
                        if (d['thisDevice'] == true && mounted) await reload();
                      },
                child: Text(tr.remove),
              ),
            ),
        ]),
      Section(children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          OutlinedButton.icon(
            icon: const Icon(DirectionalIcons.logout),
            label: Text(tr.signOut),
            onPressed: _busy
                ? null
                : () async {
                    final waiting = (status?['waiting'] as int?) ?? 0;
                    if (!await confirm(context,
                        title: tr.accountSignOutTitle,
                        message: [tr.accountSignOutBody, if (waiting > 0) tr.accountSignOutWaiting(waiting)].join('\n\n'),
                        action: tr.signOut)) {
                      return;
                    }
                    setState(() => _devices = null);
                    await _post('account/sign-out', reload);
                  },
          ),
          OutlinedButton.icon(
            icon: const Icon(Icons.delete_forever),
            label: Text(tr.accountDelete),
            onPressed: _busy
                ? null
                : () async {
                    if (!await confirm(context,
                        title: tr.accountDeleteTitle, message: tr.accountDeleteBody, action: tr.accountDelete)) {
                      return;
                    }
                    setState(() => _devices = null);
                    await _post('account/delete', reload);
                    if (mounted) showMessage(context, tr.accountDeleted);
                  },
          ),
        ]),
      ]),
    ];
  }
}

/// The Your own Supabase screen in the web admin (account D4, D14): what an
/// account gives and where it's stored, the project's URL and publishable
/// key, then an email and password on that project (Sign in, or Create
/// account with the password twice). The Account page and the onboarding
/// dialog both use it. [onChanged] runs after each step that changed the
/// server's Account.
class OwnSupabaseForm extends StatefulWidget {
  const OwnSupabaseForm(
      {super.key, required this.account, required this.onChanged, this.changingBackend = false, this.extra = const []});

  /// `GET /api/account`.
  final Map<String, Object?> account;
  final Future<void> Function() onChanged;
  final bool changingBackend;

  /// More buttons beside Continue (Cancel, Skip).
  final List<Widget> extra;

  @override
  State<OwnSupabaseForm> createState() => _OwnSupabaseFormState();
}

class _OwnSupabaseFormState extends State<OwnSupabaseForm> {
  final _url = TextEditingController();
  final _key = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _password2 = TextEditingController();
  bool _busy = false;
  bool _creating = false;
  String? _error;
  String? _note;

  @override
  void dispose() {
    for (final c in [_url, _key, _email, _password, _password2]) {
      c.dispose();
    }
    super.dispose();
  }

  String get _stage => widget.account['stage'] as String;

  /// The URL and key, until a backend is kept (and while changing it).
  bool get _backendStep => _stage == 'noBackend' || widget.changingBackend || _changing;

  /// Backend on the password step: another project's URL and key.
  bool _changing = false;

  Future<void> _run(Future<void> Function() call) async {
    setState(() {
      _busy = true;
      _error = null;
      _note = null;
    });
    try {
      await call();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _continue() async {
    if (_backendStep) {
      if (_stage == 'signedIn' &&
          !await confirm(context,
              title: tr.accountChangeBackendTitle, message: tr.accountChangeBackendBody, action: tr.onboardingContinue)) {
        return;
      }
      await _run(() async {
        await context.api.put('account/backend', {'url': _url.text, 'key': _key.text});
        if (mounted) setState(() => _changing = false);
        await widget.onChanged();
      });
      return;
    }
    final email = _email.text.trim();
    if (_creating) {
      if (_password.text.length < 8) return setState(() => _error = tr.accountWeakPassword);
      if (_password.text != _password2.text) return setState(() => _error = tr.accountPasswordsDiffer);
    }
    await _run(() async {
      final r = await context.api
          .post('account/sign-in/password', {'email': email, 'password': _password.text, 'create': _creating});
      if (r is Map && r['note'] is String) {
        setState(() {
          _note = r['note'] as String;
          _creating = false;
        });
        return;
      }
      _password.clear();
      _password2.clear();
      await widget.onChanged();
    });
  }

  @override
  Widget build(BuildContext context) {
    final backend = widget.account['backend'] as Map<String, Object?>?;
    final theme = Theme.of(context);
    Widget field(TextEditingController c, String label,
            {String? hint, bool obscure = false, TextInputType? keyboard, bool submit = false}) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextField(
            // physical: addresses, keys and passwords read left to right in every language (arabic-language D6)
            textDirection: TextDirection.ltr,
            controller: c,
            obscureText: obscure,
            keyboardType: keyboard,
            decoration: InputDecoration(labelText: label, hintText: hint),
            onSubmitted: submit ? (_) => _continue() : null,
          ),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(tr.accountBackendTitle, style: theme.textTheme.titleLarge),
      const SizedBox(height: 12),
      for (final line in [tr.accountFeatureEverywhere, tr.accountFeatureContinue, tr.accountFeatureNewTv, tr.accountFeatureLive])
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.check_circle, size: 20, color: theme.colorScheme.primary),
            const SizedBox(width: 8),
            Expanded(child: Text(line)),
          ]),
        ),
      const SizedBox(height: 6),
      Text(tr.accountStoredOwn),
      const SizedBox(height: 6),
      Text(tr.accountIntroNever, style: const TextStyle(fontWeight: FontWeight.w600)),
      const SizedBox(height: 16),
      if (_backendStep) ...[
        Text(tr.accountOwnBackendIntro),
        const SizedBox(height: 4),
        Text(tr.accountNoBackend, style: theme.textTheme.bodySmall),
        const SizedBox(height: 12),
        field(_url, tr.accountBackendAddress, hint: 'https://xxxxxxxx.supabase.co', keyboard: TextInputType.url),
        field(_key, tr.accountBackendKey, hint: 'sb_publishable_…', submit: true),
      ] else ...[
        Text(tr.accountPasswordIntro),
        if (backend != null) ...[const SizedBox(height: 4), Text(tr.accountBackendIs('${backend['address']}'))],
        const SizedBox(height: 12),
        field(_email, tr.sharingEmailLabel, keyboard: TextInputType.emailAddress),
        field(_password, tr.accountPassword, obscure: true, submit: !_creating),
        if (_creating) field(_password2, tr.accountPasswordAgain, obscure: true, submit: true),
      ],
      if (_error != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(_error!, style: TextStyle(color: theme.colorScheme.error, fontWeight: FontWeight.w600)),
        ),
      if (_note != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(_note!)),
      Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        FilledButton(
          onPressed: _busy ? null : _continue,
          child: Text(_backendStep ? tr.onboardingContinue : _creating ? tr.accountCreate : tr.signIn),
        ),
        if (!_backendStep) ...[
          OutlinedButton(
            onPressed: _busy
                ? null
                : () => setState(() {
                      _creating = !_creating;
                      _error = null;
                      _note = null;
                    }),
            child: Text(_creating ? tr.accountHaveAccount : tr.accountCreate),
          ),
          if (!_creating)
            TextButton(onPressed: () => setState(() => _note = tr.accountForgotBody), child: Text(tr.accountForgot)),
          TextButton(onPressed: _busy ? null : () => setState(() => _changing = true), child: Text(tr.accountBackend)),
        ],
        ...widget.extra,
        if (_busy) Busy(text: tr.accountChecking),
      ]),
    ]);
  }
}

/// The onboarding modal in the web admin (account, web-admin): the first
/// time an admin signs in to a server that isn't signed in to Account and
/// has never answered it, the Your own Supabase screen with Continue and
/// Skip. Not for users, and not again once the server signs in or an admin
/// skips.
class AccountOnboarding extends StatefulWidget {
  const AccountOnboarding({super.key, required this.child});

  final Widget child;

  @override
  State<AccountOnboarding> createState() => _AccountOnboardingState();
}

class _AccountOnboardingState extends State<AccountOnboarding> {
  /// Asked once per admin's sign-in (this page's session and user).
  static String? _askedFor;

  Session? _session;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final session = context.session;
    if (!identical(session, _session)) {
      _session?.removeListener(_changed);
      _session = session..addListener(_changed);
    }
    _changed();
  }

  @override
  void dispose() {
    _session?.removeListener(_changed);
    super.dispose();
  }

  /// Once the session knows who's signed in: an admin, not yet asked.
  void _changed() {
    final session = _session;
    final who = '${identityHashCode(session)}/${session?.userName}';
    if (session == null || !session.isAdmin || _askedFor == who) return;
    _askedFor = who;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _check();
    });
  }

  Future<void> _check() async {
    Object? r;
    try {
      r = await context.api.get('account');
    } on ApiException {
      return;
    }
    if (!mounted || r is! Map || r['onboardingDue'] != true) return;
    await showDialog<void>(context: context, barrierDismissible: false, builder: (_) => _OnboardingDialog(start: r! as Map));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _OnboardingDialog extends StatefulWidget {
  const _OnboardingDialog({required this.start});

  final Map start;

  @override
  State<_OnboardingDialog> createState() => _OnboardingDialogState();
}

class _OnboardingDialogState extends State<_OnboardingDialog> {
  late Map<String, Object?> _account = Map<String, Object?>.from(widget.start);

  Future<void> _reload() async {
    final r = await context.api.get('account');
    if (!mounted || r is! Map) return;
    final stage = r['stage'];
    if (stage == 'signedIn' || stage == 'choosingJoin') {
      Navigator.of(context).pop();
      // The join choice is the Account page's.
      if (stage == 'choosingJoin') context.go('/account');
      return;
    }
    setState(() => _account = Map<String, Object?>.from(r));
  }

  Future<void> _skip() async {
    await attempt(context, () => context.api.post('account/onboarding', {'skip': true}));
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        scrollable: true,
        content: SizedBox(
          width: 640,
          child: OwnSupabaseForm(
            account: _account,
            onChanged: _reload,
            extra: [TextButton(onPressed: _skip, child: Text(tr.onboardingSkip))],
          ),
        ),
      );
}

import 'dart:async';

import 'package:flutter/material.dart';

import '../app.dart';
import '../widgets/common.dart';
import '../../l10n/tr.dart';
import '../../sharing/sign_in_attempt.dart';
import '../../ui/widgets/directional_icons.dart';

/// Household sync (admin, household-sync D18): the server's own backend, the
/// sign-in, the join choice, status, devices, sign-out and Delete household
/// data. The server never uses a build's backend.
class HouseholdSyncPage extends StatefulWidget {
  const HouseholdSyncPage({super.key});

  @override
  State<HouseholdSyncPage> createState() => _HouseholdSyncPageState();
}

class _HouseholdSyncPageState extends State<HouseholdSyncPage> {
  final _url = TextEditingController();
  final _key = TextEditingController();
  final _email = TextEditingController();
  final _code = TextEditingController();
  SignInAttempt? _attempt;
  Timer? _ticker;
  bool _busy = false;
  bool _changingBackend = false;
  List<Map<String, Object?>>? _devices;

  @override
  void dispose() {
    _ticker?.cancel();
    for (final c in [_url, _key, _email, _code]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<T?> _call<T>(Future<T> Function() call) async {
    setState(() => _busy = true);
    try {
      return await attempt(context, call);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _useBackend(Future<void> Function() reload) async {
    final r = await _call(() => context.api.put('household-sync/backend', {'url': _url.text, 'key': _key.text}));
    if (r == null || !mounted) return;
    setState(() => _changingBackend = false);
    await reload();
  }

  Future<void> _sendCode() async {
    final email = _email.text.trim();
    if (!SignInAttempt.looksLikeEmail(email)) {
      showMessage(context, tr.sharingNotAnEmail);
      return;
    }
    final r = await _call(() => context.api.post('household-sync/sign-in/start', {'email': email}));
    if (r == null || !mounted) return;
    setState(() {
      _attempt = (_attempt?.email == email ? _attempt : SignInAttempt(email))!..sent();
      _code.clear();
    });
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted || (_attempt?.canResend ?? true)) t.cancel();
      if (mounted) setState(() {});
    });
  }

  Future<void> _verify(Future<void> Function() reload) async {
    final attempt = _attempt!;
    final r = await _call(
        () => context.api.post('household-sync/sign-in/verify', {'email': attempt.email, 'code': _code.text.trim()}));
    if (!mounted) return;
    if (r == null) {
      attempt.wrongCode();
      setState(() {});
      return;
    }
    _ticker?.cancel();
    setState(() => _attempt = null);
    await reload();
  }

  Future<void> _post(String path, Future<void> Function() reload) async {
    await _call(() => context.api.post(path));
    if (mounted) await reload();
  }

  Future<void> _loadDevices() async {
    final r = await _call(() => context.api.get('household-sync/devices'));
    if (r is Map && mounted) setState(() => _devices = (r['devices'] as List).cast<Map<String, Object?>>());
  }

  @override
  Widget build(BuildContext context) => DataView<Map<String, Object?>>(
        load: () async => (await context.api.get('household-sync'))! as Map<String, Object?>,
        builder: (context, data, reload) {
          final stage = data['stage'] as String;
          final backend = data['backend'] as Map<String, Object?>?;
          final backendName = '${backend?['address'] ?? ''}';
          return PageBody(title: tr.householdSync, children: [
            Section(children: [Text(tr.householdSyncServerIntro), const SizedBox(height: 8), Text(tr.householdSyncIntroNever)]),
            if (data['signedOut'] case final String why)
              Section(children: [Text(why == 'removed' ? tr.householdSyncRemoved : tr.householdSyncSignedOutRefused)]),
            if (stage == 'noBackend' || _changingBackend) _backendForm(reload, signedIn: stage == 'signedIn'),
            if (stage == 'signedOut' && !_changingBackend) ...[
              Section(title: tr.householdSyncBackend, children: [
                Text(tr.householdSyncIntroStored(backendName)),
                const SizedBox(height: 8),
                OutlinedButton(onPressed: () => setState(() => _changingBackend = true), child: Text(tr.householdSyncUseOwnBackend)),
              ]),
              _signIn(reload),
            ],
            if (stage == 'choosingJoin') _join(data['join']! as Map<String, Object?>, reload),
            if (stage == 'signedIn' && !_changingBackend) ..._signedIn(data, backendName, reload),
          ]);
        },
      );

  Widget _backendForm(Future<void> Function() reload, {required bool signedIn}) =>
      Section(title: tr.householdSyncUseOwnBackend, children: [
        Text(tr.householdSyncOwnBackendIntro),
        const SizedBox(height: 12),
        TextField(
          // physical: addresses and keys read left to right in every language (arabic-language D6)
          textDirection: TextDirection.ltr,
          controller: _url,
          decoration: InputDecoration(labelText: tr.householdSyncBackendAddress, hintText: 'https://xxxxxxxx.supabase.co'),
        ),
        const SizedBox(height: 12),
        TextField(
          // physical: addresses and keys read left to right in every language (arabic-language D6)
          textDirection: TextDirection.ltr,
          controller: _key,
          decoration: InputDecoration(labelText: tr.householdSyncBackendKey, hintText: 'sb_publishable_…'),
          onSubmitted: (_) => _useBackend(reload),
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          FilledButton(
            onPressed: _busy
                ? null
                : () async {
                    if (signedIn &&
                        !await confirm(context,
                            title: tr.householdSyncChangeBackendTitle,
                            message: tr.householdSyncChangeBackendBody,
                            action: tr.householdSyncCheckBackend)) {
                      return;
                    }
                    await _useBackend(reload);
                  },
            child: Text(tr.householdSyncCheckBackend),
          ),
          if (_changingBackend)
            TextButton(onPressed: () => setState(() => _changingBackend = false), child: Text(tr.cancel)),
          if (_busy) Busy(text: tr.householdSyncChecking),
        ]),
      ]);

  Widget _signIn(Future<void> Function() reload) {
    final attempt = _attempt;
    if (attempt == null) {
      return Section(title: tr.signIn, children: [
        Text(tr.sharingEmailPrompt),
        const SizedBox(height: 12),
        TextField(
          // physical: addresses read left to right in every language (arabic-language D6)
          textDirection: TextDirection.ltr,
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          decoration: InputDecoration(labelText: tr.sharingEmailLabel),
          onSubmitted: (_) => _sendCode(),
        ),
        const SizedBox(height: 12),
        FilledButton(onPressed: _busy ? null : _sendCode, child: Text(tr.sharingSendCode)),
      ]);
    }
    return Section(title: tr.signIn, children: [
      Text(tr.sharingCodeSent(attempt.email)),
      const SizedBox(height: 12),
      if (!attempt.needsNewCode)
        TextField(
          // physical: codes read left to right in every language (arabic-language D6)
          textDirection: TextDirection.ltr,
          controller: _code,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: tr.sharingCodeLabel),
          onSubmitted: (_) => _verify(reload),
        ),
      if (attempt.needsNewCode) Text(tr.sharingTooManyWrong),
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, children: [
        if (!attempt.needsNewCode) FilledButton(onPressed: _busy ? null : () => _verify(reload), child: Text(tr.signIn)),
        OutlinedButton(
          onPressed: attempt.canResend && !_busy ? _sendCode : null,
          child: Text(attempt.canResend ? tr.sharingSendNewCode : tr.sharingSendNewCodeIn(attempt.resendIn.inSeconds)),
        ),
        TextButton(onPressed: () => setState(() => _attempt = null), child: Text(tr.sharingOtherEmail)),
      ]),
    ]);
  }

  Widget _join(Map<String, Object?> join, Future<void> Function() reload) {
    Future<void> choose(String choice) async {
      await _call(() => context.api.post('household-sync/join', {'choice': choice}));
      if (mounted) await reload();
    }

    return Section(title: tr.householdSyncJoinTitle, children: [
      Text(tr.householdSyncJoinBody),
      const SizedBox(height: 12),
      Text(tr.householdSyncSide(joinList(join['accountProfiles'] as List), join['accountChannels'] as int)),
      const SizedBox(height: 8),
      FilledButton(onPressed: _busy ? null : () => choose('account'), child: Text(tr.householdSyncJoinAccount)),
      const SizedBox(height: 16),
      Text(tr.householdSyncSide(joinList(join['localProfiles'] as List), join['localChannels'] as int)),
      const SizedBox(height: 8),
      OutlinedButton(onPressed: _busy ? null : () => choose('replace'), child: Text(tr.householdSyncJoinReplaceServer)),
      const SizedBox(height: 12),
      Text(tr.householdSyncJoinUndoNote),
      const SizedBox(height: 12),
      TextButton(onPressed: _busy ? null : () => choose('cancel'), child: Text(tr.cancel)),
      if (_busy) Busy(text: tr.householdSyncChecking),
    ]);
  }

  List<Widget> _signedIn(Map<String, Object?> data, String backendName, Future<void> Function() reload) {
    final status = data['status'] as Map<String, Object?>?;
    final devices = _devices;
    return [
      Section(children: [
        Text(tr.householdSyncSignedInAs('${data['email'] ?? ''}')),
        const SizedBox(height: 4),
        Text(tr.householdSyncBackendIs(backendName)),
        const SizedBox(height: 8),
        Text('${status?['text'] ?? tr.householdSyncNotYet}', style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          FilledButton.icon(
              icon: const Icon(Icons.sync),
              label: Text(tr.householdSyncSyncNow),
              onPressed: _busy ? null : () => _post('household-sync/sync-now', reload)),
          OutlinedButton.icon(icon: const Icon(Icons.devices), label: Text(tr.householdSyncDevices), onPressed: _loadDevices),
          OutlinedButton.icon(
              icon: const Icon(Icons.dns_outlined),
              label: Text(tr.householdSyncBackend),
              onPressed: () => setState(() => _changingBackend = true)),
        ]),
      ]),
      if (devices != null)
        Section(title: tr.householdSyncDevices, children: [
          for (final d in devices)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(d['thisDevice'] == true ? '${d['name']} · ${tr.householdSyncThisDevice}' : '${d['name']}'),
              subtitle: Text('${d['kindText']} · ${tr.householdSyncLastSynced('${d['lastSeenText']}')}'),
              trailing: TextButton(
                onPressed: _busy
                    ? null
                    : () async {
                        if (!await confirm(context,
                            title: tr.householdSyncRemoveTitle('${d['name']}'),
                            message: tr.householdSyncRemoveBody,
                            action: tr.remove)) {
                          return;
                        }
                        final r = await _call(() => context.api.delete('household-sync/devices/${d['id']}'));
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
                        title: tr.householdSyncSignOutTitle,
                        message: [tr.householdSyncSignOutBody, if (waiting > 0) tr.householdSyncSignOutWaiting(waiting)].join('\n\n'),
                        action: tr.signOut)) {
                      return;
                    }
                    setState(() => _devices = null);
                    await _post('household-sync/sign-out', reload);
                  },
          ),
          OutlinedButton.icon(
            icon: const Icon(Icons.delete_forever),
            label: Text(tr.householdSyncDelete),
            onPressed: _busy
                ? null
                : () async {
                    if (!await confirm(context,
                        title: tr.householdSyncDeleteTitle, message: tr.householdSyncDeleteBody, action: tr.householdSyncDelete)) {
                      return;
                    }
                    setState(() => _devices = null);
                    await _post('household-sync/delete', reload);
                    if (mounted) showMessage(context, tr.householdSyncDeleted);
                  },
          ),
        ]),
      ]),
    ];
  }
}

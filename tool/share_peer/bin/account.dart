// Account commands (account task 7.1; 2026-11-29-household-sync tasks 3.1–3.3): a
// household device without the app, signed in as the app signs in, through the
// public key: with a real email code on Nightingale TV's backend, or with an email
// and password (--password, account D14) on the user's own Supabase project
// (--url and --key, which also skip the official project's secret key).
// See the file header of share_peer.dart.
part of 'share_peer.dart';

/// A device id for [email]'s device [name]: stable, so the same name is the same device
/// on every run (a UUID v4 shape made from a hash).
String _accountDeviceId(String email, String name) {
  final bytes = crypto.sha256.convert(utf8.encode('$email/$name')).bytes;
  final h = [for (final b in bytes.take(16)) b.toRadixString(16).padLeft(2, '0')].join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-4${h.substring(13, 16)}-'
      '${(8 + int.parse(h[16], radix: 16) % 4).toRadixString(16)}${h.substring(17, 20)}-${h.substring(20, 32)}';
}

/// The value of `--<name> <value>` in [a], taken out of it; null when absent.
String? _option(List<String> a, String name) {
  final i = a.indexOf('--$name');
  if (i < 0) return null;
  final value = a[i + 1];
  a.removeRange(i, i + 2);
  return value;
}

/// `--<name>` in [a], taken out of it.
bool _flag(List<String> a, String name) => a.remove('--$name');

/// How an account command signs in: the project ([url] and [key], else
/// sharing.env's), and a password ([create] to make the account) or the code.
class _AccountSignIn {
  _AccountSignIn(this.url, this.key, this.password, this.create);

  final String url;
  final String key;
  final String? password;
  final bool create;

  static _AccountSignIn take(List<String> a) {
    final url = _option(a, 'url') ?? _url;
    final key = _option(a, 'key') ?? _key;
    final password = _option(a, 'password');
    final create = _flag(a, 'create');
    if (create && password == null) throw StateError('--create needs --password');
    return _AccountSignIn(url, key, password, create);
  }

  /// [email] signed in on the project: the password (made first with --create, as
  /// the app's Create account does), else an emailed code through the secret key.
  Future<SupabaseClient> client(String email) async {
    final pw = password;
    if (pw == null) {
      if (url != _url) throw StateError('an own project signs in with --password');
      return _as(email);
    }
    // The implicit flow, as the app signs in (PKCE needs storage the tool doesn't keep).
    final c = SupabaseClient(url, key,
        authOptions: const AuthClientOptions(autoRefreshToken: false, authFlowType: AuthFlowType.implicit));
    if (create) {
      final r = await c.auth.signUp(email: email, password: pw);
      if (r.session == null) throw StateError('the project still confirms emails: no session after Create account');
    } else {
      await c.auth.signInWithPassword(email: email, password: pw);
    }
    return c;
  }
}

/// [email] signed in, with its device [name] registered (which makes the household on
/// the account's first sign-in): the client, the device id and what register said.
Future<({SupabaseClient c, String device, Map<String, dynamic> info})> _accountDevice(
    _AccountSignIn sign, String email, String name) async {
  final c = await sign.client(email);
  final device = _accountDeviceId(email, name);
  final info = Map<String, dynamic>.from(await c.rpc('acct_register_device',
      params: {'p_device': device, 'p_name': name, 'p_kind': 'linux', 'p_app_version': 'share_peer'}) as Map);
  return (c: c, device: device, info: info);
}

/// Every live row of the household, in seq order, page by page.
Future<List<Map<String, dynamic>>> _accountPullAll(SupabaseClient c, String device, {int since = 0}) async {
  final rows = <Map<String, dynamic>>[];
  var cursor = since;
  for (;;) {
    final page = Map<String, dynamic>.from(
        await c.rpc('acct_pull', params: {'p_device': device, 'p_since': cursor, 'p_limit': 1000}) as Map);
    if (page['reset'] == true) throw StateError('reset: fetch everything again (since 0)');
    final got = List<Map<String, dynamic>>.from(page['rows'] as List);
    rows.addAll(got);
    if (got.isNotEmpty) cursor = (got.last['seq'] as num).toInt();
    if (page['more'] != true || got.isEmpty) return rows;
  }
}

Future<void> _account(String cmd, List<String> args) async {
  final a = [...args];
  final name = _option(a, 'device') ?? 'share_peer';
  final sign = _AccountSignIn.take(a);
  switch (cmd) {
    // account-sign <email> [--device <name>] [--password <pw> [--create]] [--url <url> --key <key>]
    case 'account-sign':
      final d = await _accountDevice(sign, a[0], name);
      _print({'device': d.device, 'name': name, ...d.info});
    // account-push <email> <kind> <key> <json|null>
    // account-push <email> --file <changes.json>   ([{kind, key, data}, …])
    case 'account-push':
      final d = await _accountDevice(sign, a[0], name);
      final changes = a[1] == '--file'
          ? List<Object?>.from(jsonDecode(File(a[2]).readAsStringSync()) as List)
          : [
              {'kind': a[1], 'key': a[2], 'data': jsonDecode(a[3])}
            ];
      final at = (await _serverNowIso(d.c));
      final stamped = [
        for (final ch in changes) {...Map<String, Object?>.from(ch as Map), 'made_at': at}
      ];
      for (var i = 0; i < stamped.length; i += 500) {
        _print(await d.c.rpc('acct_push',
            params: {'p_device': d.device, 'p_changes': stamped.sublist(i, min(i + 500, stamped.length))}));
      }
    // account-pull <email> [since]
    case 'account-pull':
      final d = await _accountDevice(sign, a[0], name);
      final rows = await _accountPullAll(d.c, d.device, since: a.length > 1 ? int.parse(a[1]) : 0);
      _print({'household_id': d.info['household_id'], 'head': d.info['head'], 'rows': rows});
    // account-devices <email>
    case 'account-devices':
      final d = await _accountDevice(sign, a[0], name);
      _print(await d.c.rpc('acct_devices_list', params: {'p_device': d.device}));
    // account-remove <email> <device id>: remove a device (it signs out on its next call)
    case 'account-remove':
      final d = await _accountDevice(sign, a[0], name);
      await d.c.rpc('acct_remove_device', params: {'p_device': d.device, 'p_target': a[1]});
      stdout.writeln('removed ${a[1]}');
    // account-delete <email>: Delete account data, through account-delete-data
    case 'account-delete':
      final c = await sign.client(a[0]);
      _print(Map<String, dynamic>.from((await c.functions.invoke('account-delete-data')).data as Map));
    // account-dump <email> <dir>: every row (rows.json) and stored file (files/<sha256>)
    // of the household, for grep_secrets.sh
    case 'account-dump':
      final d = await _accountDevice(sign, a[0], name);
      final dir = Directory(a[1])..createSync(recursive: true);
      final rows = await _accountPullAll(d.c, d.device);
      File('${dir.path}/rows.json').writeAsStringSync(jsonEncode(rows));
      final files = Directory('${dir.path}/files')..createSync();
      final h = d.info['household_id'];
      final listed = await d.c.storage.from('account-files').list(path: '$h');
      for (final o in listed) {
        final bytes = await d.c.storage.from('account-files').download('$h/${o.name}');
        File('${files.path}/${o.name}').writeAsBytesSync(bytes);
      }
      final devices = List<Map<String, dynamic>>.from(await d.c.rpc('acct_devices_list', params: {'p_device': d.device}) as List);
      stdout.writeln('${rows.length} rows, ${listed.length} files in ${dir.path}');
      _print({
        'household_id': h,
        'profiles': [for (final r in rows) if (r['kind'] == 'profile') (r['data'] as Map?)?['name']],
        'devices': [for (final x in devices) x['name']],
      });
    // account-upload <email> <file>: a file through account-upload, as the app sends one
    case 'account-upload':
      final c = await sign.client(a[0]);
      await _accountDevice(sign, a[0], name);
      final bytes = File(a[1]).readAsBytesSync();
      final r = await http.post(Uri.parse('${sign.url}/functions/v1/account-upload'),
          headers: {
            'Authorization': 'Bearer ${c.auth.currentSession!.accessToken}',
            'apikey': sign.key,
            'x-sha256': crypto.sha256.convert(bytes).toString(),
            'Content-Type': 'application/octet-stream',
          },
          body: bytes);
      _print({'status': r.statusCode, 'body': r.body});
    default:
      throw StateError('unknown command $cmd');
  }
}

/// The backend's clock as an ISO time, for made_at (design D6).
Future<String> _serverNowIso(SupabaseClient c) async => '${await c.rpc('acct_now')}';

// Household sync commands (household-sync tasks 3.1–3.3): a household device without
// the app, signed in with a real email code through the public key, as the app is.
// See the file header of share_peer.dart.
part of 'share_peer.dart';

/// A device id for [email]'s device [name]: stable, so the same name is the same device
/// on every run (a UUID v4 shape made from a hash).
String _hsDeviceId(String email, String name) {
  final bytes = crypto.sha256.convert(utf8.encode('$email/$name')).bytes;
  final h = [for (final b in bytes.take(16)) b.toRadixString(16).padLeft(2, '0')].join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-4${h.substring(13, 16)}-'
      '${(8 + int.parse(h[16], radix: 16) % 4).toRadixString(16)}${h.substring(17, 20)}-${h.substring(20, 32)}';
}

/// The `--device <name>` option (default share_peer), taken out of [a].
String _hsDeviceName(List<String> a) {
  final i = a.indexOf('--device');
  if (i < 0) return 'share_peer';
  final name = a[i + 1];
  a.removeRange(i, i + 2);
  return name;
}

/// [email] signed in, with its device [name] registered (which makes the household on
/// the account's first sign-in): the client, the device id and what register said.
Future<({SupabaseClient c, String device, Map<String, dynamic> info})> _hsDevice(String email, String name) async {
  final c = await _as(email);
  final device = _hsDeviceId(email, name);
  final info = Map<String, dynamic>.from(await c.rpc('hs_register_device',
      params: {'p_device': device, 'p_name': name, 'p_kind': 'linux', 'p_app_version': 'share_peer'}) as Map);
  return (c: c, device: device, info: info);
}

/// Every live row of the household, in seq order, page by page.
Future<List<Map<String, dynamic>>> _hsPullAll(SupabaseClient c, String device, {int since = 0}) async {
  final rows = <Map<String, dynamic>>[];
  var cursor = since;
  for (;;) {
    final page = Map<String, dynamic>.from(
        await c.rpc('hs_pull', params: {'p_device': device, 'p_since': cursor, 'p_limit': 1000}) as Map);
    if (page['reset'] == true) throw StateError('reset: fetch everything again (since 0)');
    final got = List<Map<String, dynamic>>.from(page['rows'] as List);
    rows.addAll(got);
    if (got.isNotEmpty) cursor = (got.last['seq'] as num).toInt();
    if (page['more'] != true || got.isEmpty) return rows;
  }
}

Future<void> _household(String cmd, List<String> args) async {
  final a = [...args];
  final name = _hsDeviceName(a);
  switch (cmd) {
    // hs-sign-in <email> [--device <name>]
    case 'hs-sign-in':
      final d = await _hsDevice(a[0], name);
      _print({'device': d.device, 'name': name, ...d.info});
    // hs-push <email> <kind> <key> <json|null> [--device <name>]
    // hs-push <email> --file <changes.json> [--device <name>]   ([{kind, key, data}, …])
    case 'hs-push':
      final d = await _hsDevice(a[0], name);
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
        _print(await d.c.rpc('hs_push',
            params: {'p_device': d.device, 'p_changes': stamped.sublist(i, min(i + 500, stamped.length))}));
      }
    // hs-pull <email> [since] [--device <name>]
    case 'hs-pull':
      final d = await _hsDevice(a[0], name);
      final rows = await _hsPullAll(d.c, d.device, since: a.length > 1 ? int.parse(a[1]) : 0);
      _print({'household_id': d.info['household_id'], 'head': d.info['head'], 'rows': rows});
    // hs-devices <email> [--device <name>]
    case 'hs-devices':
      final d = await _hsDevice(a[0], name);
      _print(await d.c.rpc('hs_devices_list', params: {'p_device': d.device}));
    // hs-remove-device <email> <device id> [--device <name>]
    case 'hs-remove-device':
      final d = await _hsDevice(a[0], name);
      await d.c.rpc('hs_remove_device', params: {'p_device': d.device, 'p_target': a[1]});
      stdout.writeln('removed ${a[1]}');
    // hs-delete <email>: Delete household data, through delete-household
    case 'hs-delete':
      final c = await _as(a[0]);
      _print(await _fn(c, 'delete-household'));
    // hs-dump <email> <dir> [--device <name>]: every row (rows.json) and stored file
    // (files/<sha256>) of the household, for grep_secrets.sh
    case 'hs-dump':
      final d = await _hsDevice(a[0], name);
      final dir = Directory(a[1])..createSync(recursive: true);
      final rows = await _hsPullAll(d.c, d.device);
      File('${dir.path}/rows.json').writeAsStringSync(jsonEncode(rows));
      final files = Directory('${dir.path}/files')..createSync();
      final h = d.info['household_id'];
      final listed = await d.c.storage.from('household-files').list(path: '$h');
      for (final o in listed) {
        final bytes = await d.c.storage.from('household-files').download('$h/${o.name}');
        File('${files.path}/${o.name}').writeAsBytesSync(bytes);
      }
      stdout.writeln('${rows.length} rows, ${listed.length} files in ${dir.path}');
    default:
      throw StateError('unknown command $cmd');
  }
}

/// The backend's clock as an ISO time, for made_at (design D6).
Future<String> _serverNowIso(SupabaseClient c) async => '${await c.rpc('hs_now')}';

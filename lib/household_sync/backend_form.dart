import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../l10n/page_text.dart';
import '../l10n/tr.dart';
import '../playback/playback_diagnostics.dart';
import '../remote/remote_control.dart';
import '../ui/widgets/nightingale_mark.dart';

/// Use my own backend → "Use your phone or computer" (household-sync D2): a
/// short-lived page on the home network, at an address holding a random
/// token, where the project's address and publishable key are pasted. They
/// fill the TV's fields; nothing is kept until the TV checks them. The same
/// pattern as Backup & restore's transfer page.
class BackendFormServer {
  BackendFormServer({required this.onEntered, this.onIdle, this.idleTimeout = const Duration(minutes: 15)});

  /// The address and key pasted on the phone or computer.
  final void Function(String url, String key) onEntered;
  final void Function()? onIdle;
  final Duration idleTimeout;

  HttpServer? _server;
  Timer? _idle;
  late final String _token = _newToken();
  Uri? url;

  static String _newToken() {
    final rng = Random.secure();
    return List.generate(16, (_) => rng.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
  }

  Future<Uri> start() async {
    final server = _server = await HttpServer.bind(InternetAddress.anyIPv4, 0);
    server.listen(_handle);
    url = Uri(scheme: 'http', host: await RemoteControl.lanAddress() ?? 'localhost', port: server.port, path: '/h/$_token/');
    _touch();
    return url!;
  }

  Future<void> stop() async {
    _idle?.cancel();
    _idle = null;
    final server = _server;
    _server = null;
    url = null;
    await server?.close(force: true);
  }

  void _touch() {
    _idle?.cancel();
    _idle = Timer(idleTimeout, () {
      unawaited(stop());
      onIdle?.call();
    });
  }

  /// For tests: whether [peer] may use the page.
  @visibleForTesting
  static bool allows(InternetAddress peer) => RemoteControl.isPrivate(peer);

  Future<void> _handle(HttpRequest request) async {
    final response = request.response;
    response.headers.set('Cache-Control', 'no-store');
    final segments = request.uri.pathSegments;
    try {
      if (!RemoteControl.isPrivate(request.connectionInfo!.remoteAddress)) {
        response.statusCode = HttpStatus.forbidden;
        return;
      }
      if (segments.length < 2 || segments[0] != 'h' || segments[1] != _token || segments.length > 3) {
        response.statusCode = HttpStatus.notFound;
        return;
      }
      _touch();
      if (segments.length == 2) {
        response.statusCode = HttpStatus.movedPermanently;
        response.headers.set(HttpHeaders.locationHeader, '/h/$_token/');
        return;
      }
      final action = segments[2];
      if (request.method == 'GET' && action == '') {
        response.headers.contentType = ContentType.html;
        response.write(backendFormHtml());
      } else if (request.method == 'POST' && action == 'backend') {
        // Other web pages can't add this header (see RemoteControl.actionHeader).
        if (request.headers.value(RemoteControl.actionHeader) != '1') {
          response.statusCode = HttpStatus.forbidden;
          return;
        }
        final text = await utf8.decoder.bind(request).take(1).join().timeout(const Duration(seconds: 10));
        final body = text.length > 8192 ? null : jsonDecode(text);
        final url = body is Map ? '${body['url'] ?? ''}'.trim() : '';
        final key = body is Map ? '${body['key'] ?? ''}'.trim() : '';
        if (url.isEmpty || key.isEmpty || url.length > 300 || key.length > 2000) {
          response.statusCode = HttpStatus.badRequest;
          return;
        }
        response.headers.contentType = ContentType.json;
        response.write('{"ok":true}');
        onEntered(url, key);
      } else {
        response.statusCode = HttpStatus.notFound;
      }
    } on Object catch (e) {
      debugPrint('Backend form request failed: $e');
      response.statusCode = HttpStatus.badRequest;
    } finally {
      // Never the token, the address or the key.
      PlaybackDiagnostics.note('HOUSEHOLD', '${request.method} /h/…/${segments.length > 2 ? segments[2] : ''} ${response.statusCode}');
      await response.close();
    }
  }
}

const _template = r'''<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<meta name="theme-color" content="#0b1650">
<title>@@title@@</title>
<style>
  :root { --bg-top: #0e1d63; --bg-bottom: #050a24; --panel: #13236e; --cell: #1b3394; --line: #2c45a8;
    --accent: #ffd23f; --on-accent: #0b1650; --text: #ffffff; --dim: #aab8ee; --red: #ff6b4a; --green: #7ee08a; }
  * { box-sizing: border-box; -webkit-tap-highlight-color: transparent; }
  html, body { margin: 0; min-height: 100%; }
  body { background: linear-gradient(var(--bg-top), var(--bg-bottom)) fixed; color: var(--text);
    font: 17px/1.4 system-ui, -apple-system, "Segoe UI", Roboto, sans-serif;
    padding: max(20px, env(safe-area-inset-top)) 18px max(24px, env(safe-area-inset-bottom)); }
  .wrap { max-width: 560px; margin: 0 auto; }
  h1 { color: var(--accent); font-size: 26px; font-weight: 900; text-transform: uppercase; letter-spacing: .03em; margin: 8px 0 6px;
    display: flex; align-items: center; gap: 12px; }
  h1 svg { width: 42px; height: auto; flex: none; }
  p { color: var(--dim); margin: 0 0 18px; }
  .card { background: var(--panel); border: 2px solid var(--line); border-radius: 16px; padding: 18px; margin-bottom: 16px; }
  label { display: block; font-weight: 700; margin: 0 0 6px; }
  input { width: 100%; font: inherit; color: var(--text); background: var(--cell); border: 2px solid var(--line);
    border-radius: 12px; padding: 12px; margin-bottom: 14px; direction: ltr; }
  input:focus { outline: none; border-color: var(--accent); }
  .button { display: block; width: 100%; text-align: center; font: inherit; font-weight: 800; color: var(--on-accent);
    background: var(--accent); border: 0; border-radius: 14px; padding: 16px 10px; cursor: pointer; touch-action: manipulation; }
  .button:active { transform: scale(.98); }
  #status { min-height: 1.4em; margin: 12px 2px 0; font-weight: 700; }
  #status.ok { color: var(--green); } #status.err { color: var(--red); }
</style>
</head>
<body>
<div class="wrap">
  <h1>''' + nightingaleMarkSvg + r'''Nightingale TV</h1>
  <p>@@intro@@</p>
  <form class="card" id="form">
    <label for="url">@@address@@</label>
    <input id="url" name="url" type="url" inputmode="url" autocomplete="off" autocapitalize="off" spellcheck="false"
      placeholder="https://xxxxxxxx.supabase.co">
    <label for="key">@@key@@</label>
    <input id="key" name="key" type="text" autocomplete="off" autocapitalize="off" spellcheck="false" placeholder="sb_publishable_…">
    <button class="button" type="submit">@@send@@</button>
    <div id="status" role="status" aria-live="polite"></div>
  </form>
</div>
<script>
  /*TEXTS*/
  const form = document.getElementById('form');
  const status = document.getElementById('status');
  function show(text, kind) { status.textContent = text; status.className = kind || ''; }
  form.addEventListener('submit', async (e) => {
    e.preventDefault();
    const url = document.getElementById('url').value.trim();
    const key = document.getElementById('key').value.trim();
    if (!url || !key) { show(T.missing, 'err'); return; }
    try {
      const r = await fetch('backend', {
        method: 'POST',
        headers: { 'x-nightingale-remote': '1', 'content-type': 'application/json' },
        body: JSON.stringify({ url, key }),
      });
      if (r.ok) show(T.checkTv, 'ok');
      else if (r.status === 404) show(T.closed, 'err');
      else show(T.missing, 'err');
    } catch (_) {
      show(T.couldntReach, 'err');
    }
  });
</script>
</body>
</html>
''';

/// The page's text, in the language the TV is showing.
Map<String, String> backendFormTexts() => {
      'title': tr.householdSyncBackendTitle,
      'intro': tr.householdSyncBackendPageIntro,
      'address': tr.householdSyncBackendAddress,
      'key': tr.householdSyncBackendKey,
      'send': tr.householdSyncBackendSend,
      'missing': tr.householdSyncBackendMissing,
      'checkTv': tr.householdSyncCheckTv,
      'closed': tr.transferClosed,
      'couldntReach': tr.transferCouldntReach,
    };

String backendFormHtml() => fillPage(_template, backendFormTexts());

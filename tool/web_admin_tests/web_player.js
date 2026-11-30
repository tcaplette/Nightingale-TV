// Web admin, web player (docker-web-player 4.2): open Watch, play a generated channel (picture moving,
// a sound track), pause 30 s and play on, Restart, back to Live, channel up, captions on a program with a
// text track, and leave for the list. BROWSER is chromium (Google Chrome: Playwright's Chromium has no
// H.264), firefox or webkit; INPUT is keyboard, mouse or touch (a phone-sized page). Run from a folder
// with playwright installed, in the Playwright container on the offline network, against a server
// signed in to the test media server: NTV_BASE, NTV_PROFILE, NTV_ADMIN, NTV_ADMIN_PW.
const pw = require('playwright');
const fs = require('fs');
const B = process.env.NTV_BASE || 'http://192.168.77.1:8484', pid = process.env.NTV_PROFILE;
const user = process.env.NTV_ADMIN, password = process.env.NTV_ADMIN_PW;
const which = process.env.BROWSER || 'chromium', input = process.env.INPUT || 'keyboard';
const tag = `${which}-${input}`;
let failed = 0;
const ok = m => console.log(`OK ${tag}: ${m}`);
// The last requests and console errors, printed with a failure.
const recent = [];
const note = m => { recent.push(`${new Date().toISOString().slice(11, 23)} ${m}`); if (recent.length > 25) recent.shift(); };
const fail = m => { failed++; console.log(`FAIL ${tag}: ${m}`); for (const r of recent) console.log('   ' + r); recent.length = 0; };
const shot = (p, n) => p.screenshot({path: `shots/${tag}-${n}.png`}).catch(() => {});
const sleep = ms => new Promise(r => setTimeout(r, ms));
const api = async (ctx, m, p, b) => {
  const r = await ctx.request.fetch(B + '/api/v1/' + p,
    {method: m, headers: {'X-Nightingale-TV': '1', 'Content-Type': 'application/json'}, data: b ? JSON.stringify(b) : undefined});
  let j = null; try { j = JSON.parse(await r.text()); } catch {}
  return {s: r.status(), j};
};
const labels = page => page.evaluate(() => [...document.querySelectorAll('flt-semantics')]
  .map(e => (e.getAttribute('aria-label') || e.innerText || '').trim()).filter(Boolean));
// The player's <video>, wherever Flutter put it.
const video = page => page.evaluate(() => {
  const find = root => {
    const v = root.querySelector('video'); if (v) return v;
    for (const e of root.querySelectorAll('*')) if (e.shadowRoot) { const f = find(e.shadowRoot); if (f) return f; }
    return null;
  };
  const v = find(document);
  if (!v) return null;
  const audio = (v.webkitAudioDecodedByteCount || 0) > 0 || v.mozHasAudio === true || (v.audioTracks && v.audioTracks.length > 0);
  return {t: v.currentTime, paused: v.paused, rs: v.readyState, muted: v.muted, audio, w: v.videoWidth, h: v.videoHeight};
});
// The Live button's label: LIVE, or how far behind ("-12:34"). The controls are shown first (hidden ones
// aren't in the accessibility tree).
let reveal = async () => {};
const behindOf = async page => {
  for (let i = 0; i < 3; i++) {
    const b = await behindOnce(page);
    if (b !== null) return b;
    await sleep(500);
  }
  return null;
};
const behindOnce = async page => {
  await reveal();
  const l = (await labels(page)).find(x => /^(Live\s*)?(LIVE|-\d+:\d\d(:\d\d)?)$/.test(x) || /(^|\s)(LIVE|-\d+:\d\d(:\d\d)?)$/.test(x));
  if (!l) return null;
  const m = l.match(/-(\d+):(\d\d)(?::(\d\d))?$/);
  if (!m) return /LIVE/.test(l) ? 0 : null;
  return m[3] ? (+m[1]) * 3600 + (+m[2]) * 60 + (+m[3]) : (+m[1]) * 60 + (+m[2]);
};

async function waitPlaying(page, what, ms = 25000) {
  const end = Date.now() + ms;
  let a = null;
  while (Date.now() < end) {
    a = await video(page);
    if (a && !a.paused && a.rs >= 3 && a.w > 0) {
      await sleep(2500);
      const b = await video(page);
      if (b && b.t > a.t + 1.5) return b;
    }
    await sleep(500);
  }
  fail(`${what}: not playing ${JSON.stringify(a)}`);
  return null;
}

(async () => {
  fs.mkdirSync('shots', {recursive: true});
  const browser = which === 'chromium' ? await pw.chromium.launch({channel: 'chrome'}) : await pw[which].launch();
  const touch = input === 'touch';
  const ctx = await browser.newContext({
    locale: 'en-US',
    viewport: touch ? {width: 390, height: 844} : {width: 1280, height: 800},
    hasTouch: touch,
    isMobile: touch && which !== 'firefox',
  });
  const r = await api(ctx, 'POST', 'session', {name: user, password}); if (r.s !== 200) throw new Error('login ' + r.s);
  // An earlier run's streams end first (15 s with nobody fetching, then the export's 15 s linger).
  for (let i = 0; i < 60 && (await api(ctx, 'GET', 'export')).j.streams > 0; i++) await sleep(1000);
  const list = (await api(ctx, 'GET', `profiles/${pid}/watch/channels`)).j;
  const streams = list.channels.filter(c => c.kind === 'stream' && !c.live && c.now);
  if (streams.length < 2) throw new Error('fewer than 2 generated channels: ' + JSON.stringify(list.channels.map(c => c.name)));
  const page = await ctx.newPage();
  page.on('pageerror', e => fail('page error ' + e.message + ' ' + (e.stack || '').slice(0, 400)));
  page.on('console', m => { if (m.type() === 'error' || m.type() === 'warning') note(`console ${m.type()}: ${m.text().slice(0, 160)}`); });
  page.on('response', r => { if (r.url().includes('/watch/') && !r.url().includes('seg-')) note(`${r.status()} ${r.request().method()} ${r.url().split('/watch/')[1].slice(0, 50)}`); });
  page.on('requestfailed', r => note(`failed ${r.url().split('/').slice(-2).join('/')} ${r.failure() && r.failure().errorText}`));
  const playlists = [], deletes = [], starts = [], nows = [], vtts = [], seeks = [];
  page.on('request', q => {
    const u = q.url().replace(/\?$/, '');
    if (u.endsWith('index.m3u8')) playlists.push(u);
    if (q.method() === 'DELETE' && u.includes('/watch/')) deletes.push(u);
    if (q.method() === 'POST' && u.endsWith('/session')) starts.push(u);
  });
  page.on('response', async s => {
    const u = s.url().replace(/\?$/, '');
    try {
      if (u.includes('/watch/') && u.includes('/now?')) nows.push(await s.json());
      if (u.endsWith('.vtt') && s.status() === 200) vtts.push(await s.text());
      if (u.endsWith('/seek')) seeks.push(JSON.parse(s.request().postData() || '{}'));
    } catch {}
  });
  const session = () => (playlists.at(-1) || '').split('/watch/')[1]?.split('/')[0];
  const center = async () => {
    const vp = page.viewportSize();
    return {x: vp.width / 2, y: vp.height / 2};
  };
  // Shows the controls (mouse: hover; touch: a tap when they're hidden).
  const controls = async () => {
    if (input === 'mouse') { const c = await center(); await page.mouse.move(c.x, c.y); await page.mouse.move(c.x + 5, c.y + 5); await sleep(300); return; }
    if (input === 'touch') {
      // Only when they're hidden: a tap on shown controls hides them.
      const shown = page.getByRole('button', {name: /^(Pause|Play)$/});
      if (!(await shown.count())) { const c = await center(); await page.touchscreen.tap(c.x, c.y); await sleep(800); }
    }
  };
  // Clicks or taps where the button is drawn, as a person does (the accessibility node sits under the
  // video layer, so Playwright's element click would wait forever).
  const hit = async (locator) => {
    await locator.waitFor({timeout: 15000});
    if (input === 'touch') {
      // A touch on the bar's empty middle keeps the controls up for the next 4 s.
      const row = await page.getByRole('button', {name: /^(Pause|Play)$/}).first().boundingBox({timeout: 2000}).catch(() => null);
      if (row) { await page.touchscreen.tap(page.viewportSize().width / 2, row.y + row.height / 2); await sleep(300); }
    }
    for (let i = 0; i < 30 && (await locator.getAttribute('aria-disabled', {timeout: 3000}).catch(() => null)) === 'true'; i++) await sleep(500);
    const box = await locator.boundingBox({timeout: 3000});
    const x = box.x + box.width / 2, y = box.y + box.height / 2;
    if (input === 'touch') await page.touchscreen.tap(x, y); else await page.mouse.click(x, y);
    await sleep(400);
  };
  const press = async (name) => {
    if (input === 'touch') {
      // Controls hide 4 s after the last input: a tap on the picture brings them back first.
      for (let i = 0; i < 4; i++) {
        const b = page.getByRole('button', {name, exact: true}).first();
        if (await b.count() && await b.isVisible()) return hit(b);
        const c = await center(); await page.touchscreen.tap(c.x, c.y); await sleep(800);
      }
      throw new Error(`no ${name} button after tapping the picture`);
    }
    await controls();
    await hit(page.getByRole('button', {name, exact: true}).first());
  };
  reveal = async () => {
    if (input === 'keyboard') { await page.keyboard.press('Shift'); await sleep(300); } else await controls();
  };
  // One action by the input in use.
  const act = async (what) => {
    const keys = {pause: ' ', play: 'k', back: 'ArrowLeft', restart: 'Home', live: 'End', up: 'PageUp', captions: 'c', leave: 'Escape'};
    if (input === 'keyboard') { await page.keyboard.press(keys[what]); await sleep(400); return; }
    if (what === 'pause' || what === 'play') {
      if (input === 'mouse') { const c = await center(); await page.mouse.click(c.x, c.y); await sleep(800); return; }
      return press(what === 'pause' ? 'Pause' : 'Play');
    }
    const names = {back: 'Back 10', restart: 'Restart', live: 'Live', up: 'Channel up', captions: 'Captions', leave: 'Back'};
    if (what === 'live') {
      const live = () => page.getByRole('button').filter({hasText: /^(LIVE|-\d+:\d\d(:\d\d)?)$/}).first();
      if (input === 'touch') {
        for (let i = 0; i < 4 && !(await live().count() && await live().isVisible()); i++) {
          const c = await center(); await page.touchscreen.tap(c.x, c.y); await sleep(800);
        }
      } else await controls();
      await hit(live());
      return;
    }
    return press(names[what]);
  };

  // ---- Open Watch, play a generated channel ---------------------------------------------
  const ch = streams[0];
  if (input === 'keyboard') {
    // Keyboard only: straight to the channel's address.
    await page.goto(B + `/profiles/${pid}/watch/${encodeURIComponent(ch.id)}`, {timeout: 60000});
    await sleep(3000);
  } else {
    await page.goto(B + `/profiles/${pid}/watch`, {timeout: 60000});
    await sleep(3500);
  }
  await page.evaluate(() => { const p = document.querySelector('flt-semantics-placeholder'); p && p.click(); });
  await sleep(1500);
  if (input !== 'keyboard') await hit(page.getByText(`${ch.number}  ${ch.name}`).first());
  const opened = Date.now();
  const first = await waitPlaying(page, 'join', 30000);
  await shot(page, '1-playing');
  if (first) {
    ok(`channel ${ch.number} plays (${first.w}x${first.h}) ${((Date.now() - opened) / 1000).toFixed(1)} s after choosing it`);
    if (first.audio) ok('it has a sound track'); else fail('no sound track ' + JSON.stringify(first));
  }
  const shown = l => l.split('\n').map(x => x.trim()).includes(`${ch.number}  ${ch.name}`) || l.trim() === `${ch.number}  ${ch.name}`;
  if ((await labels(page)).some(shown)) ok('the bar shows the channel'); else fail('no channel in the bar ' + JSON.stringify((await labels(page)).slice(0, 8)));
  if (input === 'keyboard') { await page.keyboard.press('m'); await page.keyboard.press('m'); }

  // ---- Pause 30 s, play on -------------------------------------------------------------
  await act('pause');
  await sleep(500);
  const held = await video(page);
  if (held && held.paused) ok('paused'); else fail('not paused ' + JSON.stringify(held));
  await sleep(30000);
  const still = await video(page);
  if (still && Math.abs(still.t - held.t) < 0.2) ok('the picture held for 30 s'); else fail('moved while paused ' + JSON.stringify([held, still]));
  await act('play');
  const resumed = await waitPlaying(page, 'resume', 15000);
  if (resumed && resumed.t - held.t < 6) ok(`played on from the same frame (${held.t.toFixed(1)} → ${resumed.t.toFixed(1)})`);
  else fail('didn\'t play on from the pause ' + JSON.stringify([held, resumed]));
  const behindPause = await behindOf(page);
  if (behindPause !== null && behindPause >= 25 && behindPause <= 45) ok(`${behindPause} s behind after the pause`); else fail('behind after the pause: ' + behindPause);
  await shot(page, '2-paused-30');

  // ---- Restart ------------------------------------------------------------------------
  const before = playlists.length;
  // The program's first picture, as the player knows it when Restart is pressed.
  const shownProgram = [...nows].reverse().find(n => n.program && n.program.restart);
  const restartPressed = Date.now();
  await act('restart');
  for (let i = 0; i < 40 && playlists.length === before; i++) await sleep(250);
  await waitPlaying(page, 'restart', 30000);
  await sleep(4000);
  const restartAt = shownProgram && Date.parse(shownProgram.program.restart);
  const behindRestart = await behindOf(page);
  // As far behind as the program had run when Restart was pressed, plus the few seconds its stream
  // took to start: the figure then stays put while it plays.
  const expected = restartAt ? (restartPressed - restartAt) / 1000 : null;
  if (expected !== null && behindRestart !== null && behindRestart >= expected - 3 && behindRestart <= expected + 20) {
    ok(`Restart: ${behindRestart} s behind, the program had run ${expected.toFixed(0)} s when it was pressed`);
  } else fail(`Restart: ${behindRestart} s behind, expected about ${expected}`);
  await shot(page, '3-restart');
  if (input === 'touch') {
    // A double tap on the right third of the picture: forward 30 s.
    // The player asks for the point 30 s on from what it shows: that much less behind than the bar says,
    // less the second or two the picture trails the stream.
    const b0 = await behindOf(page);
    const asked = seeks.length;
    const vp = page.viewportSize();
    const x = vp.width * 5 / 6, y = vp.height / 2;
    await page.touchscreen.tap(x, y); await sleep(80); await page.touchscreen.tap(x, y);
    for (let i = 0; i < 20 && seeks.length === asked; i++) await sleep(250);
    const sent = seeks[asked] && seeks[asked].behind;
    if (b0 !== null && sent !== undefined && b0 - sent >= 24 && b0 - sent <= 36) ok(`double tap on the right: ${b0} s behind → asked for ${sent.toFixed(0)} s`);
    else fail(`double tap on the right: ${b0} s behind → ${JSON.stringify(seeks[asked])}`);
    await waitPlaying(page, 'double tap', 30000);
  }

  // ---- Back to live -------------------------------------------------------------------
  const beforeLive = playlists.length;
  await act('live');
  for (let i = 0; i < 40 && playlists.length === beforeLive; i++) await sleep(250);
  await waitPlaying(page, 'live', 30000);
  let live = null;
  for (let i = 0; i < 30 && live !== 0; i++) { live = await behindOf(page); await sleep(1000); }
  if (live === 0) ok('back to LIVE'); else fail('not live: ' + live);

  // ---- Channel up ---------------------------------------------------------------------
  const order = list.channels;
  const at = order.findIndex(c => c.id === ch.id);
  let current = order[(at + 1) % order.length];
  const startsBefore = starts.length;
  await act('up');
  await sleep(2500);
  if ((await labels(page)).some(l => l.split('\n').map(x => x.trim()).includes(`${current.number}  ${current.name}`))) ok(`channel up: ${current.number}`);
  else fail('channel up didn\'t change the channel ' + JSON.stringify((await labels(page)).slice(0, 8)));
  if (deletes.length > 0 && starts.length > startsBefore) ok('the previous stream was left at once'); else fail('no leave on channel up');
  if (current.kind === 'stream') await waitPlaying(page, 'channel up', 30000);

  // ---- Captions on a program with a text track ---------------------------------------------
  let captioned = false;
  for (let tries = 0; tries < 10 && !captioned; tries++) {
    if (current.kind === 'youtube') { await act('up'); current = order[(order.indexOf(current) + 1) % order.length]; await sleep(3000); continue; }
    for (let i = 0; i < 30 && !(nows.at(-1) && nows.at(-1).program); i++) await sleep(500);
    const n = nows.at(-1);
    const tracks = (n && n.tracks || []).filter(t => t.text);
    if (!tracks.length) {
      await act('up');
      current = order[(order.indexOf(current) + 1) % order.length];
      nows.length = 0;
      await sleep(3000);
      continue;
    }
    // The list opens on the profile's caption language, else the first track the browser can show.
    const track = tracks.find(t => t.language === n.captionLanguage) || tracks[0];
    await act('captions');
    await sleep(800);
    if (input === 'keyboard') {
      await page.keyboard.press('Enter');
    } else {
      await hit(page.getByText(track.label, {exact: true}).first());
    }
    // A server extracts a track inside the file on its first request: that can take a while.
    for (let i = 0; i < 60 && !vtts.length; i++) await sleep(500);
    if (!vtts.length) { fail('no caption file loaded'); break; }
    const cues = vtts.at(-1).split(/\r?\n\r?\n/).map(b => b.split('\n').filter(l => !/-->/.test(l) && !/^\d+$/.test(l) && l !== 'WEBVTT').join('\n').replace(/<[^>]+>/g, '').trim()).filter(Boolean);
    let seen = null;
    for (let i = 0; i < 120 && !seen; i++) {
      const ls = await labels(page);
      // The caption may be read out with the text around it: any label holding a cue's first line.
      seen = ls.find(l => cues.some(c => c.length > 3 && l.includes(c.split('\n')[0])));
      if (!seen) await sleep(1000);
    }
    await shot(page, '4-captions');
    if (seen) { ok(`captions (${track.label}) on channel ${current.number}: "${seen.slice(0, 40)}"`); captioned = true; }
    else fail(`no caption from the file showed on channel ${current.number} in 2 min`);
    break;
  }
  if (!captioned && !failed) fail('no channel had a program with a text track on now');

  // ---- Leave --------------------------------------------------------------------------
  const deletesBefore = deletes.length;
  await act('leave');
  await sleep(2500);
  const gone = !(await video(page));
  if (gone && page.url().endsWith('/watch')) ok('back to the Watch list'); else fail('not back on the list: ' + page.url());
  if (deletes.length > deletesBefore) ok('the stream was left'); else fail('no leave sent');
  await shot(page, '5-list');
  console.log(failed ? `DONE ${tag} with ${failed} failures` : `DONE ${tag} all passed`);
  await browser.close();
})().catch(e => { console.log(`FAIL ${tag}: ${e.stack || e}`); failed++; }).finally(() => process.exit(failed ? 1 : 0));

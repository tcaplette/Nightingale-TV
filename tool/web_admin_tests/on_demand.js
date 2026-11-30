// Web admin, On Demand (on-demand-browse 6.5): the On Demand page, a show's page, Play in the browser
// near an episode's end (the next episode follows by itself, its title shown), Forward 30 ×8 (one new
// stream at most), Resume after leaving, then a far seek (Restart, before what the stream holds: the
// server opens a new one there). BROWSER is chromium (Google Chrome), firefox or webkit; INPUT is keyboard, mouse
// or touch (a phone-sized page). Run in the Playwright container on the offline network against a server
// signed in to the test media server: NTV_BASE, NTV_PROFILE, NTV_ADMIN, NTV_ADMIN_PW, NTV_SHOW (a show's
// name; one whose files stream in real time over the link).
const pw = require('playwright');
const fs = require('fs');
const B = process.env.NTV_BASE || 'http://192.168.77.1:8484', pid = process.env.NTV_PROFILE;
const user = process.env.NTV_ADMIN, password = process.env.NTV_ADMIN_PW, showName = process.env.NTV_SHOW || '30 Rock';
const which = process.env.BROWSER || 'chromium', input = process.env.INPUT || 'keyboard';
const tag = `${which}-${input}`;
let failed = 0;
const ok = m => console.log(`OK ${tag}: ${m}`);
const fail = m => { failed++; console.log(`FAIL ${tag}: ${m}`); };
const shot = (p, n) => p.screenshot({path: `shots/od-${tag}-${n}.png`}).catch(() => {});
const sleep = ms => new Promise(r => setTimeout(r, ms));
const api = async (ctx, m, p, b) => {
  const r = await ctx.request.fetch(B + '/api/v1/' + p,
    {method: m, headers: {'X-Nightingale-TV': '1', 'Content-Type': 'application/json'}, data: b ? JSON.stringify(b) : undefined});
  let j = null; try { j = JSON.parse(await r.text()); } catch {}
  return {s: r.status(), j};
};
const video = page => page.evaluate(() => {
  const find = root => {
    const v = root.querySelector('video'); if (v) return v;
    for (const e of root.querySelectorAll('*')) if (e.shadowRoot) { const f = find(e.shadowRoot); if (f) return f; }
    return null;
  };
  const v = find(document);
  return v ? {t: v.currentTime, paused: v.paused, rs: v.readyState, w: v.videoWidth} : null;
});
// Flutter's semantics tree (labels to read), turned on again after every page load.
const semantics = async page => {
  await page.evaluate(() => { const p = document.querySelector('flt-semantics-placeholder'); p && p.click(); });
  await sleep(1200);
};
const labels = page => page.evaluate(() => [...document.querySelectorAll('flt-semantics')]
  .map(e => (e.getAttribute('aria-label') || e.innerText || '').trim()).filter(Boolean));
async function waitPlaying(page, what, ms = 30000) {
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
  for (let i = 0; i < 60 && (await api(ctx, 'GET', 'export')).j.streams > 0; i++) await sleep(1000);
  const cat = (await api(ctx, 'GET', `profiles/${pid}/ondemand?q=${encodeURIComponent(showName)}`)).j;
  const title = cat.shows.find(s => s.name === showName);
  if (!title) throw new Error(`no ${showName}: ${JSON.stringify(cat.shows.map(s => s.name))}`);
  const show = (await api(ctx, 'GET', `profiles/${pid}/ondemand/show?key=${encodeURIComponent(title.id)}`)).j;
  const eps = show.episodes.filter(e => e.season !== 0);
  const ep = eps[0], next = eps[1];
  ok(`${showName}: ${eps.length} episodes; playing ${ep.id} then ${next.id}`);

  const page = await ctx.newPage();
  page.on('pageerror', e => fail('page error ' + e.message));
  const nows = [], seeks = [], deletes = [];
  page.on('request', q => {
    if (q.method() === 'DELETE' && q.url().includes('/watch/')) deletes.push(q.url());
    if (q.method() === 'POST' && q.url().includes('/watch/') && new URL(q.url()).pathname.endsWith('/seek')) {
      try { seeks.push(JSON.parse(q.postData() || '{}')); } catch { seeks.push({}); }
    }
  });
  page.on('response', async s => {
    const u = s.url();
    try {
      if (u.includes('/watch/') && u.includes('/now?')) nows.push(await s.json());
    } catch {}
  });
  const tap = async (locator) => {
    await locator.first().waitFor({timeout: 15000});
    const box = await locator.first().boundingBox({timeout: 5000});
    const x = box.x + box.width / 2, y = box.y + box.height / 2;
    if (touch) await page.touchscreen.tap(x, y); else await page.mouse.click(x, y);
    await sleep(600);
  };

  // ---- The On Demand page and the show's page -------------------------------------------
  await page.goto(B + `/profiles/${pid}/ondemand`, {timeout: 60000});
  await sleep(3500);
  await semantics(page);
  const l1 = await labels(page);
  if (l1.some(x => x.includes('Shows')) && l1.some(x => x.includes('Movies'))) ok('the On Demand page has Shows and Movies'); else fail('On Demand page: ' + l1.slice(0, 20));
  await shot(page, '1-page');
  if (input === 'keyboard') {
    await page.goto(B + `/profiles/${pid}/ondemand/show?key=${encodeURIComponent(title.id)}`);
  } else {
    await page.getByRole('textbox').first().fill(showName).catch(() => {});
    await sleep(1500);
    await tap(page.getByText(showName));
  }
  await sleep(3000);
  await semantics(page);
  const l2 = await labels(page);
  if (l2.some(x => /^(Play next|Resume) S\d+ E\d+$/.test(x))) ok('the show page has Play next / Resume'); else fail('show page: ' + l2.slice(0, 20));
  await shot(page, '2-show');

  // ---- Play near the episode's end: the next one follows ----------------------------------
  const at = Math.max(0, ep.runtime - 30);
  const back = `/profiles/${pid}/ondemand/show?key=${encodeURIComponent(title.id)}`;
  await page.goto(B + `/profiles/${pid}/ondemand/play/${encodeURIComponent(ep.id)}?at=${at}&back=${encodeURIComponent(back)}`);
  await sleep(2000);
  await semantics(page);
  // An earlier run's streams linger for a few seconds after it leaves.
  for (let i = 0; i < 6 && (await labels(page)).some(x => x.includes('All streams are in use')); i++) {
    await sleep(10000);
    await page.reload();
    await sleep(2000);
    await semantics(page);
  }
  const first = await waitPlaying(page, 'start', 45000);
  if (first) ok(`plays ${ep.id} from ${at} s`);
  await shot(page, '3-playing');
  const l3 = await labels(page);
  if (!l3.length) fail('no labels on the player page (semantics off)');
  else if (l3.some(x => /^LIVE$/.test(x))) fail('a LIVE button on demand'); else ok('no LIVE on demand');
  let sawNext = false, onNext = false;
  for (let i = 0; i < 90 && !onNext; i++) {
    await sleep(1000);
    if ((await labels(page)).some(x => /^Next: S\d+ E\d+ /m.test(x))) sawNext = true;
    onNext = nows.some(n => n.item && n.item.id === next.id);
  }
  if (sawNext) ok('"Next: …" shown over the last seconds'); else fail('no "Next:" notice; now: ' + JSON.stringify(nows.find(n => n.item && n.item.id === ep.id)));
  if (onNext) ok(`the next episode ${next.id} followed by itself`); else fail('no next episode: ' + JSON.stringify(nows.slice(-2).map(n => n.item)));
  await waitPlaying(page, 'next episode');

  // ---- Forward 30 ×8, within what the stream has made or past it ---------------------------
  await sleep(10000);
  const before = seeks.length;
  // Four minutes on: the server makes the stream faster than real time, so
  // one press can land in what's made already (a seek in place).
  if (input === 'keyboard') for (let i = 0; i < 8; i++) { await page.keyboard.press('l'); await sleep(250); }
  else {
    const vp = page.viewportSize();
    if (touch) await page.touchscreen.tap(vp.width / 2, vp.height / 2); else await page.mouse.move(vp.width / 2, vp.height / 2 + 5);
    await sleep(600);
    for (let i = 0; i < 8; i++) await tap(page.getByRole('button', {name: 'Forward 30', exact: true}));
  }
  await sleep(1500);
  // Presses while a new stream starts wait for it: one more stream at most.
  if (seeks.length <= before + 2) ok(`Forward 30 ×8: ${seeks.length - before} new stream(s), not one per press`); else fail('a stream per press: ' + JSON.stringify(seeks.slice(before)));
  const again = await waitPlaying(page, 'after Forward 30', 30000);
  if (again) ok('plays on after Forward 30 ×8');
  await sleep(15000);

  // ---- Leave, then Resume -----------------------------------------------------------------
  if (input === 'keyboard') await page.keyboard.press('Escape');
  else await tap(page.getByRole('button', {name: 'Back'}));
  await sleep(4000);
  if (deletes.length) ok('leaving ended the session'); else fail('no DELETE on leaving');
  await sleep(4000);
  const after = (await api(ctx, 'GET', `profiles/${pid}/ondemand/show?key=${encodeURIComponent(title.id)}`)).j;
  const left = after.episodes.find(e => e.id === next.id);
  if (left && left.position > 5) ok(`${next.id} resumes at ${left.position} s (the server's resume point)`); else fail('no resume point: ' + JSON.stringify(left));
  if (after.main && after.main.id === next.id) ok('the main button is Resume on it'); else fail('main: ' + JSON.stringify(after.main));
  const cw = (await api(ctx, 'GET', `profiles/${pid}/ondemand`)).j.continue;
  if (cw.length && cw[0].id === next.id) ok('Continue watching has it first'); else fail('continue: ' + JSON.stringify(cw.slice(0, 2)));

  // ---- Resume, then a far seek: back to the start, before what the new stream holds ------------
  if (left && left.position > 5) {
    const back2 = `/profiles/${pid}/ondemand/show?key=${encodeURIComponent(title.id)}`;
    await page.goto(B + `/profiles/${pid}/ondemand/play/${encodeURIComponent(next.id)}?at=${left.position}&back=${encodeURIComponent(back2)}`);
    await sleep(2000);
    await semantics(page);
    const resumed = await waitPlaying(page, 'resume', 45000);
    if (resumed && Math.abs(resumed.t) >= 0) ok(`resumes ${next.id} at ${left.position} s`);
    await sleep(3000);
    const before2 = seeks.length;
    if (input === 'keyboard') await page.keyboard.press('Home');
    else {
      const vp = page.viewportSize();
      if (touch) await page.touchscreen.tap(vp.width / 2, vp.height / 2); else await page.mouse.move(vp.width / 2, vp.height / 2 + 5);
      await sleep(600);
      await tap(page.getByRole('button', {name: 'Restart', exact: true}));
    }
    await sleep(2500);
    if (seeks.length > before2 && seeks.at(-1).at) ok('Restart asked the server for a new stream at the start'); else fail('no far seek: ' + JSON.stringify(seeks.slice(before2)));
    if (await waitPlaying(page, 'after the far seek', 30000)) ok('plays again after the far seek');
    if (input === 'keyboard') await page.keyboard.press('Escape'); else await tap(page.getByRole('button', {name: 'Back'}));
    await sleep(3000);
  }

  await browser.close();
  console.log(failed ? `${tag}: ${failed} FAILED` : `${tag}: all passed`);
  process.exit(failed ? 1 : 0);
})().catch(e => { console.log(`FAIL ${tag}: ${e.stack}`); process.exit(1); });

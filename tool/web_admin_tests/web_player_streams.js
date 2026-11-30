// Web admin, web player and the stream limit (docker-web-player 4.4), one PHASE at a time; the host
// script around it runs VLC and the Plex-style client and checks the server's processes:
//   PHASE=watch CHANNEL=<id> HOLD=<s>: plays the channel, prints "PLAYING", keeps it HOLD seconds.
//   PHASE=full CHANNEL=<id>: the channel can't start: the player says "All streams are in use".
//   PHASE=close CHANNEL=<id>: plays it, closes the tab (the page's leave beacon) and prints "CLOSED".
// Google Chrome, in the Playwright container on the offline network: NTV_BASE, NTV_PROFILE, NTV_ADMIN,
// NTV_ADMIN_PW.
const pw = require('playwright');
const B = process.env.NTV_BASE || 'http://192.168.77.1:8484', pid = process.env.NTV_PROFILE;
const phase = process.env.PHASE, channel = process.env.CHANNEL, hold = +(process.env.HOLD || 30);
const sleep = ms => new Promise(r => setTimeout(r, ms));
let failed = 0;
const fail = m => { failed++; console.log('FAIL ' + m); };
const video = page => page.evaluate(() => {
  const v = document.querySelector('video');
  return v ? {t: v.currentTime, paused: v.paused, rs: v.readyState} : null;
});
async function playing(page) {
  for (let i = 0; i < 60; i++) {
    const a = await video(page);
    if (a && !a.paused && a.rs >= 3) {
      await sleep(2000);
      const b = await video(page);
      if (b && b.t > a.t + 1) return true;
    }
    await sleep(500);
  }
  return false;
}
(async () => {
  const browser = await pw.chromium.launch({channel: 'chrome'});
  const ctx = await browser.newContext({locale: 'en-US', viewport: {width: 1280, height: 800}});
  const r = await ctx.request.fetch(B + '/api/v1/session', {method: 'POST',
    headers: {'X-Nightingale-TV': '1', 'Content-Type': 'application/json'},
    data: JSON.stringify({name: process.env.NTV_ADMIN, password: process.env.NTV_ADMIN_PW})});
  if (r.status() !== 200) throw new Error('login ' + r.status());
  const page = await ctx.newPage();
  page.on('pageerror', e => fail('page error ' + e.message));
  await page.goto(B + `/profiles/${pid}/watch/${encodeURIComponent(channel)}`, {timeout: 60000});
  await sleep(2500);
  await page.evaluate(() => { const p = document.querySelector('flt-semantics-placeholder'); p && p.click(); });
  if (phase === 'full') {
    let said = false;
    for (let i = 0; i < 30 && !said; i++) {
      // Flutter's semantics tree carries the text as content or as a label.
      said = await page.evaluate(() => (document.documentElement.textContent || '').includes('All streams are in use') ||
        [...document.querySelectorAll('[aria-label]')].some(e => e.getAttribute('aria-label').includes('All streams are in use')));
      if (!said) await sleep(500);
    }
    await page.screenshot({path: 'shots/streams-full.png'});
    if (said) console.log('FULL the player says "All streams are in use"'); else fail('no "All streams are in use"');
  } else {
    if (await playing(page)) console.log('PLAYING ' + new Date().toISOString()); else fail('not playing');
    if (phase === 'watch') await sleep(hold * 1000);
    if (phase === 'close') {
      await page.close({runBeforeUnload: true});
      console.log('CLOSED ' + new Date().toISOString());
      await sleep(1000);
    }
  }
  await browser.close();
})().catch(e => { fail(e.stack || e); }).finally(() => process.exit(failed ? 1 : 0));

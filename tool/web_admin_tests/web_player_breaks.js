// Web admin, web player through a commercial break and a programming block's start (docker-web-player
// 4.3). The host script sets the channel up (breaks on, the anchor moved so a break is about 2 minutes
// away, a block starting a few minutes later) and passes CHANNEL, BREAK_AT and BLOCK_AT (ISO times) and
// BLOCK_TITLE (the block's first program). Plays the channel in Google Chrome until a minute after the
// block starts: the picture never stalls, the break plays between the program's parts, and the block's
// program follows. NTV_BASE, NTV_PROFILE, NTV_ADMIN, NTV_ADMIN_PW as for web_player.js.
const pw = require('playwright');
const fs = require('fs');
const B = process.env.NTV_BASE, pid = process.env.NTV_PROFILE, channel = process.env.CHANNEL;
const breakAt = Date.parse(process.env.BREAK_AT), blockAt = Date.parse(process.env.BLOCK_AT);
const blockTitle = process.env.BLOCK_TITLE;
const sleep = ms => new Promise(r => setTimeout(r, ms));
let failed = 0;
const ok = m => console.log('OK ' + m);
const fail = m => { failed++; console.log('FAIL ' + m); };
(async () => {
  fs.mkdirSync('shots', {recursive: true});
  const browser = await pw.chromium.launch({channel: 'chrome'});
  const ctx = await browser.newContext({locale: 'en-US', viewport: {width: 1280, height: 800}});
  const r = await ctx.request.fetch(B + '/api/v1/session', {method: 'POST',
    headers: {'X-Nightingale-TV': '1', 'Content-Type': 'application/json'},
    data: JSON.stringify({name: process.env.NTV_ADMIN, password: process.env.NTV_ADMIN_PW})});
  if (r.status() !== 200) throw new Error('login ' + r.status());
  const page = await ctx.newPage();
  page.on('pageerror', e => fail('page error ' + e.message));
  // What the player learns is on at the picture: piece by piece.
  const pieces = [];
  page.on('response', async s => {
    if (!s.url().includes('/now?')) return;
    try {
      const j = await s.json();
      const key = j.piece && j.piece.start;
      if (key && !pieces.some(p => p.start === key)) {
        pieces.push({start: key, end: j.piece.end, item: j.piece.item || null, title: j.program && j.program.title});
        console.log(`PIECE ${key} → ${j.piece.end} ${j.piece.item ? 'program ' + (j.program && j.program.title) : 'break or card'}`);
      }
    } catch {}
  });
  await page.goto(B + `/profiles/${pid}/watch/${encodeURIComponent(channel)}`, {timeout: 60000});
  await sleep(3000);
  const video = () => page.evaluate(() => { const v = document.querySelector('video'); return v && {t: v.currentTime, p: v.paused, rs: v.readyState}; });
  const until = blockAt + 75000;
  let last = null, stalls = 0, shotBreak = false, shotBlock = false;
  while (Date.now() < until) {
    await sleep(5000);
    const v = await video();
    if (!v || v.p) { fail('not playing at ' + new Date().toISOString() + ' ' + JSON.stringify(v)); stalls++; }
    else if (last && v.t - last.t < 3.5) { stalls++; console.log(`SLOW ${new Date().toISOString()} +${(v.t - last.t).toFixed(1)} s in 5 s`); }
    last = v;
    if (!shotBreak && Date.now() > breakAt + 20000) { shotBreak = true; await page.screenshot({path: 'shots/breaks-1-break.png'}); }
    if (!shotBlock && Date.now() > blockAt + 30000) { shotBlock = true; await page.screenshot({path: 'shots/breaks-2-block.png'}); }
  }
  if (stalls === 0) ok('the picture moved on every 5 s, start to end'); else fail(`${stalls} stalls`);
  const brk = pieces.find(p => !p.item && Math.abs(Date.parse(p.start) - breakAt) < 90000);
  const before = brk && pieces.find(p => p.item && p.end === brk.start);
  if (brk) ok(`the break played: ${brk.start} → ${brk.end}${before ? ', after "' + before.title + '"' : ''}`);
  else fail('no break seen near ' + new Date(breakAt).toISOString());
  const block = pieces.find(p => p.item && p.title === blockTitle && Date.parse(p.start) >= blockAt - 60000);
  if (block) ok(`the block's program "${blockTitle}" followed at ${block.start}`); else fail(`no "${blockTitle}" from the block`);
  console.log(failed ? `DONE with ${failed} failures` : 'DONE all passed');
  await browser.close();
})().catch(e => { fail(e.stack || e); }).finally(() => process.exit(failed ? 1 : 0));

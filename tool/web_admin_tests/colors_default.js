// Web admin: the Servers page's colours section sets a source to Default (servers-menu-default-colour 5.4),
// and the web guide then draws that source's programmes in its own programme colour: the guide API
// gives them no hex, and the key still lists the source. Needs a profile NTV_PROFILE whose first
// colour source (its media server) has programmes. With only that one, an M3U source from
// NTV_M3U_URL (any playlist the server can read) is added for the colours section to show, and
// removed at the end. Run from a folder with
// playwright installed, against a server (Linux bundle --server, or the Docker image), with
// NTV_ADMIN_PW set. The source's colour is put back afterwards.
const {chromium}=require('playwright');
const B=process.env.NTV_BASE||'http://192.168.77.1:8484', pid=process.env.NTV_PROFILE, pw=process.env.NTV_ADMIN_PW;
const shot=(p,n)=>p.screenshot({path:'shots/cd-'+n+'.png'});
const fail=m=>{console.log('FAIL',m);process.exitCode=1};
const ok=m=>console.log('OK',m);
const api=async(ctx,m,p,b,etag)=>{const r=await ctx.request.fetch(B+'/api/v1/'+p,{method:m,headers:{'X-Nightingale-TV':'1','Content-Type':'application/json',...(etag?{'If-Match':etag}:{})},data:b?JSON.stringify(b):undefined});
  let j=null;try{j=JSON.parse(await r.text())}catch{}return {s:r.status(),j}};
const labels=page=>page.evaluate(()=>[...document.querySelectorAll('flt-semantics')].map(e=>(e.getAttribute('aria-label')||e.innerText||'').trim()));
async function open(ctx,path){
  const page=await ctx.newPage(); page.on('pageerror',e=>fail('page error '+e.message));
  await page.goto(B+`/profiles/${pid}/${path}`,{timeout:60000}); await page.waitForTimeout(4000);
  await page.evaluate(()=>{const p=document.querySelector('flt-semantics-placeholder'); p&&p.click()});
  await page.waitForTimeout(1500);
  // The account onboarding opens over a fresh web admin: Skip it.
  const skip=page.getByRole('button',{name:'Skip',exact:true});
  if(await skip.count()){await skip.first().click(); await page.waitForTimeout(1500)}
  return page;
}
(async()=>{
  require('fs').mkdirSync('shots',{recursive:true});
  const ctx=await chromium.launch().then(b=>b.newContext({locale:'en-US',viewport:{width:1280,height:1000}}));
  if((await api(ctx,'POST','session',{name:'admin',password:pw})).s!=200) throw 'login';
  const rev=async()=>(await ctx.request.fetch(B+`/api/v1/profiles/${pid}/logo`)).headers()['etag'];
  let colors=(await api(ctx,'GET',`profiles/${pid}/colors`)).j;
  let added=null;
  if((colors.sources||[]).length<2){
    const r=await api(ctx,'POST',`profiles/${pid}/live-sources`,{name:'Default check',playlistUrl:process.env.NTV_M3U_URL},await rev());
    if(r.s>=300) throw 'add M3U '+r.s+' '+JSON.stringify(r.j);
    added=r.j.id||r.j.source?.id; ok('added an M3U source for a second colour');
    colors=(await api(ctx,'GET',`profiles/${pid}/colors`)).j;
  }
  if(!colors.on) await api(ctx,'PUT',`profiles/${pid}/colors`,{on:true},await rev());
  colors=(await api(ctx,'GET',`profiles/${pid}/colors`)).j;
  if((colors.palette||[])[0]?.name!=='default'||colors.palette[0].hex!==null) fail('palette: Default is not first, without a hex');
  else ok('palette: Default first, no hex');
  const source=colors.sources[0], before=source.color;
  if(before==='default') throw 'the first source is already Default';

  // The dropdown on the Servers page: open it, pick Default.
  const page=await open(ctx,'servers');
  const all=await labels(page);
  const current=colors.palette.find(c=>c.name===before).label;
  const dropdown=page.getByRole('button',{name:current}).first();
  if(!(await dropdown.count())) {fail('no dropdown showing '+current+' '+JSON.stringify(all.slice(0,40))); process.exit()}
  await dropdown.scrollIntoViewIfNeeded(); await dropdown.click(); await page.waitForTimeout(1500);
  await shot(page,'menu');
  const item=page.getByRole('menuitem',{name:'Default'}).or(page.getByRole('option',{name:'Default'})).or(page.getByRole('button',{name:'Default'}));
  await item.last().click(); await page.waitForTimeout(2500);
  await shot(page,'chosen');
  const after=((await api(ctx,'GET',`profiles/${pid}/colors`)).j.sources||[]).find(s=>s.key===source.key);
  if(after?.color!=='default'||after?.hex!==null) fail('dropdown: saved '+JSON.stringify(after)); else ok('dropdown: '+source.name+' set to Default');

  // The guide: that source's programmes have no hex (drawn in the guide's own colour); the key lists it.
  const guide=(await api(ctx,'GET',`profiles/${pid}/guide`)).j;
  const progs=(guide.channels||[]).flatMap(c=>c.airings||[]).filter(p=>p.source===source.key);
  if(!progs.length) fail('guide: no programmes from '+source.name);
  else if(progs.some(p=>p.color!==null)) fail('guide: a Default programme has a colour '+JSON.stringify(progs.find(p=>p.color!==null)));
  else ok('guide: '+progs.length+' programmes from '+source.name+' have no colour of their own');
  const g=await open(ctx,'guide'); await shot(g,'guide');
  if(!(await labels(g)).some(l=>l.includes(source.name))) fail('guide: the key has no '+source.name); else ok('guide: the key lists '+source.name);

  await api(ctx,'PUT',`profiles/${pid}/colors`,{colors:{[source.key]:before}},await rev());
  if(added) await api(ctx,'DELETE',`profiles/${pid}/live-sources/${added}`,null,await rev());
  await ctx.browser().close();
  console.log(process.exitCode?'DONE with failures':'DONE all passed');
})().catch(e=>{console.log('FAIL',e);process.exitCode=1}).finally(()=>process.exit());

// Web admin: Account (account task 6.3). Run from a folder with playwright installed, in the Playwright
// container on the host's network, against a server (the Linux bundle --server, or the Docker image) that
// has never answered the Account onboarding, with NTV_ADMIN_PW set (the first admin's password).
//   - an admin of the new server gets the onboarding dialog: Your own Supabase only, Continue and Skip
//     (shown upright on a phone by touch, then skipped with a mouse), and not again after Skip;
//   - a user never sees it, has no Account page, and the API refuses it;
//   - the Account page at /account, and Not found at /household-sync;
//   - with OWN_URL and OWN_KEY (an own Supabase project deployed without SMTP): Create account, the
//     wrong-password message, and Sign in with the same email and password, through the page.
const {chromium}=require('playwright');
const B=process.env.NTV_BASE||'http://127.0.0.1:8484', pw=process.env.NTV_ADMIN_PW;
const ownUrl=process.env.OWN_URL, ownKey=process.env.OWN_KEY, ownEmail=process.env.OWN_EMAIL||'admin-webtest@example.org';
const shot=(p,n)=>p.screenshot({path:'shots/account-'+n+'.png'});
const fail=m=>{console.log('FAIL',m);process.exitCode=1};
const ok=m=>console.log('OK',m);
const api=async(ctx,m,p,b)=>{const r=await ctx.request.fetch(B+'/api/v1/'+p,{method:m,headers:{'X-Nightingale-TV':'1','Content-Type':'application/json'},data:b?JSON.stringify(b):undefined});
  const t=await r.text();let j=null;try{j=JSON.parse(t)}catch{}return {s:r.status(),j}};
const labels=page=>page.evaluate(()=>[...document.querySelectorAll('flt-semantics')].map(e=>(e.getAttribute('aria-label')||e.innerText||'').trim()));
const has=async(page,text)=>(await labels(page)).some(l=>l.includes(text));
async function open(name,password,opts,path='/'){
  const browser=await chromium.launch();
  const ctx=await browser.newContext({locale:'en-US',...opts});
  const r=await api(ctx,'POST','session',{name,password}); if(r.s!=200) throw 'login '+name+' '+r.s;
  const page=await ctx.newPage(); page.on('pageerror',e=>fail('page error '+e.message));
  await page.goto(B+path,{timeout:60000}); await page.waitForTimeout(3000);
  await page.evaluate(()=>{const p=document.querySelector('flt-semantics-placeholder'); p&&p.click()});
  await page.waitForTimeout(2000);
  return {browser,ctx,page};
}
// DIALOG=1 (a new server, OWN_URL and OWN_KEY set): Create account through the onboarding dialog itself,
// the wrong-password message there first; the dialog closes once the server is signed in.
async function dialogSignIn(){
  const {browser,ctx,page}=await open('admin',pw,{viewport:{width:1280,height:900}});
  await has(page,'Your own Supabase')?ok('the dialog shows'):fail('no dialog');
  const field=async(label,text)=>{const f=page.getByRole('textbox',{name:label,exact:true});await f.click();await page.waitForTimeout(300);
    await page.keyboard.press('Control+A');await page.keyboard.type(text,{delay:15});await page.waitForTimeout(300)};
  await field('Project address',ownUrl); await field('Publishable key',ownKey);
  await page.getByRole('button',{name:'Continue'}).click(); await page.waitForTimeout(4000);
  await has(page,'No email is sent')?ok('the dialog\'s password step'):fail('no password step in the dialog');
  await field('Email',ownEmail); await field('Password','not the password');
  await page.getByRole('button',{name:'Sign in'}).last().click(); await page.waitForTimeout(4000);
  await has(page,"That email and password don't match.")?ok('the wrong-password message in the dialog'):fail('no wrong-password message in the dialog');
  await page.getByRole('button',{name:'Create account'}).first().click(); await page.waitForTimeout(800);
  const ownPw='dialog pw '+Date.now();
  await field('Email','dialog-'+ownEmail); await field('Password',ownPw); await field('Password again',ownPw);
  await page.getByRole('button',{name:'Create account'}).last().click(); await page.waitForTimeout(6000);
  const a=(await api(ctx,'GET','account')).j;
  a&&(a.stage==='signedIn'||a.stage==='choosingJoin')?ok('Create account in the dialog signed the server in'):fail('dialog Create account: '+JSON.stringify(a));
  !(await has(page,'No email is sent'))?ok('the dialog closed'):fail('the dialog stayed open');
  a&&a.onboardingDue===false?ok('not due again'):fail('still due');
  await shot(page,'dialog-signed-in');
  await browser.close();
}
(async()=>{
  require('fs').mkdirSync('shots',{recursive:true});
  if(process.env.DIALOG==='1'){await dialogSignIn();return}
  // ---- A new server: the onboarding, upright on a phone by touch ----
  let {browser,ctx,page}=await open('admin',pw,{viewport:{width:390,height:844},isMobile:true,hasTouch:true});
  let a=(await api(ctx,'GET','account')).j;
  a&&a.onboardingDue===true?ok('a new server: onboarding due'):fail('onboardingDue '+JSON.stringify(a));
  await has(page,'Your own Supabase')?ok('the dialog shows Your own Supabase (phone)'):fail('no dialog on the phone');
  !(await has(page,'Sign in to Nightingale TV'))?ok('no Sign in screen on the server'):fail('Sign in screen on the server');
  await has(page,'Skip')&&await has(page,'Continue')?ok('Continue and Skip'):fail('Continue or Skip missing');
  await shot(page,'dialog-phone');
  const overflow=await page.evaluate(()=>document.documentElement.scrollWidth>window.innerWidth);
  !overflow?ok('nothing overflows upright'):fail('the dialog overflows the phone');
  await browser.close();

  // ---- Skipped with a mouse on a computer; not again ----
  ({browser,ctx,page}=await open('admin',pw,{viewport:{width:1280,height:900}}));
  await has(page,'Your own Supabase')?ok('the dialog shows (computer)'):fail('no dialog on the computer');
  await shot(page,'dialog');
  await page.getByRole('button',{name:'Skip'}).click(); await page.waitForTimeout(1500);
  !(await has(page,'Skip'))?ok('Skip closes it'):fail('the dialog stayed');
  a=(await api(ctx,'GET','account')).j;
  a&&a.onboardingDue===false?ok('the answer is recorded'):fail('still due after Skip');
  await page.reload(); await page.waitForTimeout(3000);
  await page.evaluate(()=>{const p=document.querySelector('flt-semantics-placeholder'); p&&p.click()}); await page.waitForTimeout(1500);
  !(await has(page,'Skip'))?ok('not again after Skip'):fail('the dialog came back');
  // ---- The Account page, and the old address ----
  await page.goto(B+'/account'); await page.waitForTimeout(3000);
  await page.evaluate(()=>{const p=document.querySelector('flt-semantics-placeholder'); p&&p.click()}); await page.waitForTimeout(1500);
  const boxes=(await page.getByRole('textbox',{name:'Project address'}).count())+(await page.getByRole('textbox',{name:'Publishable key'}).count());
  await has(page,'Your own Supabase')&&boxes===2?ok('the Account page asks for your own Supabase'):fail('the Account page');
  await shot(page,'page');
  await page.goto(B+'/household-sync'); await page.waitForTimeout(3000);
  await page.evaluate(()=>{const p=document.querySelector('flt-semantics-placeholder'); p&&p.click()}); await page.waitForTimeout(1500);
  await has(page,'There is no page here.')?ok('/household-sync is Not found'):fail('/household-sync is not Not found');
  // ---- A user ----
  const userPw='webtest-'+Date.now();
  let r=await api(ctx,'POST','users',{name:'kim',password:userPw,role:'user',profiles:[]});
  if(r.s!=200&&r.s!=201) fail('adding a user: '+r.s+' '+JSON.stringify(r.j));
  await browser.close();
  ({browser,ctx,page}=await open('kim',userPw,{viewport:{width:1280,height:900}}));
  !(await has(page,'Your own Supabase'))?ok('a user gets no onboarding'):fail('a user got the onboarding');
  !(await has(page,'Account'))?ok('a user has no Account page'):fail('a user sees Account');
  for(const [m,p] of [['GET','account'],['PUT','account/backend'],['POST','account/sign-in/password'],['POST','account/onboarding']]){
    const x=await api(ctx,m,p,{});
    x.s===403?ok(`a user is refused ${m} ${p}`):fail(`${m} ${p} answered ${x.s} to a user`);
  }
  await browser.close();
  ({browser,ctx}=await open('admin',pw,{viewport:{width:1280,height:900}}));
  const users=(await api(ctx,'GET','users')).j||[];
  for(const u of (users.users||users)) if(u.name==='kim') await api(ctx,'DELETE','users/'+u.id);
  await browser.close();

  // ---- Your own Supabase: Create account, a wrong password, Sign in ----
  if(!ownUrl||!ownKey){console.log('SKIP own Supabase sign-in: set OWN_URL and OWN_KEY');return}
  ({browser,ctx,page}=await open('admin',pw,{viewport:{width:1280,height:900}},'/account'));
  // Flutter's text fields take typed keys, as a person types them.
  const field=async(label,text)=>{const f=page.getByRole('textbox',{name:label,exact:true});await f.click();await page.waitForTimeout(300);
    await page.keyboard.press('Control+A');await page.keyboard.type(text,{delay:15});await page.waitForTimeout(300)};
  await field('Project address',ownUrl); await field('Publishable key',ownKey);
  await page.getByRole('button',{name:'Continue'}).click(); await page.waitForTimeout(4000);
  await has(page,'No email is sent')?ok('the password step'):fail('no password step');
  const ownPw='webtest pw '+Date.now();
  await page.getByRole('button',{name:'Create account'}).first().click(); await page.waitForTimeout(800);
  await field('Email',ownEmail); await field('Password',ownPw); await field('Password again',ownPw);
  await page.getByRole('button',{name:'Create account'}).last().click(); await page.waitForTimeout(5000);
  a=(await api(ctx,'GET','account')).j;
  a&&(a.stage==='signedIn'||a.stage==='choosingJoin')?ok('Create account signed the server in'):fail('Create account: '+JSON.stringify(a));
  if(a&&a.stage==='choosingJoin'){await page.getByRole('button',{name:"Replace it with this server's setup"}).click();await page.waitForTimeout(4000)}
  await shot(page,'signed-in');
  await api(ctx,'POST','account/sign-out'); await page.reload(); await page.waitForTimeout(3000);
  await page.evaluate(()=>{const p=document.querySelector('flt-semantics-placeholder'); p&&p.click()}); await page.waitForTimeout(1500);
  await field('Email',ownEmail); await field('Password','not the password');
  await page.getByRole('button',{name:'Sign in'}).last().click(); await page.waitForTimeout(4000);
  await has(page,"That email and password don't match.")?ok('the wrong-password message'):fail('no wrong-password message');
  await field('Password',ownPw);
  await page.getByRole('button',{name:'Sign in'}).last().click(); await page.waitForTimeout(5000);
  a=(await api(ctx,'GET','account')).j;
  a&&a.stage==='signedIn'?ok('Sign in with the same email and password'):fail('Sign in: '+JSON.stringify(a));
  await shot(page,'signed-in-again');
  await browser.close();
})().catch(e=>{fail(String(e));process.exit(1)});

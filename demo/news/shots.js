/* the pictures and clips beside the releases in What's new (media/new-<version>-<light|dark>.webp and .mp4), taken from the running app:
     node demo/news/shots.js [out dir] [scene …]      needs playwright, ffmpeg and a network; answers are kept in $CACHE
   the app is served from this folder under its real address, so the workers answer. analytics and covers of real records are blocked, and streams are replaced by silence.
   clips run on a clock of their own, one step a frame, so they are smooth however slow the machine is */
const {chromium}=require('playwright'),fs=require('fs'),path=require('path'),crypto=require('crypto'),{spawnSync}=require('child_process');
const ROOT=path.join(__dirname,'../..'),OUT=path.resolve(process.argv[2]||path.join(ROOT,'media')),only=process.argv.slice(3),CACHE=process.env.CACHE||fs.mkdtempSync('/tmp/welle-'),HOST='https://welle-radio.netlify.app/';
const W=390,H=560,FPS=30,CH=300,ST='cf0140f1-6299-4841-8e2d-3acd95a93eb0'; // ABC Lounge, Paris. a picture is CH px of the phone's height
const MIME={html:'text/html',svg:'image/svg+xml',png:'image/png',webp:'image/webp',mp4:'video/mp4',webmanifest:'application/json'};
const wav=(()=>{const n=8000*120,b=Buffer.alloc(44+n,128);b.write('RIFF',0);b.writeUInt32LE(36+n,4);b.write('WAVEfmt ',8);b.writeUInt32LE(16,16);b.writeUInt16LE(1,20);b.writeUInt16LE(1,22);b.writeUInt32LE(8000,24);b.writeUInt32LE(8000,28);b.writeUInt16LE(1,32);b.writeUInt16LE(8,34);b.write('data',36);b.writeUInt32LE(n,40);return b})();
async function route(r){const q=r.request(),u=q.url();
  if(u.startsWith(HOST)){const f=path.join(ROOT,new URL(u).pathname.slice(1)||'index.html');return fs.existsSync(f)?r.fulfill({body:fs.readFileSync(f),contentType:MIME[f.split('.').pop()]||'text/plain'}):r.fulfill({status:404,body:''})}
  if(q.resourceType()==='media')return r.fulfill({body:wav,contentType:'audio/wav'});
  if(/googletagmanager|google-analytics|dzcdn|welle-sync|welle-plays/.test(u))return r.abort();
  if(q.method()!=='GET')return r.continue();
  const k=path.join(CACHE,crypto.createHash('sha1').update(u).digest('hex'));
  try{if(!fs.existsSync(k)){const a=await r.fetch({timeout:40000});if(!a.ok())return r.fulfill({response:a});fs.writeFileSync(k+'.h',JSON.stringify(a.headers()));fs.writeFileSync(k,await a.body())}
    const h=JSON.parse(fs.readFileSync(k+'.h'));delete h['content-encoding'];delete h['content-length'];h['access-control-allow-origin']='*';await r.fulfill({body:fs.readFileSync(k),headers:h})}catch(e){await r.abort().catch(()=>{})}}
const wait=(p,t)=>p.waitForTimeout(t);
async function open(b,theme,{store={},url='?station='+ST,clock,h=H}={}){const c=await b.newContext({viewport:{width:W,height:h},deviceScaleFactor:2,colorScheme:theme,hasTouch:true,isMobile:true});await c.route('**/*',route);const p=await c.newPage();
  p.on('pageerror',e=>console.error('page:',e.message));if(clock)await p.clock.install();
  await p.addInitScript(o=>{if(sessionStorage.x)return;sessionStorage.x=1;for(const k in o)localStorage['welle.'+k]=JSON.stringify(o[k])},{toured:true,onboarded:true,deckSeen:true,news:99,...store});
  await p.goto(HOST+url);return p}
const ready=p=>p.waitForFunction(()=>!/\b(booting|pre|entering)\b/.test(document.body.className),null,{timeout:60000}).then(()=>wait(p,1500));
const chip=(p,t)=>p.locator('#hchips .pill',{hasText:t}).first().tap().then(()=>wait(p,700)),card=(p,t)=>p.locator('.hcard',{hasText:t}).first().tap().then(()=>wait(p,900)),row=(p,t)=>p.locator('#sheet .row',{hasText:t}).first().tap();
const browse=async p=>{await p.tap('#views [data-m=tags]');await wait(p,1800)},hold=(p,l)=>l.click({button:'right'}).then(()=>wait(p,900));
/* one frame of a clip: the page's clock moves a step, and its css animations with it */
const step=async(p,ms=1000/FPS)=>{await p.clock.runFor(ms);await p.evaluate(ms=>{const m=window.__m||=new WeakMap;for(const a of document.getAnimations()){if(!m.has(a)){m.set(a,0);a.pause()}const t=m.get(a)+ms,e=a.effect.getComputedTiming().endTime;m.set(a,t);if(t>=e)a.finish();else a.currentTime=t}},ms)};
const freeze=async p=>{await p.clock.pauseAt(await p.evaluate(()=>Date.now())+200);await step(p,1)};
/* pictures: [top of the crop, what to do first]. clips: [top, frames, what to do first, what happens before frame i] */
const STILL={
  '2.15.0':[52,async p=>{await browse(p);await chip(p,'Genres');await card(p,/^Jazz/);await chip(p,'Countries');await card(p,/^France/);await chip(p,/^All$/);await wait(p,3500);await p.evaluate(()=>document.getElementById('hbody').scrollTop=0);await wait(p,600)}],
  '2.11.0':[488,async p=>{await p.locator('#readout').click({delay:650});await p.mouse.move(2,2);await wait(p,900)},{h:800}],
  '2.10.0':[164,async p=>{await browse(p);await chip(p,/^Songs$/);await wait(p,800)},{store:{songs:[['Nina Simone','Feeling Good',4,1],['Air','La Femme d’Argent',9],['Miles Davis','So What',15],['Césaria Évora','Sodade',22,1],['Chet Baker','Almost Blue',31]].map(([a,b,m,f])=>({a,b,s:ST,n:'ABC Lounge',t:Date.now()-m*6e4,...(f&&{f})}))}}],
  '2.8.9':[56,async p=>{await p.tap('#qplay');await wait(p,1500);for(let i=0;i<2;i++){await p.tap('#dgrip');await wait(p,1100)}}],
  '2.8.0':[178,async p=>{await browse(p);const at=()=>p.evaluate(()=>{const b=document.getElementById('hbody');b.scrollTop+=b.querySelector('.rare').parentNode.getBoundingClientRect().top-132});await at();await p.waitForSelector('.rare:not(.wait)',{timeout:20000});await at();await wait(p,1200)},{h:700}],
  '2.7.0':[178,async p=>{await browse(p);await p.evaluate(()=>{const b=document.getElementById('hbody');b.scrollTop+=b.querySelector('.rise').getBoundingClientRect().top-116});await wait(p,1200)},{h:700}],
  '2.6.0':[260,async p=>{await p.tap('#cog');await wait(p,1200)}],
  '2.5.3':[164,async p=>{await browse(p);await chip(p,/^Stations$/);await p.locator('#hbody .row').nth(1).tap();await wait(p,3000)}],
  '2.5.2':[4,async p=>{await p.waitForSelector('#ann:not([hidden])',{timeout:60000});await wait(p,1500)},{store:{news:0},url:'',h:700}],
  '2.5.1':[52,async p=>{await browse(p);await chip(p,'Languages');await card(p,/^Spanish/);await chip(p,'Countries');await card(p,/^Peru/);await chip(p,/^All$/);await p.evaluate(()=>{const b=document.getElementById('hbody'),h=[...b.querySelectorAll('h2')].find(x=>/^Popular stations/.test(x.textContent));b.scrollTop+=h.getBoundingClientRect().top-122});await wait(p,1200)}],
  '2.2.9':[110,async p=>{await browse(p);await p.tap('#bq');await p.keyboard.type('folk');await wait(p,5000)}],
  '2.2.8':[110,async p=>{await browse(p);await p.tap('#bq');await p.keyboard.type('rap');await wait(p,5000)}],
  '2.2.7':[164,async p=>{await browse(p);await chip(p,/^Stations$/);for(const i of [6,3,1]){await p.locator('#hbody .row').nth(i).tap();await wait(p,1500);await p.keyboard.press('s')}await chip(p,'My stations');await wait(p,5500)},{store:{sels:[{pick:{genre:['jazz'],country:['France']}}]}}],
  '2.1.2':[110,async p=>{await browse(p);await chip(p,'Topics');await wait(p,1500)}],
  '2.0.1':[110,async p=>{await browse(p);await chip(p,'Genres');await wait(p,1500)}],
  '2.0.0':[52,async p=>{await browse(p);await chip(p,'Genres');await card(p,/^Jazz/);await chip(p,'Countries');await card(p,/^France/);await chip(p,/^All$/);await wait(p,1500);await p.evaluate(()=>document.getElementById('hbody').scrollTop=0);await wait(p,600)}],
  '1.13.0':[250,async p=>{await p.tap('#qplay');await wait(p,9000)}],
  '1.11.0':[50,async p=>{await browse(p);await p.tap('#bq');await p.keyboard.type('fado');await wait(p,6000);await p.evaluate(()=>{const h=[...document.querySelectorAll('#hbody .sec')].find(x=>/^More stations/.test(x.textContent)),b=document.getElementById('hbody');b.scrollTop+=h.getBoundingClientRect().top-b.getBoundingClientRect().top-84});await wait(p,500)}],
  '1.8.0':[70,async p=>{await p.waitForSelector('.onb:not([hidden])',{timeout:40000});await wait(p,1200);for(const t of ['Jazz','Electronic'])await p.locator('.onb .pill',{hasText:t}).first().tap();await wait(p,600)},{url:'',store:{toured:false,onboarded:false}}],
  '1.7.0':[252,async p=>{await p.tap('#qplay');await wait(p,1500);await p.tap('#cog');await wait(p,1500)}],
  '1.6.0':[250,async p=>{await browse(p);await chip(p,/^Stations$/);await wait(p,800);await hold(p,p.locator('#hbody .row').nth(1))}],
  '1.5.0':[52,async p=>{await p.tap('#qplay');await wait(p,1500);for(let i=0;i<2;i++){await p.tap('#dgrip');await wait(p,1100)}}],
  '1.4.0':[56,async p=>{await browse(p);await chip(p,/^Stations$/);await wait(p,1200)}],
  '1.0.0':[230,async p=>{}]};
const CLIP={
  '2.12.0':[104,112,async p=>{await browse(p);await chip(p,'Genres');await wait(p,1500);p.cdp=await p.context().newCDPSession(p)},async(p,i)=>{const t=(type,pts)=>p.cdp.send('Input.dispatchTouchEvent',{type,touchPoints:pts});for(const [s,a,b] of [[14,330,110],[68,60,280]]){const j=i-s,x=a+(b-a)*(1-Math.cos(Math.min(1,j/22)*Math.PI))/2;if(j===0)await t('touchStart',[{x:a,y:300}]);else if(j>0&&j<=22)await t('touchMove',[{x,y:300}]);else if(j===23)await t('touchEnd',[])}}],
  '1.12.0':[262,120,async p=>{await p.tap('#qplay');await wait(p,1500)},async(p,i)=>{const y=470,m=p.mouse;if(i===12){await m.move(230,y);await m.down()}else if(i>12&&i<50)await m.move(230-70*(1-Math.cos((i-12)/38*Math.PI))/2,y);else if(i===56)await m.up()}],
  '1.10.0':[20,140,null,null,{url:'',store:{}}],
  '1.9.0':[0,96,async p=>{await p.tap('#cog');await wait(p,900);await row(p,'Keep devices');await wait(p,1500);p.cdp=await p.context().newCDPSession(p)},async(p,i)=>{const x=90+230*(1-Math.cos(Math.min(1,(i-22)/30)*Math.PI))/2,t=(type,pts)=>p.cdp.send('Input.dispatchTouchEvent',{type,touchPoints:pts});if(i===22)await t('touchStart',[{x:90,y:300}]);else if(i>22&&i<=52)await t('touchMove',[{x,y:300}]);else if(i===53)await t('touchEnd',[])}],
  '1.3.0':[62,144,async p=>{await p.tap('#cog');await wait(p,900);await row(p,'Keep devices');await wait(p,1200)}],
  '1.2.0':[20,110,async p=>{},async(p,i)=>{if(i===8)await p.evaluate(()=>document.getElementById('qplay').click());if(i===66)await p.evaluate(()=>document.getElementById('qplay').click())}],
  '1.1.0':[20,78,async p=>{await p.mouse.move(195,174)},async(p,i)=>{if(i>10&&i<60)await p.mouse.wheel(0,90)}]};
const ff=a=>{const r=spawnSync('ffmpeg',['-y','-loglevel','error',...a]);if(r.status)throw Error(r.stderr)};
async function shot(b,v,theme){const name=path.join(OUT,`new-${v}-${theme}`),clip=!!CLIP[v],[y,...x]=(CLIP[v]||STILL[v]),box={x:0,y,width:W,height:CH},[frames,before,each,o]=clip?x:[0,x[0],0,x[1]],T=fs.mkdtempSync('/tmp/shot-');
  const home=v==='1.10.0';let seed;if(home){const q=await open(b,theme);await ready(q);seed=await q.evaluate(()=>JSON.stringify(localStorage));await q.context().close()}
  const p=await open(b,theme,{...o,clock:clip,...(home&&{store:Object.fromEntries(Object.entries(JSON.parse(seed)).map(([k,x])=>[k.replace('welle.',''),JSON.parse(x)]))})});
  if(home){await p.waitForFunction(()=>document.body.classList.contains('home'),null,{timeout:60000,polling:30})}else if(v!=='1.8.0')await ready(p);
  if(before)await before(p);
  if(!clip)await p.screenshot({path:T+'/s.png',clip:box});
  else{await freeze(p);for(let i=0;i<frames;i++){if(each)await each(p,i);await step(p);await p.screenshot({path:`${T}/${String(i).padStart(4,'0')}.jpg`,type:'jpeg',quality:95,clip:box})}
    if(v==='1.1.0')for(let i=0;i<frames;i++)fs.copyFileSync(`${T}/${String(frames-1-i).padStart(4,'0')}.jpg`,`${T}/${String(frames+i).padStart(4,'0')}.jpg`); // and back the way it came
    ff(['-framerate',''+FPS,'-i',T+'/%04d.jpg','-c:v','libx264','-preset','slow','-crf','27','-pix_fmt','yuv420p','-movflags','+faststart',name+'.mp4']);
    fs.copyFileSync(`${T}/${String(({'2.12.0':28,'1.12.0':80,'1.10.0':50,'1.9.0':40,'1.3.0':40,'1.2.0':30,'1.1.0':72})[v]).padStart(4,'0')}.jpg`,T+'/s.png')}
  ff(['-i',T+'/s.png','-c:v','libwebp','-quality','82',name+'.webp']);fs.rmSync(T,{recursive:true});await p.context().close();console.log(path.basename(name))}
(async()=>{const b=await chromium.launch({args:['--autoplay-policy=no-user-gesture-required']}),all=[...Object.keys(STILL),...Object.keys(CLIP)].filter(v=>!only.length||only.includes(v)),jobs=all.flatMap(v=>['light','dark'].map(t=>[v,t]));
  await Promise.all([0,1,2].map(async()=>{for(let j;j=jobs.shift();)await shot(b,...j).catch(e=>console.error(...j,e.message.slice(0,300)))}));await b.close()})();

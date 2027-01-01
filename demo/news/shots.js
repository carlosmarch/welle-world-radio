/* the pictures and clips beside the releases in What's new (media/new-<version>-<light|dark>.webp and .mp4), taken from the running app:
     node demo/news/shots.js [out dir] [scene …]      needs playwright, ffmpeg and a network; answers are kept in $CACHE
   the app is served from this folder under its real address, so the workers answer. analytics and covers of real records are blocked, and streams are replaced by silence.
   clips run on a clock of their own, one step a frame, so they are smooth however slow the machine is */
const {chromium}=require('playwright'),fs=require('fs'),path=require('path'),crypto=require('crypto'),{spawnSync}=require('child_process');
const ROOT=path.join(__dirname,'../..'),OUT=path.resolve(process.argv[2]||path.join(ROOT,'media')),only=process.argv.slice(3),CACHE=process.env.CACHE||fs.mkdtempSync('/tmp/welle-'),HOST='https://welleradio.app/';
const W=390,H=560,FPS=30,CH=300,ST='cf0140f1-6299-4841-8e2d-3acd95a93eb0'; // ABC Lounge, Paris. a picture is CH px of the phone's height
/* the releases that have a clip: their description in RELEASES starts with *. the rest only get the still of their scene */
const CLIPS=new Set([...fs.readFileSync(path.join(ROOT,'index.html'),'utf8').matchAll(/^ *\['([\d.]+)','[^']*','[^']*','\*/gm)].map(m=>m[1]));
const MIME={html:'text/html',svg:'image/svg+xml',png:'image/png',webp:'image/webp',mp4:'video/mp4',webmanifest:'application/json'};
const wav=(()=>{const n=8000*120,b=Buffer.alloc(44+n,128);b.write('RIFF',0);b.writeUInt32LE(36+n,4);b.write('WAVEfmt ',8);b.writeUInt32LE(16,16);b.writeUInt16LE(1,20);b.writeUInt16LE(1,22);b.writeUInt32LE(8000,24);b.writeUInt32LE(8000,28);b.writeUInt16LE(1,32);b.writeUInt16LE(8,34);b.write('data',36);b.writeUInt32LE(n,40);return b})();
/* a made-up record cover: grooves in dots, so no real one ends up in a picture */
const sleeve=u=>{const n=parseInt(crypto.createHash('sha1').update(u.replace(/\d+x\d+.*/,'')).digest('hex').slice(0,4),16),dark=n%2,a=18+n%64,b=18+(n>>6)%64;let c='';for(let y=0;y<20;y++)for(let x=0;x<20;x++){const d=Math.hypot(x*5+2.5-a,y*5+2.5-b);c+=`<circle cx="${x*5+2.5}" cy="${y*5+2.5}" r="${(.5+1.7*(.5+.5*Math.cos(d/(4+n%4)))).toFixed(2)}"/>`}return `<svg xmlns="http://www.w3.org/2000/svg" width="500" height="500" viewBox="0 0 100 100"><path fill="${dark?'#2b2b29':'#d9d5cb'}" d="M0 0h100v100H0z"/><g fill="${dark?'#e9e6de':'#33322f'}">${c}</g></svg>`};
const cors={'access-control-allow-origin':'*','access-control-allow-headers':'*','access-control-allow-methods':'*'};
/* mail: the sync service's mailboxes, kept here. song: what the song service says. gate: holds the station list back until it resolves */
async function route(r,o={}){const q=r.request(),u=q.url();
  if(o.mail&&u.includes('welle-sync')){const id=u.split('/').pop(),m=o.mail,say=(j,status=200)=>r.fulfill({status,headers:cors,contentType:'application/json',body:JSON.stringify(j)});if(q.method()==='GET')return say(m.get(id)||{v:0});if(q.method()!=='POST')return r.fulfill({status:204,headers:cors,body:''});const b=q.postDataJSON(),v=(m.get(id)||{v:0}).v;if(b.v!==v)return say(m.get(id),409);m.set(id,{v:v+1,d:b.d});return say({v:v+1})}
  if('song' in o&&u.includes('welle-now'))return r.fulfill({headers:cors,contentType:'application/json',body:JSON.stringify(o.song?{t:o.song,...(o.art&&{a:'a'.repeat(32)})}:{})});
  if(o.art&&u.includes('dzcdn'))return r.fulfill({headers:cors,contentType:'image/svg+xml',body:sleeve(u)});
  if(o.gate&&u.includes('radio-browser'))await o.gate;
  if(u.startsWith(HOST)){const f=path.join(ROOT,new URL(u).pathname.slice(1)||'index.html');return fs.existsSync(f)?r.fulfill({body:fs.readFileSync(f),contentType:MIME[f.split('.').pop()]||'text/plain'}):r.fulfill({status:404,body:''})}
  if(q.resourceType()==='media')return r.fulfill({body:wav,contentType:'audio/wav'});
  if(/googletagmanager|google-analytics|dzcdn|welle-sync|welle-plays/.test(u))return r.abort();
  if(q.method()!=='GET')return r.continue();
  const k=path.join(CACHE,crypto.createHash('sha1').update(u).digest('hex'));
  try{if(!fs.existsSync(k)){const a=await r.fetch({timeout:40000});if(!a.ok())return r.fulfill({response:a});fs.writeFileSync(k+'.h',JSON.stringify(a.headers()));fs.writeFileSync(k,await a.body())}
    const h=JSON.parse(fs.readFileSync(k+'.h'));delete h['content-encoding'];delete h['content-length'];h['access-control-allow-origin']='*';await r.fulfill({body:fs.readFileSync(k),headers:h})}catch(e){await r.abort().catch(()=>{})}}
const wait=(p,t)=>p.waitForTimeout(t);
async function open(b,theme,{store={},url='?station='+ST,clock,h=H,desk,w,ua,at,...o}={}){const c=await b.newContext({...(desk?{viewport:{width:1280,height:760},deviceScaleFactor:975/(w||780)}:{viewport:{width:W,height:h},deviceScaleFactor:975/(w||W),hasTouch:true,isMobile:true}),...(ua&&{userAgent:ua}),colorScheme:theme});await c.route('**/*',r=>route(r,o));const p=await c.newPage();
  p.on('pageerror',e=>console.error('page:',e.message));if(clock)await p.clock.install(at?{time:new Date(at)}:{}); // at: when it's filmed, for what goes by the hour
 
  await p.addInitScript(o=>{if(sessionStorage.x)return;sessionStorage.x=1;for(const k in o)localStorage['welle.'+k]=JSON.stringify(o[k])},{toured:true,onboarded:true,deckSeen:true,news:99,...store});
  await p.goto(HOST+url);return p}
const ready=p=>p.waitForFunction(()=>!/\b(booting|pre|entering)\b/.test(document.body.className),null,{timeout:60000}).then(()=>wait(p,1500));
const chip=(p,t)=>p.locator('#hchips .pill',{hasText:t}).first().tap().then(()=>wait(p,700)),card=(p,t)=>p.locator('.hcard',{hasText:t}).first().tap().then(()=>wait(p,900)),row=(p,t)=>p.locator('#sheet .row',{hasText:t}).first().tap();
const browse=async p=>{await p.tap('#views [data-m=tags]');await wait(p,1800)},hold=(p,l)=>l.click({button:'right'}).then(()=>wait(p,900));
/* one frame of a clip: the page's clock moves a step, and its css animations with it */
const step=async(p,ms=1000/FPS)=>{await p.clock.runFor(ms);await p.evaluate(ms=>{const m=window.__m||=new WeakMap;for(const a of document.getAnimations()){if(!m.has(a)){m.set(a,0);a.pause()}const t=m.get(a)+ms,e=a.effect.getComputedTiming().endTime;m.set(a,t);if(t>=e)a.finish();else a.currentTime=t}},ms)};
const freeze=async p=>{for(let n=200;;n*=3)try{await p.clock.pauseAt(await p.evaluate(()=>Date.now())+n);break}catch(e){if(n>2e3)throw e} // a busy page can be past the moment before it's told to stop
  await step(p,1)};
/* scenes with a pointer, drawn like the one in browse.html: an arrow that glides to each place, gives when it presses and leaves a ring.
   o: how the page opens · y: top of the crop, or one for each frame · x, w: its left edge and width, on a computer (o.desk) · go: what to do first
   keys: [frame, where, what], where is a selector, a point or a function that finds one, what is tap, down, up or nothing · each: what else happens before frame i · n: frames, one for a picture · still: the frame shown until it plays */
const spot=async(p,t)=>{if(typeof t==='function')t=await t(p);if(Array.isArray(t))return{x:t[0],y:t[1]};const l=typeof t==='string'?p.locator(t).first():t,b=await l.boundingBox({timeout:4000});if(!b)throw Error('nowhere: '+t);return{x:b.x+b.width/2,y:b.y+b.height/2}};
function pointer(p,S){const keys=S.keys||[],desk=S.o&&S.o.desk;let at=null,k=0,from=null,to=null,held=false,hit=-99,cdp;
  const touch=async(type,q)=>{cdp=cdp||await p.context().newCDPSession(p);await cdp.send('Input.dispatchTouchEvent',{type,touchPoints:q?[{x:q.x,y:q.y}]:[]})};
  return async i=>{if(!keys.length)return;if(!at)at=await spot(p,S.from||[300,S.y0+330]);
    const [f,where,act]=keys[Math.min(k,keys.length-1)];
    if(k<keys.length){const a=Math.max(k?keys[k-1][0]:0,held?0:f-20);if(i>=a&&!to){from=at;to=await spot(p,where)}
      if(to){const t=Math.min(1,(i-a)/Math.max(1,f-a)),e=held?(1-Math.cos(t*Math.PI))/2:t<.5?4*t*t*t:1-Math.pow(-2*t+2,3)/2;at={x:from.x+(to.x-from.x)*e,y:from.y+(to.y-from.y)*e}}
      if(desk)await p.mouse.move(at.x,at.y);else if(held)await touch('touchMove',at);
      if(i>=f){at=to||at;if(act==='tap'){hit=i;if(desk)await p.mouse.click(at.x,at.y);else await p.touchscreen.tap(at.x,at.y)}else if(act==='hold'){hit=i;await p.mouse.click(at.x,at.y,{button:'right'})}
        else if(act==='down'){hit=i;held=true;if(desk)await p.mouse.down();else await touch('touchStart',at)}else if(act==='up'){held=false;if(desk)await p.mouse.up();else await touch('touchEnd')}
        k++;to=null}}
    const next=keys[Math.min(k,keys.length-1)],press=held||next[2]==='hold'&&k<keys.length&&i>next[0]-15?1:Math.max(0,1-Math.abs(i-hit-1)/4);p.track[i]={x:at.x,y:at.y,press,rip:(i-hit)/16}}}
/* the stage, as in browse.html: a soft backdrop, the piece of the interface on it with round corners and a shadow, the pointer over both, and a camera. the app is filmed first and staged after, so a zoom never touches it */
const STAGE={w:1040,h:800},stageHTML=`<body style="margin:0"><canvas id="c" width="${STAGE.w}" height="${STAGE.h}"></canvas><script>
const c=document.getElementById('c'),g=c.getContext('2d'),P=new Path2D('M3 3 L3 31 L10 24.5 L14.5 35 L19 33 L14.6 22.8 L24 22.8 Z'),W=c.width,H=c.height;
window.draw=async(src,f)=>{const im=new Image();im.src=src;await im.decode();const D=f.dark,K=f.k,rr=(x,y,w,h,r)=>{g.beginPath();g.roundRect(x,y,w,h,r)};g.setTransform(1,0,0,1,0,0);g.globalAlpha=1;
  let b=g.createLinearGradient(W*.2,0,W*.8,H);b.addColorStop(0,D?'#3a3a37':'#f6f5f1');b.addColorStop(1,D?'#262624':'#dfdcd3');g.fillStyle=b;g.fillRect(0,0,W,H);b=g.createRadialGradient(W*.22,0,0,W*.22,0,W*.7);b.addColorStop(0,D?'rgba(255,255,255,.07)':'rgba(255,255,255,.85)');b.addColorStop(1,'rgba(255,255,255,0)');g.fillStyle=b;g.fillRect(0,0,W,H);
  g.translate(W/2,H/2);g.scale(K,K);g.translate(-f.cx,-f.cy);const u=f.u,{x,y,w,h}=f.box,R=22*u;
  g.save();g.globalAlpha=f.pop;const q=.9+.1*f.pop;g.translate(x+w/2,y+h/2);g.scale(q,q);g.translate(-x-w/2,-y-h/2+(1-f.pop)*30*u);
  g.save();g.shadowColor=D?'rgba(0,0,0,.8)':'rgba(60,52,40,.4)';g.shadowBlur=50*K*u;g.shadowOffsetY=25*K*u;rr(x+12*u,y+14*u,w-24*u,h-14*u,R);g.fillStyle=D?'#161616':'#fff';g.fill();g.restore();
  rr(x-5*u,y-5*u,w+10*u,h+10*u,R+5*u);g.fillStyle=D?'rgba(255,255,255,.06)':'rgba(255,255,255,.5)';g.fill();
  rr(x,y,w,h,R);g.save();g.clip();g.imageSmoothingQuality='high';g.drawImage(im,x,y,w,h);g.restore();g.restore();
  const t=f.ptr;if(t){if(t.rip>0&&t.rip<1){const k=1-Math.pow(1-t.rip,4);g.globalAlpha=.3*(1-t.rip);g.fillStyle='#ef5a1f';g.beginPath();g.arc(t.x,t.y,32*u*(.25+1.05*k),0,7);g.fill();g.globalAlpha=1}
    g.translate(t.x,t.y);g.scale(.8*u*(1-.14*t.press),.8*u*(1-.14*t.press));g.translate(-3,-3);g.save();g.shadowColor='rgba(0,0,0,.3)';g.shadowBlur=5*K;g.shadowOffsetY=3*K;g.fillStyle='#fff';g.fill(P);g.restore();g.lineWidth=1.7;g.lineJoin='round';g.strokeStyle='#1d1d1b';g.stroke(P)}
  return c.toDataURL('image/'+(f.png?'png':'jpeg'),.96)}<\/script>`;
const ease=(i,a,b,x,y)=>{const t=Math.max(0,Math.min(1,(i-a)/(b-a)));return Math.round(x+(y-x)*(1-Math.cos(t*Math.PI))/2)};
const play=async p=>{await p.evaluate(()=>document.getElementById('qplay').click());await wait(p,1500)},sing=p=>p.waitForSelector('.sart img, .dart img',{state:'attached',timeout:20000}).then(()=>wait(p,1200)),settings=async p=>{await p.evaluate(()=>document.getElementById('cog').click());await wait(p,1200)};
const to=(p,sel,y)=>p.evaluate(([sel,y])=>{const b=document.getElementById('hbody'),[s,t]=sel.split('|'),e=[...b.querySelectorAll(s)].find(x=>!t||new RegExp(t).test(x.textContent));b.scrollTop+=e.getBoundingClientRect().top-y},[sel,y]).then(()=>wait(p,1200));
const find=async(p,t)=>{await p.evaluate(()=>document.getElementById('bq').focus());await p.keyboard.type(t);await wait(p,4500)};
/* what someone who likes jazz and soul has taught Browse */
const T0=Date.now(),TASTE={taste:{t:Object.fromEntries([['genre|jazz',40],['genre|soul',30],['genre|funk',18],['mood|chill',16],['era|1970s',12],['country|France',8]].map(([k,n])=>[k,[n,T0]])),h:{},o:['genre','mood','era']}};
const SONGS=[['Nina Simone','Feeling Good',12],['Air','La Femme d’Argent',18],['Miles Davis','So What',25],['Césaria Évora','Sodade',32],['Chet Baker','Almost Blue',41]].map(([a,b,m],i)=>({a,b,s:ST,n:'ABC Lounge',t:T0-m*6e4,c:String(i+1).repeat(32),g:129}));
/* a sync group with another device in it, sealed as the app does it. put() writes what that device would */
const CODE='c2NlbmUtb25seS1jb2RlIQ',dev=(n,b,k)=>({n,b,k,t:Date.now()});
async function group(mail,doc,p){const {subtle}=crypto.webcrypto,h=async s=>Buffer.from(await subtle.digest('SHA-256',Buffer.from(s+CODE))),key=await subtle.importKey('raw',await h('welle.sync.key:'),'AES-GCM',false,['encrypt']);
  const put=async(k,d)=>{const id=(await h(k)).toString('hex'),iv=crypto.randomBytes(12),c=Buffer.from(await subtle.encrypt({name:'AES-GCM',iv},key,Buffer.from(JSON.stringify(d))));mail.set(id,{v:((mail.get(id)||{v:0}).v)+1,d:'j'+iv.toString('base64url')+'.'+c.toString('base64url')})};
  if(doc)await put('welle.sync.id:',{v:1,s:[],f:[],h:[],t:[],n:{},g:[],e:'scene',d:{me:dev('iPhone','Safari','phone'),mac:dev('Mac','Safari','laptop')},by:'mac',...doc});if(p)await put('welle.sync.now:',{v:1,p})}
const paired=()=>({mail:new Map,ua:'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1',store:{sync:{code:CODE,dev:'me'}}}),onMac=s=>({mac:{n:'Mac',k:'laptop',i:'one',t:Date.now(),s}}),ABC={id:ST,name:'ABC Lounge',country:'France',state:'Île-de-France',url:'https://example.com/abc',lat:48.85,lon:2.35};
/* a browser's address bar over the page, and a link as a chat shows it: the two things Welle can't draw itself */
const bar=(p,t,y=12)=>p.evaluate(([t,y])=>{let b=document.getElementById('shotbar');if(!b){b=document.createElement('div');b.id='shotbar';b.style.cssText=`position:fixed;left:16px;right:16px;top:${y}px;height:48px;z-index:99;border-radius:24px;background:var(--sunk);color:var(--ink);font:500 16px/48px "Inter Tight",sans-serif;text-align:center;overflow:hidden;white-space:nowrap;box-shadow:0 0 0 1px var(--line)`;document.body.append(b)}b.innerHTML=t},[t,y]);
const SCENE={
  '2.16.4':{o:{h:700},y:120,n:1,go:async p=>{await settings(p);await row(p,'What’s new');await wait(p,2000);for(let i=0;i<2;i++){await p.evaluate(()=>{const b=document.getElementById('nbody'),i=b.querySelector('[data-src*="new-2.13.0"]');b.scrollTop+=i.getBoundingClientRect().top-205});await wait(p,2500)}}},
  '2.16.3':{o:{h:700},y:120,n:130,still:86,go:async p=>{await settings(p);await row(p,'What’s new');await wait(p,2000);p.y0=await p.evaluate(()=>{const a=document.querySelectorAll('.nshot');return [...a].findIndex(x=>/new-2\.14\.0/.test(x.dataset.clip||''))});p.y0=await p.evaluate(k=>{const b=document.getElementById('nbody'),f=e=>e.getBoundingClientRect().top-b.getBoundingClientRect().top+b.scrollTop,a=b.querySelectorAll('.nshot');return [f(a[1])-130,f(a[k])-130]},p.y0);await p.evaluate(y=>document.getElementById('nbody').scrollTop=y,p.y0[0]);await wait(p,1500)},each:(p,i)=>p.evaluate(y=>document.getElementById('nbody').scrollTop=y,p.y0[0]+(p.y0[1]-p.y0[0])*(ease(i,6,50,0,1)-ease(i,96,126,0,1)))},
  '2.16.2':{o:{h:700},y:170,n:110,still:60,cam:[[0,1,195,320],[20,1,195,320],[50,1.25,195,350],[80,1.25,195,350],[104,1,195,320]],go:async p=>{await settings(p);await row(p,'What’s new');await wait(p,2500)}},
  '2.16.0':{o:{h:700,at:'2027-01-01T06:30:00Z'},y:120,n:96,still:60,go:async p=>{await browse(p);for(let i=0;i<2;i++)await to(p,'.dawn',130)},from:[320,400],keys:[[30,'.dawn .rnext','tap'],[72,[330,390]]]},
  '2.15.2':{o:{store:{browsed:false}},y:0,n:92,still:12,from:[300,210],cam:[[0,1.75,250,70],[32,1.75,250,70],[54,1,195,150]],keys:[[34,'#views [data-m=tags]','tap'],[78,[250,250]]]},
  '2.15.1':{o:{desk:1},x:378,y:90,w:520,n:96,still:30,cam:[[0,1,638,290],[10,1,638,290],[34,1.35,720,300],[66,1.35,720,300],[88,1,638,290]],go:async p=>{await p.addStyleTag({content:'.cgrip{opacity:0}'});await browseD(p);await p.mouse.move(700,420);await wait(p,800)},from:[700,420],keys:[[2,[700,420]]],each:async(p,i)=>{if(i>12&&i<58)await p.mouse.wheel(0,Math.round(34*Math.sin((i-12)/46*Math.PI)))}},
  '2.15.0':{o:{desk:1,song:'Nina Simone - Feeling Good',art:1},x:500,y:100,w:780,n:108,still:60,go:async p=>{await play(p);await sing(p)},from:[760,560],keys:[[24,'#cgrip','down'],[60,[700,380],'up'],[94,[620,540]]]},
  '2.14.2':{x:120,w:250,y:158,h:214,n:70,still:60,pop:[6,24],go:p=>p.evaluate(()=>{const e=document.createElement('div');e.style.cssText='position:fixed;inset:0;z-index:98;background:var(--bg);color:var(--ink);font:400 15px/1.35 "Inter Tight",sans-serif';e.innerHTML='<div style="position:absolute;left:120px;top:158px;width:250px"><img src="og-image.png" style="display:block;width:100%"><div style="padding:16px 18px"><b style="font-weight:600;font-size:17px">ABC Lounge on Welle</b><br><span style="color:var(--mute)">welleradio.app</span></div></div>';document.body.append(e)})},
  '2.14.1':{y:0,n:96,still:80,each:(p,i)=>{const A='welle-radio.netlify.app',B='welleradio.app',k=i<26?0:Math.min(1,(i-26)/20),j=i<48?0:Math.min(1,(i-48)/22);return bar(p,k<1?`<span>${A.slice(0,Math.round(A.length*(1-k)))}</span>`:`<span>${B.slice(0,Math.round(B.length*j))}</span>`)},go:async p=>{await p.addStyleTag({content:'.window{transform:translateY(64px)}'});await bar(p,'welle-radio.netlify.app')}},
  '2.14.0':{o:{h:700,store:{...TASTE}},y:i=>ease(i,40,60,120,330),n:130,still:110,go:async p=>{await play(p);await browse(p)},keys:[[30,'.tile|Soul','tap'],[56,[330,600]]]},
  '2.13.1':{o:{song:'Ella Fitzgerald & Louis Armstrong - Dream a Little Dream of Me'},y:352,h:208,n:170,still:84,cam:[[0,1,195,451],[40,1,195,451],[62,1.35,170,420],[130,1.35,170,420],[158,1,195,451]],go:async p=>{await p.evaluate(()=>document.getElementById('qplay').click());await p.waitForFunction(()=>/Armstrong/.test(document.getElementById('meta').textContent),null,{timeout:20000,polling:20})}},
  '2.13.0':{o:{h:700,song:'Nina Simone - Feeling Good',art:1},y:i=>i<66?ease(i,30,46,250,400):ease(i,74,90,400,250),n:120,still:58,go:async p=>{await play(p);await sing(p);await p.tap('#dgrip');await wait(p,900)},from:[320,660],keys:[[28,'#dart','tap'],[70,'#menu .mitem|Star song','tap'],[104,[330,640]]]},
  '2.11.1':{o:{store:{mode:'tags',...TASTE}},y:50,n:60,still:40,go:p=>wait(p,1500),first:p=>p.evaluate(()=>{const b=document.getElementById('hbody');b.classList.remove('in');void b.offsetWidth;b.classList.add('in')})},
  '2.9.0':{o:{h:700,song:'Nina Simone - Feeling Good',art:1},y:i=>ease(i,26,50,250,400),n:100,still:10,go:async p=>{await play(p);await sing(p);await p.tap('#dgrip');await wait(p,900)},from:[330,640],keys:[[24,'#dart','down'],[50,[195,690],'up'],[86,[300,640]]]},
  '2.8.10':{y:i=>ease(i,30,46,260,90),n:80,still:60,go:async p=>{await play(p);await p.tap('#dgrip');await wait(p,900)},keys:[[28,'.pbtn.list','tap'],[64,[330,330]]]},
  '2.8.8':{y:0,n:96,still:40,go:async p=>{await browse(p);await find(p,'soul');await p.evaluate(()=>document.activeElement.blur());await wait(p,500)},from:[300,330],keys:[[20,[200,150],'down'],[46,[200,262]],[62,[200,160],'up'],[90,[300,330]]]},
  '2.8.7':{y:0,n:70,still:6,go:async p=>{await browse(p);await find(p,'jazz')},from:[250,250],keys:[[28,'#bc','tap'],[62,[300,250]]]},
  '2.8.6':{y:0,n:84,still:34,go:async p=>{await browse(p);await find(p,'bossa');await p.evaluate(()=>document.activeElement.blur());await wait(p,500)},from:[300,330],keys:[[20,[200,140],'down'],[46,[200,420],'up'],[78,[300,330]]]},
  '2.8.5':{y:0,n:84,still:70,go:async p=>{await browse(p);await find(p,'jazz');await p.evaluate(()=>document.activeElement.blur());await wait(p,500)},from:[320,290],keys:[[30,'#hbody .row >> nth=1','tap'],[66,[320,290]]]},
  '2.8.4':{y:0,n:96,still:80,go:browse,from:[300,280],keys:[[26,'#bq','tap'],[56,[320,270]]],each:async(p,i)=>{const t={52:'f',58:'o',64:'l',70:'k'}[i];if(t)await p.keyboard.type(t)}},
  '2.8.3':{o:{h:700,art:1,store:{songs:SONGS}},y:150,n:1,go:async p=>{await browse(p);await to(p,'.msg',170)}},
  '2.8.2':{o:{desk:1,art:1,store:{songs:SONGS,...TASTE}},x:0,y:60,w:900,n:1,go:async p=>{await browseD(p);await to(p,'h2,h3|^More like',190)}},
  '2.8.1':{y:160,n:1,go:async p=>{await browse(p);await chip(p,'Countries');await wait(p,1500)}},
  '2.7.1':{y:50,n:76,still:10,go:async p=>{await browse(p);await chip(p,'Genres');await wait(p,1200)},from:[200,280],keys:[[30,'#hchips .pill.on, #hchips [aria-pressed=true]','tap'],[68,[250,280]]]},
  '2.6.1':{y:60,n:1,o:{h:640},go:async p=>{await settings(p);await row(p,'What’s new');await wait(p,2000)}},
  '2.5.4':{o:{store:{news:0},url:'',h:700},y:200,n:80,still:30,go:async p=>{await p.waitForSelector('#ann:not([hidden])',{timeout:60000});await wait(p,1500)},from:[320,460],keys:[[20,[200,300],'down'],[46,[200,480],'up'],[72,[320,420]]]},
  '2.5.0':{o:{h:700},y:i=>ease(i,26,44,190,390),n:90,still:80,go:async p=>{await settings(p);await row(p,'Keep devices');await wait(p,900);await p.evaluate(()=>{const r=document.getElementById('results'),e=[...r.querySelectorAll('.row')].find(x=>/^Paste/.test(x.textContent));r.scrollTop+=e.getBoundingClientRect().top-320});await wait(p,500)},from:[320,450],keys:[[24,'#results .row|^Paste','tap'],[60,[330,470]]]},
  '2.4.1':{o:{...paired(),h:640},y:330,n:78,still:60,pre:o=>group(o.mail,{}),go:p=>wait(p,3000),each:async(p,i,o)=>{if(i!==14)return;await group(o.mail,null,onMac({...ABC,id:'tsf',name:'TSF Jazz'}));await p.evaluate(()=>window.dispatchEvent(new Event('focus')));for(let j=0;j<8;j++){await wait(p,60);await p.clock.runFor(5)}}},
  '2.4.0':{o:{...paired(),h:700},y:90,n:84,still:10,pre:o=>group(o.mail,{},onMac(ABC)),go:async p=>{await settings(p);await row(p,'Keep devices');await wait(p,2500)},from:[200,380],keys:[[30,'#results .row .back','tap'],[72,[300,340]]]},
  '2.3.0':{o:{...paired(),art:1,store:{sync:{code:CODE,dev:'me'},songs:SONGS.slice(1)}},y:110,n:72,still:60,pre:o=>group(o.mail,{g:SONGS.slice(1)}),go:async p=>{await browse(p);await chip(p,/^Songs$/);await wait(p,2500)},each:async(p,i,o)=>{if(i!==20)return;await group(o.mail,{g:SONGS});await p.evaluate(()=>document.dispatchEvent(new Event('visibilitychange')));for(let j=0;j<12;j++){await wait(p,80);await p.clock.runFor(30)}}},
  '2.2.6':{o:{store:{theme:'dark'}},y:0,n:1,go:async p=>{await p.addStyleTag({content:'.window{transform:translateY(40px)}'});await p.evaluate(()=>{const e=document.createElement('div');e.style.cssText='position:fixed;left:0;right:0;top:0;height:47px;z-index:99;color:#fff;font:600 16px/50px "Inter Tight",sans-serif;padding:0 32px;display:flex;justify-content:space-between';e.innerHTML='<span>9:41</span><svg width="27" height="50" viewBox="0 0 27 50"><rect x=".5" y="19" width="22" height="12" rx="3.5" fill="none" stroke="#fff" opacity=".45"/><rect x="2.5" y="21" width="18" height="8" rx="2" fill="#fff"/><path d="M24 23v4c1.6-.6 1.6-3.400 0-4z" fill="#fff" opacity=".5"/></svg>';document.body.append(e)})}},
  '2.2.5':{o:{h:700},y:200,n:1,cam:[[0,1.2,225,320]],go:async p=>{await browse(p);await to(p,'h2,h3|^Genres',225)}},
  '2.2.4':{y:160,n:96,still:60,go:async p=>{await play(p);await browse(p);await chip(p,'Genres');await wait(p,1200)},from:[320,430],keys:[[26,'.hcard >> nth=1','tap'],[58,[340,440]]]},
  '2.2.3':{o:{desk:1},x:0,y:0,w:900,n:1,go:async p=>{await browseD(p);await p.locator('#hchips .pill',{hasText:/^Stations$/}).click();await wait(p,1800)}},
  '2.2.2':{y:0,n:1,cam:[[0,1.45,160,62]],go:browse},
  '2.2.1':{o:{url:'?country=France&station='+ST},y:200,n:1,go:play},
  '2.2.0':{o:{desk:1,song:'Nina Simone - Feeling Good',art:1},x:300,y:6,w:980,z:1,n:96,still:10,go:async p=>{await play(p);await sing(p)},from:[760,330],keys:[[28,'#cog','tap'],[60,[700,360]]]},
  '2.1.5':{z:1,o:{h:640},y:i=>ease(i,26,48,0,330),n:80,still:70,go:play,from:[250,200],keys:[[24,'#cog','tap']]},
  '2.1.4':{o:{h:700,song:'Nina Simone - Feeling Good',art:1},y:i=>ease(i,28,44,400,250),n:90,still:70,go:async p=>{await play(p);await sing(p)},from:[320,660],keys:[[28,'#dgrip','tap'],[66,[340,660]]]},
  '2.1.3':{y:182,n:1,go:async p=>{await bar(p,'<span style="color:var(--mute)">welleradio.app/</span>?station=cf0140f1…',198)}},
  '2.1.1':{o:{h:700},y:60,n:84,still:10,go:async p=>{await settings(p);await row(p,'What’s new');await wait(p,2000)},from:[320,330],keys:[[30,[215,300],'tap'],[70,[320,330]]]},
  '2.1.0':{o:{h:640},y:i=>ease(i,40,62,250,70),n:96,still:86,go:async p=>{await settings(p);await p.evaluate(()=>{const r=document.getElementById('results'),e=[...r.querySelectorAll('.row')].find(x=>/^What/.test(x.textContent));r.scrollTop+=e.getBoundingClientRect().top-390});await wait(p,500)},from:[320,510],keys:[[28,'#results .row|^What','tap'],[70,[330,330]]]},
  '2.16.1':{o:{h:700},y:120,n:130,still:60,go:async p=>{await settings(p);await row(p,'What’s new');await wait(p,2000);p.y0=await p.evaluate(()=>{const b=document.getElementById('nbody'),a=b.querySelectorAll('.nshot');for(const i of b.querySelectorAll('.nshot img'))i.loading='eager';return a[1].getBoundingClientRect().top-150});await p.evaluate(y=>document.getElementById('nbody').scrollTop=y,p.y0);await wait(p,1500)},each:(p,i)=>p.evaluate(y=>document.getElementById('nbody').scrollTop=y,p.y0+ease(i,8,64,0,980)-ease(i,76,126,0,980))},
  /* from before, moving now */
  '2.12.0':{y:104,z:1,n:112,still:28,go:async p=>{await browse(p);await chip(p,'Genres');await wait(p,1500)},from:[330,380],keys:[[14,[330,300],'down'],[36,[110,300],'up'],[68,[60,280],'down'],[90,[280,280],'up']]},
  '1.12.0':{y:262,n:120,still:80,go:play,from:[300,530],keys:[[14,[230,470],'down'],[50,[160,470]],[56,[160,470],'up'],[90,[300,540]]]},
  '1.10.0':{o:{url:''},old:1,y:20,n:140,still:50},
  '1.9.0':{y:0,z:1,n:96,still:42,go:async p=>{await settings(p);await row(p,'Keep devices');await wait(p,1500)},from:[200,330],keys:[[24,[90,250],'down'],[54,[320,250],'up'],[86,[300,330]]]},
  '1.3.0':{y:72,h:232,n:144,still:40,go:async p=>{await settings(p);await row(p,'Keep devices');await wait(p,1200)}},
  '1.2.0':{y:i=>i<70?ease(i,22,44,260,60):ease(i,74,94,60,260),n:150,still:40,from:[250,500],keys:[[18,'#qplay','tap'],[50,[300,400]],[104,'#qplay','tap'],[140,[250,500]]]},
  '1.1.0':{y:20,n:78,back:1,still:72,go:p=>p.mouse.move(195,174),each:async(p,i)=>{if(i>10&&i<60)await p.mouse.wheel(0,90)}},
  '2.11.0':{o:{h:800},y:488,n:90,still:60,from:[320,700],keys:[[20,'#readout','down'],[88,'#readout','up']]},
  '2.10.0':{o:{art:1,store:{songs:SONGS.map((x,i)=>({...x,...(i===3&&{f:1})}))}},y:164,n:84,still:60,go:async p=>{await browse(p);await chip(p,/^Songs$/);await wait(p,800)},from:[240,440],keys:[[28,'#hbody .star','tap'],[54,'#hbody .star >> nth=1'],[60,'#hbody .star >> nth=1','tap']]},
  '2.8.9':{y:56,n:90,still:60,go:async p=>{await play(p);for(let i=0;i<2;i++){await p.tap('#dgrip');await wait(p,1100)}},from:[320,320],keys:[[30,[200,210],'tap'],[70,[320,300]]]},
  '2.8.0':{o:{h:700},y:178,n:90,still:10,go:async p=>{await browse(p);for(let i=0;i<2;i++){await to(p,'.rare',190);await p.waitForSelector('.rare:not(.wait)',{timeout:20000})}},from:[330,450],keys:[[28,'.rare .rnext','tap'],[74,[330,450]]]},
  '2.5.3':{y:164,n:90,still:70,go:async p=>{await play(p);await browse(p);await chip(p,/^Stations$/);await wait(p,800)},from:[320,440],keys:[[28,'#hbody .row >> nth=1','tap'],[66,[320,440]]]},
  '2.0.0':{y:104,n:118,still:104,go:async p=>{await play(p);await browse(p);await chip(p,'Genres');await wait(p,1200)},from:[330,380],keys:[[24,'.hcard >> nth=1','tap'],[54,[290,210]],[64,'#hchips .pill|^Countries','tap'],[94,'.hcard|^United States','tap']],each:async(p,i)=>{if(i===36)p.cx=await p.evaluate(()=>{const h=document.getElementById('hchips'),e=[...h.children].find(x=>/^Countries/.test(x.textContent)),a=e.getBoundingClientRect();return [h.scrollLeft,h.scrollLeft+a.left-250]});if(i>=36&&i<=52)await p.evaluate(x=>document.getElementById('hchips').scrollLeft=x,ease(i,36,52,...p.cx))}},
  '1.8.0':{o:{url:'',store:{toured:false,onboarded:false}},y:70,n:110,still:100,go:async p=>{await p.waitForSelector('.onb:not([hidden])',{timeout:40000});await wait(p,1200)},from:[300,340],keys:[[24,'.onb .pill|^Jazz','tap'],[44,[250,270]],[62,'.onb .pill|^Rock','tap'],[98,[320,330]]]},
  '1.6.0':{y:250,n:84,still:60,go:async p=>{await browse(p);await chip(p,/^Stations$/);await wait(p,800)},from:[320,500],keys:[[36,'#hbody .row >> nth=1','hold'],[70,[300,520]]]},
  '1.5.0':{y:52,n:104,still:30,go:async p=>{await play(p);for(let i=0;i<2;i++){await p.tap('#dgrip');await wait(p,1100)}p.y0=await p.evaluate(()=>document.getElementById('dlist').scrollTop)},from:[300,240],keys:[[2,[300,240]]],each:(p,i)=>p.evaluate(y=>document.getElementById('dlist').scrollTop=y,p.y0+ease(i,10,48,0,420)-ease(i,60,96,0,420))},
  '1.4.0':{y:56,n:96,still:10,go:async p=>{await browse(p);await chip(p,/^Stations$/);await wait(p,1200)},from:[320,330],keys:[[26,'#hbody .seg button >> nth=1','tap'],[58,'#hplay','tap'],[88,[320,330]]]},
  '1.8.1':{boot:1,y:80,n:130,still:20}};
const browseD=async p=>{await p.click('#views [data-m=tags]');await wait(p,2200)};
/* 'selector|text' finds the first one whose text fits */
for(const S of Object.values(SCENE))for(const k of S.keys||[])if(typeof k[1]==='string'&&k[1].includes('|')){const [s,t]=k[1].split('|');k[1]=p=>p.locator(s,{hasText:new RegExp(t)}).first().boundingBox().then(b=>[b.x+b.width/2,b.y+b.height/2])}
/* the camera: it follows y when that moves, and leans in by z at the first press. cam, [frame, zoom, x, y] in turn, says it outright; x and y are in the app's own px */
const soft=t=>.5-Math.cos(Math.max(0,Math.min(1,t))*Math.PI)/2;
function camera(S,Y,h,track){const w=S.w||W,X=S.x||0;if(S.cam)return i=>{const c=S.cam;let a=c[0],b=c[0];for(let j=1;j<c.length;j++)if(i>=c[j-1][0]){a=c[j-1];b=c[j]}const t=soft((i-a[0])/Math.max(1,b[0]-a[0])),m=n=>a[n]+(b[n]-a[n])*t;return{z:m(1),x:m(2),y:m(3)}};
  const k=(S.keys||[]).find(k=>k[2]),z=S.z||(k&&S.n>1?1.1:1),f=k&&k[0],at=k&&track[f],end=f+44;
  return i=>{const c={z:1,x:X+w/2,y:Y(i)+h/2};if(!at||z===1)return c;const t=soft((i-f+22)/20)*(1-soft((i-end)/24)),l=.3*t;return{z:1+(z-1)*t,x:c.x+(at.x-c.x)*l,y:typeof S.y==='function'?c.y:c.y+(at.y-c.y)*l}}}
async function scene(b,v,theme){const S={...SCENE[v]},name=path.join(OUT,`new-${v}-${theme}`),T=fs.mkdtempSync('/tmp/shot-'),o={...(S.old?{}:{song:null}),...S.o,store:{browsed:true,...(S.o||{}).store}},w=S.w||W,clip=S.n>1,Y=typeof S.y==='function'?S.y:()=>S.y,h=S.h||w/1.3;S.y0=Y(0);if(o.mail)o.mail=new Map;if(S.pre)await S.pre(o);
  const ys=Array.from({length:S.n},(_,i)=>Y(i)),top=Math.min(...ys),box={x:S.x||0,y:top,width:w,height:Math.max(...ys)+h-top};
  if(v==='1.10.0'){const q=await open(b,theme);await ready(q);const seed=await q.evaluate(()=>JSON.stringify(localStorage));await q.context().close();o.store={...Object.fromEntries(Object.entries(JSON.parse(seed)).map(([k,x])=>[k.replace('welle.',''),JSON.parse(x)])),browsed:true}}
  let go;if(S.boot)o.gate=new Promise(r=>go=r);const p=await open(b,theme,{...o,w,clock:clip});p.track=[];
  if(v==='1.10.0')await p.waitForFunction(()=>document.body.classList.contains('home'),null,{timeout:60000,polling:30});else if(S.boot)await wait(p,2500);else if(!/2.5.4|1.8.0/.test(v))await ready(p);
  if(S.go)await S.go(p,o);const pic=i=>p.screenshot({path:`${T}/${i}.jpg`,type:'jpeg',quality:96,clip:box});
  if(!clip)await pic(0);
  else{const ptr=pointer(p,S);await freeze(p);if(S.first)await S.first(p);for(let i=0;i<S.n;i++){if(S.boot&&i===64){go();await p.waitForTimeout(6000)}await ptr(i);if(S.each)await S.each(p,i,o);await step(p);await pic(i)}}
  const track=p.track;await p.context().close();
  const sp=await b.newPage();await sp.setContent(stageHTML);const cam=camera(S,Y,h,track),base=Math.min(780/w,S.h?600/h:9),paint=async(i,png,ptr)=>{const c=cam(i),d=await sp.evaluate(([src,f])=>draw(src,f),['data:image/jpeg;base64,'+fs.readFileSync(`${T}/${i}.jpg`,'base64'),{dark:theme==='dark',png,k:base*c.z,cx:c.x,cy:c.y,u:w/W,box:{x:box.x,y:box.y,w:box.width,h:box.height},pop:S.pop?1-Math.pow(1-Math.max(0,Math.min(1,(i-S.pop[0])/(S.pop[1]-S.pop[0]))),4):1,ptr:track[i]}]);return Buffer.from(d.split(',')[1],'base64')};
  fs.writeFileSync(T+'/s.png',await paint(clip?S.still:0,true));
  if(clip&&CLIPS.has(v)){for(let i=0;i<S.n;i++)fs.writeFileSync(`${T}/o${String(i).padStart(4,'0')}.jpg`,await paint(i));
    if(S.back)for(let i=0;i<S.n;i++)fs.copyFileSync(`${T}/o${String(S.n-1-i).padStart(4,'0')}.jpg`,`${T}/o${String(S.n+i).padStart(4,'0')}.jpg`); // and back the way it came
    ff(['-framerate',''+FPS,'-i',T+'/o%04d.jpg','-c:v','libx264','-vf','scale=780:600','-preset','slow','-crf','27','-pix_fmt','yuv420p','-movflags','+faststart',name+'.mp4'])}
  ff(['-i',T+'/s.png','-c:v','libwebp','-vf','scale=780:600','-quality','84',name+'.webp']);await sp.close();fs.rmSync(T,{recursive:true});console.log(path.basename(name))}
/* pictures that hold still: [top of the piece, what to do first, how the page opens] */
const STILL={
  '2.7.0':[178,async p=>{await browse(p);await p.evaluate(()=>{const b=document.getElementById('hbody');b.scrollTop+=b.querySelector('.rise').getBoundingClientRect().top-116});await wait(p,1200)},{h:700}],
  '2.6.0':[260,async p=>{await p.tap('#cog');await wait(p,1200)}],
  '2.5.2':[4,async p=>{await p.waitForSelector('#ann:not([hidden])',{timeout:60000});await wait(p,1500)},{store:{news:0},url:'',h:700}],
  '2.5.1':[52,async p=>{await browse(p);await chip(p,'Languages');await card(p,/^Spanish/);await chip(p,'Countries');await card(p,/^Peru/);await chip(p,/^All$/);await p.evaluate(()=>{const b=document.getElementById('hbody'),h=[...b.querySelectorAll('h2')].find(x=>/^Popular stations/.test(x.textContent));b.scrollTop+=h.getBoundingClientRect().top-122});await wait(p,1200)}],
  '2.2.9':[110,async p=>{await browse(p);await p.tap('#bq');await p.keyboard.type('folk');await wait(p,5000)}],
  '2.2.8':[110,async p=>{await browse(p);await p.tap('#bq');await p.keyboard.type('rap');await wait(p,5000)}],
  '2.2.7':[164,async p=>{await browse(p);await chip(p,/^Stations$/);for(const i of [6,3,1]){await p.locator('#hbody .row').nth(i).tap();await wait(p,1500);await p.keyboard.press('s')}await chip(p,'My stations');await wait(p,5500)},{store:{sels:[{pick:{genre:['jazz'],country:['France']}}]}}],
  '2.1.2':[110,async p=>{await browse(p);await chip(p,'Topics');await wait(p,1500)}],
  '2.0.1':[110,async p=>{await browse(p);await chip(p,'Genres');await wait(p,1500)}],
  '1.13.0':[250,async p=>{await p.tap('#qplay');await wait(p,9000)}],
  '1.11.0':[50,async p=>{await browse(p);await p.tap('#bq');await p.keyboard.type('fado');await wait(p,6000);await p.evaluate(()=>{const h=[...document.querySelectorAll('#hbody .sec')].find(x=>/^More stations/.test(x.textContent)),b=document.getElementById('hbody');b.scrollTop+=h.getBoundingClientRect().top-b.getBoundingClientRect().top-84});await wait(p,500)}],
  '1.7.0':[252,async p=>{await p.tap('#qplay');await wait(p,1500);await p.tap('#cog');await wait(p,1500)}],
  '1.0.0':[230,async p=>{}]};
const ff=a=>{const r=spawnSync('ffmpeg',['-y','-loglevel','error',...a]);if(r.status)throw Error(r.stderr)};
for(const [v,[y,go,o]] of Object.entries(STILL))SCENE[v]={old:1,y,go,o,n:1};
(async()=>{const b=await chromium.launch({args:['--autoplay-policy=no-user-gesture-required']}),all=Object.keys(SCENE).filter(v=>!only.length||only.includes(v)),jobs=all.flatMap(v=>['light','dark'].map(t=>[v,t])).filter(([,t])=>!process.env.THEME||t===process.env.THEME);
  await Promise.all([0,1,2,3].map(async()=>{for(let j;j=jobs.shift();)await scene(b,...j).catch(e=>console.error(...j,e.message.slice(0,300)))}));await b.close()})();

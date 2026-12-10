/* Welle micro-interaction kit: builds the stage and the app, and draws the map grille and the tuning scale the way
   index.html does, but as pure functions of the state a scene hands in. a scene sets window.DURATION and defines
   seek(ms); nothing here runs on its own clock, so every frame renders exactly */
const $=id=>document.getElementById(id);
const K={};
/* ---------- time ---------- */
K.clamp=(v,a=0,b=1)=>Math.min(b,Math.max(a,v));
K.lerp=(a,b,t)=>a+(b-a)*t;
K.seg=(ms,s,d)=>K.clamp((ms-s)/d);
K.ease=t=>t<.5?4*t*t*t:1-Math.pow(-2*t+2,3)/2;
K.easeOut=t=>1-Math.pow(1-t,3);
K.backOut=t=>{const c=1.70158,c3=c+1;return 1+c3*Math.pow(t-1,3)+c*Math.pow(t-1,2)};
K.bez=(x1,y1,x2,y2)=>{const cx=3*x1,bx=3*(x2-x1)-cx,ax=1-cx-bx,cy=3*y1,by=3*(y2-y1)-cy,ay=1-cy-by;
  const X=t=>((ax*t+bx)*t+cx)*t,Y=t=>((ay*t+by)*t+cy)*t,dX=t=>(3*ax*t+2*bx)*t+cx;
  return x=>{if(x<=0)return 0;if(x>=1)return 1;let t=x;for(let i=0;i<8;i++){const e=X(t)-x,d=dX(t);if(Math.abs(e)<1e-5||!d)break;t-=e/d}return Y(K.clamp(t))}};
K.soft=K.bez(.2,.8,.2,1);       // the app's standard easing
K.pop=K.bez(.2,.8,.2,1.4);      // its overshoot
K.fade=(ms,on,off,d=150)=>K.seg(ms,on,d)*(1-K.seg(ms,off,d)); // in at on, out at off
function rng(seed){return()=>{seed|=0;seed=seed+0x6D2B79F5|0;let t=Math.imul(seed^seed>>>15,1|seed);t=t+Math.imul(t^t>>>7,61|t)^t;return((t^t>>>14)>>>0)/4294967296}}

/* ---------- stations: the app's sample set, Europe west to east for the scale ---------- */
K.N=STATIONS.length;
K.eu=STATIONS.filter(s=>s.lon>-12&&s.lon<32&&s.lat>35&&s.lat<62).sort((a,b)=>a.lon-b.lon);
K.find=name=>STATIONS.find(s=>s.name===name);
K.meta=s=>[s.state&&s.state!==s.country?s.state:'',s.country,s.codec+' '+s.br+' kbps'].filter(Boolean).join(' · ');
K.idx=(list,pos)=>K.clamp(Math.round(pos),0,list.length-1);
/* the map follows the needle: between two bars it sits between their stations */
K.centerAt=(list,pos)=>{const i=K.clamp(Math.floor(pos),0,list.length-1),j=Math.min(list.length-1,i+1),f=K.clamp(pos-i),a=list[i],b=list[j];
  return {lon:K.lerp(a.lon,b.lon,f),lat:K.lerp(a.lat,b.lat,f)}};

/* ---------- markup ---------- */
const SV='<svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="10"/><path class="pl" d="M12 7.5v9M7.5 12h9"/><path class="ck" d="M7.6 12.4l3 3 5.8-6.2"/></svg>';
const PLAY='<svg viewBox="0 0 24 24" aria-hidden="true"><path class="pl" d="M8 5.2v13.6a.8.8 0 0 0 1.2.7l10.6-6.8a.8.8 0 0 0 0-1.4L9.2 4.5A.8.8 0 0 0 8 5.2z"/><path class="pa" d="M6.5 5h4v14h-4zM13.5 5h4v14h-4z"/></svg>';
K.build=o=>{
  document.documentElement.dataset.theme='light';
  document.body.innerHTML=`<div id="stage"><div id="camera">
  <div class="frame"><div class="tbar"><i></i><i></i><i></i><span>Welle — world radio</span></div><div class="scale"><div class="app" id="app">
    <div class="window" id="win"><canvas id="map"></canvas><div class="brand"><b>Welle</b><span></span></div><div class="beam" id="beam"></div>
      <div class="ctl"><div class="views"><button aria-pressed="true">Map</button><button aria-pressed="false">Tags</button></div>
      <button class="fbtn" id="pull" aria-expanded="false"><svg viewBox="0 0 24 24"><path d="M4 15v4M8 13v6M12 15v4M16 12v7M20 15v4"/><path class="o" d="M12 4v16"/></svg></button>
      <button class="fbtn cog" id="cog"><svg viewBox="0 0 24 24"><g transform="translate(12 12) scale(.78) translate(-12 -12)"><circle cx="12" cy="12" r="3"/><path d="M19.4 15a1.7 1.7 0 0 0 .3 1.8l.1.1a2 2 0 1 1-2.8 2.8l-.1-.1a1.7 1.7 0 0 0-1.8-.3 1.7 1.7 0 0 0-1 1.5V21a2 2 0 1 1-4 0v-.1a1.7 1.7 0 0 0-1.1-1.5 1.7 1.7 0 0 0-1.8.3l-.1.1a2 2 0 1 1-2.8-2.8l.1-.1a1.7 1.7 0 0 0 .3-1.8 1.7 1.7 0 0 0-1.5-1H3a2 2 0 1 1 0-4h.1a1.7 1.7 0 0 0 1.5-1.1 1.7 1.7 0 0 0-.3-1.8l-.1-.1a2 2 0 1 1 2.8-2.8l.1.1a1.7 1.7 0 0 0 1.8.3H9a1.7 1.7 0 0 0 1-1.5V3a2 2 0 1 1 4 0v.1a1.7 1.7 0 0 0 1 1.5 1.7 1.7 0 0 0 1.8-.3l.1-.1a2 2 0 1 1 2.8 2.8l-.1.1a1.7 1.7 0 0 0-.3 1.8V9a1.7 1.7 0 0 0 1.5 1H21a2 2 0 1 1 0 4h-.1a1.7 1.7 0 0 0-1.5 1z"/></g></svg></button></div></div>
    <div class="device" id="device">
      <div class="deckWrap"><div class="deck" id="deck"><div class="dbtns">
        <button class="pbtn rand"><span class="cap">Random</span><svg viewBox="0 0 24 24"><path d="M4 7h3c4 0 6 10 10 10h3M4 17h3c1.6 0 2.8-1.6 4-3.6M13 9.6C14.2 8 15.4 7 17 7h3"/><path d="M17.5 4.5 20 7l-2.5 2.5M17.5 14.5 20 17l-2.5 2.5"/></svg></button>
        <button class="pbtn"><svg viewBox="0 0 24 24"><path d="M6 5v14" fill="none"/><path d="M19 5.5v13L9.5 12z" stroke="none"/></svg></button>
        <button class="pbtn main playing">${PLAY}</button>
        <button class="pbtn"><svg viewBox="0 0 24 24"><path d="M18 5v14" fill="none"/><path d="M5 5.5v13l9.5-6.5z" stroke="none"/></svg></button>
        <button class="pbtn lock" id="lockBtn" aria-pressed="false"><span class="cap" id="lockCap">Lock</span><svg viewBox="0 0 24 24"><rect x="5" y="11" width="14" height="9" rx="2"/><path class="lc" d="M8 11V8a4 4 0 0 1 8 0v3"/><path class="un" d="M8 11V8a4 4 0 0 1 7.6-1.8"/></svg><span class="tn" id="lockTn"><svg viewBox="0 0 24 24"><path d="M8 5.2v13.6a.8.8 0 0 0 1.2.7l10.6-6.8a.8.8 0 0 0 0-1.4L9.2 4.5A.8.8 0 0 0 8 5.2z"/></svg></span></button>
      </div></div></div>
      <button class="dgrip" id="dgrip"><span></span></button>
      <div class="inner" id="inner">
        <div class="rrow"><button class="readout" id="readout"><span class="top"><span class="led on" id="led"></span><span id="name"></span></span><span id="meta"></span></button>
          <button class="sbtn" id="saveBtn"><span class="sv" id="sv">${SV}</span></button>
          <button class="qplay playing" id="qplay">${PLAY}</button></div>
        <div class="band" id="band"><canvas></canvas></div>
        <div id="scopeWrap" style="height:0;overflow:visible;display:grid;opacity:0"><button class="scope" id="scope"><span id="scopeName"></span><span id="scopeN"></span><span class="x">×</span></button></div>
      </div>
    </div>
    <div class="scrim" id="scrim"></div>
    <div class="sheet" id="sheet" style="display:none">${o.sheet||''}</div>
    <div class="toast" id="toast"><span id="toastT"></span><button id="toastU">Undo</button></div>
  </div></div></div>
  <div id="ripple"></div>
  <svg id="cursor" viewBox="0 0 30 40"><path d="M3 3 L3 31 L10 24.5 L14.5 35 L19 33 L14.6 22.8 L24 22.8 Z" fill="#fff" stroke="#000" stroke-width="1.6" stroke-linejoin="round"/></svg>
  </div><div class="caption">${o.caption}</div></div>`;
  if(o.sheet)$('sheet').style.display='flex';
  if(o.deck){$('device').classList.add('deckon');$('device').style.setProperty('--dy','106px')}
  K.fit();if(!location.search.includes('render'))addEventListener('resize',K.fit);
  K.readColors();
  return document.fonts.ready.then(()=>{K.mapInit();K.bandInit()})};

/* ---------- stage ---------- */
K.S=1;
K.fit=()=>{const st=$('stage'),s=Math.min(innerWidth/1600,innerHeight/900);st.style.transform=`translate(${(innerWidth-1600*s)/2}px,${(innerHeight-900*s)/2}px) scale(${s})`;K.S=s};
/* where an element sits on the stage, measured with the camera at rest */
K.rect=(el,dx=0,dy=0)=>{const r=(typeof el==='string'?$(el):el).getBoundingClientRect(),st=$('stage').getBoundingClientRect(),S=K.S;
  const x=(r.left-st.left)/S,y=(r.top-st.top)/S,w=r.width/S,h=r.height/S;return {x,y,w,h,cx:x+w/2+dx,cy:y+h/2+dy}};
K.C={};
K.readColors=()=>{const p=document.createElement('i');document.querySelector('.app').append(p);
  for(const k of ['ink','mute','land','dot','or','bg'])  {p.style.color=`var(--${k})`;K.C[k]=getComputedStyle(p).color}p.remove()};

/* ---------- cursor: keyframes {t,x,y}, eased with a slight arc; press shrinks it and leaves a ripple ---------- */
K.cursorAt=(path,ms)=>{for(let i=0;i<path.length-1;i++){const a=path[i],b=path[i+1];
  if(ms<=b.t){const k=(b.lin?(x=>x):K.ease)(K.seg(ms,a.t,b.t-a.t)),d=Math.hypot(b.x-a.x,b.y-a.y),arc=b.lin?0:Math.sin(k*Math.PI)*-Math.min(40,d*.08);
    return {x:K.lerp(a.x,b.x,k),y:K.lerp(a.y,b.y,k)+arc}}}return path.at(-1)};
K.cursor=(path,clicks,ms,holds=[])=>{const c=K.cursorAt(path,ms);let press=0,rip=null;
  for(const t of clicks){press=Math.max(press,Math.sin(K.seg(ms,t,140)*Math.PI));if(ms>=t&&ms<t+450)rip=K.seg(ms,t,450)}
  for(const [a,b] of holds)press=Math.max(press,K.seg(ms,a,90)*(1-K.seg(ms,b,90))); // held down through a drag
  $('cursor').style.transform=`translate(${c.x-3}px,${c.y-3}px) scale(${1-.12*press})`;
  const r=$('ripple');if(rip!==null){r.style.opacity=.9*(1-rip);r.style.transform=`translate(${c.x}px,${c.y}px) scale(${.3+.9*K.easeOut(rip)})`}else r.style.opacity=0;return c};
K.camera=(z,f,amt=.06)=>{const c=$('camera');c.style.transformOrigin=`${f.x}px ${f.y}px`;c.style.transform=`scale(${1+amt*z})`};

/* ---------- the map: a grille fixed to the screen, land sliding under it (as in index.html) ---------- */
const MW=2048,MH=1024,GRILLE=7,DPR=2.6;let mask,mcv,mx;
K.mapInit=()=>{const c=document.createElement('canvas');c.width=MW;c.height=MH;const g=c.getContext('2d');g.fillStyle='#000';
  for(const poly of LAND){g.beginPath();for(const ring of poly){ring.forEach(([lo,la],i)=>{const x=(lo+180)/360*MW,y=(90-la)/180*MH;i?g.lineTo(x,y):g.moveTo(x,y)});g.closePath()}g.fill('evenodd')}
  const d=g.getImageData(0,0,MW,MH).data;mask=new Uint8Array(MW*MH);for(let i=0;i<MW*MH;i++)mask[i]=d[i*4+3]>127?1:0;
  mcv=$('map');mx=mcv.getContext('2d')};
/* v: {lon,lat,k, tuned, saved:[[station,alpha]], scope:Set|null, scopeA, waves:[{s,p}], H} */
K.drawMap=v=>{const W=880,H=v.H||$('win').clientHeight;
  if(mcv.width!==Math.round(W*DPR)||mcv.height!==Math.round(H*DPR)){mcv.width=Math.round(W*DPR);mcv.height=Math.round(H*DPR);mcv.style.height=H+'px'}
  mx.setTransform(DPR,0,0,DPR,0,0);mx.clearRect(0,0,W,H);
  const k=v.k,spot=s=>[W/2+(s.lon-v.lon)*k,H/2-(s.lat-v.lat)*k];
  const waves=(v.waves||[]).map(w=>({c:spot(w.s),p:w.p})),R=Math.hypot(W,H)*.3,rd=GRILLE*.27;
  const cols=Math.ceil(W/GRILLE),rows=Math.ceil(H/GRILLE);
  for(let r=0;r<rows;r++){const y=(r+.5)*GRILLE,la=v.lat-(y-H/2)/k,my=Math.floor((90-la)/180*MH);if(my<0||my>=MH)continue;
    for(let c=0;c<cols;c++){const x=(c+.5)*GRILLE,lo=v.lon+(x-W/2)/k;let mxx=Math.floor((lo+180)/360*MW)%MW;if(mxx<0)mxx+=MW;
      const land=mask[my*MW+mxx];let t=0;
      for(const w of waves){if(w.p<=0||w.p>=1)continue;const d=Math.hypot(x-w.c[0],y-w.c[1]),cr=R*K.ease(w.p),env=Math.sin(Math.PI*w.p);t=Math.max(t,Math.exp(-(((d-cr)/13)**2))*env)}
      t*=land?1:.45;const rr=rd*(1+1.1*t);
      if(land){mx.globalAlpha=1;mx.fillStyle=K.C.land;mx.beginPath();mx.arc(x,y,rr,0,6.2832);mx.fill()}
      if(t>=.03){mx.globalAlpha=t*.5;mx.fillStyle=K.C.or;mx.beginPath();mx.arc(x,y,rr,0,6.2832);mx.fill()}}}
  const sr=2.4;mx.fillStyle=K.C.dot;
  for(const pass of [0,1]){mx.beginPath();for(const s of STATIONS){const inS=!v.scope||v.scope.has(s);if(inS!==!!pass)continue;const [x,y]=spot(s);if(x<-4||y<-4||x>W+4||y>H+4)continue;mx.moveTo(x+sr,y);mx.arc(x,y,sr,0,6.2832)}
    mx.globalAlpha=pass?1:K.lerp(1,.16,v.scopeA||0);mx.fill()}
  mx.strokeStyle=K.C.or;mx.lineWidth=1.5;for(const [s,a] of v.saved||[]){if(a<=0)continue;const [x,y]=spot(s);mx.globalAlpha=K.clamp(a);mx.beginPath();mx.arc(x,y,(sr+3)*Math.max(.01,a),0,6.2832);mx.stroke()}
  if(v.tuned){const [x,y]=spot(v.tuned);mx.globalAlpha=1;mx.fillStyle=K.C.or;mx.beginPath();mx.arc(x,y,sr+1.5,0,6.2832);mx.fill()}
  mx.globalAlpha=1};

/* ---------- the tuning scale: paintBand() from index.html, fed state instead of globals ---------- */
let bc,bx;
K.bandInit=()=>{bc=document.querySelector('#band canvas');bx=bc.getContext('2d')};
/* b: {list, pos, tuned, focus, rise, locked, lockA, saved:Map(station→alpha), roof, alpha} */
K.drawBand=b=>{const band=$('band'),w=band.clientWidth,bh=band.clientHeight,h=bc.clientHeight;
  if(bc.width!==Math.round(w*DPR)||bc.height!==Math.round(h*DPR)){bc.width=Math.round(w*DPR);bc.height=Math.round(h*DPR)}
  bx.setTransform(DPR,0,0,DPR,0,0);bx.clearRect(0,0,w,h);const C=K.C,list=b.list,focus=b.focus||0,rise=b.rise||0,pos=b.pos;
  const SP=14,cx=w/2,base=h-8,S=SP*(1+1.6*focus),bw=2+focus;let maxH=(bh-22)*(.5+.5*Math.max(rise,focus))*(1+.8*focus);
  if(focus>0&&b.roof!=null)maxH=Math.max((bh-22)*(.5+.5*rise),Math.min(maxH,base-16-b.roof));
  const first=Math.max(0,Math.floor(pos-cx/S)-1),last=Math.min(list.length-1,Math.ceil(pos+cx/S)+1),N=K.N,A=b.alpha??1;
  bx.fillStyle=C.mute;bx.globalAlpha=.35*A;
  for(let i=first-1;i<=last;i++){const x=Math.round(cx+(i+.5-pos)*S);bx.fillRect(x,base-6,1,6)}
  const peek=b.locked?list[K.idx(list,pos)]:null;
  for(let i=first;i<=last;i++){const s=list[i],x=cx+(i-pos)*S-bw/2,t=Math.pow(1-s.rank/N,1.6),hh=maxH*(.32+.68*t),me=s===b.tuned;
    bx.globalAlpha=(me||(b.locked&&s===peek)?1:.4+t*.55)*A;bx.fillStyle=me?C.or:C.ink;bx.fillRect(Math.round(x),base-hh,bw,hh);
    const sa=b.saved&&b.saved.get(s);if(sa>0){bx.globalAlpha=K.clamp(sa)*A;bx.fillStyle=C.or;bx.beginPath();bx.arc(x+bw/2,base-hh-6,2.5*Math.max(.01,sa),0,6.2832);bx.fill()}}
  const ntop=base-maxH-16;bx.globalAlpha=1;bx.fillStyle=C.or;bx.fillRect(Math.round(cx)-1.5,ntop,3,h-ntop);
  const la=(b.lockA||0)*(1-focus);if(la>.01){const lx=Math.round(cx),ly=ntop-6;bx.globalAlpha=la;bx.fillStyle=C.or;bx.strokeStyle=C.or;bx.lineWidth=1.6; // locked: a small padlock tops the needle
    bx.beginPath();bx.arc(lx,ly-6,3,Math.PI,0);bx.stroke();bx.fillRect(lx-4.5,ly-6,9,7);bx.globalAlpha=1}
  const at=b.locked?peek:b.tuned;
  if(focus>.05&&at){const txt=at.name;bx.globalAlpha=focus;bx.font='500 14px "Inter Tight",sans-serif';bx.textAlign='center';
    const tw=Math.min(bx.measureText(txt).width,w*.6),lx=Math.max(tw/2+8,Math.min(w-tw/2-8,cx));bx.fillStyle=C.ink;bx.fillText(txt,lx,ntop-8);bx.globalAlpha=1}};
/* the deck handle's bottom, in the band canvas's coordinates: held, the bars stop short of it */
K.roof=()=>{const g=document.querySelector('#dgrip span').getBoundingClientRect(),c=bc.getBoundingClientRect();return (g.bottom-c.top)/K.S/1.17045+30};

/* ---------- readout ---------- */
let nameNow=null,chars=[];
/* letters rise in one after another from t0 (chIn: .5s, staggered up to 28ms) */
K.name=(text,t0,ms)=>{const n=$('name');if(text!==nameNow){nameNow=text;n.textContent='';chars=[...text].map(c=>{const e=document.createElement('span');e.className='ch';e.textContent=c;n.append(e);return e})}
  const step=Math.min(28,260/Math.max(1,chars.length));
  chars.forEach((e,i)=>{const p=K.soft(K.seg(ms,t0+i*step,500));e.style.opacity=p;e.style.transform=`translateY(${(.6*(1-p)).toFixed(3)}em)`})};
K.metaText=(html)=>{const m=$('meta');if(m.innerHTML!==html)m.innerHTML=html};
K.led=(state,ms)=>{const l=$('led');l.className='led'+(state?' on':'');l.style.opacity=state==='wait'?.625+.375*Math.cos(2*Math.PI*ms/1000):1;if(state==='wait')l.style.boxShadow='none';else l.style.boxShadow=''};

/* ---------- save: pop and a burst of dots ---------- */
const BR=rng(7),BURST=Array.from({length:10},(_,k)=>{const a=(k/10)*Math.PI*2+BR()*.4,r=22+BR()*12;return {x:Math.cos(a)*r,y:Math.sin(a)*r,s:4+BR()*3,dl:Math.round(BR()*60),ink:k%3===2}});
const bz=K.bez(.15,.7,.3,1);
K.burst=(btn,t0,ms)=>{if(!btn._b){btn._b=BURST.map(d=>{const e=document.createElement('span');e.className='burst';e.style.cssText=`--s:${d.s.toFixed(1)}px;${d.ink?'background:var(--ink)':''}`;btn.append(e);return e})}
  btn._b.forEach((e,i)=>{const d=BURST[i],p=K.seg(ms,t0+d.dl,600),q=bz(p);
    e.style.opacity=p<=0||p>=1?0:(p<.6?1:1-(p-.6)/.4);e.style.transform=`translate(${(d.x*q).toFixed(2)}px,${(d.y*q).toFixed(2)}px) scale(${.6-.1*q})`})};
/* svPop: up to 1.2 at 40%, then back, with the overshoot easing */
K.popScale=p=>p<=0||p>=1?1:1+.2*(p<.4?K.pop(p/.4):1-K.pop((p-.4)/.6));

/* ---------- toast ---------- */
K.toast=(text,undo,a)=>{const t=$('toast');$('toastT').textContent=text;$('toastU').style.display=undo?'':'none';t.style.paddingRight=undo?'6px':'16px';
  const e=K.soft(K.clamp(a));t.style.opacity=e;t.style.transform=`translate(-50%,${16*(1-e)}px)`};

/* ---------- run: preview loops by itself; ?render waits for seek() ---------- */
K.run=seek=>{window.seek=seek;seek(0);window.READY=true;
  if(!location.search.includes('render')){const t0=performance.now();const loop=()=>{seek((performance.now()-t0)%window.DURATION);requestAnimationFrame(loop)};requestAnimationFrame(loop)}};

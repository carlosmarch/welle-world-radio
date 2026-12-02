/* link previews for shared stations: welle is one static page, so every link would preview as "Welle — world radio".
   when the page is asked for with ?station=, this looks the station up on radio browser and writes its name and place
   into the preview tags (og, twitter, description); a shared filter alone (?genre=jazz&country=Germany) is named too. everything else, and any failure, passes the page through untouched. */
const API=['https://de1.api.radio-browser.info','https://fi1.api.radio-browser.info','https://at1.api.radio-browser.info'];
const FACETS=['genre','mood','era','topic','lang','country','region'],PLAIN=new Set(['country','region']);
const esc=s=>String(s).replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;').replace(/"/g,'&quot;');
const title=s=>s.replace(/\b\p{L}/gu,c=>c.toUpperCase()); // tags are shown title-cased, countries and regions as written
async function station(id){
  for(const h of API){try{const r=await fetch(`${h}/json/stations/byuuid/${id}`,{signal:AbortSignal.timeout(1200),headers:{'User-Agent':'Welle/1.0'}});if(!r.ok)continue;return (await r.json())[0]||null}catch(e){}}
  return null}
function setMeta(html,attr,key,val){const re=new RegExp(`(<meta ${attr}="${key}" content=")[^"]*(">)`);return re.test(html)?html.replace(re,`$1${esc(val)}$2`):html}
export default async(req,ctx)=>{
  const u=new URL(req.url),id=u.searchParams.get('station')||'',ok=/^[0-9a-f-]{36}$/i.test(id);
  const vals=FACETS.flatMap(f=>u.searchParams.getAll(f).filter(Boolean).slice(0,6).map(v=>PLAIN.has(f)?v.slice(0,60):title(v.slice(0,40))));
  if(!ok&&!vals.length)return; // nothing to name: serve the page as is
  const [res,s]=await Promise.all([ctx.next(),ok?station(id):null]);
  if(!(res.headers.get('content-type')||'').includes('text/html'))return res;
  const where=s?[s.state&&s.state!==s.country?s.state:'',s.country].filter(Boolean):[];
  const filt=vals.filter(v=>!where.includes(v)).join(' · ');
  let t,d;
  if(s&&s.name){t=`${s.name.trim().replace(/\s+/g,' ').slice(0,80)} · Welle`;d=`${[...where,filt].filter(Boolean).join(' · ')||'Live radio'}. Listen live on Welle — world radio.`}
  else if(vals.length){t=`${filt} · Welle`;d=`Live ${filt} radio from around the world, on one dial. Welle — world radio.`}
  else return res;
  let html=await res.text();
  html=setMeta(html,'property','og:title',t);html=setMeta(html,'name','twitter:title',t);
  html=setMeta(html,'property','og:description',d);html=setMeta(html,'name','twitter:description',d);html=setMeta(html,'name','description',d);
  html=setMeta(html,'property','og:url',u.href); // scrapers refetch og:url: it must be this link, not the bare site
  const h=new Headers(res.headers);h.delete('content-length');
  h.set('Netlify-CDN-Cache-Control','public, s-maxage=86400, stale-while-revalidate=604800'); // one lookup per link per day; a deploy clears it
  h.set('Netlify-Vary','query=station|'+FACETS.join('|'));
  return new Response(html,{status:res.status,headers:h})};
export const config={path:'/',cache:'manual'};

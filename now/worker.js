/* welle now: reads the title a station sends inside its stream (icy metadata), which a browser's <audio> never shows.
   GET /v1/<station id>  → {t:"Artist - Title", a: its cover's id on deezer's image server, g: deezer's number for its genre, when there are any} · {} when the station says there's none right now · {miss:why} when it couldn't be read this time, which says nothing about the song · {no:true} when the station never sends one, or greets each connection with an ad (always 200, so a browser console stays clean)
   it takes only radio browser ids, never an address, so nobody can use it to fetch other things. deezer is asked for the cover by song alone, never told a station or a listener. nothing is stored or logged; a few answers stay in memory for a moment so listeners of one station share them */
const API = ['de1', 'fi1', 'de2'].map(h => `https://${h}.api.radio-browser.info`), UA = 'Welle/1.0';
const WAIT = 8000, FRESH = 12e3, HOUR = 36e5, MAXGAP = 131072, BLOCKS = 3;
const urls = new Map(), songs = new Map(), covers = new Map();
const keep = (m, k, v) => { if (m.size > 2000) m.clear(); m.set(k, { v, t: Date.now() }); return v };
const recent = (m, k, ms) => { const e = m.get(k); return e && Date.now() - e.t < ms ? e.v : undefined };

export default {
  async fetch(req, env) {
    const allow = (env.ALLOW_ORIGIN || '*').split(',').map(s => s.trim()), o = req.headers.get('origin') || '', any = allow.includes('*');
    if (!any && !allow.includes(o)) return json({ error: 'origin' }, 403);
    const cors = { 'access-control-allow-origin': any ? '*' : o, 'access-control-allow-methods': 'GET, OPTIONS', 'access-control-max-age': '86400', vary: 'origin', 'cache-control': 'no-store' };
    if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: cors });
    if (req.method !== 'GET') return json({ error: 'method' }, 405, cors);
    const id = new URL(req.url).pathname.match(/^\/v1\/([0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12})$/);
    if (!id) return json({ error: 'not found' }, 404, cors);
    const had = recent(songs, id[1], FRESH); if (had) return json(had, 200, cors);
    const stop = new AbortController(), timer = setTimeout(() => stop.abort(), WAIT);
    let r;
    try { const url = await address(id[1], stop.signal); r = url ? await title(url, stop.signal) : url === null ? { no: true } : { miss: 'lookup' } } catch (e) { r = { miss: stop.signal.aborted ? 'slow' : 'connect' } }
    clearTimeout(timer); stop.abort(); // the stream never ends by itself: hang up
    if (r.t) { const a = await cover(r.t); if (a) Object.assign(r, a) }
    return json(r.miss ? r : keep(songs, id[1], r), 200, cors) // a miss isn't kept, so the next ask tries again
  }
};

/* the station's stream from radio browser; null when it has none we can read, undefined when no mirror answered */
async function address(id, signal) {
  const had = recent(urls, id, HOUR); if (had !== undefined) return had;
  for (const h of API) {
    try {
      const r = await fetch(`${h}/json/stations/byuuid/${id}`, { headers: { 'user-agent': UA }, signal: AbortSignal.any([signal, AbortSignal.timeout(2500)]) });
      if (!r.ok) { await r.body?.cancel(); continue }
      const s = (await r.json())[0], u = s && (s.url_resolved || s.url);
      return keep(urls, id, u && s.hls !== 1 && u.startsWith('https:') ? u : null)
    } catch (e) { if (signal.aborted) throw e }
  }
}

/* after every `gap` bytes of sound comes one length byte (in sixteenths), then that much text; it's empty when nothing changed, so look at a few */
async function title(url, signal) {
  const r = await fetch(url, { headers: { 'icy-metadata': '1', 'user-agent': UA }, signal });
  const gap = +r.headers.get('icy-metaint');
  if (!r.ok || !r.body) return { miss: 'status ' + r.status };
  if (!(gap > 0 && gap <= MAXGAP)) return { no: true };
  const rd = r.body.getReader(); let left = gap, len = -1, meta = null, at = 0, seen = 0;
  for (;;) {
    const { done, value } = await rd.read(); if (done) return { miss: 'ended' };
    for (let i = 0; i < value.length;) {
      if (left > 0) { const n = Math.min(left, value.length - i); left -= n; i += n; continue }
      if (len < 0) { len = value[i++] * 16; meta = new Uint8Array(len); at = 0 }
      const n = Math.min(len - at, value.length - i); meta.set(value.subarray(i, i + n), at); at += n; i += n;
      if (at < len) continue;
      if (len) {
        const x = text(meta); if (/adw_ad='true'/.test(x)) return { no: true }; // this station plays an ad to every new connection: we'd hear only ads, and set one off each time we asked
        const m = x.match(/StreamTitle='(.*?)'(?:;|$)(?=\s*(?:\w+=|$))/s), t = m && m[1].trim(); return t ? { t: t.slice(0, 300) } : {}
      }
      if (++seen >= BLOCKS) return { miss: 'quiet' };
      left = gap; len = -1
    }
  }
}

/* the song's cover on deezer: only when both artist and title match, since a wrong cover is worse than none. with it comes the genre of its album, as a number, because deezer translates the names. null when there's no match, undefined when it couldn't be asked */
const flat = s => s.normalize('NFKD').toLowerCase().replace(/[^\p{L}\p{N}]/gu, ''), bare = s => s.replace(/\([^)]*\)?|\[[^\]]*\]?/g, ' ').replace(/\s(feat|ft|featuring)\b.*/i, ' ').replace(/\s+/g, ' ').trim();
const names = s => [s, ...s.split(/\s*(?:[,;&/+]|\b(?:feat|ft|featuring|vs|x|and|with)\b\.?)\s*/i)].map(flat).filter(Boolean);
async function cover(raw) {
  const ih = raw.match(/^(.*?) - text="(.*?)" song_spot="(\w)"/); if (ih && ih[3] !== 'M') return null;
  const t = (ih ? ih[1] + ' - ' + ih[2] : raw).replace(/&#(\d{1,6});/g, (m, n) => n < 1114112 ? String.fromCodePoint(+n) : '').replace(/&amp;/g, '&').replace(/&(apos|quot);/g, "'");
  const i = t.search(/ [-–—˗] /); if (i < 1) return null;
  const who = names(t.slice(0, i).replace(/\([^)]*\)?|\[[^\]]*\]?/g, ' ')), song = bare(t.slice(i + 3)), want = flat(song); if (!who.length || !want) return null;
  const key = who[0] + '|' + want, had = recent(covers, key, HOUR * 24); if (had !== undefined) return had;
  try {
    const q = bare(t.slice(0, i)) + ' ' + song, r = await fetch('https://api.deezer.com/search?limit=8&q=' + encodeURIComponent(q), { headers: { 'user-agent': UA }, signal: AbortSignal.timeout(2500), cf: { cacheEverything: true, cacheTtlByStatus: { '200-299': 86400, '300-599': 0 } } });
    if (!r.ok) { await r.body?.cancel(); return }
    const l = (await r.json()).data; if (!Array.isArray(l)) return; // asked too often
    const hit = l.find(x => { const b = flat(bare(x.title || '')); return /^[0-9a-f]{32}$/.test(x.album?.md5_image || '') && (b === want || want.length > 5 && b.length > 5 && (b.startsWith(want) || want.startsWith(b))) && names(x.artist?.name || '').some(n => who.includes(n)) });
    if (!hit) return keep(covers, key, null);
    const a = hit.album.md5_image, g = await genre(hit.album.id); return g === undefined ? { a } : keep(covers, key, g ? { a, g } : { a })
  } catch (e) {}
}

/* the album's genre; 0 when it has none, undefined when it couldn't be asked */
async function genre(id) {
  try {
    const r = await fetch('https://api.deezer.com/album/' + id, { headers: { 'user-agent': UA }, signal: AbortSignal.timeout(2000), cf: { cacheEverything: true, cacheTtlByStatus: { '200-299': 86400, '300-599': 0 } } });
    if (!r.ok) { await r.body?.cancel(); return }
    const d = await r.json(); return d.error ? undefined : d.genre_id > 0 ? d.genre_id : 0
  } catch (e) {}
}

/* most send utf-8, older ones latin-1; other old alphabets can't be told apart, and come out as a run of accented letters: better no title than that */
function text(b) {
  let end = b.length; while (end && !b[end - 1]) end--; b = b.subarray(0, end);
  try { return new TextDecoder('utf-8', { fatal: true }).decode(b) } catch (e) {}
  const s = Array.from(b, c => String.fromCharCode(c)).join('');
  return /[\x80-\x9f]|[\xc0-\xff]{4}/.test(s) ? '' : s
}
const json = (o, status = 200, h = {}) => new Response(JSON.stringify(o), { status, headers: { 'content-type': 'application/json', ...h } });

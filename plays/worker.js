/* welle plays: counts how many times each station was played in welle, by day (utc). a day, a station and a number are all it stores: no listener, address or time, and no logs.
   the app sends a play after 20 s of listening, at most one a day for a station on each device
   POST /v1/<station id>  → 204 · 429 when one address sends too many
   GET  /v1/top           → {day, plays, stations, list:[[station id, that day's plays, the day before's], …], today:{plays, stations}}
                            day is the last whole one, and the list the stations that rose, most first, at most 100 */
const DAY = 864e5, KEEP = 35, TOP = 100, MAXST = 20000; // days kept · rows in the list · stations a day, so made-up ids can't fill the disk

export class Tally {
  constructor(state) { this.q = (s, ...a) => state.storage.sql.exec(s, ...a).toArray(); this.day = 0; this.q('CREATE TABLE IF NOT EXISTS plays (day INTEGER, id TEXT, n INTEGER NOT NULL, PRIMARY KEY (day, id)) WITHOUT ROWID') }
  async fetch(req) {
    const d = Math.floor(Date.now() / DAY), id = new URL(req.url).pathname.slice(4);
    if (req.method === 'POST') {
      if (d !== this.day) { this.q('DELETE FROM plays WHERE day < ?', d - KEEP); this.size = this.sum(d).stations; this.day = d }
      if (this.q('UPDATE plays SET n = n + 1 WHERE day = ? AND id = ? RETURNING n', d, id).length) return new Response(null, { status: 204 });
      if (this.size < MAXST) { this.q('INSERT INTO plays VALUES (?, ?, 1)', d, id); this.size++ }
      return new Response(null, { status: 204 })
    }
    if (this.top?.d !== d) this.top = { d, day: new Date((d - 1) * DAY).toISOString().slice(0, 10), ...this.sum(d - 1), // whole days don't change, so this is worked out once
      list: this.q('SELECT a.id, a.n, COALESCE(b.n, 0) AS was FROM plays a LEFT JOIN plays b ON b.day = a.day - 1 AND b.id = a.id WHERE a.day = ? AND a.n > COALESCE(b.n, 0) ORDER BY a.n - COALESCE(b.n, 0) DESC, a.n DESC, a.id LIMIT ?', d - 1, TOP).map(r => [r.id, r.n, r.was]) };
    const { d: _, ...top } = this.top; return json({ ...top, today: this.sum(d) })
  }
  sum(d) { const r = this.q('SELECT COALESCE(SUM(n), 0) AS plays, COUNT(*) AS stations FROM plays WHERE day = ?', d)[0]; return { plays: r.plays, stations: r.stations } }
}

export default {
  async fetch(req, env) {
    const allow = (env.ALLOW_ORIGIN || '*').split(',').map(s => s.trim()), o = req.headers.get('origin') || '', any = allow.includes('*');
    if (!any && !allow.includes(o)) return json({ error: 'origin' }, 403);
    const cors = { 'access-control-allow-origin': any ? '*' : o, 'access-control-allow-methods': 'GET, POST, OPTIONS', 'access-control-max-age': '86400', vary: 'origin' };
    if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: cors });
    const path = new URL(req.url).pathname, top = path === '/v1/top';
    if (!top && !/^\/v1\/[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/.test(path)) return json({ error: 'not found' }, 404, cors);
    if (req.method !== (top ? 'GET' : 'POST')) return json({ error: 'method' }, 405, cors);
    if (!top && env.BRAKE && !(await env.BRAKE.limit({ key: req.headers.get('cf-connecting-ip') || '' })).success) return json({ error: 'too many' }, 429, cors);
    const r = await env.TALLY.get(env.TALLY.idFromName('all')).fetch('https://tally' + path, { method: req.method }); // only the station goes further, nothing about who asked
    return new Response(r.body, { status: r.status, headers: { ...cors, ...(top ? { 'content-type': 'application/json', 'cache-control': 'max-age=300' } : {}) } })
  }
};
const json = (o, status = 200, h = {}) => new Response(JSON.stringify(o), { status, headers: { 'content-type': 'application/json', ...h } });

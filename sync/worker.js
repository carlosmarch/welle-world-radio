/* welle sync: one durable object per sync group, holding one encrypted blob and a version number.
   the group id is a hash of the sync code and the blob is encrypted in the browser, so this worker never sees a code, a key or a station.
   GET    /v1/<id>  → {v,d} · {v:0} when there's nothing yet · {gone:true} once the group started over (always 200, so a browser console stays clean)
   POST   /v1/<id>  {v,d} → {v} · 409 with the current {v,d} when someone wrote first (compare and swap)
   DELETE /v1/<id>  → the group is gone for good: every device that still has the old code is told so with a 410 */
const MAX = 512 * 1024, YEAR = 365 * 864e5;

export class Box {
  constructor(state) { this.s = state.storage }
  async fetch(req) {
    const m = req.method;
    const gone = await this.s.get('gone');
    if (m === 'GET') { const v = await this.s.get('v'); return json(gone ? { gone: true } : v ? { v, d: await this.s.get('d') } : { v: 0 }) }
    if (gone) return json({ gone: true }, 410);
    if (m === 'POST') {
      let b; try { b = await req.json() } catch (e) { return json({ error: 'bad body' }, 400) }
      if (!b || typeof b.d !== 'string' || b.d.length > MAX || !Number.isInteger(b.v) || b.v < 0) return json({ error: 'bad body' }, 400);
      const v = (await this.s.get('v')) || 0;
      if (b.v !== v) return json({ v, d: await this.s.get('d') }, 409); // someone wrote first: merge with this and try again
      await this.s.put({ v: v + 1, d: b.d }); await this.s.setAlarm(Date.now() + YEAR);
      return json({ v: v + 1 })
    }
    if (m === 'DELETE') { await this.s.deleteAll(); await this.s.put('gone', 1); await this.s.setAlarm(Date.now() + YEAR); return json({ gone: true }) }
    return json({ error: 'method' }, 405)
  }
  async alarm() { await this.s.deleteAll() } // a group nobody touched for a year goes away
}

export default {
  async fetch(req, env) {
    const cors = corsFor(req, env);
    if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: cors });
    const id = new URL(req.url).pathname.match(/^\/v1\/([0-9a-f]{64})$/);
    if (!id) return json({ error: 'not found' }, 404, cors);
    if (+(req.headers.get('content-length') || 0) > MAX + 64) return json({ error: 'too big' }, 413, cors);
    const r = await env.BOX.get(env.BOX.idFromName(id[1])).fetch(req);
    return new Response(r.body, { status: r.status, headers: { ...cors, 'content-type': 'application/json', 'cache-control': 'no-store' } })
  }
};

function corsFor(req, env) {
  const allow = (env.ALLOW_ORIGIN || '*').split(',').map(s => s.trim()), o = req.headers.get('origin') || '';
  const ok = allow.includes('*') ? '*' : allow.includes(o) ? o : allow[0];
  return { 'access-control-allow-origin': ok, 'access-control-allow-methods': 'GET, POST, DELETE, OPTIONS', 'access-control-allow-headers': 'content-type', 'access-control-max-age': '86400', vary: 'origin' }
}
const json = (o, status = 200, h = {}) => new Response(JSON.stringify(o), { status, headers: { 'content-type': 'application/json', ...h } });

// Compteurs anti-abus, dans un Durable Object par compteur : les demandes y passent une par une.
// KV ne sert que de secours (sans liaison LIMIT, ou si elle ne répond pas).
export class Limiter {
  constructor(state) { this.s = state.storage; }
  async fetch(req) {
    const b = await req.json(), now = Date.now(); let v = await this.s.get('v');
    if (b.op === 'clear') { await this.s.delete('v'); return Response.json({ over: false }); }
    if (!v || now >= v.end) v = { n: 0, end: now + b.ttl * 1000 };
    if (v.n >= b.max) return Response.json({ over: true });
    v.n++; await this.s.put('v', v); if (v.n === 1) await this.s.setAlarm(v.end);
    return Response.json({ over: false });
  }
  async alarm() { const v = await this.s.get('v'); if (!v || Date.now() >= v.end) await this.s.deleteAll(); else await this.s.setAlarm(v.end); }
}
const ask = async (env, key, b) => (await env.LIMIT.get(env.LIMIT.idFromName(key)).fetch('https://limit/', { method: 'POST', body: JSON.stringify(b) })).json();
/* Compte un essai AVANT de le traiter. Vrai si la limite est déjà atteinte. */
export async function limited(env, key, max, ttl) {
  if (env.LIMIT) try { return (await ask(env, key, { max, ttl })).over; } catch (_) { console.log('compteur indisponible'); }
  const k = 'lim:' + key, n = +(await env.KV.get(k)) || 0; if (n >= max) return true; await env.KV.put(k, String(n + 1), { expirationTtl: ttl }); return false;
}
/* Remet un compteur à zéro (bon mot de passe). */
export async function clearLimit(env, key) {
  if (env.LIMIT) try { await ask(env, key, { op: 'clear' }); return; } catch (_) { }
  await env.KV.delete('lim:' + key);
}
/* Le réseau de la personne. En IPv6, un abonné reçoit des milliards d'adresses : on compte le bloc /64, pas l'adresse. */
export function netOf(req) {
  const ip = req.headers.get('CF-Connecting-IP') || 'x'; if (!ip.includes(':') || ip.includes('.')) return ip;
  const [a, b] = ip.split('::'), L = a ? a.split(':') : [], R = b ? b.split(':') : [];
  return (b === undefined ? L : [...L, ...Array(Math.max(0, 8 - L.length - R.length)).fill('0'), ...R]).slice(0, 4).map(x => parseInt(x || '0', 16).toString(16)).join(':') + '::';
}

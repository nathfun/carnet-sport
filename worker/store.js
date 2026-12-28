// Séances, sessions, liens à usage unique et liste des photos : dans la base D1 (100 000 lignes écrites par jour en gratuit, contre 1 000 dans KV).
// withStore remplace env.KV par un objet qui se sert pareil : ces clés vont dans D1, toutes les autres restent dans KV (photos comprises).
// Une donnée encore dans KV est recopiée à sa première lecture. Rien n'est effacé dans KV par la copie.
// Sans base, ou avec ETATS = "kv", tout reste dans KV.
const DAY = 86400e3, PART = 6e5; // une ligne D1 fait 2 Mo au plus, un caractère 3 octets au plus
const TOK = /^(s|ss|pr|ml|web|tk|an):/, ST = /^st:(.+)$/, MED = /^m:([^:]+):([^:]+)$/, MLIST = /^m:([^:]+):$/;
export const inD1 = env => !!env.DB && env.ETATS !== 'kv';
const hex = () => [...crypto.getRandomValues(new Uint8Array(12))].map(x => x.toString(16).padStart(2, '0')).join('');

/* ---------- séances : une ligne par compte, ou plusieurs si elles sont très longues ---------- */
export function cut(s) { const out = []; let i = 0; do { let j = Math.min(s.length, i + PART); if (j < s.length && (s.charCodeAt(j - 1) & 0xfc00) === 0xd800) j--; out.push(s.slice(i, j)); i = j; } while (i < s.length); return out; }
/* Le texte gardé dans KV : {"rev":…,"at":…,"data":…}. On prend les données telles quelles, sans les relire en entier quand c'est possible. */
export function fromKV(t) {
  if (!t) return null; const m = /^\{"rev":(\d+),(?:"at":(\d+),)?"data":(?=[{n])/.exec(t); if (m && t.endsWith('}')) return { rev: +m[1], at: +m[2] || 0, data: t.slice(m[0].length, -1) };
  const o = JSON.parse(t); return { rev: +o.rev || 0, at: +o.at || 0, data: JSON.stringify(o.data ?? null) };
}
export const toText = s => `{"rev":${s.rev},"at":${s.at},"data":${s.data}}`;
async function rowsOf(env, u) {
  const L = (await env.DB.prepare('SELECT part, rev, at, data FROM states WHERE u = ? ORDER BY part').bind(u).all()).results;
  return L.length ? { rev: L[0].rev, at: L[0].at, data: L.map(r => r.data).join('') } : undefined;
}
/* Écrit seulement si la version enregistrée est encore base. Tout ou rien : deux appareils au même moment, un seul passe. */
async function write(env, u, base, s, kv) {
  const tok = hex(), P = cut(s.data), mine = 'EXISTS (SELECT 1 FROM states WHERE u = ? AND part = 0 AND tok = ?)', q = env.DB.prepare.bind(env.DB);
  const r = await env.DB.batch([
    q('INSERT INTO states (u, part, rev, at, tok, kv, data) VALUES (?1, 0, ?2, ?3, ?4, ?5, ?6) ON CONFLICT (u, part) DO UPDATE SET rev = excluded.rev, at = excluded.at, tok = excluded.tok, kv = MAX(kv, excluded.kv), data = excluded.data WHERE states.rev = ?7 RETURNING kv').bind(u, s.rev, s.at, tok, kv, P[0], base),
    ...P.slice(1).map((d, i) => q(`INSERT INTO states (u, part, rev, at, tok, kv, data) SELECT ?, ?, ?, ?, '', 0, ? WHERE ${mine} ON CONFLICT (u, part) DO UPDATE SET rev = excluded.rev, at = excluded.at, data = excluded.data`).bind(u, i + 1, s.rev, s.at, d, u, tok)),
    q(`DELETE FROM states WHERE u = ? AND part >= ? AND ${mine}`).bind(u, P.length, u, tok)]);
  return r[0].results.length ? { kv: r[0].results[0].kv } : null;
}
/* { rev, at, data (texte) } ou null. */
export async function getState(env, u) {
  const KV = env.KV.old || env.KV; if (!inD1(env)) return fromKV(await KV.get('st:' + u));
  let s = await rowsOf(env, u);
  if (s === undefined) { const o = fromKV(await KV.get('st:' + u)); if (!o) return null; await write(env, u, -1, o, Date.now()); s = await rowsOf(env, u); }
  return s && s.data ? s : null;
}
/* Rend { rev, at }, ou null si un autre appareil a écrit entre-temps. */
export async function putState(env, u, base, data, later = p => p) {
  const KV = env.KV.old || env.KV, s = { rev: base + 1, at: Date.now(), data };
  if (!inD1(env)) { const c = fromKV(await KV.get('st:' + u)); if ((c ? c.rev : 0) !== base) return null; await KV.put('st:' + u, toText(s)); return s; }
  const h = await env.DB.prepare('SELECT rev FROM states WHERE u = ? AND part = 0').bind(u).first(), now = h ? h.rev : ((await getState(env, u)) || { rev: 0 }).rev;
  if (now !== base) return null; const w = await write(env, u, base, s, 0); if (!w) return null;
  /* Une copie par jour dans KV, pour pouvoir revenir en arrière. Si elle échoue, D1 fait foi et on réessaie au prochain enregistrement. */
  if (Date.now() - w.kv > 20 * 3600e3) await later(KV.put('st:' + u, toText(s)).then(() => env.DB.prepare('UPDATE states SET kv = ? WHERE u = ? AND part = 0').bind(Date.now(), u).run()).catch(() => console.log('copie de secours remise à plus tard')));
  return s;
}

/* ---------- le remplaçant de env.KV ---------- */
const read = (v, t) => v == null || v === '' ? null : t === 'json' || (t && t.type === 'json') ? JSON.parse(v) : v;
class Store {
  constructor(env) { this.env = env; this.old = env.KV; this.DB = env.DB; }
  /* Clé courte : D1, sinon KV (données d'avant). Une valeur vide veut dire « effacée » : KV peut encore la rendre pendant une minute. */
  async tok(k) {
    const r = await this.DB.prepare('SELECT v, exp FROM cles WHERE k = ?').bind(k).first(); if (r) return r.exp > Date.now() ? r.v : '';
    const v = await this.old.get(k); if (!v) return null;
    if (/^ss?:/.test(k)) await this.DB.prepare('INSERT INTO cles (k, v, exp) VALUES (?, ?, ?) ON CONFLICT (k) DO NOTHING').bind(k, v, Date.now() + 90 * DAY).run();
    return v;
  }
  async get(k, t) {
    let m; if (TOK.test(k)) return read(await this.tok(k), t);
    if ((m = ST.exec(k))) { const s = await getState(this.env, m[1]); return s && read(toText(s), t); }
    return this.old.get(k, t);
  }
  getWithMetadata(k, t) { return this.old.getWithMetadata(k, t); }
  async put(k, v, o = {}) {
    let m; if (TOK.test(k)) return void await this.DB.prepare('INSERT INTO cles (k, v, exp) VALUES (?, ?, ?) ON CONFLICT (k) DO UPDATE SET v = excluded.v, exp = excluded.exp').bind(k, v, Date.now() + (o.expirationTtl ? o.expirationTtl * 1000 : 400 * DAY)).run();
    if ((m = ST.exec(k))) { const s = fromKV(v); for (let i = 0; i < 5; i++) { const c = await getState(this.env, m[1]), h = c ? c.rev : 0; if (await write(this.env, m[1], h, { ...s, rev: Math.max(s.rev, h + 1) }, 0)) return; } throw new Error('écriture impossible'); }
    if ((m = MED.exec(k))) { await this.media(m[1]); await this.old.put(k, v, o); const x = o.metadata || {}; return void await this.addMedia(m[1], [{ uid: m[2], meta: x }]).run(); }
    return this.old.put(k, v, o);
  }
  async delete(k) {
    let m; if (TOK.test(k)) { await this.DB.prepare("INSERT INTO cles (k, v, exp) VALUES (?, '', ?) ON CONFLICT (k) DO UPDATE SET v = '', exp = excluded.exp").bind(k, Date.now() + (/^ss?:/.test(k) ? 90 : 2) * DAY).run(); if (/^ss?:/.test(k)) await this.old.delete(k).catch(() => { }); return; }
    if ((m = ST.exec(k))) { await this.DB.batch([this.DB.prepare('DELETE FROM states WHERE u = ?').bind(m[1]), this.DB.prepare("INSERT INTO states (u, part, rev, at, tok, kv, data) VALUES (?, 0, 0, ?, '', 0, '')").bind(m[1], Date.now())]); return this.old.delete(k); }
    if ((m = MED.exec(k))) { await this.media(m[1]); await this.old.delete(k); return void await this.DB.prepare('DELETE FROM photos WHERE u = ? AND uid = ?').bind(m[1], m[2]).run(); }
    return this.old.delete(k);
  }
  addMedia(u, L) { return this.DB.prepare("INSERT INTO photos (u, uid, meta) SELECT ?1, value ->> 'uid', value ->> 'meta' FROM json_each(?2) WHERE true ON CONFLICT (u, uid) DO UPDATE SET meta = excluded.meta").bind(u, JSON.stringify(L)); }
  /* Liste des photos d'un compte. La ligne « * » veut dire que la liste de KV a déjà été recopiée. */
  async media(u) {
    const all = async () => (await this.DB.prepare('SELECT uid, meta FROM photos WHERE u = ? ORDER BY uid').bind(u).all()).results; let L = await all();
    if (!L.some(x => x.uid === '*')) {
      const out = [{ uid: '*', meta: {} }]; let cursor;
      do { const r = await this.old.list({ prefix: 'm:' + u + ':', cursor }); for (const k of r.keys) { const m = MED.exec(k.name); if (m) out.push({ uid: m[2], meta: k.metadata || {} }); } cursor = r.list_complete ? null : r.cursor; } while (cursor);
      await this.addMedia(u, out).run(); L = await all();
    }
    return L.filter(x => x.uid !== '*').map(x => ({ name: 'm:' + u + ':' + x.uid, metadata: JSON.parse(x.meta || '{}') }));
  }
  async list(o) { const m = MLIST.exec(o.prefix || ''); return m ? { keys: await this.media(m[1]), list_complete: true } : this.old.list(o); }
  /* Lit et brûle en une seule fois : un code à usage unique ne sert qu'à une demande, même si deux arrivent ensemble. */
  async take(k) {
    const v = await this.tok(k); if (!v) return null;
    const r = await this.DB.prepare("INSERT INTO cles (k, v, exp) VALUES (?, '', ?) ON CONFLICT (k) DO UPDATE SET v = '', exp = excluded.exp WHERE cles.v <> '' RETURNING k").bind(k, Date.now() + 2 * DAY).all();
    return r.results.length ? JSON.parse(v) : null;
  }
  /* Vrai seulement la première fois. */
  async once(k, ttl) { if (await this.old.get(k)) return false; return (await this.DB.prepare("INSERT INTO cles (k, v, exp) VALUES (?, '1', ?) ON CONFLICT (k) DO NOTHING RETURNING k").bind(k, Date.now() + ttl * 1000).all()).results.length > 0; }
}
export function withStore(env) {
  if (!inD1(env) || env.KV instanceof Store) return env;
  const KV = new Store(env); return KV.env = Object.create(env, { KV: { value: KV, enumerable: true } });
}
export async function take(env, k) { if (env.KV.take) return env.KV.take(k); const v = await env.KV.get(k, 'json'); if (v) await env.KV.delete(k); return v; }
export async function once(env, k, ttl) { if (env.KV.once) return env.KV.once(k, ttl); if (await env.KV.get(k)) return false; await env.KV.put(k, '1', { expirationTtl: ttl }); return true; }
export const purge = env => env.DB.batch([env.DB.prepare('DELETE FROM cles WHERE exp < ?').bind(Date.now()), env.DB.prepare("DELETE FROM states WHERE data = '' AND part = 0 AND rev = 0 AND at < ?").bind(Date.now() - 2 * DAY)]);

/* ---------- déploiement : copier et contrôler, un compte à la fois. Le curseur est un pseudo : ne pas l'écrire dans le journal. ---------- */
const count = s => { const L = s && s.data && JSON.parse(s.data)?.log; return Array.isArray(L) ? L.length : 0; };
export async function moveState(env, cursor, back) {
  if (!inD1(env)) return { done: true, off: true };
  const r = await env.DB.prepare('SELECT u FROM accounts WHERE u > ? ORDER BY u LIMIT 1').bind(String(cursor || '')).first(), KV = env.KV.old || env.KV;
  if (!r) { if (!back) { await purge(env); return { done: true }; }
    /* Retour en arrière : les sessions encore valables aussi, pour que personne ne soit déconnecté. */
    const L = (await env.DB.prepare("SELECT k, v, exp FROM cles WHERE k >= 's:' AND k < 's;' AND v <> '' AND exp > ? ORDER BY k").bind(Date.now() + 120e3).all()).results;
    for (const x of L) await KV.put(x.k, x.v, { expirationTtl: Math.round((x.exp - Date.now()) / 1000) }); return { done: true, sessions: L.length }; }
  const u = r.u, old = fromKV(await KV.get('st:' + u)), out = { done: false, cursor: u, accounts: 1 };
  if (back) { const s = await getState(env, u); if (s && (!old || s.rev >= old.rev)) await KV.put('st:' + u, toText(s)); return { ...out, copied: s ? 1 : 0, after: count(s) }; }
  const had = await rowsOf(env, u);
  /* KV plus récent : le serveur était revenu à KV entre-temps, c'est donc lui qui a raison. */
  if (old && (!had || old.rev > had.rev)) await write(env, u, had ? had.rev : -1, old, Date.now());
  await (env.KV instanceof Store ? env.KV : withStore(env).KV).media(u);
  const s = await getState(env, u); return { ...out, copied: !had && old ? 1 : 0, before: count(old), after: count(s), bad: old && (!s || (!had && s.data !== old.data) || s.rev < old.rev) ? 1 : 0 };
}

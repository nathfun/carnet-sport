// Comptes : une vraie base de données (Cloudflare D1, liaison DB, tables dans schema.sql), avec une copie dans KV.
// Sans liaison DB, ou tant que les anciens comptes n'ont pas tous été copiés (migrate), KV reste la référence.
// La copie KV est toujours tenue à jour : retirer la liaison DB suffit pour revenir en arrière.
// Clés KV : u:<pseudo> (compte), em:<e-mail>, gg:<id Google>, ap:<id Apple> (→ pseudo).
const LINK = { google: 'gg:', apple: 'ap:' };
const up = new WeakSet(); // bases dont la copie est terminée : cet état ne revient jamais en arrière
async function ready(env) {
  if (!env.DB) return false;
  if (up.has(env.DB)) return true;
  if (!await env.DB.prepare("SELECT v FROM meta WHERE k = 'ready'").first()) return false;
  up.add(env.DB); return true;
}
const sub = (x, k) => (x[k] && x[k].sub) || null;
const taken = e => /UNIQUE constraint/i.test(String((e && e.message) || e));
const row = x => [x.u, x.name || x.u, x.email || null, sub(x, 'google'), sub(x, 'apple'), x.created || 0, JSON.stringify(x)];
const COLS = 'INSERT INTO accounts (u, name, email, google, apple, created, data) VALUES (?, ?, ?, ?, ?, ?, ?)';
const upsert = (env, x) => env.DB.prepare(COLS + ' ON CONFLICT (u) DO UPDATE SET name = excluded.name, email = excluded.email, google = excluded.google, apple = excluded.apple, created = excluded.created, data = excluded.data').bind(...row(x)).run();

export async function getAccount(env, u) {
  if (!await ready(env)) return env.KV.get('u:' + u, 'json');
  const r = await env.DB.prepare('SELECT data FROM accounts WHERE u = ?').bind(u).first(); return r ? JSON.parse(r.data) : null;
}
/* Pour un simple nom, la copie KV suffit : une page d'amis en lit des dizaines. */
export const quickAccount = (env, u) => env.KV.get('u:' + u, 'json');
/* by : 'email', 'google' ou 'apple'. Rend le pseudo. */
export async function findAccount(env, by, v) {
  if (!['email', 'google', 'apple'].includes(by) || !v) return null;
  if (!await ready(env)) return env.KV.get((LINK[by] || 'em:') + v);
  const r = await env.DB.prepare(`SELECT u FROM accounts WHERE ${by} = ?`).bind(v).first(); return r ? r.u : null;
}
/* Enregistre un compte. create : refuse un pseudo déjà pris. was : le compte avant le changement, pour libérer l'ancienne adresse ou l'ancien lien.
   Rend false si le pseudo, l'adresse ou le lien Apple/Google appartient déjà à quelqu'un d'autre. */
export async function saveAccount(env, x, { create = false, was = {} } = {}) {
  if (await ready(env)) {
    try { create ? await env.DB.prepare(COLS).bind(...row(x)).run() : await upsert(env, x); } catch (e) { if (taken(e)) return false; throw e; }
  } else if (env.DB) await upsert(env, x).catch(e => { if (!taken(e)) throw e; }); // copie en cours : migrate règle les doublons
  await env.KV.put('u:' + x.u, JSON.stringify(x));
  if (was.email && was.email !== x.email) await env.KV.delete('em:' + was.email);
  if (x.email && was.email !== x.email) await env.KV.put('em:' + x.email, x.u);
  for (const k in LINK) { const a = sub(was, k), b = sub(x, k); if (a && a !== b) await env.KV.delete(LINK[k] + a); if (b && a !== b) await env.KV.put(LINK[k] + b, x.u); }
  return true;
}
export async function dropAccount(env, x) {
  if (env.DB) await env.DB.prepare('DELETE FROM accounts WHERE u = ?').bind(x.u).run();
  await env.KV.delete('u:' + x.u); if (x.email) await env.KV.delete('em:' + x.email);
  for (const k in LINK) if (sub(x, k)) await env.KV.delete(LINK[k] + sub(x, k));
}
/* Pseudos qui commencent par q. */
export async function startsWith(env, q, n) {
  if (!await ready(env)) return (await env.KV.list({ prefix: 'u:' + q, limit: n })).keys.map(k => k.name.slice(2));
  return (await env.DB.prepare('SELECT u FROM accounts WHERE u >= ? AND u < ? ORDER BY u LIMIT ?').bind(q, q + '\uffff', n).all()).results.map(r => r.u);
}
const allKV = async env => { const out = []; let cursor; do { const r = await env.KV.list({ prefix: 'u:', cursor }); for (const k of r.keys) { const x = await env.KV.get(k.name, 'json'); if (x) out.push(x); } cursor = r.list_complete ? null : r.cursor; } while (cursor); return out; };
export async function allAccounts(env) {
  if (!await ready(env)) return allKV(env);
  return (await env.DB.prepare('SELECT data FROM accounts ORDER BY u').all()).results.map(r => JSON.parse(r.data));
}
/* Page administrateur : du plus récent au plus ancien, recherche dans le pseudo et le prénom. */
export async function listAccounts(env, { q = '', skip = 0, n = 30, since = 0 }) {
  if (!await ready(env)) {
    const L = (await allKV(env)).sort((a, b) => (b.created || 0) - (a.created || 0) || (a.u < b.u ? -1 : 1)), F = q ? L.filter(x => x.u.includes(q) || String(x.name).toLowerCase().includes(q)) : L;
    return { total: L.length, recent: L.filter(x => (x.created || 0) >= since).length, found: F.length, users: F.slice(skip, skip + n) };
  }
  const like = '%' + q.replace(/[\\%_]/g, '\\$&') + '%', W = "(u LIKE ?1 ESCAPE '\\' OR name LIKE ?1 ESCAPE '\\')";
  const [a, b, c] = await env.DB.batch([
    env.DB.prepare('SELECT COUNT(*) AS n, COALESCE(SUM(created >= ?1), 0) AS r FROM accounts').bind(since),
    env.DB.prepare(`SELECT COUNT(*) AS n FROM accounts WHERE ${W}`).bind(like),
    env.DB.prepare(`SELECT data FROM accounts WHERE ${W} ORDER BY created DESC, u LIMIT ?2 OFFSET ?3`).bind(like, n, skip)]);
  return { total: a.results[0].n, recent: a.results[0].r, found: b.results[0].n, users: c.results.map(r => JSON.parse(r.data)) };
}
/* Copie les anciens comptes de KV vers la base, par petits lots (à rappeler avec le curseur rendu, jusqu'à done).
   Un compte déjà dans la base n'est pas touché. Rien n'est effacé dans KV. */
export async function migrate(env, cursor) {
  if (!env.DB) return { error: 'Pas de base de données sur ce serveur.' };
  if (await ready(env)) return { done: true, already: true, copied: 0, fixed: 0 };
  const r = await env.KV.list({ prefix: 'u:', limit: 15, ...(cursor ? { cursor } : {}) }); let copied = 0, fixed = 0;
  for (const k of r.keys) {
    const x = await env.KV.get(k.name, 'json'); if (!x || !x.u) continue;
    const add = y => env.DB.prepare(COLS + ' ON CONFLICT (u) DO NOTHING').bind(...row(y)).run();
    try { await add(x); } catch (e) {
      if (!taken(e)) throw e;
      /* Deux comptes avec la même adresse ou le même lien : il reste à celui que KV désigne. */
      const y = { ...x };
      if (y.email && await env.KV.get('em:' + y.email) !== y.u) delete y.email;
      for (const l in LINK) if (sub(y, l) && await env.KV.get(LINK[l] + sub(y, l)) !== y.u) delete y[l];
      await add(y).catch(async e2 => { if (!taken(e2)) throw e2;
        /* L'autre compte est entré le premier alors que KV désigne celui-ci : on lui retire l'adresse ou le lien. */
        for (const [c, v] of [['email', y.email], ['google', sub(y, 'google')], ['apple', sub(y, 'apple')]]) if (v) await env.DB.prepare(`UPDATE accounts SET ${c} = NULL, data = json_remove(data, '$.${c}') WHERE ${c} = ? AND u <> ?`).bind(v, y.u).run();
        await add(y); });
      fixed++;
    }
    copied++;
  }
  if (!r.list_complete) return { done: false, cursor: r.cursor, copied, fixed };
  await env.DB.prepare("INSERT INTO meta (k, v) VALUES ('ready', ?) ON CONFLICT (k) DO NOTHING").bind(String(Date.now())).run(); up.add(env.DB);
  return { done: true, copied, fixed, total: (await env.DB.prepare('SELECT COUNT(*) AS n FROM accounts').first()).n };
}

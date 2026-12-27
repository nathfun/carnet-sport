// Amitiés et notifications : lues dans la base D1, où une écriture se voit tout de suite, partout.
// KV peut rendre une ancienne valeur pendant une minute : une demande acceptée semblait ne rien changer chez l'autre,
// et la réécrire à partir de cette ancienne valeur pouvait effacer l'ami pour de bon.
// KV garde une copie, et reste la source tant qu'une clé n'est pas encore dans la base (ou sans base).
// Clés : f:<pseudo> (liens), n:<pseudo> (notifications), ns:<pseudo> (dernière lecture).

/* Plusieurs clés en une seule requête. Rend une Map ; une clé absente vaut null. */
export async function getLives(env, keys) {
  const out = new Map(); keys = [...new Set(keys)];
  if (env.DB && keys.length) for (const r of (await env.DB.prepare('SELECT k, v FROM live WHERE k IN (SELECT value FROM json_each(?))').bind(JSON.stringify(keys)).all()).results) out.set(r.k, JSON.parse(r.v));
  await Promise.all(keys.filter(k => !out.has(k)).map(async k => out.set(k, await env.KV.get(k, 'json'))));
  return out;
}
export const getLive = async (env, k) => (await getLives(env, [k])).get(k);
/* Écrit tout d'un bloc : les deux côtés d'une amitié changent ensemble, ou aucun. */
export async function putLives(env, all) {
  const txt = Object.fromEntries(Object.entries(all).map(([k, v]) => [k, JSON.stringify(v)]));
  if (env.DB) await env.DB.prepare('INSERT INTO live (k, v) SELECT key, value FROM json_each(?) WHERE true ON CONFLICT (k) DO UPDATE SET v = excluded.v').bind(JSON.stringify(txt)).run();
  // La base fait foi : une copie KV refusée (plus d'une écriture par seconde sur la même clé) n'est pas une erreur.
  await Promise.all(Object.entries(txt).map(([k, v]) => env.KV.put(k, v).catch(e => { if (!env.DB) throw e; })));
}
export async function dropLives(env, keys) {
  await Promise.all(keys.map(k => env.KV.delete(k)));
  if (env.DB) await env.DB.prepare('DELETE FROM live WHERE k IN (SELECT value FROM json_each(?))').bind(JSON.stringify(keys)).run();
}

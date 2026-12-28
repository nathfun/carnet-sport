/* Séances, sessions et photos dans la base D1 (worker/store.js) : copie, versions, pannes, retour en arrière. node tests/etats.mjs */
import { fakeD1 } from './d1.mjs';
const { default: W } = await import('../worker/index.js'), { cut, fromKV } = await import('../worker/store.js');
let bad = 0; const ok = (n, c, x) => { if (!c) bad++; console.log((c ? '  ok  ' : '  NON ') + n + (c ? '' : ' → ' + JSON.stringify(x)?.slice(0, 400))); };
const store = new Map(), meta = new Map(), nb = { put: 0, list: 0 }; let vieux = null; // vieux : KV rend encore l'ancienne valeur après un effacement
const KV = { async get(k, t) { const v = store.get(k) ?? vieux?.get(k); return v == null ? null : t === 'json' ? JSON.parse(v) : v; }, async getWithMetadata(k) { return { value: store.get(k) ?? null, metadata: meta.get(k) || null }; }, async put(k, v, o) { nb.put++; store.set(k, v); if (o?.metadata) meta.set(k, o.metadata); }, async delete(k) { store.delete(k); meta.delete(k); },
  async list({ prefix }) { nb.list++; return { keys: [...store.keys()].filter(k => k.startsWith(prefix)).sort().map(name => ({ name, metadata: meta.get(name) })), list_complete: true }; } };
globalThis.fetch = async () => new Response('{}');
const DK = 'd'.repeat(64), env = { KV, PROCHES: '1', SYNC_KEY: 'k'.repeat(24), DEPLOY_KEY: DK }; let ip = 0, wait = [];
const raw = (p, m = 'GET', b, t, h = {}) => W.fetch(new Request('https://x.dev' + p, { method: m, headers: { 'Content-Type': 'application/json', 'CF-Connecting-IP': '3.3.3.' + (ip = (ip + 1) % 250), ...(t ? { Authorization: 'Bearer ' + t } : {}), ...h }, body: b == null ? undefined : typeof b === 'string' ? b : JSON.stringify(b) }), env, { waitUntil: p => wait.push(p) });
const call = async (...a) => { const r = await raw(...a), j = await r.json().catch(() => null); await Promise.all(wait); wait = []; return { s: r.status, j }; };
const reg = async u => (await call('/auth/register', 'POST', { u, name: u, pass: 'secret12', email: u + '@ex.com' })).j.token, put = (t, base, data) => call('/state', 'PUT', { base, data }, t), get = async t => (await call('/state', 'GET', null, t)).j;
const all = async back => { const S = { accounts: 0, copied: 0, before: 0, after: 0, bad: 0 }; let c = ''; for (let i = 0; i < 99; i++) { const j = (await call('/admin/etats', 'POST', { cursor: c, back }, DK)).j; for (const k in S) S[k] += j[k] || 0; if (j.done) return { ...S, sessions: j.sessions }; c = j.cursor; } };
const log = n => Array.from({ length: n }, (_, i) => ({ id: 's' + i, kind: 'gym', name: 'Développé 💪 n°' + i, start: 1e12 + i, end: 1e12 + i + 1, ex: [] }));

/* comme avant : tout dans KV, sans base */
const L = await reg('lea'), T = await reg('tom'), P = await reg('vide'); await put(L, 0, { log: log(3), set: { a: 1 } }); await put(L, 1, { log: log(4) }); await put(T, 0, { log: log(2) });
const photo = (t, id, m = 'PUT') => raw('/media/' + id, m, m === 'PUT' ? 'xxxx' : null, t, { 'Content-Type': 'image/jpeg', 'X-Ex': 'bench', 'X-T': '5' }); await photo(L, 'photo_01');
const avant = new Map(store);

/* la base arrive */
env.DB = fakeD1({ ready: true }); const q = (s, ...a) => env.DB.sql.prepare(s).all(...a); for (const u of ['lea', 'tom', 'vide']) { const x = JSON.parse(store.get('u:' + u)); env.DB.sql.prepare('INSERT INTO accounts (u, name, email, created, data) VALUES (?, ?, ?, ?, ?)').run(u, u, x.email, x.created, JSON.stringify(x)); }
let r = await get(L); ok('personne n\'est déconnecté, séances identiques', r.rev === 2 && r.data.log.length === 4 && r.data.log[3].name === 'Développé 💪 n°3', r); ok('compte sans séance', (await get(P)).rev === 0 && (await get(P)).data === null);
r = await put(L, 2, { log: log(5) }); ok('enregistrement à la suite', r.s === 200 && r.j.rev === 3 && (await get(L)).data.log.length === 5, r); ok('copie : KV garde tout', [...avant.keys()].every(k => store.has(k)));
ok('copie de secours récente : KV pas réécrit', JSON.parse(store.get('st:lea')).rev === 2);
env.DB.sql.exec("UPDATE states SET kv = 1 WHERE u = 'lea'"); await put(L, 3, { log: log(6) }); await put(L, 4, { log: log(7) }); ok('une copie de secours par jour', JSON.parse(store.get('st:lea')).rev === 4, JSON.parse(store.get('st:lea')).rev);
r = await all(); ok('déploiement : tous les comptes contrôlés, aucune perte', r.accounts === 3 && r.bad === 0 && r.copied === 1 && r.after === 7 + 2, r); r = await all(); ok('deuxième passage sans effet', r.copied === 0 && r.bad === 0 && r.after === 9, r);
ok('le contrôle ne donne ni séance ni e-mail', !/@|Développé/.test(JSON.stringify((await call('/admin/etats', 'POST', {}, DK)).j)) && (await call('/admin/etats', 'POST', {}, L)).s === 403);

/* même moment */
const seven = await get(L); r = await Promise.all(Array.from({ length: 12 }, (_, i) => put(L, seven.rev, { log: log(8), n: i }))); ok('12 appareils au même moment : un seul passe, les autres recommencent', r.filter(x => x.s === 200).length === 1 && r.filter(x => x.s === 409 && x.j.rev === seven.rev + 1).length === 11, r.map(x => x.s)); ok('vieille version refusée', (await put(L, 1, { log: [] })).s === 409 && (await get(L)).data.log.length === 8);
ok('nouveau compte, deux fois au même moment', (r = await Promise.all([put(P, 0, { log: log(1) }), put(P, 0, { log: log(1) })])).filter(x => x.s === 200).length === 1, r);

/* très gros compte, en plusieurs lignes */
const gros = { log: log(100), note: 'é💪'.repeat(5e5) }; let v = (await get(T)).rev; r = await put(T, v, gros); ok('1,5 million de caractères : plusieurs lignes', r.s === 200 && q("SELECT part FROM states WHERE u = 'tom'").length === 3, q("SELECT part, length(data) n FROM states WHERE u = 'tom'")); ok('relu à l\'identique', JSON.stringify((await get(T)).data) === JSON.stringify(gros));
{ const D = env.DB.batch; env.DB.batch = L => D([...L, { now() { throw new Error('coupure'); } }]); const x = await raw('/state', 'PUT', { base: v + 1, data: { log: log(1), note: 'z'.repeat(1.3e6) } }, T).then(r => r.status, () => 'erreur'); env.DB.batch = D; ok('coupure au milieu : rien n\'est changé', x !== 200 && JSON.stringify((await get(T)).data) === JSON.stringify(gros), x); }
await put(T, v + 1, { log: log(2) }); ok('redevenu petit : une ligne', q("SELECT part FROM states WHERE u = 'tom'").length === 1 && (await get(T)).data.log.length === 2);
ok('découpe : jamais au milieu d\'un emoji', cut('a' + '💪'.repeat(9e5)).every(x => x.isWellFormed()) && cut('').length === 1); ok('ancien format sans date lu', fromKV('{"rev":4,"data":{"a":1}}').data === '{"a":1}');
for (const [n, b] of [['pas du JSON', '{"base":2,"data":{'], ['texte collé après', '{"base":' + (v + 2) + ',"data":{},"x":{}} fin'], ['sans données', '{"base":2}']]) ok('refusé : ' + n, (await raw('/state', 'PUT', b, T)).status === 400);
r = await call('/state', 'PUT', '{"data":{"log":[]},"base":' + (v + 2) + ',"x":1}', T); ok('autre ordre accepté', r.s === 200 && Array.isArray((await get(T)).data.log), r); r = await call('/state', 'PUT', '{"base":' + (v + 3) + ',"data":{"log":[]},"x":{}}', T); ok('clé en trop : les données restent lisibles', r.s === 200 && JSON.stringify((await get(T)).data) === '{"log":[]}', r);
{ const D = env.DB.prepare; env.DB.prepare = s => { if (s.includes('states')) throw new Error('limite du jour'); return D(s); }; const x = await raw('/state', 'GET', null, L).then(r => r.status, () => 'erreur'); env.DB.prepare = D; ok('base en panne : une erreur, jamais une vieille version', x !== 200, x); }

/* photos */
nb.list = 0; for (let i = 0; i < 20; i++) await call('/media', 'GET', null, L); r = (await call('/media', 'GET', null, L)).j; ok('photos : liste sans KV', nb.list === 0 && r.length === 1 && r[0].uid === 'photo_01' && r[0].ex === 'bench' && r[0].size === 4, [nb.list, r]);
await photo(L, 'photo_02'); await photo(L, 'photo_01', 'DELETE'); r = (await call('/media', 'GET', null, L)).j; ok('photo ajoutée, photo retirée', r.length === 1 && r[0].uid === 'photo_02' && (await photo(L, 'photo_02', 'GET')).status === 200 && (await photo(L, 'photo_01', 'GET')).status === 404, r); ok('photos des autres invisibles', (await call('/media', 'GET', null, T)).j.length === 0);

/* connexions */
nb.put = 0; nb.list = 0; let rev = (await get(L)).rev; const L2 = (await call('/auth/login', 'POST', { u: 'lea', pass: 'secret12' })).j.token; const compte = nb.put; for (let i = 0; i < 50; i++) await put(L2, rev + i, { log: log(8), i }); await call('/media', 'GET', null, L2); ok('50 synchros : aucune écriture ni liste dans KV', nb.put === compte && nb.list === 0, nb);
vieux = new Map(store); vieux.set('s:' + T, avant.get('s:' + T)); await call('/auth/logout', 'POST', {}, T); ok('déconnecté pour de bon, même si KV rend encore l\'ancienne session', (await call('/me', 'GET', null, T)).s === 401 && (await call('/me', 'GET', null, T)).s === 401); vieux = null;

/* retour en arrière, puis de nouveau vers la base */
const fin = await get(L2); r = await all(true); ok('retour : séances et sessions recopiées', r.sessions >= 2 && r.after === 8 + 1 + 0, r); env.ETATS = 'kv'; ok('sur KV : mêmes séances, toujours connecté', JSON.stringify(await get(L2)) === JSON.stringify(fin)); ok('la session fermée le reste', (await call('/me', 'GET', null, T)).s === 401);
await put(L2, fin.rev, { log: log(9) }); delete env.ETATS; r = await all(); ok('de nouveau sur la base : la version la plus récente gagne', r.bad === 0 && (await get(L2)).data.log.length === 9 && (await get(L2)).rev === fin.rev + 1, r);

/* suppression */
vieux = new Map(store); await call('/me/delete', 'POST', { confirm: 'SUPPRIMER' }, L2); vieux.delete('u:lea'); vieux.delete('em:lea@ex.com'); ok('compte supprimé : rien ne reste dans la base', !q("SELECT 1 FROM states WHERE u = 'lea' AND data <> ''").length && !q("SELECT 1 FROM photos WHERE u = 'lea' AND uid <> '*'").length && !q("SELECT 1 FROM cles WHERE v LIKE '%lea%'").length, q('SELECT * FROM cles')); const N = await reg('lea'); ok('même pseudo ensuite : compte vide', (await get(N)).data === null && (await call('/me', 'GET', null, L2)).s === 401); vieux = null;
console.log(bad ? bad + ' échec(s)' : 'tout passe'); process.exit(bad ? 1 : 0);

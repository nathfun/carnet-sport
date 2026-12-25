/* Braize Solo : reprise des anciennes séances, et synchro avec Braize sur le même compte. node tests/solo.mjs */
import vm from 'node:vm'; import fs from 'node:fs';
let bad = 0; const ok = (n, c, x) => { if (!c) bad++; console.log((c ? '  ok  ' : '  NON ') + n + (c ? '' : ' → ' + JSON.stringify(x))); };
const read = f => fs.readFileSync(new URL('../' + f, import.meta.url), 'utf8'), wait = ms => new Promise(r => setTimeout(r, ms)), copy = o => JSON.parse(JSON.stringify(o));

/* ---------- le serveur Braize et l'ancien serveur, avec le vrai code ---------- */
const { default: W } = await import('../worker/index.js');
const box = () => { const m = new Map(); return { m, KV: { async get(k, t) { const v = m.get(k); return v == null ? null : t === 'json' ? JSON.parse(v) : v; }, async getWithMetadata(k) { return { value: m.get(k) ?? null }; }, async put(k, v) { m.set(k, v); }, async delete(k) { m.delete(k); }, async list({ prefix = '' } = {}) { return { keys: [...m.keys()].filter(k => k.startsWith(prefix)).map(name => ({ name })), list_complete: true }; } } }; };
const KEY = 'k'.repeat(24), A = box(), B = box(), H = { 'Content-Type': 'application/json', 'CF-Connecting-IP': '3.3.3.3' };
const oldEnv = { KV: A.KV, SYNC_KEY: KEY }; let oldWrites = 0;
const env = { KV: B.KV, SYNC_KEY: KEY, PROCHES: '1', SOLO: { fetch: (u, o = {}) => { if ((o.method || 'GET') !== 'GET') oldWrites++; return W.fetch(new Request(u, o), oldEnv, { waitUntil() {} }); } } };
const call = async (e, p, m = 'GET', b, t) => { const r = await W.fetch(new Request('https://x.dev' + p, { method: m, headers: { ...H, ...(t ? { Authorization: 'Bearer ' + t } : {}) }, body: b ? JSON.stringify(b) : undefined }), e, { waitUntil() {} }); return { s: r.status, j: await r.json().catch(() => null) }; };
const T = (await call(env, '/auth/claim', 'POST', { u: 'nathan', name: 'Nathan', pass: 'secret12', key: KEY })).j.token, L = (await call(env, '/auth/register', 'POST', { u: 'lea', name: 'Lea', pass: 'secret12', email: 'lea@ex.com' })).j.token;
const D = 864e5, t0 = new Date().setHours(10, 0, 0, 0) - 60 * D, set = (kg, r) => ({ kg, r });
const gym = (id, at, name, kg, ex = 'bench') => ({ id, start: at, end: at + 36e5, name, ex: [{ id: ex, n: ex, sets: [set(kg, 8)] }], vol: kg * 8, prs: [] }), run = (id, at) => ({ id, kind: 'run', start: at, end: at + 18e5, name: 'Course', km: 5, sec: 1800, ex: [], vol: 0 });
const oldLog = [gym('a1', t0, 'Pecs', 60), gym('a2', t0 + D, 'Dos', 70, 'perso1'), { ...gym('a3', t0 + 2 * D, 'Pecs', 62), pub: { txt: 'x', ph: ['f'] } }, gym('a4', t0 + 3 * D, 'Pecs', 64), gym('a5', t0 + 4 * D, 'Jambes', 90), run('strava_9', t0 + 5 * D), run('strava_8', t0 + 6 * D), run('imp_hk_X', t0 + 7 * D)];
await call(oldEnv, '/state', 'PUT', { base: 0, data: { log: oldLog, lib: [{ id: 'perso1', n: 'Mon exercice' }, { id: 'inutile', n: 'z' }], program: [] } }, KEY);

let r = await call(env, '/solo/log', 'POST', null, T); ok("l'administrateur lit ses anciennes séances", r.s === 200 && r.j.log.length === 8 && r.j.lib.length === 2, r);
ok('personne d\'autre', (await call(env, '/solo/log', 'POST', null, L)).s === 403 && (await call(env, '/solo/log', 'POST')).s === 401);
ok('ancien serveur muet : erreur claire', (await call({ ...env, SOLO: undefined }, '/solo/log', 'POST', null, T)).s === 502);

/* ---------- une app : sync.js et solo.js, reliés au serveur ---------- */
function app(solo, S) {
  const cfg = JSON.stringify({ token: T, user: { u: 'nathan', name: 'Nathan', admin: true } }), store = new Map([['carnet-sync', cfg]]); let notifs = 0;
  const document = { addEventListener() { }, getElementById: () => null, body: { dataset: {} }, visibilityState: 'visible' };
  const w = { CARNET_APP: { platform: 'ios', native: 1, solo }, SOCIAL: { pullNotifs() { notifs++; } }, webkit: undefined };
  const lib = () => new Map([['bench', { id: 'bench' }], ...S.lib.map(e => [e.id, e])]);
  w.CARNET = { S: () => S, save: () => { w.SYNC?.track(S); return true; }, render() { }, refreshRec() { }, toast() { }, sheet() { w.asked = true; }, allEx: lib, media: { ready: async () => { }, tx: async f => { const q = {}; f({ getAll: () => { setTimeout(() => q.onsuccess?.()); q.result = []; return q; } }); return true; } } };
  const ctx = vm.createContext({ window: w, document, localStorage: { getItem: k => store.get(k) ?? null, setItem: (k, v) => store.set(k, v), removeItem: k => store.delete(k) }, navigator: { onLine: true }, location: { protocol: 'https:', search: '' }, addEventListener() { }, MutationObserver: class { observe() { } }, setTimeout: (f, n) => { const t = setTimeout(f, n); t.unref?.(); if (n === 1500 || n === 20000) w.delay = n; return t; }, clearTimeout, crypto, Response, Blob, URLSearchParams, console, Date, JSON,
    fetch: (u, o = {}) => W.fetch(new Request('https://x.dev' + u.replace(/^https:\/\/[^/]+/, ''), { method: o.method || 'GET', headers: { ...o.headers, 'CF-Connecting-IP': '3.3.3.3' }, body: o.body }), env, { waitUntil() {} }) });
  for (const f of ['sync.js', 'solo.js']) vm.runInContext(read(f), ctx);
  return { w, S, sync: () => w.SYNC.run(), save: () => w.CARNET.save(), notifs: () => notifs };
}
const fresh = o => ({ program: [], lib: [], set: {}, log: [], draft: null, ...o });
const braize = app(false, fresh({ log: [gym('new1', t0 + 20 * D, 'Pecs', 80), gym('b1', t0, 'Pecs', 60), gym('b4', t0 + 3 * D + 5 * 36e5, 'Pecs', 65), run('strava_9', t0 + 5 * D)], _ldel: ['a5'] }));
await braize.sync(); const solo = app(true, fresh({})); await solo.sync();
ok('premier lancement : Braize Solo reprend le compte sans rien demander', !solo.w.asked && solo.S.log.length === 4, solo.S.log.length);
solo.S.log.push(gym('s1', t0 + 21 * D, 'Dos', 50)); solo.save(); ok('une séance finie part tout de suite', solo.w.delay === 1500, solo.w.delay);
await solo.sync(); await braize.sync(); ok('séance faite en solo, retrouvée dans Braize', braize.S.log.some(l => l.id === 's1'));
braize.S.log.push(run('r2', t0 + 22 * D)); braize.save(); await braize.sync(); await solo.sync(); ok('sortie de Braize, retrouvée en solo', solo.S.log.some(l => l.id === 'r2'));
braize.S.draft = { id: 'd1', name: 'En cours', ex: [], cur: 0 }; braize.save(); await braize.sync(); await solo.sync();
ok('la séance en cours dans Braize ne démarre pas en solo', solo.S.draft === null);
solo.S.draft = { id: 'd2', name: 'Solo', ex: [], cur: 0 }; solo.S.set = { goal: 4 }; solo.save(); await solo.sync(); await braize.sync(); await solo.sync();
ok('chaque app garde la sienne', braize.S.draft?.id === 'd1' && solo.S.draft?.id === 'd2', [braize.S.draft, solo.S.draft]); ok('les réglages suivent', braize.S.set.goal === 4);
ok('Braize garde sa séance en cours sur le serveur', JSON.parse(B.m.get([...B.m.keys()].find(k => /state/.test(k) && k.includes('nathan')) || [...B.m.keys()].find(k => B.m.get(k).includes('"program"')))).data.draft?.id === 'd1');
{ const get = async () => (await call(env, '/state', 'GET', null, T)).j.rev, a = await get(); await solo.sync(); await braize.sync(); await solo.sync(); ok('rien ne change : aucun envoi inutile', await get() === a, [a, await get()]); }
braize.S.draft = null; braize.save(); await braize.sync(); await solo.sync(); ok('fin dans Braize : la séance en cours de la solo reste', solo.S.draft?.id === 'd2'); solo.S.draft = null;
ok('les nouveautés des amis restent à lire dans Braize', solo.notifs() === 0 && braize.notifs() > 0);

/* ---------- reprise ---------- */
let c = await solo.w.SOLO.call('solocheck'); const before = solo.S.log.length;
ok('compte de ce qui manque', c.add.n === 4 && c.add.gym === 2 && c.add.run === 2 && c.same === 2 && c.gone === 1 && c.doubt === 1, c);
ok('chercher n\'ajoute rien', solo.S.log.length === before);
let d = solo.w.SOLO.call('solotake', {}); ok('reprise sans les ressemblantes', d.done === 4 && solo.S.log.length === before + 4, d);
const a3 = solo.S.log.find(l => l.from === 'a3'); ok('masquée aux amis, sans photo publiée', a3.hide === true && !a3.pub); ok('sorties : même identifiant', solo.S.log.some(l => l.id === 'strava_8') && solo.S.log.some(l => l.id === 'imp_hk_X'));
ok('exercice perso repris, pas les autres', solo.S.lib.length === 1 && solo.S.lib[0].id === 'perso1', solo.S.lib); ok('ordre des dates', solo.S.log.every((l, i, a) => !i || a[i - 1].start <= l.start));
let twice = ''; try { solo.w.SOLO.call('solotake', {}); } catch (e) { twice = e.message; } ok('impossible de reprendre deux fois', /déjà/.test(twice));
await wait(50); await solo.sync(); await braize.sync(); ok('retrouvées dans Braize', braize.S.log.some(l => l.from === 'a2') && braize.S.lib.some(e => e.id === 'perso1'));
c = await solo.w.SOLO.call('solocheck'); ok('une nouvelle recherche ne trouve plus rien', c.add.n === 0 && c.done === 4, c);
solo.w.SOLO.call('soloundo'); await wait(50); await solo.sync(); await braize.sync(); ok('annulation, des deux côtés', !solo.S.log.some(l => l.from) && !braize.S.log.some(l => l.from) && braize.S.log.some(l => l.id === 's1'));
c = await solo.w.SOLO.call('solocheck'); ok('puis on peut recommencer', c.add.gym === 2 && c.add.run === 0 && c.done === 0, c); d = solo.w.SOLO.call('solotake', { doubt: true }); ok('avec les ressemblantes', d.done === 3, d);
ok("l'ancien serveur n'a jamais été modifié", oldWrites === 0 && JSON.parse([...A.m.values()].find(v => v.includes('"a1"'))).data.log.length === 8);

/* ---------- le reste ---------- */
for (const f of ['../index.html', '../sw.js', '../ios/project.yml']) ok('solo.js déclaré dans ' + f.slice(3), fs.readFileSync(new URL(f, import.meta.url), 'utf8').includes('solo.js'));
console.log(bad ? bad + ' échec(s)' : 'tout passe'); process.exit(bad ? 1 : 0);

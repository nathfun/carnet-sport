/* Séances envoyées vers Strava : exercices, format, un seul envoi, réservé à l'administrateur. node tests/strava.mjs
   Strava est simulé : aucun appel ne part vers le vrai service. */
import vm from 'node:vm'; import fs from 'node:fs';
let bad = 0; const ok = (n, c, x) => { if (!c) bad++; console.log((c ? '  ok  ' : '  NON ') + n + (c ? '' : ' → ' + JSON.stringify(x))); };
const read = f => fs.readFileSync(new URL('../' + f, import.meta.url), 'utf8');

/* ---------- le téléphone ---------- */
const T0 = Date.UTC(2026, 11, 20, 9, 0, 0);
const S = { lib: [{ id: 'c_1', n: 'Mon invention', m: 'Dos' }, { id: 'c_2', n: 'Sans muscle' }], set: {}, log: [] };
let net = async () => ({ ok: true, status: 200, json: async () => ({ ok: true, act: 77 }) }), calls = [], isAdmin = true;
const w = { SYNC: { on: () => true, cfg: () => ({ user: { u: 'nathan', admin: isAdmin } }), api: async (p, o) => { calls.push({ p, b: JSON.parse(o.body) }); return net(); } } };
const ctx = vm.createContext({ window: w, document: { addEventListener() { }, visibilityState: 'visible' }, addEventListener() { }, navigator: { onLine: true }, setTimeout, console });
vm.runInContext(read('library.js'), ctx); const LIB = w.LIBRARY, by = new Map(LIB.map(e => [e.id, e]));
w.CARNET = { S: () => S, metaOf: id => by.get(id) || S.lib.find(e => e.id === id) || {}, save() { } };
vm.runInContext(read('strava.js'), ctx); const A = w.STRAVA;

const KNOWN = new Set(read('tests/strava-exercices.txt').split(/\s+/).filter(Boolean));
const none = LIB.filter(e => !A.TYPE.has(e.id)).map(e => e.id), wrong = [...A.TYPE].filter(([, t]) => !KNOWN.has(t)), ghost = [...A.TYPE.keys()].filter(id => !by.has(id));
ok(`les ${LIB.length} exercices de l'app ont un nom chez Strava`, !none.length, none); ok('chaque nom existe dans le catalogue de Strava', !wrong.length, wrong); ok('aucun exercice inconnu dans la liste', !ghost.length, ghost);
ok('exercice inventé : nom général de son muscle', A.typeOf('c_1') === 'ROW_GENERIC' && A.typeOf('c_2') === 'TOTAL_BODY_GENERIC' && KNOWN.has('ROW_GENERIC') && KNOWN.has('TOTAL_BODY_GENERIC'));
ok('les noms généraux existent aussi', ['Pecs', 'Dos', 'Épaules', 'Biceps', 'Triceps', 'Quadriceps', 'Ischios', 'Fessiers', 'Mollets', 'Abdos', 'Avant-bras', 'Cardio', 'Mobilité'].every(m => { S.lib.push({ id: 'z', n: 'z', m }); const t = A.typeOf('z'); S.lib.pop(); return KNOWN.has(t); }));

const l = { id: 's1', name: 'Haut du corps', start: T0, end: T0 + 54 * 6e4, prs: ['Développé couché barre'], ex: [
  { id: 'bench', n: 'Développé couché barre', sets: [{ kg: 40, r: 10, t: 'e', at: T0 + 6e4 }, { kg: 82.5, r: 8, at: T0 + 2e5 }, { kg: '80,5', r: 6, t: 'd', d: [{ kg: 60, r: 5 }] }] },
  { id: 'planche', n: 'Planche (secondes)', sets: [{ kg: 0, r: 45 }] }, { id: 'rameur', n: 'Rameur', sets: [{ kg: 0, r: 10 }] }, { id: 'tract', n: 'Tractions', sets: [{ kg: 0, r: 9 }, { kg: 0, r: 0 }] }] };
const b = A.build(l), s = b.sets;
ok('début, durée et version', b.start_time === '2026-12-20T09:00:00Z' && b.elapsed_time === 3240 && b.version === '1.0' && Number.isInteger(b.utc_offset), b);
ok('toutes les séries partent, dégressives comprises', s.length === 7, s); ok('charge, répétitions et heure', s[1].weight === 82.5 && s[1].repetitions === 8 && s[1].start_time === '2026-12-20T09:03:20Z' && s[2].weight === 80.5 && !s[2].start_time && s[3].weight === 60, s);
ok('secondes et minutes en durée, pas en répétitions', s[4].duration === 45 && !('repetitions' in s[4]) && s[5].duration === 600, s); ok('poids du corps : pas de charge à zéro, série vide ignorée', !('weight' in s[6]) && s[6].repetitions === 9);
const t = A.text(l); ok('le texte garde nos vrais noms', t.includes('Développé couché barre : 82,5 kg × 8') && t.includes('Record : ') && t.includes('45 s') && t.includes('10 min') && t.endsWith('Braize'), t);

S.log.push(l, { id: 'r1', kind: 'run', start: T0, ex: [] });
ok('sans accord, rien ne part tout seul', (await A.retry()) === 0 && !calls.length);
A.call('stravaauto', { on: true }); l.start = Date.now() - 36e5; l.end = Date.now() - 1000; ok('les séances d\'avant l\'accord ne partent pas toutes seules', (await A.retry()) === 0 && !calls.length);
l.end = Date.now() + 1000; net = async () => { throw new Error('réseau'); }; await A.retry(); ok('réseau coupé : la séance attend', !l.strava && !l.stravaErr && calls.length === 1);
net = async () => ({ ok: true, status: 202, json: async () => ({ wait: true }) }); const wt = await A.call('stravasend', { id: 's1' }); ok('Strava prépare encore : ni envoyée, ni en erreur', !l.strava && !l.stravaErr && wt.wait === true, wt);
net = async () => ({ ok: true, status: 200, json: async () => ({ ok: true, act: 77 }) }); const [x, y] = await Promise.all([A.call('stravasend', { id: 's1' }), A.call('stravasend', { id: 's1' })]); ok('deux touchers, un seul envoi', calls.length === 3 && x.sent && y.sent && l.strava.act === 77, calls.length);
await A.retry(); ok('déjà envoyée : plus rien ne part', calls.length === 3); ok('une course ne part pas', A.call('strava', { id: 'r1' }).on === false);
let asked; w.SYNC.post = async (p, b) => { asked = { p, b }; return { url: 'https://www.strava.com/oauth/authorize?x' }; }; w.SYNC.get = async () => ({ connected: true, write: true });
const lk = await A.call('stravalien', { write: true }), et = await A.call('stravaetat'); ok('autorisation : adresse demandée avec le droit de publier', asked.p === '/strava/link' && asked.b.write === true && lk.url.includes('strava.com')); ok('état : accord reçu et dernière séance de muscu, pas la course', et.write === true && et.last.id === 's1', et);
ok('lire l\'état ne relance pas de synchro', !A.writes('stravaetat') && !A.writes('stravalien') && A.writes('stravasend') && A.writes('stravaauto'));
isAdmin = false; let no = ''; try { A.call('stravaauto', { on: true }); } catch (e) { no = e.message; } ok('un autre compte ne voit rien et ne peut rien', A.call('strava', { id: 's1' }).on === false && no.includes('administrateur')); isAdmin = true;

/* ---------- les serveurs : Proches, puis l'app solo, puis Strava simulé ---------- */
const { default: W } = await import('../worker/index.js');
// Le serveur solo vit sur main avec son propre code : OLD=/chemin/index.js l'essaie à la place.
const { default: V } = process.env.OLD ? await import(process.env.OLD) : { default: W };
const box = () => { const m = new Map(); return { m, KV: { async get(k, t) { const v = m.get(k); return v == null ? null : t === 'json' ? JSON.parse(v) : v; }, async getWithMetadata(k) { return { value: m.get(k) ?? null }; }, async put(k, v) { m.set(k, v); }, async delete(k) { m.delete(k); }, async list({ prefix = '' } = {}) { return { keys: [...m.keys()].filter(k => k.startsWith(prefix)).map(name => ({ name })), list_complete: true }; } } }; };
const KEY = 'k'.repeat(24), P = box(), O = box(), soloEnv = { KV: O.KV, SYNC_KEY: KEY, STRAVA_CLIENT_ID: '1', STRAVA_CLIENT_SECRET: 'x', STRAVA_PAUSE: '0' };
const env = { KV: P.KV, SYNC_KEY: KEY, PROCHES: '1', SOLO: { fetch: (u, o) => V.fetch(new Request(u, o), soloEnv, { waitUntil() { } }) } };
const call = async (e, p, m = 'GET', body, t, host = 'https://carnet-sport-sync-proches.exemple.workers.dev') => { const r = await (e === soloEnv ? V : W).fetch(new Request(host + p, { method: m, headers: { 'Content-Type': 'application/json', 'CF-Connecting-IP': '3.3.3.3', ...(t ? { Authorization: 'Bearer ' + t } : {}) }, body: body ? JSON.stringify(body) : undefined }), e, { waitUntil() { } }); return { s: r.status, j: await r.json().catch(() => ({})) }; };
const N = (await call(env, '/auth/claim', 'POST', { u: 'nathan', name: 'Nathan', pass: 'secret12', key: KEY })).j.token, L = (await call(env, '/auth/register', 'POST', { u: 'lea', name: 'Lea', pass: 'secret12', email: 'lea@ex.com' })).j.token;
const body = { id: 's1', name: l.name, description: t, data: b };
let up = [], polls = 0, answer = () => ({ id: 5, id_str: '5', activity_id: null, error: null }), done = () => ({ id: 5, activity_id: polls > 1 ? 990 : null, error: null });
const real = globalThis.fetch; globalThis.fetch = async (u, o = {}) => { u = String(u); if (!u.startsWith('https://www.strava.com')) throw new Error('appel imprévu : ' + u); const J = (x, s = 200) => new Response(JSON.stringify(x), { status: s });
  if (u.endsWith('/uploads') && o.method === 'POST') { up.push({ f: Object.fromEntries([...o.body.entries()].filter(([k]) => k !== 'file')), file: JSON.parse(await o.body.get('file').text()), auth: o.headers.Authorization }); const a = answer(); return a.http ? J({}, a.http) : J(a, 201); }
  if (u.includes('/uploads/')) { polls++; return J(done()); } return J({}, 404); };
const token = scope => O.m.set('strava', JSON.stringify({ access_token: 'jeton', refresh_token: 'r', expires_at: Date.now() / 1000 + 9999, athlete_id: 1, name: 'N', scope }));
token('read,activity:read_all'); let r = await call(env, '/strava/push', 'POST', body, N); ok('sans la nouvelle autorisation : demandée clairement', r.s === 403 && r.j.auth === true && !up.length, r);
r = await call(env, '/strava/status', 'GET', null, N); ok('statut : lecture seule', r.j.connected && r.j.write === false && r.j.up === true, r);
r = await call(env, '/strava/link', 'POST', { write: true }, N); const q = new URL(r.j.url).searchParams; ok('le lien demande le droit de publier, avec la vraie adresse de retour', q.get('scope').includes('activity:write') && q.get('scope').includes('activity:read_all') && q.get('redirect_uri') === 'https://carnet-sport-sync.exemple.workers.dev/strava/callback', r);
r = await call(soloEnv, '/strava/link', 'POST', { origin: 'https://pirate.workers.dev' }, KEY, 'https://carnet-sport-sync.exemple.workers.dev'); ok('une autre adresse de retour est ignorée', new URL(r.j.url).searchParams.get('redirect_uri').startsWith('https://carnet-sport-sync.exemple.'), r);
token('read,activity:read_all,activity:write');
ok('personne d\'autre ne peut envoyer', (await call(env, '/strava/push', 'POST', body, L)).s === 403 && (await call(env, '/strava/push', 'POST', body)).s === 401 && (await call(env, '/strava/link', 'POST', { write: true }, L)).s === 403 && !up.length); r = await call(env, '/strava/status', 'GET', null, L); ok('les autres ne voient pas Strava', !r.j.connected && !r.j.configured, r);
r = await call(env, '/strava/push', 'POST', body, N); ok('envoyée, et le numéro de l\'activité revient', r.s === 200 && r.j.act === 990 && up.length === 1, r); ok('muscu, nom, texte et séries complètes', up[0].f.sport_type === 'WeightTraining' && up[0].f.data_type === 'json' && up[0].f.external_id === 'braize_s1' && up[0].f.name === 'Haut du corps' && up[0].file.sets.length === 7 && up[0].auth === 'Bearer jeton', up[0]);
r = await call(env, '/strava/push', 'POST', body, N); ok('la même séance n\'est jamais renvoyée', r.j.act === 990 && up.length === 1, r); ok('rien de Strava sur le serveur des amis', ![...P.m.keys()].some(k => /strava|sup:/.test(k)));
done = () => ({ id: 5, activity_id: null, error: null }); r = await call(env, '/strava/push', 'POST', { ...body, id: 's2' }, N); const n0 = up.length; ok('trop long : à redemander', r.s === 202 && r.j.wait, r); done = () => ({ id: 5, activity_id: 991 }); r = await call(env, '/strava/push', 'POST', { ...body, id: 's2' }, N); ok('puis retrouvée sans second envoi', r.j.act === 991 && up.length === n0, r);
done = () => ({ error: "braize_s3.json duplicate of <a href='/activities/555'>x</a>" }); r = await call(env, '/strava/push', 'POST', { ...body, id: 's3' }, N); ok('déjà chez Strava : reconnue', r.s === 200 && r.j.act === 555, r);
done = () => ({ error: 'There was an error processing your activity.' }); r = await call(env, '/strava/push', 'POST', { ...body, id: 's4' }, N); ok('refus de Strava : dit clairement', r.s === 400 && r.j.error, r);
answer = () => ({ http: 429 }); r = await call(env, '/strava/push', 'POST', { ...body, id: 's5' }, N); ok('trop de demandes : dit clairement', r.s === 502 && /quart/.test(r.j.error), r); answer = () => ({ http: 401 }); r = await call(env, '/strava/push', 'POST', { ...body, id: 's6' }, N); ok('accès retiré chez Strava : nouvelle autorisation', r.j.auth === true, r);
ok('séance illisible refusée', (await call(env, '/strava/push', 'POST', { id: 's7', data: {} }, N)).s === 400);
const old = { ...env, SOLO: { fetch: async u => String(u).includes('/strava/status') ? new Response(JSON.stringify({ connected: true })) : new Response('{}', { status: 404 }) } }; r = await call(old, '/strava/push', 'POST', body, N); ok('serveur Strava pas encore à jour : erreur claire', r.s === 503, r); ok('et pas de lien cassé', (await call(old, '/strava/link', 'POST', { write: true }, N)).s === 503);
globalThis.fetch = real; console.log(bad ? bad + ' échec(s)' : 'tout passe'); process.exit(bad ? 1 : 0);

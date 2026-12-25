/* Tests du site : le vrai relais (site/worker.js) devant le vrai serveur. node tests/site.mjs
   PORT=8130 node tests/site.mjs garde le site ouvert sur http://localhost:8130, avec un compte d'essai. */
import { readFileSync, existsSync } from 'node:fs';
import http from 'node:http';
const store = new Map(); let bad = 0; const ok = (n, c, x) => { if (!c) bad++; console.log((c ? '  ok  ' : '  NON ') + n + (c ? '' : ' → ' + JSON.stringify(x))); };
const { default: SERVEUR } = await import('../worker/index.js'), { default: SITE } = await import('../site/worker.js');
const KV = { async get(k, t) { const v = store.get(k); return v == null ? null : t === 'json' ? JSON.parse(v) : v; }, async getWithMetadata(k) { return { value: store.get(k) ?? null }; }, async put(k, v) { store.set(k, v); }, async delete(k) { store.delete(k); }, async list({ prefix = '' } = {}) { return { keys: [...store.keys()].filter(k => k.startsWith(prefix)).map(name => ({ name })), list_complete: true }; } };
const b64 = x => Buffer.from(x).toString('base64url'), PORT = +process.env.PORT || 0, O = PORT ? 'http://localhost:' + PORT : 'https://site.dev';
let google = {}; const vrai = globalThis.fetch;
globalThis.fetch = async (u, o) => String(u).includes('oauth2.googleapis.com') ? Response.json({ id_token: 'x.' + b64(JSON.stringify(google)) + '.x' }) : PORT ? new Response('{}') : vrai(u, o);
const env = { KV, DEV: '1', SYNC_KEY: 'k'.repeat(24), GOOGLE_CLIENT_ID: 'gid', GOOGLE_CLIENT_SECRET: 'y', SITE: O }, ctx = { waitUntil() { } };
const senv = { API_URL: 'https://api.dev', API: { fetch: r => SERVEUR.fetch(r, env, ctx) } };
const site = (p, { m = 'GET', b, co = '', origine = O } = {}) => SITE.fetch(new Request(O + p, { method: m, redirect: 'manual', headers: { Origin: origine, Cookie: co, 'CF-Connecting-IP': '3.3.3.3' }, body: b ? JSON.stringify(b) : undefined }), senv);
const cookie = r => r.headers.getSetCookie().map(c => c.split(';')[0]).join('; ');
const direct = (p, m, b, t) => SERVEUR.fetch(new Request('https://api.dev' + p, { method: m, headers: { 'Content-Type': 'application/json', 'CF-Connecting-IP': '4.4.4.4', ...(t ? { Authorization: 'Bearer ' + t } : {}) }, body: b ? JSON.stringify(b) : undefined, redirect: 'manual' }), env, ctx);
store.set('meta:admin', 'chef');
const T = (await (await direct('/auth/register', 'POST', { u: 'camille.d', name: 'Camille', pass: 'motdepasse1', email: 'camille@exemple.fr' })).json()).token;

if (!PORT) {
  let r = await site('/api/auth/login', { m: 'POST', b: { u: 'camille.d', pass: 'faux' } }); ok('mauvais mot de passe', r.status === 401 && !cookie(r));
  r = await site('/api/auth/login', { m: 'POST', b: { u: 'camille.d', pass: 'motdepasse1' } }); let j = await r.json(), C = cookie(r), S = r.headers.getSetCookie()[0];
  ok('connexion, et la clé n\'est pas donnée à la page', r.status === 200 && j.user.u === 'camille.d' && !JSON.stringify(j).includes('token') && C.startsWith('__Host-braize=') && !/[0-9a-f]{64}/.test(JSON.stringify(j)), j);
  ok('cookie illisible par JavaScript et fermé aux autres sites', /HttpOnly/.test(S) && /Secure/.test(S) && /SameSite=Strict/.test(S), S);
  ok('mon compte', (await (await site('/api/me', { co: C })).json()).name === 'Camille'); ok('sans cookie : refusé', (await site('/api/me')).status === 401);
  ok('autre site : refusé', (await site('/api/state', { m: 'PUT', co: C, b: { base: 0, data: {} }, origine: 'https://mechant.com' })).status === 403); ok('autre site : déconnexion refusée', (await site('/api/auth/logout', { m: 'POST', co: C, origine: 'https://mechant.com' })).status === 403);
  ok('données écrites', (await (await site('/api/state', { m: 'PUT', co: C, b: { base: 0, data: { log: [] } } })).json()).rev === 1); ok('conflit signalé', (await site('/api/state', { m: 'PUT', co: C, b: { base: 0, data: { log: [] } } })).status === 409);
  for (const [m, p] of [['GET', '/api/admin/users'], ['POST', '/api/me/delete'], ['POST', '/api/auth/register'], ['POST', '/api/auth/web'], ['GET', '/api/strava/status'], ['POST', '/api/coach/chat']]) ok('route fermée : ' + p, (await site(p, { m, co: C, b: m === 'POST' ? {} : undefined })).status === 404);
  r = await site('/api/auth/logout', { m: 'POST', co: C, b: {} }); ok('déconnexion : cookie effacé et session fermée', /Max-Age=0/.test(r.headers.getSetCookie()[0]) && (await site('/api/me', { co: C })).status === 401);
  /* Google */
  const goog = async (info, casse) => { google = { aud: 'gid', iss: 'https://accounts.google.com', exp: Date.now() / 1000 + 600, email_verified: true, ...info }; const d = await site('/api/google'), g = cookie(d), l = new URL(d.headers.get('Location')); const v = await direct('/auth/google/callback?code=c&state=' + l.searchParams.get('state'), 'GET'), q = v.headers.get('Location'); return { l, q, g, r: q.startsWith(O) ? await site(q.slice(O.length), { co: casse ? '__Host-braize-g=' + 'a'.repeat(64) : g }) : null }; };
  let g = await goog({ sub: 'G9', email: 'inconnu@exemple.fr' }); ok('Google inconnu : renvoyé vers l\'app', g.r.headers.get('Location') === '/?e=pseudo#connexion' && !g.r.headers.getSetCookie().some(c => c.startsWith('__Host-braize=')), g.q);
  g = await goog({ sub: 'G1', email: 'camille@exemple.fr' }); ok('Google, adresse déjà prise : mot de passe demandé', g.r.headers.get('Location') === '/?e=pass#connexion', g.q);
  const u = JSON.parse(store.get('u:camille.d')); u.google = { sub: 'G1', email: 'camille@exemple.fr' }; store.set('u:camille.d', JSON.stringify(u)); store.set('g:G1', 'camille.d'); for (const k of ['google:G1', 'gg:G1', 'go:G1']) store.set(k, 'camille.d');
  g = await goog({ sub: 'G1', email: 'camille@exemple.fr' }); ok('Google relié : connecté', g.r.headers.get('Location') === '/?co=1#espace' && (await site('/api/me', { co: cookie(g.r).split('; ').find(c => c.startsWith('__Host-braize=')) })).status === 200, [g.q.replace(/[0-9a-f]{64}/, '…'), g.r.headers.get('Location')]);
  ok('pas de clé dans l\'adresse', !g.q.includes('token')); ok('le code ne sert qu\'une fois', (await site(g.q.slice(O.length), { co: g.g })).headers.get('Location') === '/?e=google#connexion');
  g = await goog({ sub: 'G1', email: 'camille@exemple.fr' }, true); ok('code volé, autre navigateur : refusé', g.r.headers.get('Location') === '/?e=google#connexion');
  const st = new URL((await direct('/auth/google/start', 'GET')).headers.get('Location')).searchParams.get('state'); ok('l\'app garde son propre retour', (await direct('/auth/google/callback?code=c&state=' + st, 'GET')).headers.get('Location').startsWith('antares://auth?token='));
  delete env.SITE; const s2 = new URL((await direct('/auth/google/start?web=' + 'a'.repeat(64), 'GET')).headers.get('Location')).searchParams.get('state'); ok('sans SITE (Proches) : rien ne change', (await direct('/auth/google/callback?code=c&state=' + s2, 'GET')).headers.get('Location').startsWith('antares://'));
  const h = readFileSync(new URL('../site/public/index.html', import.meta.url), 'utf8'); ok('la page en ligne ouvre les vrais comptes et reste cachée', h.includes('data-site="1"') && h.includes('noindex') && !/<script>|on(click|submit|load)=/.test(h));
  console.log(bad ? bad + ' échec(s)' : 'tout passe'); process.exit(bad ? 1 : 0);
}

/* ---- site ouvert dans un navigateur ---- */
const J = 864e5, now = Date.now(), X = (id, n, k = 40) => ({ id, n, sets: 3, reps: '8-10', rest: 90, q: n + ' technique', garde: 'x' });
const program = [{ id: 'pecsA', name: 'Pecs A', sub: 'Force', ex: [X('mchest', 'Chest press assis (machine)'), X('mlat', 'Élévations latérales (machine)')] }, { id: 'dosA', name: 'Dos A', sub: '', ex: [X('mrow', 'Rowing machine poitrine appuyée'), X('perso1', 'Mon exercice maison')] }, { id: 'prday', name: 'Séance PR', kind: 'pr', ex: [X('mchest', 'Chest press assis (machine)')] }];
const log = []; for (let w = 11; w >= 0; w--) log.push({ id: 'a' + w, sid: 'pecsA', name: 'Pecs A', start: now - w * 7 * J - 20 * 36e5, end: now - w * 7 * J - 19 * 36e5, vol: 2400, prs: [], ex: [{ id: 'mchest', n: 'Chest press assis (machine)', sets: [{ kg: 30, r: 10, t: 'e' }, { kg: 50 + (11 - w) * 2.5, r: 8 }, { kg: 50, r: 9 }] }, { id: 'mlat', n: 'Élévations latérales (machine)', sets: [{ kg: 20, r: 12 }] }] }, { id: 'r' + w, kind: 'run', name: 'Course', start: now - w * 7 * J - 60 * 36e5, end: now - w * 7 * J - 59 * 36e5, km: 8.2, sec: 2600, ex: [], vol: 0 });
if (!process.env.VIDE) store.set('st:camille.d', JSON.stringify({ rev: 7, at: now, data: { progV: 2, program, lib: [{ id: 'perso1', n: 'Mon exercice maison', m: 'Dos' }], log: log.sort((a, b) => a.start - b.start), draft: { id: 'en-cours' }, inconnu: { a: 1 }, set: { goal: 1, exRest: 120, sports: ['gym', 'run'], fcmax: 192, rem: { app: 'solo', before: true } }, body: { h: 180, birth: 2004, weights: [{ t: now, kg: 72 }] }, plans: [{ id: 'p1', kind: 'muscu', sid: 'pecsA', name: '', days: [1, 4], repeat: 'week', moment: 'soir', from: 0 }, { id: 'p2', kind: 'run', sid: '', name: 'Footing', days: [3], repeat: 'week', moment: 'soir', from: 0 }], _mt: { program: 5, plans: 5, set: 5, log: 5 } } }));
const TY = { html: 'text/html; charset=utf-8', js: 'text/javascript', jpg: 'image/jpeg' }, D = new URL('../site/public', import.meta.url).pathname, H = Object.fromEntries(readFileSync(D + '/_headers', 'utf8').split('\n').slice(1).filter(l => l.includes(':')).map(l => [l.slice(0, l.indexOf(':')).trim(), l.slice(l.indexOf(':') + 1).trim()]));
http.createServer(async (q, s) => {
  const p = q.url.split('?')[0];
  if (p === '/_etat') { if (q.method === 'POST') { const c = JSON.parse(store.get('st:camille.d')); c.rev++; c.data.log.push({ id: 'iphone', name: 'Depuis l’iPhone', start: now, end: now, ex: [], vol: 0 }); store.set('st:camille.d', JSON.stringify(c)); } return s.end(store.get('st:camille.d') || 'null'); }
  if (p.startsWith('/api/')) { const b = []; for await (const c of q) b.push(c); const r = await SITE.fetch(new Request(O + q.url, { method: q.method, headers: { ...q.headers, 'CF-Connecting-IP': '5.5.5.5' }, body: b.length ? Buffer.concat(b) : undefined }), senv); s.writeHead(r.status, [...r.headers].filter(x => x[0] !== 'set-cookie').flat().concat(r.headers.getSetCookie().flatMap(c => ['Set-Cookie', c]))); return s.end(Buffer.from(await r.arrayBuffer())); }
  const f = D + (p === '/' ? '/index.html' : p); if (!existsSync(f)) { s.writeHead(404); return s.end(); } s.writeHead(200, { ...H, 'Content-Type': TY[f.split('.').pop()] || 'text/plain' }); s.end(readFileSync(f));
}).listen(PORT, () => console.log('ouvert sur ' + O));

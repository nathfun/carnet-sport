/* Connexion, limites et droits du serveur : node tests/securite.mjs (D1=1 : avec la base des comptes) */
const { default: W, Limiter } = await import('../worker/index.js'), { netOf } = await import('../worker/limit.js');
let bad = 0; const ok = (n, c, x) => { if (!c) bad++; console.log((c ? '  ok  ' : '  NON ') + n + (c ? '' : ' → ' + JSON.stringify(x))); };
const sha = async t => Buffer.from(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(t))).toString('hex'), b64 = x => Buffer.from(x).toString('base64url');
const pause = () => new Promise(r => setTimeout(r, 1));
/* KV lent et compteurs traités un par un, comme chez Cloudflare. */
const store = new Map(); let writes = 0;
const KV = { async get(k, t) { await pause(); const v = store.get(k); return v == null ? null : t === 'json' ? JSON.parse(v) : v; }, async getWithMetadata(k) { return { value: store.get(k) ?? null }; }, async put(k, v) { writes++; store.set(k, v); }, async delete(k) { store.delete(k); }, async list({ prefix }) { return { keys: [...store.keys()].filter(k => k.startsWith(prefix)).sort().map(name => ({ name })), list_complete: true }; } };
const objs = new Map(), LIMIT = { idFromName: n => n, get(n) { if (!objs.has(n)) { const m = new Map(), s = { async get(k) { await pause(); return m.get(k); }, async put(k, v) { m.set(k, v); }, async delete(k) { m.delete(k); }, async deleteAll() { m.clear(); }, async setAlarm() { } }; objs.set(n, { o: new Limiter({ storage: s }), q: Promise.resolve() }); } const x = objs.get(n); return { fetch: (u, i) => x.q = x.q.then(() => x.o.fetch(new Request(u, i))) }; } };
let google = {}, mails = []; const lien = () => mails.at(-1).html.match(/\?t=([0-9a-f]{64})/)[1];
globalThis.fetch = async (u, o) => { u = String(u); if (u.includes('api.resend.com')) { mails.push(JSON.parse(o.body)); return new Response('{}'); } if (u.includes('oauth2.googleapis.com')) return Response.json({ id_token: 'x.' + b64(JSON.stringify(google)) + '.x' }); return new Response('{}'); };
const SK = 'k'.repeat(24), DK = 'd'.repeat(64), env = { KV, LIMIT, PROCHES: '1', COACH_OPEN: '1', DEPLOY_KEY: DK, SECOURS: 's'.repeat(40), MAIL_DEPUIS: '2020-01-01', RESEND_KEY: 'x', GOOGLE_CLIENT_ID: 'gid', GOOGLE_CLIENT_SECRET: 'y', SITE: 'https://site.dev', ANTHROPIC_API_KEY: 'x', COACH: { idFromName: n => n, get: () => ({ fetch: async () => new Response('{"tier":0,"left":-1}') }) } };
if (process.env.D1) env.DB = (await import('./d1.mjs')).fakeD1({ ready: true });
let ip = '1.1.1.1', wait = [];
const raw = (p, m = 'GET', b, t, h = {}) => W.fetch(new Request('https://x.dev' + p, { method: m, headers: { 'CF-Connecting-IP': ip, ...(b instanceof URLSearchParams ? {} : { 'Content-Type': 'application/json' }), ...(t ? { Authorization: 'Bearer ' + t } : {}), ...h }, body: b instanceof URLSearchParams ? b : b ? JSON.stringify(b) : undefined, redirect: 'manual' }), env, { waitUntil: p => wait.push(p) });
const call = async (...a) => { const r = await raw(...a), t = await r.text(); await Promise.all(wait); wait = []; let j = null; try { j = JSON.parse(t); } catch (_) { } return { s: r.status, j, t }; };
const reg = (u, email = u + '@ex.com') => call('/auth/register', 'POST', { u, name: u, pass: 'secret12', email });
const A = (await call('/auth/claim', 'POST', { u: 'nathan', name: 'N', pass: 'secret12', key: DK })).j.token; ok('compte administrateur créé avec la clé du serveur', !!A);

/* clé des déploiements */
ok('la clé des déploiements n\'ouvre aucun compte', (await call('/me', 'GET', null, DK)).s === 403 && (await call('/state', 'GET', null, DK)).s === 403 && (await call('/admin/users', 'GET', null, DK)).s === 403 && (await call('/admin/reset', 'POST', { u: 'nathan', pass: 'pirate123' }, DK)).s === 403);
let r = await call('/admin/accounts', 'GET', null, DK); ok('elle ne donne que des nombres', r.s === 200 && r.j.total === 1 && r.j.page === 1 && !r.j.users, r); ok('contrôles du déploiement', (await call('/admin/coach-check', 'GET', null, DK)).j.ready === true && (await call('/admin/strava-check', 'GET', null, DK)).j.connected === false);
ok('l\'ancienne clé commune ne vaut plus rien', (await call('/me', 'GET', null, SK)).s === 401);
ok('secours : mauvaise clé refusée', (await call('/auth/secours', 'POST', { key: 'x'.repeat(40), pass: 'nouveau12' })).s === 404); ok('secours : mot de passe administrateur changé', (await call('/auth/secours', 'POST', { key: env.SECOURS, pass: 'nouveau12' })).s === 200 && (await call('/auth/login', 'POST', { u: 'nathan', pass: 'nouveau12' })).s === 200 && (await call('/me', 'GET', null, A)).s === 401);
delete env.SECOURS; ok('secours fermé sans le secret', (await call('/auth/secours', 'POST', { key: 'undefined', pass: 'nouveau12' })).s === 404);

/* inscription et adresse */
r = await reg('lea'); const L = r.j.token; ok('inscription : adresse à confirmer, lien envoyé', r.j.user.mailok === false && mails.at(-1).to[0] === 'lea@ex.com' && mails.at(-1).html.includes('https://site.dev/api/auth/mail?t='), r.j);
r = await call('/coach/status', 'GET', null, L); ok('Braizy attend l\'adresse confirmée', r.j.mail === false); r = await call('/coach/chat', 'POST', {}, L); ok('et refuse sans elle', r.s === 403 && r.j.why === 'mail', r);
env.MAIL_DEPUIS = '2999-01-01'; ok('comptes d\'avant la règle : Braizy reste ouvert', (await call('/coach/status', 'GET', null, L)).j.mail === true); env.MAIL_DEPUIS = '2020-01-01';
let t = lien(); r = await call('/auth/mail?t=' + t); ok('ouvrir le lien ne confirme rien tout seul', r.t.includes('<button') && (await call('/me', 'GET', null, L)).j.mailok === false);
await call('/auth/mail', 'POST', new URLSearchParams({ t })); ok('le bouton confirme', (await call('/me', 'GET', null, L)).j.mailok === true && (await call('/coach/status', 'GET', null, L)).j.mail === true); ok('lien utilisable une fois', (await call('/auth/mail?t=' + t)).t.includes('Lien expiré'));
ok('déjà confirmée : pas de nouvel e-mail', (await call('/me/mail', 'POST', {}, L)).j.mailok === true);
let n = mails.length; ok('changer d\'adresse sans mot de passe : refusé', (await call('/me', 'POST', { email: 'pirate@ex.com' }, L)).s === 403 && (await call('/me', 'POST', { email: 'pirate@ex.com', old: 'faux' }, L)).s === 403 && mails.length === n);
r = await call('/me', 'POST', { email: 'lea2@ex.com', old: 'secret12' }, L); ok('avec : lien envoyé, rien ne change encore', r.j.sent === 'lea2@ex.com' && r.j.email === 'lea@ex.com' && mails.at(-1).to[0] === 'lea2@ex.com', r);
t = lien(); await call('/me', 'POST', { pass: 'secret34', old: 'secret12' }, L); ok('mot de passe changé depuis : le lien ne vaut plus rien', (await call('/auth/mail?t=' + t)).t.includes('Lien expiré'));
await call('/me', 'POST', { email: 'lea2@ex.com', old: 'secret34' }, L); await call('/auth/mail', 'POST', new URLSearchParams({ t: lien() })); r = await call('/me', 'GET', null, L); ok('adresse changée et confirmée, l\'ancienne est prévenue', r.j.email === 'lea2@ex.com' && r.j.mailok && mails.at(-1).to[0] === 'lea@ex.com', r.j);

/* compte créé par un autre avec mon adresse, puis relié à son Google */
ip = '1.1.1.2'; await reg('piege', 'victime@ex.com');
const goog = async (info, q = '') => { google = { aud: 'gid', iss: 'https://accounts.google.com', exp: Date.now() / 1000 + 600, email_verified: true, ...info }; const st = new URL((await raw('/auth/google/start' + q)).headers.get('Location')).searchParams.get('state'); return Object.fromEntries(new URL((await raw('/auth/google/callback?code=c&state=' + st)).headers.get('Location')).searchParams); };
{ const u = JSON.parse(store.get('u:piege')), { saveAccount } = await import('../worker/accounts.js'); await saveAccount(env, { ...u, google: { sub: 'PIRATE', email: 'pirate@ex.com' } }, { was: u }); }
ok('le Google du pirate ouvre ce compte', !!(await goog({ sub: 'PIRATE', email: 'pirate@ex.com' })).token);
await call('/auth/forgot', 'POST', { email: 'victime@ex.com' }); await call('/auth/reset', 'POST', new URLSearchParams({ t: lien(), pass: 'amoi1234', pass2: 'amoi1234' }));
ok('après « mot de passe oublié », il ne l\'ouvre plus', (await goog({ sub: 'PIRATE', email: 'pirate@ex.com' })).token === undefined && (await call('/auth/login', 'POST', { u: 'piege', pass: 'amoi1234' })).j.user.mailok === true);

/* connexion Google de l'app */
const secret = 'a1'.repeat(32), emp = await sha(secret); await reg('tom'); { const u = JSON.parse(store.get('u:tom')), { saveAccount } = await import('../worker/accounts.js'); await saveAccount(env, { ...u, google: { sub: 'G1', email: 'tom@ex.com' } }, { was: u }); }
let g = await goog({ sub: 'G1', email: 'tom@ex.com' }, '?app=' + emp); ok('l\'adresse de retour ne contient qu\'un code', Object.keys(g).join() === 'c', g);
ok('code sans le secret : refusé, et brûlé', (await call('/auth/web', 'POST', { c: g.c, n: 'autre' })).s === 403 && (await call('/auth/web', 'POST', { c: g.c, n: secret })).s === 410);
g = await goog({ sub: 'G1', email: 'tom@ex.com' }, '?app=' + emp); r = await call('/auth/web', 'POST', { c: g.c, n: secret }); ok('code avec le secret : connecté', (await call('/me', 'GET', null, r.j.token)).j.u === 'tom', r);
g = await goog({ sub: 'G9', email: 'neuve@ex.com', given_name: 'Zoé' }, '?app=' + emp); r = await call('/auth/web', 'POST', { c: g.c, n: secret }); ok('nouvelle personne : pseudo demandé', r.j.need === 'pseudo' && r.j.name === 'Zoé' && !!r.j.ticket, r);
ok('app déjà installée : marche encore', !!(await goog({ sub: 'G1', email: 'tom@ex.com' })).token);
const w0 = writes; await Promise.all(Array.from({ length: 200 }, () => raw('/auth/google/start'))); ok('200 ouvertures de la page Google : aucun enregistrement', writes === w0, writes - w0);
const st = new URL((await raw('/auth/google/start?app=' + emp)).headers.get('Location')).searchParams.get('state'), faux = st.replace(emp, await sha('pirate')), vieux = st.replace(/^\d{13}/, String(Date.now() + 9e8));
for (const [k, s] of [['empreinte changée', faux], ['date changée', vieux], ['inventé', 'abc']]) ok('état Google ' + k + ' : refusé', /error=/.test((await raw('/auth/google/callback?code=c&state=' + s)).headers.get('Location')));

/* limites, avec des demandes envoyées en même temps */
ip = '9.9.9.1'; r = await Promise.all(Array.from({ length: 60 }, (_, i) => call('/auth/login', 'POST', { u: 'tom', pass: 'essai' + i }))); ok('60 mots de passe d\'un coup : 8 testés', r.filter(x => x.s === 401).length === 8 && r.filter(x => x.s === 429).length === 52, r.map(x => x.s));
ip = '9.9.9.2'; ok('le vrai propriétaire, ailleurs, entre toujours', (await call('/auth/login', 'POST', { u: 'tom', pass: 'secret12' })).s === 200);
ip = '9.9.9.3'; r = await Promise.all(Array.from({ length: 50 }, (_, i) => call('/auth/register', 'POST', { u: 'x' + i + 'x', name: 'x', pass: 'court', email: 'lea2@ex.com' }))); ok('50 essais d\'inscription d\'un coup : 12 traités', r.filter(x => x.s === 400).length === 12, r.map(x => x.s));
ip = '9.9.9.4'; const T = (await call('/auth/login', 'POST', { u: 'tom', pass: 'secret12' })).j.token; r = []; for (let i = 0; i < 305; i++) r.push((await call('/state', 'PUT', { base: i, data: { n: i } }, T)).s); ok('un compte : 300 enregistrements par jour', r.filter(s => s === 200).length === 300 && r.at(-1) === 429 && (await call('/state', 'GET', null, T)).s === 200, r.slice(-8));
const net = x => netOf(new Request('https://x', { headers: { 'CF-Connecting-IP': x } })); ok('IPv6 : tout le bloc de l\'abonné compte ensemble', net('2a01:cb00:12:3400::1') === net('2a01:cb00:12:3400:ffff:1:2:3') && net('2a01:cb00:12:3400::1') !== net('2a01:cb00:12:3401::1') && net('5.6.7.8') === '5.6.7.8');
console.log(bad ? bad + ' échec(s)' : 'tout passe'); process.exit(bad ? 1 : 0);

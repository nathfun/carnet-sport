/* Amitiés toujours à jour et notifications d'amis. D1=1 node tests/liens.mjs (sans D1 : le serveur se contente de KV) */
import { webcrypto as wc } from 'node:crypto';
let bad = 0; const ok = (n, c, x) => { if (!c) bad++; console.log((c ? '  ok  ' : '  NON ') + n + (c ? '' : ' → ' + JSON.stringify(x))); };
const { default: W } = await import('../worker/index.js'), D1 = !!process.env.D1;
/* KV comme chez Cloudflare : « lent », il rend encore l'ancienne valeur après une écriture. */
const m = new Map(), old = new Map(); let slow = false, ip = 0;
const see = k => slow && old.has(k) ? old.get(k) : m.get(k);
const KV = { async get(k, t) { const v = see(k); return v == null ? null : t === 'json' ? JSON.parse(v) : v; }, async put(k, v) { if (slow && !old.has(k)) old.set(k, m.get(k)); m.set(k, v); }, async delete(k) { m.delete(k); }, async list({ prefix = '' } = {}) { return { keys: [...m.keys()].filter(k => k.startsWith(prefix)).map(name => ({ name })), list_complete: true }; } };
const env = { KV, DEV: '1', SYNC_KEY: 'k'.repeat(20), APPLE_APPS: 'com.nathfun.sport' };
if (D1) env.DB = (await import('./d1.mjs')).fakeD1({ ready: true });
const jobs = [];
const call = async (p, t, b, method = b ? 'POST' : 'GET') => { const r = await W.fetch(new Request('https://x.dev' + p, { method, headers: { 'Content-Type': 'application/json', 'CF-Connecting-IP': '1.1.1.' + (ip++ % 250), ...(t ? { Authorization: 'Bearer ' + t } : {}) }, body: b ? JSON.stringify(b) : undefined }), env, { waitUntil: j => jobs.push(j) }); const j = await r.json().catch(() => null); await Promise.all(jobs.splice(0)); return { s: r.status, j }; };
await call('/auth/claim', null, { u: 'nathan', name: 'Nathan', pass: 'secret12' });
const T = {}; const join = async u => { T[u] = (await call('/auth/register', null, { u, name: u[0].toUpperCase() + u.slice(1), pass: 'secret12', email: u + '@ex.com' })).j.token; };
for (const u of ['lea', 'tom', 'max', 'ana', 'zoe']) await join(u);
const me = async u => (await call('/social/me', T[u])).j, has = (L, u) => L.some(x => x.u === u);

/* ---------- Apple, en faux ---------- */
const kp = await wc.subtle.generateKey({ name: 'ECDSA', namedCurve: 'P-256' }, true, ['sign', 'verify']);
const pem = '-----BEGIN PRIVATE KEY-----\n' + Buffer.from(await wc.subtle.exportKey('pkcs8', kp.privateKey)).toString('base64').match(/.{1,64}/g).join('\n') + '\n-----END PRIVATE KEY-----\n';
const sent = [], real = globalThis.fetch; let answer = () => [200, null];
globalThis.fetch = async (u, o) => { if (!/push\.apple\.com/.test(u)) return real(u, o); const [s, reason] = answer(u, o); sent.push({ u, h: o.headers, b: JSON.parse(o.body), s }); return new Response(reason ? JSON.stringify({ reason }) : null, { status: s }); };
const tok = c => c.repeat(64), device = (u, c) => call('/notifs/device', T[u], { token: tok(c), app: 'com.nathfun.sport' });

/* ---------- sans clé : rien ne part, tout marche ---------- */
await device('lea', 'a'); let r = await call('/social/request', T.tom, { u: 'lea' }); ok('sans clé Apple : la demande passe, rien n\'est envoyé', r.j.rel === 'out' && !sent.length, r.j); await call('/social/cancel', T.tom, { u: 'lea' });
r = await call('/admin/push-check', env.SYNC_KEY); ok('le contrôle le dit', r.j.push === 'pas de clé', r.j);
Object.assign(env, { APPLE_KEY: pem, APPLE_KEY_ID: 'KEY1234567', APPLE_TEAM: 'TEAM123456' });

/* ---------- demande, puis réponse ---------- */
await device('tom', 'b'); r = await call('/social/request', T.tom, { u: 'lea' });
ok('demande : l\'iPhone de l\'autre est prévenu', sent.length === 1 && sent[0].u.endsWith('/3/device/' + tok('a')) && sent[0].b.aps.alert.body === 'Tom veut être ton ami', sent);
ok('de quoi ouvrir le bon profil', sent[0].b.k === 'ami' && sent[0].b.u === 'tom' && sent[0].h['apns-topic'] === 'com.nathfun.sport' && sent[0].h['apns-push-type'] === 'alert', sent[0]);
{ const j = sent[0].h.authorization.slice(7).split('.'), good = await wc.subtle.verify({ name: 'ECDSA', hash: 'SHA-256' }, kp.publicKey, Buffer.from(j[2], 'base64url'), Buffer.from(j[0] + '.' + j[1])); ok('signature valable', good && JSON.parse(Buffer.from(j[0], 'base64url')).kid === 'KEY1234567' && JSON.parse(Buffer.from(j[1], 'base64url')).iss === 'TEAM123456'); }
await call('/social/request', T.tom, { u: 'lea' }); ok('redemander ne renvoie rien', sent.length === 1);
await call('/social/accept', T.lea, { u: 'tom' }); ok('acceptation : celui qui a demandé est prévenu', sent.length === 2 && sent[1].u.endsWith(tok('b')) && sent[1].b.aps.alert.body === 'Lea a accepté ta demande d\'ami', sent[1]);
ok('la même signature sert deux fois', sent[0].h.authorization === sent[1].h.authorization);
ok('amis des deux côtés, plus de demande', has((await me('tom')).friends, 'lea') && has((await me('lea')).friends, 'tom') && !(await me('tom')).out.length && !(await me('lea')).in.length);
ok('la nouveauté reste « à voir » dans l\'app', (await call('/notifs', T.tom)).j[0].fresh === true); await call('/notifs/seen', T.tom, {}); ok('puis lue', (await call('/notifs', T.tom)).j[0].fresh === false);

/* ---------- KV en retard : le bug de Nathan ---------- */
if (D1) {
  slow = true;
  await call('/social/request', T.max, { u: 'ana' }); ok('KV en retard : la demande arrive tout de suite', has((await me('ana')).in, 'max'));
  r = await call('/social/accept', T.ana, { u: 'max' }); ok('acceptée tout de suite', r.j.rel === 'friend', r.j);
  ok('visible tout de suite chez l\'autre', has((await me('max')).friends, 'ana') && !(await me('max')).out.length);
  await call('/social/request', T.max, { u: 'zoe' }); ok('ajouter quelqu\'un d\'autre juste après n\'efface pas l\'ami', has((await me('max')).friends, 'ana') && has((await me('ana')).friends, 'max'));
  ok('son profil s\'ouvre aussitôt', (await call('/social/profile/ana', T.max)).j.visible === true); slow = false; old.clear();
}
/* ---------- réparer les amitiés déjà cassées ---------- */
const put = (u, f) => { m.set('f:' + u, JSON.stringify(f)); if (D1) env.DB.sql.prepare('DELETE FROM live WHERE k = ?').run('f:' + u); };
put('zoe', { friends: ['ana'] }); put('ana', { friends: [], out: ['zoe'] });
ok('demande acceptée mais perdue : réparée en ouvrant l\'app', has((await me('ana')).friends, 'zoe') && !(await me('ana')).out.length);
put('zoe', { friends: ['ana'] }); put('ana', { friends: [] }); r = await call('/social/request', T.ana, { u: 'zoe' }); ok('ou en redemandant', r.j.rel === 'friend' && has((await me('ana')).friends, 'zoe'), r.j);
put('zoe', { friends: [], out: ['ana'] }); put('ana', { friends: [], blocked: ['zoe'] }); ok('une personne bloquée ne revient jamais', !has((await me('ana')).friends, 'zoe') && !has((await me('zoe')).friends, 'ana'));

/* ---------- iPhone ---------- */
const N = async (from, to) => { m.forEach((_, k) => k.startsWith('lim:pf:') && m.delete(k)); const n = sent.length; await call('/social/cancel', T[from], { u: to }); await call('/social/remove', T[from], { u: to }); await call('/social/request', T[from], { u: to }); return sent.slice(n); };
answer = u => u.includes('sandbox') ? [200] : [400, 'BadDeviceToken']; let s = await N('max', 'lea'); ok('app lancée par Xcode : le serveur d\'essai d\'Apple prend le relais', s.length === 2 && s[1].s === 200, s);
answer = () => [410, 'Unregistered']; await N('max', 'lea'); ok('app supprimée : l\'iPhone est oublié', JSON.parse(m.get('ios:lea')).length === 0); answer = () => [200, null];
await device('lea', 'a'); await device('zoe', 'a'); s = await N('max', 'lea'); ok('iPhone passé à un autre compte : l\'ancien compte ne sonne plus dessus', s.length === 0, s);
await device('lea', 'c'); await call('/auth/logout', T.lea, {}); s = await N('max', 'lea'); ok('déconnecté : plus de notification', s.length === 0, s);
answer = () => { throw new Error('panne'); }; await device('tom', 'b'); r = await call('/social/request', T.max, { u: 'tom' }); ok('Apple en panne : la demande passe quand même', r.j.rel === 'out', r.j); answer = () => [200, null];
ok('jeton ou app inconnus refusés', (await call('/notifs/device', T.tom, { token: 'x', app: 'com.nathfun.sport' })).s === 400 && (await call('/notifs/device', T.tom, { token: tok('d'), app: 'autre' })).s === 400);
for (const [a, w] of [['BadDeviceToken', 'ok'], ['InvalidProviderToken', 'InvalidProviderToken']]) { answer = () => [400, a]; r = await call('/admin/push-check', env.SYNC_KEY); ok('contrôle de la clé : ' + w, r.j.push === w, r.j); }
ok('contrôle réservé à l\'administrateur', (await call('/admin/push-check', T.tom)).s === 403);

/* ---------- suppression du compte ---------- */
answer = () => [200, null]; await device('tom', 'b'); r = await call('/me/delete', T.tom, { confirm: 'SUPPRIMER', pass: 'secret12' });
const left = [...m].filter(([k, v]) => /^(f|n|ns|ios|iot):/.test(k) && (k.endsWith(':tom') || v.includes('tom'))).map(x => x[0]); if (D1) left.push(...env.DB.sql.prepare('SELECT k, v FROM live').all().filter(x => x.k.endsWith(':tom') || x.v.includes('"tom"')).map(x => x.k));
ok('compte supprimé : plus aucune trace, même dans la base', r.s === 200 && !left.length, [r, left]);
console.log(bad ? bad + ' échec(s)' : 'tout passe'); process.exit(bad ? 1 : 0);

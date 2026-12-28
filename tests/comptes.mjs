/* Comptes dans la base D1 : copie des anciens comptes, doublons, page administrateur, retour arrière. node tests/comptes.mjs */
import { fakeD1 } from './d1.mjs';
let bad = 0; const ok = (n, c, x) => { if (!c) bad++; console.log((c ? '  ok  ' : '  NON ') + n + (c ? '' : ' → ' + JSON.stringify(x))); };
const { default: W } = await import('../worker/index.js'), store = new Map();
/* list rend la suite par morceaux, comme Cloudflare. */
const KV = { async get(k, t) { const v = store.get(k); return v == null ? null : t === 'json' ? JSON.parse(v) : v; }, async getWithMetadata(k) { return { value: store.get(k) ?? null }; }, async put(k, v) { store.set(k, v); }, async delete(k) { store.delete(k); },
  async list({ prefix, limit = 1000, cursor }) { const L = [...store.keys()].filter(k => k.startsWith(prefix)).sort(), i = +cursor || 0; return { keys: L.slice(i, i + limit).map(name => ({ name })), list_complete: i + limit >= L.length, cursor: String(i + limit) }; } };
let mail = ''; globalThis.fetch = async (u, o) => { if (String(u).includes('api.resend.com')) mail = o.body; return new Response('{}'); };
const env = { KV, PROCHES: '1', RESEND_KEY: 'x', SYNC_KEY: 'k'.repeat(24) }; let ip = 0;
const call = async (p, m = 'GET', b, t) => { const r = await W.fetch(new Request('https://x.dev' + p, { method: m, headers: { 'Content-Type': 'application/json', 'CF-Connecting-IP': '3.3.3.' + (ip = (ip + 1) % 250), ...(t ? { Authorization: 'Bearer ' + t } : {}) }, body: b ? JSON.stringify(b) : undefined }), env, { waitUntil() { } }); return { s: r.status, j: await r.json().catch(() => null) }; };
const reg = (u, email = u + '@ex.com') => call('/auth/register', 'POST', { u, name: 'Prénom ' + u, pass: 'secret12', email }), one = u => env.DB.sql.prepare('SELECT * FROM accounts WHERE u = ?').get(u);
/* d'abord sans base, comme aujourd'hui */
const A = (await call('/auth/claim', 'POST', { u: 'nathan', name: 'Nathan', pass: 'secret12', key: env.SYNC_KEY })).j.token;
for (let i = 0; i < 40; i++) await reg('ami' + String(i).padStart(2, '0'));
let r = await call('/admin/accounts', 'GET', null, A); ok('page administrateur sans base', r.s === 200 && r.j.total === 41 && r.j.users.length === 30, r.j?.total);
ok('sans base, rien à copier', (await call('/admin/migrate', 'POST', {}, A)).s === 400);
/* deux vieux comptes avec la même adresse : elle reste à celui que KV désigne */
store.set('u:aaa', JSON.stringify({ ...JSON.parse(store.get('u:ami05')), u: 'aaa', email: 'ami06@ex.com' })); store.set('u:zzz', JSON.stringify({ ...JSON.parse(store.get('u:ami05')), u: 'zzz', email: 'ami07@ex.com' }));
env.DB = fakeD1(); const before = new Map(store);
const L = (await call('/auth/login', 'POST', { u: 'ami01', pass: 'secret12' })).j.token; ok('avant la copie : on se connecte comme avant', !!L);
let m = await call('/admin/migrate', 'POST', {}, A); ok('copie par petits lots', m.j.done === false && !!m.j.cursor, m.j);
const N = (await reg('pendant')).j.token; ok('inscription pendant la copie', !!N && !!one('pendant')); await call('/me', 'POST', { name: 'Changé' }, L);
let copied = m.j.copied, fixed = m.j.fixed; while (!m.j.done) { m = await call('/admin/migrate', 'POST', { cursor: m.j.cursor }, A); copied += m.j.copied; fixed += m.j.fixed; }
ok('tous les comptes copiés', m.j.total === 44 && [...store.keys()].filter(k => k.startsWith('u:')).every(k => one(k.slice(2))), m.j); ok('changement fait pendant la copie gardé', one('ami01').name === 'Changé');
ok('adresse en double : rendue au bon compte', fixed > 0 && one('ami06').email === 'ami06@ex.com' && one('aaa').email === null && !JSON.parse(one('aaa').data).email && one('ami07').email === 'ami07@ex.com' && one('zzz').email === null, [fixed, one('aaa'), one('zzz')]);
ok('rien d\'effacé dans KV', [...before.keys()].every(k => store.has(k))); ok('deuxième copie : sans effet', (await call('/admin/migrate', 'POST', {}, A)).j.already);
/* ensuite, avec la base */
ok('session d\'avant toujours valable', (await call('/me', 'GET', null, L)).j.name === 'Changé'); ok('connexion par pseudo et par e-mail', (await call('/auth/login', 'POST', { u: 'ami02', pass: 'secret12' })).s === 200 && (await call('/auth/login', 'POST', { u: 'AMI03@ex.com', pass: 'secret12' })).s === 200);
r = await Promise.all([reg('jumeau', 'a1@ex.com'), reg('jumeau', 'a2@ex.com'), reg('jumeau', 'a3@ex.com')]); ok('même pseudo demandé trois fois au même instant : un seul compte', r.filter(x => x.s === 200).length === 1, r.map(x => x.s));
r = await Promise.all([reg('duo1', 'duo@ex.com'), reg('duo2', 'duo@ex.com')]); ok('même e-mail au même instant : un seul compte', r.filter(x => x.s === 200).length === 1, r.map(x => x.s));
r = await call('/me', 'POST', { email: 'ami02@ex.com', old: 'secret12' }, L); ok('adresse d\'un autre refusée', r.s === 409); r = await call('/me', 'POST', { email: 'neuf@ex.com', old: 'secret12' }, L);
ok('rien ne change avant le lien', r.j.sent === 'neuf@ex.com' && one('ami01').email === 'ami01@ex.com', r); await W.fetch(new Request('https://x.dev/auth/mail', { method: 'POST', body: new URLSearchParams({ t: mail.match(/auth\/mail\?t=([0-9a-f]{64})/)[1] }) }), env, { waitUntil() { } });
ok('changer d\'adresse libère l\'ancienne', r.s === 200 && one('ami01').email === 'neuf@ex.com' && !store.has('em:ami01@ex.com') && store.get('em:neuf@ex.com') === 'ami01' && (await reg('autre', 'ami01@ex.com')).s === 200, r);
/* page administrateur */
r = await call('/admin/accounts', 'GET', null, A); ok('total et nouveaux', r.j.total === env.DB.sql.prepare('SELECT COUNT(*) n FROM accounts').get().n && r.j.recent === r.j.total, r.j);
ok('ni e-mail ni mot de passe dans la liste', !/@ex\.com|hash|salt/.test(JSON.stringify(r.j)));
const p2 = await call('/admin/accounts?skip=30', 'GET', null, A); ok('page suivante', p2.j.users.length === r.j.total - 30 && !p2.j.users.some(x => r.j.users.some(y => y.u === x.u)), p2.j.users.length);
r = await call('/admin/accounts?q=%40AMI1', 'GET', null, A); ok('recherche par pseudo', r.j.found === 10 && r.j.users.every(x => x.u.startsWith('ami1')), r.j); r = await call('/admin/accounts?q=chang', 'GET', null, A); ok('recherche par prénom', r.j.found === 1 && r.j.users[0].u === 'ami01', r.j);
ok('% et _ cherchés tels quels', (await call('/admin/accounts?q=%25', 'GET', null, A)).j.found === 0); ok('guillemet sans danger', (await call('/admin/accounts?q=' + encodeURIComponent("' OR 1=1 --"), 'GET', null, A)).j.found === 0);
ok('réservé à l\'administrateur', (await call('/admin/accounts', 'GET', null, L)).s === 403 && (await call('/admin/migrate', 'POST', {}, L)).s === 403 && (await call('/admin/accounts')).s === 401);
ok('recherche d\'amis', (await call('/social/search?q=ami0', 'GET', null, L)).j.length === 9);
/* suppression et retour arrière */
await call('/me/delete', 'POST', { confirm: 'SUPPRIMER' }, L); ok('compte supprimé partout', !one('ami01') && !store.has('u:ami01') && !store.has('em:neuf@ex.com') && (await reg('ami01', 'neuf@ex.com')).s === 200);
delete env.DB; ok('retour à KV : tout marche encore', (await call('/auth/login', 'POST', { u: 'autre', pass: 'secret12' })).s === 200 && (await call('/auth/login', 'POST', { u: 'neuf@ex.com', pass: 'secret12' })).s === 200);
console.log(bad ? bad + ' échec(s)' : 'tout passe'); process.exit(bad ? 1 : 0);

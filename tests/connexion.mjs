/* Tests de la connexion avec Apple et Google : node tests/connexion.mjs */
const store = new Map(); let bad = 0; const ok = (n, c, x) => { if (!c) bad++; console.log((c ? '  ok  ' : '  NON ') + n + (c ? '' : ' → ' + JSON.stringify(x))); };
const { default: W } = await import('../worker/index.js');
const KV = { async get(k, t) { const v = store.get(k); return v == null ? null : t === 'json' ? JSON.parse(v) : v; }, async getWithMetadata(k) { return { value: store.get(k) ?? null }; }, async put(k, v) { store.set(k, v); }, async delete(k) { store.delete(k); }, async list({ prefix }) { return { keys: [...store.keys()].filter(k => k.startsWith(prefix)).sort().map(name => ({ name })), list_complete: true }; } };
const b64 = x => Buffer.from(typeof x === 'string' ? x : new Uint8Array(x)).toString('base64url'), sha = async t => Buffer.from(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(t))).toString('hex');
/* Fausses clés d'Apple, fabriquées pour le test. */
const RSA = { name: 'RSASSA-PKCS1-v1_5', modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]), hash: 'SHA-256' };
const good = await crypto.subtle.generateKey(RSA, true, ['sign', 'verify']), evil = await crypto.subtle.generateKey(RSA, true, ['sign', 'verify']);
const jwk = { ...(await crypto.subtle.exportKey('jwk', good.publicKey)), kid: 'K1' };
const ec = await crypto.subtle.generateKey({ name: 'ECDSA', namedCurve: 'P-256' }, true, ['sign', 'verify']);
const pem = '-----BEGIN PRIVATE KEY-----\n' + Buffer.from(await crypto.subtle.exportKey('pkcs8', ec.privateKey)).toString('base64') + '\n-----END PRIVATE KEY-----';
let google = {}, calls = [];
globalThis.fetch = async (u, o) => { u = String(u); calls.push([u, String(o?.body || '')]);
  if (u.endsWith('/auth/keys')) return Response.json({ keys: [jwk] });
  if (u.endsWith('appleid.apple.com/auth/token')) return Response.json({ refresh_token: 'RT' });
  if (u.includes('oauth2.googleapis.com')) return Response.json({ id_token: 'x.' + b64(JSON.stringify(google)) + '.x' });
  return new Response('{}'); };
const env = { KV, PROCHES: '1', SYNC_KEY: 'k'.repeat(24), GOOGLE_CLIENT_ID: 'gid', GOOGLE_CLIENT_SECRET: 'y', APPLE_KEY: pem, APPLE_KEY_ID: 'KID', APPLE_TEAM: 'TEAM' }; let ip = 1;
if (process.env.D1) env.DB = (await import('./d1.mjs')).fakeD1({ ready: true }); // D1=1 : mêmes tests avec la vraie base des comptes
const raw = (p, m = 'GET', b, t) => W.fetch(new Request('https://x.dev' + p, { method: m, headers: { 'Content-Type': 'application/json', 'CF-Connecting-IP': '2.2.2.' + ip, ...(t ? { Authorization: 'Bearer ' + t } : {}) }, body: b ? JSON.stringify(b) : undefined, redirect: 'manual' }), env, { waitUntil() { } });
const call = async (...a) => { const r = await raw(...a); return { s: r.status, j: await r.json().catch(() => null) }; };
let seq = 0;
async function apple(over = {}, { key = good.privateKey, alg = 'RS256', nonce = 'nonce-assez-long-' + seq++, send, name = 'Léa' } = {}) {
  const h = b64(JSON.stringify({ alg, kid: 'K1' })), c = b64(JSON.stringify({ iss: 'https://appleid.apple.com', aud: 'com.nathfun.sport', exp: Date.now() / 1000 + 600, sub: 'A1', email: 'lea@ex.com', email_verified: 'true', nonce: await sha(nonce), ...over }));
  const token = h + '.' + c + '.' + b64(await crypto.subtle.sign('RSASSA-PKCS1-v1_5', key, new TextEncoder().encode(h + '.' + c)));
  const body = { token, nonce: send ?? nonce, name, code: 'CODE' }; return { ...(await call('/auth/apple', 'POST', body)), body };
}
ok('l\'app sait ce qui est proposé', await (async () => { const j = (await call('/auth/status')).j; return j.apple && j.google; })());
let r = await apple(); const T1 = r.j.ticket; ok('Apple, première fois : pseudo demandé', r.s === 200 && r.j.need === 'pseudo' && r.j.name === 'Léa' && !r.j.token, r); ok('aucun compte créé avant le pseudo', ![...store.keys()].some(k => k.startsWith('u:')));
ok('même jeton rejoué : refusé', (await call('/auth/apple', 'POST', r.body)).s === 401);
ok('mauvaise signature : refusée', (await apple({}, { key: evil.privateKey })).s === 401); ok('autre app : refusée', (await apple({ aud: 'com.autre' })).s === 401); ok('jeton expiré : refusé', (await apple({ exp: 1 })).s === 401);
ok('autre émetteur : refusé', (await apple({ iss: 'https://evil.com' })).s === 401); ok('mauvais nonce : refusé', (await apple({}, { send: 'un-autre-nonce-long' })).s === 401); ok('algorithme changé : refusé', (await apple({}, { alg: 'none' })).s === 401); ok('n\'importe quoi : refusé', (await call('/auth/apple', 'POST', { token: 'a.b' })).s === 401);
ok('pseudo interdit : refusé, ticket gardé', (await call('/auth/finish', 'POST', { ticket: T1, u: 'a' })).s === 400 && (env.DB ? !!env.DB.sql.prepare("SELECT 1 FROM cles WHERE k = ? AND v <> ''").get('tk:' + T1) : store.has('tk:' + T1))); ok('ticket inventé : refusé', (await call('/auth/finish', 'POST', { ticket: 'f'.repeat(64), u: 'pirate' })).s === 410);
r = await call('/auth/finish', 'POST', { ticket: T1, u: 'lea.b', name: 'Léa' }); ok('compte créé avec le pseudo', r.s === 200 && r.j.user.u === 'lea.b' && r.j.user.email === 'lea@ex.com' && !r.j.user.admin, r); ok('ticket utilisable une fois', (await call('/auth/finish', 'POST', { ticket: T1, u: 'lea.c' })).s === 410);
r = await apple({ email: undefined }); ok('fois suivantes : connexion directe', !!r.j.token && r.j.user.u === 'lea.b', r); ok('la clé de session marche', (await call('/me', 'GET', null, r.j.token)).j.u === 'lea.b');
r = await call('/me/export', 'GET', null, r.j.token); ok('export sans secret Apple', r.j.account.apple.email === 'lea@ex.com' && !JSON.stringify(r.j).includes('"RT"'), r.j?.account);
/* adresse déjà utilisée par un compte à mot de passe */
await call('/auth/register', 'POST', { u: 'tom', name: 'Tom', pass: 'secret12', email: 'tom@ex.com' });
const goog = async info => { google = { aud: 'gid', iss: 'https://accounts.google.com', exp: Date.now() / 1000 + 600, email_verified: true, ...info }; const st = new URL((await raw('/auth/google/start')).headers.get('Location')).searchParams.get('state'); return Object.fromEntries(new URL((await raw('/auth/google/callback?code=c&state=' + st)).headers.get('Location')).searchParams); };
let g = await goog({ sub: 'G1', email: 'tom@ex.com' }); ok('Google, adresse connue : mot de passe demandé', g.need === 'pass' && g.ticket && !g.token, g);
ok('ce ticket ne crée pas de compte', (await call('/auth/finish', 'POST', { ticket: g.ticket, u: 'voleur' })).s === 410); ok('mauvais mot de passe : refusé', (await call('/auth/link', 'POST', { ticket: g.ticket, pass: 'faux' })).s === 401);
r = await call('/auth/link', 'POST', { ticket: g.ticket, pass: 'secret12' }); ok('bon mot de passe : relié', r.s === 200 && r.j.user.u === 'tom', r); ok('mot de passe toujours valable', (await call('/auth/login', 'POST', { u: 'tom', pass: 'secret12' })).s === 200);
g = await goog({ sub: 'G1', email: 'tom@ex.com' }); ok('ensuite Google ouvre directement', !!g.token && !g.need, g);
g = await goog({ sub: 'G2', email: 'tom@ex.com', email_verified: false }); ok('adresse non vérifiée par Google : pas de lien', g.need === 'pseudo', g); ok('jeton Google d\'une autre app : refusé', !!(await goog({ sub: 'G3', aud: 'autre' })).error); ok('jeton Google expiré : refusé', !!(await goog({ sub: 'G3', exp: 1 })).error);
g = await goog({ sub: 'G4', email: 'x@ex.com' }); for (let i = 0; i < 12; i++) r = await call('/auth/link', 'POST', { ticket: (g = g.need === 'pass' ? g : await goog({ sub: 'G5', email: 'tom@ex.com' })).ticket, pass: 'non' }); ok('essais de mot de passe bloqués', r.s === 429, r);
/* suppression */
const L = (await apple({ email: undefined })).j.token; calls = []; await call('/me/delete', 'POST', { confirm: 'SUPPRIMER' }, L);
ok('compte supprimé : connexion Apple effacée et révoquée', !store.has('ap:A1') && !store.has('u:lea.b') && calls.some(c => c[0].endsWith('/auth/revoke') && c[1].includes('token=RT')), calls);
delete env.APPLE_KEY; r = await apple({ sub: 'A2', email: 'zoe@ex.com' }); ok('sans clé Apple, la connexion marche quand même', r.j.need === 'pseudo', r);
console.log(bad ? bad + ' échec(s)' : 'tout passe'); process.exit(bad ? 1 : 0);

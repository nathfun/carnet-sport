// Notifications sur l'iPhone, même app fermée (service APNs d'Apple).
// Il faut une clé Apple avec « Apple Push Notifications service » : secrets APPLE_KEY, APPLE_KEY_ID et APPLE_TEAM. Sans elle, rien ne part et le reste marche.
// Clés KV : ios:<pseudo> (ses iPhone : t = jeton, app, s = session), iot:<jeton> (à qui est cet iPhone), apns:jwt (signature en cours).
const b64u = x => btoa(typeof x === 'string' ? x : String.fromCharCode(...new Uint8Array(x))).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
const unb64 = s => Uint8Array.from(atob(s), c => c.charCodeAt(0));
const HOSTS = ['https://api.push.apple.com', 'https://api.sandbox.push.apple.com'];
export const apnsReady = env => !!(env.APPLE_KEY && env.APPLE_KEY_ID && env.APPLE_TEAM);

/* Apple refuse qu'on change de signature trop souvent (20 min) et n'en accepte pas de plus d'une heure : la même sert 40 minutes. */
async function signature(env) {
  const old = await env.KV.get('apns:jwt', 'json'), now = Math.floor(Date.now() / 1000), id = env.APPLE_TEAM + '.' + env.APPLE_KEY_ID;
  if (old && old.id === id && now - old.t < 2400) return old.j;
  const alg = { name: 'ECDSA', namedCurve: 'P-256' }, key = await crypto.subtle.importKey('pkcs8', unb64(env.APPLE_KEY.replace(/-----[^-]+-----/g, '').replace(/\s/g, '')), alg, false, ['sign']);
  const part = b64u(JSON.stringify({ alg: 'ES256', kid: env.APPLE_KEY_ID })) + '.' + b64u(JSON.stringify({ iss: env.APPLE_TEAM, iat: now }));
  const j = part + '.' + b64u(await crypto.subtle.sign({ name: 'ECDSA', hash: 'SHA-256' }, key, new TextEncoder().encode(part)));
  await env.KV.put('apns:jwt', JSON.stringify({ id, t: now, j }), { expirationTtl: 3600 }); return j;
}
/* Une app lancée par Xcode a un jeton « d'essai », celle de TestFlight un jeton normal : on tente l'autre serveur si le premier ne le connaît pas. */
async function send(env, jwt, token, app, body, id) {
  let reason = '';
  for (const h of HOSTS) {
    const r = await fetch(h + '/3/device/' + token, { method: 'POST', body, headers: { authorization: 'bearer ' + jwt, 'apns-topic': app, 'apns-push-type': 'alert', 'apns-priority': '10', 'apns-expiration': String(Math.floor(Date.now() / 1000) + 3 * 86400), 'apns-collapse-id': id } });
    if (r.ok) return 'ok';
    reason = (await r.json().catch(() => ({}))).reason || 'HTTP ' + r.status;
    if (reason !== 'BadDeviceToken' && reason !== 'BadEnvironmentKeyInToken') return reason;
  }
  return reason;
}
/* n : { title, body, id, data }. Une notification perdue ne doit jamais faire échouer l'action. Rend le nombre d'iPhone prévenus. */
export async function pushPhone(env, u, n) {
  if (!apnsReady(env)) return 0;
  try {
    const L = (await env.KV.get('ios:' + u, 'json')) || []; if (!L.length) return 0;
    const jwt = await signature(env), body = JSON.stringify({ aps: { alert: { title: n.title, body: n.body }, sound: 'default', 'thread-id': 'amis' }, ...n.data }), gone = []; let sent = 0;
    for (const d of L) {
      // Déconnecté, mot de passe changé ou iPhone passé à un autre compte : cet iPhone n'est plus prévenu.
      if ((d.s && !await env.KV.get('s:' + d.s)) || await env.KV.get('iot:' + d.t) !== u) { gone.push(d.t); continue; }
      const r = await send(env, jwt, d.t, d.app, body, n.id).catch(() => 'réseau');
      if (r === 'ok') sent++; else if (r === 'Unregistered' || r === 'BadDeviceToken' || r === 'DeviceTokenNotForTopic') gone.push(d.t); else console.log('APNs : ' + r);
    }
    if (gone.length) { const now = (await env.KV.get('ios:' + u, 'json')) || []; await env.KV.put('ios:' + u, JSON.stringify(now.filter(d => !gone.includes(d.t)))); }
    return sent;
  } catch (e) { console.log('APNs : ' + ((e && e.name) || 'erreur')); return 0; }
}
export async function addPhone(env, u, { token, app, session }) {
  const old = (await env.KV.get('ios:' + u, 'json')) || [], s = session || '';
  // Envoyé à chaque ouverture de l'app : on n'écrit que si quelque chose a changé.
  if (!old.some(d => d.t === token && d.app === app && d.s === s)) await env.KV.put('ios:' + u, JSON.stringify([...old.filter(d => d.t !== token), { t: token, app, s }].slice(-5)));
  if (await env.KV.get('iot:' + token) !== u) await env.KV.put('iot:' + token, u);
}
export async function dropPhones(env, u) {
  for (const d of (await env.KV.get('ios:' + u, 'json')) || []) if (await env.KV.get('iot:' + d.t) === u) await env.KV.delete('iot:' + d.t);
  await env.KV.delete('ios:' + u);
}
/* La clé est-elle bonne ? Un jeton inventé : Apple répond « BadDeviceToken » si la clé est acceptée, « InvalidProviderToken » sinon. */
export async function checkKey(env, app) {
  if (!apnsReady(env)) return 'pas de clé';
  try { const r = await send(env, await signature(env), '0'.repeat(64), app, '{"aps":{"alert":"essai"}}', 'essai'); return r === 'BadDeviceToken' ? 'ok' : r; } catch (_) { return 'clé illisible'; }
}

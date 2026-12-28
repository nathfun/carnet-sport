// Serveur de Braize (Cloudflare Worker + KV) : comptes, synchro, médias, Strava.
// Comptes : base D1, avec une copie dans KV (voir accounts.js).
// Clés KV : u:<pseudo> (copie du compte), s:<jeton> (session), st:<pseudo> (données), m:<pseudo>:<uid> (photos/GIF),
// strava:<pseudo> + sa:<athlète> (Strava), inv:<code> (invitations). Anciennes clés (state, m:<uid>, strava)
// conservées telles quelles : c'est la copie de secours d'avant les comptes.
import { coachRoute, CoachMeter, wipeCoach } from './coach.js';
import { LEGAL } from './legal.js';
import { readPurchase, readNotice, track } from './achats.js';
import { getAccount as getUser, quickAccount, findAccount, saveAccount, dropAccount, startsWith, allAccounts, listAccounts, migrate } from './accounts.js';
import { getLive, getLives, putLives, dropLives } from './live.js';
import { withStore, getState, putState, toText, take, once, moveState } from './store.js';
import { Limiter, limited, clearLimit, netOf } from './limit.js';
import { pushPhone, addPhone, dropPhones, checkKey } from './apns.js';
const ORIGINS = ['https://nathfun.github.io', 'http://localhost:8765'];
const APP_URL = 'https://nathfun.github.io/carnet-sport/';
const RUN = ['Run', 'TrailRun', 'VirtualRun'], BIKE = ['Ride', 'VirtualRide', 'GravelRide', 'MountainBikeRide', 'EBikeRide'];
const MAX_MEDIA = 24 * 1024 * 1024;

const cors = req => {
  const o = req.headers.get('Origin');
  return {
    'Access-Control-Allow-Origin': ORIGINS.includes(o) ? o : ORIGINS[0],
    'Access-Control-Allow-Methods': 'GET, POST, PUT, DELETE, OPTIONS',
    'Access-Control-Allow-Headers': 'Authorization, Content-Type, X-Ex, X-T, X-Base',
    'Access-Control-Max-Age': '86400', 'Vary': 'Origin',
  };
};
const json = (req, body, status = 200) => new Response(JSON.stringify(body), { status, headers: { ...cors(req), 'Content-Type': 'application/json', 'Cache-Control': 'no-store', 'X-Content-Type-Options': 'nosniff' } });

/* ---------- Strava ---------- */
const sha = async t => [...new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(t)))].map(b => b.toString(16).padStart(2, '0')).join('');
const verifyToken = env => sha('strava-webhook:' + env.SYNC_KEY).then(h => h.slice(0, 24));
const LEG = '__legacy';
const stKey = u => u === LEG ? 'state' : 'st:' + u, mKey = (u, id) => u === LEG ? 'm:' + id : 'm:' + u + ':' + id, svKey = u => u === LEG ? 'strava' : 'strava:' + u;
async function stravaToken(env, u) {
  const t = await env.KV.get(svKey(u), 'json'); if (!t) return null;
  if (t.expires_at * 1000 > Date.now() + 60000) return t.access_token;
  const r = await fetch('https://www.strava.com/oauth/token', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ client_id: env.STRAVA_CLIENT_ID, client_secret: env.STRAVA_CLIENT_SECRET, grant_type: 'refresh_token', refresh_token: t.refresh_token }) });
  if (!r.ok) return null;
  const n = await r.json(); await env.KV.put(svKey(u), JSON.stringify({ ...t, access_token: n.access_token, refresh_token: n.refresh_token, expires_at: n.expires_at }));
  return n.access_token;
}
/* ---------- séances de muscu envoyées vers Strava ----------
   La séance arrive déjà au format de Strava. Une clé « sup:<pseudo>:<séance> » retient l'envoi : la même séance ne part jamais deux fois. */
const canWrite = t => /activity:write/.test((t && t.scope) || '');
const upState = j => { const dup = String(j.error || '').match(/duplicate of[^0-9]*(\d+)/i); return j.activity_id ? { act: j.activity_id } : dup ? { act: +dup[1] } : j.error ? { error: 'Strava a refusé la séance. Réessaie plus tard.' } : null; };
async function stravaPush(env, u, b, pause = 1500) {
  const id = String(b.id || ''), d = b.data || {}, k = 'sup:' + u + ':' + id;
  if (!/^[A-Za-z0-9_.-]{1,60}$/.test(id) || !Array.isArray(d.sets) || !d.sets.length || d.sets.length > 400 || !d.start_time) return { s: 400, error: 'Séance illisible.' };
  const t = await env.KV.get(svKey(u), 'json'); if (!t || !canWrite(t)) return { s: 403, auth: true, error: 'Autorise d\'abord Braize à publier sur Strava.' };
  const old = await env.KV.get(k, 'json') || {}; if (old.act) return { s: 200, ok: true, act: old.act };
  const tok = await stravaToken(env, u); if (!tok) return { s: 502, error: 'Strava ne répond pas. Réessaie dans un moment.' };
  const H = { Authorization: 'Bearer ' + tok }, keep = o => env.KV.put(k, JSON.stringify(o), { expirationTtl: 400 * 86400 });
  const fail = r => r.status === 401 || r.status === 403 ? { s: 403, auth: true, error: 'Strava demande une nouvelle autorisation.' } : { s: 502, error: r.status === 429 ? 'Strava reçoit trop de demandes. Réessaie dans un quart d\'heure.' : 'Strava ne répond pas. Réessaie dans un moment.' };
  let up = old.up;
  if (!up) {
    const f = new FormData(), ext = 'braize_' + id;
    f.append('data_type', 'json'); f.append('sport_type', 'WeightTraining'); f.append('external_id', ext); f.append('name', String(b.name || 'Musculation').slice(0, 100)); f.append('description', String(b.description || '').slice(0, 2500));
    f.append('file', new Blob([JSON.stringify(d)], { type: 'application/json' }), ext + '.json');
    const r = await fetch('https://www.strava.com/api/v3/uploads', { method: 'POST', headers: H, body: f }).catch(() => ({ status: 0 })), j = r.json ? await r.json().catch(() => ({})) : {}, e = upState(j);
    if (e && e.act) { await keep(e); return { s: 200, ok: true, act: e.act }; }
    if (!r.ok || !j.id) return r.status === 400 ? { s: 400, error: 'Strava a refusé la séance.' } : fail(r);
    up = j.id_str || String(j.id); await keep({ up });
  }
  // Strava prépare l'activité en quelques secondes. Si c'est plus long, l'app redemandera, sans nouvel envoi.
  for (let i = 0; i < 4; i++) {
    await new Promise(r => setTimeout(r, pause));
    const r = await fetch('https://www.strava.com/api/v3/uploads/' + up, { headers: H }).catch(() => ({ status: 0 })); if (!r.ok) return fail(r);
    const e = upState(await r.json().catch(() => ({}))); if (!e) continue;
    if (e.act) { await keep(e); return { s: 200, ok: true, act: e.act }; }
    await env.KV.delete(k); return { s: 400, error: e.error };
  }
  return { s: 202, wait: true };
}
const SOLO_ORIGIN = /^https:\/\/carnet-sport-sync\.[a-z0-9-]+\.workers\.dev$/;
function toEntry(a) {
  const kind = RUN.includes(a.sport_type || a.type) ? 'run' : BIKE.includes(a.sport_type || a.type) ? 'bike' : null;
  if (!kind || !a.distance) return null;
  const start = Date.parse(a.start_date), km = Math.round(a.distance / 10) / 100, sec = a.moving_time || a.elapsed_time;
  const e = { id: 'strava_' + a.id, kind, name: a.name || (kind === 'run' ? 'Course à pied' : 'Sortie vélo'), start, end: start + sec * 1000, km, sec, elev: Math.round(a.total_elevation_gain || 0), ex: [], vol: 0, src: 'strava' };
  if (a.average_heartrate) e.hr = Math.round(a.average_heartrate);
  if (kind === 'run') e.pace = Math.round(sec / km); else e.kmh = Math.round(km / (sec / 3600) * 10) / 10;
  return e;
}
async function addToState(env, u, entries, removeIds = [], again = 4) {
  const cur = await env.KV.get(stKey(u), 'json') || { rev: 0, data: {} };
  const d = cur.data || {}; d.log = d.log || []; d._ldel = d._ldel || []; d._mt = d._mt || {};
  const del = new Set(d._ldel); let n = 0;
  for (const id of removeIds) { const i = d.log.findIndex(l => l.id === id); if (i >= 0) { d.log.splice(i, 1); n++; } if (!del.has(id)) d._ldel.push(id); }
  for (const e of entries) { if (!e || del.has(e.id) || d.log.some(l=>l.health && l.kind===e.kind && Math.abs(l.start-e.start)<120000)) continue; const i = d.log.findIndex(l => l.id === e.id); if (i >= 0) d.log[i] = { ...d.log[i], ...e }; else d.log.push(e); n++; }
  if (!n) return 0;
  d.log.sort((a, b) => a.start - b.start); d._mt.log = Date.now();
  /* L'app a enregistré entre-temps : on repart de sa version. */
  if (u === LEG) await env.KV.put(stKey(u), JSON.stringify({ rev: cur.rev + 1, at: Date.now(), data: d }));
  else if (!await putState(env, u, cur.rev, JSON.stringify(d))) { if (again) return addToState(env, u, entries, removeIds, again - 1); throw new Error('séances occupées'); }
  return n;
}
async function fetchActivity(env, u, id) {
  const tok = await stravaToken(env, u); if (!tok) return null;
  const r = await fetch('https://www.strava.com/api/v3/activities/' + id, { headers: { Authorization: 'Bearer ' + tok } });
  return r.ok ? r.json() : null;
}
/* Serveurs de test et Proches : l'administrateur, et lui seul, y retrouve ses sorties Strava en LECTURE, à travers le serveur de son app solo.
   Le compte Strava, ses jetons et ses alertes restent sur le serveur solo : rien n'y est modifié. */
const soloKey = env => env.SOLO_KEY || env.SYNC_KEY;
async function solo(env, user, path) {
  if (!env.SOLO || !soloKey(env) || !user || !user.admin) return null;
  try { const r = await env.SOLO.fetch('https://solo.internal' + path, { headers: { Authorization: 'Bearer ' + soloKey(env) } }); return r.ok ? await r.json() : null; } catch (_) { return null; }
}
/* Envoyer une séance ou renouveler l'autorisation : même serveur solo, même réserve à l'administrateur. */
async function soloPost(env, user, path, b) {
  if (!env.SOLO || !soloKey(env) || !user || !user.admin) return null;
  try { const r = await env.SOLO.fetch('https://solo.internal' + path, { method: 'POST', headers: { Authorization: 'Bearer ' + soloKey(env), 'Content-Type': 'application/json' }, body: JSON.stringify(b) }); return { s: r.status, j: await r.json().catch(() => ({})) }; } catch (_) { return null; }
}
async function soloPull(env, user, me) {
  const s = await solo(env, user, '/state'), L = s && s.data && s.data.log; if (!Array.isArray(L)) return -1;
  const cur = await env.KV.get(stKey(me), 'json'), log = (cur && cur.data && cur.data.log) || [], have = new Set(log.map(l => l.id));
  const keep = ['id', 'kind', 'name', 'start', 'end', 'km', 'sec', 'elev', 'hr', 'pace', 'kmh', 'src'];
  const fresh = L.filter(l => l && l.src === 'strava' && !have.has(l.id)).slice(-200).map(l => ({ ...Object.fromEntries(keep.filter(k => l[k] != null).map(k => [k, l[k]])), ex: [], vol: 0 }));
  // Même sortie déjà venue d'Apple Santé sans carte (compteur Garmin) : la version complète la remplace. Avec une carte, elle reste.
  const out = []; for (const e of fresh) { const t = log.find(l => l.src === 'health' && l.kind === e.kind && Math.abs(l.start - e.start) < 120000); if (t) { out.push(t.id); for (const k of ['hide', 'pub', 'note', 'feel']) if (t[k] != null) e[k] = t[k]; } }
  // Sorties cachées aux amis : les nouvelles suivent le même choix.
  const seen = log.filter(l => l.health).sort((a, b) => b.start - a.start)[0]; if (seen && seen.hide) for (const e of fresh) e.hide = true;
  return fresh.length ? addToState(env, me, fresh, out) : 0;
}
async function soloDetail(env, user, me, id) {
  const ck = 'act2:' + me + ':' + id, d = await solo(env, user, '/strava/act/' + id); if (!d || !d.s) return null;
  await env.KV.put(ck, JSON.stringify(d), { expirationTtl: 7 * 86400 }); return d;
}
async function backfill(env, u, n = 60) {
  const tok = await stravaToken(env, u); if (!tok) return -1;
  const r = await fetch('https://www.strava.com/api/v3/athlete/activities?per_page=' + n, { headers: { Authorization: 'Bearer ' + tok } });
  if (!r.ok) return -1;
  const added = await addToState(env, u, (await r.json()).map(toEntry).filter(Boolean));
  const t = await env.KV.get(svKey(u), 'json'); if (t) await env.KV.put(svKey(u), JSON.stringify({ ...t, last: Date.now() }));
  return added;
}
async function ensureWebhook(env, origin) {
  const q = `client_id=${env.STRAVA_CLIENT_ID}&client_secret=${env.STRAVA_CLIENT_SECRET}`;
  const list = await fetch('https://www.strava.com/api/v3/push_subscriptions?' + q).then(r => r.ok ? r.json() : []).catch(() => []);
  const cb = origin + '/strava/webhook';
  if (Array.isArray(list) && list.some(s => s.callback_url === cb)) return true;
  for (const s of Array.isArray(list) ? list : []) await fetch(`https://www.strava.com/api/v3/push_subscriptions/${s.id}?${q}`, { method: 'DELETE' });
  const body = new URLSearchParams({ client_id: env.STRAVA_CLIENT_ID, client_secret: env.STRAVA_CLIENT_SECRET, callback_url: cb, verify_token: await verifyToken(env) });
  const r = await fetch('https://www.strava.com/api/v3/push_subscriptions', { method: 'POST', body });
  return r.ok;
}
async function actDetail(env, u, id) {
  const ck = 'act2:' + u + ':' + id, hit = await env.KV.get(ck, 'json'); if (hit) return hit;
  const tok = await stravaToken(env, u); if (!tok) return null;
  const H = { headers: { Authorization: 'Bearer ' + tok } };
  const [ar, sr] = await Promise.all([fetch('https://www.strava.com/api/v3/activities/' + id, H), fetch(`https://www.strava.com/api/v3/activities/${id}/streams?keys=time,distance,latlng,altitude,heartrate,velocity_smooth,moving,cadence,watts&key_by_type=true`, H)]);
  if (!ar.ok) return null;
  const a = await ar.json(), st = sr.ok ? await sr.json() : {};
  const g = k => (st[k] && st[k].data) || [];
  const T = g('time'), D = g('distance'), LL = g('latlng'), ALT = g('altitude'), HR = g('heartrate'), V = g('velocity_smooth'), MV = g('moving'), CAD = g('cadence'), PW = g('watts');
  const run = RUN.includes(a.sport_type || a.type), n = T.length;
  // découpage par km (course) ou par 5 km (vélo), calculé sur les données complètes
  let splits = [];
  if (run && Array.isArray(a.splits_metric) && a.splits_metric.length) splits = a.splits_metric.map(x => ({ km: Math.round(x.distance) / 1000, sec: x.moving_time, elev: Math.round(x.elevation_difference || 0), hr: x.average_heartrate ? Math.round(x.average_heartrate) : null }));
  else if (n && D.length === n) {
    const step = run ? 1000 : 5000; let i0 = 0, mov = 0, hs = 0, hn = 0, next = step;
    for (let i = 1; i < n; i++) {
      const dt = T[i] - T[i - 1]; if (!MV.length || MV[i]) mov += dt; if (HR[i]) { hs += HR[i] * dt; hn += dt; }
      if (D[i] >= next || i === n - 1) { splits.push({ km: Math.round((D[i] - D[i0])) / 1000, sec: mov, elev: ALT.length ? Math.round(ALT[i] - ALT[i0]) : 0, hr: hn ? Math.round(hs / hn) : null }); i0 = i; mov = 0; hs = 0; hn = 0; next += step; }
    }
    splits = splits.filter(x => x.km > 0.05);
  }
  // échantillonnage : 900 points maximum pour les graphiques et la carte
  const keep = Math.max(1, Math.ceil(n / 900)), idx = []; for (let i = 0; i < n; i += keep) idx.push(i); if (n && idx.at(-1) !== n - 1) idx.push(n - 1);
  const pick = (arr, f = x => x) => arr.length === n ? idx.map(i => f(arr[i])) : [];
  const out = {
    id: a.id, run, name: a.name, type: a.sport_type || a.type, start: Date.parse(a.start_date), dist: a.distance, moving: a.moving_time, elapsed: a.elapsed_time,
    elev: a.total_elevation_gain, hrAvg: a.average_heartrate || null, hrMax: a.max_heartrate || null, cad: a.average_cadence ? Math.round(a.average_cadence * (run ? 2 : 1)) : null,
    cal: a.calories || null, vMax: a.max_speed || null, watts: a.average_watts || null, desc: a.description || '',
    splits, efforts: (a.best_efforts || []).map(e => ({ name: e.name, sec: e.moving_time, dist: e.distance, pr: e.pr_rank || 0 })),
    s: { t: pick(T), d: pick(D, x => Math.round(x)), v: pick(V, x => Math.round(x * 100) / 100), hr: pick(HR), alt: pick(ALT, x => Math.round(x * 10) / 10), cad: pick(CAD), w: pick(PW), ll: pick(LL, p => [Math.round(p[0] * 1e5) / 1e5, Math.round(p[1] * 1e5) / 1e5]) },
  };
  await env.KV.put(ck, JSON.stringify(out), { expirationTtl: 60 * 86400 });
  return out;
}
const mailForm = (t, email) => new Response(`<!doctype html><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Confirmer ton adresse</title><body style="font:17px -apple-system,system-ui,sans-serif;background:#0e0c12;color:#f2f0f5;max-width:420px;margin:0 auto;padding:40px 22px"><h1 style="font-size:26px">Confirmer ton adresse</h1><p>${email.replace(/[<>&"]/g, '')}</p><form method="post" action="/auth/mail"><input type="hidden" name="t" value="${t}"><button style="width:100%;font-size:17px;font-weight:600;padding:15px;border:0;border-radius:26px;background:#ff6b35;color:#fff">Confirmer</button></form></body>`, { headers: { 'Content-Type': 'text/html; charset=utf-8', 'Cache-Control': 'no-store' } });
const resetForm = (t, err) => new Response(`<!doctype html><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Nouveau mot de passe</title><body style="font:17px -apple-system,system-ui,sans-serif;background:#0e0c12;color:#f2f0f5;max-width:420px;margin:0 auto;padding:40px 22px"><h1 style="font-size:26px">Nouveau mot de passe</h1>${err ? `<p style="color:#ff6b6b">${err}</p>` : ''}<form method="post" action="/auth/reset"><input type="hidden" name="t" value="${t}"><p><input name="pass" type="password" minlength="8" required placeholder="Nouveau mot de passe (8 caractères min.)" autocomplete="new-password" style="width:100%;box-sizing:border-box;font-size:17px;padding:14px;border-radius:14px;border:0"></p><p><input name="pass2" type="password" minlength="8" required placeholder="Confirme le mot de passe" autocomplete="new-password" style="width:100%;box-sizing:border-box;font-size:17px;padding:14px;border-radius:14px;border:0"></p><button style="width:100%;font-size:17px;font-weight:600;padding:15px;border:0;border-radius:26px;background:#ff6b35;color:#fff">Enregistrer</button></form></body>`, { headers: { 'Content-Type': 'text/html; charset=utf-8', 'Cache-Control': 'no-store' } });
const page = (title, msg) => new Response(`<!doctype html><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>${title}</title><body style="font:17px system-ui;padding:40px 24px;text-align:center;background:#111;color:#fff"><h1 style="font-size:26px">${title}</h1><p>${msg}</p><p><a style="display:inline-block;margin-top:16px;padding:14px 22px;background:#fc4c02;color:#fff;border-radius:12px;text-decoration:none;font-weight:700" href="${APP_URL}">Retour à l'app</a></p></body>`, { headers: { 'Content-Type': 'text/html; charset=utf-8' } });

const same = (a, b) => {
  if (!a || !b || a.length !== b.length) return false;
  let d = 0; for (let i = 0; i < a.length; i++) d |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return d === 0;
};

/* Filtre de base des propos haineux (demandé par Apple pour les apps avec du contenu publié). */
const BAD = /(^|[^a-z])(putes?|salopes?|encules?|fdp|fils de pute|nique ta mere|ntm|pedes?|tapettes?|negres?|negros?|bougnoules?|bicots?|youpins?|gouines?|nazis?|heil hitler|suicide[ -]toi|niggers?|niggas?|faggots?|kys|kill yourself|whores?)(?![a-z])/;
const bad = t => BAD.test(String(t || '').toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, ''));
const MINPW = 8;

/* ---------- Premium ---------- */
/* Serveur de Braize (PROCHES=1) : tout est inclus pour chaque compte, tant que PREMIUM ne vaut pas "payant".
   Le jour de la sortie publique : PREMIUM = "payant" et PREMIUM_DEPUIS = la date. Les comptes créés avant gardent Premium offert, à vie.
   L'inscription est ouverte : le code d'invitation a été retiré le 24/12/2026. */
const closed = env => env.PROCHES === '1';
let FREE = false, SINCE = 0;
const gift = x => !!SINCE && !((x.created || 0) >= SINCE);
const isPro = x => !!x && (FREE || gift(x) || !!(x.premium && x.premium.until > Date.now()));
const buyOpts = env => ({ apps: APPLE_APPS(env), dev: env.DEV === '1', root: env.DEV === '1' ? env.APPLE_ROOT : undefined });
async function setPremium(env, user, premium) {
  if (JSON.stringify(user.premium || null) === JSON.stringify(premium)) return;
  await saveAccount(env, { ...user, premium }, { was: user }); user.premium = premium;
}
/* Retire à un compte un abonnement passé sur un autre compte ou remboursé. */
async function losePremium(env, u, tx) { const x = u && await getUser(env, u); if (x && x.premium && x.premium.tx === tx) await setPremium(env, x, null); }

/* ---------- comptes ---------- */
const hex = b => [...new Uint8Array(b)].map(x => x.toString(16).padStart(2, '0')).join('');
const rnd = n => hex(crypto.getRandomValues(new Uint8Array(n)));
async function hashPw(pass, salt) {
  const k = await crypto.subtle.importKey('raw', new TextEncoder().encode(pass), 'PBKDF2', false, ['deriveBits']);
  return hex(await crypto.subtle.deriveBits({ name: 'PBKDF2', hash: 'SHA-256', salt: new TextEncoder().encode(salt), iterations: 100000 }, k, 256));
}
const UNAME = /^[a-z0-9][a-z0-9_.-]{2,19}$/;
const pub = x => ({ u: x.u, name: x.name, admin: !!x.admin, sports: x.sports || null, email: x.email || (x.google && x.google.email) || '', mailok: mailOK(x) });
/* L'adresse est-elle vraiment à cette personne ? Oui si elle a ouvert un lien reçu dessus, ou si Apple ou Google l'a confirmée. */
const mailOK = x => !!x.email && (x.mailok === x.email || ['google', 'apple'].some(k => x[k] && x[k].email === x.email));
/* Braizy demande une adresse confirmée, sauf aux comptes d'avant cette règle. */
const coachMail = (env, x) => !!x.admin || mailOK(x) || (x.created || 0) < Date.parse(env.MAIL_DEPUIS || '2026-12-30');
const appName = env => env.APP_NAME || 'Braize';
async function sendMail(env, to, subject, lines, button, end) {
  if (!env.RESEND_KEY) return false;
  const html = `<div style="font-family:-apple-system,sans-serif;font-size:16px;line-height:1.5">${lines.map(l => `<p>${l}</p>`).join('')}${button ? `<p><a href="${button[1]}" style="background:#ff6b35;color:#fff;padding:12px 20px;border-radius:24px;text-decoration:none;font-weight:600">${button[0]}</a></p>` : ''}<p style="color:#888;font-size:13px">${end}</p></div>`;
  const r = await fetch('https://api.resend.com/emails', { method: 'POST', headers: { Authorization: 'Bearer ' + env.RESEND_KEY, 'Content-Type': 'application/json' },
    body: JSON.stringify({ from: env.MAIL_FROM || appName(env) + ' <onboarding@resend.dev>', to: [to], ...(env.CONTACT ? { reply_to: env.CONTACT } : {}), subject, html }) }).catch(() => null);
  return !!(r && r.ok);
}
const hello = x => `Salut ${String(x.name).replace(/[<>&"]/g, '')},`;
/* Les liens des e-mails passent par le site quand il existe. */
const mailBase = (env, url) => env.PROCHES === '1' && env.SITE ? env.SITE + '/api' : url.origin;
/* Lien de confirmation, valable 24 heures. from : l'adresse du compte au moment de la demande ; si elle a changé depuis, le lien ne vaut plus rien. */
async function sendConfirm(env, url, x, email) {
  const t = rnd(32), change = email !== x.email;
  await env.KV.put('ml:' + t, JSON.stringify({ u: x.u, email, from: x.email || '', at: Date.now() }), { expirationTtl: 86400 });
  return sendMail(env, email, change ? 'Confirme ta nouvelle adresse ' + appName(env) : 'Confirme ton adresse ' + appName(env),
    [hello(x), `${change ? 'Tu as demandé à utiliser cette adresse pour ton compte Braize' : 'Ton compte Braize utilise cette adresse'}, avec le pseudo ${x.u}. Touche le bouton pour confirmer qu'elle est bien à toi. Le lien marche pendant 24 heures.`],
    ['Confirmer mon adresse', mailBase(env, url) + '/auth/mail?t=' + t], 'Ce n\'est pas toi ? Ignore ce message : rien ne sera confirmé.');
}
const later = (ctx, p) => ctx && ctx.waitUntil ? ctx.waitUntil(p) : p;
const EMAIL = /^[^\s@]{1,64}@[^\s@]{1,190}\.[a-z]{2,24}$/i;
const normEmail = e => String(e || '').trim().toLowerCase();
async function newSession(env, u) {
  const tok = rnd(32); await env.KV.put('s:' + tok, JSON.stringify({ u, t: Date.now() }), { expirationTtl: 90 * 86400 });
  const L = ((await env.KV.get('ss:' + u, 'json')) || []).slice(-30); L.push(tok); await env.KV.put('ss:' + u, JSON.stringify(L));
  return tok;
}
async function delPrefix(env, prefix) { let cursor; do { const r = await env.KV.list({ prefix, cursor }); await Promise.all(r.keys.map(k => env.KV.delete(k.name))); cursor = r.list_complete ? null : r.cursor; } while (cursor); }
/* Suppression complète d'un compte (RGPD, et exigé par Apple). */
async function deleteAccount(env, u) {
  const F = await getF(env, u), rx = new Set((await env.KV.get('rx:' + u, 'json')) || []);
  const near = new Set([...F.friends, ...F.in, ...F.out, ...F.following, ...F.followers, ...F.blocked, ...F.blockedBy]);
  { const all = await getFs(env, [...near]); for (const o in all) for (const k of LINKS) all[o][k] = without(all[o][k], u); await putFs(env, all); }
  /* Mes réactions et commentaires chez les autres (index rx:, plus un passage sur les amis pour les plus anciens). */
  for (const o of [...F.friends, ...F.following]) { const r = await env.KV.list({ prefix: 'r:' + o + ':' }); for (const k of r.keys) rx.add(k.name); }
  for (const k of rx) {
    near.add(k.split(':')[1]);
    const r = await env.KV.get(k, 'json'); if (!r) continue;
    const l = without(r.likes, u), c = (r.comments || []).filter(x => x.u !== u);
    if (l.length !== r.likes.length || c.length !== r.comments.length) await env.KV.put(k, JSON.stringify({ ...r, likes: l, comments: c }));
  }
  { const all = {}; for (const [k, L] of await getLives(env, [...near].map(o => 'n:' + o))) if (L && L.some(x => x.from === u)) all[k] = L.filter(x => x.from !== u); await putLives(env, all); }
  for (const k of (await env.KV.list({ prefix: 'rep:' })).keys) { const r = await env.KV.get(k.name, 'json'); if (r && (r.u === u || r.by === u)) await env.KV.delete(k.name); }
  const pv = await getPriv(env, u); await gymIndex(env, u, pv.gym, null);
  const sv = await env.KV.get(svKey(u), 'json');
  if (sv) { const tk = await stravaToken(env, u).catch(() => null); if (tk) await fetch('https://www.strava.com/oauth/deauthorize', { method: 'POST', headers: { Authorization: 'Bearer ' + tk } }).catch(() => { }); }
  if (sv && sv.athlete_id) await env.KV.delete('sa:' + sv.athlete_id);
  for (const t of (await env.KV.get('ss:' + u, 'json')) || []) await env.KV.delete('s:' + t);
  for (const id of (await env.KV.get('du:' + u, 'json')) || []) { const d = await env.KV.get('d:' + id, 'json'); if (d && d.u === u) await dropDish(env, d); }
  await wipeCoach(env, u);
  { let cursor; do { const r = await env.KV.list({ prefix: 'fb:', cursor }); for (const k of r.keys) { const x = await env.KV.get(k.name, 'json'); if (x && x.u === u) await env.KV.delete(k.name); } cursor = r.list_complete ? null : r.cursor; } while (cursor); }
  await env.KV.delete('du:' + u); await delPrefix(env, 'ph:' + u + ':'); await delPrefix(env, 'rc:dish:' + u + ':'); await delPrefix(env, 'rc:act:' + u + ':');
  await delPrefix(env, 'm:' + u + ':'); await delPrefix(env, 'r:' + u + ':'); await delPrefix(env, 'act2:' + u + ':'); await delPrefix(env, 'sup:' + u + ':');
  const ux = (await getUser(env, u)) || { u }; if (ux.apple && ux.apple.rt) await appleCall(env, '/auth/revoke', ux.apple.aud, { token: ux.apple.rt, token_type_hint: 'refresh_token' });
  if (ux.premium && ux.premium.tx) { const k = 'tx:' + ux.premium.tx, x = await env.KV.get(k, 'json'); if (x && x.u === u) { delete x.u; await env.KV.put(k, JSON.stringify(x)); } }
  await dropAccount(env, ux);
  await Promise.all(['st:', 'p:', 'ss:', 'push:', 'av:', 'strava:', 'rx:'].map(k => env.KV.delete(k + u)));
  await dropLives(env, ['f:' + u, 'n:' + u, 'ns:' + u]); await dropPhones(env, u);
  names.delete(u);
}
async function createUser(env, { u, name, pass, admin = false, email = '', needEmail = false, by = '' }) {
  email = normEmail(email);
  if (needEmail && !EMAIL.test(email)) return { error: 'Adresse e-mail invalide.' };
  if (email && await findAccount(env, 'email', email)) return { error: 'Un compte existe déjà avec cette adresse e-mail.' };
  u = String(u || '').trim().toLowerCase(); name = String(name || '').trim().slice(0, 40) || u;
  if (!UNAME.test(u)) return { error: 'Pseudo : 3 à 20 caractères (lettres, chiffres, point, tiret).' };
  if (bad(u.replace(/[._-]/g, ' ')) || bad(name)) return { error: 'Ce nom n\'est pas autorisé.' };
  if (String(pass || '').length < MINPW) return { error: 'Mot de passe : ' + MINPW + ' caractères minimum.' };
  if (await getUser(env, u)) return { error: 'Ce pseudo est déjà pris.' };
  const salt = rnd(16), user = { u, name, salt, hash: await hashPw(pass, salt), admin, created: Date.now(), ...(email ? { email } : {}), ...(by ? { by } : {}) };
  if (!await saveAccount(env, user, { create: true })) return { error: 'Ce pseudo ou cette adresse e-mail est déjà pris.' };
  return { user };
}
/* ---------- Apple et Google ---------- */
/* L'adresse que Google affiche à la personne. GOOGLE_RETOUR : celle de braize.fr, qui passe la réponse à /auth/google/callback. Vaut aussi pour les apps déjà installées. */
const retourGoogle = (env, url) => env.GOOGLE_RETOUR || url.origin + '/auth/google/callback';
const googleOn = env => !!(env.GOOGLE_CLIENT_ID && env.GOOGLE_CLIENT_SECRET);
/* L'état envoyé à Google est signé, pas enregistré.
   how : « w » + empreinte (site), « a » + empreinte (app), vide (app installée avant le 29/12/2026). */
const stateSig = async (env, x) => hex(await crypto.subtle.sign('HMAC', await crypto.subtle.importKey('raw', new TextEncoder().encode('etat-google:' + env.GOOGLE_CLIENT_SECRET), { name: 'HMAC', hash: 'SHA-256' }, false, ['sign']), new TextEncoder().encode(x)));
async function newState(env, how) { const x = Date.now() + 600e3 + '.' + rnd(16) + '.' + how; return x + '.' + await stateSig(env, x); }
async function readState(env, st) {
  const m = String(st).match(/^((\d{13})\.[0-9a-f]{32}\.((?:[wa][0-9a-f]{64})?))\.([0-9a-f]{64})$/);
  return m && +m[2] > Date.now() && same(m[4], await stateSig(env, m[1])) ? m[3] || 'x' : null;
}
const ticketKey = t => /^[0-9a-f]{64}$/.test(String(t || '')) ? 'tk:' + t : null;
/* Déjà inscrit : on ouvre la session. Sinon un ticket de 15 minutes, le temps de choisir un pseudo ou de donner son mot de passe. */
async function socialSignIn(env, x) {
  const known = await findAccount(env, x.prov, x.sub), user = known ? await getUser(env, known) : null;
  if (user) {
    if (await limited(env, 'ses:' + user.u, 30, 86400)) return { error: 'Trop de connexions aujourd\'hui sur ce compte. Réessaie demain.' };
    if (x.rt && user.apple) await saveAccount(env, { ...user, apple: { ...user.apple, rt: x.rt, aud: x.aud } }, { was: user });
    return { token: await newSession(env, user.u), user: pub(user) };
  }
  const e = normEmail(x.email), email = EMAIL.test(e) ? e : '', name = bad(x.name) ? '' : String(x.name || '').trim().slice(0, 40), ticket = rnd(32);
  const o = email ? await findAccount(env, 'email', email) : null, owner = o && await getUser(env, o) ? o : null;
  await env.KV.put('tk:' + ticket, JSON.stringify({ ...x, email, name, owner }), { expirationTtl: 900 });
  return owner ? { ticket, need: 'pass', email } : { ticket, need: 'pseudo', name };
}
/* Rend null si ce compte Apple ou Google vient d'être relié à quelqu'un d'autre. */
async function linkSocial(env, user, t) {
  const usr = { ...user, [t.prov]: { sub: t.sub, email: t.email || '', ...(t.rt ? { rt: t.rt, aud: t.aud } : {}) } };
  return await saveAccount(env, usr, { was: user }) ? usr : null;
}
const unb64 = s => { const b = String(s).replace(/-/g, '+').replace(/_/g, '/'); return Uint8Array.from(atob(b + '='.repeat((4 - b.length % 4) % 4)), c => c.charCodeAt(0)); };
const b64 = x => btoa(String.fromCharCode(...(typeof x === 'string' ? new TextEncoder().encode(x) : new Uint8Array(x)))).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
const APPLE_APPS = env => String(env.APPLE_APPS || (env.PROCHES === '1' ? 'com.nathfun.sport,com.nathfun.solo' : 'com.nathfun.carnettest')).split(',');
/* Vérifie le jeton d'identité d'Apple : signature avec les clés publiques d'Apple, émetteur, app, date et nonce. */
async function appleIdentity(env, token, nonce) {
  const no = { error: 'Connexion avec Apple refusée. Réessaie.' };
  try {
    const [h, c, sig] = String(token || '').split('.'), dec = x => JSON.parse(new TextDecoder().decode(unb64(x))), head = dec(h), info = dec(c);
    if (head.alg !== 'RS256') return no;
    const kr = await fetch('https://appleid.apple.com/auth/keys'); if (!kr.ok) return { error: 'Apple ne répond pas. Réessaie dans un instant.' };
    const jwk = ((await kr.json()).keys || []).find(k => k.kid === head.kid); if (!jwk) return no;
    const alg = { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, key = await crypto.subtle.importKey('jwk', { kty: jwk.kty, n: jwk.n, e: jwk.e }, alg, false, ['verify']);
    if (!await crypto.subtle.verify(alg, key, unb64(sig), new TextEncoder().encode(h + '.' + c))) return no;
    const want = hex(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(String(nonce || ''))));
    if (info.iss !== 'https://appleid.apple.com' || !(APPLE_APPS(env).includes(info.aud) || (env.APPLE_WEB && info.aud === env.APPLE_WEB)) || !(+info.exp * 1000 > Date.now()) || !info.sub || String(nonce || '').length < 16 || info.nonce !== want) return no;
    if (!await once(env, 'an:' + want, 86400)) return no;
    return { sub: String(info.sub), aud: info.aud, email: info.email || '', verified: info.email_verified === true || info.email_verified === 'true' };
  } catch (_) { return no; }
}
/* Apple demande de révoquer sa connexion quand un compte est supprimé. Il faut une clé « Sign in with Apple » (secrets APPLE_KEY, APPLE_KEY_ID, APPLE_TEAM). Sans elle, la connexion marche mais rien n'est révoqué. */
async function appleCall(env, path, aud, extra) {
  if (!env.APPLE_KEY || !env.APPLE_KEY_ID || !env.APPLE_TEAM) return null;
  try {
    const now = Math.floor(Date.now() / 1000), alg = { name: 'ECDSA', namedCurve: 'P-256' }, der = unb64(env.APPLE_KEY.replace(/-----[^-]+-----/g, '').replace(/\s/g, ''));
    const key = await crypto.subtle.importKey('pkcs8', der, alg, false, ['sign']), part = b64(JSON.stringify({ alg: 'ES256', kid: env.APPLE_KEY_ID })) + '.' + b64(JSON.stringify({ iss: env.APPLE_TEAM, iat: now, exp: now + 300, aud: 'https://appleid.apple.com', sub: aud }));
    const sig = await crypto.subtle.sign({ name: 'ECDSA', hash: 'SHA-256' }, key, new TextEncoder().encode(part));
    return await fetch('https://appleid.apple.com' + path, { method: 'POST', headers: { 'Content-Type': 'application/x-www-form-urlencoded' }, body: new URLSearchParams({ client_id: aud, client_secret: part + '.' + b64(sig), ...extra }) });
  } catch (_) { return null; }
}
async function appleRefresh(env, code, aud) { if (!code) return ''; const r = await appleCall(env, '/auth/token', aud, { code: String(code), grant_type: 'authorization_code' }); return r && r.ok ? (await r.json().catch(() => ({}))).refresh_token || '' : ''; }

/* La clé des déploiements (DEPLOY_KEY, une par serveur) : seulement des contrôles, qui ne rendent que des nombres et des oui/non.
   Elle n'ouvre aucun compte, pas même celui de l'administrateur. */
async function deployRoute(env, req, p, body) {
  if (req.method === 'POST' && p === '/admin/etats') return json(req, await moveState(env, body.cursor, body.back === true));
  const at = req.method + ' ' + p, no = json(req, { error: 'interdit avec cette clé' }, 403);
  if (at === 'POST /admin/migrate') { const r = await migrate(env, body.cursor); return json(req, r, r.error ? 400 : 200); }
  if (at === 'GET /admin/push-check') return json(req, { push: await checkKey(env, APPLE_APPS(env)[0]) });
  if (at === 'GET /admin/accounts') { const r = await listAccounts(env, { since: Date.now() - 7 * 86400e3 }); return json(req, { total: r.total, recent: r.recent, found: r.found, page: r.users.length }); }
  if (at === 'GET /admin/coach-check') return json(req, { ready: !!(env.ANTHROPIC_API_KEY && env.COACH), open: env.COACH_OPEN === '1' });
  if (at === 'GET /admin/strava-check') {
    const a = await env.KV.get('meta:admin'), x = a && await getUser(env, a), s = x && await solo(env, x, '/strava/status'), out = { connected: !!(s && s.connected) };
    const L = ((x && await env.KV.get(stKey(a), 'json')) || {}).data?.log || [];
    for (const k of ['run', 'bike']) {
      const l = L.filter(l => l && l.src === 'strava' && l.kind === k).sort((m, n) => n.start - m.start)[0], id = l && String(l.id).replace('strava_', '');
      const d = /^\d{1,20}$/.test(id || '') ? await actDetail(env, a, id) || await soloDetail(env, x, a, id) : null, has = v => (v || []).length > 1;
      out[k] = !l ? 'aucune sortie' : !d ? 'erreur' : { carte: has(d.s.ll), cardio: has(d.s.hr), vitesse: has(d.s.v), altitude: has(d.s.alt), puissance: has(d.s.w), temps: !!(d.splits || []).length, efforts: !!(d.efforts || []).length };
    }
    return json(req, out);
  }
  return no;
}
async function whoAmI(env, req) {
  const key = (req.headers.get('Authorization') || '').replace(/^Bearer\s+/i, '');
  if (!key) return null;
  if (env.SYNC_KEY && env.SYNC_KEY.length >= 16 && same(key, env.SYNC_KEY)) { const a = await env.KV.get('meta:admin'); return { u: a || LEG, t: Infinity }; }
  if (!/^[0-9a-f]{64}$/.test(key)) return null;
  const s = await env.KV.get('s:' + key, 'json'); return s ? { u: s.u, t: s.t || 0, r: s.r || 0, key } : null;
}
async function copyLegacy(env, u) {
  const st = await env.KV.get('state'); if (st) await env.KV.put(stKey(u), st);
  let cursor, n = 0;
  do { const r = await env.KV.list({ prefix: 'm:', cursor }); for (const k of r.keys) { const id = k.name.slice(2); if (id.includes(':')) continue; const v = await env.KV.getWithMetadata(k.name, 'arrayBuffer'); if (v.value) { await env.KV.put(mKey(u, id), v.value, { metadata: v.metadata }); n++; } } cursor = r.list_complete ? null : r.cursor; } while (cursor);
  const sv = await env.KV.get('strava', 'json'); if (sv) { await env.KV.put(svKey(u), JSON.stringify(sv)); if (sv.athlete_id) await env.KV.put('sa:' + sv.athlete_id, u); }
  return n;
}
async function listMedia(env, u) {
  const out = [], prefix = u === LEG ? 'm:' : 'm:' + u + ':'; let cursor;
  do { const r = await env.KV.list({ prefix, cursor }); for (const k of r.keys) { const id = k.name.slice(prefix.length); if (id.includes(':')) continue; out.push({ uid: id, ...(k.metadata || {}) }); } cursor = r.list_complete ? null : r.cursor; } while (cursor);
  return out;
}

/* ---------- amis, profil public, fil ---------- */
const PRIV0 = { vis: 'friends', share: { gym: true, run: true, bike: true, loads: true, prs: true, rank: true }, bio: '' };
const getPriv = async (env, u) => { const p = await env.KV.get('p:' + u, 'json'); return { ...PRIV0, ...(p || {}), share: { ...PRIV0.share, ...((p || {}).share || {}) } }; };
const LINKS = ['friends', 'in', 'out', 'following', 'followers', 'blocked', 'blockedBy'];
const fullF = f => ({ friends: [], in: [], out: [], following: [], followers: [], blocked: [], blockedBy: [], ...(f || {}) });
const getF = async (env, u) => fullF(await getLive(env, 'f:' + u));
/* Les liens de plusieurs personnes en une fois : { pseudo: liens }. */
const getFs = async (env, L) => { const m = await getLives(env, L.map(u => 'f:' + u)); return Object.fromEntries(L.map(u => [u, fullF(m.get('f:' + u))])); };
const putFs = (env, all) => putLives(env, Object.fromEntries(Object.entries(all).map(([u, f]) => ['f:' + u, f])));
/* Deux personnes deviennent amies, des deux côtés, et les demandes en attente entre elles disparaissent. */
function pair(A, a, B, b) {
  for (const [F, o] of [[A, b], [B, a]]) { F.in = without(F.in, o); F.out = without(F.out, o); if (!F.friends.includes(o)) F.friends.push(o); }
}
const without = (a, x) => (a || []).filter(y => y !== x);
/* Mes liens. Une acceptation autrefois perdue en route se répare ici : j'ai demandé, l'autre me compte déjà parmi ses amis. */
async function mended(env, me) {
  const A = await getF(env, me); if (!A.out.length) return A;
  const G = await getFs(env, A.out), fix = {};
  for (const o in G) if (G[o].friends.includes(me) && !cut(A, o)) { pair(A, me, G[o], o); fix[o] = G[o]; }
  if (Object.keys(fix).length) await putFs(env, { ...fix, [me]: A });
  return A;
}
/* Blocage dans un sens ou dans l'autre : les deux personnes ne se voient plus. */
const cut = (F, o) => F.blocked.includes(o) || F.blockedBy.includes(o);
async function canSee(env, viewer, owner, priv, links) {
  if (viewer === owner) return true; priv = priv || await getPriv(env, owner);
  if (priv.banned || priv.vis === 'private') return false;
  const F = links || await getF(env, owner); if (cut(F, viewer)) return false;
  return priv.vis === 'public' || F.friends.includes(viewer);
}
/* Salle : chaîne + club, et index « g:<clé> » des membres de chaque club. */
const slug = x => String(x || '').toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '').replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '').slice(0, 60);
const gymKey = g => g && g.chain ? 'g:' + slug(g.chain) + '|' + slug(g.club) : '';
async function gymIndex(env, u, oldG, newG) {
  const a = gymKey(oldG), b = gymKey(newG); if (a === b) return;
  if (a) { const L = without((await env.KV.get(a, 'json')) || [], u); if (L.length) await env.KV.put(a, JSON.stringify(L)); else await env.KV.delete(a); }
  if (b) { const L = (await env.KV.get(b, 'json')) || []; if (!L.includes(u)) { L.push(u); await env.KV.put(b, JSON.stringify(L.slice(-2000))); } }
}
const relOf = (F, o) => F.blocked.includes(o) ? 'blocked' : F.friends.includes(o) ? 'friend' : F.out.includes(o) ? 'out' : F.in.includes(o) ? 'in' : F.following.includes(o) ? 'following' : 'none';
const kindOf = l => l.kind === 'run' ? 'run' : l.kind === 'bike' ? 'bike' : 'gym';
const PHID = /^[0-9a-f]{24}$/;
function summary(l, sh, stripped = false) {
  const k = kindOf(l); if (l.hide || !sh[k]) return null;
  const o = { id: l.id, kind: k, name: String(l.name || '').slice(0, 80), start: l.start, end: l.end };
  if (k === 'gym') {
    const ex = l.ex || [], sets = ex.reduce((a, e) => a + (e.sets || []).filter(x => x.t !== 'e').length, 0);
    Object.assign(o, { nex: ex.length, nsets: sets, feel: l.feel || '', exos: ex.slice(0, 15).map(e => { const w = (e.sets || []).filter(x => x.t !== 'e'); const b = w.reduce((m, x) => (+String(x.kg).replace(',', '.') || 0) > m.kg ? { kg: +String(x.kg).replace(',', '.') || 0, r: x.r } : m, { kg: 0, r: 0 }); return sh.loads ? { i: String(e.id || ''), n: e.n, best: b.kg ? b.kg + ' kg × ' + (b.r || '?') : '', sets: w.length, s: w.slice(0, 12).map(x => ({ kg: +String(x.kg || 0).replace(',', '.') || 0, r: +x.r || 0, t: x.t || '' })) } : { i: String(e.id || ''), n: e.n, sets: w.length }; }) });
    if (sh.loads) o.vol = Math.round(l.vol || 0); if (sh.prs) o.prs = (l.prs || []).slice(0, 6);
  } else Object.assign(o, { km: l.km, sec: l.sec, pace: l.pace || null, kmh: l.kmh || null, elev: l.elev || 0, src: l.src || '' });
  // texte et photos ajoutés exprès pour le fil (la note privée de la séance n'est jamais envoyée)
  const P = l.pub || {}, tx = String(P.txt || '').trim().slice(0, 500), ph = (Array.isArray(P.ph) ? P.ph : []).filter(x => PHID.test(x)).slice(0, 4);
  if (!stripped) { if (tx && !bad(tx)) o.txt = tx; if (ph.length) o.ph = ph; }
  return o;
}
async function actsOf(env, owner, n = 30, keep = null) {
  const st = await env.KV.get(stKey(owner), 'json'), priv = await getPriv(env, owner);
  const log = ((st && st.data && st.data.log) || []).filter(l => !keep || keep(l)).sort((a, b) => b.start - a.start || (a.id < b.id ? -1 : 1));
  const out = []; for (const l of log) { const s = summary(l, priv.share, (priv.hid || []).includes(l.id)); if (s) out.push(s); if (out.length >= n) break; }
  return out;
}
/* Retient où j'ai réagi, pour pouvoir tout effacer avec le compte. */
async function mark(env, u, k) { const L = (await env.KV.get('rx:' + u, 'json')) || []; if (!L.includes(k)) { L.push(k); await env.KV.put('rx:' + u, JSON.stringify(L.slice(-3000))); } }
const names = new Map();
async function nameOf(env, u) { if (names.has(u)) return names.get(u); const x = await quickAccount(env, u); const n = x ? x.name : u; names.set(u, n); return n; }
async function notify(env, to, n) { if (!to || to === n.from) return; const L = (await getLive(env, 'n:' + to)) || []; L.unshift({ ...n, t: Date.now() }); await putLives(env, { ['n:' + to]: L.slice(0, 60) }); }
/* Demande d'ami reçue ou acceptée : une vraie notification sur l'iPhone, même app fermée. Trois par heure au plus entre deux personnes. */
async function tellFriend(env, to, type, from, name) {
  if (await limited(env, 'pf:' + from + ':' + to, 3, 3600)) return;
  await pushPhone(env, to, { id: type + '-' + from, data: { k: 'ami', type, u: from }, ...(type === 'req' ? { title: 'Nouvelle demande d\'ami', body: name + ' veut être ton ami' } : { title: 'Demande acceptée', body: name + ' a accepté ta demande d\'ami' }) });
}
async function withReacts(env, viewer, owner, acts) {
  return Promise.all(acts.map(async a => { const r = (await env.KV.get('r:' + owner + ':' + a.id, 'json')) || { likes: [], comments: [] }; return { ...a, owner, likes: r.likes.length, liked: r.likes.includes(viewer), comments: r.comments.length }; }));
}

/* ---------- plats partagés ----------
   d:<id> le plat · du:<pseudo> les identifiants de ses plats · dp:<date inversée>:<id> l'index public (résumé en métadonnées)
   r:<pseudo>:d_<id> les j'aime · ph:<pseudo>:<id> les photos · rc:<type>:<pseudo>:<id> qui a signalé quoi */
const MEALS = ['matin', 'midi', 'collation', 'soir'], HIDE_AT = 3, STRIKES = 3;
const num = (v, max) => { const x = Math.round(+v || 0); return x > 0 ? Math.min(x, max) : 0; };
const cleanS = (v, n) => String(v || '').replace(/[\u0000-\u001f\u200b-\u200f\u202a-\u202e]/g, ' ').replace(/\s+/g, ' ').trim().slice(0, n);
function readDish(b) {
  const d = { n: cleanS(b.n, 60), min: num(b.min, 600), por: num(b.por, 20) || 1, kcal: num(b.kcal, 4000), p: num(b.p, 400), g: num(b.g, 600), l: num(b.l, 400), w: num(b.w, 5000),
    when: (Array.isArray(b.when) ? b.when : []).filter(x => MEALS.includes(x)), vis: ['public', 'friends'].includes(b.vis) ? b.vis : 'friends', ph: PHID.test(b.ph) ? b.ph : '',
    items: (Array.isArray(b.items) ? b.items : []).slice(0, 30).map(x => ({ n: cleanS(x && x.n, 60), g: num(x && x.g, 5000) })).filter(x => x.n && x.g),
    steps: (Array.isArray(b.steps) ? b.steps : []).slice(0, 15).map(x => cleanS(x, 400)).filter(Boolean) };
  if (d.n.length < 3) return { error: 'Donne un nom à ton plat.' };
  if (!d.items.length) return { error: 'Ajoute au moins un ingrédient.' };
  if (!d.when.length) d.when = ['midi', 'soir'];
  const all = [d.n, ...d.items.map(x => x.n), ...d.steps].join(' \n ');
  if (bad(all)) return { error: 'Ce plat contient des mots interdits.' };
  if (/https?:|www\.|\b[a-z0-9-]+\.(com|fr|net|io|shop|store)\b/i.test(all)) return { error: 'Les liens ne sont pas autorisés dans un plat.' };
  return { d };
}
/* Coupe un texte à n octets : les métadonnées d'une clé sont limitées à 1024. */
const clipB = (s, n) => { let o = '', c = 0; for (const ch of s) { c += new TextEncoder().encode(ch).length; if (c > n) break; o += ch; } return o; };
const dpKey = d => 'dp:' + String(9999999999999 - d.t).padStart(13, '0') + ':' + d.id;
let pubCache = { t: 0, L: [] };
async function index(env, d, likes) {
  pubCache.t = 0;
  if (d.vis !== 'public' || d.hidden) return env.KV.delete(dpKey(d));
  await env.KV.put(dpKey(d), '1', { metadata: { u: d.u, n: clipB(d.n, 200), k: d.kcal, p: d.p, m: d.min, w: d.when.map(x => x[0] === 'm' ? x.slice(0, 2) : x[0]).join(','), ph: d.ph, l: likes, i: clipB(d.items.map(x => x.n).join('|'), 420) } });
}
/* Les 1000 plats publics les plus récents, gardés 30 s en mémoire : lister coûte cher, lire est gratuit. */
async function pubList(env) {
  if (Date.now() - pubCache.t < 30000) return pubCache.L;
  const r = await env.KV.list({ prefix: 'dp:', limit: 1000 });
  pubCache = { t: Date.now(), L: r.keys.map(k => ({ id: k.name.split(':')[2], t: 9999999999999 - +k.name.split(':')[1], ...(k.metadata || {}) })) }; return pubCache.L;
}
const dishR = async (env, d) => (await env.KV.get('r:' + d.u + ':d_' + d.id, 'json')) || { likes: [], comments: [] };
async function seeDish(env, me, d, admin) {
  if (!d) return false; if (d.u === me || admin) return true; if (d.hidden) return false;
  const F = await getF(env, me); if (cut(F, d.u) || (await getPriv(env, d.u)).banned) return false;
  return d.vis === 'public' || F.friends.includes(d.u);
}
async function dropDish(env, d) {
  if (d.ph) await env.KV.delete('ph:' + d.u + ':' + d.ph);
  await Promise.all([env.KV.delete('d:' + d.id), env.KV.delete(dpKey(d)), env.KV.delete('r:' + d.u + ':d_' + d.id), env.KV.put('du:' + d.u, JSON.stringify(without((await env.KV.get('du:' + d.u, 'json')) || [], d.id)))]); pubCache.t = 0;
}
const dishCard = d => ({ id: d.id, u: d.u, by: d.by, n: d.n, kcal: d.kcal, p: d.p, min: d.min, ph: d.ph, likes: d.likes, it: d.items.map(x => x.n) });
const dishOut = async (env, me, d) => { const r = await dishR(env, d); return { ...d, by: await nameOf(env, d.u), likes: r.likes.length, liked: r.likes.includes(me), mine: d.u === me }; };
/* Modération sans intervention : au 3e signalement de personnes différentes, le contenu est masqué en attendant une décision. */
async function countReport(env, type, o, id, by) {
  const k = 'rc:' + type + ':' + o + ':' + id, c = (await env.KV.get(k, 'json')) || { by: [], ok: false };
  if (!c.by.includes(by)) c.by.push(by); await env.KV.put(k, JSON.stringify(c), { expirationTtl: 180 * 86400 });
  return !c.ok && c.by.length >= HIDE_AT;
}
async function setHidden(env, type, o, id, on) {
  if (type === 'dish') { const d = await env.KV.get('d:' + id, 'json'); if (!d) return; d.hidden = on; await env.KV.put('d:' + id, JSON.stringify(d)); await index(env, d, (await dishR(env, d)).likes.length); }
  else if (type === 'act') { const raw = (await env.KV.get('p:' + o, 'json')) || {}, L = without(raw.hid, id); if (on) L.push(id); await env.KV.put('p:' + o, JSON.stringify({ ...raw, hid: L.slice(-300) })); }
}

/* ---------- notifications (Web Push) : fin de repos même app fermée ---------- */
const b64u = buf => btoa(String.fromCharCode(...new Uint8Array(buf))).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
async function getVapid(env) {
  let v = await env.KV.get('vapid', 'json'); if (v) return v;
  const kp = await crypto.subtle.generateKey({ name: 'ECDSA', namedCurve: 'P-256' }, true, ['sign', 'verify']);
  v = { pub: b64u(await crypto.subtle.exportKey('raw', kp.publicKey)), jwk: await crypto.subtle.exportKey('jwk', kp.privateKey) };
  await env.KV.put('vapid', JSON.stringify(v)); return v;
}
async function sendPush(env, sub) {
  const v = await getVapid(env), aud = new URL(sub.endpoint).origin, enc = o => b64u(new TextEncoder().encode(JSON.stringify(o)));
  const head = enc({ typ: 'JWT', alg: 'ES256' }) + '.' + enc({ aud, exp: Math.floor(Date.now() / 1000) + 12 * 3600, sub: 'https://nathfun.github.io/carnet-sport/' });
  const key = await crypto.subtle.importKey('jwk', v.jwk, { name: 'ECDSA', namedCurve: 'P-256' }, false, ['sign']);
  const sig = b64u(await crypto.subtle.sign({ name: 'ECDSA', hash: 'SHA-256' }, key, new TextEncoder().encode(head)));
  return fetch(sub.endpoint, { method: 'POST', headers: { TTL: '120', Urgency: 'high', Topic: 'rest', Authorization: `vapid t=${head}.${sig}, k=${v.pub}`, 'Content-Length': '0' } });
}
async function pushAll(env, u) {
  const L = (await env.KV.get('push:' + u, 'json')) || []; if (!L.length) return 0;
  const keep = []; let n = 0;
  for (const sub of L) { try { const r = await sendPush(env, sub); if (r.status === 404 || r.status === 410) continue; if (r.ok) n++; keep.push(sub); } catch (e) { keep.push(sub); } }
  if (keep.length !== L.length) await env.KV.put('push:' + u, JSON.stringify(keep));
  return n;
}
export { CoachMeter, Limiter };
export class PushTimer {
  constructor(state, env) { this.state = state; this.env = env; }
  async fetch(req) {
    const b = await req.json().catch(() => ({}));
    if (b.op === 'schedule') { await this.state.storage.put('u', b.u); await this.state.storage.setAlarm(b.at); return new Response('ok'); }
    await this.state.storage.deleteAlarm(); return new Response('ok');
  }
  async alarm() { const u = await this.state.storage.get('u'); if (u) await pushAll(this.env, u); }
}

export default {
  async fetch(req, env, ctx) {
    env = withStore(env);
    FREE = closed(env) && env.PREMIUM !== 'payant'; SINCE = closed(env) && !FREE ? Date.parse(env.PREMIUM_DEPUIS || '') || 0 : 0;
    if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: cors(req) });
    const url = new URL(req.url), p = url.pathname.replace(/\/+$/, '') || '/';
    if (p === '/') return json(req, { ok: true, app: 'carnet-sport-sync', strava: !!env.STRAVA_CLIENT_ID });

    if ((p === '/confidentialite' || p === '/conditions') && req.method === 'GET') return new Response(LEGAL[p.slice(1)].replaceAll('__APP__', env.APP_NAME || 'Braize').replaceAll('__CONTACT__', env.CONTACT || 'bouton « Signaler un problème » dans les Réglages de l\'app'), { headers: { 'Content-Type': 'text/html; charset=utf-8', 'X-Content-Type-Options': 'nosniff' } });

    // ---- Strava : routes publiques (appelées par Strava, pas par l'app) ----
    if (p === '/strava/webhook' && req.method === 'GET') {
      if (!env.SYNC_KEY || url.searchParams.get('hub.verify_token') !== await verifyToken(env)) return new Response('refusé', { status: 403 });
      return Response.json({ 'hub.challenge': url.searchParams.get('hub.challenge') });
    }
    if (p === '/strava/webhook' && req.method === 'POST') {
      const ev = await req.json().catch(() => null);
      let wu = ev ? await env.KV.get('sa:' + ev.owner_id) : null;
      if (ev && !wu) { const t = await env.KV.get('strava', 'json'); if (t && String(t.athlete_id) === String(ev.owner_id) && !(await env.KV.get('meta:admin'))) wu = LEG; }
      if (ev && wu) {
        if (ev.object_type === 'activity') ctx.waitUntil((async () => {
          if (ev.aspect_type === 'delete') { /* n'importe qui peut appeler cette adresse : on ne supprime que si Strava confirme */
            const tk = await stravaToken(env, wu); if (!tk) return;
            const c = await fetch('https://www.strava.com/api/v3/activities/' + encodeURIComponent(String(ev.object_id)), { headers: { Authorization: 'Bearer ' + tk } });
            return c.status === 404 ? addToState(env, wu, [], ['strava_' + ev.object_id]) : 0;
          }
          const a = await fetchActivity(env, wu, ev.object_id); if (a) await addToState(env, wu, [toEntry(a)]);
        })());
        if (ev.object_type === 'athlete' && ev.updates && String(ev.updates.authorized) === 'false') ctx.waitUntil((async () => {
          const tk = await stravaToken(env, wu); if (tk && (await fetch('https://www.strava.com/api/v3/athlete', { headers: { Authorization: 'Bearer ' + tk } })).status !== 401) return;
          await Promise.all([env.KV.delete(svKey(wu)), env.KV.delete('sa:' + ev.owner_id)]);
        })());
      }
      return new Response('ok');
    }
    if (p === '/strava/callback') {
      const st = url.searchParams.get('state') || '', code = url.searchParams.get('code'), su = st && await env.KV.get('stravastate:' + st);
      if (!su) return page('Lien expiré', "Relance la connexion Strava depuis l'app.");
      await env.KV.delete('stravastate:' + st);
      if (!code) return page('Connexion annulée', "Strava n'a pas été connecté.");
      if (!/activity:read/.test(url.searchParams.get('scope') || '')) return page('Autorisation incomplète', "Coche bien l'accès à tes activités, puis recommence.");
      const r = await fetch('https://www.strava.com/oauth/token', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ client_id: env.STRAVA_CLIENT_ID, client_secret: env.STRAVA_CLIENT_SECRET, code, grant_type: 'authorization_code' }) });
      if (!r.ok) return page('Erreur Strava', r.status === 403 ? 'Strava refuse ce compte : l\'application Strava de Nathan n\'accepte pas encore d\'autres comptes (limite d\'athlètes).' : 'La connexion a échoué, réessaie dans un instant.');
      const t = await r.json();
      if (t.athlete && t.athlete.id) { const prev = await env.KV.get('sa:' + t.athlete.id); if (prev && prev !== su) return page('Compte Strava déjà utilisé', 'Ce compte Strava est déjà relié à un autre profil.'); await env.KV.put('sa:' + t.athlete.id, su); }
      await env.KV.put(svKey(su), JSON.stringify({ access_token: t.access_token, refresh_token: t.refresh_token, expires_at: t.expires_at, scope: url.searchParams.get('scope') || '', athlete_id: t.athlete && t.athlete.id, name: t.athlete ? (t.athlete.firstname || '') + ' ' + (t.athlete.lastname || '') : '' }));
      const hook = await ensureWebhook(env, url.origin);
      const n = await backfill(env, su);
      return page('Strava connecté ✓', `${n > 0 ? n + ' sortie(s) ajoutée(s). ' : ''}${hook ? 'Tes prochaines courses et sorties vélo arriveront toutes seules dans l\'app.' : 'Les nouvelles sorties seront récupérées à chaque ouverture de l\'app.'}`);
    }

    // ---- App Store : Apple prévient des renouvellements, remboursements et paiements refusés. Seule sa signature compte. ----
    if (p === '/apple/achats' && req.method === 'POST') {
      const n = await readNotice(((await req.json().catch(() => null)) || {}).signedPayload, buyOpts(env)); if (!n) return json(req, { error: 'signature refusée' }, 400);
      if (n.none) return json(req, { ok: true });
      const r = await track(env, n.t, '', n.grace), x = r.u && await getUser(env, r.u);
      if (x && (r.premium || (x.premium && x.premium.tx === String(n.t.originalTransactionId)))) await setPremium(env, x, r.premium);
      return json(req, { ok: true });
    }

    // ---- comptes : routes publiques ----
    const saving = p === '/state' && req.method === 'PUT', body = !saving && ['POST', 'PUT'].includes(req.method) && !p.startsWith('/media') ? await req.clone().json().catch(() => ({})) : {};
    if (p === '/auth/status' && req.method === 'GET') { const c = !(await env.KV.get('meta:admin')); return json(req, { claimable: c && !closed(env), open: c && env.DEV === '1', inviteOnly: false, google: googleOn(env), apple: true, site: env.SITE || '', appleWeb: env.APPLE_WEB || '' }); }
    if (p === '/auth/claim' && req.method === 'POST') {
      if (await env.KV.get('meta:admin')) return json(req, { error: 'Le compte administrateur existe déjà.' }, 409);
      if (env.DEV !== '1' && !same(String(body.key || ''), env.DEPLOY_KEY || env.SYNC_KEY)) return json(req, { error: 'Clé de synchro incorrecte.' }, 403);
      const r = await createUser(env, { ...body, admin: true }); if (r.error) return json(req, r, 400);
      const n = await copyLegacy(env, r.user.u);
      await env.KV.put('meta:admin', r.user.u);
      return json(req, { token: await newSession(env, r.user.u), user: pub(r.user), media: n });
    }
    if (p === '/auth/register' && req.method === 'POST') {
      /* Inscription libre ; un lien d'invitation reste possible pour relier à l'ami qui invite. */
      const code = String(body.invite || '').toLowerCase().replace(/[^a-z0-9]/g, ''), inv = /^[a-z0-9]{6,20}$/.test(code) ? await env.KV.get('inv:' + code, 'json') : null;
      /* Chaque essai compte, réussi ou non. */
      if (await limited(env, 'rr:' + netOf(req), 12, 3600)) return json(req, { error: 'Trop d\'essais depuis ce réseau. Réessaie dans une heure.' }, 429);
      const r = await createUser(env, { ...body, admin: false, needEmail: true, by: inv && inv.uses > 0 ? inv.by : '' }); if (r.error) return json(req, r, 400);
      later(ctx, sendConfirm(env, url, r.user, r.user.email));
      if (inv && inv.uses > 0) {
        inv.uses--; await env.KV.put('inv:' + code, JSON.stringify(inv), { expirationTtl: Math.max(60, Math.round((inv.exp - Date.now()) / 1000)) });
      }
      return json(req, { token: await newSession(env, r.user.u), user: pub(r.user) });
    }
    /* Connexion avec Google : l'app ouvre /auth/google/start, Google revient sur /auth/google/callback,
       puis on renvoie vers antares://auth?c=… : l'app échange ce code contre sa session (/auth/web).
       Depuis le site (env.SITE), on renvoie vers le site avec un code valable une minute et une seule fois. Il ne marche
       qu'avec le secret gardé par le navigateur qui a commencé (web = son empreinte) : le jeton ne passe jamais dans une adresse. */
    if (p === '/auth/google/start' && req.method === 'GET') {
      if (!googleOn(env)) return page('Connexion Google', 'La connexion avec Google n\'est pas encore activée sur ce serveur.');
      const print = k => { const v = url.searchParams.get(k) || ''; return /^[0-9a-f]{64}$/.test(v) ? v : ''; };
      const st = await newState(env, env.SITE && print('web') ? 'w' + print('web') : print('app') ? 'a' + print('app') : '');
      const q = new URLSearchParams({ client_id: env.GOOGLE_CLIENT_ID, redirect_uri: retourGoogle(env, url), response_type: 'code', scope: 'openid email profile', state: st, prompt: 'select_account' });
      return Response.redirect('https://accounts.google.com/o/oauth2/v2/auth?' + q, 302);
    }
    if (p === '/auth/google/callback' && req.method === 'GET' && googleOn(env)) {
      const st = url.searchParams.get('state') || '', code = url.searchParams.get('code') || '', from = await readState(env, st) || '', site = from[0] === 'w';
      const back = async o => {
        /* App : un code à usage unique, qui ne marche qu'avec le secret gardé par l'app. La clé de session ne passe plus dans une adresse. */
        if (from[0] === 'a' && !o.error) { const c = rnd(32); await env.KV.put('web:' + c, JSON.stringify({ r: o, h: from.slice(1) }), { expirationTtl: 60 }); o = { c }; }
        if (!env.SITE || !site) return new Response(null, { status: 302, headers: { Location: 'antares://auth?' + new URLSearchParams(o) } });
        let q = { e: o.need || 'refus' };
        if (o.token) { const c = rnd(32); await env.KV.put('web:' + c, JSON.stringify({ r: { token: o.token }, h: from.slice(1) }), { expirationTtl: 60 }); q = { c }; }
        return new Response(null, { status: 302, headers: { Location: env.SITE + '/api/entree?' + new URLSearchParams(q), 'Cache-Control': 'no-store', 'Referrer-Policy': 'no-referrer' } });
      };
      if (!from) return back({ error: 'Session expirée, réessaie.' });
      if (!code) return back({ error: 'Connexion annulée.' });
      const tr = await fetch('https://oauth2.googleapis.com/token', { method: 'POST', headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
        body: new URLSearchParams({ code, client_id: env.GOOGLE_CLIENT_ID, client_secret: env.GOOGLE_CLIENT_SECRET, redirect_uri: retourGoogle(env, url), grant_type: 'authorization_code' }) });
      const tj = await tr.json().catch(() => ({})); if (!tj.id_token) return back({ error: 'Google a refusé la connexion.' });
      let info; try { const b = tj.id_token.split('.')[1].replace(/-/g, '+').replace(/_/g, '/'); info = JSON.parse(decodeURIComponent(escape(atob(b + '='.repeat((4 - b.length % 4) % 4))))); } catch (_) { return back({ error: 'Réponse de Google illisible.' }); }
      if (info.aud !== env.GOOGLE_CLIENT_ID || !info.sub || !String(info.iss || '').includes('accounts.google.com')) return back({ error: 'Réponse de Google invalide.' });
      if (!(+info.exp * 1000 > Date.now())) return back({ error: 'Réponse de Google expirée, réessaie.' });
      const r = await socialSignIn(env, { prov: 'google', sub: String(info.sub), email: info.email_verified ? info.email : '', name: info.given_name || info.name });
      return back(r.token ? { token: r.token } : r);
    }
    if (p === '/auth/web' && req.method === 'POST') {
      const c = String(body.c || ''), w = /^[0-9a-f]{64}$/.test(c) ? await take(env, 'web:' + c) : null; if (!w) return json(req, { error: 'Lien expiré, recommence la connexion.' }, 410);
      if (!same(await sha(String(body.n || '')), w.h)) return json(req, { error: 'Connexion commencée dans un autre navigateur.' }, 403);
      return json(req, w.r);
    }
    /* Connexion avec Apple : l'app envoie le jeton signé par Apple, vérifié ici (signature, app, date, usage unique). */
    if (p === '/auth/apple' && req.method === 'POST') {
      if (await limited(env, 'ap:' + netOf(req), 40, 3600)) return json(req, { error: 'Trop d\'essais. Réessaie dans une heure.' }, 429);
      const info = await appleIdentity(env, body.token, body.nonce); if (info.error) return json(req, { error: info.error }, 401);
      const rt = await appleRefresh(env, body.code, info.aud);
      return json(req, await socialSignIn(env, { prov: 'apple', sub: info.sub, email: info.verified ? info.email : '', name: body.name, rt, aud: info.aud }));
    }
    /* Première connexion avec Apple ou Google : le compte n'est créé qu'une fois le pseudo choisi. */
    if (p === '/auth/finish' && req.method === 'POST') {
      const k = ticketKey(body.ticket), t = k && await env.KV.get(k, 'json'); if (!t || t.owner) return json(req, { error: 'C\'était trop long : recommence la connexion.' }, 410);
      if (await limited(env, 'rr:' + netOf(req), 12, 3600)) return json(req, { error: 'Trop d\'essais depuis ce réseau. Réessaie dans une heure.' }, 429);
      const known = await findAccount(env, t.prov, t.sub); if (known && await getUser(env, known)) return json(req, { error: 'Ce compte existe déjà : recommence la connexion.' }, 409);
      const r = await createUser(env, { u: body.u, name: String(body.name || '').trim() || t.name, pass: rnd(24), email: t.email }); if (r.error) return json(req, r, 400);
      const usr = await linkSocial(env, r.user, t); await env.KV.delete(k); if (!usr) { await dropAccount(env, r.user); return json(req, { error: 'Ce compte existe déjà : recommence la connexion.' }, 409); }
      return json(req, { token: await newSession(env, usr.u), user: pub(usr) });
    }
    /* L'adresse a déjà un compte : on ne le relie à Apple ou Google qu'avec son mot de passe, car cette adresse n'a jamais été vérifiée par e-mail. */
    if (p === '/auth/link' && req.method === 'POST') {
      const k = ticketKey(body.ticket), t = k && await env.KV.get(k, 'json'); if (!t || !t.owner) return json(req, { error: 'C\'était trop long : recommence la connexion.' }, 410);
      if (await limited(env, 'lk:' + t.owner, 10, 900)) return json(req, { error: 'Trop d\'essais. Réessaie dans 15 minutes.' }, 429);
      const o = await getUser(env, t.owner); if (!o || !same(await hashPw(String(body.pass || ''), o.salt), o.hash)) return json(req, { error: 'Mot de passe incorrect.' }, 401);
      const usr = await linkSocial(env, o, t); await env.KV.delete(k); if (!usr) return json(req, { error: 'Ce compte existe déjà : recommence la connexion.' }, 409);
      return json(req, { token: await newSession(env, usr.u), user: pub(usr) });
    }
    if (p === '/auth/login' && req.method === 'POST') {
      const u = String(body.u || '').trim().toLowerCase().slice(0, 260), ip = netOf(req);
      const uid = u.includes('@') ? await findAccount(env, 'email', u) : u;
      /* par compte ET réseau (on ne bloque pas facilement le compte d'un autre), plus un plafond par réseau et par compte */
      const who = String(uid || u).slice(0, 30), rk = 'rl:' + who + ':' + ip;
      if (await limited(env, rk, 8, 900) || await limited(env, 'ip:' + ip, 60, 900) || await limited(env, 'acc:' + who, 100, 3600)) return json(req, { error: 'Trop d\'essais. Réessaie dans 15 minutes.' }, 429);
      const user = uid && UNAME.test(uid) ? await getUser(env, uid) : null;
      /* Même durée de réponse que le compte existe ou non. */
      const h = await hashPw(String(body.pass || ''), user ? user.salt : 'personne'); if (!user || !same(h, user.hash)) return json(req, { error: 'Identifiants incorrects.' }, 401);
      await clearLimit(env, rk);
      if (await limited(env, 'ses:' + user.u, 30, 86400)) return json(req, { error: 'Trop de connexions aujourd\'hui sur ce compte. Réessaie demain.' }, 429);
      return json(req, { token: await newSession(env, user.u), user: pub(user) });
    }
    /* Mot de passe oublié : lien par e-mail, valable 1 heure. La réponse est la même que le compte existe ou non. */
    if (p === '/auth/forgot' && req.method === 'POST') {
      const email = normEmail(body.email); if (!EMAIL.test(email)) return json(req, { error: 'Adresse e-mail invalide.' }, 400);
      if (await limited(env, 'fg:' + netOf(req), 10, 3600)) return json(req, { ok: true });
      if (await limited(env, 'rf:' + email, 3, 3600)) return json(req, { ok: true });
      const u = await findAccount(env, 'email', email), user = u ? await getUser(env, u) : null;
      if (user) {
        later(ctx, (async () => {
          const t = rnd(32); await env.KV.put('pr:' + t, JSON.stringify({ u: user.u, email }), { expirationTtl: 3600 });
          await sendMail(env, email, 'Ton nouveau mot de passe ' + appName(env), [hello(user), 'Tu as demandé à changer ton mot de passe Braize. Touche le bouton ci-dessous pour en choisir un nouveau. Le lien marche pendant une heure.'],
            ['Choisir un nouveau mot de passe', mailBase(env, url) + '/auth/reset?t=' + t], 'Ce n\'est pas toi ? Ignore ce message : ton mot de passe ne change pas.');
        })());
      }
      return json(req, { ok: true });
    }
    if (p === '/auth/reset' && (req.method === 'GET' || req.method === 'POST')) {
      const form = req.method === 'POST' ? await req.formData().catch(() => null) : null;
      const t = String((form && form.get('t')) || url.searchParams.get('t') || ''), pr = /^[0-9a-f]{64}$/.test(t) ? await env.KV.get('pr:' + t).then(x => { try { return JSON.parse(x); } catch (_) { return null; } }) : null, u = pr && pr.u;
      if (!u) return page('Lien expiré', 'Ce lien n\'est plus valable. Redemande un e-mail depuis l\'app : « Mot de passe oublié ? ».');
      if (form) {
        const pw = String(form.get('pass') || ''), pw2 = String(form.get('pass2') || '');
        if (pw.length < MINPW || pw !== pw2) return resetForm(t, pw.length < MINPW ? MINPW + ' caractères minimum.' : 'Les deux mots de passe ne sont pas identiques.');
        const user = await getUser(env, u); if (!user) return page('Compte introuvable', 'Ce compte n\'existe plus.');
        if (user.email !== pr.email) return page('Lien expiré', 'L\'adresse de ce compte a changé depuis. Redemande un e-mail depuis l\'app.');
        const was = { ...user };
        /* Première confirmation de l'adresse : on ne garde que les connexions qui ont la même. */
        if (!mailOK(user)) for (const k of ['google', 'apple']) if (user[k] && user[k].email !== user.email) delete user[k];
        user.mailok = user.email; user.salt = rnd(16); user.hash = await hashPw(pw, user.salt); user.pwAt = Date.now(); await saveAccount(env, user, { was }); await env.KV.delete('pr:' + t);
        for (const s of (await env.KV.get('ss:' + u, 'json')) || []) await env.KV.delete('s:' + s);
        await env.KV.delete('ss:' + u);
        return page('Mot de passe changé ✓', 'Tu peux revenir dans l\'app et te connecter avec ton nouveau mot de passe.');
      }
      return resetForm(t, '');
    }
    /* Confirmer une adresse : la page ne fait rien toute seule (certaines messageries ouvrent les liens), il faut toucher le bouton. */
    if (p === '/auth/mail' && (req.method === 'GET' || req.method === 'POST')) {
      const form = req.method === 'POST' ? await req.formData().catch(() => null) : null, t = String((form && form.get('t')) || url.searchParams.get('t') || '');
      const m = /^[0-9a-f]{64}$/.test(t) ? await env.KV.get('ml:' + t, 'json') : null, x = m && await getUser(env, m.u);
      if (!x || (x.email || '') !== m.from || m.at < Math.max(x.pwAt || 0, x.created || 0)) return page('Lien expiré', 'Ce lien n\'est plus valable. Redemande-le depuis l\'app : Réglages, Compte, « E-mail du compte ».');
      if (!form) return mailForm(t, m.email);
      if (!await saveAccount(env, { ...x, email: m.email, mailok: m.email }, { was: x })) return page('Adresse déjà utilisée', 'Un autre compte utilise cette adresse.');
      await env.KV.delete('ml:' + t);
      if (m.from && m.from !== m.email && mailOK(x)) later(ctx, sendMail(env, m.from, 'L\'adresse de ton compte ' + appName(env) + ' a changé', [hello(x), 'Ton compte Braize utilise maintenant une autre adresse e-mail. Celle-ci n\'y est plus reliée.'], null, 'Ce n\'est pas toi ? Réponds vite à ce message.'));
      return page('Adresse confirmée ✓', 'C\'est bon, tu peux revenir dans l\'app.');
    }
    /* Mot de passe administrateur oublié : SECOURS n'existe sur le serveur que le temps du déploiement qui le demande, puis il est effacé. */
    if (p === '/auth/secours' && req.method === 'POST') {
      if (!env.SECOURS || env.SECOURS.length < 32 || !same(String(body.key || ''), env.SECOURS)) return json(req, { error: 'introuvable' }, 404);
      const a = await env.KV.get('meta:admin'), x = a && await getUser(env, a); if (!x || String(body.pass || '').length < MINPW) return json(req, { error: 'refusé' }, 400);
      const salt = rnd(16); await saveAccount(env, { ...x, salt, hash: await hashPw(String(body.pass), salt), pwAt: Date.now() }, { was: x }); return json(req, { ok: true });
    }
    const im = p.match(/^\/invite\/([a-z0-9]{6,20})$/);
    if (im && req.method === 'GET') { const inv = await env.KV.get('inv:' + im[1], 'json'); return inv && inv.uses > 0 ? json(req, { ok: true, by: inv.byName }) : json(req, { ok: false }, 404); }

    if (env.DEPLOY_KEY && env.DEPLOY_KEY.length >= 32 && same((req.headers.get('Authorization') || '').replace(/^Bearer\s+/i, ''), env.DEPLOY_KEY)) return deployRoute(env, req, p, body);
    const who = await whoAmI(env, req);
    if (!who) return json(req, { error: 'connexion requise' }, 401);
    const me = who.u;
    const user = me === LEG ? { u: LEG, name: 'Nathan', admin: true } : await getUser(env, me);
    if (!user) return json(req, { error: 'compte introuvable' }, 401);
    /* Session ouverte avant la création du compte (pseudo réutilisé) ou avant un changement de mot de passe : refusée. */
    if (who.t < Math.max(user.pwAt || 0, user.created || 0)) return json(req, { error: 'Session expirée, reconnecte-toi.' }, 401);
    /* Une personne qui se sert de l'app reste connectée : la session repart pour 90 jours, au plus une fois par mois. t ne change pas, donc changer de mot de passe déconnecte toujours les autres appareils. */
    if (who.key && Date.now() - Math.max(who.r, who.t) > 30 * 86400e3) await env.KV.put('s:' + who.key, JSON.stringify({ u: who.u, t: who.t, r: Date.now() }), { expirationTtl: 90 * 86400 });

    /* Cloudflare gratuit : 1 000 enregistrements par jour pour tout le monde. Un seul compte ne doit pas pouvoir les prendre ; l'app garde tout et réessaie plus tard. */
    if (env.LIMIT && !['GET', 'HEAD'].includes(req.method) && !user.admin && p !== '/me/delete' && !p.startsWith('/auth/') && await limited(env, 'ecr:' + me, 300, 86400)) return json(req, { error: 'Trop d\'enregistrements aujourd\'hui. Tout reste sur ton iPhone et partira demain.' }, 429);

    // ---- mon compte ----
    if (p === '/me' && req.method === 'GET') return json(req, pub(user));
    if (p === '/me' && req.method === 'POST') {
      if (me === LEG) return json(req, { error: 'Crée d\'abord ton compte.' }, 400);
      if (body.name && bad(body.name)) return json(req, { error: 'Ce nom n\'est pas autorisé.' }, 400);
      names.delete(me); const was = { ...user };
      if (body.name) user.name = String(body.name).trim().slice(0, 40) || user.name;
      if (typeof body.email === 'string') {
        const e = normEmail(body.email); if (!EMAIL.test(e)) return json(req, { error: 'Adresse e-mail invalide.' }, 400);
        if (e !== user.email) {
          /* Mot de passe, puis lien reçu sur la nouvelle adresse. Rien ne change avant. */
          if (!body.old) return json(req, { error: 'Mets l\'app à jour pour changer ton e-mail : ton mot de passe est maintenant demandé.' }, 403);
          if (await limited(env, 'pw:' + me, 10, 900)) return json(req, { error: 'Trop d\'essais. Réessaie dans 15 minutes.' }, 429);
          if (!same(await hashPw(String(body.old), user.salt), user.hash)) return json(req, { error: 'Mot de passe incorrect. Tu te connectes avec Apple ou Google ? Choisis d\'abord un mot de passe avec « Mot de passe oublié ? ».' }, 403);
          if (await limited(env, 'ml:' + me, 5, 3600)) return json(req, { error: 'Trop de demandes. Réessaie dans une heure.' }, 429);
          const o = await findAccount(env, 'email', e); if (o && o !== me) return json(req, { error: 'Cette adresse est déjà utilisée.' }, 409);
          if (!await sendConfirm(env, url, was, e)) return json(req, { error: 'L\'e-mail de confirmation n\'est pas parti. Réessaie plus tard.' }, 502);
          return json(req, { ...pub(was), sent: e });
        }
      }
      if (Array.isArray(body.sports)) user.sports = body.sports.filter(x => ['gym', 'run', 'bike'].includes(x));
      if (body.pass) { if (await limited(env, 'pw:' + me, 10, 900)) return json(req, { error: 'Trop d\'essais. Réessaie dans 15 minutes.' }, 429); if (!same(await hashPw(String(body.old || ''), user.salt), user.hash)) return json(req, { error: 'Ancien mot de passe incorrect.' }, 403); if (String(body.pass).length < MINPW) return json(req, { error: 'Mot de passe : ' + MINPW + ' caractères minimum.' }, 400); user.salt = rnd(16); user.hash = await hashPw(String(body.pass), user.salt);
        user.pwAt = Date.now(); /* déconnecte les autres appareils, garde celui-ci */
        if (who.key) await env.KV.put('s:' + who.key, JSON.stringify({ u: me, t: user.pwAt }), { expirationTtl: 90 * 86400 }); }
      if (!await saveAccount(env, user, { was })) return json(req, { error: 'Cette adresse est déjà utilisée.' }, 409);
      return json(req, pub(user));
    }
    /* Renvoyer le lien de confirmation de l'adresse du compte. */
    if (p === '/me/mail' && req.method === 'POST') {
      if (me === LEG || !user.email) return json(req, { error: 'Ajoute d\'abord ton e-mail.' }, 400); if (mailOK(user)) return json(req, { ok: true, mailok: true });
      if (await limited(env, 'ml:' + me, 5, 3600)) return json(req, { error: 'Trop de demandes. Réessaie dans une heure.' }, 429);
      return await sendConfirm(env, url, user, user.email) ? json(req, { ok: true, sent: user.email }) : json(req, { error: 'L\'e-mail n\'est pas parti. Réessaie plus tard.' }, 502);
    }
    if (p === '/me/premium' && req.method === 'POST') {
      if (me === LEG) return json(req, { pro: false });
      const state = () => json(req, { pro: isPro(user), gift: gift(user), until: (user.premium && user.premium.until) || 0 });
      /* Aucun achat sur cet appareil : l'abonnement a pu être pris sur un autre, il court jusqu'à sa date. */
      if (!body.jws) { if (env.DEV === '1' && user.premium && !user.premium.tx) await setPremium(env, user, null); return state(); }
      const t = await readPurchase(body.jws, buyOpts(env)); if (!t) return json(req, { error: 'Achat refusé : il ne vient pas de l\'App Store.' }, 400);
      if (t.simulated) { if (t.revocationDate || !(+t.expiresDate > Date.now())) return json(req, { error: 'Aucun abonnement actif.' }, 400); await setPremium(env, user, { product: t.productId, until: +t.expiresDate }); return state(); }
      const r = await track(env, t, me), tx = String(t.originalTransactionId); if (r.prev) await losePremium(env, r.prev, tx);
      if (!r.premium) { await losePremium(env, r.u, tx); return json(req, { error: 'Aucun abonnement actif.' }, 400); }
      await setPremium(env, user, r.premium); return state();
    }
    if (p.startsWith('/coach/')) return me === LEG ? json(req, { error: 'Crée d\'abord ton compte.' }, 400) : coachRoute({ env, req, p, user, me, body, json, isPro, paid: !FREE, mail: coachMail(env, user) });
    if (p === '/me/export' && req.method === 'GET') {
      const st = await env.KV.get(stKey(me), 'json'), F = await getF(env, me), media = await listMedia(env, me);
      return json(req, { format: 'antares-export-1', exported: new Date().toISOString(),
        account: { ...pub(user), created: user.created || null, google: user.google ? { email: user.google.email } : null, apple: user.apple ? { email: user.apple.email } : null },
        privacy: await getPriv(env, me), coach: await env.KV.get('co:' + me, 'json'), friends: F, notifications: (await getLive(env, 'n:' + me)) || [],
        comments: (await Promise.all(((await env.KV.get('rx:' + me, 'json')) || []).slice(-400).map(async k => { const r = await env.KV.get(k, 'json'); return r ? r.comments.filter(c => c.u === me).map(c => ({ on: k.slice(2), t: c.t, txt: c.txt })) : []; }))).flat(),
        dishes: (await Promise.all(((await env.KV.get('du:' + me, 'json')) || []).map(id => env.KV.get('d:' + id, 'json')))).filter(Boolean), strava: !!(await env.KV.get(svKey(me))), media: media.map(m => ({ id: m.uid, ...m })), data: st ? (st.data || st) : null });
    }
    if (p === '/me/delete' && req.method === 'POST') {
      if (me === LEG) return json(req, { error: 'Compte introuvable.' }, 400);
      if (String(body.confirm || '') !== 'SUPPRIMER') return json(req, { error: 'Écris SUPPRIMER pour confirmer.' }, 400);
      if (user.admin) return json(req, { error: 'Le compte administrateur ne peut pas être supprimé depuis l\'app.' }, 403);
      await deleteAccount(env, me); return json(req, { ok: true });
    }
    /* « Signaler un problème » : lu par l'administrateur, effacé au bout de 180 jours ou avec le compte. */
    if (p === '/social/feedback' && req.method === 'POST') {
      const txt = String(body.txt || '').trim().slice(0, 2000), info = String(body.info || '').trim().slice(0, 200); if (txt.length < 3) return json(req, { error: 'Écris ce qui ne va pas.' }, 400);
      if (await limited(env, 'fb:' + me, 15, 86400)) return json(req, { error: 'Merci, tu as déjà beaucoup écrit aujourd\'hui. Réessaie demain.' }, 429);
      const t = Date.now(); await env.KV.put('fb:' + String(9999999999999 - t).padStart(13, '0') + ':' + rnd(6), JSON.stringify({ u: me, name: user.name, t, txt, info }), { expirationTtl: 180 * 86400 });
      const a = await env.KV.get('meta:admin'); if (a) await notify(env, a, { type: 'feedback', from: me, fromName: user.name, txt: txt.slice(0, 140) }); return json(req, { ok: true });
    }
    if (p === '/social/feedbacks') {
      if (!user.admin) return json(req, { error: 'réservé à l\'administrateur' }, 403);
      if (req.method === 'POST') { const id = String(body.id || ''); if (!/^fb:\d{13}:[0-9a-f]{12}$/.test(id)) return json(req, { error: 'introuvable' }, 404); await env.KV.delete(id); }
      const r = await env.KV.list({ prefix: 'fb:', limit: 100 }); return json(req, (await Promise.all(r.keys.map(async k => { const x = await env.KV.get(k.name, 'json'); return x ? { id: k.name, ...x } : null; }))).filter(Boolean));
    }
    if (p.startsWith('/social/') && (await getPriv(env, me)).banned) return json(req, { error: 'Ton accès au social a été suspendu pour non-respect des règles. Tes séances restent accessibles.' }, 403);
    if (p === '/social/avatar' && req.method === 'POST') {
      if (body.img === null) { await env.KV.delete('av:' + me); return json(req, { ok: true }); }
      const img = String(body.img || ''); if (!/^[A-Za-z0-9+/=]{100,120000}$/.test(img)) return json(req, { error: 'Image trop lourde.' }, 400);
      await env.KV.put('av:' + me, JSON.stringify({ img, v: Date.now() })); return json(req, { ok: true });
    }
    { const am = p.match(/^\/social\/avatar\/([a-z0-9_.-]{3,20})$/);
      if (am && req.method === 'GET') { const o = am[1], pv = await getPriv(env, o), F = await getF(env, me);
        if (o !== me && (pv.banned || cut(F, o) || (pv.vis === 'private' && !F.friends.includes(o)))) return json(req, { img: null });
        const a = await env.KV.get('av:' + o, 'json'); return json(req, { img: a ? a.img : null, v: a ? a.v : 0, pro: isPro(await getUser(env, o)) }); } }
    if (p === '/auth/logout' && req.method === 'POST') { const k = (req.headers.get('Authorization') || '').replace(/^Bearer\s+/i, ''); if (/^[0-9a-f]{64}$/.test(k)) await env.KV.delete('s:' + k); return json(req, { ok: true }); }
    if (p === '/invite' && req.method === 'POST') {
      if (await limited(env, 'inv:' + me, 20, 3600)) return json(req, { error: 'Trop d\'invitations, réessaie plus tard.' }, 429);
      if (me === LEG) return json(req, { error: 'Crée d\'abord ton compte.' }, 400);
      if (closed(env) && !user.admin) return json(req, { error: 'Pour l\'instant, seul l\'administrateur peut inviter.' }, 403);
      const code = rnd(5).replace(/[^a-z0-9]/g, ''), exp = Date.now() + 30 * 86400e3;
      await env.KV.put('inv:' + code, JSON.stringify({ by: me, byName: user.name, uses: 20, exp }), { expirationTtl: 30 * 86400 });
      return json(req, { code, url: APP_URL + '?invite=' + code, exp, inviteOnly: closed(env) });
    }


    // ---- notifications de fin de repos ----
    if (p === '/push/key' && req.method === 'GET') return json(req, { key: (await getVapid(env)).pub });
    if (p === '/push/sub' && req.method === 'POST') {
      const sub = body.sub; if (!sub || typeof sub.endpoint !== 'string' || !/^https:\/\/([a-z0-9-]+\.)*(googleapis\.com|push\.apple\.com|push\.services\.mozilla\.com|notify\.windows\.com)\//.test(sub.endpoint)) return json(req, { error: 'abonnement invalide' }, 400);
      const L = ((await env.KV.get('push:' + me, 'json')) || []).filter(x => x.endpoint !== sub.endpoint); L.push({ endpoint: sub.endpoint }); await env.KV.put('push:' + me, JSON.stringify(L.slice(-5)));
      return json(req, { ok: true });
    }
    if (p === '/push/unsub' && req.method === 'POST') { const L = ((await env.KV.get('push:' + me, 'json')) || []).filter(x => x.endpoint !== body.endpoint); await env.KV.put('push:' + me, JSON.stringify(L)); return json(req, { ok: true }); }
    if ((p === '/push/schedule' || p === '/push/cancel') && req.method === 'POST') {
      if (!env.TIMER) return json(req, { error: 'indisponible' }, 501);
      const at = +body.at, stub = env.TIMER.get(env.TIMER.idFromName(me));
      if (p === '/push/schedule' && !(at > Date.now() && at < Date.now() + 3600e3)) return json(req, { error: 'heure invalide' }, 400);
      await stub.fetch('https://timer/', { method: 'POST', body: JSON.stringify(p === '/push/schedule' ? { op: 'schedule', u: me, at } : { op: 'cancel' }) });
      return json(req, { ok: true });
    }
    if (p === '/push/test' && req.method === 'POST') return json(req, { sent: await pushAll(env, me) });
    // ---- amis et fil ----
    if (p.startsWith('/social/') && me === LEG) return json(req, { error: 'Crée d\'abord ton compte.' }, 400);
    if (p === '/social/me' && req.method === 'GET') {
      const f = await mended(env, me), mapN = async L => Promise.all(L.map(async u => ({ u, name: await nameOf(env, u) })));
      return json(req, { privacy: await getPriv(env, me), friends: await mapN(f.friends), in: await mapN(f.in), out: await mapN(f.out), following: await mapN(f.following), followers: await mapN(f.followers), blocked: await mapN(f.blocked), reports: user.admin ? (await env.KV.list({ prefix: 'rep:' })).keys.length : 0 });
    }
    if (p === '/social/privacy' && req.method === 'POST') {
      const cur = await getPriv(env, me), vis = ['public', 'friends', 'private'].includes(body.vis) ? body.vis : cur.vis, share = { ...cur.share };
      for (const k of Object.keys(PRIV0.share)) if (body.share && typeof body.share[k] === 'boolean') share[k] = body.share[k];
      let gym = cur.gym || null;
      if (body.gym === null) gym = null;
      else if (body.gym && typeof body.gym === 'object') { const chain = String(body.gym.chain || '').trim().slice(0, 40), club = String(body.gym.club || '').trim().slice(0, 60); gym = chain ? { chain, club } : null; }
      if (bad(body.bio) || (gym && bad(gym.chain + ' ' + gym.club))) return json(req, { error: 'Ce texte contient des mots interdits.' }, 400);
      const nx = { ...(cur.hid ? { hid: cur.hid } : {}), ...(cur.strikes ? { strikes: cur.strikes } : {}), vis, share, bio: typeof body.bio === 'string' ? body.bio.slice(0, 160) : cur.bio, gym };
      await gymIndex(env, me, cur.gym, gym);
      await env.KV.put('p:' + me, JSON.stringify(nx)); return json(req, nx);
    }
    if (p === '/social/gym' && req.method === 'GET') {
      const mine = (await getPriv(env, me)).gym, k = gymKey(mine); if (!k) return json(req, { gym: null, people: [] });
      const F = await getF(env, me), L = ((await env.KV.get(k, 'json')) || []).filter(u => u !== me).slice(0, 200), out = [];
      const G = await getFs(env, L);
      for (const u of L) { const pv = await getPriv(env, u); /* La salle dit où trouver quelqu'un : seulement ses amis, ou tout le monde s'il a choisi un profil public. */ if (cut(F, u) || !(await canSee(env, me, u, pv, G[u]))) continue; out.push({ u, name: await nameOf(env, u), rel: relOf(F, u), vis: pv.vis }); }
      return json(req, { gym: mine, people: out });
    }
    if (p === '/social/gym/rank' && req.method === 'GET') {
      const mine = (await getPriv(env, me)).gym, k = gymKey(mine); if (!k) return json(req, { gym: null, rows: [] });
      const d = new Date(), day = (d.getUTCDay() + 6) % 7, mon = Date.UTC(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate() - day);
      const L = [...new Set([me, ...((await env.KV.get(k, 'json')) || [])])].slice(0, 300), rows = [], G = await getFs(env, L);
      for (const u of L) {
        const pv = await getPriv(env, u);
        if (u !== me && (pv.vis === 'private' || !pv.share.rank || !pv.share.loads || !(await canSee(env, me, u, pv, G[u])))) continue;
        const acts = (await actsOf(env, u, 40)).filter(a => a.kind === 'gym' && a.start >= mon);
        rows.push({ u, name: await nameOf(env, u), vol: Math.round(acts.reduce((t, a) => t + (a.vol || 0), 0)), n: acts.length, me: u === me });
      }
      rows.sort((a, b) => b.vol - a.vol);
      return json(req, { gym: mine, rows: rows.slice(0, 50) });
    }
    /* Entre amis : la meilleure charge de chaque semaine, sur 12 semaines, pour les exercices que plusieurs font.
       Seulement les amis qui montrent leurs charges et acceptent les classements. */
    if (p === '/social/versus' && req.method === 'GET') {
      const F = await getF(env, me), want = String(url.searchParams.get('ex') || '').slice(0, 60), d = new Date(), day = (d.getUTCDay() + 6) % 7, next = Date.UTC(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate() - day + 7), W = 7 * 864e5;
      const E = new Map(), todo = [me, ...F.friends.slice(0, 60)], G = await getFs(env, todo);
      await Promise.all(Array.from({ length: 8 }, async () => {
        for (let u; (u = todo.shift());) {
          const pv = await getPriv(env, u);
          if (u !== me && (!pv.share.loads || !pv.share.rank || !pv.share.gym || !(await canSee(env, me, u, pv, G[u])))) continue;
          const st = await env.KV.get(stKey(u), 'json'), name = await nameOf(env, u), mine = new Map();
          for (const l of (st && st.data && st.data.log) || []) {
            const w = 11 - Math.floor((next - 1 - l.start) / W); if (kindOf(l) !== 'gym' || (l.hide && u !== me) || w < 0 || w > 11) continue;
            for (const e of l.ex || []) for (const s of e.sets || []) {
              const kg = +String(s.kg || 0).replace(',', '.') || 0, r = +s.r || 0; if (s.t === 'e' || !(kg > 0) || !(r > 0) || !e.id) continue;
              const id = String(e.id); let m = mine.get(id); if (!m) mine.set(id, m = { u, name, me: u === me, n: String(e.n || ''), kg: 0, r: 0, w: Array(12).fill(0) });
              m.w[w] = Math.max(m.w[w], kg); if (kg > m.kg || (kg === m.kg && r > m.r)) { m.kg = kg; m.r = r; }
            }
          }
          for (const [id, m] of mine) { const x = E.get(id) || { i: id, n: m.n, rows: [] }; if (m.me) x.n = m.n; delete m.n; x.rows.push(m); E.set(id, x); }
        }
      }));
      const all = [...E.values()].filter(x => x.i === want || (x.rows.length > 1 && x.rows.some(r => r.me)));
      all.sort((a, b) => (b.i === want) - (a.i === want) || b.rows.length - a.rows.length || a.n.localeCompare(b.n, 'fr'));
      return json(req, { exs: all.slice(0, 12).map(x => ({ ...x, rows: x.rows.sort((a, b) => b.kg - a.kg) })), friends: F.friends.length });
    }
    if ((p === '/social/follow' || p === '/social/unfollow') && req.method === 'POST') {
      const o = String(body.u || '').toLowerCase().replace(/^@/, ''); if (o === me || !(await getUser(env, o))) return json(req, { error: 'Pseudo introuvable.' }, 404);
      const A = await getF(env, me), B = await getF(env, o);
      if (cut(A, o)) return json(req, { error: 'Pseudo introuvable.' }, 404);
      if (p === '/social/follow') {
        if (await limited(env, 'fr:' + me, 60, 3600)) return json(req, { error: 'Trop de demandes, réessaie plus tard.' }, 429);
        if ((await getPriv(env, o)).vis !== 'public') return json(req, { error: 'Ce profil n\'est pas public : envoie plutôt une demande d\'ami.' }, 403);
        if (!A.following.includes(o)) { A.following.push(o); B.followers.push(me); await notify(env, o, { type: 'follow', from: me, fromName: user.name }); }
      } else { A.following = without(A.following, o); B.followers = without(B.followers, me); }
      await putFs(env, { [me]: A, [o]: B });
      return json(req, { ok: true, rel: relOf(A, o) });
    }
    if (p === '/social/search' && req.method === 'GET') {
      const q = String(url.searchParams.get('q') || '').trim().toLowerCase().replace(/^@/, ''); if (q.length < 2) return json(req, []);
      const f = await getF(env, me);
      const out = [];
      for (const u of await startsWith(env, q, 10)) { if (u === me || cut(f, u)) continue; const pv = await getPriv(env, u); if (pv.banned || (pv.vis === 'private' && relOf(f, u) === 'none')) continue; out.push({ u, name: await nameOf(env, u), rel: relOf(f, u), vis: pv.vis }); }
      return json(req, out);
    }
    const fa = p.match(/^\/social\/(request|accept|decline|remove|cancel)$/);
    if (fa && req.method === 'POST') {
      const o = String(body.u || '').toLowerCase().replace(/^@/, ''); if (o === me || !(await getUser(env, o))) return json(req, { error: 'Pseudo introuvable.' }, 404);
      const { [me]: A, [o]: B } = await getFs(env, [me, o]), act = fa[1]; let tell = '';
      if (act === 'request') {
        if (cut(A, o)) return json(req, { error: 'Pseudo introuvable.' }, 404);
        if (await limited(env, 'fr:' + me, 60, 3600)) return json(req, { error: 'Trop de demandes, réessaie plus tard.' }, 429);
        if (A.friends.includes(o) && B.friends.includes(me)) return json(req, { ok: true, rel: 'friend' });
        /* L'autre me l'a déjà demandé, ou me compte déjà parmi ses amis : c'est fait. */
        if (A.in.includes(o) || B.friends.includes(me)) { if (!B.friends.includes(me)) tell = 'accept'; pair(A, me, B, o); }
        else { const again = A.out.includes(o); A.friends = without(A.friends, o); if (!again) { A.out.push(o); tell = 'req'; } if (!B.in.includes(me)) B.in.push(me); }
      } else if (act === 'accept') {
        if (!A.in.includes(o)) return json(req, { error: 'Pas de demande de cette personne.' }, 400);
        pair(A, me, B, o); tell = 'accept';
      } else if (act === 'decline') { A.in = without(A.in, o); B.out = without(B.out, me); }
      else if (act === 'cancel') { A.out = without(A.out, o); B.in = without(B.in, me); }
      else { A.friends = without(A.friends, o); B.friends = without(B.friends, me); }
      await putFs(env, { [me]: A, [o]: B });
      if (tell) { await notify(env, o, { type: tell, from: me, fromName: user.name }); const t = tellFriend(env, o, tell, me, user.name); if (ctx && ctx.waitUntil) ctx.waitUntil(t); else await t; }
      return json(req, { ok: true, rel: relOf(A, o) });
    }
    if (p === '/social/feed' && req.method === 'GET') {
      /* n séances par page ; at + k désignent la dernière déjà reçue. Sans n (ancienne app) : les 40 dernières. */
      const f = await getF(env, me), people = [...new Set([me, ...f.friends, ...f.following])], q = url.searchParams;
      const size = Math.min(60, Math.max(1, parseInt(q.get('n'), 10) || 40)), at = +q.get('at') || 0, k = q.get('k') || '';
      const old = Date.now() - 30 * 864e5; // les pages suivantes s'arrêtent à 30 jours : le fil a une vraie fin
      const keep = o => at ? l => l.start >= old && (l.start < at || (l.start === at && o + '/' + l.id > k)) : null;
      const all = [], todo = people.slice(), G = await getFs(env, people);
      /* 8 personnes à la fois : bien plus rapide qu'une par une, sans charger tous les carnets en mémoire. */
      await Promise.all(Array.from({ length: 8 }, async () => {
        for (let u; (u = todo.shift());) {
          if (u !== me && !(await canSee(env, me, u, null, G[u]))) continue;
          const [acts, n] = await Promise.all([actsOf(env, u, q.get('n') ? size : 15, keep(u)), nameOf(env, u)]);
          for (const a of acts) all.push({ ...a, owner: u, ownerName: n });
        }
      }));
      const key = a => a.owner + '/' + a.id;
      all.sort((a, b) => b.start - a.start || (key(a) < key(b) ? -1 : 1));
      const page = all.slice(0, size);
      return json(req, await Promise.all(page.map(async a => { const r = (await env.KV.get('r:' + a.owner + ':' + a.id, 'json')) || { likes: [], comments: [] }; return { ...a, likes: r.likes.length, liked: r.likes.includes(me), comments: r.comments.length }; })));
    }
    const pm = p.match(/^\/social\/profile\/([a-z0-9_.-]{3,20})$/);
    if (pm && req.method === 'GET') {
      const o = pm[1], x = await getUser(env, o); if (!x) return json(req, { error: 'introuvable' }, 404);
      const priv = await getPriv(env, o), F = await getF(env, me), vis = await canSee(env, me, o, priv);
      if (o !== me && (priv.banned || F.blockedBy.includes(o))) return json(req, { error: 'introuvable' }, 404);
      if (F.blocked.includes(o)) return json(req, { u: o, name: x.name, rel: 'blocked', visible: false });
      const rel = o === me ? 'self' : relOf(F, o), G = await getF(env, o);
      const out = { u: o, name: x.name, bio: priv.bio, vis: priv.vis, rel, visible: vis, since: x.created, gym: vis ? priv.gym || null : null, friends: G.friends.length, followers: G.followers.length };
      if (priv.vis === 'private' && o !== me) { out.bio = ''; out.gym = null; delete out.friends; delete out.followers; delete out.since; }
      if (vis) { const acts = await actsOf(env, o, 60), now = new Date(), mo = acts.filter(a => { const d = new Date(a.start); return d.getMonth() === now.getMonth() && d.getFullYear() === now.getFullYear(); });
        out.stats = { gym: mo.filter(a => a.kind === 'gym').length, run: mo.filter(a => a.kind === 'run').reduce((s, a) => s + (a.km || 0), 0), bike: mo.filter(a => a.kind === 'bike').reduce((s, a) => s + (a.km || 0), 0), n: acts.length };
        out.acts = (await Promise.all(acts.slice(0, 20).map(async a => { const r = (await env.KV.get('r:' + o + ':' + a.id, 'json')) || { likes: [], comments: [] }; return { ...a, owner: o, ownerName: x.name, likes: r.likes.length, liked: r.likes.includes(me), comments: r.comments.length }; }))); }
      return json(req, out);
    }
    const am2 = p.match(/^\/social\/act\/([a-z0-9_.-]{3,20})\/([A-Za-z0-9_.-]{1,60})$/);
    if (am2 && req.method === 'GET') {
      const [, o, id] = am2; if (!(await canSee(env, me, o))) return json(req, { error: 'privé' }, 403);
      const a = (await actsOf(env, o, 500)).find(x => x.id === id); if (!a) return json(req, { error: 'introuvable' }, 404);
      const r = (await env.KV.get('r:' + o + ':' + id, 'json')) || { likes: [], comments: [] };
      const F = await getF(env, me);
      return json(req, { act: { ...a, owner: o, ownerName: await nameOf(env, o) }, likes: await Promise.all(r.likes.filter(u => !cut(F, u)).map(u => nameOf(env, u))), liked: r.likes.includes(me), comments: r.comments.filter(c => !cut(F, c.u)) });
    }
    if ((p === '/social/like' || p === '/social/comment' || p === '/social/uncomment' || p === '/social/editcomment') && req.method === 'POST') {
      const o = String(body.owner || ''), id = String(body.id || '');
      if (!UNAME.test(o) || !id || !(await canSee(env, me, o))) return json(req, { error: 'Activité non visible.' }, 403);
      const a = (await actsOf(env, o, 500)).find(x => x.id === id); if (!a) return json(req, { error: 'Activité introuvable.' }, 404);
      const k = 'r:' + o + ':' + id, r = (await env.KV.get(k, 'json')) || { likes: [], comments: [] };
      if (p === '/social/like') { if (r.likes.includes(me)) r.likes = without(r.likes, me); else { r.likes.push(me); await mark(env, me, k); await notify(env, o, { type: 'like', from: me, fromName: user.name, act: id, actName: a.name }); } }
      else if (p === '/social/comment') { const txt = String(body.txt || '').trim().slice(0, 500); if (!txt) return json(req, { error: 'Commentaire vide.' }, 400); if (bad(txt)) return json(req, { error: 'Ce commentaire contient des mots interdits.' }, 400); if (await limited(env, 'com:' + me, 30, 600)) return json(req, { error: 'Doucement ! Réessaie dans quelques minutes.' }, 429); await mark(env, me, k);
        // Une réponse se range toujours sous le premier commentaire de l'échange : un seul niveau, lisible sur un téléphone.
        const to = r.comments.find(x => x.id === body.re), F0 = to && await getF(env, me), re = to && !cut(F0, to.u) ? to.re || to.id : '';
        r.comments.push({ id: rnd(6), u: me, name: user.name, t: Date.now(), txt, ...(re ? { re } : {}) });
        if (re && to.u !== o && to.u !== me && await canSee(env, to.u, o)) await notify(env, to.u, { type: 'reply', from: me, fromName: user.name, own: o, act: id, actName: a.name, txt: txt.slice(0, 80) });
        await notify(env, o, { type: 'comment', from: me, fromName: user.name, act: id, actName: a.name, txt: txt.slice(0, 80) }); }
      else if (p === '/social/editcomment') { const c = r.comments.find(x => x.id === body.cid); const txt = String(body.txt || '').trim().slice(0, 500);
        if (!c || c.u !== me) return json(req, { error: 'Tu ne peux modifier que tes commentaires.' }, 403); if (!txt) return json(req, { error: 'Commentaire vide.' }, 400); if (bad(txt)) return json(req, { error: 'Ce commentaire contient des mots interdits.' }, 400); c.txt = txt; c.edited = Date.now(); }
      else { const c = r.comments.find(x => x.id === body.cid); if (!c || (c.u !== me && o !== me)) return json(req, { error: 'Impossible.' }, 403); r.comments = r.comments.filter(x => x.id !== body.cid); }
      await env.KV.put(k, JSON.stringify(r));
      const F = await getF(env, me);
      return json(req, { likes: r.likes.length, liked: r.likes.includes(me), comments: r.comments.filter(c => !cut(F, c.u)) });
    }
    // ---- photos du fil et des plats ----
    if (p === '/social/photo' && req.method === 'POST') {
      const img = String(body.img || ''); if (!/^\/9j\/[A-Za-z0-9+/=]{100,700000}$/.test(img)) return json(req, { error: 'Photo illisible ou trop lourde.' }, 400);
      if (await limited(env, 'ph:' + me, 40, 86400)) return json(req, { error: 'Tu as envoyé beaucoup de photos aujourd\'hui. Réessaie demain.' }, 429);
      const id = rnd(12); await env.KV.put('ph:' + me + ':' + id, img); return json(req, { id });
    }
    if (p === '/social/photodel' && req.method === 'POST') { const id = String(body.id || ''); if (PHID.test(id)) await env.KV.delete('ph:' + me + ':' + id); return json(req, { ok: true }); }
    { const m = p.match(/^\/social\/photo\/([a-z0-9_.-]{3,20})\/([0-9a-f]{24})$/);
      if (m && req.method === 'GET') {
        const o = m[1], did = String(url.searchParams.get('d') || ''); let ok = o === me || !!user.admin;
        if (!ok && did) { const d = PHID.test(did) && await env.KV.get('d:' + did, 'json'); ok = !!d && d.u === o && d.ph === m[2] && await seeDish(env, me, d); }
        else if (!ok) { const pv = await getPriv(env, o); ok = await canSee(env, me, o, pv) && (await actsOf(env, o, 500)).some(a => (a.ph || []).includes(m[2])); }
        return json(req, { img: ok ? await env.KV.get('ph:' + o + ':' + m[2]) : null });
      } }
    // ---- plats partagés ----
    if (p === '/social/dish' && req.method === 'POST') {
      const R = readDish(body); if (R.error) return json(req, { error: R.error }, 400); const d = R.d, pv = await getPriv(env, me);
      if ((pv.strikes || 0) >= STRIKES) return json(req, { error: 'Plusieurs de tes publications ont été retirées : tu ne peux plus publier de plats.' }, 403);
      if (d.ph && !(await env.KV.get('ph:' + me + ':' + d.ph))) return json(req, { error: 'La photo n\'est pas arrivée. Remets-la.' }, 400);
      if (d.ph && d.vis === 'public' && body.rights !== true) return json(req, { error: 'Confirme que tu as le droit d\'utiliser cette photo.' }, 400);
      if (await limited(env, 'dish:' + me, 20, 86400)) return json(req, { error: 'Tu as publié beaucoup de plats aujourd\'hui. Réessaie demain.' }, 429);
      const old = PHID.test(body.id) ? await env.KV.get('d:' + body.id, 'json') : null; if (body.id && (!old || old.u !== me)) return json(req, { error: 'Plat introuvable.' }, 404);
      const x = { ...d, id: old ? old.id : rnd(12), u: me, t: old ? old.t : Date.now(), ...(old ? { edited: Date.now(), hidden: !!old.hidden } : {}) };
      const L = (await env.KV.get('du:' + me, 'json')) || []; if (!old && L.length >= 300) return json(req, { error: 'Tu as atteint 300 plats partagés.' }, 400);
      await env.KV.put('d:' + x.id, JSON.stringify(x)); if (!old) await env.KV.put('du:' + me, JSON.stringify([x.id, ...L]));
      if (old && old.ph && old.ph !== x.ph) await env.KV.delete('ph:' + me + ':' + old.ph);
      await index(env, x, (await dishR(env, x)).likes.length); return json(req, await dishOut(env, me, x));
    }
    if (p === '/social/dishdel' && req.method === 'POST') { const d = PHID.test(body.id) ? await env.KV.get('d:' + body.id, 'json') : null; if (!d || d.u !== me) return json(req, { error: 'Plat introuvable.' }, 404); await dropDish(env, d); return json(req, { ok: true }); }
    if (p === '/social/dishlike' && req.method === 'POST') {
      const d = PHID.test(body.id) ? await env.KV.get('d:' + body.id, 'json') : null; if (!(await seeDish(env, me, d))) return json(req, { error: 'Plat introuvable.' }, 404); if (d.u === me) return json(req, { error: 'C\'est ton plat.' }, 400);
      if (await limited(env, 'dl:' + me, 200, 3600)) return json(req, { error: 'Doucement ! Réessaie plus tard.' }, 429);
      const k = 'r:' + d.u + ':d_' + d.id, r = await dishR(env, d), on = !r.likes.includes(me); if (on) { r.likes.push(me); await mark(env, me, k); } else r.likes = without(r.likes, me);
      await env.KV.put(k, JSON.stringify(r)); await index(env, d, r.likes.length); if (on) await notify(env, d.u, { type: 'dish', from: me, fromName: user.name, act: d.id, actName: d.n });
      return json(req, { likes: r.likes.length, liked: on });
    }
    if (p === '/social/dishes' && req.method === 'GET') {
      const S = url.searchParams, scope = S.get('scope') || 'all', F = await getF(env, me), off = num(S.get('off'), 1000), min = num(S.get('min'), 1000), norm = x => String(x || '').toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '');
      if (scope === 'friends') {
        const ids = (await Promise.all(F.friends.slice(0, 100).map(async u => cut(F, u) ? [] : ((await env.KV.get('du:' + u, 'json')) || []).slice(0, 10)))).flat(), L = [];
        for (const id of ids.slice(0, 200)) { const d = await env.KV.get('d:' + id, 'json'); if (await seeDish(env, me, d)) L.push(d); }
        return json(req, { list: await Promise.all(L.sort((a, b) => b.t - a.t).slice(0, 60).map(async d => dishCard(await dishOut(env, me, d)))), more: false });
      }
      const w = norm(S.get('q')).split(' ').filter(Boolean).slice(0, 6), when = MEALS.includes(S.get('when')) ? S.get('when') : '', wk = when[0] === 'm' ? when.slice(0, 2) : when[0];
      let L = (await pubList(env)).filter(d => !cut(F, d.u) && (!when || String(d.w || '').split(',').includes(wk)) && (d.l || 0) >= min && w.every(x => norm(d.n + ' ' + (d.i || '')).includes(x)));
      // les plus aimés d'abord, avec un coup de pouce aux nouveaux pour qu'ils aient leur chance
      if (S.get('sort') !== 'new') { const sc = d => ((d.l || 0) + 1) / Math.pow((Date.now() - d.t) / 864e5 + 2, .6); L = L.slice().sort((a, b) => sc(b) - sc(a)); }
      const out = []; let i = off; for (; i < L.length && out.length < 24; i++) { const d = L[i]; if ((await getPriv(env, d.u)).banned) continue; out.push({ id: d.id, u: d.u, by: await nameOf(env, d.u), n: d.n, kcal: d.k || 0, p: d.p || 0, min: d.m || 0, ph: d.ph || '', likes: d.l || 0, it: String(d.i || '').split('|').filter(Boolean) }); }
      return json(req, { list: out, more: i < L.length, next: i });
    }
    { const m = p.match(/^\/social\/dish\/([0-9a-f]{24})$/);
      if (m && req.method === 'GET') { const d = await env.KV.get('d:' + m[1], 'json'); if (!(await seeDish(env, me, d, user.admin))) return json(req, { error: 'Ce plat n\'est plus disponible.' }, 404); return json(req, await dishOut(env, me, d)); } }
    // ---- bloquer, signaler, modérer ----
    if ((p === '/social/block' || p === '/social/unblock') && req.method === 'POST') {
      const o = String(body.u || '').toLowerCase().replace(/^@/, ''); if (o === me || !UNAME.test(o) || !(await getUser(env, o))) return json(req, { error: 'Pseudo introuvable.' }, 404);
      const A = await getF(env, me), B = await getF(env, o);
      if (p === '/social/block') {
        for (const k of ['friends', 'in', 'out', 'following', 'followers']) { A[k] = without(A[k], o); B[k] = without(B[k], me); }
        if (!A.blocked.includes(o)) A.blocked.push(o); if (!B.blockedBy.includes(me)) B.blockedBy.push(me);
        const L = (await getLive(env, 'n:' + me)) || []; await putLives(env, { ['n:' + me]: L.filter(x => x.from !== o) });
      } else { A.blocked = without(A.blocked, o); B.blockedBy = without(B.blockedBy, me); }
      await putFs(env, { [me]: A, [o]: B });
      return json(req, { ok: true, rel: relOf(A, o) });
    }
    if (p === '/social/report' && req.method === 'POST') {
      const o = String(body.u || '').toLowerCase(), type = ['user', 'act', 'comment', 'dish'].includes(body.type) ? body.type : 'user';
      const reason = String(body.reason || '').trim().slice(0, 60), x = UNAME.test(o) ? await getUser(env, o) : null;
      if (!x || o === me) return json(req, { error: 'Pseudo introuvable.' }, 404); if (!reason) return json(req, { error: 'Choisis une raison.' }, 400);
      if (await limited(env, 'rep:' + me, 20, 86400)) return json(req, { error: 'Tu as déjà envoyé beaucoup de signalements aujourd\'hui.' }, 429);
      const R = { by: me, byName: user.name, u: o, name: x.name, type, reason, t: Date.now() };
      if (type === 'comment') {
        const own = String(body.owner || ''), id = String(body.id || ''); if (!UNAME.test(own) || !(await canSee(env, me, own))) return json(req, { error: 'Commentaire introuvable.' }, 404);
        const r = await env.KV.get('r:' + own + ':' + id, 'json'), c = r && r.comments.find(y => y.id === body.cid && y.u === o); if (!c) return json(req, { error: 'Commentaire introuvable.' }, 404);
        Object.assign(R, { owner: own, id, cid: c.id, txt: c.txt });
      } else if (type === 'act') { if (!(await canSee(env, me, o))) return json(req, { error: 'Séance introuvable.' }, 404); const a = (await actsOf(env, o, 500)).find(y => y.id === String(body.id || '')); if (!a) return json(req, { error: 'Séance introuvable.' }, 404); Object.assign(R, { owner: o, id: a.id, txt: [a.name, a.txt].filter(Boolean).join(' · '), ph: a.ph || [] }); }
      else if (type === 'dish') { const d = PHID.test(body.id) ? await env.KV.get('d:' + body.id, 'json') : null; if (!(await seeDish(env, me, d)) || d.u !== o) return json(req, { error: 'Plat introuvable.' }, 404); Object.assign(R, { owner: o, id: d.id, txt: d.n, ph: d.ph ? [d.ph] : [] }); }
      if (type === 'dish' || type === 'act') { if (await countReport(env, type, o, R.id, me)) { await setHidden(env, type, o, R.id, true); R.auto = true; } }
      await env.KV.put('rep:' + R.t + ':' + rnd(4), JSON.stringify(R));
      const adm = await env.KV.get('meta:admin'); if (adm) await notify(env, adm, { type: 'report', from: me, fromName: user.name, txt: reason });
      return json(req, { ok: true });
    }
    if (p === '/social/reports' && req.method === 'GET') {
      if (!user.admin) return json(req, { error: 'réservé à l\'administrateur' }, 403);
      const out = []; for (const k of (await env.KV.list({ prefix: 'rep:', limit: 100 })).keys) { const r = await env.KV.get(k.name, 'json'); if (r) out.push({ ...r, rid: k.name, banned: !!(await getPriv(env, r.u)).banned }); }
      return json(req, out.sort((a, b) => b.t - a.t));
    }
    if (p === '/social/moderate' && req.method === 'POST') {
      if (!user.admin) return json(req, { error: 'réservé à l\'administrateur' }, 403);
      const rid = String(body.rid || ''), r = /^rep:/.test(rid) ? await env.KV.get(rid, 'json') : null; if (!r) return json(req, { error: 'Signalement introuvable.' }, 404);
      if (body.act === 'delete' && r.type === 'comment') { const k = 'r:' + r.owner + ':' + r.id, x = await env.KV.get(k, 'json'); if (x) { x.comments = x.comments.filter(c => c.id !== r.cid); await env.KV.put(k, JSON.stringify(x)); } }
      if (r.type === 'dish' || r.type === 'act') {
        const rc = 'rc:' + r.type + ':' + r.u + ':' + r.id;
        if (body.act === 'delete') {
          if (r.type === 'dish') { const d = await env.KV.get('d:' + r.id, 'json'); if (d) await dropDish(env, d); }
          else { await setHidden(env, 'act', r.u, r.id, true); for (const id of r.ph || []) if (PHID.test(id)) await env.KV.delete('ph:' + r.u + ':' + id); }
          const raw = (await env.KV.get('p:' + r.u, 'json')) || {}; await env.KV.put('p:' + r.u, JSON.stringify({ ...raw, strikes: (raw.strikes || 0) + 1 }));
          await notify(env, r.u, { type: 'removed', from: me, txt: r.reason, actName: r.txt }); await env.KV.delete(rc);
        }
        // « Ignorer » : le contenu est jugé correct, il revient et ne sera plus masqué tout seul
        if (body.act === 'dismiss') { await setHidden(env, r.type, r.u, r.id, false); await env.KV.put(rc, JSON.stringify({ by: [], ok: true })); }
        if (body.act === 'delete' || body.act === 'dismiss') for (const k of (await env.KV.list({ prefix: 'rep:' })).keys) { const x = await env.KV.get(k.name, 'json'); if (x && x.type === r.type && x.id === r.id && x.u === r.u) await env.KV.delete(k.name); }
      }
      if (body.act === 'ban' || body.act === 'unban') {
        const x = await getUser(env, r.u); if (x && x.admin) return json(req, { error: 'Impossible de suspendre l\'administrateur.' }, 400);
        if (x) await env.KV.put('p:' + r.u, JSON.stringify({ ...(await getPriv(env, r.u)), banned: body.act === 'ban' }));
        if (body.act === 'unban') return json(req, { ok: true });
      }
      await env.KV.delete(rid); return json(req, { ok: true });
    }
    if (p === '/notifs' && req.method === 'GET') { const m = await getLives(env, ['n:' + me, 'ns:' + me]), L = m.get('n:' + me) || [], seen = +m.get('ns:' + me) || 0; return json(req, L.map(n => ({ ...n, fresh: n.t > seen }))); }
    if (p === '/notifs/seen' && req.method === 'POST') { await putLives(env, { ['ns:' + me]: Date.now() }); return json(req, { ok: true }); }
    /* Cet iPhone veut les notifications du compte. Il suit la session : se déconnecter suffit à les arrêter. */
    if (p === '/notifs/device' && req.method === 'POST') {
      const token = String(body.token || '').toLowerCase(), app = String(body.app || '');
      if (!/^[0-9a-f]{64,200}$/.test(token) || !APPLE_APPS(env).includes(app)) return json(req, { error: 'appareil invalide' }, 400);
      await addPhone(env, me, { token, app, session: who.key }); return json(req, { ok: true });
    }
    // ---- administration (Nathan) ----
    if (p.startsWith('/admin/')) {
      if (!user.admin || me === LEG) return json(req, { error: 'réservé à l\'administrateur' }, 403);
      if (p === '/admin/push-check' && req.method === 'GET') return json(req, { push: await checkKey(env, APPLE_APPS(env)[0]) });
      if (p === '/admin/users' && req.method === 'GET') return json(req, (await allAccounts(env)).map(x => ({ ...pub(x), created: x.created })));
      if (p === '/admin/users' && req.method === 'POST') { const r = await createUser(env, { ...body, by: me }); if (r.error) return json(req, r, 400); return json(req, pub(r.user)); }
      if (p === '/admin/reset' && req.method === 'POST') { const x = await getUser(env, String(body.u || '').toLowerCase()); if (!x) return json(req, { error: 'Pseudo inconnu.' }, 404); if (String(body.pass || '').length < MINPW) return json(req, { error: 'Mot de passe : ' + MINPW + ' caractères minimum.' }, 400); x.salt = rnd(16); x.hash = await hashPw(String(body.pass), x.salt); x.pwAt = Date.now(); await saveAccount(env, x, { was: x }); return json(req, { ok: true }); }
      /* Ni e-mail ni mot de passe ici : seulement de quoi reconnaître un compte. */
      if (p === '/admin/accounts' && req.method === 'GET') {
        const g = k => url.searchParams.get(k), r = await listAccounts(env, { q: String(g('q') || '').trim().toLowerCase().replace(/^@/, '').slice(0, 40), skip: Math.max(0, +g('skip') || 0), since: Date.now() - 7 * 86400e3 });
        return json(req, { ...r, users: r.users.map(x => ({ u: x.u, name: x.name, admin: !!x.admin, created: x.created || 0, via: x.apple ? 'apple' : x.google ? 'google' : 'mail' })) });
      }
      /* Copie des anciens comptes vers la base : appelé par le déploiement, jusqu'à done. */
      if (p === '/admin/migrate' && req.method === 'POST') { const r = await migrate(env, body.cursor); return json(req, r, r.error ? 400 : 200); }
      return json(req, { error: 'introuvable' }, 404);
    }

    // ---- état ----
    if (p === '/state' && req.method === 'GET') {
      if (me === LEG) return json(req, (await env.KV.get(stKey(me), 'json')) || { rev: 0, data: null });
      const s = await getState(env, me); return s ? new Response(toText(s), { headers: json(req, 0).headers }) : json(req, { rev: 0, data: null }); // envoyé tel quel, sans le relire
    }
    if (p === '/state' && req.method === 'PUT') {
      /* L'app envoie {"base":…,"data":…} : les données sont vérifiées une fois, puis gardées telles quelles. */
      const raw = await req.text(), h = /^\{"base":(\d+),"data":(?=\{)/.exec(raw); let base = h ? +h[1] : NaN, data = h ? raw.slice(h[0].length, -1) : '';
      try { if (!h || !raw.endsWith('}')) throw 0; JSON.parse(data); } catch (_) { try { const b = JSON.parse(raw); if (!b.data || typeof b.data !== 'object') throw 0; base = +b.base; data = JSON.stringify(b.data); } catch (_) { return json(req, { error: 'données invalides' }, 400); } }
      if (data.length > 15e6) return json(req, { error: 'Données trop volumineuses.' }, 413);
      if (me === LEG) { const c = await env.KV.get(stKey(me), 'json'), rev = c ? c.rev : 0; if (base !== rev) return json(req, { error: 'conflit', rev }, 409); const at = Date.now(); await env.KV.put(stKey(me), toText({ rev: rev + 1, at, data })); return json(req, { rev: rev + 1, at }); }
      const next = await putState(env, me, base, data, p => later(ctx, p));
      if (!next) { const c = await getState(env, me); return json(req, { error: 'conflit', rev: c ? c.rev : 0 }, 409); }
      return json(req, { rev: next.rev, at: next.at });
    }

    // Braize Solo : les séances de l'ancienne app solo, en lecture et pour l'administrateur seulement.
    if (p === '/solo/log' && req.method === 'POST') {
      if (!user.admin) return json(req, { error: 'Réservé à l\'administrateur.', why: 'admin' }, 403);
      const s = await solo(env, user, '/state'), d = s && s.data;
      if (!d || !Array.isArray(d.log)) return json(req, { error: "L'ancienne app solo ne répond pas. Réessaie dans un moment.", why: 'solo' }, 502);
      return json(req, { log: d.log, lib: Array.isArray(d.lib) ? d.lib : [] });
    }

    // ---- Strava : routes de l'app ----
    if (p === '/strava/status' && req.method === 'GET') {
      const t = await env.KV.get(svKey(me), 'json');
      if (!t) { const s = await solo(env, user, '/strava/status'); if (s && s.connected) return json(req, { configured: true, connected: true, solo: true, name: s.name || '', last: s.last || 0, write: !!s.write, up: s.write !== undefined }); }
      return json(req, { configured: !!(env.STRAVA_CLIENT_ID && env.STRAVA_CLIENT_SECRET), connected: !!t, name: t ? t.name : '', last: t ? t.last || 0 : 0, write: canWrite(t), up: true });
    }
    if (p === '/strava/link' && req.method === 'POST') {
      if (!user.admin) return json(req, { error: 'Tes sorties arrivent par Apple Santé.' }, 403);
      if (!env.STRAVA_CLIENT_ID) {
        const s = await solo(env, user, '/strava/status'); if (s && s.write === undefined) return json(req, { error: 'Le serveur Strava doit d\'abord être mis à jour.' }, 503);
        const r = await soloPost(env, user, '/strava/link', { write: !!body.write, origin: env.SOLO_URL || url.origin.replace(/\/\/carnet-sport-sync-(proches|dev)\./, '//carnet-sport-sync.') }); if (r && r.j.url) return json(req, r.j);
        return json(req, { error: 'Strava pas configuré sur le serveur' }, 400);
      }
      // Appelé par le serveur Proches, l'adresse vue ici n'est pas la vraie : il la donne, et seule celle de ce serveur est acceptée.
      const st = crypto.randomUUID(), home = SOLO_ORIGIN.test(body.origin || '') ? body.origin : url.origin; await env.KV.put('stravastate:' + st, me, { expirationTtl: 900 });
      const q = new URLSearchParams({ client_id: env.STRAVA_CLIENT_ID, redirect_uri: home + '/strava/callback', response_type: 'code', approval_prompt: 'auto', scope: 'read,activity:read_all' + (body.write ? ',activity:write' : ''), state: st });
      return json(req, { url: 'https://www.strava.com/oauth/authorize?' + q });
    }
    if (p === '/strava/push' && req.method === 'POST') {
      if (!user.admin) return json(req, { error: 'Réservé à l\'administrateur.' }, 403);
      if (!(await env.KV.get(svKey(me)))) { const r = await soloPost(env, user, '/strava/push', body); if (r) return r.s === 404 ? json(req, { error: 'Le serveur Strava doit d\'abord être mis à jour.' }, 503) : json(req, r.j, r.s); }
      const r = await stravaPush(env, me, body, env.STRAVA_PAUSE != null ? +env.STRAVA_PAUSE : 1500), { s, ...o } = r; return json(req, o, s);
    }
    if (p === '/strava/pull' && req.method === 'POST') {
      const t = await env.KV.get(svKey(me), 'json');
      if (!t && env.SOLO && user.admin) {
        const k = 'solo:last:' + me; if (!url.searchParams.get('force') && await env.KV.get(k)) return json(req, { added: 0, skipped: true });
        await env.KV.put(k, '1', { expirationTtl: 600 }); return json(req, { added: await soloPull(env, user, me) });
      }
      if (!t) return json(req, { error: 'pas connecté' }, 400);
      if (t.last && Date.now() - t.last < 10 * 60 * 1000 && !url.searchParams.get('force')) return json(req, { added: 0, skipped: true });
      return json(req, { added: await backfill(env, me, 30) });
    }
    const am = p.match(/^\/strava\/act\/(\d{1,20})$/);
    if (am && req.method === 'GET') {
      const d = await actDetail(env, me, am[1]) || await soloDetail(env, user, me, am[1]);
      return d ? json(req, d) : json(req, { error: 'indisponible' }, 404);
    }
    if (p === '/strava/unlink' && req.method === 'POST') {
      const tok = await stravaToken(env, me), t = await env.KV.get(svKey(me), 'json');
      if (tok) await fetch('https://www.strava.com/oauth/deauthorize', { method: 'POST', headers: { Authorization: 'Bearer ' + tok } }).catch(() => { });
      if (t && t.athlete_id) await env.KV.delete('sa:' + t.athlete_id);
      await env.KV.delete(svKey(me)); return json(req, { ok: true });
    }

    // ---- médias : les miens + les GIF partagés de l'administrateur (jamais les photos du corps) ----
    // Version « Proches » : aucun partage. Chacun ne reçoit que ses propres photos ; l'app a ses dessins.
    const admin = closed(env) ? null : await env.KV.get('meta:admin');
    if (p === '/media' && req.method === 'GET') {
      const mine = await listMedia(env, me);
      const shared = admin && admin !== me ? (await listMedia(env, admin)).filter(x => x.ex && x.ex !== 'body' && !String(x.ex).startsWith('act:')).map(x => ({ ...x, shared: true })) : [];
      return json(req, [...mine, ...shared]);
    }
    const m = p.match(/^\/media\/([A-Za-z0-9_-]{6,64})$/);
    if (m) {
      const k = mKey(me, m[1]);
      if (req.method === 'GET') {
        let r = await env.KV.getWithMetadata(k, 'arrayBuffer');
        if (!r.value && admin && admin !== me) { const r2 = await env.KV.getWithMetadata(mKey(admin, m[1]), 'arrayBuffer'); if (r2.value && r2.metadata && r2.metadata.ex !== 'body' && !String(r2.metadata.ex).startsWith('act:')) r = r2; }
        if (!r.value) return json(req, { error: 'introuvable' }, 404);
        return new Response(r.value, { headers: { ...cors(req), 'Content-Type': (r.metadata && r.metadata.type) || 'application/octet-stream', 'Cache-Control': 'no-store', 'X-Content-Type-Options': 'nosniff' } });
      }
      if (req.method === 'PUT') {
        const buf = await req.arrayBuffer();
        if (!buf.byteLength || buf.byteLength > MAX_MEDIA) return json(req, { error: 'fichier trop lourd' }, 413);
        const ct = (req.headers.get('Content-Type') || '').toLowerCase();
        if (!/^(image\/(jpeg|png|gif|webp|heic|heif|avif)|video\/(mp4|quicktime|webm)|application\/octet-stream)/.test(ct)) return json(req, { error: 'Format non pris en charge.' }, 415);
        if (!user.admin) { const L = (await listMedia(env, me)).filter(x => x.uid !== m[1]); if (L.length >= 400 || L.reduce((a, x) => a + (x.size || 0), buf.byteLength) > 150e6) return json(req, { error: 'Espace photos plein.' }, 413); }
        const meta = { ex: decodeURIComponent(req.headers.get('X-Ex') || '').slice(0, 80), type: (req.headers.get('Content-Type') || '').slice(0, 60), t: +req.headers.get('X-T') || Date.now(), size: buf.byteLength };
        await env.KV.put(k, buf, { metadata: meta });
        return json(req, { ok: true });
      }
      if (req.method === 'DELETE') { await env.KV.delete(k); return json(req, { ok: true }); }
    }
    return json(req, { error: 'introuvable' }, 404);
  },
};

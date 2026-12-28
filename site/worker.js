// Site de Braize (Cloudflare). Les pages viennent de public/ ; seul /api/* passe ici, vers le serveur des comptes.
// La clé de session reste dans un cookie que JavaScript ne peut pas lire. Seules les routes utiles au site sont ouvertes.
const ROUTES = {
  'POST /auth/login': 1, 'POST /auth/forgot': 1, 'POST /auth/logout': 1,
  'GET /me': 1, 'GET /me/export': 1, 'POST /me/mail': 1, 'GET /state': 1, 'PUT /state': 1, 'GET /social/me': 1, 'POST /social/privacy': 1,
  // Braizy : le serveur vérifie Premium, l'accord et le quota, commun à l'app et au site
  'GET /coach/status': 1, 'POST /coach/consent': 1, 'POST /coach/chat': 1, 'POST /coach/prog': 1, 'POST /coach/day': 1, 'POST /coach/week': 1, 'POST /social/feedback': 1,
};
// Plan IGN v2, Géoplateforme (licence ouverte, sans clé).
const IGN = 'https://data.geopf.fr/wmts?SERVICE=WMTS&REQUEST=GetTile&VERSION=1.0.0&LAYER=GEOGRAPHICALGRIDSYSTEMS.PLANIGNV2&STYLE=normal&FORMAT=image/png&TILEMATRIXSET=PM';
const SES = '__Host-braize', NON = '__Host-braize-g', NAP = '__Host-braize-a';
const poser = (n, v, age, site = 'Strict') => `${n}=${v}; Path=/; Secure; HttpOnly; SameSite=${site}; Max-Age=${age}`;
const lire = (req, n) => (req.headers.get('Cookie') || '').split(/;\s*/).find(c => c.startsWith(n + '='))?.slice(n.length + 1) || '';
const hex = b => [...new Uint8Array(b)].map(x => x.toString(16).padStart(2, '0')).join('');
const sur = { 'Cache-Control': 'no-store', 'X-Content-Type-Options': 'nosniff', 'X-Robots-Tag': 'noindex, nofollow', 'Referrer-Policy': 'no-referrer' };
const dire = (o, status = 200, cookies = []) => { const h = new Headers({ ...sur, 'Content-Type': 'application/json' }); for (const c of cookies) h.append('Set-Cookie', c); return new Response(JSON.stringify(o), { status, headers: h }); };
const aller = (vers, cookies = []) => { const h = new Headers({ ...sur, Location: vers }); for (const c of cookies) h.append('Set-Cookie', c); return new Response(null, { status: 302, headers: h }); };

const empreinte = async t => hex(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(t)));
/* La page d'accueil. Seule la vraie adresse (DOMAINE) est ouverte aux moteurs de recherche. www y renvoie toujours,
   l'adresse provisoire aussi dès que le domaine marche (OFFICIEL, posé par site.yml). */
async function accueil(req, env, url) {
  const vrai = env.DOMAINE && url.hostname === env.DOMAINE;
  if (env.DOMAINE && !vrai && (url.hostname === 'www.' + env.DOMAINE || env.OFFICIEL === '1')) return new Response(null, { status: 301, headers: { Location: 'https://' + env.DOMAINE + '/' + url.search, 'Cache-Control': 'max-age=3600' } });
  if (vrai && url.protocol === 'http:') return new Response(null, { status: 301, headers: { Location: 'https://' + env.DOMAINE + '/' + url.search } });
  const r = await env.ASSETS.fetch(req), h = new Headers(r.headers);
  if (!vrai) h.set('X-Robots-Tag', 'noindex, nofollow');
  return new Response(r.body, { status: r.status, headers: h });
}

export default {
  async fetch(req, env) {
    const url = new URL(req.url), p = url.pathname.replace(/^\/api/, ''), jeton = lire(req, SES);
    if (['/', '/index.html'].includes(url.pathname) && env.ASSETS) return accueil(req, env, url);
    if (env.DOMAINE && url.protocol === 'http:' && url.hostname.endsWith(env.DOMAINE)) return dire({ error: 'Passe par https.' }, 403);
    if (!url.pathname.startsWith('/api/')) return new Response('Page introuvable', { status: 404, headers: { ...sur, 'Content-Type': 'text/plain; charset=utf-8' } });
    const appel = (chemin, opt = {}) => env.API.fetch(new Request(env.API_URL + chemin, { redirect: 'manual', ...opt, headers: { 'CF-Connecting-IP': req.headers.get('CF-Connecting-IP') || 'x', ...(opt.headers || {}) } }));

    // ---- Google : le retour ne vaut que dans le navigateur qui a commencé ----
    if (p === '/google' && req.method === 'GET') {
      if (env.GOOGLE !== '1') return aller('/?e=google#connexion');
      const n = hex(crypto.getRandomValues(new Uint8Array(32))), h = await empreinte(n);
      const r = await appel('/auth/google/start?web=' + h), l = r.headers.get('Location') || '';
      return l.startsWith('https://accounts.google.com/') ? aller(l, [poser(NON, n, 600, 'Lax')]) : aller('/?e=google#connexion');
    }
    // L'app passe aussi par ici, pour que la personne voie braize.fr. La réponse repart vers l'app ou vers /entree, jamais ailleurs.
    if ((p === '/google/app' || p === '/google/retour') && req.method === 'GET') {
      const l = (await appel(p === '/google/app' ? '/auth/google/start' + (/^[0-9a-f]{64}$/.test(url.searchParams.get('app') || '') ? '?app=' + url.searchParams.get('app') : '') : '/auth/google/callback' + url.search)).headers.get('Location') || '';
      const bon = p === '/google/app' ? l.startsWith('https://accounts.google.com/') : l.startsWith('antares://auth?') || l.startsWith(url.origin + '/api/entree?');
      return bon ? aller(l) : aller('/?e=google#connexion');
    }
    if (p === '/entree' && req.method === 'GET') {
      const fini = poser(NON, '', 0, 'Lax'), c = url.searchParams.get('c'), n = lire(req, NON), e = url.searchParams.get('e');
      if (!c || !n) return aller('/?e=' + (['pass', 'pseudo'].includes(e) ? e : 'google') + '#connexion', [fini]);
      const j = await (await appel('/auth/web', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ c, n }) })).json().catch(() => ({}));
      return /^[0-9a-f]{64}$/.test(j.token || '') ? aller('/?co=1#espace', [fini, poser(SES, j.token, 7776000)]) : aller('/?e=google#connexion', [fini]);
    }

    /* ---- Apple : son retour est un envoi de formulaire depuis appleid.apple.com, d'où le cookie de dix minutes ouvert aux autres sites.
       Le jeton d'Apple porte l'empreinte du secret gardé par ce navigateur : volé, il ne sert à rien ailleurs. ---- */
    if (p === '/apple' && req.method === 'GET') {
      if (env.APPLE !== '1') return aller('/?e=apple#connexion');
      const n = hex(crypto.getRandomValues(new Uint8Array(32))), h = await empreinte(n);
      return aller('https://appleid.apple.com/auth/authorize?' + new URLSearchParams({ client_id: env.APPLE_ID, redirect_uri: url.origin + '/api/apple/retour', response_type: 'code id_token', response_mode: 'form_post', scope: 'name email', state: h, nonce: h }), [poser(NAP, n, 600, 'None')]);
    }
    if (p === '/apple/retour' && req.method === 'POST') {
      const fini = poser(NAP, '', 0, 'None'), n = lire(req, NAP), f = await req.formData().catch(() => null), t = f && f.get('id_token');
      if (env.APPLE !== '1' || !t || !/^[0-9a-f]{64}$/.test(n) || f.get('state') !== await empreinte(n)) return aller('/?e=apple#connexion', [fini]);
      const j = await (await appel('/auth/apple', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ token: t, nonce: n }) })).json().catch(() => ({}));
      return /^[0-9a-f]{64}$/.test(j.token || '') ? aller('/?co=1#espace', [fini, poser(SES, j.token, 7776000)]) : aller('/?e=' + (['pass', 'pseudo'].includes(j.need) ? j.need : 'apple') + '#connexion', [fini]);
    }

    // Nouveau mot de passe, adresse à confirmer : les pages du serveur des comptes, montrées à l'adresse du site.
    if ((p === '/auth/reset' || p === '/auth/mail') && (req.method === 'GET' || req.method === 'POST')) {
      if (req.method === 'POST' && req.headers.get('Origin') !== url.origin) return dire({ error: 'Demande refusée.' }, 403);
      const r = await appel(p + url.search, req.method === 'POST' ? { method: 'POST', headers: { 'Content-Type': req.headers.get('Content-Type') || '' }, body: await req.arrayBuffer() } : {});
      const t = (await r.text()).replace('action="/auth/', 'action="/api/auth/').replace(/href="[^"]*">Retour à l'app</, 'href="/#connexion">Aller sur le site<');
      return new Response(t, { status: r.status, headers: { ...sur, 'Content-Type': 'text/html; charset=utf-8', 'Referrer-Policy': 'same-origin', 'Content-Security-Policy': "default-src 'none'; style-src 'unsafe-inline'; form-action 'self'; frame-ancestors 'none'; base-uri 'none'" } });
    }

    // Le fond de carte (Plan IGN) passe par ici : l'IGN ne voit ni la personne, ni son adresse IP, seulement un carré de carte.
    const tu = req.method === 'GET' && p.match(/^\/carte\/(\d{1,2})\/(\d{1,6})\/(\d{1,6})$/);
    if (tu) {
      const [z, x, y] = tu.slice(1).map(Number); if (z > 18 || x >= 2 ** z || y >= 2 ** z) return dire({ error: 'Adresse inconnue.' }, 404);
      if (!/^[0-9a-f]{64}$/.test(jeton)) return dire({ error: 'connexion requise' }, 401);
      const r = await fetch(IGN + `&TILEMATRIX=${z}&TILECOL=${x}&TILEROW=${y}`, { cf: { cacheEverything: true, cacheTtl: 2592000 } }).catch(() => null);
      if (!r?.ok || !/^image\//.test(r.headers.get('Content-Type') || '')) return dire({ error: 'Carte indisponible.' }, 404);
      return new Response(r.body, { headers: { ...sur, 'Content-Type': 'image/png', 'Cache-Control': 'private, max-age=2592000' } });
    }
    // Le détail d'une sortie (tracé, courbes, temps au km). Les autres fichiers du compte, photos d'évolution comprises, ne sortent jamais d'ici.
    const de = req.method === 'GET' && p.match(/^\/detail\/([A-Za-z0-9_.-]{1,90})$/);
    if (de) {
      if (!/^[0-9a-f]{64}$/.test(jeton)) return dire({ error: 'connexion requise' }, 401);
      const moi = { headers: { Authorization: 'Bearer ' + jeton } }, l = await appel('/media', moi); if (!l.ok) return dire({ error: 'Serveur injoignable.' }, l.status === 401 ? 401 : 502);
      const L = await l.json().catch(() => []), m = Array.isArray(L) && L.find(f => f.ex === 'act:' + de[1] && !f.shared && /^[A-Za-z0-9_-]{6,64}$/.test(f.uid)), n = de[1].match(/^strava_(\d{1,20})$/);
      for (const c of [m && '/media/' + m.uid, n && '/strava/act/' + n[1]].filter(Boolean)) { const r = await appel(c, moi), d = r.ok ? await r.json().catch(() => null) : null; if (d?.s) return dire(d); if (r.status >= 500) return dire({ error: 'Serveur injoignable.' }, 502); }
      return dire({ error: 'Pas de détail pour cette sortie.' }, 404);
    }

    // Photo de profil et photos publiées : le serveur vérifie qui a le droit de les voir.
    if (!ROUTES[req.method + ' ' + p] && !(req.method === 'GET' && /^\/social\/(avatar\/[a-z0-9_.-]{3,20}|photo\/[a-z0-9_.-]{3,20}\/[0-9a-f]{24})$/.test(p))) return dire({ error: 'Adresse inconnue.' }, 404);
    // Un autre site ne peut rien demander au nom de la personne connectée.
    if (req.method !== 'GET' && req.headers.get('Origin') !== url.origin) return dire({ error: 'Demande refusée.' }, 403);
    const avant = p === '/auth/login' || p === '/auth/forgot';
    if (!avant && !/^[0-9a-f]{64}$/.test(jeton)) return dire({ error: 'connexion requise' }, 401);
    const r = await appel(p, { method: req.method, headers: { ...(avant ? {} : { Authorization: 'Bearer ' + jeton }), 'Content-Type': 'application/json' }, body: req.method === 'GET' ? undefined : await req.text() });
    if (p === '/auth/login') { const j = await r.json().catch(() => ({ error: 'Serveur injoignable.' })); return j.token ? dire({ user: j.user }, 200, [poser(SES, j.token, 7776000)]) : dire({ error: j.error || 'Connexion impossible.' }, r.ok ? 502 : r.status); }
    const h = new Headers({ ...sur, 'Content-Type': 'application/json' });
    if (p === '/auth/logout' || (r.status === 401 && !avant)) h.append('Set-Cookie', poser(SES, '', 0));
    else if (p === '/me' && r.ok) h.append('Set-Cookie', poser(SES, jeton, 7776000)); // la session dure tant qu'on s'en sert
    if (p === '/me/export') h.set('Content-Disposition', 'attachment; filename="braize-mes-donnees.json"');
    return new Response(r.body, { status: r.status, headers: h });
  },
};

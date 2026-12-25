// Site de Braize (Cloudflare). Les pages viennent de public/ ; seul /api/* passe ici, vers le serveur des comptes.
// La clé de session reste dans un cookie que JavaScript ne peut pas lire. Seules les routes utiles au site sont ouvertes.
const ROUTES = {
  'POST /auth/login': 1, 'POST /auth/forgot': 1, 'POST /auth/logout': 1,
  'GET /me': 1, 'GET /me/export': 1, 'GET /state': 1, 'PUT /state': 1, 'GET /social/me': 1, 'POST /social/privacy': 1,
  // Braizy : le serveur vérifie Premium, l'accord et le quota, commun à l'app et au site
  'GET /coach/status': 1, 'POST /coach/consent': 1, 'POST /coach/chat': 1, 'POST /coach/day': 1, 'POST /coach/week': 1, 'POST /social/feedback': 1,
};
const SES = '__Host-braize', NON = '__Host-braize-g';
const poser = (n, v, age, site = 'Strict') => `${n}=${v}; Path=/; Secure; HttpOnly; SameSite=${site}; Max-Age=${age}`;
const lire = (req, n) => (req.headers.get('Cookie') || '').split(/;\s*/).find(c => c.startsWith(n + '='))?.slice(n.length + 1) || '';
const hex = b => [...new Uint8Array(b)].map(x => x.toString(16).padStart(2, '0')).join('');
const sur = { 'Cache-Control': 'no-store', 'X-Content-Type-Options': 'nosniff', 'X-Robots-Tag': 'noindex, nofollow', 'Referrer-Policy': 'no-referrer' };
const dire = (o, status = 200, cookies = []) => { const h = new Headers({ ...sur, 'Content-Type': 'application/json' }); for (const c of cookies) h.append('Set-Cookie', c); return new Response(JSON.stringify(o), { status, headers: h }); };
const aller = (vers, cookies = []) => { const h = new Headers({ ...sur, Location: vers }); for (const c of cookies) h.append('Set-Cookie', c); return new Response(null, { status: 302, headers: h }); };

export default {
  async fetch(req, env) {
    const url = new URL(req.url), p = url.pathname.replace(/^\/api/, ''), jeton = lire(req, SES);
    if (!url.pathname.startsWith('/api/')) return new Response('Page introuvable', { status: 404, headers: { ...sur, 'Content-Type': 'text/plain; charset=utf-8' } });
    const appel = (chemin, opt = {}) => env.API.fetch(new Request(env.API_URL + chemin, { redirect: 'manual', ...opt, headers: { 'CF-Connecting-IP': req.headers.get('CF-Connecting-IP') || 'x', ...(opt.headers || {}) } }));

    // ---- Google : le retour ne vaut que dans le navigateur qui a commencé ----
    if (p === '/google' && req.method === 'GET') {
      if (env.GOOGLE !== '1') return aller('/?e=google#connexion');
      const n = hex(crypto.getRandomValues(new Uint8Array(32))), h = hex(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(n)));
      const r = await appel('/auth/google/start?web=' + h), l = r.headers.get('Location') || '';
      return l.startsWith('https://accounts.google.com/') ? aller(l, [poser(NON, n, 600, 'Lax')]) : aller('/?e=google#connexion');
    }
    if (p === '/entree' && req.method === 'GET') {
      const fini = poser(NON, '', 0, 'Lax'), c = url.searchParams.get('c'), n = lire(req, NON), e = url.searchParams.get('e');
      if (!c || !n) return aller('/?e=' + (['pass', 'pseudo'].includes(e) ? e : 'google') + '#connexion', [fini]);
      const j = await (await appel('/auth/web', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ c, n }) })).json().catch(() => ({}));
      return /^[0-9a-f]{64}$/.test(j.token || '') ? aller('/?co=1#espace', [fini, poser(SES, j.token, 7776000)]) : aller('/?e=google#connexion', [fini]);
    }

    // La photo de profil : le serveur vérifie qui a le droit de la voir.
    if (!ROUTES[req.method + ' ' + p] && !(req.method === 'GET' && /^\/social\/avatar\/[a-z0-9_.-]{3,20}$/.test(p))) return dire({ error: 'Adresse inconnue.' }, 404);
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

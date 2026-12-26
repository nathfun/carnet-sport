// Garde l'app sur le téléphone pour qu'elle s'ouvre sans réseau.
// Avec du réseau : on prend toujours la version en ligne (et on met la copie à jour).
// Sans réseau (ou réseau trop lent) : on sert la copie du téléphone.
const VERSION = 'carnet-v106';
const FILES = ['./', 'index.html', 'style.css', 'library.js', 'salle.js', 'body.js', 'plan.js', 'models.js', 'journal.js', 'tools.js', 'chrono.js', 'nutri.js', 'ciqual.js', 'nutri2.js', 'me.js', 'extras.js', 'coach.js', 'forme.js', 'coachia.js', 'solo.js', 'strava.js', 'ami.js', 'seance.js', 'sync.js', 'desk.js', 'act.js', 'auth.js', 'social.js', 'gen.js', 'fileimport.js', 'native.js', 'push.js', 'app.js', 'manifest.webmanifest', 'icons/icon-180.png', 'icons/icon-192.png', 'icons/icon-512.png'];

self.addEventListener('install', e => {
  // Copie complète et cohérente de l'app : si un fichier manque, on garde l'ancienne version.
  e.waitUntil(caches.open(VERSION).then(c => Promise.all(FILES.map(f => fetch(new Request(f, { cache: 'reload' })).then(r => { if (!r.ok) throw new Error(f); return c.put(f, r); })))).then(() => self.skipWaiting()));
});

self.addEventListener('activate', e => {
  e.waitUntil(caches.keys().then(keys => Promise.all(keys.filter(k => k !== VERSION && k !== 'carnet-push').map(k => caches.delete(k)))).then(() => self.clients.claim()));
});

self.addEventListener('message', e => { if (e.data === 'skip') self.skipWaiting(); });

// Hors ligne d'abord : l'app s'ouvre tout de suite depuis la copie du téléphone, réseau ou pas.
// Les mises à jour arrivent avec une nouvelle version de ce fichier (nouvelle copie complète).
self.addEventListener('fetch', e => {
  const req = e.request;
  if (req.method !== 'GET' || new URL(req.url).origin !== location.origin) return;
  e.respondWith((async () => {
    const cache = await caches.open(VERSION);
    let hit = await cache.match(req, { ignoreSearch: true });
    if (!hit && req.mode === 'navigate') hit = (await cache.match('index.html')) || (await cache.match('./'));
    if (hit) return hit;
    try {
      const res = await fetch(req);
      if (res && res.ok) cache.put(req, res.clone());
      return res;
    } catch (err) {
      return new Response('Hors ligne', { status: 503 });
    }
  })());
});

// Notification de fin de repos (envoyée par le serveur, même app fermée)
self.addEventListener('push', e => {
  e.waitUntil((async () => {
    let m = { title: '⏱️ Repos terminé', body: "C'est reparti pour ta série !" };
    try { const c = await caches.open('carnet-push'), r = await c.match('/__push_msg'); if (r) m = { ...m, ...(await r.json()) }; } catch (_) { }
    try { if (e.data) m = { ...m, ...e.data.json() }; } catch (_) { }
    await self.registration.showNotification(m.title, { body: m.body, tag: 'rest', renotify: true, icon: 'icons/icon-192.png', badge: 'icons/icon-192.png', vibrate: [300, 120, 300] });
  })());
});
self.addEventListener('notificationclick', e => {
  e.notification.close();
  e.waitUntil((async () => { const L = await self.clients.matchAll({ type: 'window', includeUncontrolled: true }); if (L.length) return L[0].focus(); return self.clients.openWindow('./'); })());
});

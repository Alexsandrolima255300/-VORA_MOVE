// ÁVORA — service worker (modo offline do GPS)
// Limite do PWA: sem app nativo, o GPS e a notificação da atividade só
// funcionam com o app aberto/em primeiro plano. App fechado ou tela
// bloqueada no Android exigiria app nativo (ex.: Capacitor + foreground
// service) — fora do escopo desta versão.
const SHELL_CACHE = 'avora-shell-v2';
const CDN_CACHE = 'avora-cdn-v1';
const TILE_CACHE = 'avora-tiles-v1';
const KEEP = [SHELL_CACHE, CDN_CACHE, TILE_CACHE];
const TILE_LIMIT = 300;
const SHELL = ['/', '/index.html', '/manifest.webmanifest', '/icon.svg'];
const CDN_ASSETS = [
  'https://unpkg.com/leaflet@1.9.4/dist/leaflet.css',
  'https://unpkg.com/leaflet@1.9.4/dist/leaflet.js',
  'https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2'
];

self.addEventListener('install', e => {
  e.waitUntil((async () => {
    const shell = await caches.open(SHELL_CACHE);
    await shell.addAll(SHELL);
    // Assets de CDN entram um a um: se um falhar, os outros ainda ficam
    // guardados para o app abrir sem internet.
    const cdn = await caches.open(CDN_CACHE);
    await Promise.all(CDN_ASSETS.map(async url => {
      try {
        const res = await fetch(url, { mode: 'cors' });
        if (res && (res.ok || res.type === 'opaque')) await cdn.put(url, res);
      } catch (err) { /* sem internet na instalação: guarda no primeiro uso */ }
    }));
    await self.skipWaiting();
  })());
});

self.addEventListener('activate', e => {
  e.waitUntil(caches.keys()
    .then(ks => Promise.all(ks.filter(k => !KEEP.includes(k)).map(k => caches.delete(k))))
    .then(() => self.clients.claim()));
});

async function trimTiles(cache) {
  const keys = await cache.keys();
  if (keys.length <= TILE_LIMIT) return;
  await Promise.all(keys.slice(0, keys.length - TILE_LIMIT).map(k => cache.delete(k)));
}

self.addEventListener('fetch', e => {
  const url = new URL(e.request.url);
  if (e.request.method !== 'GET') return;

  // Tiles do mapa: cache-first. Tile já visto reaparece sem internet;
  // tile nunca visto e sem internet não carrega (fundo escuro) e o
  // traçado do percurso continua desenhando por cima.
  if (url.hostname === 'tile.openstreetmap.org') {
    e.respondWith((async () => {
      const cache = await caches.open(TILE_CACHE);
      const hit = await cache.match(e.request);
      if (hit) return hit;
      const res = await fetch(e.request);
      if (res && (res.ok || res.type === 'opaque')) {
        await cache.put(e.request, res.clone());
        trimTiles(cache);
      }
      return res;
    })());
    return;
  }

  // Leaflet e Supabase (CDN): cache-first com atualização em segundo
  // plano, para o app abrir e registrar GPS mesmo sem internet.
  if (url.hostname === 'unpkg.com' || url.hostname === 'cdn.jsdelivr.net') {
    e.respondWith((async () => {
      const cache = await caches.open(CDN_CACHE);
      const hit = await cache.match(e.request);
      const network = fetch(e.request).then(res => {
        if (res && (res.ok || res.type === 'opaque')) cache.put(e.request, res.clone());
        return res;
      }).catch(() => null);
      return hit || (await network) || Response.error();
    })());
    return;
  }

  if (url.origin !== location.origin) return;

  // Navegação: rede primeiro (site atualizado com internet), cache
  // como reserva para abrir sem internet.
  if (e.request.mode === 'navigate') {
    e.respondWith(fetch(e.request).then(async r => {
      if (!r.ok) return (await caches.match('/index.html')) || r;
      const copy = r.clone();
      caches.open(SHELL_CACHE).then(c => c.put('/index.html', copy));
      return r;
    }).catch(async () => (await caches.match('/index.html')) || (await caches.match('/'))));
    return;
  }

  e.respondWith(caches.match(e.request).then(hit => hit || fetch(e.request).then(r => {
    const copy = r.clone();
    caches.open(SHELL_CACHE).then(c => c.put(e.request, copy));
    return r;
  })));
});

// Toque na notificação da atividade: traz o app para a frente.
self.addEventListener('notificationclick', e => {
  e.notification.close();
  e.waitUntil(clients.matchAll({ type: 'window', includeUncontrolled: true }).then(list => {
    for (const client of list) {
      if ('focus' in client) return client.focus();
    }
    return clients.openWindow('/');
  }));
});

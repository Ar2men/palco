// Network first for everything, cache as fallback: always fresh scores, and the last ones still show offline.
// shortcut: the data cache grows by one small JSON per day/match you open; clear site data if it ever matters.
const CACHE = 'palco-v23';
const SHELL = ['./', 'index.html', 'styles.css', 'app.js', 'lib.js', 'manifest.webmanifest', 'icons/icon-192.png', 'icons/icon.svg'];

// reload = straight from the server, so the first copy never mixes files of two versions
self.addEventListener('install', e => { e.waitUntil(caches.open(CACHE).then(c => c.addAll(SHELL.map(u => new Request(u, { cache: 'reload' }))))); self.skipWaiting(); });
self.addEventListener('activate', e => e.waitUntil(
  caches.keys().then(ks => Promise.all(ks.filter(k => k !== CACHE).map(k => caches.delete(k)))).then(() => self.clients.claim())));

self.addEventListener('fetch', e => {
  const url = new URL(e.request.url), own = url.origin === location.origin;
  if (e.request.method !== 'GET' || !(own || url.hostname === 'site.api.espn.com')) return;
  e.respondWith(answer(e.request, own));
});

let slow = false; // this opening of the app fell back to the copy: its other files come from the copy too
async function answer(req, own) {
  const copy = async () => {
    const old = await caches.match(req, { ignoreSearch: own });
    // mark ESPN copies so the app says "sin conexión" instead of "recién actualizado"
    return old && !own ? new Response(old.body, { status: old.status, headers: { 'content-type': 'application/json', 'x-palco-cache': '1' } }) : old;
  };
  // no-cache = revalidate with the server, so a new push to GitHub shows up on the next open.
  // (by URL: a navigate-mode Request can't be re-wrapped with options)
  const net = (own ? fetch(req.url, { cache: 'no-cache' }) : fetch(req)).then(res => {
    if (res.ok) { const c2 = res.clone(); caches.open(CACHE).then(c => c.put(req, c2)); }
    return res;
  });
  net.catch(() => {}); // it may fail after the copy was already served
  if (req.mode === 'navigate') slow = false;
  if (own && slow) return (await copy()) ?? net;
  // A weak signal doesn't fail, it hangs: past this wait, the copy (if there is one) beats a frozen screen.
  let t;
  const late = new Promise(r => { t = setTimeout(r, own ? 2500 : 6000); }).then(copy).then(old => { if (old && own) slow = true; return old ?? net; });
  try {
    const res = await Promise.race([net, late]);
    return res.ok ? res : (await copy()) ?? res;
  } catch (err) {
    const old = await copy();
    if (!old) throw err;
    return old;
  } finally { clearTimeout(t); }
}

// Goal alerts: the push carries no text; ask Palco's server what happened and show it.
const PUSH_SERVER = 'https://palco-ia.ar2men.workers.dev';
self.addEventListener('push', e => e.waitUntil((async () => {
  let items = [];
  try {
    const sub = await self.registration.pushManager.getSubscription();
    const r = await fetch(`${PUSH_SERVER}/pending`, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ endpoint: sub?.endpoint }) });
    items = (await r.json()).items ?? [];
  } catch { /* offline: show a generic alert below */ }
  if (!items.length) items = [{ title: 'Palco', body: 'Hay novedades en los partidos de tus equipos.', url: './' }];
  await Promise.all(items.slice(-3).map(n => self.registration.showNotification(n.title, {
    body: n.body, tag: n.tag, icon: 'icons/icon-192.png', badge: 'icons/icon-192.png', data: { url: n.url },
  })));
})()));
self.addEventListener('notificationclick', e => {
  e.notification.close();
  e.waitUntil(clients.openWindow(e.notification.data?.url ?? './'));
});

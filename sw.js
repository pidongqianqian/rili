// 只接管同源资源。农历库（esm.sh）与假期数据（jsDelivr）交给浏览器 HTTP 缓存，
// index.html 里已经有它们自己的缓存逻辑，SW 不重复介入。
const CACHE = 'rili-v2';
const SHELL = ['./', './index.html', './manifest.webmanifest',
               './icons/icon-192.png', './icons/icon-512.png'];

self.addEventListener('install', e => {
  e.waitUntil((async () => {
    const c = await caches.open(CACHE);
    // 逐个缓存，任何一个失败都不拖垮整个安装。
    // 之前用 c.addAll() 是原子的：移动网络下 5 个请求挂一个就导致 SW
    // 永远装不上，Chrome 随之判定应用不可安装（Android 上表现为“装不上”）。
    await Promise.allSettled(
      SHELL.map(u => c.add(new Request(u, { cache: 'reload' })))
    );
    await self.skipWaiting();
  })());
});

self.addEventListener('activate', e => {
  e.waitUntil(
    caches.keys()
      .then(ks => Promise.all(ks.filter(k => k !== CACHE).map(k => caches.delete(k))))
      .then(() => self.clients.claim())
  );
});

self.addEventListener('fetch', e => {
  const req = e.request;
  if (req.method !== 'GET') return;
  const url = new URL(req.url);
  if (url.origin !== location.origin) return;

  // 导航：网络优先，改了 index.html 立刻生效；离线时回退缓存
  if (req.mode === 'navigate') {
    e.respondWith(
      fetch(req)
        .then(r => {
          const cp = r.clone();
          caches.open(CACHE).then(c => c.put('./index.html', cp)).catch(() => {});
          return r;
        })
        .catch(() => caches.match('./index.html').then(r => r || caches.match('./')))
    );
    return;
  }

  // 静态资源：缓存优先，回退网络
  e.respondWith(
    caches.match(req).then(r => r || fetch(req))
  );
});

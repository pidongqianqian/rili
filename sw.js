// 只接管同源资源。农历库（esm.sh）与假期数据（jsDelivr）交给浏览器 HTTP 缓存，
// index.html 里已经有它们自己的缓存逻辑，SW 不重复介入。
const CACHE = 'rili-v3';
const ROOT = new URL('./', self.location.href).href;   // .../rili/
const INDEX = ROOT + 'index.html';

self.addEventListener('install', e => {
  // 关键：install 阶段一律不抓网络。
  // 之前预缓存 5 个文件，移动网络下任何一个请求挂起，waitUntil 就永远不
  // 完成，Service Worker 停在 installing —— Chrome 的「安装应用」会跟着
  // 一直卡在「正在安装…」。改成安装即完成，资源在首次访问时按需缓存。
  e.waitUntil(self.skipWaiting());
});

self.addEventListener('activate', e => {
  e.waitUntil(
    caches.keys()
      .then(ks => Promise.all(ks.filter(k => k !== CACHE).map(k => caches.delete(k))))
      .then(() => self.clients.claim())
  );
});

// 预热离线缓存：放在激活之后由页面触发，不占 install 的关键路径
self.addEventListener('message', e => {
  if (!e.data || e.data.cmd !== 'precache') return;
  e.waitUntil((async () => {
    const c = await caches.open(CACHE);
    const files = [INDEX, ROOT + 'manifest.webmanifest',
                   ROOT + 'icons/icon-192.png', ROOT + 'icons/icon-512.png'];
    await Promise.allSettled(
      files.map(u => c.add(new Request(u, { cache: 'reload' })))
    );
  })());
});

function putSafe(req, res) {
  if (!res || res.status !== 200 || res.type === 'opaque') return;
  const cp = res.clone();
  caches.open(CACHE).then(c => c.put(req, cp)).catch(() => {});
}

self.addEventListener('fetch', e => {
  const req = e.request;
  if (req.method !== 'GET') return;
  const url = new URL(req.url);
  if (url.origin !== location.origin) return;

  // 导航：网络优先，改了 index.html 立刻生效；离线回退缓存
  if (req.mode === 'navigate') {
    e.respondWith((async () => {
      try {
        const r = await fetch(req);
        putSafe(INDEX, r);
        return r;
      } catch {
        return (await caches.match(INDEX)) || (await caches.match(ROOT)) || Response.error();
      }
    })());
    return;
  }

  // 静态资源：缓存优先，未命中则取网络并写入
  e.respondWith((async () => {
    const hit = await caches.match(req);
    if (hit) return hit;
    const r = await fetch(req);
    putSafe(req, r);
    return r;
  })());
});

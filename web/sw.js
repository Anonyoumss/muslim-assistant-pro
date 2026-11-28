const CACHE="muslimassistant-v1";
const ASSETS=["./","index.html","styles.css","app.js","manifest.webmanifest","icons/icon.svg"];
self.addEventListener("install",e=>{e.waitUntil(caches.open(CACHE).then(c=>c.addAll(ASSETS)));self.skipWaiting();});
self.addEventListener("activate",e=>{e.waitUntil(caches.keys().then(k=>Promise.all(k.filter(x=>x!==CACHE).map(x=>caches.delete(x)))));self.clients.claim();});
self.addEventListener("fetch",e=>{
  if(!e.request.url.startsWith(self.location.origin))return;
  e.respondWith(caches.match(e.request).then(r=>r||fetch(e.request)));
});

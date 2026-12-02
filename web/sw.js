const CACHE="muslimassistant-v3";
const ASSETS=["./","index.html","styles.css","app.js","quran.js","manifest.webmanifest",
  "icons/icon.svg","icons/icon-192.png","icons/icon-512.png","assets/bell.wav"];
self.addEventListener("install",e=>{e.waitUntil(caches.open(CACHE).then(c=>c.addAll(ASSETS)));self.skipWaiting();});
self.addEventListener("activate",e=>{e.waitUntil(caches.keys().then(k=>Promise.all(k.filter(x=>x!==CACHE).map(x=>caches.delete(x)))));self.clients.claim();});
self.addEventListener("fetch",e=>{
  if(!e.request.url.startsWith(self.location.origin))return;
  e.respondWith(caches.match(e.request).then(r=>r||fetch(e.request)));
});

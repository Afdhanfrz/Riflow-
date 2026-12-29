const V='rizyflow-v108',CORE=['./','./index.html','./manifest.webmanifest','./icon-192.png','./icon-512.png'];
self.addEventListener('install',e=>{e.waitUntil(caches.open(V).then(c=>c.addAll(CORE)).then(()=>self.skipWaiting()))});
self.addEventListener('activate',e=>{e.waitUntil(caches.keys().then(k=>Promise.all(k.filter(x=>x!==V).map(x=>caches.delete(x)))).then(()=>self.clients.claim()))});
self.addEventListener('fetch',e=>{const r=e.request;if(r.method!=='GET'||r.url.includes('.supabase.co/'))return;
 const page=r.mode==='navigate'||new URL(r.url).pathname.endsWith('/index.html');
 if(page){/* halaman: ambil versi terbaru dulu, offline baru pakai cache */
  e.respondWith(fetch(r).then(n=>{if(n&&n.ok){const c=n.clone();caches.open(V).then(x=>x.put('./index.html',c))}return n}).catch(()=>caches.match('./index.html')));return}
 e.respondWith(caches.match(r).then(hit=>hit||fetch(r).then(n=>{if(n&&(n.ok||n.type==='opaque')){const c=n.clone();caches.open(V).then(x=>x.put(r,c))}return n}).catch(()=>hit)))});

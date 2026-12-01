// Service worker suicida.
//
// Las versiones anteriores de la app SÍ registraban el service worker de
// Flutter, que cachea `main.dart.js` y los assets. Quien entró una vez se
// quedaba con el bundle viejo aunque el servidor ya sirviera otro: una app
// antigua hablando contra reglas y funciones nuevas, que es justo cuando salen
// fallos imposibles de reproducir ("a mí no me deja entrar").
//
// Ahora se compila con `--pwa-strategy=none`, pero eso no basta: el navegador
// de quien ya lo tenía registrado sigue con el suyo. Este fichero lo sustituye,
// borra todas las cachés y se da de baja solo. A la siguiente recarga ya no
// queda nada en medio.
self.addEventListener('install', (e) => {
  self.skipWaiting();
});

self.addEventListener('activate', (e) => {
  e.waitUntil((async () => {
    for (const nombre of await caches.keys()) {
      await caches.delete(nombre);
    }
    await self.registration.unregister();
    for (const cliente of await self.clients.matchAll({ type: 'window' })) {
      cliente.navigate(cliente.url);
    }
  })());
});

/**
 * Recalcula los TRES contadores de la ficha contando de verdad:
 * `seguidoresCount`, `seguidosCount` y `likesCount` en `users/{uid}`.
 *
 *   node recontar-contadores.js              → en seco: enseña lo que cuadraría
 *   node recontar-contadores.js --escribir   → los deja escritos
 *   node recontar-contadores.js --escribir --uids u1,u2   → sólo esos
 *
 * Para qué sirve. En marcha, los contadores los llevan los triggers
 * (`onSeguirCreado`, `onSeguirAceptado`, `onSeguirBorrado`, `onMeGustaCreado` y
 * `onMeGustaBorrado`, en functions/index.js): cuestan una escritura por
 * relación y no crecen con el tamaño de la cuenta. Esto es lo otro, lo que
 * hace falta de vez en cuando y no en cada visita:
 *
 *  · **la primera vez**, para las cuentas y las relaciones que ya existían
 *    antes de que hubiera triggers. Sin esto salen con una raya en el perfil
 *    (`null` = "no consta", que a propósito NO es lo mismo que cero);
 *  · **si algo se descuadra**, porque un trigger no llegó a correr o porque
 *    alguien tocó datos a mano.
 *
 * Es idempotente y sólo escribe lo que no cuadra. Reconciliar, no adivinar.
 *
 * No hace falta acordarse del NODE_PATH: si `firebase-admin` no se resuelve, el
 * guión se relanza con el de `firebase/functions/node_modules`, igual que
 * `limpiar-qa.js`.
 */
'use strict';

try {
  require.resolve('firebase-admin/app');
} catch (e) {
  const path = require('node:path');
  if (process.env.MOODI_RELANZADO) {
    console.error('No encuentro firebase-admin ni con NODE_PATH. ¿Falta `npm i` en firebase/functions?');
    process.exit(1);
  }
  const { spawnSync } = require('node:child_process');
  const r = spawnSync(process.execPath, [__filename, ...process.argv.slice(2)], {
    stdio: 'inherit',
    env: {
      ...process.env,
      NODE_PATH: path.join(__dirname, 'functions', 'node_modules'),
      MOODI_RELANZADO: '1',
    },
  });
  process.exit(r.status ?? 1);
}

process.env.FIRESTORE_EMULATOR_HOST ||= '127.0.0.1:8181';
process.env.GCLOUD_PROJECT ||= 'demo-moodi';

const { initializeApp } = require('firebase-admin/app');
const { getFirestore } = require('firebase-admin/firestore');

initializeApp({ projectId: 'demo-moodi' });
const db = getFirestore();

const args = process.argv.slice(2);
const ESCRIBIR = args.includes('--escribir');
const soloUids = (() => {
  const i = args.indexOf('--uids');
  return i >= 0 && args[i + 1] ? new Set(args[i + 1].split(',').map((x) => x.trim()).filter(Boolean)) : null;
})();

/**
 * Un solo barrido de `follows` para las dos direcciones. Recorrer la colección
 * entera una vez y sumar en memoria es lo barato: la alternativa (dos consultas
 * por usuario) son 2×N consultas.
 */
async function contarSeguimientos() {
  const seguidores = new Map();
  const seguidos = new Map();
  const suma = (m, k) => m.set(k, (m.get(k) || 0) + 1);
  let desde = null;
  for (;;) {
    let q = db.collection('follows').orderBy('__name__').limit(500);
    if (desde) q = q.startAfter(desde);
    const s = await q.get();
    if (s.empty) break;
    for (const d of s.docs) {
      // Sólo los ACEPTADOS, que es exactamente lo que cuentan los triggers: una
      // solicitud pendiente todavía no es un seguidor.
      if (d.get('state') !== 'activo') continue;
      const from = d.get('from');
      const to = d.get('to');
      if (from) suma(seguidos, from);
      if (to) suma(seguidores, to);
    }
    if (s.size < 500) break;
    desde = s.docs[s.docs.length - 1];
  }
  return { seguidores, seguidos };
}

/**
 * "Me gusta" recibidos por dueño. Va por grupo de colección (`megusta` cuelga
 * de cada foto) y resuelve el dueño con el documento de la foto, cacheado: sin
 * la caché serían tantas lecturas de `fotos` como "me gusta" haya.
 *
 * Un "me gusta" cuya foto ya no existe NO cuenta: es lo mismo que hace
 * `onFotoDeleted`, que los descuenta al borrar la historia.
 */
async function contarMeGusta() {
  const porDueno = new Map();
  const duenoDe = new Map();
  let desde = null;
  for (;;) {
    let q = db.collectionGroup('megusta').orderBy('__name__').limit(500);
    if (desde) q = q.startAfter(desde);
    const s = await q.get();
    if (s.empty) break;
    for (const d of s.docs) {
      const foto = d.ref.parent.parent;
      if (!foto) continue;
      if (!duenoDe.has(foto.id)) {
        const f = await foto.get().catch(() => null);
        duenoDe.set(foto.id, f && f.exists ? f.get('userId') || null : null);
      }
      const dueno = duenoDe.get(foto.id);
      if (dueno) porDueno.set(dueno, (porDueno.get(dueno) || 0) + 1);
    }
    if (s.size < 500) break;
    desde = s.docs[s.docs.length - 1];
  }
  return porDueno;
}

(async () => {
  const { seguidores, seguidos } = await contarSeguimientos();
  const likes = await contarMeGusta();

  const users = await db.collection('users').listDocuments();
  let tocados = 0;
  let repasados = 0;
  for (const ref of users) {
    if (soloUids && !soloUids.has(ref.id)) continue;
    const d = await ref.get();
    if (!d.exists) continue;
    repasados += 1;
    const quiere = {
      seguidoresCount: seguidores.get(ref.id) || 0,
      seguidosCount: seguidos.get(ref.id) || 0,
      likesCount: likes.get(ref.id) || 0,
    };
    const cambia = {};
    for (const [k, v] of Object.entries(quiere)) {
      if (d.get(k) !== v) cambia[k] = v;
    }
    if (!Object.keys(cambia).length) continue;
    tocados += 1;
    const antes = Object.keys(cambia).map((k) => `${k}: ${d.get(k) === undefined ? '—' : d.get(k)} → ${cambia[k]}`);
    console.log(`${ref.id}  ${antes.join(', ')}`);
    if (ESCRIBIR) await ref.update(cambia);
  }

  console.log('');
  console.log(`${repasados} fichas repasadas, ${tocados} descuadradas.`);
  if (!ESCRIBIR && tocados) console.log('En seco: no se ha escrito nada. Repite con --escribir.');
  process.exit(0);
})().catch((e) => {
  console.error(e);
  process.exit(1);
});

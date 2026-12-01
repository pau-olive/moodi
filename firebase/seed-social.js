/**
 * Siembra lo SOCIAL de la demo: quién sigue a quién y las carpetas de
 * destacados con nombre.
 *
 *   node seed-social.js                → usa el dueño de siempre
 *   node seed-social.js <uid>          → cuelga los seguimientos de otra cuenta
 *   MOODI_ANCLA_UID=<uid> node seed-social.js
 *
 * Va DESPUÉS de `seed.js` (necesita las fichas y saber quién es privado) y de
 * `seed-fotos.js` (las carpetas de destacados se llenan con historias ya
 * caducadas, que las crea aquél). Los tres entran por `./demo.sh`.
 *
 * ── Por qué hace falta ─────────────────────────────────────────────────────
 * Sin seguimientos no se puede probar casi nada de lo nuevo: las pestañas de
 * seguidores y seguidos salen vacías, un perfil privado se comporta igual que
 * otro (todos cerrados), y el chat cerrado tampoco se distingue, porque la
 * diferencia entre «puedo escribir» y «candado» ES el seguimiento.
 *
 * Por eso el reparto cubre los CUATRO casos cruzados con el dueño, y no sólo
 * el fácil:
 *
 *   · MUTUO          los dos se siguen (Laura, Marina, Claudia)
 *   · SÓLO DE IDA    él sigue, no le siguen (Dani, Saray, Alex, Javi, Iris)
 *   · SÓLO DE VUELTA le siguen, él no (Bruno, Rocío, Nour, Bilal, Iván…)
 *   · PENDIENTE      él ha pedido seguir a una privada y no le han contestado
 *                    (Emma) — la solicitud que se queda esperando
 *
 * Y encima de eso, los cruces que dan sentido a la privacidad:
 *   · Claudia es PRIVADA y mutua        → su contenido SE VE
 *   · Dani es PRIVADO y él le sigue     → SE VE (basta con seguirle a él)
 *   · Nour es PRIVADA y ella le sigue   → NO se ve (seguir es de ida)
 *   · Lucía es PRIVADA y sin relación   → NO se ve
 *   · Saray tiene el CHAT CERRADO y él la sigue → puede escribirle
 *   · Bilal tiene el CHAT CERRADO y sólo le sigue ÉL a él → candado
 *
 * ── Idempotente ───────────────────────────────────────────────────────────
 * Todo lo que se escribe aquí lleva `demoSocial: true` y se borra al empezar.
 * Así se puede relanzar sin duplicar y sin tocar los seguimientos de nadie
 * más: ni los de la app de verdad, ni los `qaTira` de `qa/sembrar-tira.js`.
 */
require('./cerrojo.js').tomar(__filename);

process.env.FIRESTORE_EMULATOR_HOST ||= '127.0.0.1:8181';
process.env.FIREBASE_AUTH_EMULATOR_HOST ||= '127.0.0.1:9099';
process.env.GCLOUD_PROJECT ||= 'demo-moodi';

const { initializeApp } = require('firebase-admin/app');
const { getFirestore, Timestamp } = require('firebase-admin/firestore');

initializeApp({ projectId: process.env.GCLOUD_PROJECT || 'demo-moodi' });
const db = getFirestore();

/** El dueño: la cuenta estable desde la que se mira la demo. */
const DUENO = process.argv[2] || process.env.MOODI_ANCLA_UID || 'demo_pau';

const H = 3600 * 1000;
const u = (id) => `demo_${id}`;

// Quién sigue al DUEÑO (seguimiento ya aceptado).
const ME_SIGUEN = ['laura', 'marina', 'claudia', 'bruno', 'rocio', 'nour', 'bilal', 'ivan', 'aitana', 'txell', 'l1', 'l3'];

// A quién sigue el DUEÑO (aceptado). Los tres primeros son los mutuos.
const SIGO = ['laura', 'marina', 'claudia', 'dani', 'saray', 'alex', 'javi', 'iris'];

// Solicitud del dueño a una privada que todavía no ha contestado.
const PENDIENTES = ['emma'];

// Seguimientos ENTRE la propia gente de demostración. No son decorado: sin
// ellos, cada ficha que se abre dice "0 seguidores" y el perfil parece vacío
// aunque el de uno esté lleno. Van en pares [quien sigue, a quién].
const ENTRE_ELLOS = [
  ['marina', 'laura'], ['laura', 'marina'], ['bruno', 'laura'], ['rocio', 'laura'],
  ['nerea', 'laura'], ['aitana', 'laura'], ['javi', 'laura'], ['txell', 'laura'],
  ['ivan', 'marina'], ['saray', 'marina'], ['bilal', 'ivan'], ['marina', 'ivan'],
  ['pau', 'javi'], ['rocio', 'javi'], ['bruno', 'javi'],
  ['iris', 'claudia'], ['hugo', 'claudia'], ['dani', 'claudia'],
  ['gerard', 'alex'], ['alex', 'gerard'], ['lucia', 'alex'],
  ['nour', 'nerea'], ['nerea', 'sergi'], ['sergi', 'nerea'],
  ['adria', 'emma'], ['emma', 'iris'], ['saray', 'txell'], ['txell', 'saray'],
];

// ── Carpetas de destacados ─────────────────────────────────────────────────
//
// Sólo dos personas llevan carpetas, y a propósito: son la excepción, no lo
// normal. Se llenan con SUS historias ya caducadas (las que sembró
// `seed-fotos.js` con `destacada: true` y sin `expiresAt`), que es exactamente
// lo que la app deja meter en una carpeta.
const CARPETAS = {
  laura: [
    { nombre: 'Sónar 25', cuantas: 2, hace: 90 },
    { nombre: 'Sábados', cuantas: 2, hace: 40 },
  ],
  javi: [
    { nombre: 'Cabina', cuantas: 3, hace: 60 },
  ],
};

async function borrarSembrado(col) {
  const s = await db.collection(col).where('demoSocial', '==', true).get();
  let lote = db.batch();
  let n = 0;
  for (const d of s.docs) {
    lote.delete(d.ref);
    if (++n % 400 === 0) { await lote.commit(); lote = db.batch(); }
  }
  await lote.commit();
  return s.size;
}

async function main() {
  const dueno = await db.doc(`users/${DUENO}`).get();
  if (!dueno.exists) {
    console.error(`No existe la cuenta ${DUENO}. Pásame el uid de quien mira la demo.`);
    process.exit(1);
  }

  const viejos = await borrarSembrado('follows');
  const viejasCarpetas = await borrarSembrado('destacados');
  if (viejos || viejasCarpetas) {
    console.log(`Borrados ${viejos} seguimientos y ${viejasCarpetas} carpetas de la siembra anterior`);
  }

  const ahora = Date.now();
  const lote = db.batch();
  let n = 0;

  /**
   * Un seguimiento. El id es determinista (`{from}_{to}`), igual que en la
   * app: así no puede haber dos "sigues" del mismo par y las reglas pueden
   * comprobar que el `from` es quien escribe mirando el propio id.
   */
  const seguir = (from, to, state, horas) => {
    if (from === to) return;
    lote.set(db.doc(`follows/${from}_${to}`), {
      from,
      to,
      state,
      createdAt: Timestamp.fromMillis(ahora - horas * H),
      // `acceptedAt` sólo en los aceptados: una solicitud pendiente que lo
      // llevara sería una contradicción escrita en el documento.
      ...(state === 'activo' ? { acceptedAt: Timestamp.fromMillis(ahora - (horas - 1) * H) } : {}),
      demoSocial: true,
    });
    n++;
  };

  ME_SIGUEN.forEach((id, i) => seguir(u(id), DUENO, 'activo', 200 - i * 7));
  SIGO.forEach((id, i) => seguir(DUENO, u(id), 'activo', 180 - i * 9));
  PENDIENTES.forEach((id, i) => seguir(DUENO, u(id), 'pendiente', 6 + i));
  ENTRE_ELLOS.forEach(([a, b], i) => seguir(u(a), u(b), 'activo', 300 - i * 3));

  await lote.commit();

  // ── Carpetas ─────────────────────────────────────────────────────────────
  let carpetas = 0;
  for (const [quien, suyas] of Object.entries(CARPETAS)) {
    const uid = u(quien);
    const ficha = await db.doc(`users/${uid}`).get();
    if (!ficha.exists) continue;
    // Sus historias ya caducadas, de más nueva a más vieja. Se filtra en
    // memoria y no con un `where('expiresAt', '==', null)`: Firestore no sabe
    // consultar "campo que no está".
    const fotos = await db.collection('fotos').where('userId', '==', uid).where('kind', '==', 'historia').get();
    const archivo = fotos.docs
      .filter((d) => !d.get('expiresAt'))
      .sort((a, b) => (b.get('createdAt')?.toMillis() || 0) - (a.get('createdAt')?.toMillis() || 0));
    let i = 0;
    for (const c of suyas) {
      const trozo = archivo.slice(i, i + c.cuantas);
      i += c.cuantas;
      if (!trozo.length) continue;      // sin historias viejas no hay carpeta
      await db.collection('destacados').add({
        userId: uid,
        nombre: c.nombre,
        fotoIds: trozo.map((d) => d.id),
        portadaFotoId: trozo[0].id,
        // El mismo sello que llevan las fotos: las reglas lo comprueban contra
        // la ficha del autor, así que tiene que decir la verdad.
        autorPrivado: ficha.get('profilePrivate') === true,
        archivada: false,
        createdAt: Timestamp.fromMillis(ahora - c.hace * H),
        demoSocial: true,
      });
      carpetas++;
    }
  }

  console.log(`Sembrados ${n} seguimientos alrededor de ${dueno.get('name') || DUENO}:`);
  console.log(`  · ${ME_SIGUEN.length} le siguen · ${SIGO.length} le sigue él (3 mutuos) · ${PENDIENTES.length} solicitud pendiente a una privada`);
  console.log(`  · ${ENTRE_ELLOS.length} entre la propia gente de demostración`);
  console.log(`  · ${carpetas} carpetas de destacados con nombre`);
  console.log('  · privadas: Claudia (mutua) y Dani (él les sigue) SE VEN; Nour (sólo ella) y Lucía (sin relación) NO');
  console.log('  · chat cerrado: Saray abierto (él la sigue) · Bilal y Txell con candado');
}

main().then(() => process.exit(0)).catch((e) => {
  console.error(e);
  process.exit(1);
});

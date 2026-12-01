// Mueve la gente de demostración a donde esté quien usa la app.
//
// Los perfiles de ejemplo se siembran alrededor de un punto fijo de Barcelona.
// Si quien abre la app está en otro sitio —Pau estaba a 10 km—, no hay nadie a
// menos de 500 m y la pantalla dice la verdad: "nadie cerca". Para una demo eso
// es indistinguible de estar rota.
//
// La app ya los recoloca al conceder la ubicación (`syncDemoNeighbours`), pero
// cualquier resiembra los devuelve al punto fijo. Esto lo arregla desde fuera:
// coge la última posición conocida de la persona real más reciente y coloca a
// los demo a su alrededor, con el mismo reparto que la Cloud Function.
require('./cerrojo.js').tomar(__filename);

process.env.FIRESTORE_EMULATOR_HOST ||= '127.0.0.1:8181';
process.env.GCLOUD_PROJECT ||= 'demo-moodi';

const { initializeApp } = require('firebase-admin/app');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');

initializeApp({ projectId: 'demo-moodi' });
const db = getFirestore();

// Los mismos huecos que usa `syncDemoNeighbours`, para que la foto sea idéntica
// se recoloque desde la app o desde aquí.
const LEJOS = [
  [700, 25], [740, 30], [780, 35], [820, 40],
  [1300, 205], [1350, 210], [1420, 215], [1480, 220],
  [1600, 295], [1680, 300], [1740, 305], [1800, 310],
];

// Cuentas de usar y tirar de los barridos de QA. NO deben mandar nunca: cada
// agente que prueba la app crea una, y si la más reciente gana, la gente de
// demostración acaba en Madrid o al otro lado de la ciudad — y a quien esté
// mirando la demo de verdad se le vacía el mapa a media sesión. Ése era el
// motivo real de "los demos ya no salen": no caducaban, se iban de viaje.
const ES_QA = /^\s*(qa|test|prueba)\b/i;

/**
 * LAS CUENTAS DE TIRA DE QA (`demo_qatira_00`…) NO SON GENTE DE LA DEMO.
 *
 * Las siembra `qa/sembrar-tira.js` para probar listas largas —seguidores,
 * seguidos, la tira de historias— y son cuarenta. Llevan el prefijo `demo_`
 * a propósito, porque la limpieza de cuentas sólo salva lo que empieza por ahí
 * (`docs/qa-cuentas.md`), pero ese mismo prefijo las metía aquí en el saco de
 * «los de cerca»: cuarenta desconocidos plantados dentro de los 500 m del
 * dueño, que le llenaban Cerca y el mapa y tapaban a las 36 personas que la
 * demo sí quiere enseñar.
 *
 * No se borran —el agente que prueba las pestañas de seguidores las necesita,
 * y para eso la distancia da igual—: se mandan LEJOS, a su propio anillo de 2
 * a 4 km, fuera del radio de Cerca y en abanico para que en el mapa no se
 * apilen unas encima de otras.
 */
const ES_TIRA_QA = /^demo_qatira_/;

/** Anillo propio de la tira: 2-4 km, repartidas en abanico. */
function huecoTira(i) {
  return [2000 + (i % 9) * 250, (i * 47) % 360];
}

/** Cuánto hace como mucho que se vio a alguien para poder anclar en él. */
const ANCLA_MAX_MS = 6 * 3600 * 1000;

/**
 * ANCLA PREFERENTE Y ESTABLE (14-ago-2026).
 *
 * Antes el ancla era «la persona real más reciente». En una máquina compartida
 * con cinco agentes probando a la vez eso no se sostiene: cada barrido de QA
 * crea una cuenta, entra desde sus propias coordenadas y se lleva a las 27
 * personas de demostración con él. Al dueño se le vaciaba Cerca a media
 * sesión —«no me sale nadie»— porque la demo se había ido a 11 km.
 *
 * Ahora manda SIEMPRE la cuenta del dueño si tiene ubicación, sin mirar
 * cuándo se la vio por última vez: es la única cuenta estable del emulador y
 * es el sitio desde donde se mira la demo. Sólo si no existe o no tiene
 * coordenadas se cae al criterio viejo.
 *
 * Se puede cambiar con MOODI_ANCLA_UID, y saltárselo del todo pasando
 * coordenadas por argumento (que sigue mandando por encima de todo).
 */
const ANCLA_UID = process.env.MOODI_ANCLA_UID || 'demo_pau';

/**
 * Ancla fija, si se pide. Manda por encima de todo:
 *   node mover-demo.js 41.3919 2.1650
 *   MOODI_DEMO_ANCLA="41.3919,2.1650" node mover-demo.js
 */
function anclaExplicita() {
  const [a, b] = process.argv.slice(2);
  if (isFinite(Number(a)) && isFinite(Number(b))) {
    return { lat: Number(a), lng: Number(b), ms: Date.now(), nombre: 'coordenadas del argumento' };
  }
  const env = String(process.env.MOODI_DEMO_ANCLA || '').split(',');
  if (env.length === 2 && isFinite(Number(env[0])) && isFinite(Number(env[1]))) {
    return { lat: Number(env[0]), lng: Number(env[1]), ms: Date.now(), nombre: 'MOODI_DEMO_ANCLA' };
  }
  return null;
}

async function main() {
  const users = await db.collection('users').get();

  // La persona real más reciente manda: es quien está mirando la demo. Pero
  // sólo cuenta si es una persona de verdad (no una cuenta de QA) y si se la
  // ha visto hace poco; si no, la demo se queda donde está, que es mucho mejor
  // que teletransportarla lejos de quien la esté mirando.
  let ancla = anclaExplicita();

  // El dueño manda. Sin caducidad: aunque lleve un día sin abrir la app, su
  // sitio sigue siendo el sitio bueno para dejar la demo.
  if (!ancla && ANCLA_UID) {
    const suyo = users.docs.find((d) => d.id === ANCLA_UID);
    const lat = suyo && suyo.get('lat');
    const lng = suyo && suyo.get('lng');
    if (typeof lat === 'number' && typeof lng === 'number') {
      ancla = { lat, lng, ms: Date.now(), nombre: `${suyo.get('name') || ANCLA_UID} (ancla fija)` };
    }
  }

  if (!ancla) {
    const corte = Date.now() - ANCLA_MAX_MS;
    for (const doc of users.docs) {
      if (doc.id.startsWith('demo_')) continue;
      const nombre = String(doc.get('name') || '');
      if (ES_QA.test(nombre)) continue;
      const lat = doc.get('lat');
      const lng = doc.get('lng');
      if (typeof lat !== 'number' || typeof lng !== 'number') continue;
      const visto = doc.get('lastOnline');
      const ms = visto && visto.toMillis ? visto.toMillis() : 0;
      if (ms < corte) continue;
      if (!ancla || ms > ancla.ms) ancla = { lat, lng, ms, nombre: nombre || doc.id };
    }
  }
  if (!ancla) {
    console.log('Nadie real y reciente con ubicación: la demo se queda donde está.');
    return;
  }

  const mLat = 1 / 111320;
  const mLng = 1 / (111320 * Math.cos((ancla.lat * Math.PI) / 180));

  const lote = db.batch();
  let iCerca = 0;
  let iLejos = 0;
  let iTira = 0;
  let n = 0;
  for (const doc of users.docs) {
    if (!doc.id.startsWith('demo_')) continue;
    let metros;
    let rumbo;
    if (ES_TIRA_QA.test(doc.id)) {
      const [mt, br] = huecoTira(iTira++);
      metros = mt;
      rumbo = br * (Math.PI / 180);
    } else if (doc.get('lejos') === true) {
      const m = /^demo_l(\d+)$/.exec(doc.id);
      const hueco = m ? Number(m[1]) - 1 : iLejos;
      iLejos++;
      const [mt, br] = LEJOS[((hueco % LEJOS.length) + LEJOS.length) % LEJOS.length];
      metros = mt;
      rumbo = br * (Math.PI / 180);
    } else {
      const i = iCerca++;
      // Mismo reparto que la Cloud Function: por todo el radio, para que la
      // lista no repita la misma distancia una y otra vez.
      metros = 18 + ((i * 97) % 47) * 10 + (i % 4) * 7;
      rumbo = ((i * 137) % 360) * (Math.PI / 180);
    }
    lote.update(doc.ref, {
      lat: ancla.lat + metros * Math.cos(rumbo) * mLat,
      lng: ancla.lng + metros * Math.sin(rumbo) * mLng,
      lastOnline: FieldValue.serverTimestamp(),
    });
    n++;
  }
  await lote.commit();
  if (iTira) console.log(`(${iTira} cuentas de tira de QA mandadas a 2-4 km: no son gente de la demo, no pueden llenar el mapa del dueño)`);
  console.log(`Movidas ${n} personas de demostración alrededor de ${ancla.nombre} (${ancla.lat.toFixed(5)}, ${ancla.lng.toFixed(5)}).`);
}

main().catch((e) => {
  console.error('no se pudo mover la demo:', e.message);
  process.exit(1);
});

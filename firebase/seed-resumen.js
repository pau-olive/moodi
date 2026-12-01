/**
 * Siembra HISTORIAL de un mes para poder probar el resumen mensual.
 *
 *   node seed-resumen.js                 → en seco: dice qué escribiría
 *   node seed-resumen.js --escribir      → lo escribe
 *   node seed-resumen.js --limpiar       → borra SOLO lo que sembró esto
 *   node seed-resumen.js --mes 2026-07   → otro mes (por defecto, el actual)
 *
 * POR QUÉ HACE FALTA. El resumen del mes se calcula sobre `moods`, `fotos` de
 * historia y `heartHits`. La semilla de demo (`demo.sh`) no siembra NADA de
 * eso: deja 36 fichas con su mood puesto y sus fotos de perfil, y las tres
 * colecciones a cero. Sin historial no hay nada que resumir y no se puede
 * distinguir "la consulta está mal" de "no hay datos". Ver docs/resumen-mensual.md §0.
 *
 * QUÉ SIEMBRA, Y POR QUÉ ASÍ:
 *  · `moods` — un apunte por salida, con `createdAt` repartido por NOCHES (la
 *    ventana 06:00→06:00 que usa `moodDawn`), no por días de calendario. Las
 *    horas salen concentradas al final del día, que es cuando la gente pone
 *    mood de verdad; si se sembraran uniformes, la tarjeta de "la hora a la que
 *    sales" daría las 12:00 siempre y parecería que el cálculo está roto.
 *  · `fotos` kind:'historia' — SIN `expiresAt`, a propósito. Con él,
 *    `expireStories` (cada 15 min) las borraría al instante por estar fechadas
 *    en el pasado, y encima `onFotoDeleted` iría a Storage a por unos ficheros
 *    que no existen.
 *  · `heartHits` — recibos ya revelados (`revealAt` en el pasado). No se tocan
 *    `hearts` ni `heartLedger`: crear un `hearts` dispara `onHeartCreated`, que
 *    fabricaría su propio recibo y duplicaría la cifra.
 *
 * TODO lo que escribe lleva `sembradoResumen: true`. `--limpiar` borra por ese
 * campo y por nada más, así que no puede llevarse por delante datos de verdad.
 *
 * NO se ejecuta solo, y en seco por defecto: la base de demo la comparten
 * varias personas y meterle historial falso sin avisar es ensuciarles la QA.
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
    env: { ...process.env, NODE_PATH: path.join(__dirname, 'functions', 'node_modules'), MOODI_RELANZADO: '1' },
  });
  process.exit(r.status ?? 1);
}

process.env.FIRESTORE_EMULATOR_HOST ||= '127.0.0.1:8181';
process.env.GCLOUD_PROJECT ||= 'demo-moodi';

const { initializeApp } = require('firebase-admin/app');
const { getFirestore, Timestamp } = require('firebase-admin/firestore');

initializeApp({ projectId: 'demo-moodi' });
const db = getFirestore();

/**
 * ESCRIBIR EN LOTES, Y CON FRENO.
 *
 * La primera versión hacía un `await` por documento: cientos de idas y vueltas
 * en serie contra un emulador que comparten una docena larga de agentes. No es
 * que fuera lento —es que NO TERMINABA: el sembrado seguía vivo veinte minutos
 * después, y al lanzar el `--limpiar` encima los dos se pisaron y los recuentos
 * oscilaban (338 moods → 252 → 305) porque uno borraba mientras el otro
 * escribía. Medido el 21-ago-2026.
 *
 * `BulkWriter` agrupa y paraleliza, pero por defecto arranca en 500 ops/s y
 * sube: eso aquí es tumbar la QA de los demás. Se le pone un techo explícito y
 * modesto. Si hay que ir más rápido en una base propia, se sube ESTE número y
 * nada más.
 */
const OPS_POR_SEGUNDO = 60;

function lote(nombre) {
  const w = db.bulkWriter({ throttling: { maxOpsPerSecond: OPS_POR_SEGUNDO } });
  let n = 0;
  const t0 = Date.now();
  w.onWriteError((err) => {
    // Reintentos acotados: el emulador devuelve errores transitorios cuando
    // varios agentes escriben a la vez, y rendirse a la primera dejaría el
    // sembrado a medias — que es peor que no sembrar.
    if (err.failedAttempts < 5) return true;
    console.log(`  ${nombre}: ${err.documentRef.path} falló ${err.failedAttempts} veces: ${err.message}`);
    return false;
  });
  let fallos = 0;
  // CADA operación de `BulkWriter` devuelve una promesa PROPIA, y la que se
  // rinde tras los reintentos RECHAZA. Sin un `catch` por operación eso es un
  // unhandled rejection, y en Node 22 un unhandled rejection **mata el
  // proceso**: el sembrado se caía entero por un solo documento perdido, con
  // un volcado de mil líneas y sin decir cuántos había escrito. El `close()`
  // de abajo sigue esperando a todas.
  const cuenta = (pr) => {
    n += 1;
    if (n % 250 === 0) console.log(`  ${nombre}: ${n}…`);
    pr.catch(() => { fallos += 1; });
  };
  return {
    set: (ref, datos) => cuenta(w.set(ref, datos)),
    // `set` y no `create`: con ids aleatorios no puede haber choque, y `create`
    // convierte un reintento sobre un documento que sí llegó a escribirse en un
    // fallo permanente (`ALREADY_EXISTS`).
    create: (ref, datos) => cuenta(w.set(ref, datos)),
    del: (ref) => cuenta(w.delete(ref)),
    async cerrar() {
      await w.close();
      const seg = ((Date.now() - t0) / 1000).toFixed(1);
      console.log(`  ${nombre}: ${n} operaciones en ${seg}s (${n ? (n / seg).toFixed(0) : 0}/s)` +
        (fallos ? ` · ${fallos} FALLIDAS` : ''));
      return n;
    },
  };
}

const args = process.argv.slice(2);
const ESCRIBIR = args.includes('--escribir');
const LIMPIAR = args.includes('--limpiar');
const MES = (() => {
  const i = args.indexOf('--mes');
  if (i >= 0 && /^\d{4}-\d{2}$/.test(args[i + 1] || '')) return args[i + 1];
  const n = new Date();
  return `${n.getFullYear()}-${String(n.getMonth() + 1).padStart(2, '0')}`;
})();

const MARCA = 'sembradoResumen';

/**
 * La INSTANTÁNEA de `users/*\/resumen/*` de antes de sembrar.
 *
 * Sembrar dispara `onMoodCreado`/`onHistoriaCreada`, que escriben agregados; y
 * borrar lo sembrado NO los deshace, porque son incrementos. Sin esto,
 * `--limpiar` dejaría la base con contadores inflados por historial que ya no
 * existe — y encima mezclados con los de la QA de verdad que están haciendo
 * otros. Así que antes de escribir nada se guarda cómo estaba la colección
 * entera, y `--limpiar` la repone tal cual.
 */
const path = require('node:path');
const fsys = require('node:fs');
const INSTANTANEA = path.join(__dirname, '.resumen-antes.json');
const MAX_HORAS_INSTANTANEA = 6;

async function guardarInstantanea() {
  const q = await db.collectionGroup('resumen').get();
  const datos = q.docs.map((d) => ({ ruta: d.ref.path, datos: JSON.parse(JSON.stringify(d.data())) }));
  fsys.writeFileSync(INSTANTANEA, JSON.stringify(datos, null, 1));
  console.log(`instantánea guardada: ${datos.length} resúmenes en ${path.basename(INSTANTANEA)}`);
}

async function reponerInstantanea() {
  if (!fsys.existsSync(INSTANTANEA)) {
    console.log('no hay instantánea: no repongo nada (los agregados se pueden recalcular con recontar-resumen.js).');
    return;
  }
  // ── LA INSTANTÁNEA CADUCA ───────────────────────────────────────────────
  // Se repone con `set` SIN merge: el documento vuelve exacto a como estaba
  // cuando se tomó la foto. Eso está bien a los diez minutos y es destructivo
  // a las diez horas — por medio ha entrado tráfico de QA de verdad, y
  // reponer una foto vieja lo borra sin avisar. Ya pasó: una foto de las 13:35
  // habría borrado los `generadoAt` que se pusieron después.
  //
  // Caducada, no se repone NADA y se manda a `recontar-resumen.js`, que
  // recalcula los agregados desde los datos de origen. Es más lento y es
  // siempre correcto, que es el orden bueno de esas dos cosas.
  const horas = (Date.now() - fsys.statSync(INSTANTANEA).mtimeMs) / 3600e3;
  if (horas > MAX_HORAS_INSTANTANEA && !process.argv.includes('--forzar-instantanea')) {
    console.log(`la instantánea tiene ${horas.toFixed(1)} h y no la repongo: por medio ha podido entrar QA de verdad`);
    console.log('  · para recalcular desde los datos de origen:  node recontar-resumen.js --escribir');
    console.log('  · si de verdad quieres esa foto tal cual:     --forzar-instantanea');
    return;
  }
  const datos = JSON.parse(fsys.readFileSync(INSTANTANEA, 'utf8'));
  const previos = new Map(datos.map((d) => [d.ruta, d.datos]));
  const ahora = await db.collectionGroup('resumen').get();

  // REPONER PRIMERO, BORRAR DESPUÉS, y no al revés. Si esto se corta a la
  // mitad, lo que queda es un estado con datos de más (recuperable con otra
  // pasada) y nunca uno con datos de menos. Borrar primero deja el hueco.
  let repuestos = 0, borrados = 0;
  const w = lote('reponiendo');
  for (const d of ahora.docs) {
    const antes = previos.get(d.ref.path);
    if (antes) {
      // `set` sin merge: el documento vuelve EXACTAMENTE a como estaba, sin
      // arrastrar claves que sembramos nosotros.
      w.set(d.ref, antes);
      repuestos += 1;
      previos.delete(d.ref.path);
    }
  }
  for (const [ruta, dd] of previos) { w.set(db.doc(ruta), dd); repuestos += 1; }
  await w.cerrar();

  const wb = lote('sobrantes');
  for (const d of ahora.docs) {
    if (!previos.has(d.ref.path) && !datos.some((x) => x.ruta === d.ref.path)) {
      wb.del(d.ref);                            // no existía antes de sembrar
      borrados += 1;
    }
  }
  await wb.cerrar();

  fsys.unlinkSync(INSTANTANEA);
  console.log(`resúmenes repuestos: ${repuestos} · borrados los que no existían antes: ${borrados}`);
}
const MOODS = ['conocer_gente', 'fiesta', 'buen_rollo', 'after', 'relax', 'no_molestar'];
// Frases del catálogo, cortas y repetibles: la tarjeta de "lo que escribiste"
// necesita que alguna se REPITA, o siempre saldrá un empate a uno.
const FRASES = ['Ocupado', 'Salgo esta noche', 'Tomando algo', 'Sin plan', 'De after', 'Tranqui'];

/** Azar reproducible: dos vueltas con el mismo mes siembran lo mismo. */
function rnd(semilla) {
  let h = 2166136261;
  for (const c of String(semilla)) h = Math.imul(h ^ c.charCodeAt(0), 16777619);
  return () => {
    h = Math.imul(h ^ (h >>> 15), 2246822507);
    h = Math.imul(h ^ (h >>> 13), 3266489909);
    return ((h ^= h >>> 16) >>> 0) / 4294967296;
  };
}

/** Caduca a las 8 h o al amanecer (06:00), lo mismo que `moodExpiry` de la app. */
function moodExpiry(d) {
  const mas8 = new Date(d.getTime() + 8 * 3600e3);
  let alba = new Date(d.getFullYear(), d.getMonth(), d.getDate(), 6);
  if (alba <= d) alba = new Date(alba.getTime() + 24 * 3600e3);
  return mas8 < alba ? mas8 : alba;
}

async function limpiar() {
  let n = 0;
  const w = ESCRIBIR ? lote('borrando') : null;
  for (const col of ['moods', 'fotos', 'heartHits']) {
    const q = await db.collection(col).where(MARCA, '==', true).get();
    for (const d of q.docs) { if (w) w.del(d.ref); n += 1; }
  }
  if (w) await w.cerrar();
  console.log(ESCRIBIR ? `borrados ${n} documentos sembrados.` : `en seco: borraría ${n} documentos sembrados (añade --escribir).`);
  // Y los agregados, que no se deshacen solos: son incrementos.
  if (ESCRIBIR) await reponerInstantanea();
}

async function sembrar() {
  if (ESCRIBIR) await guardarInstantanea();
  const W = ESCRIBIR ? lote('sembrando') : null;
  const [anio, mes] = MES.split('-').map(Number);
  const diasDelMes = new Date(anio, mes, 0).getDate();

  const us = await db.collection('users').get();
  if (us.empty) { console.log('no hay fichas: arranca la demo primero.'); return; }

  let nMoods = 0, nHistorias = 0, nCorazones = 0;
  const uids = us.docs.map((d) => d.id);

  for (const [idx, doc] of us.docs.entries()) {
    const uid = doc.id;
    const r = rnd(`${uid}|${MES}`);

    // Cuántas noches sale esta persona. Un tercio se queda POR DEBAJO del
    // umbral del resumen (5 moods en 3 noches) a propósito: hay que poder
    // probar el caso "este mes no hay resumen", que es media decisión del
    // diseño y el que más fácil se rompe.
    const flojo = idx % 3 === 0;
    const noches = flojo ? 1 + Math.floor(r() * 2) : 4 + Math.floor(r() * 9);

    // Cada persona tiene un mood y una frase que le pegan más: si todo fuera
    // uniforme no habría dominante y las tarjetas 1 y 5 saldrían siempre a la
    // par, que es justo lo que hay que poder ver funcionando.
    const suyo = MOODS[Math.floor(r() * MOODS.length)];
    const suFrase = FRASES[Math.floor(r() * FRASES.length)];

    const elegidas = new Set();
    while (elegidas.size < Math.min(noches, diasDelMes)) elegidas.add(1 + Math.floor(r() * diasDelMes));

    for (const dia of elegidas) {
      const cuantos = 1 + Math.floor(r() * 2);
      for (let k = 0; k < cuantos; k += 1) {
        // Hora concentrada al final del día: 21:00 + hasta 5 h, que puede
        // cruzar la medianoche. Esa es la forma real de la curva y la que hace
        // que "la hora a la que sales" signifique algo.
        const cuando = new Date(anio, mes - 1, dia, 21, 0, 0);
        cuando.setMinutes(cuando.getMinutes() + Math.floor(r() * 300) + k * 90);
        const mood = r() < 0.55 ? suyo : MOODS[Math.floor(r() * MOODS.length)];
        const frase = r() < 0.5 ? suFrase : FRASES[Math.floor(r() * FRASES.length)];
        if (W) {
          W.create(db.collection('moods').doc(), {
            userId: uid, mood, estado: frase,
            createdAt: Timestamp.fromDate(cuando),
            expiresAt: Timestamp.fromDate(moodExpiry(cuando)),
            [MARCA]: true,
          });
        }
        nMoods += 1;
      }

      // Una historia una noche de cada tres, y música en una de cada tres de
      // ésas: así se ve por qué la tarjeta de música NO entra todavía.
      if (r() < 0.33) {
        const cuando = new Date(anio, mes - 1, dia, 23, Math.floor(r() * 60));
        if (W) {
          W.create(db.collection('fotos').doc(), {
            userId: uid, kind: 'historia', principal: false, autorPrivado: false,
            createdAt: Timestamp.fromDate(cuando),
            caducadaAt: Timestamp.fromDate(cuando),   // ya pasó: no es una historia viva
            mood: suyo, frase: suFrase,
            ...(r() < 0.33 ? { musicaTitulo: ['Ojos de gata', 'Verano azul', 'La noche'][Math.floor(r() * 3)] } : {}),
            // Sin `url` ni `path`: no hay fichero en Storage y `onFotoDeleted`
            // no tiene nada que ir a buscar.
            [MARCA]: true,
          });
        }
        nHistorias += 1;
      }
    }

    // Corazones recibidos, ya revelados. Sin `fromUser` en la mitad, que es como
    // están los recibos viejos (ver `CorazonRecibido` en core/models.dart): la
    // tarjeta tiene que contarlos igual sin remite.
    const recibidos = flojo ? Math.floor(r() * 3) : 3 + Math.floor(r() * 25);
    for (let i = 0; i < recibidos; i += 1) {
      const dia = 1 + Math.floor(r() * diasDelMes);
      const cuando = new Date(anio, mes - 1, dia, Math.floor(r() * 24), 0);
      if (cuando > new Date()) continue;                 // nada revelado en el futuro
      if (W) {
        W.create(db.collection('heartHits').doc(), {
          toUser: uid,
          ...(r() < 0.5 ? { fromUser: uids[Math.floor(r() * uids.length)] } : {}),
          revealAt: Timestamp.fromDate(cuando),
          [MARCA]: true,
        });
      }
      nCorazones += 1;
    }
  }

  if (W) await W.cerrar();

  const cabecera = ESCRIBIR ? 'sembrado' : 'EN SECO (añade --escribir), sembraría';
  console.log(`${cabecera} para ${MES} sobre ${us.size} fichas:`);
  console.log(`  moods:      ${nMoods}`);
  console.log(`  historias:  ${nHistorias}`);
  console.log(`  heartHits:  ${nCorazones}`);
  console.log(`  (1 de cada 3 fichas queda por debajo del umbral, a propósito)`);
  if (ESCRIBIR) {
    console.log('');
    console.log('AHORA: `node recontar-resumen.js --escribir --historias` para cuadrar los agregados.');
    console.log('Los disparadores sólo cogen lo que se escribe estando ellos enganchados;');
    console.log('el historial sembrado hacia atrás hay que reconciliarlo.');
    console.log('Para deshacerlo todo: `node seed-resumen.js --limpiar --escribir`.');
  }
}

(LIMPIAR ? limpiar() : sembrar()).catch((e) => { console.error(e); process.exit(1); });

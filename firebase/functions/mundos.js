/**
 * moodi — LOS DOS MUNDOS: menores (14-17) y adultos (18+).
 *
 * ── La decisión (dueño, 11-nov-2026) ─────────────────────────────────────────
 * moodi se abre a partir de 14 años (LOPDGDD art. 7: desde los 14 el menor
 * consiente él mismo el tratamiento de sus datos). Pero NO en el mismo sitio que
 * los adultos: hay dos mundos estancos, `menor` y `adulto`, y **ninguna
 * superficie los cruza**. Un menor sólo ve, encuentra y contacta a menores; un
 * adulto, sólo a adultos. Al cumplir 18 se pasa de uno a otro.
 *
 * ── Dónde vive el mundo de cada uno ──────────────────────────────────────────
 *  · `users/{uid}.mundo` — lo escribe SÓLO el servidor (aquí). Las reglas no
 *    dejan que el cliente lo ponga, lo cambie ni lo quite. Sale de `birthDate`,
 *    que las reglas ya hacían inmutable.
 *  · la reclamación `mundo` del token (junto a `edad`). Hace falta porque en un
 *    `list` las reglas no pueden comparar contra un valor traído con `get()`:
 *    lo único que viene resuelto con la petición es el token. Es el mismo motivo
 *    por el que ya existía la reclamación `edad`.
 *  · `users/{uid}.mayoriaAt` — sólo en las fichas de MENORES: el instante en
 *    que cumplen 18. Es lo que deja al reloj (`pasarAMayoria`) pedir SÓLO a
 *    quien le toca, en vez de leerse a todos los menores cada vez.
 *
 * ── FALLAR CERRADO, que es lo que de verdad importa ─────────────────────────
 * Hasta hoy la edad seguía la norma «sin dato, sin filtro» (una cuenta sin
 * sello veía a todo el mundo). Con menores dentro eso ya no vale: quien no
 * tiene mundo conocido NO VE A NADIE y nadie le ve. Aquí eso significa que
 * `mundoDeFicha` devuelve null y todo lo que compara mundos con null contesta
 * «no».
 *
 * ── Por qué un fichero aparte ───────────────────────────────────────────────
 * Lo usan `index.js`, `grupos.js` y `etiquetas.js`, que tocan varios agentes a
 * la vez. Si cada uno se copiara su «¿son del mismo mundo?», el día que uno se
 * quedara atrás tendríamos un agujero que no se ve. Uno solo, y todos lo llaman.
 * Tiene que requerirse DESPUÉS de `initializeApp()` (por el `getFirestore()`).
 */
'use strict';

const { onSchedule } = require('firebase-functions/v2/scheduler');
const { getFirestore, FieldValue, Timestamp } = require('firebase-admin/firestore');
const { getAuth } = require('firebase-admin/auth');

const db = getFirestore();

/** Edad mínima para tener cuenta (LOPDGDD art. 7). */
const EDAD_MINIMA = 14;
/** Mayoría de edad: aquí se cambia de mundo. */
const MAYORIA = 18;
const MUNDOS = ['menor', 'adulto'];

/**
 * La franja de «quién me ve» de cada mundo. La de los menores está CLAVADA (no
 * se puede cambiar: las reglas sólo admiten exactamente 14-17); la de los
 * adultos es la de siempre, configurable dentro de 18-120.
 *
 * Que las franjas de los dos mundos NO SE TOQUEN no es casualidad: es lo que
 * hace que la consulta de Cerca de las versiones viejas (que filtra por la
 * franja con la edad del token) tampoco cruce de mundo. Ver la regla de `list`
 * de `users`.
 */
const FRANJA = {
  menor: { min: EDAD_MINIMA, max: MAYORIA - 1 },
  adulto: { min: MAYORIA, max: 120 },
};

/**
 * ── LO QUE UN MENOR NO PUEDE PONERSE: FIESTA, AFTER Y ALCOHOL ─────────────
 *
 * Decisión de Pau (11-nov-2026): «quita los moods de fiesta a menores». Dos
 * piezas, y las dos se aplican en las TRES capas (app, este servidor y las
 * reglas), fallando cerrado: lo que no se sabe que es de un adulto, se trata
 * como de un menor.
 *
 *  · los moods base `fiesta` y `after`, enteros (con todos sus estados);
 *  · cualquier texto —estado del catálogo, mood propio, frase de una historia,
 *    nombre de un grupo— que nombre alcohol o garito. El catálogo de otras
 *    familias también los tiene («Cerveza y charla», «Vermut al sol»).
 *
 * El PATRÓN es el mismo carácter a carácter en los tres sitios
 * (`PATRON_ALCOHOL` aquí, `conAlcohol` en firestore.rules y `kPatronAlcohol`
 * en app/lib/core/menores.dart; `app/test/menores_test.dart` comprueba que no
 * se desincronicen). Se aplica sobre el texto en minúsculas y sin quitar
 * tildes —las reglas no saben quitarlas—, así que las variantes con tilde van
 * escritas dentro. Y no lleva barras invertidas, para poder copiarse tal cual
 * a una cadena de las reglas.
 *
 * Lo que NO pretende: ser un filtro infalible. Es un listón para que el
 * catálogo y la escritura normal no lo ofrezcan a un menor; quien escriba
 * «c3rveza» se lo salta, igual que se salta cualquier filtro de palabras.
 */
const MOODS_SOLO_ADULTOS = ['fiesta', 'after'];
const PATRON_ALCOHOL = '(^|[^a-z0-9áéíóúüñ])(copas?|copichuelas?|cañas?|cañitas?|birras?|birrita|cerve[a-záéíóúñ]*|vinos?|vinitos?|vinac[oa]s?|vermu[a-záéíóúñ]*|vermú[a-záéíóúñ]*|chupitos?|cubatas?|cubalibres?|botell[oó]n[a-záéíóúñ]*|botell[ií]n[a-záéíóúñ]*|alcohol[a-záéíóúñ]*|tequilas?|garitos?|resac[a-záéíóúñ]*|discotecas?|afters?|whisk[a-záéíóúñ]*|vodka|ginebra|gin|gintonics?|mojitos?|sangr[ií]as?|kalimotxo|calimocho|c[oó]ctel[a-záéíóúñ]*|cocktails?|pubs?|borrach[a-záéíóúñ]*|cerveceo|bebercio|copeo|priva|privar|barra)([^a-z0-9áéíóúüñ]|$)';
const RE_ALCOHOL = new RegExp(PATRON_ALCOHOL);

/** ¿Nombra alcohol o garito? (minúsculas; las tildes van en el patrón). */
function textoConAlcohol(texto) {
  return typeof texto === 'string' && RE_ALCOHOL.test(texto.toLowerCase());
}

/**
 * ¿Puede ponerse esto alguien de [mundo]? Sólo un ADULTO confirmado puede
 * todo; un menor —o alguien de quien no se sabe el mundo— no puede ni las
 * bases de fiesta/after ni textos con alcohol.
 */
function moodPermitido(mundo, { base = null, textos = [] } = {}) {
  if (mundo === 'adulto') return true;
  if (base && MOODS_SOLO_ADULTOS.includes(base)) return false;
  return !textos.some(textoConAlcohol);
}

/**
 * Los años cumplidos a día de hoy (en UTC, que es como se guarda `birthDate`).
 * Null si no hay fecha que valga.
 */
function edadDe(birthDate, hoy = new Date()) {
  if (!birthDate) return null;
  const n = birthDate.toDate ? birthDate.toDate() : new Date(birthDate);
  if (Number.isNaN(n.getTime())) return null;
  let e = hoy.getUTCFullYear() - n.getUTCFullYear();
  const m = hoy.getUTCMonth() - n.getUTCMonth();
  if (m < 0 || (m === 0 && hoy.getUTCDate() < n.getUTCDate())) e -= 1;
  return e;
}

/** El mundo que toca a una edad. Por debajo de 14, NINGUNO (no hay cuenta). */
function mundoDeEdad(edad) {
  if (typeof edad !== 'number' || !Number.isFinite(edad)) return null;
  if (edad >= MAYORIA) return 'adulto';
  if (edad >= EDAD_MINIMA) return 'menor';
  return null;
}

/**
 * El mundo de una ficha. Manda el campo `mundo` (lo escribe este fichero y
 * nadie más); si todavía no lo tiene —la ficha recién creada, antes de que corra
 * `onUsuarioCreado`, o una cuenta anterior al relleno—, se deduce de `birthDate`,
 * que también es dato del servidor (inmutable desde el alta). Sin ninguna de las
 * dos cosas: null, y con null no se ve a nadie.
 *
 * Que el campo mande sobre la fecha es a propósito: durante la hora que puede
 * tardar el reloj en pasar a alguien que acaba de cumplir 18, el servidor y las
 * reglas tienen que contestar LO MISMO. Si aquí mandara la fecha, el servidor ya
 * le enseñaría adultos mientras las reglas le siguen tratando de menor.
 */
function mundoDeFicha(d) {
  if (!d) return null;
  if (MUNDOS.includes(d.mundo)) return d.mundo;
  return mundoDeEdad(edadDe(d.birthDate));
}

async function fichaDe(uid) {
  if (!uid) return null;
  const s = await db.doc(`users/${uid}`).get();
  return s.exists ? s.data() : null;
}

async function mundoDe(uid) {
  return mundoDeFicha(await fichaDe(uid));
}

/** ¿Dos fichas (ya leídas) son del mismo mundo? Sin mundo conocido, NO. */
function mismoMundoFichas(a, b) {
  const ma = mundoDeFicha(a);
  return ma != null && ma === mundoDeFicha(b);
}

/** ¿Dos personas son del mismo mundo? Lee las dos fichas. */
async function mismoMundo(a, b) {
  if (!a || !b) return false;
  const [fa, fb] = await Promise.all([fichaDe(a), fichaDe(b)]);
  return mismoMundoFichas(fa, fb);
}

/**
 * El mundo de un grupo. Lo sella `crearGrupo` (el de quien lo crea) y, para los
 * grupos de antes, el relleno (`firebase/sellar-mundos.js`). Si aún no lo
 * lleva, el de su creador: un grupo es del mundo de quien lo fundó.
 */
async function mundoDeGrupo(grupo) {
  if (!grupo) return null;
  if (MUNDOS.includes(grupo.mundo)) return grupo.mundo;
  return grupo.creador ? mundoDe(grupo.creador) : null;
}

/** El instante en que alguien cumple 18 (medianoche UTC del día). */
function mayoriaDe(birthDate) {
  if (!birthDate) return null;
  const n = birthDate.toDate ? birthDate.toDate() : new Date(birthDate);
  if (Number.isNaN(n.getTime())) return null;
  return new Date(Date.UTC(n.getUTCFullYear() + MAYORIA, n.getUTCMonth(), n.getUTCDate()));
}

/**
 * EL SELLO DE AUTOR DEL CONTENIDO (`fotos` y `destacados`).
 *
 * Cada apunte lleva copiado de quién es para que las reglas de `list` no tengan
 * que abrir la ficha del autor (el tope de 10 documentos por consulta; ver
 * `puedeListarApunte` en firestore.rules). Hasta hoy era sólo `autorPrivado`.
 * Con dos mundos hay que copiar también el mundo, y de una forma muy concreta,
 * pensada para que NO SE ROMPAN las versiones de la app ya publicadas:
 *
 *  · ADULTO: `autorPrivado` es su privacidad de verdad, como siempre, y
 *    `autorMundo: 'adulto'`. La tira de las versiones viejas pide
 *    `autorPrivado == false` y sigue funcionando sin tocar nada.
 *  · MENOR: `autorPrivado` va SIEMPRE a `true` —aunque su perfil sea público— y
 *    su privacidad real va en `abiertoMenores` (true = perfil público dentro del
 *    mundo de los menores). Así `autorPrivado == false` implica «el autor es
 *    adulto», y la regla puede demostrar que la consulta abierta de un adulto
 *    nunca devuelve nada de un menor SIN pedirle a esa consulta ningún filtro
 *    nuevo. Los menores piden su tira con `abiertoMenores == true`.
 *
 * `nuevo`: para un `set` de un documento que nace (ahí no cabe
 * `FieldValue.delete()`).
 */
function selloAutor(mundo, privado, { nuevo = false } = {}) {
  if (mundo === 'menor') {
    return { autorPrivado: true, autorMundo: 'menor', abiertoMenores: privado !== true };
  }
  const s = { autorPrivado: privado === true, autorMundo: 'adulto' };
  if (!nuevo) s.abiertoMenores = FieldValue.delete();
  return s;
}

/** ¿El apunte ya lleva el sello que le toca? (para no reescribir de balde) */
function selloCuadra(d, mundo, privado) {
  if (mundo === 'menor') {
    return d.autorPrivado === true && d.autorMundo === 'menor' && d.abiertoMenores === (privado !== true);
  }
  return d.autorPrivado === (privado === true)
      && (d.autorMundo === undefined || d.autorMundo === 'adulto')
      && d.abiertoMenores === undefined;
}

const LOTE = 400;

/**
 * Reescribe el sello de autor de TODO el contenido de `uid` según su ficha de
 * ahora (privacidad y mundo). Devuelve cuántos apuntes ha tocado.
 */
async function resellarContenido(uid) {
  const yo = await fichaDe(uid);
  if (!yo) return 0;
  const mundo = mundoDeFicha(yo);
  const privado = yo.profilePrivate === true;
  let tocados = 0;
  for (const col of ['fotos', 'destacados']) {
    let desde = null;
    for (;;) {
      let q = db.collection(col).where('userId', '==', uid).orderBy('__name__').limit(LOTE);
      if (desde) q = q.startAfter(desde);
      const s = await q.get();
      if (s.empty) break;
      const pendientes = s.docs.filter((d) => !selloCuadra(d.data(), mundo, privado));
      if (pendientes.length) {
        const lote = db.batch();
        for (const d of pendientes) lote.update(d.ref, selloAutor(mundo, privado));
        await lote.commit();
        tocados += pendientes.length;
      }
      if (s.size < LOTE) break;
      desde = s.docs[s.docs.length - 1];
    }
  }
  return tocados;
}

/**
 * CORTAR LOS PUENTES CON EL OTRO MUNDO.
 *
 * Al cambiar de mundo (cumplir 18), lo que esa persona tenía con gente del mundo
 * que deja NO puede seguir abierto: una conversación, un seguimiento o un grupo
 * entre un adulto recién estrenado y menores es justo lo que los dos mundos
 * prometen que no existe. Las reglas ya lo cierran todo (cada escritura y cada
 * lectura entre dos personas exige `mismoMundo`), pero dejar los documentos
 * colgando sería dejar pantallas con conversaciones que no se pueden abrir.
 *
 * Se borran: seguimientos (en los dos sentidos), solicitudes de mood,
 * conversaciones (con sus mensajes), pertenencias e invitaciones a grupos del
 * otro mundo y etiquetas en historias. NO se tocan los corazones (son anónimos y
 * no abren nada) ni los «me gusta» y vistas de historias pasadas.
 */
async function cortarPuentes(uid, mundo) {
  const cache = new Map();
  const mundoOtro = async (o) => {
    if (!cache.has(o)) cache.set(o, await mundoDe(o));
    return cache.get(o);
  };
  const cruza = async (o) => o && o !== uid && (await mundoOtro(o)) !== mundo;
  let borrados = 0;
  const borra = async (ref) => { await ref.delete().catch(() => {}); borrados += 1; };

  for (const [campo, otroCampo] of [['from', 'to'], ['to', 'from']]) {
    const s = await db.collection('follows').where(campo, '==', uid).get();
    for (const d of s.docs) if (await cruza(d.get(otroCampo))) await borra(d.ref);
  }
  for (const [campo, otroCampo] of [['fromUser', 'toUser'], ['toUser', 'fromUser']]) {
    const s = await db.collection('likes').where(campo, '==', uid).get();
    for (const d of s.docs) if (await cruza(d.get(otroCampo))) await borra(d.ref);
  }
  const chats = await db.collection('chats').where('users', 'array-contains', uid).get();
  for (const c of chats.docs) {
    const otro = (c.get('users') || []).find((x) => x !== uid);
    if (await cruza(otro)) {
      await db.recursiveDelete(c.ref).catch((e) => console.log(`chat ${c.id}: ${e.message}`));
      borrados += 1;
    }
  }
  const miembro = await db.collection('miembrosGrupo').where('uid', '==', uid).get();
  for (const m of miembro.docs) {
    const g = await db.doc(`grupos/${m.get('grupoId')}`).get();
    if (!g.exists || (await mundoDeGrupo(g.data())) !== mundo) await borra(m.ref);
  }
  const invitaciones = await db.collection('invitacionesGrupo').where('para', '==', uid).get();
  for (const i of invitaciones.docs) {
    const g = await db.doc(`grupos/${i.get('grupoId')}`).get();
    if (!g.exists || (await mundoDeGrupo(g.data())) !== mundo) await borra(i.ref);
  }
  for (const [campo, otroCampo] of [['autor', 'etiquetado'], ['etiquetado', 'autor']]) {
    const s = await db.collection('etiquetas').where(campo, '==', uid).get();
    for (const d of s.docs) if (await cruza(d.get(otroCampo))) await borra(d.ref);
  }
  return borrados;
}

/**
 * SELLA EL MUNDO de una persona: en su ficha (`mundo`, `mayoriaAt` y, si hace
 * falta, la franja que corresponde a su mundo) y en su token (`edad` y `mundo`).
 *
 * Idempotente: si todo ya cuadra, no escribe nada. Se llama al crear la ficha,
 * desde la callable `sellarEdad` (que la app pide cuando el token no trae sello
 * o lo trae viejo), desde el reloj diario de la mayoría de edad y desde el
 * relleno de las cuentas que ya existían.
 *
 * Si la persona CAMBIA de mundo (cumplir 18), además se le reescribe el sello de
 * su contenido y se le cortan los puentes con el mundo que deja.
 *
 * Devuelve `{ edad, mundo, cambio }`. `mundo: null` = menor de 14 o sin fecha
 * válida: no se le sella nada y no ve a nadie.
 */
async function sellarMundoDe(uid, { auth = getAuth(), soloFicha = false } = {}) {
  const ref = db.doc(`users/${uid}`);
  const s = await ref.get();
  if (!s.exists) return { edad: null, mundo: null, cambio: false };
  const d = s.data();
  const edad = edadDe(d.birthDate);
  const mundo = mundoDeEdad(edad);
  if (mundo == null) return { edad, mundo: null, cambio: false };

  const antes = MUNDOS.includes(d.mundo) ? d.mundo : null;
  const cambio = antes != null && antes !== mundo;
  const parche = {};
  if (antes !== mundo) parche.mundo = mundo;
  if (mundo === 'menor') {
    const m = mayoriaDe(d.birthDate);
    const ya = d.mayoriaAt && d.mayoriaAt.toMillis ? d.mayoriaAt.toMillis() : null;
    if (m && ya !== m.getTime()) parche.mayoriaAt = Timestamp.fromDate(m);
    // La franja de un menor está clavada a 14-17. Una ficha de menor que no la
    // lleve (sembrada con el SDK de admin, por ejemplo) se pone en su sitio.
    if (d.verMeEdadMin !== FRANJA.menor.min) parche.verMeEdadMin = FRANJA.menor.min;
    if (d.verMeEdadMax !== FRANJA.menor.max) parche.verMeEdadMax = FRANJA.menor.max;
  } else {
    if (d.mayoriaAt !== undefined) parche.mayoriaAt = FieldValue.delete();
    // Al pasar a adulto, la franja de adulto «sin filtrar» (18-120). Y una ficha
    // de adulto con una franja que se meta en la de los menores (sólo puede
    // venir del SDK de admin) se sube a 18: si no, saldría en la consulta de un
    // menor de las versiones viejas.
    if (cambio || typeof d.verMeEdadMin !== 'number' || d.verMeEdadMin < FRANJA.adulto.min) {
      parche.verMeEdadMin = FRANJA.adulto.min;
    }
    if (cambio || typeof d.verMeEdadMax !== 'number' || d.verMeEdadMax < FRANJA.adulto.min
        || d.verMeEdadMax > FRANJA.adulto.max) {
      parche.verMeEdadMax = FRANJA.adulto.max;
    }
  }
  if (Object.keys(parche).length) {
    if (cambio) parche.mundoCambiadoAt = FieldValue.serverTimestamp();
    await ref.update(parche);
  }

  if (!soloFicha) {
    const u = await auth.getUser(uid).catch(() => null);
    if (u) {
      // `setCustomUserClaims` REEMPLAZA el objeto entero: se conservan las demás
      // reclamaciones (`bp`, la de los bloqueos, por ejemplo).
      const previas = u.customClaims || {};
      if (previas.edad !== edad || previas.mundo !== mundo) {
        await auth.setCustomUserClaims(uid, { ...previas, edad, mundo });
      }
    }
  }

  if (cambio) {
    await resellarContenido(uid).catch((e) => console.log(`[mundos] sello de contenido de ${uid}: ${e.message}`));
    const n = await cortarPuentes(uid, mundo).catch((e) => { console.log(`[mundos] puentes de ${uid}: ${e.message}`); return 0; });
    console.log(`[mundos] ${uid}: ${antes} → ${mundo} (${n} relaciones con el otro mundo retiradas)`);
  }
  return { edad, mundo, cambio };
}

/**
 * EL RELOJ DE LA MAYORÍA DE EDAD.
 *
 * Pasa al mundo adulto a quien ya ha cumplido 18. Corre cada hora y no una vez
 * al día por una razón concreta: la ventana entre cumplir y cambiar de mundo es
 * tiempo en que alguien ya adulto sigue en el mundo de los menores, y una hora
 * es mucho menos que un día. No sale más caro: sólo pide las fichas con
 * `mayoriaAt` ya pasado (las de los menores que han cumplido), no a todos.
 *
 * Forma corta `every N hours` a propósito: es la que entiende
 * `firebase/programadas.sh`, que es quien dispara las programadas en el
 * emulador (ver docs/emulador.md §1).
 */
const pasarAMayoria = onSchedule('every 1 hours', async () => {
  const ahora = Timestamp.now();
  let pasados = 0;
  for (let vuelta = 0; vuelta < 20; vuelta++) {
    const s = await db.collection('users').where('mayoriaAt', '<=', ahora).limit(200).get();
    if (s.empty) break;
    for (const d of s.docs) {
      try {
        const r = await sellarMundoDe(d.id);
        if (r.cambio) pasados += 1;
        // Sin `mundo` (fecha rota): que no vuelva a salir en la consulta.
        if (r.mundo == null) await d.ref.update({ mayoriaAt: FieldValue.delete() }).catch(() => {});
      } catch (e) {
        console.log(`[mundos] mayoría de ${d.id}: ${e.message}`);
      }
    }
    if (s.size < 200) break;
  }
  if (pasados) console.log(`[mundos] ${pasados} persona(s) pasan al mundo adulto`);
});

module.exports = {
  EDAD_MINIMA, MAYORIA, MUNDOS, FRANJA,
  MOODS_SOLO_ADULTOS, PATRON_ALCOHOL, textoConAlcohol, moodPermitido,
  edadDe, mundoDeEdad, mundoDeFicha, mundoDe, mismoMundo, mismoMundoFichas, mundoDeGrupo,
  mayoriaDe, selloAutor, selloCuadra, resellarContenido, cortarPuentes, sellarMundoDe,
  pasarAMayoria,
};

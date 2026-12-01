/**
 * ── EL IDENTIFICADOR ÚNICO (la «arroba») ─────────────────────────────────────
 *
 * moodi tiene DOS cosas donde antes había una:
 *
 *  · `users.name` — el NOMBRE VISIBLE. Se repite (hay muchas Martas), lleva
 *    mayúsculas, tildes y espacios, y es lo que se lee. No cambia nada.
 *  · `users.arroba` — el IDENTIFICADOR. No se repite en toda la app, y es lo
 *    que apunta a una persona sin ambigüedad.
 *
 * Esto último es lo que desbloquea las menciones con `@` (se descartaron
 * precisamente porque el nombre no distingue) y un buscador inequívoco.
 *
 * ── DÓNDE VIVE LA UNICIDAD, que es toda la decisión de diseño ────────────────
 *
 * NO en `users`. Un campo `users.arroba` con un índice único no existe en
 * Firestore, y "leo si hay alguien con esa arroba y si no la escribo" es la
 * carrera de siempre: dos personas leen a la vez, las dos ven que está libre y
 * las dos escriben. Con el buscador y el alta funcionando a la vez eso pasa de
 * verdad, no en teoría.
 *
 * Así que la unicidad la lleva una COLECCIÓN APARTE cuyo id **es** el
 * identificador:
 *
 *     arrobas/{clave}  →  { arroba, uid, estado, creadoAt, liberadaAt }
 *
 * Un documento no puede existir dos veces. La transacción hace `create` sobre
 * él, y `create` falla —ALREADY_EXISTS— si ya está. Ya no hay ninguna
 * comprobación en la que confiar: es la base de datos la que dice que no. Diez
 * peticiones simultáneas por la misma arroba dan UNA ganadora y nueve
 * `already-exists`, y eso está medido, no supuesto: `qa/arroba-carrera.mjs`.
 *
 * Y hay un segundo motivo, tan importante como el primero: **las reglas de
 * `users` no dejan recorrer la colección** sin mood vigente y con tope de
 * documentos por consulta. Comprobar si una arroba está libre NO podía depender
 * de poder listar gente. Con la colección aparte es un `get` a un id exacto:
 * `arrobas` deja `get` y prohíbe `list`, así que se puede preguntar por UNA y
 * no se puede bajar el listín.
 *
 * ── LA CLAVE NO ES LA ARROBA: es su esqueleto ────────────────────────────────
 *
 * El id del documento no es `pauolive`, es `pau011ve`. Ver [claveArroba]: es la
 * arroba con las confusiones visuales colapsadas (`o`→`0`, `l`/`i`→`1`, y los
 * separadores fuera). Con eso, `@pauolive`, `@pau0live`, `@pauo1ive` y
 * `@pau.olive` chocan contra el MISMO documento y sólo una puede existir.
 *
 * Sin esto, "identificador único" sería mentira: cuatro cuentas distintas para
 * la base de datos y la misma cuenta para cualquiera que las lea.
 *
 * ── ESTO ESTÁ DUPLICADO EN LA APP ────────────────────────────────────────────
 * `app/lib/core/arroba.dart` tiene las mismas reglas, la misma clave y la misma
 * lista de reservadas. No es un descuido: el cliente valida para poder decir
 * "esa no vale" mientras se escribe, sin ir a la red; el servidor valida porque
 * un cliente hecho a mano se salta lo que diga la pantalla. Es el mismo reparto
 * que ya existe entre `normalizaNombre` (aquí) y `normaliza` (allí).
 * **Si cambias una regla, cámbiala en los dos sitios.**
 *
 * ── EL CRITERIO DE LOS TEXTOS ────────────────────────────────────────────────
 * Aquí no hay ni una frase en castellano de las que ve la gente: se devuelve un
 * CÓDIGO (`already-exists`, `failed-precondition`) y datos sueltos (`motivo`,
 * `dias`), y la frase la monta la app en los cinco idiomas. Mismo criterio que
 * el resto de `index.js`.
 */
const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { onSchedule } = require('firebase-functions/v2/scheduler');
const { onDocumentDeleted, onDocumentWritten } = require('firebase-functions/v2/firestore');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');

const db = getFirestore();
const ahora = () => FieldValue.serverTimestamp();

// ── Las medidas. Las mismas que `app/lib/core/arroba.dart`. ──────────────────
const MIN = 3;
const MAX = 20;

/** Cada cuánto se puede cambiar de arroba. Ver la nota de la cuarentena. */
const ESPERA_DIAS = 30;
const ESPERA_MS = ESPERA_DIAS * 24 * 3600 * 1000;

/**
 * ── QUÉ PASA CON LA ARROBA QUE SUELTAS ───────────────────────────────────────
 *
 * NO se libera al momento, y ésta es la decisión que más importa de las de
 * abajo. Si `@pauolivee` quedara libre en el instante en que su dueño se pasa a
 * otra, cualquiera puede cogerla acto seguido y quedarse con TODO lo que apunta
 * a ese nombre: las menciones ya escritas, los enlaces compartidos, las
 * capturas, lo que la gente recuerda. Eso no es un identificador reciclado, es
 * una suplantación con papeles en regla.
 *
 * Así que al cambiarla, la vieja queda en CUARENTENA a nombre de quien la
 * tenía: desde fuera está cogida y nadie puede pedirla; desde dentro, su dueño
 * de antes puede recuperarla cuando quiera (y esa recuperación no gasta la
 * espera de [ESPERA_DIAS]: es deshacer, no cambiar).
 *
 * Noventa días, y el número no es redondo por casualidad: tiene que ser MAYOR
 * que [ESPERA_DIAS]. Si fuera menor, se podría soltar una arroba, esperar a que
 * caducara la cuarentena y recogerla con otra cuenta — o sea, el mismo agujero
 * por el camino largo. Con 90 contra 30 no hay ventana.
 */
const CUARENTENA_DIAS = 90;
const CUARENTENA_MS = CUARENTENA_DIAS * 24 * 3600 * 1000;

/**
 * ── ARROBAS RESERVADAS ───────────────────────────────────────────────────────
 *
 * Sin esta lista, la primera persona que se dé de alta puede llamarse `@moodi`
 * o `@soporte` y pedirle la contraseña a quien quiera. No hace falta ningún
 * fallo técnico: le basta el nombre.
 *
 * Se compara contra la CLAVE, no contra el texto, así que escribir `moodi` aquí
 * tapa también `m00di`, `mo0d1`, `m.o.o.d.i` y `moodi_`. Por eso la lista puede
 * ser corta.
 *
 * **Está pensada para ampliarse**: es un array de cadenas y añadir una línea es
 * todo. La copia de la app está en `app/lib/core/arroba.dart` — las dos tienen
 * que decir lo mismo.
 */
const RESERVADAS = [
  'moodi', 'moodiapp', 'moodies', 'moods', 'mood', 'appmoodi', 'moodioficial',
  'soporte', 'support', 'suport', 'supporto', 'assistance',
  'ayuda', 'help', 'aiuto', 'aide', 'ajuda',
  'admin', 'administrador', 'administrator', 'administracion',
  'moderador', 'moderator', 'moderacion', 'staff', 'equipo', 'equip', 'equipe',
  'team', 'squadra', 'oficial', 'official', 'officiel', 'ufficiale',
  'verificado', 'verified', 'verifie', 'verificat', 'verificato',
  'seguridad', 'security', 'securite', 'seguretat', 'sicurezza',
  'root', 'sistema', 'system', 'systeme', 'sysadmin', 'operador',
  'info', 'contacto', 'contact', 'contatto', 'correo', 'mail', 'email',
  'noreply', 'nopreply', 'avisos', 'notificaciones', 'notifications',
  'novedades', 'news', 'noticias', 'prensa', 'press',
  'pago', 'pagos', 'pay', 'payment', 'pagament', 'pagamento', 'paiement',
  'facturacion', 'billing', 'cobros', 'ventas', 'sales', 'premium', 'pro',
  'legal', 'privacidad', 'privacy', 'privacitat', 'privacite', 'privacidade',
  'terminos', 'terms', 'condiciones', 'condicions', 'condizioni',
  'cookies', 'gdpr', 'rgpd', 'dpo',
  // Las que las MENCIONES van a querer para sí mismas. Reservarlas hoy cuesta
  // cero; quitárselas mañana a alguien que ya se llama así, no.
  'todos', 'todo', 'all', 'everyone', 'here', 'channel', 'canal', 'grupo',
  'tothom', 'tutti', 'tous', 'aqui', 'aqu1',
  'api', 'www', 'app', 'web', 'cdn', 'static', 'assets', 'blob', 'null',
  'undefined', 'none', 'anonimo', 'anonymous', 'usuario', 'user', 'test', 'qa',
  'demo', 'bot', 'arroba', 'me', 'yo', 'tu', 'settings', 'ajustes', 'perfil',
  'profile', 'buscar', 'search', 'chat', 'home', 'inicio',
];

/**
 * La arroba reducida a su esqueleto. **Igual que `claveArroba` de
 * `app/lib/core/arroba.dart`**: si las dos no dan lo mismo, la app diría
 * "libre" sobre algo que el servidor rechaza, o al revés.
 *
 *   o → 0     l → 1     i → 1     . y _ → nada
 *
 * Lo que NO se colapsa, a propósito: `rn`/`m`, `s`/`5`, `b`/`6`, `g`/`9`. Cada
 * pareja que se añada aquí también BLOQUEA a gente que no se parecía a nadie.
 */
function claveArroba(arroba) {
  let out = '';
  for (const c of String(arroba || '').toLowerCase()) {
    if (c === 'o') out += '0';
    else if (c === 'l' || c === 'i') out += '1';
    else if (c === '.' || c === '_') continue;
    else out += c;
  }
  return out;
}

const RESERVADAS_CLAVE = new Set(RESERVADAS.map(claveArroba));

/** Lo que se teclea → lo que se guarda. No arregla tildes: las rechaza. */
function normalizaArroba(s) {
  return String(s || '').trim().toLowerCase().replace(/^@+/, '').trim();
}

const esLetra = (c) => c >= 'a' && c <= 'z';
const esDigito = (c) => c >= '0' && c <= '9';
const esSep = (c) => c === '.' || c === '_';

/**
 * Devuelve el MOTIVO por el que no vale, o `null` si vale. El motivo viaja al
 * cliente tal cual y allí se convierte en frase; los nombres son los mismos que
 * los del enumerado `FalloArroba` de la app.
 */
function validaArroba(a) {
  if (!a) return 'vacia';
  const r = [...a];
  if (r.length < MIN) return 'corta';
  if (r.length > MAX) return 'larga';
  for (const c of r) {
    if (!esLetra(c) && !esDigito(c) && !esSep(c)) return 'caracter';
  }
  if (!esLetra(r[0])) return 'empiezaMal';
  if (esSep(r[r.length - 1])) return 'terminaMal';
  for (let i = 1; i < r.length; i++) {
    if (esSep(r[i]) && esSep(r[i - 1])) return 'dobleSeparador';
  }
  if (RESERVADAS_CLAVE.has(claveArroba(a))) return 'reservada';
  return null;
}

/**
 * ── LA RESERVA, en UNA transacción ───────────────────────────────────────────
 *
 * Está aquí fuera y no dentro del `onCall` a propósito: así
 * `qa/arroba-carrera.mjs` puede llamarla directamente y medir la carrera contra
 * la base de datos de verdad, sin montar sesiones. La callable no es más que
 * esto con `req.auth.uid` delante.
 *
 * Orden obligatorio: **todas las lecturas antes que la primera escritura**. Una
 * transacción de Firestore que lee después de escribir revienta, y el síntoma
 * sería justo el que no se quiere (una reserva que falla a veces).
 *
 * Lanza `HttpsError` para que la callable no tenga que traducir nada.
 */
async function reservar(uid, bruta) {
  const arroba = normalizaArroba(bruta);
  const motivo = validaArroba(arroba);
  if (motivo) throw new HttpsError('invalid-argument', 'arroba', { motivo });

  const clave = claveArroba(arroba);
  const refDestino = db.doc(`arrobas/${clave}`);
  const refYo = db.doc(`users/${uid}`);

  return db.runTransaction(async (tx) => {
    // ── 1 · LEER ──────────────────────────────────────────────────────────
    const yo = await tx.get(refYo);
    if (!yo.exists) throw new HttpsError('not-found', 'sin ficha');

    const destino = await tx.get(refDestino);
    const claveActual = yo.get('arrobaClave') || null;
    const arrobaActual = yo.get('arroba') || null;
    const antiguo = claveActual && claveActual !== clave
      ? await tx.get(db.doc(`arrobas/${claveActual}`))
      : null;

    // ── 2 · DECIDIR ───────────────────────────────────────────────────────
    const mia = destino.exists && destino.get('uid') === uid;
    if (destino.exists && !mia) {
      // Aquí caen tres casos que desde fuera son el mismo, y tienen que serlo:
      // la tiene otra persona; la tiene otra persona con otra grafía que
      // colapsa en la misma clave; o está en la cuarentena de otra persona.
      // Contar cuál de los tres es sería decirle a alguien quién la tiene.
      throw new HttpsError('already-exists', 'cogida');
    }

    // Pedir la que ya llevas puesta no es un cambio: se contesta que sí y no se
    // gasta la espera. Si no, refrescar la pantalla de Ajustes te costaría un
    // mes.
    if (mia && destino.get('estado') === 'activa' && claveActual === clave) {
      return { arroba: destino.get('arroba') || arroba, cambiada: false };
    }

    // ── LA ESPERA ENTRE CAMBIOS ───────────────────────────────────────────
    // Sólo si ya tenías una Y te vas a otra distinta. Estrenarla en el alta no
    // espera nada, y RECUPERAR la tuya de la cuarentena tampoco: eso es
    // deshacer, no cambiar, y cobrarle un mes a quien se arrepiende en cinco
    // minutos sería un castigo por probar.
    //
    // Y el reloj **no lo arranca el alta**: `arrobaAt` se deja a null al
    // estrenarla y sólo se sella al cambiarla. Así el primer cambio es libre
    // —quien se da cuenta de la errata el mismo día la arregla— y a partir de
    // ahí, uno cada [ESPERA_DIAS]. Arrancarlo en el alta dejaba a alguien un
    // mes entero con una arroba que había escrito mal, que es exactamente el
    // caso en que más falta hace poder cambiarla.
    const recuperando = mia && destino.get('estado') === 'cuarentena';
    if (arrobaActual && claveActual !== clave && !recuperando) {
      const desde = yo.get('arrobaAt');
      const ms = desde && typeof desde.toMillis === 'function' ? desde.toMillis() : 0;
      const pasado = Date.now() - ms;
      if (ms && pasado < ESPERA_MS) {
        const dias = Math.max(1, Math.ceil((ESPERA_MS - pasado) / (24 * 3600 * 1000)));
        throw new HttpsError('failed-precondition', 'pronto', { dias });
      }
    }

    // ── 3 · ESCRIBIR ──────────────────────────────────────────────────────
    const doc = {
      arroba,
      uid,
      estado: 'activa',
      creadoAt: ahora(),
      liberadaAt: FieldValue.delete(),
    };
    if (destino.exists) {
      tx.set(refDestino, doc, { merge: true });
    } else {
      // `create` y no `set`: si entre la lectura y aquí alguien la ha creado,
      // esto revienta con ALREADY_EXISTS. La transacción ya lo impide por sí
      // sola —reintenta y en el reintento ve el documento—, pero un cinturón
      // que cuesta cero en la pieza que sostiene toda la promesa se pone.
      tx.create(refDestino, { ...doc, liberadaAt: null });
    }

    // La vieja NO se borra: se manda a cuarentena a tu nombre. Ver la nota de
    // [CUARENTENA_DIAS] — liberarla al momento es regalarle tu identidad al
    // primero que pase.
    if (antiguo && antiguo.exists && antiguo.get('uid') === uid) {
      tx.set(db.doc(`arrobas/${claveActual}`), {
        estado: 'cuarentena',
        liberadaAt: ahora(),
      }, { merge: true });
    }

    // `arrobaAt` = cuándo se CAMBIÓ por última vez, no cuándo se puso. Ver la
    // nota de la espera: al estrenarla va a null a propósito.
    tx.update(refYo, {
      arroba,
      arrobaClave: clave,
      arrobaAt: arrobaActual ? ahora() : null,
    });
    return { arroba, cambiada: true };
  });
}

/**
 * Reserva la arroba de quien llama. **Único camino** para tener una: las reglas
 * de `arrobas/` prohíben escribir desde cualquier cliente, y las de `users`
 * dejan `arroba`, `arrobaClave` y `arrobaAt` congelados. Se escriben aquí, con
 * credenciales de servidor, o no se escriben.
 */
exports.reservarArroba = onCall(async (req) => {
  const uid = req.auth && req.auth.uid;
  if (!uid) throw new HttpsError('unauthenticated', 'sin sesión');
  return reservar(uid, req.data && req.data.arroba);
});

/**
 * ── LA RED: una arroba en la ficha SIN su reserva se repara sola ───────────
 *
 * `users.arroba` es una COPIA para poder pintarla sin una lectura de más. Lo
 * que de verdad sostiene la unicidad es `arrobas/{clave}`, porque su id no
 * puede existir dos veces. De ahí lo importante:
 *
 *   **una arroba escrita en la ficha sin su documento de reserva no es única,
 *   sólo lo parece.** Nada impide que otro coja esa misma arroba —para el
 *   sistema está libre— y encima no se puede buscar, porque el buscador
 *   resuelve por `arrobas/{clave}` y no recorriendo fichas.
 *
 * La callable no puede dejarlas descuadradas (escribe las dos cosas en la misma
 * transacción), pero **cualquier guión que escriba `users.arroba` con el SDK de
 * admin sí**: se salta las reglas y no da ningún error. Aparecieron 6 así el
 * 21-ago-2026, una de ellas con el documento creado usando la arroba como id en
 * vez de la clave (`arrobas/qaautoret` en vez de `arrobas/qaaut0ret`).
 *
 * Es el patrón de siempre en este proyecto —`verMeEdadMin/Max`, `colorPerfil`—
 * y la lección ya está escrita en `arrobas-auto.js`: **o el valor se deriva de
 * algo que toda ficha tiene, o hay una red que lo arregla sola.** Ésta es la
 * red.
 *
 * ── Lo que cuesta: nada en el caso normal ─────────────────────────────────
 * Sale a la primera línea si `arroba` y `arrobaClave` no han CAMBIADO. Las
 * fichas se escriben constantemente (`lastOnline` en cada arranque), y cobrar
 * una lectura de `arrobas/` por cada una de esas escrituras sería pagar todo el
 * día por un caso que pasa una vez.
 *
 * ── Y no se muerde la cola ────────────────────────────────────────────────
 * Repararlo escribe en `users`, lo que vuelve a disparar esto — pero en esa
 * segunda vuelta ya cuadra y se sale por la primera línea. Converge en una.
 */
exports.onArrobaEnFicha = onDocumentWritten('users/{uid}', async (event) => {
  const antes = event.data && event.data.before;
  const despues = event.data && event.data.after;
  if (!despues || !despues.exists) return;             // borrada: ya hay trigger

  const arroba = despues.get('arroba');
  if (!arroba) return;

  const claveDicha = despues.get('arrobaClave');
  if (antes && antes.exists
      && antes.get('arroba') === arroba
      && antes.get('arrobaClave') === claveDicha) return;   // no ha cambiado

  const clave = claveArroba(arroba);
  const uid = event.params.uid;
  const ref = db.doc(`arrobas/${clave}`);
  const d = await ref.get().catch(() => null);
  if (d && d.exists && d.get('uid') === uid && claveDicha === clave) return;  // cuadra

  try {
    await reservar(uid, arroba);
    console.log(`arroba huérfana reparada: ${uid} @${arroba}`);
  } catch (e) {
    // La clave la tiene OTRO: entonces la arroba de esta ficha es mentira y se
    // le quita. Dejar la copia sin el documento que la sostiene es lo peor de
    // los dos mundos — se pinta como suya, no se puede buscar, y su dueña de
    // verdad es otra persona.
    console.log(`arroba de ${uid} (@${arroba}) no se pudo sostener (${e.message}): se le retira`);
    await db.doc(`users/${uid}`).update({
      arroba: FieldValue.delete(),
      arrobaClave: FieldValue.delete(),
    }).catch((e2) => console.log(`retirar la arroba de ${uid}: ${e2.message}`));
  }
});

/**
 * Vacía la cuarentena. Lo que lleva más de [CUARENTENA_DIAS] soltado se borra y
 * vuelve a estar libre para cualquiera.
 *
 * Una vez al día basta: nadie está esperando al minuto exacto de los noventa
 * días, y hacerlo más a menudo es pagar por precisión que no mira nadie.
 */
exports.liberarArrobasEnCuarentena = onSchedule('every day 04:20', async () => {
  const corte = new Date(Date.now() - CUARENTENA_MS);
  const viejas = await db.collection('arrobas')
    .where('estado', '==', 'cuarentena')
    .where('liberadaAt', '<=', corte)
    .limit(400)
    .get();
  let n = 0;
  for (const d of viejas.docs) {
    await d.ref.delete().catch((e) => console.log(`liberar ${d.id}: ${e.message}`));
    n += 1;
  }
  console.log(`arrobas liberadas de la cuarentena: ${n}`);
});

/**
 * Cuenta borrada ⇒ su arroba a la cuarentena, no a la calle.
 *
 * Es el mismo razonamiento que el del cambio, y aquí incluso más claro: quien
 * borra su cuenta deja detrás menciones y enlaces que apuntan a su arroba. Que
 * al día siguiente respondan a otra persona es lo peor que puede hacer un
 * identificador.
 *
 * Va como disparador de `users` y no dentro de `deleteAccount` para no tocar
 * `index.js`, que tiene agentes dentro; y de paso cubre también los borrados
 * que hacen los guiones de QA con el SDK de admin, que no pasan por la
 * callable.
 */
exports.onCuentaBorradaArroba = onDocumentDeleted('users/{uid}', async (event) => {
  const clave = event.data && event.data.get('arrobaClave');
  if (!clave) return;
  const ref = db.doc(`arrobas/${clave}`);
  const d = await ref.get().catch(() => null);
  if (!d || !d.exists || d.get('uid') !== event.params.uid) return;
  await ref.set({ estado: 'cuarentena', liberadaAt: ahora() }, { merge: true })
    .catch((e) => console.log(`arroba de la cuenta borrada ${event.params.uid}: ${e.message}`));
});

// Para los guiones de QA y para el sembrador de las cuentas que ya existían.
exports.reservar = reservar;
exports.claveArroba = claveArroba;
exports.normalizaArroba = normalizaArroba;
exports.validaArroba = validaArroba;
exports.RESERVADAS = RESERVADAS;
exports.ESPERA_DIAS = ESPERA_DIAS;
exports.CUARENTENA_DIAS = CUARENTENA_DIAS;
exports.ARROBA_MIN = MIN;
exports.ARROBA_MAX = MAX;

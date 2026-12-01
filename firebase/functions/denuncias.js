/**
 * ── DENUNCIAR UN MOOD ────────────────────────────────────────────────────────
 *
 * El filtro de palabras (`moderacion.js`) tiene un techo, y está escrito en
 * `docs/moderacion.md` §6: **lo peor que se puede escribir no lleva ni un
 * taco**. «Ya sabes lo que le hiciste a mi hermana» pasa limpio por cualquier
 * lista, y para quien lo lee puede ser lo peor de su día. Contra eso sólo hay
 * una cosa: que la gente pueda decirlo.
 *
 * ── Se reaprovecha lo que ya había ───────────────────────────────────────────
 * No hay colección nueva. `reports` ya existe con `create`-sólo (nadie lee,
 * nadie edita, y no puedes denunciarte a ti mismo), ya la escribe
 * `repo.report(uid, motivo)` y ya se llama desde `historia.dart` (`'story'`) y
 * `nearby.dart` (`'other'`). Aquí sólo se atiende un `context` nuevo: `'mood'`.
 *
 * ── EL TEXTO DENUNCIADO LO PONE EL SERVIDOR ──────────────────────────────────
 * Y no quien denuncia. Es importante por dos motivos:
 *
 *  1 · un mood caduca a las 8 h, así que cuando alguien mire la denuncia el
 *      texto ya no estará en ningún sitio si no se guarda ahora;
 *  2 · si el texto lo mandara el cliente, tres cuentas podrían **ponerse de
 *      acuerdo en un texto inventado** y hacer que sus tres denuncias «hablen
 *      del mismo mood» sin que nadie haya escrito nada.
 *
 * Así que al llegar la denuncia se lee el mood que la persona lleva puesto EN
 * ESE MOMENTO y se sella en el propio documento (`textoMood`, `textoClave`).
 *
 * ── TRES DENUNCIANTES DISTINTOS, Y SOBRE EL MISMO TEXTO ──────────────────────
 * Distintos, no denuncias: si contáramos denuncias, una sola persona ofendida
 * retiraría el mood de quien quisiera pulsando tres veces. Y sobre el mismo
 * texto: tres personas molestas con tres moods distintos de la misma persona no
 * suman: eso no es un mood que sobra, es alguien que cae mal.
 *
 * ── ESTO TAMBIÉN ES UN ARMA. Qué se hace al respecto ─────────────────────────
 * Si tres personas pueden retirar el mood de una cuarta, tres amigos pueden
 * ponerse de acuerdo. No se puede impedir; se puede hacer que **no valga la
 * pena** y que **no quede impune**:
 *
 *  · **El castigo es mínimo y reversible.** Se retira el cartel y NADA más: no
 *    se bloquea la cuenta, no se prohíbe poner otro mood, no se acumula en
 *    ningún expediente. Quien lo sufre puede poner otro en cinco segundos. Un
 *    arma que sólo sirve para molestar cinco segundos casi no es un arma.
 *  · **Los tres nombres quedan escritos.** El apunte de `moderacion/` guarda
 *    `denunciantes: [uid, uid, uid]` con su hora. Una encerrona queda
 *    documentada con nombres, y es lo que se mira cuando la víctima reclama.
 *  · **Se puede reclamar, y la reclamación TIENE efecto** (ver [reclamarMood]):
 *    si el texto está limpio para el filtro, se le devuelve el mood y ese texto
 *    queda **inmune a denuncias siete días**. O sea que la encerrona se puede
 *    montar una vez y luego ya no.
 *  · **La persona se entera de qué le ha pasado.** Se le guarda el mood entero
 *    (`moodRetiradoMood`) y se sella `moodRetiradoNivel: 'denuncia'`, que es
 *    distinto de que se lo haya quitado el filtro. Sin eso no sabría ni de qué
 *    se le acusa, que es la parte más injusta de que te retiren algo.
 *
 * ── LOS TEXTOS ──────────────────────────────────────────────────────────────
 * Aquí no hay ni una frase de las que ve la gente: códigos y datos sueltos. La
 * frase la monta la app en los cinco idiomas.
 */
const { onDocumentCreated } = require('firebase-functions/v2/firestore');
const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');

const { revisa, seRetira, canon } = require('./moderacion');

const db = getFirestore();
const ahora = () => FieldValue.serverTimestamp();

/**
 * ── CUÁNTOS DENUNCIANTES HACEN FALTA: no es un número, es una cuenta ─────────
 *
 * Tres personas en una calle son un grupito que se ha encontrado el mismo mood
 * y le ha molestado. Tres personas en un catálogo abierto, donde el mismo texto
 * lo lleva puesto media app, se juntan en un minuto — y entonces «tres» deja de
 * ser una señal y pasa a ser un arma barata.
 *
 * Podría atarse a un número más alto y a un recordatorio de subirlo cuando el
 * catálogo tenga tráfico. No: **eso es una nota que alguien tiene que acordarse
 * de leer**, y las notas así no se leen. El umbral se ata a algo que se sabe
 * solo — **cuánta gente usa ese texto** — y sube con él sin que nadie toque
 * nada.
 *
 * La forma es la raíz cuadrada, y no es capricho: es la misma cuenta que usa
 * `catalogo.js` para decidir cuándo un recuento significa algo (el error típico
 * de un recuento de k es del orden de √k). Traducido:
 *
 *   nadie más lo lleva  →  3   (el caso de hoy, a 500 m: no cambia nada)
 *   9 personas          →  3
 *   25 personas         →  5
 *   100 personas        →  10
 *   400 personas        →  20
 *
 * Crece despacio a propósito: si creciera en proporción, un mood muy usado
 * sería **irretirable**, que es el fallo contrario y peor. Por eso además hay
 * tope: pase lo que pase, con [TOPE_MINIMO] denunciantes distintos se retira.
 */
const MINIMO_BASE = 3;
const TOPE_MINIMO = 25;

/**
 * Cuántas filas de `moodsPropios` se miran para contar autores.
 *
 * Dos mil y no quinientas: con quinientas, `√500 ≈ 23` nunca llegaba a
 * [TOPE_MINIMO] y **el tope era decorativo** — el cupo topaba antes que él. Con
 * dos mil, `√2000 ≈ 45`, así que el tope es el que manda y significa algo.
 */
const TOPE_AUTORES = 2000;

/**
 * El mínimo para ESTE texto, ahora mismo.
 *
 * Cuenta personas DISTINTAS y no veces usado, por lo mismo que `MINIMO_AUTORES`
 * en `catalogo.js`: una persona que se pone el mismo texto cincuenta veces no
 * demuestra nada, y contar usos invitaría a inflar el umbral solo para volverse
 * inmune a las denuncias.
 *
 * ── SI NO SE PUEDE CONTAR, SE EXIGE EL MÍNIMO. NUNCA CERO ───────────────────
 *
 * Esto empezó devolviendo `MINIMO_BASE` a secas en el camino de fallo, y quien
 * llama desestructura `{ minimo }`. Desestructurar un número da `undefined`, y
 * **toda comparación con `undefined` es `false`**, así que `1 < undefined` no
 * cortaba: **una sola denuncia retiraba el mood**. Y el camino de fallo estaba
 * abierto de verdad —la consulta lleva `.catch`, y el emulador saturado
 * devolvía `DEADLINE_EXCEEDED`—, así que no era teórico: pasaba.
 *
 * Dos lecciones, y la segunda es la que importa:
 *
 *  1 · **una función devuelve UNA forma**. Aquí, siempre `{ minimo, autores }`.
 *  2 * **y el que llama no se fía**: comprueba que es un número antes de
 *      comparar, porque una comparación con `undefined` no falla, MIENTE.
 *
 * Y el fondo: el comentario decía «un contador roto no puede dejar un mood sin
 * poder retirarse» y el código hacía lo contrario —fallaba ABIERTO—. Si no se
 * puede saber cuánta gente lo lleva, lo prudente es pedir el mínimo de siempre:
 * tres denunciantes distintos siguen pudiendo retirarlo, y una sola persona no.
 */
async function minimoDenunciantes(clave) {
  const q = await db.collection('moodsPropios').where('clave', '==', clave)
    // Del más reciente hacia atrás: sin orden, el `limit` recorta por donde
    // quiera y puede quedarse justo con las filas viejas que la ventana
    // descarta — o sea, contar MENOS autores de los que hay y hacer que un
    // mood muy usado sea MÁS fácil de retirar, al revés de lo que se pretende.
    .orderBy('createdAt', 'desc')
    .limit(TOPE_AUTORES).get().catch(() => null);
  if (!q) return { minimo: MINIMO_BASE, autores: 0, contado: false };

  // Si se ha llenado el cupo no sabemos cuántos hay: hay AL MENOS tantos. Se
  // cierra por arriba en vez de inventarse un número por abajo.
  if (q.size >= TOPE_AUTORES) return { minimo: TOPE_MINIMO, autores: q.size, contado: false };
  const desde = Date.now() - VENTANA_AUTORES_MS;
  const autores = new Set();
  for (const d of q.docs) {
    // La ventana se filtra aquí y no en la consulta para no pedir un índice
    // compuesto por un dato que cabe de sobra en memoria.
    if (msDe(d.get('createdAt')) < desde) continue;
    const u = d.get('userId');
    if (u) autores.add(u);
  }
  const n = Math.ceil(Math.sqrt(autores.size));
  return { minimo: Math.min(TOPE_MINIMO, Math.max(MINIMO_BASE, n)), autores: autores.size, contado: true };
}

/** La ventana. Denuncias de semanas distintas no son la misma reacción. */
const VENTANA_MS = 24 * 3600 * 1000;

/**
 * Y la ventana para contar quién usa el texto. Es la MISMA que la del recuento
 * del catálogo (`DIAS_VENTANA` en `catalogo.js`): el umbral tiene que subir con
 * la gente que lo lleva puesto AHORA, no con la que se lo puso una vez hace un
 * año y ya lo cambió.
 */
const VENTANA_AUTORES_MS = 90 * 24 * 3600 * 1000;

/** Cuánto dura la inmunidad de un texto reclamado. */
const INMUNIDAD_DIAS = 7;
const INMUNIDAD_MS = INMUNIDAD_DIAS * 24 * 3600 * 1000;

/** Cuántas denuncias se miran como mucho de una persona. */
const TOPE = 300;

const msDe = (t) => (t && typeof t.toMillis === 'function' ? t.toMillis() : 0);

/**
 * La «clave» de un texto: la misma normalización del filtro de palabras, en su
 * forma más laxa. Sirve para agrupar denuncias sobre el mismo mood aunque la
 * persona le haya cambiado una tilde o una mayúscula por el camino.
 */
const claveTexto = (t) => canon(t || '', true);

exports.onDenunciaCreada = onDocumentCreated('reports/{id}', async (event) => {
  const d = event.data;
  if (!d || !d.exists) return;
  if (d.get('context') !== 'mood') return;

  const objetivo = d.get('targetUser');
  const dequien = d.get('fromUser');
  if (!objetivo || !dequien || objetivo === dequien) return;

  // El texto lo pone el servidor leyendo el mood puesto AHORA. Ver la cabecera.
  const ficha = await db.doc(`users/${objetivo}`).get();
  const mp = ficha.exists ? ficha.get('moodPropio') : null;
  const texto = mp && typeof mp.texto === 'string' ? mp.texto : '';
  const clave = claveTexto(texto);
  await d.ref.update({ textoMood: texto, textoClave: clave })
    .catch((e) => console.log(`sellar denuncia ${event.params.id}: ${e.message}`));
  if (!clave) return; // no lleva mood puesto: no hay nada que retirar

  // Inmunidad: este texto ya se reclamó y se le devolvió. Ver [reclamarMood].
  //
  // Vive en su PROPIA colección y no en la ficha, y no es un capricho: la regla
  // de `users` no enumera los campos que se pueden escribir, así que un cliente
  // hecho a mano puede meter cualquier campo nuevo en su propia ficha. Si la
  // inmunidad viviera ahí, cualquiera se declararía inmune a las denuncias por
  // los siglos de los siglos escribiéndose dos campos. `moderacionInmunidad` no
  // tiene regla en `firestore.rules`, así que sólo la escribe el servidor.
  const inm = await db.doc(`moderacionInmunidad/${objetivo}`).get().catch(() => null);
  if (inm && inm.exists && inm.get('clave') === clave && msDe(inm.get('hasta')) > Date.now()) {
    console.log(`denuncia sobre un mood inmune (${objetivo})`);
    return;
  }

  const desde = Date.now() - VENTANA_MS;
  const todas = await db.collection('reports').where('targetUser', '==', objetivo).limit(TOPE).get();
  const denunciantes = new Set();
  for (const r of todas.docs) {
    if (r.get('context') !== 'mood') continue;
    if (r.get('textoClave') !== clave) continue;
    if (msDe(r.get('createdAt')) < desde) continue;
    const de = r.get('fromUser');
    if (de && de !== objetivo) denunciantes.add(de);
  }
  // No se desestructura a ciegas: si algún día esto devuelve otra cosa, la
  // comparación de abajo no puede acabar siendo `n < undefined` —que es `false`
  // y retira el mood con una denuncia— sino el mínimo de siempre.
  const cuenta = await minimoDenunciantes(clave);
  const minimo = Number.isInteger(cuenta && cuenta.minimo) && cuenta.minimo >= MINIMO_BASE
    ? cuenta.minimo : MINIMO_BASE;
  const autores = (cuenta && cuenta.autores) || 0;
  if (denunciantes.size < minimo) {
    console.log(`denuncias del mood de ${objetivo}: ${denunciantes.size}/${minimo} (lo usan ${autores})`);
    return;
  }

  // Se guarda el mood ENTERO, no sólo la frase: es lo que permite devolvérselo
  // tal cual si reclama, con su bola y todo.
  await db.doc(`users/${objetivo}`).update({
    moodPropio: FieldValue.delete(),
    // La clave también: es por donde `onMoodRetirado` encuentra a quien lleva
    // puesto un texto retirado, y dejarla apuntando a un mood que ya no está
    // haría que el barrido del catálogo volviera a esta ficha para nada.
    moodPropioClave: FieldValue.delete(),
    moodRetiradoAt: ahora(),
    moodRetiradoNivel: 'denuncia',
    moodRetiradoMood: mp,
    moodRetiradoClave: clave,
  }).catch((e) => console.log(`retirar mood denunciado de ${objetivo}: ${e.message}`));

  // ── Y SE RETIRA DEL CATÁLOGO COMÚN, que es lo que de verdad importa ──────
  //
  // Con catálogo público, quitarle el mood a quien lo escribió **no es
  // retirarlo**: el mismo texto puede estar puesto en N fichas y seguir en el
  // catálogo para que se lo ponga cualquiera mañana. `moodsRetirados/{clave}`
  // es el registro de la decisión, y su disparador (`catalogo.js`) barre las
  // fichas que lo lleven y cierra la puerta de entrada en `ponerMoodPropio`.
  //
  // Y es justo la denuncia la que necesita esto, no el filtro de palabras: lo
  // que caza una lista lo vuelve a cazar la próxima vez que alguien lo escriba,
  // pero un texto que ofende **sin llevar ninguna palabra de la lista** volvería
  // a entrar tal cual. Ver `docs/moderacion.md` §6.
  await db.doc(`moodsRetirados/${clave}`).set({
    motivo: 'denuncia',
    texto,
    denunciantes: [...denunciantes],
    at: ahora(),
  }, { merge: true }).catch((e) => console.log(`retirar del catalogo ${clave}: ${e.message}`));

  await db.collection('moderacion').add({
    uid: objetivo,
    campo: 'moodPropio',
    texto,
    nivel: 'denuncia',
    termino: null,
    idioma: null,
    retirado: true,
    denunciantes: [...denunciantes],
    // Con qué umbral se retiró y cuánta gente lo llevaba: sin esto, un apunte
    // de dentro de un año no se puede juzgar (¿tres era mucho o poco entonces?).
    minimo,
    autores,
    reclamada: false,
    at: ahora(),
  }).catch((e) => console.log(`apuntar denuncia: ${e.message}`));

  console.log(`mood retirado por denuncia (${denunciantes.size}/${minimo}, lo usan ${autores}) de ${objetivo}`);
});

/**
 * RECLAMAR el mood que te han retirado tres denuncias.
 *
 * Lo que decide es sencillo y, sobre todo, **no lo decide una persona**:
 *
 *  · si el texto está LIMPIO para el filtro, se te devuelve el mood y ese texto
 *    queda inmune a denuncias [INMUNIDAD_DIAS] días. La denuncia es humana y
 *    falible: la primera palabra la tiene el afectado.
 *  · si el texto NO está limpio, no se devuelve nada. El filtro automático ya
 *    había hablado y eso no se discute reclamando.
 *
 * En los dos casos el apunte de `moderacion/` queda marcado como reclamado, con
 * los tres denunciantes dentro, para que un humano pueda mirarlo. **La última
 * palabra sigue siendo de una persona**; esto sólo evita que mientras tanto la
 * encerrona funcione.
 *
 * Sólo vale para lo retirado POR DENUNCIA: lo que retiró el filtro de palabras
 * no se reclama por aquí.
 */
exports.reclamarMood = onCall(async (req) => {
  const uid = req.auth && req.auth.uid;
  if (!uid) throw new HttpsError('unauthenticated', 'sin sesión');

  const ref = db.doc(`users/${uid}`);
  const d = await ref.get();
  if (!d.exists) throw new HttpsError('not-found', 'sin ficha');
  if (d.get('moodRetiradoNivel') !== 'denuncia') {
    throw new HttpsError('failed-precondition', 'nada-que-reclamar');
  }
  const mood = d.get('moodRetiradoMood');
  const texto = mood && typeof mood.texto === 'string' ? mood.texto : '';
  if (!texto) throw new HttpsError('failed-precondition', 'nada-que-reclamar');

  // Reclamar devuelve el mood tal cual: si es de fiesta/after o nombra alcohol
  // y quien reclama es menor (o sin mundo), no se le devuelve.
  const mundos = require('./mundos');
  if (!mundos.moodPermitido(mundos.mundoDeFicha(d.data()), { base: mood.base || null, textos: [texto] })) {
    throw new HttpsError('permission-denied', 'solo-adultos');
  }

  const clave = d.get('moodRetiradoClave') || claveTexto(texto);

  // ── SÓLO RECLAMA AQUEL DE QUIEN SE DENUNCIÓ ─────────────────────────────
  //
  // Y esto no es una formalidad: es un agujero que abre el propio barrido del
  // catálogo. Cuando un texto se retira, `onMoodRetirado` se lo quita a las N
  // fichas que lo llevaban puesto, y a todas ellas les deja el mismo sello
  // (`moodRetiradoNivel: 'denuncia'`, `moodRetiradoMood`). Sin esta
  // comprobación, **cualquiera de esas N** podría reclamar, borrar
  // `moodsRetirados/{clave}` y devolverle el texto a todo el mundo — o sea,
  // deshacer con una cuenta cualquiera una decisión que costó tres denuncias.
  //
  // Quien lo tiene es quien tiene un apunte de denuncia a su nombre: el
  // denunciado. A los demás no se les debe nada — no han hecho nada, y su mood
  // está a un toque de volver a ponerse (otro).
  const apuntes = await db.collection('moderacion')
    .where('uid', '==', uid).where('nivel', '==', 'denuncia').limit(20).get();
  const mios = apuntes.docs.filter((a) => a.get('texto') === texto);
  if (!mios.length) throw new HttpsError('failed-precondition', 'no-eres-el-denunciado');
  await Promise.all(mios.map((a) => a.ref.update({ reclamada: true, reclamadaAt: ahora() }).catch(() => {})));

  const r = revisa(texto);
  if (seRetira(r.nivel)) {
    // No se devuelve, pero se limpian las marcas: si no, quedaría reclamando lo
    // mismo para siempre.
    await ref.update({
      moodRetiradoNivel: r.nivel,
      moodRetiradoMood: FieldValue.delete(),
      moodRetiradoClave: FieldValue.delete(),
    });
    throw new HttpsError('failed-precondition', 'lo-dice-el-filtro', { nivel: r.nivel });
  }

  await db.doc(`moderacionInmunidad/${uid}`).set({
    clave,
    texto,
    hasta: new Date(Date.now() + INMUNIDAD_MS),
    at: ahora(),
  });
  // ── LA REAPERTURA ES SÓLO PARA QUIEN RECLAMA ────────────────────────────
  //
  // Aquí se borraba `moodsRetirados/{clave}`, y era desproporcionado: retirar
  // un texto cuesta N denuncias de N personas distintas, y reabrirlo para TODA
  // la app lo hacía **una sola**. Aunque sea la agraviada, y aunque el filtro
  // diga que el texto está limpio, esa asimetría convierte la reclamación en un
  // botón de deshacer una decisión colectiva.
  //
  // Así que el texto sigue cerrado para los demás, y la inmunidad que se acaba
  // de escribir arriba es además **la llave de la puerta**: `ponerMoodPropio`
  // deja pasar a quien la tenga para ESE texto. Reabrirlo del todo lo decide
  // una persona, mirando los apuntes marcados `reclamada: true`.

  await ref.update({
    moodPropio: mood,
    moodPropioClave: clave,
    moodRetiradoAt: FieldValue.delete(),
    moodRetiradoNivel: FieldValue.delete(),
    moodRetiradoMood: FieldValue.delete(),
    moodRetiradoClave: FieldValue.delete(),
  });
  console.log(`mood devuelto tras reclamación a ${uid}`);
  return { ok: true, dias: INMUNIDAD_DIAS };
});

// Para los guiones de QA.
exports.MINIMO_BASE = MINIMO_BASE;
exports.TOPE_MINIMO = TOPE_MINIMO;
exports.minimoDenunciantes = minimoDenunciantes;
exports.INMUNIDAD_DIAS = INMUNIDAD_DIAS;
exports.claveTexto = claveTexto;

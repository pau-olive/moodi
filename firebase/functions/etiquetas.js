/**
 * ── ETIQUETAR PERSONAS EN UNA HISTORIA ──────────────────────────────────────
 *
 * Vive en su propio fichero y no en `index.js` a propósito: `index.js` lo están
 * tocando otros agentes y esto son cuatro disparadores que no comparten nada
 * con el resto. Se engancha con una sola línea allí
 * (`Object.assign(exports, require('./etiquetas'))`), después de
 * `initializeApp()`.
 *
 * QUÉ SOSTIENE ESTE FICHERO, y por qué importa más de lo que parece
 * -----------------------------------------------------------------
 * El dueño decidió que NO hubiera aprobación previa: la etiqueta se ve desde
 * que se publica. En una app de proximidad eso significa que un tercero cuenta
 * dónde estás AHORA a gente que está a 500 m. Lo único que compensa esa
 * decisión son dos cosas, y las dos están aquí:
 *
 *   1. EL AVISO TIENE QUE LLEGAR YA. No hay retardo, no hay cola, no hay
 *      agrupación diferida: el `notify` se escribe en el mismo disparador, y
 *      el visor del etiquetado lo ve por `snapshots()`. Si esto alguna vez se
 *      mueve a una tarea programada, la función se vuelve peligrosa.
 *   2. QUITARSE TIENE QUE DESAPARECER DE VERDAD, PARA TODOS Y EN EL ACTO. Eso
 *      es `onEtiquetaBorrada`: `arrayRemove` sobre el espejo de la foto, que
 *      es lo único que pinta el visor de los demás. Y sin avisar al autor.
 *
 * EL ESPEJO. `etiquetas/{fotoId}_{uid}` es la relación (la leen sólo las dos
 * partes) y `fotos/{id}.etiquetas` es el array de uids que ve quien mira la
 * historia. Lo escribe SÓLO el servidor: las reglas prohíben el campo al crear
 * la foto y el `update` del cliente sólo deja `principal` y `destacada`.
 *
 * IDIOMA. Como en todo lo demás de este proyecto: el servidor sella un CÓDIGO
 * (`tipo: 'etiquetaRecibida'`) y datos sueltos; la frase la monta la app en los
 * cinco idiomas. El `text` en castellano se sigue escribiendo sólo como
 * respaldo para clientes viejos, igual que en `index.js`.
 */
const { onDocumentCreated, onDocumentDeleted } = require('firebase-functions/v2/firestore');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');

const db = getFirestore();
const now = () => FieldValue.serverTimestamp();
// LOS DOS MUNDOS (menores / adultos). Ver la cabecera de `mundos.js`.
const mundos = require('./mundos');

/** Cuántas personas caben en una historia. Más que esto es spam con otro
 *  nombre: etiquetar a 30 personas es mandar 30 avisos. */
const TOPE_ETIQUETAS = 5;

/** Mismo id determinista que el resto de avisos de persona (ver `index.js`):
 *  la misma persona etiquetándote otra vez COLAPSA en un aviso en vez de
 *  apilar filas idénticas. */
const avisoDePersona = (receptor, tipo, otro) => `${tipo}_${receptor}_${otro}`;

async function userOf(uid) {
  const s = await db.doc(`users/${uid}`).get().catch(() => null);
  return s && s.exists ? s.data() : null;
}

/**
 * AL ETIQUETAR: el espejo y el aviso, en ese orden.
 *
 * El TOPE se aplica aquí y no en las reglas porque una regla no puede contar
 * documentos de una colección. Se hace dentro de una transacción sobre la foto
 * para que dos etiquetas a la vez no se cuelen las dos: se lee el espejo, y si
 * ya está lleno la etiqueta se borra y no se avisa a nadie. Así el tope lo
 * impone el SERVIDOR, no la pantalla — un cliente hecho a mano tampoco puede
 * pasar de cinco.
 */
exports.onEtiquetaCreada = onDocumentCreated('etiquetas/{id}', async (event) => {
  const snap = event.data;
  if (!snap) return;
  const d = snap.data();
  const { fotoId, autor, etiquetado } = d || {};
  if (!fotoId || !autor || !etiquetado) return;

  // Entre mundos no se etiqueta: las reglas ya no la dejan crear, y esto cubre
  // lo que entre por el SDK de admin. Se retira sin espejo y sin aviso.
  if (!(await mundos.mismoMundo(autor, etiquetado))) {
    await snap.ref.delete().catch(() => {});
    return;
  }

  // ── El TOPE, y por qué NO va en una transacción ─────────────────────────
  //
  // Una regla no puede contar documentos de una colección, así que el tope lo
  // tiene que imponer el servidor aquí. El primer intento fue una transacción
  // sobre `fotos/{id}` (leer el espejo, decidir, escribir), y está descartado a
  // propósito: al publicar se crean las cinco etiquetas de golpe, así que los
  // cinco disparadores caen a la vez SOBRE EL MISMO DOCUMENTO. Medido contra el
  // emulador el 21-ago-2026: siete etiquetas seguidas dejaron el espejo con dos
  // a los dos segundos, y con reintentos agotados una etiqueta legítima se
  // borraba por un choque —o sea, una persona etiquetada de verdad
  // desaparecía por contención—.
  //
  // Lo que se hace en su lugar no necesita transacción ninguna, porque no hay
  // nada que decidir en carrera: los `create` YA han pasado todos cuando los
  // disparadores corren, así que cada uno ve la lista entera de etiquetas de esa
  // historia y las ORDENA igual (por `createdAt`, y por id cuando empatan, que
  // pasa con el sello del servidor). Cada disparador se pregunta sólo una cosa:
  // "¿estoy entre los cinco primeros?". Todos llegan a la MISMA respuesta miren
  // cuando miren, y `arrayUnion` es idempotente y conmutativo, así que el orden
  // en que escriban da igual.
  //
  // Y la consulta es UNA SOLA IGUALDAD (`fotoId`), que la sirve el índice
  // automático: ningún compuesto nuevo. Eso importa aquí más que en otros
  // sitios — el emulador crea los índices al vuelo y NO avisa de que falten, así
  // que un compuesto se descubre en producción con la lista vacía.
  let hermanas;
  try {
    hermanas = await db.collection('etiquetas').where('fotoId', '==', fotoId).get();
  } catch (e) {
    // Un fallo de lectura NO puede costarle la etiqueta a nadie: se deja como
    // está (relación viva, sin espejo) antes que borrar algo legítimo.
    console.error('etiquetas: no se pudo contar las de la historia', e);
    return;
  }
  const orden = hermanas.docs
    .map((x) => ({ id: x.id, at: (x.get('createdAt') && x.get('createdAt').toMillis && x.get('createdAt').toMillis()) || 0 }))
    .sort((x, y) => (x.at - y.at) || (x.id < y.id ? -1 : 1));
  const puesto = orden.findIndex((x) => x.id === snap.id);

  if (puesto >= TOPE_ETIQUETAS) {
    // Sobra. Se retira sin avisar a nadie: nunca llegó a verse.
    await snap.ref.delete().catch(() => {});
    return;
  }

  const foto = await db.doc(`fotos/${fotoId}`).get().catch(() => null);
  if (!foto || !foto.exists) {
    // La historia caducó o la borraron entre el `create` y esto. La etiqueta se
    // va con ella (lo mismo que hace `onFotoDeletedEtiquetas`), y sin aviso:
    // avisar de una historia que ya no existe es mandar a alguien a un sitio
    // vacío.
    await snap.ref.delete().catch(() => {});
    return;
  }

  await db.doc(`fotos/${fotoId}`).update({ etiquetas: FieldValue.arrayUnion(etiquetado) }).catch((e) => {
    console.error('etiquetas: no se pudo escribir el espejo', e);
  });

  // ── EL AVISO, y va aquí por una razón ───────────────────────────────────
  // Sin aprobación previa, esto es lo ÚNICO que le permite al etiquetado
  // enterarse y reaccionar. Se escribe en el mismo disparador, sin cola y sin
  // retardo: la pantalla de Avisos lo oye por `snapshots()`. Si algún día esto
  // se mueve a una tarea programada, la función se vuelve peligrosa.
  const a = await userOf(autor);
  const nombre = (a && a.name) || '';
  await db.doc(`notifications/${avisoDePersona(etiquetado, 'etiquetaRecibida', autor)}`).set({
    toUser: etiquetado,
    read: false,
    createdAt: now(),
    kind: 'etiqueta',
    fromUid: autor,
    fromName: nombre,
    mood: (a && a.currentMood) || null,
    tipo: 'etiquetaRecibida',
    nombre,
    // `fotoId` es lo que permite abrir la historia desde el aviso y, sobre
    // todo, QUITARSE desde ahí mismo sin tener que ir a buscarla.
    fotoId,
    text: `${nombre || 'Alguien'} te ha etiquetado en su historia`,
    cuantos: FieldValue.increment(1),
  }, { merge: true });
});

/**
 * AL QUITARSE (o al retirarla el autor): fuera del espejo, y fuera el aviso.
 *
 * NO se avisa al autor, y es deliberado: quitarse tiene que ser barato y sin
 * conversación. Si le llegara un "fulano se ha quitado de tu historia",
 * quitarse dejaría de ser gratis.
 *
 * El aviso se borra porque ya no lleva a ninguna parte: la etiqueta que
 * anunciaba no existe. Dejarlo sería una fila que dice "te han etiquetado"
 * sobre algo de lo que ya no sales.
 */
exports.onEtiquetaBorrada = onDocumentDeleted('etiquetas/{id}', async (event) => {
  const snap = event.data;
  if (!snap) return;
  const { fotoId, autor, etiquetado } = snap.data() || {};
  if (!fotoId || !etiquetado) return;
  await Promise.all([
    db.doc(`fotos/${fotoId}`)
      .update({ etiquetas: FieldValue.arrayRemove(etiquetado) })
      .catch(() => {}), // la foto pudo borrarse antes: no hay espejo que limpiar
    autor
      ? db.doc(`notifications/${avisoDePersona(etiquetado, 'etiquetaRecibida', autor)}`).delete().catch(() => {})
      : Promise.resolve(),
  ]);
});

/**
 * La historia se va (caduca, la borra su dueño, se borra la cuenta) y sus
 * etiquetas con ella. Es un disparador APARTE del `onFotoDeleted` de
 * `index.js` —Firestore admite varios sobre el mismo evento— para no tener que
 * tocar un fichero que están editando otros.
 *
 * Se borran de una en una a propósito: cada borrado dispara
 * `onEtiquetaBorrada`, que es quien limpia el aviso del etiquetado. En lote se
 * dispararía igual, pero así queda dicho por qué no se usa `bulkWriter`.
 */
exports.onFotoDeletedEtiquetas = onDocumentDeleted('fotos/{id}', async (event) => {
  const q = await db.collection('etiquetas').where('fotoId', '==', event.params.id).get().catch(() => null);
  if (!q || q.empty) return;
  for (const doc of q.docs) await doc.ref.delete().catch(() => {});
});

/**
 * Una cuenta que se va no puede dejar etiquetas colgando en los DOS sentidos:
 * ni las que puso ni aquellas en las que sale.
 *
 * Va sobre el borrado de `users/{uid}` y no dentro de `deleteAccount` por lo
 * mismo que arriba (no tocar `index.js`), y además así cubre cualquier otro
 * camino por el que desaparezca una ficha.
 */
exports.onUsuarioBorradoEtiquetas = onDocumentDeleted('users/{uid}', async (event) => {
  const uid = event.params.uid;
  for (const campo of ['autor', 'etiquetado']) {
    const q = await db.collection('etiquetas').where(campo, '==', uid).get().catch(() => null);
    if (!q || q.empty) continue;
    for (const doc of q.docs) await doc.ref.delete().catch(() => {});
  }
});

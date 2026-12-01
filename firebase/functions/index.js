/**
 * moodi — Cloud Functions (Node 22, gen2).
 * Aquí vive todo lo que no puede ser sólo-cliente: resolución de la solicitud
 * de mood, contador de corazones, creación de chats, avisos, caducidad de
 * moods y borrado GDPR.
 *
 * Dos cosas distintas y separadas a propósito:
 *  · `likes` = SOLICITUD de mood. Se envía, la otra parte acepta o ignora, y
 *    de la aceptación mutua nace el chat.
 *  · `hearts` = CORAZÓN. Un contador y nada más: uno por persona y por
 *    persona, se puede quitar, y no abre chat ni pide permiso a nadie. Y es
 *    ANÓNIMO: el servidor no le cuenta a nadie quién lo dio. Lo que ve quien
 *    lo recibe es un recibo sin remite (`heartHits`) que además no aparece
 *    hasta el cuarto de hora siguiente.
 */
const { onDocumentCreated, onDocumentUpdated, onDocumentDeleted, onDocumentWritten } = require('firebase-functions/v2/firestore');
const { onSchedule } = require('firebase-functions/v2/scheduler');
const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { initializeApp } = require('firebase-admin/app');
const { getFirestore, FieldValue, Timestamp } = require('firebase-admin/firestore');
const { getAuth } = require('firebase-admin/auth');
const { getStorage } = require('firebase-admin/storage');

initializeApp();
const db = getFirestore();

// ETIQUETAR PERSONAS EN UNA HISTORIA. Sus cuatro disparadores viven en su
// propio fichero: no comparten nada con lo de aquí y este `index.js` lo tocan
// varios agentes a la vez. Tiene que ir DESPUÉS de `initializeApp()`, que es
// lo que hace que su `getFirestore()` funcione.
Object.assign(exports, require('./etiquetas'));

// EL BLOQUEO EN EL TOKEN (reclamación `bp`). Fichero propio por lo mismo; ver
// la cabecera de `bloqueos.js`.
exports.onBloqueoCambiado = require('./bloqueos').onBloqueoCambiado;

// LOS DOS MUNDOS (menores 14-17 / adultos 18+). Fichero propio porque lo usan
// también `grupos.js` y `etiquetas.js`: un «¿son del mismo mundo?» copiado en
// tres sitios es un agujero el día que uno se quede atrás. Aquí sólo se engancha
// el reloj que pasa al mundo adulto a quien cumple 18; el resto son ayudantes.
const mundos = require('./mundos');
exports.pasarAMayoria = mundos.pasarAMayoria;

// EL IDENTIFICADOR ÚNICO (la «arroba»). Mismo motivo que el de arriba: fichero
// propio, y aquí sólo los tres disparadores. Se nombran uno a uno en vez de
// hacer `Object.assign` porque ese módulo exporta además las reglas y las
// constantes (para los guiones de QA y para el sembrador), y eso no son
// funciones que haya que desplegar.
const arrobas = require('./arrobas');
exports.reservarArroba = arrobas.reservarArroba;
exports.liberarArrobasEnCuarentena = arrobas.liberarArrobasEnCuarentena;
exports.onCuentaBorradaArroba = arrobas.onCuentaBorradaArroba;
exports.onArrobaEnFicha = arrobas.onArrobaEnFicha;

// LA MODERACIÓN DEL TEXTO LIBRE. Igual que los dos de arriba: motor y listas en
// su propio fichero, y aquí sólo los dos disparadores que hay que desplegar. Es
// lo que hace que un mood con un insulto se retire aunque se haya escrito sin
// pasar por ninguna pantalla — la pantalla avisa, esto DECIDE. Las palabras se
// amplían en `moderacion-listas.json`, un fichero de datos: ampliar el filtro
// no es tocar código. Ver `docs/moderacion.md`.
const moderacion = require('./moderacion');
exports.onMoodPropioModerado = moderacion.onMoodPropioModerado;
exports.onMiMoodModerado = moderacion.onMiMoodModerado;
exports.onDestacadoModerado = moderacion.onDestacadoModerado;
exports.ponerMoodPropio = moderacion.ponerMoodPropio;
// LÁPIDA, no un disparador: cuerpo vacío. Este nombre existió media hora y el
// emulador no olvida los disparadores que desaparecen — intentaba invocarlo en
// CADA escritura de `users` (o sea, en cada `lastOnline`), no lo encontraba y
// mataba el runtime, llevándose por delante las invocaciones que iban dentro.
// Se borra el día que se reinicien los emuladores. Ver `moderacion.js`.
exports.onFichaModerada = moderacion.onFichaModerada;

// DENUNCIAR UN MOOD. Ninguna lista de palabras atrapa lo que no lleva ninguna,
// así que hace falta que la gente pueda decirlo. Reaprovecha la colección
// `reports`, que ya existía; ver la cabecera de `denuncias.js`.
const denuncias = require('./denuncias');
exports.onDenunciaCreada = denuncias.onDenunciaCreada;
exports.reclamarMood = denuncias.reclamarMood;

// EL RESUMEN DEL MES («tu agosto»). Fichero propio por lo mismo que los de
// arriba. Aquí NO hay disparadores que exportar de más: los dos suyos se
// enganchan con el `Object.assign`, y las otras dos entradas (`corazon` y
// `seguidor`) son funciones que se llaman desde disparadores que ya existían,
// tres líneas más abajo. Diseño y decisiones: `docs/resumen-mensual.md`.
const resumenMes = require('./resumen');
exports.onMoodCreado = resumenMes.onMoodCreado;
exports.onHistoriaCreada = resumenMes.onHistoriaCreada;
exports.miResumen = resumenMes.miResumen;
exports.resumenParaTira = resumenMes.resumenParaTira;

// EL CATÁLOGO DE MOODS: el recuento por uso y la retirada en caliente. Mismo
// motivo que los de arriba para vivir aparte —`index.js` lo tocan varios
// agentes—, y además son dos piezas que sólo se entienden juntas. Ver
// `docs/catalogo-moods.md`.
const catalogo = require('./catalogo');
exports.recuentoCatalogo = catalogo.recuentoCatalogo;
exports.onMoodRetirado = catalogo.onMoodRetirado;

// LOS GRUPOS. Fichero propio por lo mismo que los de arriba. Se nombran uno a
// uno —y no con `Object.assign`— porque `grupos.js` exporta ademas constantes
// que usan los guiones de QA, y eso no son funciones que haya que desplegar.
//
// Sin estas lineas las reglas de `grupos` estaban puestas pero la funcion NO
// existia: `grupos/{g}` es `allow create: if false` a proposito (el grupo lo
// crea la invocable, como los chats), asi que sin la invocable no se podia
// crear NI UN grupo y `crearGrupo` contestaba 404. El fallo se veia como «no
// veo los grupos» y se busco un buen rato en las reglas, que estaban bien.
const grupos = require('./grupos');
exports.crearGrupo = grupos.crearGrupo;
exports.invitarAGrupo = grupos.invitarAGrupo;
exports.expulsarDeGrupo = grupos.expulsarDeGrupo;
exports.levantarVetoGrupo = grupos.levantarVetoGrupo;
exports.nombrarAdminGrupo = grupos.nombrarAdminGrupo;
exports.quitarAdminGrupo = grupos.quitarAdminGrupo;
exports.renombrarGrupo = grupos.renombrarGrupo;
exports.miembrosDeGrupo = grupos.miembrosDeGrupo;
exports.conocidosEnGrupo = grupos.conocidosEnGrupo;
exports.ponerFotoGrupo = grupos.ponerFotoGrupo;
exports.ponerDescripcionGrupo = grupos.ponerDescripcionGrupo;
exports.onMiembroGrupoCreado = grupos.onMiembroGrupoCreado;
exports.onMiembroGrupoBorrado = grupos.onMiembroGrupoBorrado;
exports.onMensajeGrupoCreado = grupos.onMensajeGrupoCreado;
exports.onMensajeGrupoBorrado = grupos.onMensajeGrupoBorrado;
exports.onDenunciaGrupo = grupos.onDenunciaGrupo;
exports.onInvitacionGrupoRechazada = grupos.onInvitacionGrupoRechazada;
exports.dormirGrupos = grupos.dormirGrupos;

const chatIdFor = (a, b) => [a, b].sort().join('_');

/**
 * Bucket de las fotos. En producción lo pone la configuración del proyecto; en
 * el emulador la variable no siempre viene, así que se cae al nombre por
 * defecto de `demo-moodi`.
 */
const BUCKET = process.env.STORAGE_BUCKET || 'demo-moodi.appspot.com';
const heartIdFor = (from, to) => `${from}_${to}`;
const now = () => FieldValue.serverTimestamp();

async function userOf(uid) {
  const s = await db.doc(`users/${uid}`).get();
  return s.exists ? s.data() : null;
}

async function prefs(uid) {
  const s = await db.doc(`users/${uid}/private/notifPrefs`).get();
  return s.exists ? s.data() : {};
}

/**
 * IDIOMA: el servidor NO traduce. Escribe un CÓDIGO y los datos sueltos.
 *
 * Todo lo que este fichero escribe en Firestore se queda escrito para siempre y
 * lo leen LAS DOS personas de la conversación, que no tienen por qué compartir
 * idioma. Una frase montada aquí sólo puede estar en un idioma —hasta hoy, en
 * castellano—, así que a un inglés le salía "You: Nota de voz" en la lista de
 * chats y "X ha activado el modo temporal" dentro del hilo. Y como queda
 * guardada, no se arregla con volver a mirarla: hay que reescribir el
 * documento.
 *
 * El reparto es éste:
 *
 *   · el servidor pone `tipo`/`evento` (un código estable: 'voz', 'foto',
 *     'modoTemporal'…) y los DATOS que hagan falta (`nombre`, `mood`, el texto
 *     del mensaje cuando lo hay);
 *   · la app lo traduce al pintarlo, con sus claves en los cinco idiomas.
 *
 * COMPATIBILIDAD: se sigue escribiendo también el `text`/`lastMessage` en
 * castellano de siempre. No es duplicar por duplicar: los documentos que ya
 * existían no tienen código, y la app pinta el texto guardado tal cual cuando
 * el código falta. Escribiendo los dos, una versión vieja de la app sigue
 * enseñando lo mismo que antes y una nueva enseña la traducción.
 */
async function notify(toUser, payload, id) {
  const base = { toUser, read: false, createdAt: now(), ...payload };
  // Sin `id` se apila uno nuevo, que es lo que quieren casi todos: un corazón
  // y otro corazón son dos cosas que han pasado. Con `id`, el aviso es SIEMPRE
  // EL MISMO DOCUMENTO y se reescribe encima — ver `avisoDeChat`.
  if (!id) return db.collection('notifications').add(base);
  await db.doc(`notifications/${id}`).set(base, { merge: true });
}

/**
 * EL AVISO DE UN CHAT ES UNO POR CONVERSACION, NO UNO POR MENSAJE.
 *
 * Diez mensajes seguidos de la misma persona son una conversación, no diez
 * cosas que atender. Apilando uno por mensaje, quien vuelve al móvil después
 * de comer se encuentra la bandeja llena del mismo nombre repetido y tiene que
 * ir descartándolos de uno en uno para ver si debajo había algo distinto —un
 * corazón, una solicitud—, que es justo lo que la pantalla de Avisos existe
 * para enseñar. Una bandeja así no se lee: se vacía sin mirar.
 *
 * Por eso el id es determinista, `msg_{quien lo recibe}_{la conversación}`, y
 * la escritura va con `merge`: el aviso se ACTUALIZA con el último mensaje,
 * vuelve a marcarse sin leer, sube al principio por su `createdAt` nuevo y
 * lleva la cuenta en `cuantos`. La app enseña el último y, si `cuantos` es más
 * de uno, cuántos hay.
 *
 * Se va solo cuando se lee la conversación: lo borra `onChatRead`. Es lo
 * honesto —ya lo has visto, el aviso no tiene nada que decirte— y de paso deja
 * `cuantos` a cero para la próxima tanda.
 *
 * Va por RECEPTOR y no sólo por chat porque los dos lados de la conversación
 * tienen su propio aviso y cada uno lo lee y lo borra por su cuenta.
 */
const avisoDeChat = (receptor, chatId) => `msg_${receptor}_${chatId}`;

/**
 * LO MISMO PARA EL RESTO DE AVISOS, PERO LA CLAVE ES LA PERSONA.
 *
 * En la bandeja del dueño habia siete avisos identicos seguidos: «Bruno QA ha
 * aceptado tu solicitud de mood» cuatro veces y «Fran…» tres. Cuatro avisos de
 * LA MISMA PERSONA haciendo LO MISMO no es informacion repetida cuatro veces:
 * es un hecho, contado cuatro veces, tapando lo que hubiera debajo.
 *
 * Asi que la clave es `{tipo}_{quien lo recibe}_{la otra persona}`. Con eso:
 *
 *   · la misma persona repitiendo la misma accion COLAPSA en un aviso, que se
 *     actualiza y vuelve a subir con la actividad nueva;
 *   · personas DISTINTAS siguen teniendo su aviso cada una, y eso no se toca:
 *     tres solicitudes de tres personas son tres decisiones que tomar, y
 *     fundirlas en «tienes 3 solicitudes» esconderia de quien son justo cuando
 *     lo que hay que hacer es decidir una por una.
 *
 * Por que aqui NO se enseña «y N mas»: porque mentiria. En los mensajes el
 * numero significa algo —hay tres mensajes que leer— pero «Bruno ha aceptado
 * tu solicitud, y 3 mas» no quiere decir nada: es UN hecho. Se sella `cuantos`
 * igualmente, que es un numero y no ocupa, por si la pantalla de Avisos le
 * encuentra uso (marcar insistencia, por ejemplo), pero la app no tiene que
 * pintarlo y por eso esto no trae ninguna clave nueva de idioma.
 */
const avisoDePersona = (receptor, tipo, otro) => `${tipo}_${receptor}_${otro}`;

async function blockedBetween(a, b) {
  const [ua, ub] = await Promise.all([userOf(a), userOf(b)]);
  const la = (ua && ua.blocked) || [];
  const lb = (ub && ub.blocked) || [];
  return la.includes(b) || lb.includes(a);
}

/**
 * Crea el chat de forma idempotente (chatId determinista).
 *
 * `origen` deja escrito en el documento POR QUÉ existe esta conversación:
 *
 *   · 'solicitud' — alguien mandó su mood y el otro lo aceptó (el camino de
 *     siempre);
 *   · 'directo'   — quien abre SIGUE al otro y por eso no hace falta pedir
 *     permiso, y entonces `abiertoPor` dice quién de los dos escribió primero.
 *
 * El camino de solicitud también es asimétrico, aunque no lo pareciera: uno
 * PIDIÓ y el otro ACEPTÓ. Por eso se sella además `aceptadoPor`, el uid de
 * quien dijo que sí. Sin él, a quien acepta le salía "X ha aceptado tu mood"
 * cuando el que aceptó fue él, que es la misma mentira que la del directo.
 *
 * `aceptadoPor` vale `null` cuando NADIE aceptó nada: en el cruce instantáneo
 * (los dos se habían mandado la solicitud a la vez) los dos pidieron, así que
 * a los dos les vale la nota de siempre; y en un chat directo tampoco hubo
 * aceptación ninguna.
 *
 * Se guarda en el chat y no en la memoria de la pantalla a propósito: el dato
 * tiene que sobrevivir a una recarga y valer para LOS DOS lados. Quien recibe
 * un chat directo no aceptó nada —ni pidió nada—, así que la nota del principio
 * del hilo sólo puede ser honesta si el documento cuenta de dónde viene.
 *
 * Sólo se sella al NACER: si el chat ya existía se deja como estaba. Un chat
 * viejo (creado antes de que existiera el camino directo) no tiene el campo, y
 * la app lo lee como 'solicitud', que es exactamente como nacieron todos hasta
 * ahora.
 */
async function createChat(a, b, { origen = 'solicitud', abiertoPor = null, aceptadoPor = null } = {}) {
  const id = chatIdFor(a, b);
  const ref = db.doc(`chats/${id}`);
  const [ua, ub, actual] = await Promise.all([userOf(a), userOf(b), ref.get()]);
  // LOS DOS MUNDOS (ver `mundos.js`). Una conversación entre un menor y un
  // adulto no nace por ningún camino: ni por solicitud, ni por la vía directa,
  // ni por los vecinos de la demo. Las reglas ya impiden la solicitud cruzada;
  // esto es la segunda puerta, la que cubre lo que escribe el SDK de admin.
  // Sin mundo conocido en cualquiera de los dos, tampoco: falla cerrado.
  if (!mundos.mismoMundoFichas(ua, ub)) {
    console.log(`[mundos] no se abre chat entre ${a} y ${b}: mundos distintos o sin mundo`);
    return null;
  }
  const datos = {
    users: [a, b].sort(),
    names: { [a]: (ua && ua.name) || '', [b]: (ub && ub.name) || '' },
    createdAt: now(),
    lastMessage: '',
    lastSender: null,
    lastUpdate: now(),
    unread: { [a]: 0, [b]: 0 },
    opened: false,
    // Modo de la conversación (fijo | temporal). Nace fijo: nada desaparece
    // mientras nadie lo pida. Sólo lo cambia `setChatMode`.
    mode: 'fijo',
  };
  if (!actual.exists) {
    datos.origen = origen;
    datos.abiertoPor = abiertoPor;
    datos.aceptadoPor = aceptadoPor;
  }
  await ref.set(datos, { merge: true });
  return id;
}

/**
 * A envía su solicitud de mood a B.
 *  · Si ya existe una pendiente de B→A ⇒ aceptación mutua instantánea: se
 *    aceptan las dos, se crea el chat y se avisa a ambos.
 *  · Si no ⇒ le llega a B el aviso de solicitud recibida.
 */
exports.onLikeCreated = onDocumentCreated('likes/{id}', async (event) => {
  const snap = event.data;
  if (!snap) return;
  const like = snap.data();
  const { fromUser, toUser } = like;

  // El bloqueo y LOS DOS MUNDOS: una solicitud entre mundos no se resuelve ni
  // avisa a nadie, se retira. Las reglas ya no la dejan crear; esto cubre lo
  // que llega por el SDK de admin (sembradores, vecinos de la demo).
  if (await blockedBetween(fromUser, toUser) || !(await mundos.mismoMundo(fromUser, toUser))) {
    await snap.ref.delete();
    return;
  }

  // VÍA DIRECTA. Una solicitud que nace ya 'accepted' no es una solicitud: es
  // alguien que SIGUE al destinatario y por eso puede abrir conversación sin
  // pedir permiso (decisión del dueño, 15-ago-2026). Las reglas ya han
  // comprobado el seguimiento —`entraDirecto` en firestore.rules—, así que aquí
  // no se vuelve a mirar: si el documento existe con ese estado, es que el
  // motor lo dejó pasar.
  //
  // Se resuelve por aquí, y no abriendo `chats` al cliente, a propósito: el
  // chat lo sigue creando SÓLO el servidor y con la forma de siempre
  // (`createChat`, idempotente por su id determinista), así que no hay dos
  // maneras de que nazca una conversación ni dos formas del documento.
  if (like.status === 'accepted') {
    // Se sella el origen aquí, que es el único sitio donde se sabe: este chat
    // nace porque `fromUser` sigue a `toUser`, no porque nadie haya aceptado
    // nada. De ahí sale la nota del principio del hilo, distinta para cada lado.
    const chatId = await createChat(fromUser, toUser, { origen: 'directo', abiertoPor: fromUser });
    if (!chatId) return;
    const a = await userOf(fromUser);
    const p0 = await prefs(toUser);
    // Se avisa con `onIncoming`, que es la preferencia de "alguien quiere
    // hablar contigo": para quien lo recibe esto es exactamente eso, aunque no
    // tenga que contestar nada.
    if (p0.onIncoming !== false) {
      await notify(toUser, {
        kind: 'accepted',
        fromUid: fromUser,
        fromName: (a && a.name) || '',
        mood: (a && a.currentMood) || null,
        chatId,
        tipo: 'chatAbierto',
        nombre: (a && a.name) || '',
        text: `${(a && a.name) || 'Alguien'} ha abierto una conversación contigo`,
        cuantos: FieldValue.increment(1),
      }, avisoDePersona(toUser, 'chatAbierto', fromUser));
    }
    return;
  }

  const inverseRef = db.doc(`likes/${toUser}_${fromUser}`);
  const inverse = await inverseRef.get();

  if (inverse.exists && inverse.data().status === 'pending') {
    const batch = db.batch();
    batch.update(snap.ref, { status: 'accepted', resolvedAt: now() });
    batch.update(inverseRef, { status: 'accepted', resolvedAt: now() });
    await batch.commit();

    // Cruce instantáneo: los DOS habían mandado su solicitud, así que nadie
    // "aceptó" nada y `aceptadoPor` se queda en null. A los dos les toca la
    // nota de siempre, y por una vez es verdad para los dos.
    const chatId = await createChat(fromUser, toUser);
    if (!chatId) return;
    const [a, b] = await Promise.all([userOf(fromUser), userOf(toUser)]);
    await Promise.all([
      notify(fromUser, { kind: 'accepted', fromUid: toUser, fromName: (b && b.name) || '', mood: (b && b.currentMood) || null, chatId, tipo: 'moodAceptado', nombre: (b && b.name) || '', text: `${(b && b.name) || 'Alguien'} ha aceptado tu solicitud de mood`, cuantos: FieldValue.increment(1) }, avisoDePersona(fromUser, 'moodAceptado', toUser)),
      notify(toUser, { kind: 'accepted', fromUid: fromUser, fromName: (a && a.name) || '', mood: (a && a.currentMood) || null, chatId, tipo: 'moodAceptado', nombre: (a && a.name) || '', text: `${(a && a.name) || 'Alguien'} ha aceptado tu solicitud de mood`, cuantos: FieldValue.increment(1) }, avisoDePersona(toUser, 'moodAceptado', fromUser)),
    ]);
    return;
  }

  const p = await prefs(toUser);
  if (p.onIncoming === false) return;
  const a = await userOf(fromUser);
  await notify(toUser, {
    kind: 'incoming',
    fromUid: fromUser,
    fromName: (a && a.name) || '',
    mood: (a && a.currentMood) || null,
    tipo: 'moodRecibido',
    nombre: (a && a.name) || '',
    text: `${(a && a.name) || 'Alguien'} te ha enviado una solicitud de mood`,
    cuantos: FieldValue.increment(1),
  }, avisoDePersona(toUser, 'moodRecibido', fromUser));
});

/** B acepta la solicitud ⇒ chat + aviso. Ignorar NO notifica a nadie. */
exports.onLikeResolved = onDocumentUpdated('likes/{id}', async (event) => {
  const before = event.data.before.data();
  const after = event.data.after.data();
  if (before.status !== 'pending') return;

  if (after.status === 'accepted') {
    const { fromUser, toUser } = after;
    // Aquí sí hay un lado que pidió (`fromUser`) y otro que aceptó (`toUser`).
    // Se deja escrito quién aceptó para que la nota del principio del hilo la
    // pueda contar cada uno desde su sitio: el aviso de más abajo ya lo hace
    // ("Has aceptado la solicitud de mood de X"), y el hilo no.
    const chatId = await createChat(fromUser, toUser, { aceptadoPor: toUser });
    // Sin chat (mundos distintos, ver `createChat`) no hay nada que avisar.
    if (!chatId) return;
    const [a, b] = await Promise.all([userOf(fromUser), userOf(toUser)]);
    const p = await prefs(fromUser);
    if (p.onAccepted !== false) {
      await notify(fromUser, {
        kind: 'accepted',
        fromUid: toUser,
        fromName: (b && b.name) || '',
        mood: (b && b.currentMood) || null,
        chatId,
        tipo: 'moodAceptado',
        nombre: (b && b.name) || '',
        text: `${(b && b.name) || 'Alguien'} ha aceptado tu solicitud de mood`,
        cuantos: FieldValue.increment(1),
      }, avisoDePersona(fromUser, 'moodAceptado', toUser));
    }
    await notify(toUser, {
      kind: 'accepted',
      fromUid: fromUser,
      fromName: (a && a.name) || '',
      mood: (a && a.currentMood) || null,
      chatId,
      tipo: 'moodAceptadoPorMi',
      nombre: (a && a.name) || '',
      text: `Has aceptado la solicitud de mood de ${(a && a.name) || 'alguien'}`,
      cuantos: FieldValue.increment(1),
    }, avisoDePersona(toUser, 'moodAceptadoPorMi', fromUser));
  }
  // status === 'ignored': el "no" es invisible. No se hace nada.
});

/**
 * Franja de revelado: el cuarto de hora siguiente a haber dado el corazón.
 *
 * El corazón NO se le enseña al receptor en el momento. Si el contador subiera
 * al instante, con mirar quién tenías delante bastaría para saber quién te lo
 * dio — y eso es justo lo que el producto promete que no pasa. Con la franja,
 * lo único que se sabe es "alguien, en este cuarto de hora", y todos los
 * corazones de la franja aparecen a la vez y sin orden entre ellos.
 */
const SLOT_MS = 15 * 60 * 1000;
const franjaDeRevelado = (ms) => Timestamp.fromMillis(Math.ceil((ms + 1) / SLOT_MS) * SLOT_MS);

/**
 * Corazón dado ⇒ un recibo ANÓNIMO para quien lo recibe. Y se acaba ahí: no
 * abre chat, no crea ninguna solicitud, no espera respuesta y —esto es lo
 * importante— NO genera ningún aviso. El aviso llevaba nombre y foto del
 * remitente: era la fuga más directa que había.
 *
 * El recibo (`heartHits`) lleva `toUser`, `revealAt` y —DESDE EL 21-AGO-2026—
 * `fromUser`. Antes NO lo llevaba, y ése era el sitio donde se ocultaba quién
 * daba el corazón: no lo escondía la pantalla, es que el remite no se escribía.
 * Lo cambió el dueño ("el corazón dice siempre quién"). Lo que se conserva de
 * aquel diseño es el RETARDO (`revealAt`, el cuarto de hora siguiente): sin él
 * el recibo aparecería en el mismo segundo del corazón y eso, con nombre
 * delante, es la hora exacta en que alguien te tuvo cerca.
 *
 * El id del recibo sigue siendo aleatorio, no "{from}_{to}": así el remite es
 * un campo sujeto a la regla de lectura y no algo legible desde la clave.
 *
 * El libro `heartLedger` guarda el par (eso sí con remite, pero es del servidor
 * y ningún cliente lo lee) para que dar-quitar-dar no genere tres recibos.
 */
exports.onHeartCreated = onDocumentCreated('hearts/{id}', async (event) => {
  const snap = event.data;
  if (!snap) return;
  const { fromUser, toUser, createdAt } = snap.data();

  // Ni con bloqueo ni entre mundos (ver `mundos.js`): el corazón se retira
  // antes de dejar recibo, así que al otro lado no llega nada.
  if (await blockedBetween(fromUser, toUser) || !(await mundos.mismoMundo(fromUser, toUser))) {
    await snap.ref.delete();
    return;
  }

  const libro = db.doc(`heartLedger/${heartIdFor(fromUser, toUser)}`);
  if ((await libro.get()).exists) {
    // Ya había recibo por este par: el corazón vuelve a estar puesto, pero al
    // receptor no le llega nada nuevo. Si no, dar y quitar sería un pulsador.
    await snap.ref.update({ counted: true }).catch(() => {});
    return;
  }

  // La fecha la sella el cliente con serverTimestamp y las reglas exigen que
  // sea `request.time`, así que aquí no se puede colar una del pasado para
  // saltarse la espera. Sí la puede poner el servidor (los vecinos de prueba).
  const base = createdAt && createdAt.toMillis ? createdAt.toMillis() : Date.now();
  const revealAt = franjaDeRevelado(base);

  // EL REMITE. Va dentro del recibo desde ahora, porque el dueño lo pidió:
  // "quiero que en el panel de likes sí sepas quién te lo ha dado".
  //
  // Los recibos de ANTES no lo llevan y no se les puede añadir: no es que el
  // dato esté en otro sitio y haya que copiarlo —está en `hearts` y en
  // `heartLedger`, los dos con remite—, es que a quien dio aquellos corazones
  // se le prometió que nadie sabría que fue él. Rellenarlos hacia atrás sería
  // romper esa promesa a toro pasado. Se quedan sin nombre, y la bandeja los
  // enseña contados. Ver `CorazonRecibido` en core/models.dart.
  //
  // El id del recibo sigue siendo ALEATORIO. Uno del tipo "{from}_{to}" haría
  // el remite legible desde la clave, y la clave la ve cualquiera que pueda
  // listar; así el remite es un campo más, sujeto a la regla de lectura.
  const recibo = await db.collection('heartHits').add({ toUser, fromUser, revealAt });
  await libro.set({ fromUser, toUser, hitId: recibo.id, revealAt });
  await snap.ref.update({ counted: true, revealAt }).catch(() => {});

  // El resumen del mes. Va DESPUÉS de todo lo anterior y no puede tumbarlo: un
  // contador de un extra no justifica reintentar el corazón entero. Y el
  // recibido se apunta en el mes de `revealAt`, no en el de ahora, para no
  // deshacer el retardo que hace anónimo al corazón (ver `resumen.js`).
  await resumenMes.corazon({ fromUser, toUser, revealAt }).catch((e) => console.log(`resumen corazón: ${e.message}`));
});

/**
 * Quitar el corazón. Si todavía no se ha revelado, el recibo desaparece sin
 * dejar rastro: el receptor nunca llegó a verlo.
 *
 * Si ya se reveló, NO se descuenta nada. Un contador que baja es un canal de
 * señales —dar y quitar el corazón haría parpadear el número del otro— y
 * además delataría el momento exacto. El recibo se queda donde está.
 */
exports.onHeartDeleted = onDocumentDeleted('hearts/{id}', async (event) => {
  const snap = event.data;
  if (!snap) return;
  const d = snap.data();
  const libro = db.doc(`heartLedger/${heartIdFor(d.fromUser, d.toUser)}`);
  const s = await libro.get();
  if (!s.exists) return;
  const l = s.data();
  if (l.revealAt && l.revealAt.toMillis() <= Date.now()) return; // ya revelado
  await db.doc(`heartHits/${l.hitId}`).delete().catch(() => {});
  await libro.delete().catch(() => {});
});

/**
 * ── LA EDAD, SELLADA EN EL TOKEN ────────────────────────────────────────────
 *
 * El ajuste "a qué franja de edad quiero salir" lo aplica el SERVIDOR, en la
 * regla de `list` de `users` (ver firestore.rules). Para eso la regla necesita
 * saber cuántos años tiene quien consulta, y no puede mirarlo en su ficha: en
 * una consulta de lista, un valor traído con `get()` no se puede comparar
 * contra `resource.data`. Lo único que la regla puede leer sin `get()` es el
 * TOKEN.
 *
 * Así que aquí se le sella a cada cuenta su edad como reclamación (`edad`).
 * Sellarla es cosa exclusiva del servidor: nadie puede escribirse la edad que
 * le convenga, que es justo lo que haría inútil el filtro.
 *
 * La edad se calcula de `birthDate`, que las reglas hacen INMUTABLE: no se
 * puede "cumplir años" editando la ficha.
 */
// La cuenta de los años vive en `mundos.js` (es de lo que sale el mundo de
// cada uno) y aquí se usa la misma: dos copias acabarían contando distinto.
const { edadDe } = mundos;

/**
 * Sella la edad Y EL MUNDO de quien llama (ver `mundos.sellarMundoDe`). La app
 * la pide UNA vez por sesión, y sólo cuando el token no trae sello, lo trae de
 * otro año (cumpliste ayer) o no trae mundo. Ver `Repo.edadDelToken`.
 *
 * Hasta el 11-nov-2026 a un menor de 18 no se le sellaba nada (moodi era sólo
 * para adultos). Ahora sí, de 14 en adelante: sin sello no hay mundo, y sin
 * mundo no se ve a nadie.
 *
 * Devuelve la edad y el mundo sellados para que el cliente sepa si merece la
 * pena refrescar el token; `null` si no se pudo (ficha sin fecha, sin ficha
 * todavía, o menos de 14 años).
 */
exports.sellarEdad = onCall(async (req) => {
  const uid = req.auth && req.auth.uid;
  if (!uid) throw new HttpsError('unauthenticated', 'Hace falta sesión.');
  const r = await mundos.sellarMundoDe(uid);
  return { edad: r.mundo ? r.edad : null, mundo: r.mundo };
});

/**
 * Al crear la ficha, el sello (edad y mundo, en la ficha y en el token) ya
 * queda puesto: así una cuenta nueva no estrena la app pidiendo nada.
 */
exports.onUsuarioCreado = onDocumentCreated('users/{uid}', async (event) => {
  const d = event.data;

  // ── Y EL SELLO DE QA, EN EL MOMENTO DE NACER ────────────────────────────
  //
  // Exactamente la misma red que la de arriba, para el mismo tipo de fallo.
  // `esQA` es lo que impide que una cuenta de barrido le salga al dueño en su
  // Home y en Cerca. Lo pone `qa/cuenta-qa.mjs` a las cuentas que crea él, pero
  // hay barridos que escriben la ficha directamente con el SDK de admin y se lo
  // saltan sin dar ningún error.
  //
  // Se sellaba a posteriori (`sellar-qa.js`, en el barrido cada 20 min) y eso
  // no llega: la base crece deprisa y en una medición había **251 cuentas sin
  // sellar a la vez**. Entre pasada y pasada, al dueño le siguen saliendo — que
  // es justo lo que se quería evitar. Sellar aquí lo hace instantáneo y cubre
  // todos los caminos, los de hoy y los de mañana.
  //
  // ── EL SEGURO, y es lo importante de este bloque ───────────────────────
  // Esto SÓLO puede correr en el emulador. `FUNCTIONS_EMULATOR` lo pone el
  // emulador de funciones y no existe en producción, así que en producción este
  // bloque no se ejecuta NUNCA. Sin ese seguro, esto marcaría como «cuenta de
  // pruebas» a cada persona que se diera de alta de verdad y la escondería de
  // toda la app: el fallo más caro imaginable, y de los silenciosos.
  //
  // Y dentro del emulador tampoco toca a las dos que no son de pruebas: la del
  // dueño y las de demostración. Es el mismo criterio que `sellar-qa.js`, que
  // sigue en el barrido como red para las fichas anteriores a esto.
  // ── FICHAS A MANO ALZADA (26-ago-2026) ──────────────────────────────────
  //
  // El dueño: *«quiero desde la base de datos poder añadir usuarios
  // manualmente»*. Hasta hoy no se podía **de verdad**, y el motivo es de los
  // silenciosos: crear el documento a mano en el emulador de Firestore lo deja
  // sin la mitad de los campos que sostienen algo, y encima el sello de QA de
  // aquí abajo lo esconde de todas las pantallas del dueño. Se creaba, no daba
  // ningún error, y no aparecía en ningún sitio.
  //
  // A partir de ahora basta con poner **`manual: true`** en el documento (o
  // que el id empiece por `manual_`). Con eso:
  //
  //  · se le rellenan solos TODOS los campos que la harían invisible — los de
  //    `docs/campos-de-la-ficha.md`, que es la lista que ya ha mordido cuatro
  //    veces—, sin pisar nunca lo que sí venga escrito;
  //  · y **no se sella como QA**, así que sale en Cerca, en el mapa y en el
  //    buscador como cualquiera.
  //
  // Con `name` sólo ya vale. Lo demás son valores de andar por casa: visible,
  // compartiendo posición, mayor de edad, y colocada donde esté el ancla —o
  // sea al lado del dueño, que es donde sirve para probar—.
  const aMano = d && (d.get('manual') === true || event.params.uid.startsWith('manual_'));
  if (aMano) {
    const falta = {};
    const pon = (k, v) => { if (d.get(k) == null) falta[k] = v; };
    const ahora = new Date();
    pon('name', 'Sin nombre');
    pon('bio', '');
    pon('city', '');
    pon('visibility', true);       // sin esto se cae de Cerca y del mapa
    pon('shareLocation', true);    // sin esto el radar la descarta
    pon('verMeEdadMin', 18);
    pon('verMeEdadMax', 120);
    pon('birthDate', new Date(ahora.getFullYear() - 28, 0, 1));
    pon('consentAt', ahora);       // sin esto el portero da la ficha por incompleta
    pon('createdAt', ahora);
    pon('lastOnline', ahora);
    pon('photoUrl', null);
    pon('blocked', []);
    for (const c of ['connections', 'moodsCount', 'aftersCount',
                     'seguidoresCount', 'seguidosCount', 'likesCount', 'heartsCount']) {
      pon(c, 0);
    }
    // La posición: la que traiga, y si no la del ancla. Sin `lat`/`lng` no se
    // la puede colocar en ningún sitio y no sale en el radar.
    if (d.get('lat') == null || d.get('lng') == null) {
      const ancla = await db.doc(`users/${process.env.MOODI_ANCLA_UID
        || 'demo_pau'}`).get().catch(() => null);
      falta.lat = ancla?.get('lat') ?? 41.3919;
      falta.lng = ancla?.get('lng') ?? 2.1650;
    }
    // Un mood vivo, o no aparece: sin mood del día no se ve a nadie ni se
    // aparece (regla de producto del dueño, 8-10/8).
    if (d.get('currentMood') == null) {
      falta.currentMood = 'fiesta';
      falta.moodUpdatedAt = ahora;
      falta.moodExpiresAt = new Date(ahora.getTime() + 8 * 3600 * 1000);
    }
    if (Object.keys(falta).length) {
      await d.ref.update(falta)
        .catch((e) => console.log(`ficha a mano ${event.params.uid}: ${e.message}`));
    }
    console.log(`ficha a mano completada: ${event.params.uid} (+${Object.keys(falta).length} campos)`);
  }

  // ── EL MUNDO, Y CON ÉL LA RED DE LA FRANJA DE EDAD ──────────────────────
  //
  // Va DESPUÉS de completar la ficha a mano, que es la que trae la fecha de
  // nacimiento cuando no venía: sin fecha no hay mundo.
  //
  // `sellarMundoDe` escribe `mundo` en la ficha (el cliente no puede), sella
  // `edad` y `mundo` en el token y, de paso, deja la franja de «quién me ve» en
  // su sitio. Eso último es la red de siempre: la app la escribe al darse de
  // alta y las reglas la exigen, pero los sembradores y los guiones de QA
  // escriben con el SDK de admin, que se salta las reglas, y una ficha sin la
  // franja no sale «sin filtrar»: se cae de Cerca para TODO el mundo, sin
  // ningún error que lo cuente. Ahora la franja depende del mundo: 14-17 clavada
  // para un menor, 18-120 para un adulto.
  const sello = await mundos.sellarMundoDe(event.params.uid)
    .catch((e) => { console.log(`sello de edad y mundo: ${e.message}`); return null; });

  // UN MENOR NACE CON EL PERFIL PRIVADO. La app ya lo escribe así en el alta y
  // las reglas lo exigen; esto cubre lo que llega por el SDK de admin. Sólo si
  // no viene dicho: es «privado por defecto», no «privado para siempre» — luego
  // lo cambia quien quiera desde Ajustes.
  if (d && sello && sello.mundo === 'menor' && d.get('profilePrivate') == null) {
    await d.ref.update({ profilePrivate: true })
      .catch((e) => console.log(`perfil privado de ${event.params.uid}: ${e.message}`));
  }

  if (process.env.FUNCTIONS_EMULATOR === 'true' && d && d.get('esQA') !== true && !aMano) {
    const uid = event.params.uid;
    const dueno = process.env.MOODI_ANCLA_UID || 'demo_pau';
    // Las personas de verdad que se dan de alta en la demo (1-oct-2026: se
    // sellaba a todo el mundo y quedaban escondidas). Las cuentas de QA tienen
    // TODAS correo de `@moodi.test`; un correo de verdad no se sella.
    const correo = await getAuth().getUser(uid).then((u) => u.email || '').catch(() => '');
    const real = correo && !/(@moodi\.test$|^[^@]+\+[^@]*@bemoodi\.com$)/i.test(correo);
    if (uid !== dueno && !uid.startsWith('demo_') && !real) {
      await d.ref.update({ esQA: true })
        .catch((e) => console.log(`sello de QA de ${uid}: ${e.message}`));
    }
  }
});

/** Mensaje nuevo ⇒ actualiza el chat (last*, unread) y avisa. */
/**
 * ── CONTADORES DE LA FICHA ──────────────────────────────────────────────────
 *
 * `seguidoresCount`, `seguidosCount` y `likesCount` en `users/{uid}`.
 *
 * POR QUÉ AQUÍ Y NO EN LA PANTALLA. Contar documentos cada vez que se abre un
 * perfil se paga en cada visita y crece con la cuenta: quien tiene 4.000
 * seguidores pagaría 4.000 lecturas por mirarse el perfil. Un contador que
 * mantiene el servidor con `increment` cuesta UNA escritura por relación, y
 * sólo cuando la relación cambia. Es el mismo trato que ya recibía
 * `heartsCount`.
 *
 * QUÉ CUENTA CADA UNO:
 *  · `seguidoresCount` / `seguidosCount` — sólo los seguimientos ACEPTADOS
 *    (`state === 'activo'`). Una solicitud pendiente a un perfil privado no es
 *    un seguidor todavía, y contarla haría que aceptar no cambiara el número.
 *    Por eso hay tres triggers y no dos: nacer activo, pasar de pendiente a
 *    activo (aceptar) y desaparecer.
 *  · `likesCount` — los "me gusta" de HISTORIAS recibidos
 *    (`fotos/{id}/megusta`), que llevan remite. **No** los corazones de
 *    persona: aquéllos son anónimos por diseño y su contador es privado
 *    (`heartHits`). Mezclarlos rompería la promesa del anonimato en un número
 *    público.
 *
 * LO QUE EL CLIENTE NO PUEDE HACER: escribirlos. Lo atan las reglas
 * (`firestore.rules`, `allow update` de `users`), igual que con `heartsCount`.
 *
 * Y si algo se descuadra (un trigger que no llegó a correr, datos anteriores a
 * todo esto), está `firebase/recontar-contadores.js`, que los recalcula
 * contando de verdad. Reconciliar, no adivinar.
 */
async function sumarContador(uid, campo, delta) {
  if (!uid || !delta) return;
  try {
    await db.doc(`users/${uid}`).update({ [campo]: FieldValue.increment(delta) });
  } catch (e) {
    // La ficha puede haber desaparecido: `deleteAccount` borra el documento y
    // los `follows` que le apuntaban caen detrás. Un contador de alguien que ya
    // no existe no es un problema que haya que reintentar.
    console.log(`contador ${campo} de ${uid}: ${e.message}`);
  }
}

/** Los dos lados de un seguimiento, en el mismo sentido. */
const sumarSeguimiento = (d, delta) => Promise.all([
  sumarContador(d.to, 'seguidoresCount', delta),
  sumarContador(d.from, 'seguidosCount', delta),
  // El resumen del mes SÓLO suma. Perder un seguidor no descuenta: un contador
  // de resumen que baja convierte el resumen en un marcador, y además dejaría
  // en falso el mes de enero si te dejan de seguir en marzo.
  delta > 0 ? resumenMes.seguidor(d.to).catch(() => {}) : null,
]);

/**
 * «X HA EMPEZADO A SEGUIRTE».
 *
 * No existía, y resulta que es lo que el dueño llevaba todo el día pidiendo sin
 * que nadie diera con ello: pedía ver «las solicitudes» en Avisos, la fila de
 * solicitudes estaba bien montada, y aun así no veía nada. El motivo es que su
 * perfil es PÚBLICO: con perfil público un seguimiento nace ya `activo`, así
 * que no hay ninguna solicitud que aprobar. Tiene 22 seguidores y 0 pendientes.
 * Lo que quería ver era esto.
 *
 * ── Cuándo NO se avisa ────────────────────────────────────────────────────
 *  · Cuando el seguimiento nace de ACEPTAR una solicitud (`pendiente` →
 *    `activo`, que es `onSeguirAceptado`): ahí ya hubo su aviso y contarlo dos
 *    veces es ruido.
 *  · Cuando alguien te deja de seguir y te vuelve a seguir AL RATO. El id es
 *    determinista, así que el aviso sería el mismo documento; lo que se evita
 *    aquí es que vuelva a marcarse sin leer y suba otra vez a lo alto de la
 *    bandeja. Si ya te lo dijimos hace menos de un día, no hace falta repetirlo:
 *    no ha pasado nada nuevo.
 *
 * ── Por qué uno por persona y NO se funden ────────────────────────────────
 * Mismo criterio que el resto: la clave lleva quién sigue a quién, así que la
 * misma persona repitiendo colapsa, pero cinco seguidores nuevos son cinco
 * personas y cinco filas. Fundirlos en «5 personas han empezado a seguirte»
 * escondería justo lo que se quiere saber: QUIÉN.
 */
const RECUERDO_SEGUIDOR_MS = 24 * 3600 * 1000;

async function avisaNuevoSeguidor(d) {
  const p = await prefs(d.to);
  // Se cuelga de la preferencia de «alguien quiere algo contigo», que es la que
  // ya gobierna las solicitudes de mood: para quien lo recibe esto es de la
  // misma familia. Cuando Ajustes tenga su propia casilla, se cambia aquí.
  if (p.onIncoming === false) return;
  if (await blockedBetween(d.from, d.to)) return;

  const id = `nuevoSeguidor_${d.to}_${d.from}`;
  const ya = await db.doc(`notifications/${id}`).get().catch(() => null);
  if (ya && ya.exists) {
    const cuando = ya.get('createdAt');
    const ms = cuando && typeof cuando.toMillis === 'function' ? cuando.toMillis() : 0;
    if (Date.now() - ms < RECUERDO_SEGUIDOR_MS) return;   // te lo dijimos hace nada
  }

  const a = await userOf(d.from);
  const quien = (a && a.name) || 'Alguien';
  await notify(d.to, {
    // `accepted` porque es lo que hay: `NotifKind` no tiene un valor para esto
    // todavía y la app cae a `message` con lo que no conoce, que sería peor
    // (un aviso de seguidor pintado como si fuera un chat). Lo que manda para
    // la frase es `tipo`. Cuando Avisos añada `NotifKind.seguidor`, aquí se
    // cambia una palabra.
    kind: 'accepted',
    fromUid: d.from,
    fromName: (a && a.name) || '',
    mood: (a && a.currentMood) || null,
    // SIN `chatId` a propósito: seguir a alguien no abre ninguna conversación,
    // y un aviso con chat que no existe es un toque que no lleva a ninguna
    // parte.
    tipo: 'nuevoSeguidor',
    nombre: quien,
    text: `${quien} ha empezado a seguirte`,
    cuantos: FieldValue.increment(1),
  }, id);
}

exports.onSeguirCreado = onDocumentCreated('follows/{id}', async (event) => {
  const d = event.data && event.data.data();
  if (!d || d.state !== 'activo') return; // pendiente aún no cuenta
  await sumarSeguimiento(d, 1);
  // Nace ya activo = perfil público = nadie ha tenido que aprobar nada. Éste es
  // el caso que se avisa.
  await avisaNuevoSeguidor(d).catch((e) => console.log(`aviso de seguidor: ${e.message}`));
});

/**
 * Aceptar una solicitud (pendiente → activo) es cuando el seguidor empieza a
 * contar. La regla de `update` de `follows` sólo deja ese cambio, pero esto se
 * escribe en los dos sentidos igualmente: un contador que sólo sabe sumar es un
 * contador que se descuadra a la primera.
 */
exports.onSeguirAceptado = onDocumentUpdated('follows/{id}', async (event) => {
  const antes = event.data && event.data.before.data();
  const despues = event.data && event.data.after.data();
  if (!antes || !despues) return;
  const eraActivo = antes.state === 'activo';
  const esActivo = despues.state === 'activo';
  if (eraActivo === esActivo) return;
  await sumarSeguimiento(despues, esActivo ? 1 : -1);
});

exports.onSeguirBorrado = onDocumentDeleted('follows/{id}', async (event) => {
  const d = event.data && event.data.data();
  if (!d || d.state !== 'activo') return; // una solicitud retirada nunca sumó
  await sumarSeguimiento(d, -1);
});

/** De quién es esa historia, o null si ya no existe. */
async function duenoDeFoto(fid) {
  const d = await db.doc(`fotos/${fid}`).get().catch(() => null);
  return d && d.exists ? d.get('userId') : null;
}

/**
 * ── POR QUÉ HAY UN CONTADOR EN LA PROPIA FOTO ──────────────────────────────
 *
 * El cliente contaba los «me gusta» con una AGREGACIÓN (`megusta.count()`), y
 * eso NO puede funcionar aquí: en un `count()` no hay documento ni id, así que
 * la regla de `fotos/{fid}/megusta` —que mira `l == uid()` y `resource.data`—
 * no tiene nada contra lo que evaluarse y contesta 403 («Null value error»).
 *
 * Y no se arregla abriendo la regla: Firestore **no distingue contar de
 * listar** (las dos cosas son `list`), así que permitir el recuento sería
 * permitir que cualquiera se lleve la LISTA de quién ha dado me gusta, que es
 * justo lo que esa regla existe para impedir («nadie más ve esa lista»).
 *
 * La salida es la de siempre para un dato agregado: lo lleva el servidor en un
 * campo. `meGustaCount` vive en el documento de la foto, que ya lo lee quien
 * puede ver la historia y nadie más. El cliente NO necesita cambios: su
 * `_meGustaDe` ya cae a este campo cuando la agregación no da nada
 * (`repo.dart`, `_contarMeGusta` lo busca por nombre).
 *
 * Ver `docs/seguridad.md` §18.
 */
async function sumarMeGustaDeFoto(fid, delta) {
  await db.doc(`fotos/${fid}`)
    .update({ meGustaCount: FieldValue.increment(delta) })
    .catch(() => {});   // la foto ya no está: no hay contador que mover
}

exports.onMeGustaCreado = onDocumentCreated('fotos/{fid}/megusta/{l}', async (event) => {
  await sumarContador(await duenoDeFoto(event.params.fid), 'likesCount', 1);
  await sumarMeGustaDeFoto(event.params.fid, 1);
});

/**
 * Ojo con el caso que parece el mismo y no lo es: si la historia YA NO EXISTE,
 * este borrado viene de la limpieza de `onFotoDeleted`, que ya ha descontado el
 * total de una vez. Restar otra vez aquí dejaría el contador en negativo. Por
 * eso no se resta cuando no hay dueño que consultar.
 */
exports.onMeGustaBorrado = onDocumentDeleted('fotos/{fid}/megusta/{l}', async (event) => {
  const dueno = await duenoDeFoto(event.params.fid);
  if (!dueno) return;   // la historia ya no está: `onFotoDeleted` ya descontó
  await sumarContador(dueno, 'likesCount', -1);
  await sumarMeGustaDeFoto(event.params.fid, -1);
});

exports.onMessageCreated = onDocumentCreated('chats/{chatId}/messages/{mId}', async (event) => {
  const snap = event.data;
  if (!snap) return;
  const msg = snap.data();
  // Los avisos de "modo cambiado" viven en el hilo pero no son mensajes: ni
  // cuentan como no leídos ni generan notificación. `setChatMode` ya mueve el
  // chat en la lista por su cuenta.
  if (msg.kind === 'system') return;

  const chatRef = db.doc(`chats/${event.params.chatId}`);
  const chat = (await chatRef.get()).data();
  if (!chat) return;

  const receiver = chat.users.find((u) => u !== msg.sender);
  if (await blockedBetween(msg.sender, receiver)) return;
  // Entre mundos no hay chat (las reglas tampoco dejan escribir en uno que
  // quedara de antes de cumplir 18): no se avisa ni se mueve nada.
  if (!(await mundos.mismoMundo(msg.sender, receiver))) return;

  // De un mensaje temporal NO se copia el texto al chat: si se guardara aquí
  // sobreviviría al borrado y se leería en la lista de chats para siempre.
  // Eso convertiría el modo temporal en mentira.
  const temporal = msg.mode === 'temporal';
  const esUnaVez = msg.unaVez === true;
  const esFoto = !!msg.fotoUrl;
  const esVoz = !!msg.audioUrl;
  // De una foto nunca se copia la URL: la vista previa dice QUÉ es, no la
  // enseña. Y de una de ver una vez, con más razón.
  // De una nota de voz tampoco se copia nada: no hay texto que copiar y la
  // vista previa sólo dice que la hay.
  const resumen = esUnaVez
    ? 'Foto de ver una vez'
    : esVoz
      ? 'Nota de voz'
      : esFoto
        ? 'Foto'
        : String(msg.text).slice(0, 120);

  // QUÉ es el último mensaje, en código. Es lo que traduce la lista de chats:
  // con 'voz' cada uno lee "Nota de voz" o "Voice note" según su idioma, en vez
  // del castellano que se quedaba grabado en `lastMessage`. En 'texto' no hay
  // nada que traducir —lo escribió una persona— y se pinta `lastMessage` tal
  // cual.
  const tipo = esUnaVez ? 'unaVez' : esVoz ? 'voz' : esFoto ? 'foto' : 'texto';

  await chatRef.update({
    lastMessage: temporal && !esUnaVez ? '' : resumen,
    // En un chat temporal la vista previa la monta la app entera por su cuenta
    // (no se guarda ni el texto), así que aquí no se sella tipo ninguno: sería
    // un dato que nadie mira y que contaría algo del mensaje borrado.
    lastKind: temporal && !esUnaVez ? null : tipo,
    lastSender: msg.sender,
    lastUpdate: now(),
    [`unread.${receiver}`]: FieldValue.increment(1),
  });

  const p = await prefs(receiver);
  if (p.onMessage === false) return;
  const sender = await userOf(msg.sender);
  const quien = (sender && sender.name) || 'Alguien';
  await notify(receiver, {
    kind: 'message',
    fromUid: msg.sender,
    fromName: (sender && sender.name) || '',
    mood: (sender && sender.currentMood) || null,
    chatId: event.params.chatId,
    // El código y el nombre, para que el aviso se lea en el idioma de quien lo
    // recibe. `nombre` va suelto porque la frase lo coloca en sitios distintos
    // según el idioma.
    tipo: esUnaVez ? 'mensajeUnaVez' : temporal ? 'mensajeTemporal' : esVoz ? 'mensajeVoz' : esFoto ? 'mensajeFoto' : 'mensajeTexto',
    nombre: quien,
    // Del temporal NO viaja el texto (ver abajo); del resto sí, recortado, que
    // es lo que enseña la vista previa del aviso.
    extracto: esUnaVez || temporal || esVoz || esFoto ? '' : String(msg.text).slice(0, 60),
    // Por lo mismo: el aviso de un temporal no puede llevar el texto dentro.
    // El de una foto tampoco lleva la foto — dice que la hay y ya.
    text: esUnaVez
      ? `${quien} te ha enviado una foto de ver una vez`
      : temporal
        ? `${quien} te ha enviado un mensaje temporal`
        : esVoz
          ? `${quien} te ha enviado una nota de voz`
          : esFoto
            ? `${quien} te ha enviado una foto`
            : `${quien}: ${String(msg.text).slice(0, 60)}`,
    // Cuántos van sin leer de esta conversación. `increment` sobre el mismo
    // documento: el primero lo deja en 1 y cada uno siguiente suma. `onChatRead`
    // borra el aviso entero, así que la cuenta vuelve a empezar sola.
    cuantos: FieldValue.increment(1),
  }, avisoDeChat(receiver, event.params.chatId));
});

/**
 * El fichero de una foto de chat lo borra SIEMPRE el servidor, venga el borrado
 * de donde venga: la purga del modo temporal, el bloqueo, el borrado de cuenta
 * o la caducidad de una de ver una vez. Es el mismo reparto que `onFotoDeleted`
 * hace con el perfil y las historias, y por la misma razón: sin esto quedarían
 * ficheros huérfanos, accesibles por su URL con token para quien la tuviera.
 */
exports.onMessageDeleted = onDocumentDeleted('chats/{chatId}/messages/{mId}', async (event) => {
  const snap = event.data;
  if (!snap) return;
  // Un VÍDEO son DOS ficheros —la portada en `fotoPath` y el vídeo en
  // `videoPath`— y hay que llevarse los dos. Borrar sólo la portada dejaría el
  // vídeo huérfano en el bucket y, peor, accesible por su URL con token para
  // quien la tuviera guardada: exactamente el agujero que este trigger existe
  // para cerrar.
  // Y la NOTA DE VOZ es un tercer fichero que cuelga del mismo mensaje: si se
  // quedara, seguiría siendo escuchable por su URL con token para quien la
  // tuviera guardada, que es justo el agujero que este trigger cierra.
  await borrarFicheros(
    [snap.data().fotoPath, snap.data().videoPath, snap.data().audioPath],
    'fichero del chat',
  );
});

/**
 * Cambia el modo de la conversación (fijo | temporal).
 *
 * Es una callable y no una escritura del cliente porque de este campo depende
 * que un mensaje se borre: si el cliente pudiera escribirlo, podría poner el
 * chat en "fijo" un instante, mandar, y quedarse copia de lo que la otra
 * persona creía temporal. Las reglas se lo prohíben; aquí se comprueba que
 * quien llama es de la conversación y se deja constancia en el hilo, que es
 * como lo cuenta Instagram: las dos personas ven el cambio por escrito.
 */
exports.setChatMode = onCall(async (req) => {
  const uid = req.auth && req.auth.uid;
  if (!uid) throw new HttpsError('unauthenticated', 'Necesitas iniciar sesión.');

  const chatId = req.data && req.data.chatId;
  const mode = req.data && req.data.mode;
  if (!chatId) throw new HttpsError('invalid-argument', 'Falta la conversación.');
  if (mode !== 'fijo' && mode !== 'temporal') throw new HttpsError('invalid-argument', 'Modo inválido.');

  const ref = db.doc(`chats/${chatId}`);
  const snap = await ref.get();
  if (!snap.exists) throw new HttpsError('not-found', 'La conversación no existe.');
  const chat = snap.data();
  if (!(chat.users || []).includes(uid)) throw new HttpsError('permission-denied', 'No eres de esta conversación.');

  if ((chat.mode || 'fijo') === mode) return { ok: true, mode };

  const yo = await userOf(uid);
  const quien = (yo && yo.name) || 'Alguien';
  const texto =
    mode === 'temporal'
      ? `${quien} ha activado el modo temporal. Lo que escribáis desaparece en cuanto la otra persona lo lee.`
      : `${quien} ha vuelto al modo fijo. Los mensajes nuevos se quedan en la conversación.`;

  // El aviso se guarda como mensaje fijo: es el registro del cambio y no debe
  // desaparecer con la purga aunque el chat esté en temporal.
  //
  // Y se guarda con CÓDIGO (`evento` + `actor`), no sólo con la frase: este
  // documento lo leen los dos lados de la conversación, que pueden tener
  // idiomas distintos, y encima se queda en el hilo para siempre. Con el código,
  // cada uno lo lee en el suyo. El `text` en castellano sigue ahí para los
  // clientes viejos y para los avisos que ya estaban escritos.
  await ref.collection('messages').add({
    sender: 'system',
    kind: 'system',
    evento: mode === 'temporal' ? 'modoTemporal' : 'modoFijo',
    actor: quien,
    text: texto,
    mode: 'fijo',
    read: true,
    createdAt: now(),
  });

  await ref.update({ mode, modeSetBy: uid, modeSetAt: now(), lastUpdate: now() });
  return { ok: true, mode };
});

/**
 * "Visto ⇒ desaparece".
 *
 * El cliente sólo puede tocar `opened` y su propio `unread` (las reglas no le
 * dejan más), así que poner su contador a cero al abrir la conversación es la
 * señal de que ha VISTO los mensajes del otro. Aquí, en el servidor, se marcan
 * como leídos los fijos y se BORRAN los temporales. No es un "ocultar" del
 * cliente: el documento deja de existir para los dos.
 */
exports.onChatRead = onDocumentUpdated('chats/{chatId}', async (event) => {
  const before = event.data.before.data();
  const after = event.data.after.data();
  if (!before || !after) return;

  const users = after.users || [];
  const antes = before.unread || {};
  const ahora = after.unread || {};
  // Quién ha pasado de tener pendientes a no tener: ése acaba de leer.
  const lector = users.find((u) => (antes[u] || 0) > 0 && (ahora[u] || 0) === 0);
  if (!lector) return;

  // El aviso de esta conversación ya no tiene nada que decir: se acaba de leer.
  // Se borra ANTES de mirar los mensajes y fuera del `if` de abajo, porque hay
  // que quitarlo aunque no quede ningún mensaje pendiente que marcar (pasa
  // cuando la app marca leído por su cuenta antes de que llegue este disparo).
  await db.doc(`notifications/${avisoDeChat(lector, event.params.chatId)}`).delete().catch(() => {});

  const chatRef = event.data.after.ref;
  const pendientes = await chatRef.collection('messages').where('read', '==', false).get();
  if (pendientes.empty) return;

  const batch = db.batch();
  let borrados = 0;
  pendientes.forEach((m) => {
    const d = m.data();
    if (d.kind === 'system') return;
    if (d.sender === lector) return; // los suyos no se "ven" a sí mismos
    // Una foto de VER UNA VEZ que todavía nadie ha abierto NO se la lleva la
    // purga del modo temporal. Si se fuera aquí, el sobre desaparecería por el
    // simple hecho de entrar en la conversación y la foto no se vería nunca:
    // sería una sorpresa, y de las malas. Espera a que la abran —y entonces se
    // va entera, con rastro y todo— o a que caduque a las 24 h.
    if (d.unaVez === true && !d.abiertaAt) {
      batch.update(m.ref, { read: true });
      return;
    }
    if (d.mode === 'temporal') {
      batch.delete(m.ref);
      borrados += 1;
    } else {
      batch.update(m.ref, { read: true });
    }
  });
  await batch.commit();

  // Si se ha borrado algo, el chat no puede seguir anunciando que hay un
  // último mensaje que ya no existe. Esta segunda escritura no se re-dispara:
  // el `unread` del lector ya venía a cero.
  if (borrados > 0) await chatRef.update({ lastSender: null, lastMessage: '' });
});

/**
 * Red de seguridad del modo temporal: un mensaje que la otra persona no llega
 * a abrir nunca no puede quedarse ahí para siempre — dejaría de ser temporal.
 * A las 24 h se va igual. (En el emulador no corre: no hay pub/sub.)
 */
exports.purgeEphemeralMessages = onSchedule('every 15 minutes', async () => {
  const limite = Timestamp.fromMillis(Date.now() - 24 * 60 * 60 * 1000);
  const q = await db
    .collectionGroup('messages')
    .where('mode', '==', 'temporal')
    .where('createdAt', '<=', limite)
    .limit(500)
    .get();
  if (q.empty) return;
  const batch = db.batch();
  q.forEach((d) => batch.delete(d.ref));
  await batch.commit();
});

/** Caducidad: 8 h o al amanecer. Fuente de verdad en servidor. */
exports.expireMoods = onSchedule('every 15 minutes', async () => {
  const q = await db.collection('users').where('moodExpiresAt', '<=', Timestamp.now()).get();
  if (q.empty) return;
  const batch = db.batch();
  for (const doc of q.docs) {
    const d = doc.data();
    if (!d.currentMood) continue;
    batch.update(doc.ref, { currentMood: null, moodExpiresAt: null });
    const p = await prefs(doc.id);
    if (p.onExpiring) {
      // El mood viaja como CLAVE (`mood`), no dentro de la frase: la app ya
      // sabe traducir el nombre de cada mood y así el aviso se lee entero en el
      // idioma de quien lo recibe.
      // Este no habla de nadie: habla de TI. La clave es solo el usuario, asi
      // que el aviso de «tu mood ha caducado» es siempre el mismo documento y
      // se reescribe con el ultimo. Guardar el historial de cada caducidad no
      // le sirve a nadie: lo unico que importa es que ahora mismo no llevas.
      await notify(doc.id, { kind: 'expired', tipo: 'moodCaducado', mood: d.currentMood, text: `Tu mood ${d.currentMood} ha caducado` }, `moodCaducado_${doc.id}`);
    }
  }
  await batch.commit();
});

/**
 * Bloquear: bidireccional. Anula solicitudes pendientes, retira los corazones
 * de los dos lados y borra la conversación.
 */
exports.blockUser = onCall(async (req) => {
  const uid = req.auth && req.auth.uid;
  if (!uid) throw new HttpsError('unauthenticated', 'Necesitas iniciar sesión.');
  const target = req.data.uid;
  if (!target || target === uid) throw new HttpsError('invalid-argument', 'uid inválido.');

  await db.doc(`users/${uid}`).update({ blocked: FieldValue.arrayUnion(target) });

  // Los borrados de `hearts` disparan onHeartDeleted. Los recibos ya revelados
  // se quedan: retirarlos le bajaría el contador al otro justo al bloquear, y
  // eso es contarle algo.
  await Promise.all([
    db.doc(`likes/${uid}_${target}`).delete().catch(() => {}),
    db.doc(`likes/${target}_${uid}`).delete().catch(() => {}),
    db.doc(`hearts/${heartIdFor(uid, target)}`).delete().catch(() => {}),
    db.doc(`hearts/${heartIdFor(target, uid)}`).delete().catch(() => {}),
  ]);

  const chatId = chatIdFor(uid, target);
  const msgs = await db.collection(`chats/${chatId}/messages`).get();
  const batch = db.batch();
  msgs.forEach((m) => batch.delete(m.ref));
  batch.delete(db.doc(`chats/${chatId}`));
  await batch.commit();

  return { ok: true };
});

exports.unblockUser = onCall(async (req) => {
  const uid = req.auth && req.auth.uid;
  if (!uid) throw new HttpsError('unauthenticated', 'Necesitas iniciar sesión.');
  await db.doc(`users/${uid}`).update({ blocked: FieldValue.arrayRemove(req.data.uid) });
  return { ok: true };
});

/**
 * Beta: recoloca a la gente de prueba alrededor de quien acaba de entrar, para
 * que Cerca tenga a alguien desde el primer minuto. Sólo toca docs `demo:true`.
 * Además deja una solicitud de mood sin responder, unos cuantos corazones
 * recibidos y una conversación ya empezada, de forma que se puedan recorrer
 * los dos caminos del embudo y el contador no salga a cero.
 */
exports.syncDemoNeighbours = onCall(async (req) => {
  const uid = req.auth && req.auth.uid;
  if (!uid) throw new HttpsError('unauthenticated', 'Necesitas iniciar sesión.');
  const lat = Number(req.data.lat);
  const lng = Number(req.data.lng);
  if (!isFinite(lat) || !isFinite(lng)) throw new HttpsError('invalid-argument', 'Coordenadas inválidas.');

  // Los vecinos de la demo son fichas de ADULTOS (y les dejan solicitudes,
  // corazones y una conversación). A un menor —o a quien no tenga mundo— no se
  // le acerca ninguno: sería el cruce de mundos servido por el propio servidor.
  if (mundos.mundoDeFicha(await userOf(uid)) !== 'adulto') return { moved: 0 };

  const mLat = 1 / 111320;
  const mLng = 1 / (111320 * Math.cos((lat * Math.PI) / 180));

  const demo = await db.collection('users').where('demo', '==', true).get();
  if (demo.empty) return { moved: 0 };

  // LA TIRA DE QA NO ES GENTE DE LA DEMO. `qa/sembrar-tira.js` siembra cuarenta
  // cuentas `demo_qatira_NN` para probar listas largas, y llevan `demo: true`
  // como las demás. Por ese campo entraban aquí en el saco de "los de cerca" y
  // se plantaban dentro de los 500 m de quien abriera la app: cuarenta
  // desconocidos llamados "Tira 01" tapando a las 36 personas que la demo sí
  // quiere enseñar, y en la lista de Cerca todas con el mismo mood.
  //
  // El criterio bueno es el ID, no el campo: es la misma lección de las 68
  // cuentas de QA que se colaban por llevar `demo: true`. Mismo reparto que en
  // `firebase/mover-demo.js`, para que la foto sea idéntica se recoloque desde
  // la app o desde fuera.
  const ES_TIRA_QA = /^demo_qatira_/;
  const huecoTira = (i) => [2000 + (i % 9) * 250, (i * 47) % 360];

  // Los de LEJOS van aparte: se colocan en la franja anónima (500 m - 2 km) y
  // en tres grupos apretados, porque la vista amplia se calla las zonas de
  // menos de tres personas. Si se repartieran en círculo como los de cerca, no
  // se vería ni una sola zona.
  const LEJOS = [
    [700, 25], [740, 30], [780, 35], [820, 40],
    [1300, 205], [1350, 210], [1420, 215], [1480, 220],
    [1600, 295], [1680, 300], [1740, 305], [1800, 310],
  ];

  const batch = db.batch();
  let iCerca = 0;
  let iLejos = 0;
  let iTira = 0;
  demo.docs.forEach((doc) => {
    let meters;
    let bearing;
    if (ES_TIRA_QA.test(doc.id)) {
      const [m, b] = huecoTira(iTira++);
      meters = m;
      bearing = b * (Math.PI / 180);
    } else if ((doc.data() || {}).lejos === true) {
      // El hueco sale del PROPIO id (`demo_l7` -> 7) y no del orden en que
      // Firestore devuelva los documentos: así cada uno cae siempre donde lo
      // pensó la siembra y los grupos de mood no se barajan en cada llamada.
      const n = /^demo_l(\d+)$/.exec(doc.id);
      const slot = n ? (Number(n[1]) - 1) : iLejos;
      iLejos++;
      const [m, b] = LEJOS[((slot % LEJOS.length) + LEJOS.length) % LEJOS.length];
      meters = m;
      bearing = b * (Math.PI / 180);
    } else {
      // Reparto estable por los tres anillos (<50, <200, <500) y en círculo.
      // Uno de cada tres en cada tramo: si todos cayeran en el mismo, Cerca
      // enseñaría catorce filas con la misma distancia.
      const i = iCerca++;
      // Repartidos por todo el radio y no en tres montones: si todos caen
      // en las mismas tres distancias, la lista enseña la misma etiqueta
      // una y otra vez y parece rota.
      meters = 18 + ((i * 97) % 47) * 10 + (i % 4) * 7;
      bearing = ((i * 137) % 360) * (Math.PI / 180);
    }
    batch.update(doc.ref, {
      lat: lat + meters * Math.cos(bearing) * mLat,
      lng: lng + meters * Math.sin(bearing) * mLng,
      lastOnline: now(),
    });
  });
  await batch.commit();

  // A partir de aquí va el GUION de la demo (una solicitud entrante, tres
  // corazones y una conversación abierta), y sólo se siembra si quien llama
  // TIENE MOOD VIVO. Sin mood no ves a nadie y no apareces: recibir de gente
  // que no puedes ver contradecía la regla en la pantalla de al lado. Colocar a
  // los vecinos (arriba) sí se hace siempre: eso no te manda nada, y sin mood
  // no los ves igualmente.
  const yo = await userOf(uid);
  const caduca = yo && yo.moodExpiresAt && typeof yo.moodExpiresAt.toMillis === 'function'
    ? yo.moodExpiresAt.toMillis()
    : 0;
  const conMood = !!(yo && yo.currentMood && caduca > Date.now());
  if (!conMood) return { moved: demo.size, guion: false };

  // Una solicitud de mood entrante (Alex) — para el sheet S31.
  const alex = 'demo_alex';
  const incomingId = `${alex}_${uid}`;
  if (!(await db.doc(`likes/${incomingId}`).get()).exists) {
    const a = await userOf(alex);
    if (a) {
      await db.doc(`likes/${incomingId}`).set({
        fromUser: alex,
        toUser: uid,
        status: 'pending',
        createdAt: now(),
        fromName: a.name,
        fromMood: a.currentMood || null,
      });
      await notify(uid, {
        kind: 'incoming',
        fromUid: alex,
        fromName: a.name,
        mood: a.currentMood || null,
        tipo: 'moodRecibido',
        nombre: a.name,
        text: `${a.name} te ha enviado una solicitud de mood`,
        cuantos: FieldValue.increment(1),
      }, avisoDePersona(uid, 'moodRecibido', alex));
    }
  }

  // Aquí se sembraban tres corazones recibidos "para que la cabecera no salga
  // a cero". Se quitaron el 10-ago-2026 (QA #12): nacían solos, siempre tres,
  // en una cuenta recién creada que todavía es invisible para todo el mundo,
  // así que la app estaba afirmando algo falso justo en la pantalla cuya única
  // promesa es "alguien te ha enviado un corazón, y no sabrás quién". Un
  // contador regalado no luce la métrica: la desacredita.
  //
  // El cero no queda desnudo: S12 ya tiene su estado vacío escrito y traducido
  // (`heartsEmptyTitle` / `heartsEmptyBody`), que hasta ahora no se veía nunca.
  // Y para enseñar el contador con datos está el camino de verdad, que es el
  // del guion de la demo: segunda ventana, segunda cuenta, corazón enviado.
  //
  // La otra salida era dejarlos y que S12 dijera "son de ejemplo". Se descartó:
  // obliga a marcar el corazón como falso en la base y a explicarlo en pantalla
  // en cinco idiomas, y el resultado sigue siendo un contador que no cuenta
  // nada. Menos código y más honesto así.

  // Una conversación ya aceptada (Laura) con el hilo del diseño.
  const laura = 'demo_laura';
  const chatId = chatIdFor(uid, laura);
  if (!(await db.doc(`chats/${chatId}`).get()).exists) {
    await createChat(uid, laura);
    const msgs = db.collection(`chats/${chatId}/messages`);
    const base = Date.now() - 9 * 60000;
    await msgs.add({ sender: laura, text: '¡Hola! 👋', createdAt: Timestamp.fromMillis(base), read: true });
    await msgs.add({ sender: uid, text: '¿Qué tal va la noche? 🎉', createdAt: Timestamp.fromMillis(base + 120000), read: true });
    await msgs.add({ sender: laura, text: 'Genial, en Sutton con amigos 😄 ¿Dónde estáis?', createdAt: Timestamp.fromMillis(base + 300000), read: false });
    await db.doc(`likes/${laura}_${uid}`).set({ fromUser: laura, toUser: uid, status: 'accepted', createdAt: now(), resolvedAt: now() });
    await db.doc(`likes/${uid}_${laura}`).set({ fromUser: uid, toUser: laura, status: 'accepted', createdAt: now(), resolvedAt: now() });
  }

  return { moved: demo.size, guion: true };
});

/**
 * Borrado real (GDPR): perfil, moods, solicitudes, corazones, chats,
 * mensajes y cuenta Auth.
 */
exports.deleteAccount = onCall(async (req) => {
  const uid = req.auth && req.auth.uid;
  if (!uid) throw new HttpsError('unauthenticated', 'Necesitas iniciar sesión.');

  const chats = await db.collection('chats').where('users', 'array-contains', uid).get();
  for (const c of chats.docs) {
    const msgs = await c.ref.collection('messages').get();
    const b = db.batch();
    msgs.forEach((m) => b.delete(m.ref));
    b.delete(c.ref);
    await b.commit();
  }

  for (const field of ['fromUser', 'toUser']) {
    const q = await db.collection('likes').where(field, '==', uid).get();
    const b = db.batch();
    q.forEach((d) => b.delete(d.ref));
    await b.commit();
  }

  // Los corazones, uno a uno y no en lote: cada borrado tiene que disparar
  // onHeartDeleted, que es quien retira los recibos que aún no se han revelado.
  for (const field of ['fromUser', 'toUser']) {
    const q = await db.collection('hearts').where(field, '==', uid).get();
    for (const d of q.docs) await d.ref.delete();
  }

  // El libro sí se va entero: es lo único que ata a esta persona con recibos
  // ajenos. Los recibos que recibió se borran; los que causó se quedan (no
  // llevan su nombre y son el contador de otro).
  for (const field of ['fromUser', 'toUser']) {
    const q = await db.collection('heartLedger').where(field, '==', uid).get();
    const b = db.batch();
    q.forEach((d) => b.delete(d.ref));
    await b.commit();
  }
  {
    const q = await db.collection('heartHits').where('toUser', '==', uid).get();
    const b = db.batch();
    q.forEach((d) => b.delete(d.ref));
    await b.commit();
  }

  // Los seguimientos, uno a uno y no en lote, por lo mismo que los corazones:
  // cada borrado tiene que disparar `onSeguirBorrado`, que es quien baja el
  // contador de la otra persona. Antes no se borraban: quedaban `follows`
  // apuntando a una cuenta que ya no existe.
  for (const field of ['from', 'to']) {
    const q = await db.collection('follows').where(field, '==', uid).get();
    for (const d of q.docs) await d.ref.delete();
  }

  for (const [coll, field] of [['moods', 'userId'], ['notifications', 'toUser'], ['fotos', 'userId']]) {
    const q = await db.collection(coll).where(field, '==', uid).get();
    const b = db.batch();
    q.forEach((d) => b.delete(d.ref));
    await b.commit();
  }

  // Los avisos que ESTA persona generó a OTROS («te ha mandado su mood», «te
  // sigue», «te ha escrito»…). Sin esto, a los demás les seguían saliendo avisos
  // con el nombre de una cuenta que ya no existe y que llevan a una ficha vacía
  // (cazado el 11-nov-2026 probando el borrado de cuenta en iOS).
  await borraPorTandas(db.collection('notifications').where('fromUid', '==', uid));

  // ── EL HISTÓRICO DE POSICIONES ──────────────────────────────────────────
  //
  // La política de privacidad que se firma en el alta dice, en los cinco
  // idiomas: «cuando borras tu cuenta, tu perfil, tus fotos, tus moods, tus
  // conexiones, tus conversaciones y tu historial de posiciones se borran de
  // verdad». Hasta hoy esto NO tocaba `positions`, así que la frase era falsa:
  // el rastro más delicado que guarda la app era justo el que se quedaba.
  //
  // De 500 en 500 porque una cuenta con meses de uso tiene miles de apuntes y
  // un `batch` no admite más de 500 escrituras.
  await borraPorTandas(db.collection('positions').where('userId', '==', uid));

  // El registro de moods inventados. Es de la misma clase que `moods/` —que ya
  // se borra unas líneas más arriba— y por el mismo motivo: son cosas que hizo
  // esta persona. Que sirvan para ordenar un catálogo no las convierte en
  // nuestras.
  await borraPorTandas(db.collection('moodsPropios').where('userId', '==', uid));

  // Las etiquetas, por los DOS lados. Hay un disparador que ya lo hace al
  // borrarse `users/{uid}` (`onUsuarioBorradoEtiquetas`), y aun así se hace
  // aquí: los disparadores son al-menos-una-vez y de mejor esfuerzo, y esto es
  // una promesa escrita en un documento legal. Borrar dos veces no cuesta nada;
  // no borrar ninguna sí.
  for (const campo of ['autor', 'etiquetado']) {
    const q = await db.collection('etiquetas').where(campo, '==', uid).get().catch(() => null);
    // Una a una y no en lote: cada borrado dispara `onEtiquetaBorrada`.
    if (q) for (const d of q.docs) await d.ref.delete().catch(() => {});
  }

  await db.recursiveDelete(db.doc(`users/${uid}`));
  await getAuth().deleteUser(uid).catch(() => {});

  return { ok: true };
});

/** Borra todo lo que devuelva una consulta, en tandas de 500 (el tope de un
 * `batch`). Devuelve cuántos ha borrado. */
async function borraPorTandas(consulta, tope = 50000) {
  let total = 0;
  for (;;) {
    const q = await consulta.limit(500).get();
    if (q.empty) return total;
    const b = db.batch();
    q.forEach((d) => b.delete(d.ref));
    await b.commit();
    total += q.size;
    if (total >= tope) return total;
  }
}

/**
 * ── LOS 30 DÍAS DEL HISTÓRICO DE POSICIONES ────────────────────────────────
 *
 * La política de privacidad promete, en los cinco idiomas, que «el historial de
 * posiciones se conserva 30 días como máximo y después se elimina». Esa purga
 * NO EXISTÍA: `positions` sólo crecía, y hoy es la colección con el dato más
 * delicado de la app —dónde ha estado cada persona, minuto a minuto—.
 *
 * Nadie lee `positions`: las reglas lo cierran a todo el mundo, incluido su
 * dueño (`allow read: if false`), y ninguna función lo consulta. O sea que
 * hasta ahora era un archivo de rastros que no servía para nada y no se
 * borraba nunca. Lo que sigue lo borra.
 *
 * ── La trampa de siempre, y por eso hay DOS pasadas ───────────────────────
 * La primera pasada es `where('at', '<=', hace 30 días)`. Firestore descarta
 * en una desigualdad los documentos QUE NO TIENEN EL CAMPO, sin dar ningún
 * error: un apunte sin `at` no saldría nunca de esa consulta y sería inmortal.
 * Y las reglas de `positions` dejan crear con la forma que sea mientras el
 * `userId` sea el tuyo, así que fabricar apuntes sin fecha está al alcance de
 * cualquiera.
 *
 * La segunda pasada recorre un trozo acotado de la colección y se lleva los que
 * no tienen `at`. Un apunte de posición sin fecha no vale para nada —no se
 * puede ni saber si ha caducado—, así que se va entero.
 */
const POSICIONES_DIAS = 30;
/** Tope por vuelta, para que una purga atrasada no se coma el presupuesto de
 * escrituras de golpe. Si se llega, se dice en el registro y la vuelta
 * siguiente sigue por donde iba. */
const POSICIONES_POR_VUELTA = 20000;
/** Cuántos apuntes se miran por vuelta buscando los que no llevan fecha. */
const POSICIONES_SIN_FECHA_MIRADAS = 2000;

exports.purgarPosiciones = onSchedule('every 24 hours', async () => {
  const limite = Timestamp.fromMillis(Date.now() - POSICIONES_DIAS * 24 * 3600 * 1000);
  const viejas = await borraPorTandas(
    db.collection('positions').where('at', '<=', limite),
    POSICIONES_POR_VUELTA,
  );

  // Segunda pasada: los que no llevan `at` y por tanto no salen de la consulta
  // de arriba. Acotada; como se los lleva, converge en unas cuantas vueltas.
  let sinFecha = 0;
  const mirados = await db.collection('positions').limit(POSICIONES_SIN_FECHA_MIRADAS).get();
  const b = db.batch();
  let enTanda = 0;
  for (const d of mirados.docs) {
    if (d.get('at')) continue;
    b.delete(d.ref);
    sinFecha += 1;
    enTanda += 1;
    if (enTanda >= 500) break;
  }
  if (sinFecha) await b.commit();

  console.log(
    `purga de posiciones: ${viejas} de más de ${POSICIONES_DIAS} días · ${sinFecha} sin fecha`
    + (viejas >= POSICIONES_POR_VUELTA ? ' · TOPE ALCANZADO, sigue en la vuelta siguiente' : ''),
  );
});

/**
 * ── FOTOS DE VER UNA VEZ ────────────────────────────────────────────────────
 *
 * Cómo conviven con el modo temporal del chat, que es la pregunta que hay que
 * tener contestada antes de leer nada:
 *
 *  · el MODO (fijo | temporal) es de la CONVERSACIÓN y manda sobre el texto y
 *    sobre las fotos normales;
 *  · "ver una vez" es de la FOTO, se elige al enviarla y es SIEMPRE más
 *    estricto que el modo: se abre una vez, y al abrirla se borra el fichero y
 *    los bytes en el servidor, esté el chat como esté;
 *  · en un chat FIJO queda el rastro ("foto de ver una vez · abierta");
 *  · en un chat TEMPORAL no queda ni el rastro, porque en un chat temporal no
 *    queda nada de nada: el mensaje se borra entero al abrirse. No es una
 *    excepción, es la misma promesa;
 *  · una foto NORMAL en un chat temporal se comporta como el texto de ese chat:
 *    desaparece —documento y fichero— cuando el otro lee el hilo;
 *  · cambiar el modo del chat NO cambia lo ya enviado: cada mensaje va sellado.
 *
 * Y el reparto de confianza: el mensaje de ver una vez lo escribe el SERVIDOR
 * (las reglas no dejan al cliente poner `unaVez`), el fichero vive en una
 * carpeta de Storage cerrada a todos los clientes, y los bytes sólo salen por
 * `abrirFotoUnaVez`, que comprueba y borra en la misma llamada.
 */
const UNAVEZ_MS = 24 * 60 * 60 * 1000;
const UNAVEZ_MAX_BYTES = 4 * 1024 * 1024;
const TIPOS_FOTO = ['image/jpeg', 'image/jpg', 'image/png', 'image/webp'];
const extDeTipo = (t) => (t === 'image/png' ? 'png' : t === 'image/webp' ? 'webp' : 'jpg');

/** Devuelve el chat comprobando que quien llama es de la conversación. */
async function chatDe(uid, chatId) {
  if (!chatId) throw new HttpsError('invalid-argument', 'Falta la conversación.');
  const ref = db.doc(`chats/${chatId}`);
  const snap = await ref.get();
  if (!snap.exists) throw new HttpsError('not-found', 'La conversación no existe.');
  const chat = snap.data();
  if (!(chat.users || []).includes(uid)) throw new HttpsError('permission-denied', 'No eres de esta conversación.');
  // Una conversación que quedara de antes de cumplir 18 con alguien del otro
  // mundo ya no sirve para nada (ver `mundos.cortarPuentes`, que además la
  // borra): ni mandar ni abrir fotos de ver una vez por ella.
  const otro = (chat.users || []).find((u) => u !== uid);
  if (!(await mundos.mismoMundo(uid, otro))) throw new HttpsError('permission-denied', 'Esta conversación ya no está disponible.');
  return { ref, chat };
}

/**
 * Enviar una foto de ver una vez.
 *
 * Los bytes suben AQUÍ y no a Storage desde el móvil. Cuesta un viaje más y se
 * hace igual, porque es lo que permite que la carpeta `unavez/` esté cerrada
 * para todos los clientes: si subiera el móvil, la respuesta de Storage le
 * daría el `downloadToken` del fichero, y ese token se salta las reglas (así
 * funciona Firebase, y así se comportó el emulador al probarlo). Con el token
 * en la mano, quien la manda podría volver a mirarla siempre que quisiera, que
 * es justo lo que esta función promete que no pasa.
 */
exports.enviarFotoUnaVez = onCall(async (req) => {
  const uid = req.auth && req.auth.uid;
  if (!uid) throw new HttpsError('unauthenticated', 'Necesitas iniciar sesión.');

  const { chatId, contentType, bytes } = req.data || {};
  if (typeof bytes !== 'string' || !bytes) throw new HttpsError('invalid-argument', 'Falta la foto.');
  if (!TIPOS_FOTO.includes(contentType)) throw new HttpsError('invalid-argument', 'Eso no es una foto.');
  const buf = Buffer.from(bytes, 'base64');
  if (!buf.length || buf.length > UNAVEZ_MAX_BYTES) throw new HttpsError('invalid-argument', 'La foto pesa demasiado.');

  const { ref, chat } = await chatDe(uid, chatId);
  const otro = (chat.users || []).find((u) => u !== uid);
  if (await blockedBetween(uid, otro)) throw new HttpsError('permission-denied', 'No se puede enviar.');

  const msgRef = ref.collection('messages').doc();
  const path = `unavez/${chatId}/${msgRef.id}.${extDeTipo(contentType)}`;
  await getStorage().bucket(BUCKET).file(path).save(buf, { contentType, resumable: false });

  try {
    await msgRef.set({
      sender: uid,
      text: '',
      createdAt: now(),
      read: false,
      // Se sella con el modo del chat igual que un mensaje de texto: el rastro
      // que quede después de abrirla se comporta como el resto del hilo.
      mode: chat.mode || 'fijo',
      unaVez: true,
      // La ruta va en el mensaje sólo para que el servidor sepa qué borrar. Que
      // los dos la puedan leer da igual: en `unavez/` no hay lectura para
      // ningún cliente, con ruta o sin ella.
      fotoPath: path,
      caducaAt: Timestamp.fromMillis(Date.now() + UNAVEZ_MS),
    });
  } catch (e) {
    // Si el mensaje no llega a escribirse, el fichero no puede quedarse.
    await getStorage().bucket(BUCKET).file(path).delete({ ignoreNotFound: true }).catch(() => {});
    throw e;
  }

  return { ok: true, id: msgRef.id };
});

/**
 * Abrirla. Una vez, y de verdad.
 *
 * La transacción es lo que hace que "una vez" sea una vez: quien gana la
 * carrera se lleva los bytes y a los demás intentos —otra pestaña, un doble
 * toque, un cliente modificado— les sale que ya está abierta. El que la manda
 * no entra nunca: no es que no vea el botón, es que el servidor le dice que no.
 *
 * Y después del reparto, el borrado: fichero fuera del bucket y `fotoPath`
 * fuera del documento, en el servidor y en la misma llamada. No hay un segundo
 * paso de "cerrar el visor" — si lo hubiera, bastaría con matar la app para que
 * la foto siguiera ahí.
 */
exports.abrirFotoUnaVez = onCall(async (req) => {
  const uid = req.auth && req.auth.uid;
  if (!uid) throw new HttpsError('unauthenticated', 'Necesitas iniciar sesión.');

  const { chatId, messageId } = req.data || {};
  if (!messageId) throw new HttpsError('invalid-argument', 'Falta el mensaje.');
  const { ref, chat } = await chatDe(uid, chatId);
  const msgRef = ref.collection('messages').doc(messageId);

  const path = await db.runTransaction(async (tx) => {
    const m = await tx.get(msgRef);
    if (!m.exists) throw new HttpsError('not-found', 'Esa foto ya no está.');
    const d = m.data();
    if (d.unaVez !== true) throw new HttpsError('failed-precondition', 'Ese mensaje no es una foto de ver una vez.');
    if (d.sender === uid) throw new HttpsError('permission-denied', 'Una foto de ver una vez no la abre quien la manda.');
    if (d.abiertaAt) throw new HttpsError('failed-precondition', 'Esa foto ya se ha abierto.');
    if (!d.fotoPath) throw new HttpsError('not-found', 'Esa foto ya no está.');
    if (d.caducaAt && d.caducaAt.toMillis() <= Date.now()) throw new HttpsError('deadline-exceeded', 'Esa foto ha caducado.');
    tx.update(msgRef, { abiertaAt: now(), read: true });
    return d.fotoPath;
  });

  const file = getStorage().bucket(BUCKET).file(path);
  const [buf] = await file.download();
  const [meta] = await file.getMetadata().catch(() => [{}]);
  await file.delete({ ignoreNotFound: true }).catch((e) => console.warn('no se pudo borrar la de ver una vez', path, e && e.message));

  if ((chat.mode || 'fijo') === 'temporal') {
    // Chat temporal: no queda ni el rastro. Es la promesa del modo, no una
    // excepción de las fotos.
    await msgRef.delete().catch(() => {});
  } else {
    // Chat fijo: se queda el rastro —hubo una foto y ya se abrió— y se va todo
    // lo demás. `caducaAt` se mantiene para que la barrida pase a recoger el
    // fichero si el borrado de arriba hubiera fallado.
    await msgRef.update({ fotoPath: FieldValue.delete() }).catch(() => {});
  }

  return { contentType: (meta && meta.contentType) || 'image/jpeg', bytes: buf.toString('base64') };
});

/**
 * Si nadie la abre, se va igual a las 24 h.
 *
 * Sin esto "ver una vez" sería "ver una vez, algún día": una foto sin abrir se
 * quedaría en el bucket para siempre. El plazo es el mismo que el de las
 * historias y el de la red del modo temporal a propósito — en esta app hay un
 * solo plazo que aprenderse.
 *
 * La misma consulta recoge dos casos: la que ha caducado sin abrirse (se borra
 * el fichero y queda el sello `caducadaAt`) y la que se abrió pero se quedó a
 * medias (el fichero se recoge ahora). Se quita `caducaAt` en los dos, que es
 * lo que saca al mensaje de esta consulta para siempre.
 *
 * (En el emulador no dispara: no hay pub/sub. Para probarla,
 * `caducarFotosUnaVezAhora`.)
 */
async function caducarFotosUnaVez() {
  const q = await db
    .collectionGroup('messages')
    .where('unaVez', '==', true)
    .where('caducaAt', '<=', Timestamp.now())
    .limit(500)
    .get();
  if (q.empty) return { caducadas: 0, ficheros: 0 };

  let caducadas = 0;
  let ficheros = 0;
  for (const d of q.docs) {
    const m = d.data();
    if (m.fotoPath || m.videoPath) {
      await borrarFicheros([m.fotoPath, m.videoPath], 'la de ver una vez caducada');
      ficheros += 1;
    }
    const parche = { fotoPath: FieldValue.delete(), caducaAt: FieldValue.delete() };
    if (m.videoPath) parche.videoPath = FieldValue.delete();
    if (!m.abiertaAt) {
      parche.caducadaAt = now();
      caducadas += 1;
    }
    await d.ref.update(parche).catch(() => {});
  }
  return { caducadas, ficheros };
}

exports.expireUnaVez = onSchedule('every 15 minutes', async () => {
  await caducarFotosUnaVez();
});

exports.caducarFotosUnaVezAhora = onCall(async (req) => {
  if (!(req.auth && req.auth.uid)) throw new HttpsError('unauthenticated', 'Necesitas iniciar sesión.');
  return caducarFotosUnaVez();
});

/**
 * ── HISTORIAS DE VER UNA VEZ ────────────────────────────────────────────────
 *
 * Es la misma función que la foto de ver una vez del chat, aplicada a una
 * historia, y **el mismo mecanismo**: los bytes no pasan nunca por Storage
 * desde el cliente, el fichero lo escribe el servidor en `unavez/` —cerrada a
 * cal y canto para todos los clientes en `storage.rules`— y los bytes sólo
 * salen por la callable que comprueba y apunta. El motivo está explicado
 * arriba y en el README: una URL de descarga con `token` sirve el fichero
 * aunque las reglas digan que no, así que quien sube no puede recibir token.
 *
 * Lo único que cambia respecto al chat es **cuándo se gasta**, y no es un
 * descuido:
 *
 *  · en el chat hay un destinatario, así que "una vez" es una vez en total y
 *    el fichero se borra en la primera apertura;
 *  · una historia se publica para toda la gente de alrededor. Si se borrara al
 *    abrirla la primera persona, las demás no la verían nunca: sería "la ve
 *    uno", no "se ve una vez". Aquí "una vez" es **una vez por persona**: el
 *    servidor apunta quién la ha abierto en `fotos/{id}/vistas/{uid}` y no
 *    vuelve a servírsela. El fichero se va con la caducidad de siempre, a las
 *    24 h, por la purga de historias de más abajo.
 *
 * Lo que se conserva entero es la promesa que importa: nadie puede volver a
 * verla, no queda URL en Firestore, no hay miniatura posible y quien la
 * publica tampoco puede recuperarla.
 */
/**
 * ¿Puede `quien` ver el contenido de `autor`?
 *
 * Es `puedeVerApunte` de `firestore.rules` dicho en JavaScript, para las
 * funciones que sirven bytes y por tanto se saltan las reglas. Que esté escrito
 * dos veces es incómodo y es lo correcto: son dos puertas distintas y las dos
 * tienen que estar cerradas. Si un día cambia el criterio, hay que cambiar los
 * dos sitios.
 *
 * Se mira la FICHA VIVA del autor y no el sello `autorPrivado` del apunte: ese
 * sello lo repasa un disparador (`onPrivacidadCambiada` → `sellarDelTodo`), y
 * los disparadores son al-menos-una-vez y de mejor esfuerzo. Quien acaba de
 * ponerse en privado no puede quedar a expensas de que un trigger haya llegado.
 */
async function puedeVerContenidoDe(quien, autor) {
  if (!autor || quien === autor) return true;
  // LOS DOS MUNDOS antes que nada: el contenido de un menor no lo ve un adulto
  // ni al revés, sea público o no (es `mismoMundo` en `puedeVerApunte`).
  if (!(await mundos.mismoMundo(quien, autor))) return false;
  const ficha = await db.doc(`users/${autor}`).get();
  // No estar en privado es el caso normal, y también el de las cuentas de antes
  // de que esto existiera: sin el campo, público.
  if (ficha.get('profilePrivate') !== true) return true;
  const f = await db.doc(`follows/${quien}_${autor}`).get();
  return f.exists && f.get('state') === 'activo';
}

exports.publicarHistoriaUnaVez = onCall(async (req) => {
  const uid = req.auth && req.auth.uid;
  if (!uid) throw new HttpsError('unauthenticated', 'Necesitas iniciar sesión.');

  const { contentType, bytes, mood, frase, soloCerca } = req.data || {};
  if (typeof bytes !== 'string' || !bytes) throw new HttpsError('invalid-argument', 'Falta la foto.');
  if (!TIPOS_FOTO.includes(contentType)) throw new HttpsError('invalid-argument', 'Eso no es una foto.');
  const buf = Buffer.from(bytes, 'base64');
  if (!buf.length || buf.length > UNAVEZ_MAX_BYTES) throw new HttpsError('invalid-argument', 'La foto pesa demasiado.');

  const ref = db.collection('fotos').doc();
  // El apunte lleva copiado si su autor es privado Y SU MUNDO (ver
  // `mundos.selloAutor`). Aquí lo escribe el servidor, que se salta las reglas,
  // así que hay que ponerlo a mano: un apunte sin sello contaría como público.
  // Sin mundo conocido no se publica: no sabría a quién enseñarse.
  const autor = (await db.doc(`users/${uid}`).get()).data() || {};
  const mundoAutor = mundos.mundoDeFicha(autor);
  if (!mundoAutor) throw new HttpsError('failed-precondition', 'Tu cuenta todavía no está lista.');
  // Ni fiesta/after ni frase con alcohol si quien publica es menor.
  if (!mundos.moodPermitido(mundoAutor, { base: typeof mood === 'string' ? mood : null, textos: [frase] })) {
    throw new HttpsError('permission-denied', 'solo-adultos');
  }
  const sello = mundos.selloAutor(mundoAutor, autor.profilePrivate === true, { nuevo: true });
  const path = `unavez/historias/${uid}/${ref.id}.${extDeTipo(contentType)}`;
  await getStorage().bucket(BUCKET).file(path).save(buf, { contentType, resumable: false });

  try {
    await ref.set({
      userId: uid,
      kind: 'historia',
      ...sello,
      unaVez: true,
      // Sin `url` a propósito: no hay nada que pintar y no debe haberlo.
      path,
      createdAt: now(),
      expiresAt: Timestamp.fromMillis(Date.now() + UNAVEZ_MS),
      // Una de ver una vez NO se destaca: destacarla la libraría de la purga y
      // dejaría el fichero en el bucket para siempre. Las reglas lo repiten.
      destacada: false,
      ...(typeof mood === 'string' && mood ? { mood } : {}),
      ...(typeof frase === 'string' && frase ? { frase: String(frase).slice(0, 120) } : {}),
      ...(soloCerca === true ? { soloCerca: true } : {}),
    });
  } catch (e) {
    await getStorage().bucket(BUCKET).file(path).delete({ ignoreNotFound: true }).catch(() => {});
    throw e;
  }

  return { ok: true, id: ref.id };
});

/**
 * Abrirla. Una vez por persona, y de verdad.
 *
 * La transacción apunta la vista ANTES de devolver nada: quien gana la carrera
 * —otra pestaña, un doble toque, un cliente modificado— se lleva los bytes y a
 * los demás intentos les sale que ya la han visto. Y quien la publica no entra:
 * no es que no vea el botón, es que el servidor le dice que no.
 *
 * Sin mood tampoco: sin mood no ves a nadie, y una historia es alguien.
 */
exports.abrirHistoriaUnaVez = onCall(async (req) => {
  const uid = req.auth && req.auth.uid;
  if (!uid) throw new HttpsError('unauthenticated', 'Necesitas iniciar sesión.');

  const { fotoId } = req.data || {};
  if (!fotoId) throw new HttpsError('invalid-argument', 'Falta la historia.');

  const yo = await db.doc(`users/${uid}`).get();
  const mio = yo.exists ? yo.data() : {};
  const caduca = mio.moodExpiresAt && mio.moodExpiresAt.toMillis();
  if (!mio.currentMood || (caduca && caduca <= Date.now())) {
    throw new HttpsError('failed-precondition', 'Elige tu mood para ver a alguien.');
  }

  const ref = db.doc(`fotos/${fotoId}`);
  const vistaRef = ref.collection('vistas').doc(uid);

  // El bloqueo se mira ANTES de la transacción: es una lectura de otros
  // documentos y dentro de una transacción no sería transaccional de todos
  // modos, así que mejor fuera y que la transacción sólo haga lo suyo.
  const previa = await ref.get();
  if (!previa.exists) throw new HttpsError('not-found', 'Esa historia ya no está.');
  if (await blockedBetween(uid, previa.data().userId)) {
    throw new HttpsError('permission-denied', 'No se puede abrir.');
  }

  // ── SI LOS BYTES SALEN POR UNA CALLABLE, LA REGLA ES DECORATIVA ──────────
  //
  // `fotos` tiene su regla (`puedeVerApunte`, firestore.rules): la historia de
  // una cuenta PRIVADA sólo la ve quien la sigue. Pero esta función lee con
  // credenciales de SERVIDOR y devuelve la foto en base64 — no pasa por
  // Storage, ni por una URL con token, ni por ninguna regla—, así que esa regla
  // no se evaluaba NUNCA por este camino. Una cuenta que se ponía en privado
  // seguía sirviendo sus historias de ver una vez a cualquiera con el id.
  //
  // Es el caso de libro de la regla de oro: toda callable que sirva contenido
  // tiene que REPETIR por su cuenta lo que comprueba la regla, porque se la
  // salta por diseño.
  if (!(await puedeVerContenidoDe(uid, previa.data().userId))) {
    throw new HttpsError('permission-denied', 'Esa cuenta es privada.');
  }

  const path = await db.runTransaction(async (tx) => {
    const f = await tx.get(ref);
    if (!f.exists) throw new HttpsError('not-found', 'Esa historia ya no está.');
    const d = f.data();
    if (d.unaVez !== true) throw new HttpsError('failed-precondition', 'Esa historia no es de ver una vez.');
    if (d.userId === uid) throw new HttpsError('permission-denied', 'Una historia de ver una vez no la abre quien la publica.');
    if (!d.path) throw new HttpsError('not-found', 'Esa historia ya no está.');
    if (d.expiresAt && d.expiresAt.toMillis() <= Date.now()) throw new HttpsError('deadline-exceeded', 'Esa historia ha caducado.');
    const vista = await tx.get(vistaRef);
    if (vista.exists) throw new HttpsError('failed-precondition', 'Esa historia ya la has visto.');
    // `uid` va DENTRO del documento y no sólo en su id: es lo que deja
    // consultarlo por grupo de colecciones ("las que he visto") con una regla
    // que sigue siendo "sólo el tuyo".
    tx.set(vistaRef, { uid, at: now() });
    return d.path;
  });

  const file = getStorage().bucket(BUCKET).file(path);
  const [buf] = await file.download();
  const [meta] = await file.getMetadata().catch(() => [{}]);
  return { contentType: (meta && meta.contentType) || 'image/jpeg', bytes: buf.toString('base64') };
});

/**
 * Marca que HE VISTO la historia normal (no de ver una vez) de otra persona.
 *
 * Es del servidor y no del cliente por lo mismo que el resto de `vistas`:
 * quién ha visto qué sólo lo puede decir alguien de quien no dependa el propio
 * cliente que mira. A diferencia de `abrirHistoriaUnaVez`, aquí NO hay "una
 * vez": la historia sigue viva para todo el mundo, esto sólo apunta que este
 * espectador concreto ya la ha visto (para su dueño, en `historia.dart`,
 * gesto de deslizar hacia arriba). Idempotente (`merge: true`): volver a ver
 * la misma historia no duplica ni cambia la hora ya apuntada... salvo que sí
 * queremos que se actualice si la vuelve a mirar, así que se deja sobrescribir
 * `at` sin más ceremonia.
 */
exports.verHistoria = onCall(async (req) => {
  const uid = req.auth && req.auth.uid;
  if (!uid) throw new HttpsError('unauthenticated', 'Necesitas iniciar sesión.');

  const { fotoId } = req.data || {};
  if (!fotoId) throw new HttpsError('invalid-argument', 'Falta la historia.');

  const ref = db.doc(`fotos/${fotoId}`);
  const snap = await ref.get();
  if (!snap.exists) return { ok: false };
  const f = snap.data();
  // Verte a ti mismo no cuenta, y una de ver una vez ya tiene su propio
  // apunte de "abierta" en `abrirHistoriaUnaVez` — mezclar los dos caminos
  // rompería la promesa de que esa se gasta al mirarla.
  if (f.userId === uid || f.unaVez === true) return { ok: false };
  if (await blockedBetween(uid, f.userId)) return { ok: false };
  // La vista lleva el nombre y la foto de quien mira, y la lee el autor: entre
  // mundos no se apunta (ni el visor llega a abrirla: las reglas no dejan leer
  // el apunte).
  if (!(await mundos.mismoMundo(uid, f.userId))) return { ok: false };

  const yo = await db.doc(`users/${uid}`).get();
  const mio = yo.exists ? yo.data() : {};
  await ref.collection('vistas').doc(uid).set(
    { uid, nombre: mio.name || '', photoUrl: mio.photoUrl || null, at: now() },
    { merge: true },
  );
  return { ok: true };
});

/**
 * Fotos e historias.
 *
 * Reparto: el APUNTE (`fotos/{id}`) lo escribe y lo borra el cliente con sus
 * reglas; el FICHERO en Storage lo borra siempre el servidor, aquí. Así da
 * igual de dónde venga el borrado —el usuario, la caducidad de una historia, el
 * borrado de cuenta— que nunca se quedan ficheros huérfanos ocupando el bucket
 * y visibles por su URL con token para quien la tuviera guardada.
 */
/**
 * Borra una lista de ficheros del bucket, saltándose los huecos. Existe porque
 * desde que hay VÍDEO cada apunte puede tener dos ficheros (la portada y el
 * vídeo) y los sitios donde hay que borrarlos son varios: no conviene que uno
 * se olvide del segundo.
 *
 * Que un fichero ya no esté no es un error (dos borrados, un reintento).
 */
async function borrarFicheros(paths, que) {
  await Promise.all(
    paths
      .filter((p) => typeof p === 'string' && p.length > 0)
      .map((p) =>
        getStorage()
          .bucket(BUCKET)
          .file(p)
          .delete({ ignoreNotFound: true })
          .catch((e) => console.warn('no se pudo borrar ' + que, p, e && e.message)),
      ),
  );
}

exports.onFotoDeleted = onDocumentDeleted('fotos/{id}', async (event) => {
  const snap = event.data;
  if (!snap) return;
  // Las vistas de una de ver una vez son una subcolección, y una subcolección
  // sobrevive al borrado de su padre: sin esto quedarían apuntes de quién vio
  // una historia que ya no existe.
  if (snap.data().unaVez === true) {
    const vistas = await snap.ref.collection('vistas').get().catch(() => null);
    if (vistas) await Promise.all(vistas.docs.map((d) => d.ref.delete().catch(() => {})));
  }
  // Dos ficheros cuando la historia es un VÍDEO: `path` es la PORTADA y
  // `videoPath` el vídeo. Antes se borraba sólo el primero, así que al caducar
  // una historia de vídeo (`expireStories` borra el apunte y este trigger el
  // fichero) el vídeo se quedaba en el bucket para siempre.
  // Los "me gusta" también son una subcolección y también sobreviven al padre.
  // Antes se quedaban colgando para siempre; ahora se van con la historia, y de
  // paso se descuentan del total del dueño: los "me gusta" de algo que ya no
  // existe no pueden seguir contando. El borrado de cada uno dispara
  // `onMeGustaBorrado`, que no vuelve a restar porque la foto ya no está.
  const megusta = await snap.ref.collection('megusta').get().catch(() => null);
  if (megusta && !megusta.empty) {
    await sumarContador(snap.data().userId, 'likesCount', -megusta.size);
    await Promise.all(megusta.docs.map((d) => d.ref.delete().catch(() => {})));
  }
  await borrarFicheros([snap.data().path, snap.data().videoPath], 'el fichero');
});

/**
 * Caducidad de las historias: 24 h, como en Instagram.
 *
 * Se borran DE VERDAD en el servidor, no se esconden en el cliente. Hay dos
 * excepciones, y son DOS COSAS DISTINTAS que antes iban en el mismo campo:
 *
 *  · `archivar: true` — se guarda en el ARCHIVO PRIVADO del usuario. Lo elige
 *    él al publicarla, con el interruptor del editor, y es lo que evita que
 *    publicar una historia normal la haga desaparecer sin remedio. No la
 *    enseña en ningún sitio: el archivo sólo lo ve su dueño.
 *  · `destacada: true` — está PUESTA EN EL PERFIL como destacada. Lo que se ve
 *    en el perfil no se puede borrar por debajo, así que también sobrevive.
 *    Antes esto se marcaba solo al publicar (`publicarHistoria` escribía
 *    `destacada: true`) y por eso cada historia acababa destacada sin que
 *    nadie lo pidiera; ahora nace a `false`.
 *
 * En los dos casos se le quita `expiresAt` para que deje de ser una historia
 * viva (y para que esta misma consulta no vuelva a mirarla).
 *
 * La consulta va sólo por `expiresAt` a propósito: las fotos de perfil no
 * tienen ese campo, así que quedan fuera sin necesidad de índice compuesto.
 *
 * (En el emulador no dispara: no hay pub/sub. Para probarlo está la callable
 * `caducarHistoriasAhora`, que hace exactamente lo mismo.)
 */
async function caducarHistorias() {
  const q = await db.collection('fotos').where('expiresAt', '<=', Timestamp.now()).limit(500).get();
  if (q.empty) return { borradas: 0, guardadas: 0 };

  let borradas = 0;
  let guardadas = 0;
  const batch = db.batch();
  q.forEach((d) => {
    if (d.data().destacada === true || d.data().archivar === true) {
      batch.update(d.ref, { expiresAt: FieldValue.delete(), caducadaAt: now() });
      guardadas += 1;
    } else {
      // El fichero se lo lleva onFotoDeleted.
      batch.delete(d.ref);
      borradas += 1;
    }
  });
  await batch.commit();
  return { borradas, guardadas };
}

exports.expireStories = onSchedule('every 15 minutes', async () => {
  await caducarHistorias();
});

/**
 * La misma purga, a mano. Existe porque el emulador no corre pub/sub y sin esto
 * la caducidad no se puede probar en local. No hace nada que la programada no
 * haga: sólo toca historias que YA han caducado, así que llamarla es inofensivo.
 */
exports.caducarHistoriasAhora = onCall(async (req) => {
  if (!(req.auth && req.auth.uid)) throw new HttpsError('unauthenticated', 'Necesitas iniciar sesión.');
  return caducarHistorias();
});

// ── Mapa · el ambiente fuera de tu radio (anónimo) ──────────────────────────
/**
 * Devuelve el AMBIENTE más allá del radio de Cerca, en celdas y sin identidad.
 *
 * El mapa de la app es cartografía real y se puede pasear por toda la ciudad,
 * así que esto acepta la **ventana** que se está mirando (`vLat`/`vLng`/
 * `vRadio`) y no sólo el sitio donde estás: se puede ver qué mood hay en otro
 * barrio. Lo que NO cambia con el mapa real es la resolución de lo que sale.
 *
 * Está en el servidor y no en el móvil por una razón concreta: agrupar en el
 * cliente obliga a bajarle antes las posiciones de esa gente, y entonces da
 * igual lo que pinte la pantalla — el dato ya está en el aparato. Aquí salen
 * celdas y nada más: ni uid, ni nombre, ni foto, ni la coordenada de nadie.
 *
 * Defensas, por orden de importancia:
 *  1. **Posición gruesa** (`posGruesa`): cada persona se desplaza con un ruido
 *     estable y se redondea al centro de una celda de CELDA_M metros de una
 *     rejilla anclada al mundo. Sobre calles con nombre, la coordenada exacta
 *     de alguien a quien ni puedes escribir sería su portal.
 *  2. **Sin identificador.** Sin un id estable no se pueden cruzar dos
 *     lecturas hechas desde dos sitios, que es lo que hace falta para
 *     trilaterar. Y como la rejilla es global, moverse tampoco estrecha nada:
 *     la celda es la misma se mire desde donde se mire.
 *  3. **Dentro de tu radio, nada.** Esa gente ya baja identificada por la
 *     consulta de Cerca y el mapa la pinta con su foto; repetirla aquí sería
 *     una segunda medida de la misma persona, y con dos medidas se triangula.
 *
 * Lo que ya NO hay, y es decisión de producto: el k-anonimato de antes (no
 * pintar una zona con menos de tres personas) y el recuento a la baja
 * (3+/6+/15+). El encargo es ver a la gente de fuera del radio, no sólo las
 * manchas donde se amontona. Queda la celda, que es el suelo duro.
 *
 * Y la reciprocidad vale igual que en Cerca: sin mood del día, vacío.
 */
// ── Perfil privado: el sello que llevan los apuntes ─────────────────────
//
// Cada foto y cada destacado llevan copiado si su autor tenía el perfil
// privado (`autorPrivado`). No es un capricho: las reglas de lectura lo leen
// del propio documento en vez de ir a buscar la ficha del autor, porque
// Firestore sólo deja abrir 10 documentos por consulta y la tira de historias
// pide 30 uids de golpe — con un `get` por autor la consulta entera se
// denegaba. Ver `puedeVerApunte` en `firestore.rules`.
//
// El precio de desnormalizar es mantenerlo al día, y eso es lo que hay aquí:
//  · al CREAR lo pone quien escribe (el cliente, y las reglas comprueban que
//    no mienta; o el servidor en `publicarHistoriaUnaVez`),
//  · al CAMBIAR el interruptor lo reescribe `onPrivacidadCambiada`,
//  · lo ya escrito lo rellenó `firebase/migrar-autor-privado.js`.
//
// Un lote de Firestore es ATÓMICO, así que para quien tenga menos de 400
// apuntes —o sea, todo el mundo— el resello es todo-o-nada. Por encima de eso
// van varios lotes, y por eso se repasa hasta que un barrido entero no
// encuentre nada pendiente; si ni así, se lanza el error y el trigger
// reintenta (`retry: true`). Quedarse a medias no deja a nadie ABIERTO por
// sorpresa en el sentido peligroso: el barrido vuelve a pasar.
//
// DESDE EL 11-NOV-2026 EL SELLO LLEVA TAMBIÉN EL MUNDO del autor (menor o
// adulto), y la forma de escribirlo vive en `mundos.selloAutor` /
// `mundos.resellarContenido`: un menor lleva `autorPrivado: true` SIEMPRE y su
// privacidad real en `abiertoMenores`. Está contado allí por qué así no se
// rompen las versiones ya publicadas. `sellarContenido` se queda como nombre
// para no mover a quien lo llama, pero ya no recibe la privacidad: la lee de
// la ficha junto con el mundo, para que las dos cosas salgan siempre de la
// misma lectura.
async function sellarContenido(uid) {
  return mundos.resellarContenido(uid);
}

/** Repasa hasta que un barrido completo no encuentre nada que cambiar. */
async function sellarDelTodo(uid) {
  for (let vuelta = 0; vuelta < 5; vuelta++) {
    if ((await sellarContenido(uid)) === 0) return;
  }
  throw new Error(`el sello de privacidad de ${uid} no acaba de cuadrar`);
}

/**
 * El interruptor de Ajustes. Cuando `profilePrivate` cambia, el contenido de
 * esa persona tiene que decir lo mismo que su ficha.
 *
 * Se ignora cualquier otra escritura en la ficha (que son casi todas: mood,
 * nombre, bio...), así que esto sólo trabaja cuando de verdad hay un cambio.
 */
exports.onPrivacidadCambiada = onDocumentUpdated({ document: 'users/{uid}', retry: true }, async (event) => {
  const despues = event.data && event.data.after.data();
  if (!despues) return;
  const antes = (event.data.before.data() || {}).profilePrivate === true;
  const ahora = despues.profilePrivate === true;
  if (antes === ahora) return;
  await sellarDelTodo(event.params.uid);
});

/**
 * Rescate a mano: vuelve a sellar TU contenido con lo que diga TU ficha.
 * Sólo el propio dueño, y no cambia nada más — es reconciliar, no decidir.
 * Sirve para el caso raro de un trigger que se quedó a medias.
 */
exports.resellarMiContenido = onCall(async (req) => {
  const uid = req.auth && req.auth.uid;
  if (!uid) throw new HttpsError('unauthenticated', 'Necesitas iniciar sesión.');
  const privado = (await db.doc(`users/${uid}`).get()).get('profilePrivate') === true;
  await sellarDelTodo(uid);
  return { ok: true, privado };
});

/**
 * ── EL FRENO DE RITMO, UNO PARA TODAS ──────────────────────────────────────
 *
 * Ventana fija por persona y por función: se cuenta cuántas llamadas van en el
 * minuto en curso y pasado el tope se contesta que no. Vive en `limites/`, así
 * que además deja rastro de quién aprieta.
 *
 * ── Lo que NO es ─────────────────────────────────────────────────────────
 * No es la solución de nada, y conviene tenerlo escrito porque invita a
 * relajarse. La auditoría lo midió: un freno por-uid vale exactamente lo que
 * cuesta abrir una cuenta nueva —12 cuentas dieron 676 llamadas, ninguna
 * rechazada, 124 personas sacadas en 72 s—. Lo que de verdad cierra un agujero
 * es que la función NO CONTESTE lo que no debe contestar; el freno sólo sube el
 * precio de insistir.
 *
 * Si el contador falla, se DEJA PASAR. Un freno roto no puede dejar la app sin
 * mapa ni sin buscador: pasarse por una vez es más barato que quedarse corto.
 */
const VENTANA_MS = 60 * 1000;

async function dentroDelRitmo(clave, tope) {
  const ref = db.doc(`limites/${clave}`);
  try {
    return await db.runTransaction(async (tx) => {
      const d = await tx.get(ref);
      const ahora = Date.now();
      const inicio = d.exists ? d.get('inicio') || 0 : 0;
      const cuenta = d.exists ? d.get('cuenta') || 0 : 0;
      // Ventana nueva: se reinicia la cuenta.
      if (ahora - inicio >= VENTANA_MS) {
        tx.set(ref, { inicio: ahora, cuenta: 1 });
        return true;
      }
      if (cuenta >= tope) return false;
      tx.set(ref, { inicio, cuenta: cuenta + 1 });
      return true;
    });
  } catch (e) {
    console.log(`freno ${clave}: ${e.message}`);
    return true;
  }
}

const RADIO_CERCA_M = 500;
const msDe = (t) => (t && typeof t.toMillis === 'function' ? t.toMillis() : 0);

/// Tamaño de la celda de la rejilla, en metros.
const CELDA_M = 250;

/// Hasta dónde se sirve una mirada al mapa. Se puede pasear por la ciudad,
/// pero no pedir el país entero de una vez: sin tope, una sola llamada sería
/// un censo de moods, y además el recorrido de la colección no acaba nunca.
const RADIO_MAPA_MAX_M = 20000;

/// Tope de celdas por respuesta. Es el freno que queda si algún día hay mucha
/// gente: se sirven las más pobladas y el resto no baja.
const MAX_CELDAS = 400;

/// Hash estable de un texto a [0,1). Sin aleatoriedad: el mismo uid da siempre
/// el mismo número, hoy y dentro de una hora.
function hash01(s, sal) {
  let h = 2166136261;
  const t = sal + '|' + s;
  for (let i = 0; i < t.length; i++) {
    h ^= t.charCodeAt(i);
    h = Math.imul(h, 16777619);
  }
  return ((h >>> 0) % 100000) / 100000;
}

/// La posición GRUESA de alguien: su punto real desplazado con un ruido que es
/// siempre el mismo para esa persona, y redondeado luego al centro de una celda
/// de 250 m de una rejilla **anclada al mundo**, no a quien mira.
///
/// Las dos mitades importan y por motivos distintos:
///
///  - El ruido es **estable**. Un ruido nuevo en cada refresco parece más
///    seguro y es lo contrario: la media de muchas lecturas ruidosas converge
///    al punto de verdad. Con un desplazamiento fijo por persona, mirar mil
///    veces da mil veces lo mismo.
///  - La rejilla es **global**. Si la zona se calculara desde el punto de quien
///    mira, moverse y volver a mirar daría medidas independientes de la misma
///    persona, que es exactamente la trilateración del informe
///    `docs/estrategia-arranque.md`. Anclada al mundo, alguien está siempre en
///    la misma celda mires desde donde mires: moverse no estrecha nada.
///
/// Lo que esto NO arregla: la celda sigue siendo una respuesta. Quien esté
/// dispuesto a recorrer la ciudad puede acabar sabiendo que en tal celda de
/// 250 m hay gente — nunca quién.
function posGruesa(uid, lat, lng) {
  const mLat = 111320;
  const la = lat + ((hash01(uid, 'lat') - 0.5) * CELDA_M) / mLat;
  const celdaLat = (Math.floor((la * mLat) / CELDA_M) + 0.5) * CELDA_M;
  const latCentro = celdaLat / mLat;
  // Los metros por grado de longitud se miden en la latitud del CENTRO de la
  // celda, no en la de cada persona. Con la de cada persona, dos que caen en
  // la misma celda salían con centros distintos por unos centímetros y el mapa
  // pintaba dos puntos en vez de uno: la rejilla dejaba de estar anclada al
  // mundo y pasaba a depender de quién la calculara.
  const mLng = 111320 * Math.cos(latCentro * Math.PI / 180) || 1;
  const ln = lng + ((hash01(uid, 'lng') - 0.5) * CELDA_M) / mLng;
  const celdaLng = (Math.floor((ln * mLng) / CELDA_M) + 0.5) * CELDA_M;
  return { lat: latCentro, lng: celdaLng / mLng };
}

/**
 * ── LA CELDA DE CADA UNO, DERIVADA EN EL SERVIDOR ──────────────────────────
 *
 * Paso 1 de sacar el punto exacto de `users/{uid}`, que es un documento que lee
 * cualquiera con sesión.
 *
 * La app escribe ahora su posición fina en `users/{uid}/private/pos` —cerrado a
 * su dueño por las reglas— y esto deriva de ahí la celda de 250 m y la deja en
 * la ficha (`celdaLat`/`celdaLng`). Es ADITIVO: `lat`/`lng` siguen donde
 * estaban y nada cambia de comportamiento; lo que queda es el terreno listo
 * para que la distancia deje de calcularse con el punto fino.
 *
 * ── Por qué la calcula el SERVIDOR y no el cliente ────────────────────────
 * Porque `posGruesa` lleva un ruido estable por persona sacado de un hash de 32
 * bits (`Math.imul`), y ya nos mordió una vez lo mismo con el color de perfil:
 * en la web los enteros de Dart son dobles, así que un hash que se pasa de 2^53
 * da un resultado en el navegador y otro en el servidor. Dos celdas distintas
 * para la misma persona romperían justamente lo que la celda garantiza —que
 * mires desde donde mires, alguien está siempre en la misma—. Con una sola
 * implementación eso no puede pasar.
 *
 * ── Lo que FALTA para que esto sirva de verdad ────────────────────────────
 * Las reglas de `users` no validan `lat`/`lng` y tampoco validan esto, así que
 * hoy un cliente hecho a mano puede escribirse la celda que quiera. Mientras la
 * celda no la use nadie para decidir nada, da igual; el día del paso 2 hay que
 * CONGELARLA en las reglas (que sólo la escriba el servidor, como se hizo con
 * `arroba`). Está avisado en el resumen del encargo.
 *
 * ── OJO AL PROBARLO: NO DISPARA HASTA QUE SE REINICIEN LOS EMULADORES ─────
 * El emulador de Functions lo registra al recargar —sale
 * «functions[us-central1-onPosicionFina]: firestore function initialized»— pero
 * el de FIRESTORE **no engancha rutas de disparador nuevas sin reiniciarse**.
 * Comprobado: escribiendo `users/{uid}/private/pos` a mano, la celda no llega.
 * Es la otra cara de lo que cuenta la lápida de `onFichaModerada` en
 * `moderacion.js` (el emulador tampoco OLVIDA los disparadores que
 * desaparecen), y por eso no se reinicia a la ligera: hay una docena de agentes
 * trabajando encima.
 *
 * No corre prisa y por eso se deja así: esto es ADITIVO y hoy no lo lee nadie.
 * Empezará a funcionar solo en el próximo arranque de los emuladores. Si al
 * probarlo después de un reinicio siguiera sin llegar la celda, entonces sí es
 * un fallo de verdad y hay que mirarlo.
 */
exports.onPosicionFina = onDocumentWritten('users/{uid}/private/pos', async (event) => {
  const d = event.data && event.data.after && event.data.after.data();
  if (!d) return;
  if (typeof d.lat !== 'number' || typeof d.lng !== 'number') return;
  const g = posGruesa(event.params.uid, d.lat, d.lng);
  // Sólo si ha cambiado de celda. Sin esto, cada escritura de posición —una
  // cada 20 segundos con la app abierta— sería además una escritura en la ficha
  // y un disparo de todos los disparadores de `users`. Moverse dentro de tu
  // celda no es una noticia.
  const ficha = await db.doc(`users/${event.params.uid}`).get();
  if (ficha.get('celdaLat') === g.lat && ficha.get('celdaLng') === g.lng) return;
  await db.doc(`users/${event.params.uid}`).update({ celdaLat: g.lat, celdaLng: g.lng });
});

function metrosEntre(aLat, aLng, bLat, bLng) {
  const R = 6371000;
  const rad = Math.PI / 180;
  const dLat = (bLat - aLat) * rad;
  const dLng = (bLng - aLng) * rad;
  const h = Math.sin(dLat / 2) ** 2 +
    Math.cos(aLat * rad) * Math.cos(bLat * rad) * Math.sin(dLng / 2) ** 2;
  return 2 * R * Math.asin(Math.min(1, Math.sqrt(h)));
}

/** Cuántas miradas al mapa se admiten por minuto y persona. Ver [dentroDelRitmo]. */
const RADAR_POR_MINUTO = 30;

/**
 * ── POR QUÉ TU POSICIÓN NO LA PONES TÚ ─────────────────────────────────────
 *
 * Esta función recibía `lat`/`lng` del cliente y se los CREÍA. Con eso dejaba
 * de ser un mapa y pasaba a ser un oráculo: el corte de los 500 m se calculaba
 * contra el punto que dijeras, así que preguntando «¿está a menos de 500 m de
 * AQUÍ?» y moviendo el «aquí», una búsqueda binaria situaba a cualquiera con
 * precisión de metros. La auditoría lo hizo: 46 llamadas, sin ningún freno,
 * hasta dejar a una persona en 0,6 m.
 *
 * Se arregla con tres cosas, y hacen falta las tres:
 *
 *  1 · TU POSICIÓN SALE DE TU FICHA (`users/{uid}.lat/lng`), que la escribe
 *      `updateLocation` con tu sesión. Ya no hay ningún «aquí» que mover: el
 *      atacante sólo puede preguntar desde donde de verdad está.
 *  2 · LA CELDA SE CALCULA ANTES DEL CORTE. El corte de los 500 m se hace
 *      contra el CENTRO DE LA CELDA de la otra persona, no contra su punto
 *      real. Así ninguna respuesta —salga o no salga— depende ya de sus
 *      coordenadas exactas: depende de una celda de 250 m anclada al mundo,
 *      que es justo lo que la respuesta ya enseña. No hay nada que estrechar.
 *  3 · FRENO DE RITMO. Sube el precio de insistir; ver [dentroDelRitmo] para
 *      lo que vale y lo que no.
 *
 * El precio de (2): alguien que esté a 400 m reales pero cuyo centro de celda
 * caiga a 600 m puede salir a la vez en la lista de Cerca y como un punto más
 * del mapa (o al revés, no salir en ninguna de las dos). Es un punto de más o
 * de menos en un mapa de recuentos, y se paga con gusto: la alternativa era
 * que el corte contestara preguntas sobre el punto exacto de alguien.
 *
 * `req.data.lat/lng` se siguen aceptando y SE IGNORAN, para no romper a las
 * versiones de la app que aún los mandan.
 */
exports.radarLejano = onCall(async (req) => {
  const uid = req.auth && req.auth.uid;
  if (!uid) throw new HttpsError('unauthenticated', 'Necesitas iniciar sesión.');

  if (!(await dentroDelRitmo(`radar_${uid}`, RADAR_POR_MINUTO))) {
    throw new HttpsError('resource-exhausted', 'Demasiadas peticiones del mapa seguidas. Espera un momento.');
  }

  const yo = await userOf(uid);
  // Reciprocidad, la misma de Cerca: sin mood vivo, sin visibilidad o sin
  // compartir ubicación no ves a nadie. Tampoco de lejos, ni paseando el mapa.
  if (!yo || !yo.currentMood || yo.currentMood === 'no_molestar') return { puntos: [] };
  if (msDe(yo.moodExpiresAt) <= Date.now()) return { puntos: [] };
  if (yo.visibility === false || yo.shareLocation === false) return { puntos: [] };

  // TU posición, de TU ficha. Quien no la tenga escrita todavía no ve el mapa
  // —tampoco ve Cerca, que filtra por los mismos campos—: en cuanto la app
  // manda la primera ubicación, aparece.
  const lat = yo.lat;
  const lng = yo.lng;
  if (typeof lat !== 'number' || typeof lng !== 'number') return { puntos: [] };

  // La ventana que se está mirando. Ésta SÍ la pone el cliente, y no pasa
  // nada: sólo escoge cuáles de los centros de celda bajan, y un centro de
  // celda es exactamente lo que la respuesta ya enseña. Mover la ventana no
  // revela nada que no revelara mirar ahí.
  const vLat = isFinite(Number(req.data.vLat)) ? Number(req.data.vLat) : lat;
  const vLng = isFinite(Number(req.data.vLng)) ? Number(req.data.vLng) : lng;
  const pedido = Number(req.data.vRadio);
  const vRadio = Math.min(isFinite(pedido) && pedido > 0 ? pedido : 2000, RADIO_MAPA_MAX_M);

  // LOS DOS MUNDOS: el mapa de lejos tampoco cruza. Un recuento anónimo por
  // zonas sigue siendo saber DÓNDE hay menores (o adultos) y con qué mood, así
  // que sólo cuenta gente de tu mundo. Sin mundo conocido, mapa vacío.
  const miMundo = mundos.mundoDeFicha(yo);
  if (!miMundo) return { puntos: [] };

  const cutoff = Date.now() - 24 * 3600 * 1000;
  const misBloqueados = Array.isArray(yo.blocked) ? yo.blocked : [];
  const snap = await db.collection('users').where('visibility', '==', true).get();

  const celdas = new Map();
  snap.forEach((doc) => {
    if (doc.id === uid) return;
    const u = doc.data() || {};
    if (u.shareLocation === false) return;
    if (typeof u.lat !== 'number' || typeof u.lng !== 'number') return;
    if (!u.currentMood || u.currentMood === 'no_molestar') return;
    if (msDe(u.moodExpiresAt) <= Date.now()) return;
    const last = msDe(u.lastOnline);
    if (last && last < cutoff) return;
    if (misBloqueados.includes(doc.id)) return;
    if (Array.isArray(u.blocked) && u.blocked.includes(uid)) return;
    if (mundos.mundoDeFicha(u) !== miMundo) return;

    // EL PUNTO REAL DE ALGUIEN SE USA UNA SOLA VEZ, AQUÍ, Y NO VUELVE A
    // APARECER: se convierte en el centro de su celda y desde ese momento sólo
    // se trabaja con la celda. Ninguna decisión de las de abajo —ni salir ni no
    // salir— depende ya de sus coordenadas exactas.
    const g = posGruesa(doc.id, u.lat, u.lng);

    // Quien está DENTRO de tu radio no sale aquí: sale en la lista de Cerca,
    // con su nombre y su foto, y el mapa lo pinta desde ahí. El corte va contra
    // el CENTRO DE SU CELDA a propósito (antes iba contra su punto real, y era
    // el oráculo del que se hablaba arriba). Cuadra un poco peor con la lista
    // de Cerca; a cambio no contesta preguntas sobre dónde está nadie.
    if (metrosEntre(lat, lng, g.lat, g.lng) < RADIO_CERCA_M) return;

    if (metrosEntre(vLat, vLng, g.lat, g.lng) > vRadio) return;

    const clave = g.lat.toFixed(6) + ',' + g.lng.toFixed(6);
    const c = celdas.get(clave) || { lat: g.lat, lng: g.lng, moods: {}, n: 0 };
    c.n += 1;
    c.moods[u.currentMood] = (c.moods[u.currentMood] || 0) + 1;
    celdas.set(clave, c);
  });

  const puntos = [...celdas.values()]
    .sort((a, b) => b.n - a.n)
    .slice(0, MAX_CELDAS)
    .map((c) => {
      const orden = Object.keys(c.moods).map((m) => [m, c.moods[m]]).sort((a, b) => b[1] - a[1]);
      // Mood predominante sólo si manda de verdad; empate ⇒ mezcla (null).
      const manda = orden.length > 0 && (orden.length === 1 || orden[0][1] > orden[1][1]);
      return { lat: c.lat, lng: c.lng, mood: manda ? orden[0][0] : null, n: c.n };
    });

  return { puntos };
});

/**
 * ── CERCA, SERVIDA DESDE EL SERVIDOR (`cercaDe`) ───────────────────────────
 *
 * Hasta ahora la lista de Cerca la montaba el móvil leyendo `users` a pelo
 * (`watchNearby` en `app/lib/data/repo.dart`), y el BLOQUEO se quitaba en la
 * pantalla. Las reglas no pueden hacerlo en un `list` —está contado, con las
 * pruebas, en el comentario de `match /users/{u}` de `firestore.rules`—, así
 * que quien te había bloqueado seguía apareciéndote en cuanto alguien hiciera
 * la consulta sin el filtro de la app (docs/seguridad.md §5).
 *
 * Esta callable da lo MISMO que daba aquella consulta, con las mismas
 * condiciones, y además quita el bloqueo en los dos sentidos, como
 * `radarLejano`:
 *
 *  · reciprocidad: sin mood vivo no ves a nadie (es `tieneMood` de las reglas);
 *  · TU posición sale de TU ficha, nunca de la petición (seguridad.md, regla de
 *    oro, punto 5): no hay ningún «aquí» que mover;
 *  · la misma caja que pedía la app (`kCajaLat`/`kCajaLng`) y el recorte fino
 *    por distancia a `RADIO_CERCA_M`;
 *  · la franja de edad: cada ficha devuelta tiene que aceptar TU edad (sus
 *    `verMeEdadMin`/`verMeEdadMax`, por los dos lados del rango). OJO: es en un
 *    solo sentido A PROPÓSITO, como en la regla: el ajuste dice a quién le
 *    sales tú, no a quién ves (ver `screens/ajustes_edad.dart`). La edad se
 *    calcula de tu `birthDate` (inmutable); si no hay, la del sello del token.
 *    Así ya no vale el truco del token sin sello (seguridad.md §16.3);
 *  · visible, mood vivo y que no oculte (No molestar), activo en las últimas
 *    24 h y compartiendo ubicación;
 *  · y el BLOQUEO: ni a quien bloqueaste (`blocked` de tu ficha, leída en
 *    vivo) ni a quien te bloqueó (su `blocked`, y la reclamación `bp` del
 *    token por si su ficha venía de la caché).
 *
 * Lo que NO hace, y sigue haciendo la app: el Bluetooth (esas fichas se piden
 * de una en una con `get`, y la regla del `get` ya cierra el bloqueo) y
 * esconder las cuentas de QA a quien no es de QA (devuelve `esQA`/`qaEnUso`).
 *
 * ── Lo que cuesta (plan Spark: 50.000 lecturas al día) ────────────────────
 *   · 1 lectura: tu ficha, SIEMPRE en vivo (mood, posición, bloqueados);
 *   · + las fichas que caen en tu caja (mínimo 1 aunque no haya nadie), y sólo
 *     si no están en la caché. La caché es de [CERCA_CACHE_MS] por persona y
 *     posición: la app vuelve a pedir la lista cada vez que cambia algo suyo
 *     (enviar un mood, abrir un chat, una lectura del Bluetooth…), y esas
 *     ráfagas no deben costar una caja entera cada una.
 * Cada llamada lo apunta en el registro (`[cercaDe] lecturas=…`) y lo devuelve
 * en `lecturas`.
 *
 * ── Y lo que queda para después ───────────────────────────────────────────
 * El `list` de `users` en las reglas NO se ha tocado: la 1.0.4 que está en
 * Google Play sigue montando Cerca con esa consulta y cerrarlo la dejaría sin
 * nadie cerca. Cuando ya no quede nadie con versiones anteriores a la que usa
 * esta callable, se puede cerrar el `list` a la lista de bloqueados y nada
 * más, que es lo que de verdad saca el bloqueo —y las coordenadas— del alcance
 * de un cliente hecho a mano (seguridad.md §5 y §16).
 */
const CERCA_CAJA_LAT = 0.0050; // = kCajaLat de app/lib/data/repo.dart
const CERCA_CAJA_LNG = 0.0067; // = kCajaLng
const CERCA_CACHE_MS = 15 * 1000;
const CERCA_POR_MINUTO = 40;
const CERCA_MAX = 300;
const CERCA_CAMPOS = [
  'name', 'arroba', 'city', 'bio', 'photoUrl', 'esQA', 'qaEnUso',
  'birthDate', 'currentMood', 'currentEstado', 'moodPropio',
  'moodUpdatedAt', 'moodExpiresAt', 'lastOnline',
  'visibility', 'shareLocation', 'lat', 'lng', 'colorPerfil',
  'fondoUrl', 'fondoRuta', 'fondoX', 'fondoY', 'fondoZoom',
];
// Las fechas viajan en milisegundos: por una callable un Timestamp llega como
// un mapa raro. La app las vuelve a convertir (ver `Repo._deCercaDe`).
const CERCA_FECHAS = new Set(['birthDate', 'moodUpdatedAt', 'moodExpiresAt', 'lastOnline']);

const cercaCache = new Map(); // uid → { t, clave, fichas: [[id, datos]] }
const cercaRitmo = new Map(); // uid → { inicio, cuenta }

/** Freno EN MEMORIA: el de `limites/` cuesta una lectura y una escritura por
 * llamada, y aquí se llama cada medio minuto por persona. */
function cercaDentroDelRitmo(uid) {
  const ahora = Date.now();
  const r = cercaRitmo.get(uid);
  if (!r || ahora - r.inicio >= VENTANA_MS) {
    cercaRitmo.set(uid, { inicio: ahora, cuenta: 1 });
    if (cercaRitmo.size > 5000) cercaRitmo.clear();
    return true;
  }
  if (r.cuenta >= CERCA_POR_MINUTO) return false;
  r.cuenta += 1;
  return true;
}

exports.cercaDe = onCall(async (req) => {
  const uid = req.auth && req.auth.uid;
  if (!uid) throw new HttpsError('unauthenticated', 'Necesitas iniciar sesión.');
  if (!cercaDentroDelRitmo(uid)) {
    throw new HttpsError('resource-exhausted', 'Demasiadas peticiones seguidas. Espera un momento.');
  }

  let lecturas = 1;
  const yo = await userOf(uid);
  const vacio = () => ({ personas: [], lecturas });
  if (!yo) return vacio();
  const ahora = Date.now();
  // Reciprocidad, igual que `tieneMood` en las reglas.
  if (!yo.currentMood || msDe(yo.moodExpiresAt) <= ahora) return vacio();
  if (yo.shareLocation === false) return vacio();
  const lat = yo.lat;
  const lng = yo.lng;
  if (typeof lat !== 'number' || typeof lng !== 'number') return vacio();

  const token = (req.auth && req.auth.token) || {};
  // LOS DOS MUNDOS. Tu mundo sale de TU ficha (lo escribe sólo el servidor) y
  // cada persona de la caja tiene que ser del mismo. Sin mundo conocido, Cerca
  // vacía: aquí ya no vale «sin dato, sin filtro», que es lo que pasaba con la
  // edad (una cuenta sin sello veía a todo el mundo).
  const miMundo = mundos.mundoDeFicha(yo);
  if (!miMundo) return vacio();
  // Y la edad, de tu `birthDate`, sin el apaño de antes de caer al token: sin
  // fecha no hay mundo, así que ya se ha salido arriba.
  const edad = edadDe(yo.birthDate);
  if (edad == null) return vacio();

  const clave = `${lat.toFixed(4)},${lng.toFixed(4)},${edad},${miMundo}`;
  let c = cercaCache.get(uid);
  if (!c || c.clave !== clave || ahora - c.t > CERCA_CACHE_MS) {
    let q = db.collection('users')
      .where('visibility', '==', true)
      .where('lat', '>=', lat - CERCA_CAJA_LAT)
      .where('lat', '<=', lat + CERCA_CAJA_LAT)
      .where('lng', '>=', lng - CERCA_CAJA_LNG)
      .where('lng', '<=', lng + CERCA_CAJA_LNG)
      // La franja va SIEMPRE. Y las franjas de los dos mundos no se tocan
      // (14-17 / 18-120), así que ya por sí sola deja fuera al otro mundo; el
      // `mundoDeFicha` de abajo es la segunda puerta. No se filtra por `mundo`
      // en la consulta para no pedirle a producción un índice compuesto nuevo.
      .where('verMeEdadMin', '<=', edad).where('verMeEdadMax', '>=', edad);
    const snap = await q.get();
    lecturas += Math.max(1, snap.size);
    c = { t: ahora, clave, fichas: snap.docs.map((d) => [d.id, d.data() || {}]) };
    cercaCache.set(uid, c);
    if (cercaCache.size > 5000) {
      for (const [k, v] of cercaCache) if (ahora - v.t > CERCA_CACHE_MS) cercaCache.delete(k);
    }
  }

  const misBloqueados = Array.isArray(yo.blocked) ? yo.blocked : [];
  const meBloquearon = Array.isArray(token.bp) ? token.bp : [];
  const cutoff = ahora - 24 * 3600 * 1000;
  const out = [];
  for (const [id, u] of c.fichas) {
    if (id === uid) continue;
    if (u.visibility !== true) continue;
    if (misBloqueados.includes(id) || meBloquearon.includes(id)) continue;
    if (Array.isArray(u.blocked) && u.blocked.includes(uid)) continue;
    if (mundos.mundoDeFicha(u) !== miMundo) continue;
    if (!u.currentMood || u.currentMood === 'no_molestar') continue;
    if (u.moodExpiresAt && msDe(u.moodExpiresAt) <= ahora) continue;
    const last = msDe(u.lastOnline);
    if (last && last < cutoff) continue;
    if (u.shareLocation === false) continue;
    if (typeof u.lat !== 'number' || typeof u.lng !== 'number') continue;
    const m = metrosEntre(lat, lng, u.lat, u.lng);
    if (m > RADIO_CERCA_M) continue;
    const d = {};
    for (const k of CERCA_CAMPOS) {
      if (u[k] === undefined) continue;
      d[k] = CERCA_FECHAS.has(k) ? (msDe(u[k]) || null) : u[k];
    }
    out.push({ uid: id, m, d });
  }
  out.sort((a, b) => a.m - b.m);
  const personas = out.slice(0, CERCA_MAX).map((p) => ({ uid: p.uid, d: p.d }));
  console.log(`[cercaDe] lecturas=${lecturas} caja=${c.fichas.length} personas=${personas.length}`);
  return { personas, lecturas };
});

/**
 * ── EL BLUETOOTH: DE TESTIGO A PERSONA, EN EL SERVIDOR (`resolverBle`) ──────
 *
 * El móvil oye por el aire testigos (`bleToken`) y tiene que saber de quién
 * son. Hasta hoy lo preguntaba él mismo con un `list` de `users` por
 * `bleToken in [...]` (`Repo.resolveBleTokens`), y esa consulta ya no puede
 * pasar las reglas: la de `list` exige la franja de edad (es lo que separa los
 * dos mundos sin pedir un filtro nuevo), y un `in` sobre otro campo más dos
 * rangos pediría un índice compuesto nuevo en producción.
 *
 * Así que lo contesta el servidor, con las mismas condiciones que Cerca: tu
 * MUNDO (fallando cerrado: sin mundo, nadie), el bloqueo en los dos sentidos,
 * visible y con mood. Devuelve sólo `testigo → uid`; la ficha se pide después
 * con un `get`, que ya pasa por la regla de lectura (bloqueo y mundo).
 */
const BLE_MAX = 60;

exports.resolverBle = onCall(async (req) => {
  const uid = req.auth && req.auth.uid;
  if (!uid) throw new HttpsError('unauthenticated', 'Necesitas iniciar sesión.');
  if (!cercaDentroDelRitmo(uid)) {
    throw new HttpsError('resource-exhausted', 'Demasiadas peticiones seguidas. Espera un momento.');
  }
  const pedidos = [...new Set(Array.isArray(req.data && req.data.tokens) ? req.data.tokens : [])]
    .filter((t) => typeof t === 'string' && t.length > 0 && t.length <= 64)
    .slice(0, BLE_MAX);
  const yo = await userOf(uid);
  const miMundo = mundos.mundoDeFicha(yo);
  if (!yo || !miMundo || !pedidos.length) return { uids: {} };
  if (!yo.currentMood || msDe(yo.moodExpiresAt) <= Date.now()) return { uids: {} };

  const misBloqueados = Array.isArray(yo.blocked) ? yo.blocked : [];
  const meBloquearon = Array.isArray(req.auth.token && req.auth.token.bp) ? req.auth.token.bp : [];
  const uids = {};
  for (let i = 0; i < pedidos.length; i += 30) {
    const s = await db.collection('users').where('bleToken', 'in', pedidos.slice(i, i + 30)).get();
    for (const d of s.docs) {
      const u = d.data() || {};
      if (d.id === uid || u.visibility !== true) continue;
      if (misBloqueados.includes(d.id) || meBloquearon.includes(d.id)) continue;
      if (Array.isArray(u.blocked) && u.blocked.includes(uid)) continue;
      if (mundos.mundoDeFicha(u) !== miMundo) continue;
      uids[u.bleToken] = d.id;
    }
  }
  return { uids };
});

/**
 * ── BUSCAR PERSONAS EN TODA LA APP ─────────────────────────────────────────
 *
 * El dueño lo pidió así: «el buscar persona es global y ha de funcionar como
 * otra pestaña: pones el nombre y te salga». Hasta ahora sólo se buscaba entre
 * la gente que la pantalla ya tenía cargada (los de Cerca), que es tanto como
 * decir que no se buscaba.
 *
 * ── Por qué una FUNCIÓN y no un índice que lea el cliente ─────────────────
 * Se valoraron las dos. Gana la función, y no por el coste —que es parecido—
 * sino por una razón que no tiene vuelta:
 *
 *   UN ÍNDICE QUE LEE EL CLIENTE NO PUEDE FILTRAR POR QUIÉN PREGUNTA. Los
 *   bloqueos son de dos en dos: si A bloqueó a B, B no puede encontrar a A,
 *   pero cualquier otro sí. Un documento de índice es el MISMO para todo el
 *   mundo, así que o lleva a todos —y entonces quien te bloqueó te sigue
 *   encontrando— o no lleva a nadie. Aquí, en cambio, el servidor sabe quién
 *   pregunta y puede quitar de la lista exactamente a quien toca.
 *
 * Y de paso: no hay segunda copia de los nombres que mantener sincronizada, no
 * hay documento-bucket con su tope de 1 MB, y no hace falta abrir ni una regla
 * nueva de lectura sobre `users` — que sigue tan cerrada como estaba.
 *
 * ── El coste, sin adornos ─────────────────────────────────────────────────
 * Cada llamada son como mucho `TOPE_CANDIDATOS` lecturas (60), y eso NO crece
 * con la base: la consulta lleva `limit`. Con el anti-rebote de la app (120 ms)
 * escribir un nombre son dos o tres llamadas, así que una búsqueda cuesta del
 * orden de 120-180 lecturas. Un índice-bucket bajaría eso a 1 lectura, pero
 * por lo de arriba no puede usarse para esto.
 *
 * ── Lo que se puede y lo que NO ───────────────────────────────────────────
 * Firestore sólo sabe buscar por PREFIJO. Así que el reparto es:
 *
 *   · el servidor CRIBA por prefijo (sobre `nombreBuscable` y sobre cada
 *     palabra del nombre en `nombreTokens`, para que "ruiz" encuentre a
 *     "Alex Ruiz"), y
 *   · la app AFINA sobre esos candidatos con `core/busqueda.dart`, que es
 *     quien perdona erratas y ordena por parecido.
 *
 * Lo que esto NO resuelve, y conviene decirlo: si la errata está en las
 * PRIMERAS letras —"tiste" por "triste"— la consulta por prefijo no llega a ver
 * esa fila y no hay nada que afinar. Con "tirste" sí funciona (el prefijo "ti"
 * acierta). Arreglar el otro caso de verdad pide un índice de n-gramas o un
 * buscador de fuera (Algolia y compañía); con los tamaños de hoy no compensa.
 */

/** Igual que `normaliza` de `app/lib/core/busqueda.dart`: minúsculas, sin
 * tildes, sin signos y espacios colapsados. Las dos tienen que dar lo MISMO o
 * la criba del servidor y el afinado de la app hablarían idiomas distintos. */
function normalizaNombre(s) {
  return String(s || '')
    .toLowerCase()
    .normalize('NFD')
    .replace(/[̀-ͯ]/g, '')   // se van las tildes
    .replace(/[^a-z0-9]+/g, ' ')       // los signos pasan a espacio, no se borran
    .trim();
}

/**
 * Mantiene `nombreBuscable` y `nombreTokens` al día.
 *
 * Se hace en el servidor y no al escribir el perfil por lo de siempre: los
 * sembradores y los guiones de QA escriben con el SDK de admin y se saltan
 * tanto las reglas como cualquier cosa que hiciera la app. El disparador es uno
 * y los cubre a todos.
 */
async function sellarNombreDe(ref, nombre) {
  const norm = normalizaNombre(nombre);
  const tokens = norm ? [...new Set(norm.split(' ').filter(Boolean))] : [];
  await ref.update({ nombreBuscable: norm, nombreTokens: tokens })
    .catch((e) => console.log(`nombre buscable: ${e.message}`));
}

exports.onNombreCambiado = onDocumentWritten('users/{uid}', async (event) => {
  const antes = event.data && event.data.before;
  const despues = event.data && event.data.after;
  if (!despues || !despues.exists) return;                 // se ha borrado
  const nombre = despues.get('name') || '';
  // Sin cambio de nombre no se escribe: si no, cada `lastOnline` que toca la
  // app dispararía otra escritura y ésta otra vez, en bucle.
  if (antes && antes.exists && antes.get('name') === nombre
      && despues.get('nombreBuscable') !== undefined) return;
  if (despues.get('nombreBuscable') === normalizaNombre(nombre)) return;
  await sellarNombreDe(despues.ref, nombre);
});

/** Cuántas fichas se traen como mucho de cada consulta por prefijo. */
const TOPE_CANDIDATOS = 60;
/** Lo que se devuelve a la app. */
const TOPE_RESULTADOS = 30;
/** Menos de esto no se busca: con una letra te estás bajando el listín. */
const MINIMO_LETRAS = 2;
/** Más letras que esto no aportan y sí dan trabajo. Un nombre no mide tanto. */
const MAXIMO_LETRAS = 40;

/**
 * ── CUÁNTAS BÚSQUEDAS SEGUIDAS SE ADMITEN ─────────────────────────────────
 *
 * Con TODO EL MUNDO buscable de fábrica, esta función es la lista de personas
 * de moodi. El mínimo de dos letras y el anti-rebote de la app no la protegen:
 * el anti-rebote vive en el móvil de quien busca, o sea FUERA, y quien quiera
 * saltárselo sólo tiene que llamar a la función a pelo. Medido: 26 llamadas en
 * 0,6 s, ninguna rechazada, 17 personas distintas sacadas. A ese ritmo, barrer
 * los 676 prefijos de dos letras y quedarse con el listín entero son quince
 * segundos.
 *
 * Así que el freno tiene que estar AQUÍ. Es una ventana fija por persona: se
 * cuenta cuántas van en el minuto en curso y pasado el tope se contesta que no.
 *
 * 40 por minuto: un humano tecleando con el anti-rebote hace dos o tres
 * llamadas por búsqueda, así que ni buscando sin parar se acerca. Al que
 * quiera vaciar el listín le convierte los quince segundos en un cuarto de
 * hora largo, y deja rastro suyo en `limites/`.
 *
 * No es una cura y conviene no contarlo como tal: quien tenga paciencia y
 * varias cuentas sigue pudiendo. Lo que de verdad acota el daño es lo POCO que
 * devuelve cada fila —nombre, foto y si es privada; ni dónde está, ni su mood,
 * ni su biografía—, que es lo mismo que ya enseña Cerca de quien tienes al
 * lado.
 */
const BUSQUEDAS_POR_MINUTO = 40;

const dejaBuscar = (uid) => dentroDelRitmo(`busqueda_${uid}`, BUSQUEDAS_POR_MINUTO);

exports.buscarPersonas = onCall(async (req) => {
  const uid = req.auth && req.auth.uid;
  if (!uid) throw new HttpsError('unauthenticated', 'Necesitas iniciar sesión.');

  // Se RECORTA antes de normalizar: una `q` de cinco mil letras hacía trabajar
  // a la normalización para nada y acababa reventando la llamada con un
  // INTERNAL pelado (comprobado). Recortar es más honesto que fallar: nadie se
  // llama así.
  const bruta = typeof (req.data && req.data.q) === 'string' ? req.data.q.slice(0, MAXIMO_LETRAS * 4) : '';
  const q = normalizaNombre(bruta).slice(0, MAXIMO_LETRAS);
  if (q.length < MINIMO_LETRAS) return { personas: [], minimo: MINIMO_LETRAS };

  if (!(await dejaBuscar(uid))) {
    throw new HttpsError('resource-exhausted', 'Demasiadas búsquedas seguidas. Espera un momento.');
  }

  // Dos cribas por prefijo: el nombre entero ("alex ru…") y cada palabra suelta
  // ("ruiz"), que es lo que hace que buscar por el apellido funcione.
  const fin = `${q}`;
  const [porNombre, porPalabra] = await Promise.all([
    db.collection('users').orderBy('nombreBuscable')
      .startAt(q).endAt(fin).limit(TOPE_CANDIDATOS).get(),
    db.collection('users').where('nombreTokens', 'array-contains', q.split(' ')[0])
      .limit(TOPE_CANDIDATOS).get(),
  ]);

  const yo = await userOf(uid);
  const bloqueoMio = new Set((yo && yo.blocked) || []);
  // LOS DOS MUNDOS: el buscador global es «global» dentro de tu mundo. Un menor
  // no encuentra a adultos por el nombre ni al revés. Sin mundo, nadie.
  const miMundo = mundos.mundoDeFicha(yo);
  if (!miMundo) return { personas: [], minimo: MINIMO_LETRAS };

  const vistos = new Map();
  for (const d of [...porNombre.docs, ...porPalabra.docs]) {
    if (d.id === uid) continue;                       // a ti no te buscas
    if (vistos.has(d.id)) continue;
    const v = d.data() || {};
    if (v.visibility !== true) continue;              // se ha escondido
    if (v.buscable === false) continue;               // no quiere que le encuentren
    // BLOQUEOS, en los dos sentidos. Esto es lo único que un índice leído por
    // el cliente no podría hacer nunca: depende de QUIÉN pregunta.
    if (bloqueoMio.has(d.id)) continue;
    if (Array.isArray(v.blocked) && v.blocked.includes(uid)) continue;
    if (mundos.mundoDeFicha(v) !== miMundo) continue;
    vistos.set(d.id, {
      uid: d.id,
      nombre: v.name || '',
      // Lo JUSTO para pintar una fila y decidir si es quien buscas. Ni
      // ubicación, ni bio, ni mood: eso es de la ficha, y la ficha ya tiene sus
      // propias reglas sobre quién ve qué.
      photoUrl: v.photoUrl || null,
      privado: v.profilePrivate === true,
      // El IDENTIFICADOR ÚNICO. Sin esto, dos Martas son dos filas idénticas y
      // el buscador global no resuelve lo que promete resolver. `null` en las
      // cuentas que todavía no tienen (ver el resumen del encargo: las ~140 de
      // prueba), y la fila se pinta igual que antes.
      arroba: v.arroba || null,
    });
  }

  return {
    personas: [...vistos.values()].slice(0, TOPE_RESULTADOS),
    minimo: MINIMO_LETRAS,
  };
});

/**
 * ── MOODS MÁS USADOS, POR PAÍS ─────────────────────────────────────────────
 *
 * Un resumen de qué se lleva ahora mismo, para la sección de Home. La pantalla
 * lo pinta ORDENADO Y SIN DECIR DE DÓNDE: el país es cómo se agrupa, no una
 * etiqueta que se enseñe. Nadie ve escrito «España» en ningún sitio.
 *
 * ── Por qué por PAÍS, y por qué por CÓDIGO ────────────────────────────────
 * Esto empezó siendo por ciudad y no funcionaba, por dos motivos distintos:
 *
 *  1. LAS GRAFÍAS. «Hospitalet» y «L'Hospitalet de Llobregat» son cadenas
 *     distintas que ninguna normalización junta, así que el recuento salía
 *     partido entre variantes del mismo sitio y nadie lo notaba: cada trozo
 *     parecía un recuento pequeño pero verdadero.
 *  2. EL VOLUMEN. Repartida por ciudades, la gente con mood vivo daba grupos
 *     de dos y de tres. Un «más usado» calculado sobre tres personas no dice
 *     nada.
 *
 * El país arregla lo uno y lo otro. Y se usa el CÓDIGO (`ES`, `FR`, `IT`), no
 * el nombre escrito: un código no tiene grafías —ni «España»/«Spain»/«Espagne»,
 * ni acentos, ni artículos—, así que el problema de (1) no puede volver por la
 * puerta del idioma del que geocodifica.
 *
 * ── Quien no tiene país no va a ningún cajón ──────────────────────────────
 * No hay `desconocido`. Una ficha sin país resuelto simplemente no cuenta: un
 * cajón «desconocido» acabaría siendo el más grande de todos y la pantalla lo
 * pintaría como si fuera un sitio.
 *
 * Para que esas personas vean algo hay `paises/GLOBAL`, que es el mismo
 * recuento sobre TODO EL MUNDO. Como la pantalla no dice de dónde es la lista,
 * quien no tiene país no nota nada raro: ve una lista ordenada, igual que los
 * demás. No es un cajón de restos —no agrupa a los que no se sabe—, es el total.
 *
 * ── Por qué se RECALCULA y no se lleva un contador ────────────────────────
 * La otra forma era sumar y restar en un disparador de `users` cada vez que
 * alguien cambia de mood. Se descartó por tres motivos, y el segundo decide:
 *
 *  1. Los disparadores son AL-MENOS-UNA-VEZ: el mismo suceso puede ejecutarse
 *     dos veces y `increment` no es idempotente, así que el contador se
 *     descuadra solo y nadie se entera hasta que el número es absurdo.
 *  2. `expireMoods` corre CADA 15 MINUTOS y pone `currentMood: null` a todo el
 *     que se le haya caducado. Eso es una ráfaga de escrituras sobre un
 *     documento caliente con un tope de una escritura por segundo. Un viernes
 *     por la noche —que es EL caso de uso— es cuando peor iría. Y agrupando por
 *     país el documento es MÁS caliente todavía que por ciudad: todo el que se
 *     mueva en España escribe en `paises/ES`.
 *  3. Un dato que aguanta diez minutos de retraso no merece esa maquinaria.
 *
 * Recalcular es idempotente por naturaleza: no hay descuadre posible porque no
 * se arrastra nada de la vuelta anterior.
 *
 * ── Cada 10 minutos, y por qué ese número ─────────────────────────────────
 * Porque `expireMoods` va cada 15: con 10 el resumen nunca va más de un ciclo
 * de caducidad por detrás, que es lo más tarde que la verdad puede cambiar por
 * su cuenta.
 *
 * ── El límite que hay que saber ───────────────────────────────────────────
 * Cada vuelta lee las fichas con mood vivo. Hoy son decenas y es gratis; con
 * cien mil personas serían cien mil lecturas cada diez minutos, y entonces esto
 * hay que trocearlo o pasarlo a incremental con sellos. Está topado en
 * [TOPE_FICHAS] para que el día que se pase se note en el registro en vez de en
 * la factura.
 */

/** Nadie cuenta si su mood ya ha caducado; y por encima de esto, se avisa. */
const TOPE_FICHAS = 20000;
/** Cuántos países nuevos se resuelven por vuelta (ver `paisDe`). */
const PAISES_POR_VUELTA = 20;
/**
 * Un país no se vuelve a resolver mientras no te muevas más de esto.
 *
 * 50 km y no 2, que era lo de las ciudades: cambiar de país andando no pasa, y
 * cada resolución es una llamada a un servicio ajeno con su ritmo. Con esto, el
 * recuento de un día normal no toca la red ni una vez.
 */
const MOVIDO_M = 50000;

/** El id de la lista de todo el mundo. Dos letras jamás chocan con esto. */
const GLOBAL = 'GLOBAL';

/**
 * El país sale de las COORDENADAS, no de lo que escriba nadie.
 *
 * `users.city` no servía y conviene dejarlo dicho: la app lo crea vacío
 * (`repo.dart`, `'city': ''`) y no lo rellena nunca, así que la mitad de las
 * fichas no lo tienen y las que lo tienen se lo puso un sembrador.
 *
 * ── El proveedor no es nuevo ──────────────────────────────────────────────
 * Nominatim (OpenStreetMap) ya lo usa la app para la etiqueta de «📍 Ubicación»
 * (`editor_historia.dart`) y es el mismo de las teselas del mapa. No se mete un
 * servicio ni una clave más. Se pide con `zoom=3`, que es el nivel de país: no
 * hace falta saber la calle de nadie para contar en qué país está, y pedir
 * menos precisión de la que se necesita es lo correcto aquí.
 *
 * ── Pero NO se puede llamar por cada persona y por cada vuelta ────────────
 * Eso sería geocodificación masiva, que es lo que su política prohíbe. Se
 * resuelve UNA VEZ POR PERSONA y se guarda en su ficha (`paisDerivado`), y sólo
 * se vuelve a preguntar si se ha movido más de [MOVIDO_M]. Cada vuelta resuelve
 * como mucho [PAISES_POR_VUELTA], de una en una y con un segundo entre medias,
 * que es el ritmo que ellos piden.
 */
async function paisDe(lat, lng) {
  const url = `https://nominatim.openstreetmap.org/reverse?format=jsonv2&zoom=3&lat=${lat}&lon=${lng}`;
  const r = await fetch(url, {
    headers: {
      Accept: 'application/json',
      // Su política pide identificarse con algo por lo que puedan escribirte.
      'User-Agent': 'moodi/1.0 (https://bemoodi.com)',
    },
    signal: AbortSignal.timeout(8000),
  });
  if (!r.ok) throw new Error(`nominatim ${r.status}`);
  const d = await r.json();
  const cc = d && d.address && d.address.country_code;
  // ISO 3166-1 alfa-2 y nada más. Cualquier otra cosa —vacío, un nombre, una
  // sorpresa del proveedor— se descarta: vale más no contar a alguien que
  // inventarse un cajón.
  if (typeof cc !== 'string' || !/^[a-z]{2}$/.test(cc)) return null;
  return cc.toUpperCase();
}

const metros = (aLat, aLng, bLat, bLng) => Math.hypot(
  (aLat - bLat) * 111320,
  (aLng - bLng) * 111320 * Math.cos((aLat * Math.PI) / 180),
);

/** Un cajón de recuento vacío. */
const cajon = () => ({ moods: new Map(), frases: new Map(), propios: 0, total: 0 });

exports.recuentoPaises = onSchedule('every 10 minutes', async () => {
  const ahora = Date.now();
  // SÓLO LAS FICHAS CON MOOD VIVO, filtradas en la consulta (10-nov-2026). Antes
  // se leían TODAS cada 10 minutos: en producción (plan Spark, 50.000 lecturas
  // al día) eso se comía la cuota en cuanto hubiera unas 300 fichas, vivas o
  // no. Un rango sobre un solo campo no necesita índice compuesto.
  const todos = await db.collection('users')
    .where('moodExpiresAt', '>', Timestamp.fromMillis(ahora))
    .limit(TOPE_FICHAS).get();
  if (todos.size >= TOPE_FICHAS) {
    console.log(`recuento de países: hay ${TOPE_FICHAS} fichas o más; toca trocear esto`);
  }

  const vivos = todos.docs.filter((d) => {
    if (d.get('visibility') !== true) return false;
    const e = d.get('moodExpiresAt');
    return e && typeof e.toMillis === 'function' && e.toMillis() > ahora;
  });

  // ── 1 · Resolver unos cuantos países que falten ──────────────────────────
  const porResolver = vivos.filter((d) => {
    const la = d.get('lat');
    const ln = d.get('lng');
    if (typeof la !== 'number' || typeof ln !== 'number') return false;
    if (!d.get('paisDerivado')) return true;
    const oLa = d.get('paisLat');
    const oLn = d.get('paisLng');
    if (typeof oLa !== 'number' || typeof oLn !== 'number') return true;
    return metros(la, ln, oLa, oLn) > MOVIDO_M;      // se ha ido lejos
  }).slice(0, PAISES_POR_VUELTA);

  let resueltos = 0;
  for (const d of porResolver) {
    try {
      const cc = await paisDe(d.get('lat'), d.get('lng'));
      if (cc) {
        await d.ref.update({
          paisDerivado: cc,
          paisLat: d.get('lat'),
          paisLng: d.get('lng'),
        });
        resueltos += 1;
      }
    } catch (e) {
      console.log(`país de ${d.id}: ${e.message}`);
    }
    // Un segundo entre llamadas: es el ritmo que pide Nominatim.
    await new Promise((r) => setTimeout(r, 1000));
  }

  // ── 2 · Contar, sin tocar la red ─────────────────────────────────────────
  //
  // POR FAMILIA DE MOOD, no por frase. Contando frases sale un top de unos
  // —«1 persona» en cada fila, que es lo que se estaba viendo— y con gente de
  // verdad es peor, no mejor: el espacio de frases no tiene fondo. Las seis
  // familias sí dicen algo. La frase se guarda aparte, como detalle.
  //
  // Los moods PROPIOS van a su propio cajón y no engordan una familia que no es
  // la suya: quien se inventa un mood no está en «Fiesta», está en el suyo.
  const porPais = new Map();
  const global = cajon();
  for (const d of vivos) {
    // Se relee del documento en memoria; los recién resueltos arriba ya se
    // contarán en la vuelta siguiente, que para esto da igual.
    const cc = d.get('paisDerivado');
    const donde = [global];
    // Sin país no se va a ningún cajón propio, pero SÍ cuenta en el total: es
    // gente de verdad con un mood puesto, y esconderla del global no arregla
    // nada.
    if (typeof cc === 'string' && /^[A-Z]{2}$/.test(cc)) {
      if (!porPais.has(cc)) porPais.set(cc, cajon());
      donde.push(porPais.get(cc));
    }

    const propio = !!d.get('moodPropio');
    const m = d.get('currentMood');
    const frase = d.get('currentEstado');
    for (const c of donde) {
      c.total += 1;
      if (propio) { c.propios += 1; continue; }
      if (!m) continue;
      c.moods.set(m, (c.moods.get(m) || 0) + 1);
      if (typeof frase === 'string' && frase.trim()) {
        const f = frase.trim().slice(0, 80);
        c.frases.set(f, (c.frases.get(f) || 0) + 1);
      }
    }
  }

  // ── 3 · Escribir un documento por país, más el global ────────────────────
  const antes = await db.collection('paises').get();
  const escritos = new Set();
  const aEscribir = [...porPais, [GLOBAL, global]];
  for (const [id, c] of aEscribir) {
    escritos.add(id);
    const top = [...c.moods].sort((a, b) => b[1] - a[1]).slice(0, 6)
      .map(([mood, cuantos]) => ({ mood, cuantos }));
    const frases = [...c.frases].sort((a, b) => b[1] - a[1]).slice(0, 5)
      .map(([frase, cuantos]) => ({ frase, cuantos }));
    await db.doc(`paises/${id}`).set({
      // El código está en el id; se repite aquí para que un documento suelto se
      // entienda solo. NO es para enseñarlo: la pantalla no dice de dónde es.
      pais: id,
      topMoods: top,
      // La frase, como DETALLE: se guarda pero no manda. Si alguna pantalla la
      // enseña, que sea debajo del mood y sabiendo que casi siempre valdrá 1.
      topFrases: frases,
      propios: c.propios,
      total: c.total,
      actualizado: now(),
    }, { merge: true });
  }

  // Los países donde ya no queda nadie se ponen a cero en vez de borrarse: así
  // la pantalla puede decir «ahora mismo no hay nadie» en vez de quedarse
  // enseñando el recuento de anoche para siempre.
  let vaciados = 0;
  for (const d of antes.docs) {
    if (escritos.has(d.id)) continue;
    if ((d.get('total') || 0) === 0) continue;
    await d.ref.set({ topMoods: [], topFrases: [], propios: 0, total: 0, actualizado: now() }, { merge: true });
    vaciados += 1;
  }

  console.log(`recuento de países: ${vivos.length} con mood vivo · ${porPais.size} países · ${resueltos} resueltos · ${vaciados} vaciados`);
});

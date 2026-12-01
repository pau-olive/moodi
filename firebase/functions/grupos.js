/**
 * ── LOS GRUPOS ──────────────────────────────────────────────────────────────
 *
 * Vive en su propio fichero y no en `index.js` a propósito: `index.js` lo están
 * tocando otros agentes y esto no comparte nada con el resto. Se engancha con
 * UNA línea allí, después de `initializeApp()`:
 *
 *     Object.assign(exports, require('./grupos'));
 *
 * QUÉ ES UN GRUPO (decisión del dueño, 21-ago-2026). Una conversación de varias
 * personas que DURA: nombre, un mood que le da color, de 2 a 30 personas. No
 * caduca. El diseño entero, con el porqué de cada cosa, está en
 * `docs/grupos.md`.
 *
 * LOS TRES INVARIANTES QUE SOSTIENE ESTE FICHERO
 * ----------------------------------------------
 *  1. A NADIE SE LE METE EN UN GRUPO. La pertenencia la escribe cada uno, con
 *     id determinista `{grupoId}_{uid}`, y eso lo garantizan LAS REGLAS, no este
 *     fichero. Aquí sólo se crea la del CREADOR (que es quien lo pidió) y se
 *     mantiene el contador. Si algún día alguien mueve el alta a una invocable,
 *     el candado pasa a depender de este código en vez de la regla, que es más
 *     débil: no hacerlo.
 *  2. EL DOCUMENTO DEL GRUPO NO LLEVA LA LISTA DE MIEMBROS. Sólo
 *     `miembrosCount`. Un array de uids es tan legible como el documento que lo
 *     contiene, y este documento acabará teniendo lectores que no son miembros.
 *     La pertenencia se comprueba con `exists()`; las caras las sirve
 *     `miembrosDeGrupo`. Lo mismo con los vetados: un documento por veto y no un
 *     array, que además evita publicarle a los treinta a quién han echado.
 *  3. NO HAY NI UN CAMPO DE UBICACIÓN. Un grupo permanente con un `lat`/`lng`
 *     sellado para siempre es la ubicación de quien lo creó, congelada, en un
 *     documento que leen treinta personas. El sitio llega en la fase 3 y vive en
 *     `sesionesGrupo`, que caduca sola. Ver `docs/grupos.md` §3.2.
 *
 * IDIOMA. Como en todo el proyecto: el servidor sella un CÓDIGO (`tipo`,
 * `evento`) y datos sueltos; la frase la monta la app en los cinco idiomas. El
 * `text` en castellano se escribe sólo como respaldo para clientes viejos, igual
 * que en `index.js`. Nada de frases montadas aquí: quedan guardadas para siempre
 * y las leen personas que no comparten idioma.
 */
const { onDocumentCreated, onDocumentDeleted, onDocumentUpdated } = require('firebase-functions/v2/firestore');
const { onSchedule } = require('firebase-functions/v2/scheduler');
const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');

const { getStorage } = require('firebase-admin/storage');

const moderacion = require('./moderacion');
// El umbral de denuncias es el MISMO que retira un mood. No se inventa uno
// nuevo: si tres personas bastan para retirar una frase, bastan para retirar
// una imagen — y una imagen es peor, porque no hay que leerla.
const { MINIMO_BASE } = require('./denuncias');

const db = getFirestore();
const now = () => FieldValue.serverTimestamp();

// LOS DOS MUNDOS (menores 14-17 / adultos 18+; ver la cabecera de `mundos.js`).
// Un grupo es del mundo de quien lo crea —se sella en `mundo` al nacer— y sólo
// entra gente de ese mundo: ni se invita, ni se crea con, ni se une nadie del
// otro. Lo comprueban las invocables, el disparador de pertenencia (segunda
// puerta, para lo que no pase por ellas) y las reglas de `miembrosGrupo`.
const mundos = require('./mundos');

// Los mismos números que `app/lib/core/grupos.dart`. Están en los dos sitios
// porque la pantalla tiene que avisar antes de enviar y el servidor tiene que
// decidir; si sólo vivieran en la app, un cliente hecho a mano se los saltaría.
const NOMBRE_MIN = 2;
const NOMBRE_MAX = 40;
const MAX_MIEMBROS = 30;
const MAX_ADMINS = 5;
// Cuanta gente se elige DE GOLPE al crear. Menos que el tope total: deja sitio
// para añadir despues, acota el trabajo de una sola llamada, y por encima de
// veinte la pantalla de elegir deja de ser usable.
const MAX_AL_CREAR = 20;
const MIN_AL_CREAR = 1;

/**
 * Los seis moods que existen. **La misma lista que `Mood` en `core/mood.dart`.**
 *
 * Sale de la misma auditoria que lo de `actor`: `mood` llegaba del cliente y se
 * guardaba TAL CUAL, sin mirarlo. No era grave —la app cae a `buenRollo` si no
 * reconoce la clave— pero era **otro campo de texto libre del cliente** guardado
 * en un documento que leen treinta personas y COPIADO a cada invitacion. Un
 * campo que solo puede tener seis valores no tiene por que admitir mil.
 */
const MOODS = ['conocer_gente', 'fiesta', 'buen_rollo', 'after', 'relax', 'no_molestar'];

/**
 * Tope de la descripcion. Larga, porque es donde se explica de que va el grupo,
 * pero no infinita: es texto publico que treinta personas ven en una pantalla de
 * movil, y por encima de esto ya no se lee, se hojea.
 */
const DESCRIPCION_MAX = 200;
const MAX_GRUPOS_POR_PERSONA = 50;
const DIAS_PARA_DORMIR = 30;

/** El bucket de las fotos. Misma cuenta que en `index.js`. */
const BUCKET = process.env.STORAGE_BUCKET || 'demo-moodi.appspot.com';

const idMiembro = (g, u) => `${g}_${u}`;

/**
 * El mood de alguien, o `null` si se le ha caducado.
 *
 * **Caducado cuenta como no tener**, que es el mismo criterio de `tieneMood` en
 * las reglas y de `AppUser.activeMood` en la app. Si se devolviera el ultimo
 * mood sin mirar la fecha, la tira de caras de un grupo enseñaria el mood de
 * ayer de gente que hoy no ha puesto ninguno — y en moodi no tener mood
 * significa algo (no ves y no te ven), asi que fingirlo seria mentir.
 */
function moodVigente(snap) {
  if (!snap.exists) return null;
  const d = snap.data();
  const caduca = d.moodExpiresAt;
  const ms = caduca && typeof caduca.toMillis === 'function' ? caduca.toMillis() : 0;
  if (!d.currentMood || ms <= Date.now()) return null;
  return d.currentMood;
}
const idPar = (a, b) => `${a}_${b}`;
const idChat = (a, b) => [a, b].sort().join('_');

// ── LOS CUATRO FRENOS CONTRA EL SPAM ────────────────────────────────────────
//
// Seguridad midio el agujero y no era teorico: **10 grupos creados y
// abandonados en 9,3 segundos**, la victima con 10 invitaciones y 10 avisos sin
// haber hecho nada, y **65 invitaciones por minuto con una sola cuenta** (1.295
// invitando a 20 por grupo). Sin un solo corte.
//
// Que quede claro para calibrar: esto es ACOSO Y RUIDO, no exposicion. Ninguna
// invitacion revela ubicacion ni contenido. Pero es exactamente lo que hace que
// una funcion nueva sea la razon por la que alguien se va de la app.

/** Cuantos grupos se pueden crear por minuto y persona. */
const GRUPOS_POR_MINUTO = 3;

/** Cuantas invitaciones sueltas por minuto (las de crear van aparte). */
const INVITACIONES_POR_MINUTO = 20;

/**
 * Freno de ritmo. **Copia deliberada** del de `index.js` (`dentroDelRitmo`, que
 * usan `radarLejano` y el buscador) y del de `moderacion.js`: ninguno de los dos
 * se exporta, y este fichero existe justo para no depender de `index.js`, que lo
 * tocan varios agentes a la vez. Si se cambia la mecanica, son tres sitios.
 *
 * Si el contador falla SE DEJA PASAR: un freno roto no puede dejar a nadie sin
 * poder crear un grupo. Pasarse por una vez es mas barato que quedarse corto.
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
      if (ahora - inicio >= VENTANA_MS) { tx.set(ref, { inicio: ahora, cuenta: 1 }); return true; }
      if (cuenta >= tope) return false;
      tx.set(ref, { inicio, cuenta: cuenta + 1 });
      return true;
    });
  } catch (e) {
    console.log(`freno ${clave}: ${e.message}`);
    return true;
  }
}

/**
 * ¿Hay RELACION entre estas dos personas? Chat abierto, o una sigue a la otra
 * en cualquiera de los dos sentidos.
 *
 * Es el freno que mas cierra, y no cambia nada para el uso normal: la pantalla
 * de «¿Con quien?» ya ofrece exactamente a esta gente y a nadie mas. Lo que
 * arregla es que el SERVIDOR lo cumpla — hasta ahora `crearGrupo` aceptaba
 * cualquier uid, invitar a un desconocido daba 200, y los uids se cosechan a
 * puñados con el buscador. La propia cabecera de la pantalla dice «no es un
 * directorio de la app»; esto es lo que hace que sea verdad.
 *
 * Tres lecturas por persona. Con veinte al crear son sesenta, y ese es
 * justamente el precio de la funcion: no hay forma barata de comprobar una
 * relacion sin mirarla.
 */
async function hayRelacion(a, b) {
  const [chat, sigo, meSigue] = await Promise.all([
    db.doc(`chats/${idChat(a, b)}`).get(),
    db.doc(`follows/${idPar(a, b)}`).get(),
    db.doc(`follows/${idPar(b, a)}`).get(),
  ]);
  return chat.exists || sigo.exists || meSigue.exists;
}

/**
 * ¿Esta persona me ha cerrado la puerta?
 *
 * **La clave es la PERSONA, no el grupo**, y ese fue el cuarto agujero: con
 * `{grupoId}_{uid}` cada grupo nuevo estrenaba invitacion, asi que la victima
 * rechazaba, el atacante creaba otro grupo y le entraba otra. Probado. La unidad
 * que le importa a quien lo sufre es **quien le esta invitando**, no a que.
 *
 * Lo escribe `onInvitacionGrupoRechazada` y no el cliente: rechazar sigue siendo
 * un `update` suyo sobre su invitacion, y esto es la consecuencia.
 */
/**
 * LO QUE VE QUIEN TODAVIA NO HA ENTRADO.
 *
 * Un invitado **no puede leer `grupos/{g}` ni sus mensajes**: las reglas lo
 * cierran a los miembros (`esMiembro`, que es un `exists` sobre
 * `miembrosGrupo`), y eso no es una decision de pantalla — es del servidor, asi
 * que da igual lo que pinte la app.
 *
 * Pero decidir a ciegas es peor. Asi que la IDENTIDAD del grupo viaja COPIADA
 * dentro de la propia invitacion: nombre, mood, foto, descripcion, cuantos son y
 * quien te invita. Eso es lo que te dice si quieres entrar. **Los mensajes
 * empiezan cuando aceptas.**
 *
 * Mismo patron que `autorPrivado` en las fotos: se copia para no abrir el
 * documento de al lado. Y el precio de copiar —que se quede vieja— se paga
 * refrescando las pendientes cuando el grupo cambia (ver `refrescaInvitaciones`).
 */
async function retratoDelGrupo(grupo, deUid) {
  return {
    nombre: grupo.nombre || '',
    mood: grupo.mood || '',
    miembrosCount: grupo.miembrosCount || 0,
    fotoUrl: grupo.fotoUrl || null,
    descripcion: grupo.descripcion || '',
    deNombre: await nombreDeUsuario(deUid),
  };
}

/**
 * Refresca el retrato en las invitaciones PENDIENTES de un grupo.
 *
 * Sin esto, quien tenga una invitacion abierta sigue viendo el nombre viejo, la
 * foto que se retiro por denuncia o una descripcion que ya no existe — y decide
 * con datos que ya no son verdad. Es el precio de copiar, y esto es pagarlo.
 */
async function refrescaInvitaciones(grupoId, campos) {
  const pend = await db.collection('invitacionesGrupo')
    .where('grupoId', '==', grupoId).where('estado', '==', 'pendiente').get();
  if (pend.empty) return;
  const lote = db.batch();
  pend.docs.forEach((d) => lote.update(d.ref, campos));
  await lote.commit().catch((e) => console.log(`refrescar invitaciones: ${e.message}`));
}

const puertaCerrada = async (de, para) =>
  (await db.doc(`rechazosGrupo/${idPar(de, para)}`).get()).exists;

/**
 * ¿Tiene esta persona el grupo SILENCIADO?
 *
 * Silenciar es de cada uno, no del grupo: vive en `users/{u}/private/notifPrefs`
 * —el mismo cajon donde ya estan las preferencias de avisos, cerrado a su
 * dueño— y no en el documento del grupo. Si viviera en el grupo, silenciarlo
 * seria un dato que ven los otros veintinueve, o sea publicar «a este grupo lo
 * tengo callado», que es de las cosas que uno silencia justo para no decir.
 *
 * Silenciar **no** saca el grupo de la lista de Chat ni deja de contar sin
 * leer: solo quita el aviso. Dormir es lo otro (`docs/grupos.md` §3.1).
 */
async function silenciado(uid, grupoId) {
  const s = await db.doc(`users/${uid}/private/notifPrefs`).get();
  const lista = (s.exists && s.data().gruposSilenciados) || [];
  return lista.includes(grupoId);
}

const nombreDeUsuario = async (uid) => {
  const s = await db.doc(`users/${uid}`).get();
  return (s.exists && s.data().name) || '';
};

async function bloqueadoEntre(a, b) {
  const [ua, ub] = await Promise.all([db.doc(`users/${a}`).get(), db.doc(`users/${b}`).get()]);
  const la = (ua.exists && ua.data().blocked) || [];
  const lb = (ub.exists && ub.data().blocked) || [];
  return la.includes(b) || lb.includes(a);
}

/**
 * Un aviso. Con `id` es SIEMPRE el mismo documento y se reescribe encima, con
 * `cuantos` subiendo: es la agrupación de `avisoDeChat` en `index.js`, y existe
 * porque diez mensajes del mismo grupo son una conversación, no diez cosas que
 * atender.
 */
async function avisa(toUser, payload, id) {
  const base = { toUser, read: false, createdAt: now(), ...payload };
  if (!id) return db.collection('notifications').add(base);
  await db.doc(`notifications/${id}`).set(base, { merge: true });
}

/**
 * Un aviso del sistema dentro del hilo. `kind: 'system'` no lo puede escribir
 * ningún cliente (las reglas lo dejan fuera del `hasOnly`), así que estos
 * mensajes sólo pueden venir de aquí.
 *
 * SALIR NO ESCRIBE NINGUNO, y es a propósito: una salida que grita no es una
 * salida. Expulsar SÍ, y también a propósito: echar en secreto es lo que
 * convierte a los administradores en policía (`docs/grupos.md` §3.3).
 */
const sistema = (grupoId, evento, actor, respaldo) =>
  db.collection(`grupos/${grupoId}/mensajes`).add({
    kind: 'system',
    sender: 'system',
    evento,
    actor,
    text: respaldo,
    createdAt: now(),
  });

/** El nombre pasa por el filtro Y por la prohibición de arrobas. */
function nombreMalo(nombre) {
  const n = (nombre || '').trim();
  if (n.length < NOMBRE_MIN) return 'corto';
  if (n.length > NOMBRE_MAX) return 'largo';
  // Lo que se prohíbe es el SIGNO, apunte a una arroba que existe o no: «los
  // que odian a @ana» es un ataque dirigido tanto si @ana está registrada como
  // si no. Ver `docs/grupos.md` §4.2.
  if (n.includes('@')) return 'arroba';
  if (moderacion.seRetira(moderacion.revisa(n).nivel)) return 'malsonante';
  return null;
}

const exigeSesion = (req) => {
  const u = req.auth && req.auth.uid;
  if (!u) throw new HttpsError('unauthenticated', 'sin sesion');
  return u;
};

async function grupoDe(grupoId) {
  const s = await db.doc(`grupos/${grupoId}`).get();
  if (!s.exists) throw new HttpsError('not-found', 'no existe');
  return s.data();
}

const esMiembro = async (g, u) => (await db.doc(`miembrosGrupo/${idMiembro(g, u)}`).get()).exists;

/** ¿Manda? El creador siempre; los administradores mientras lo sean. */
const manda = (grupo, u) => grupo.creador === u || (grupo.admins || []).includes(u);

// ── Crear ───────────────────────────────────────────────────────────────────

/**
 * Crea el grupo **CON GENTE DENTRO**. Lo hace el servidor y no el cliente porque
 * hay que moderar el nombre, contar los grupos que ya tiene esta persona y
 * escribir la pertenencia del creador, y nada de eso lo puede comprobar una
 * regla (una regla no cuenta documentos). Las reglas prohíben al cliente crear
 * `grupos/{id}`, igual que con `chats`.
 *
 * `uids` ES OBLIGATORIO y con al menos uno: «un grupo se crea con gente»
 * (correccion del dueño, 21-ago-2026). Crear uno vacio para invitar despues no
 * es como lo espera nadie.
 *
 * ⚠️ LO QUE SE ESCRIBE PARA ESA GENTE SON INVITACIONES, NO PERTENENCIAS. Aqui
 * esta la linea que no se cruza: la unica pertenencia que crea este codigo es la
 * del CREADOR, que es quien lo ha pedido. La de cualquier otro la escribe esa
 * persona, con el id determinista que las reglas exigen. Si algun dia alguien
 * "arregla" esto metiendo a los diez directamente, habra roto el candado de que
 * a nadie se le mete en un grupo — que es lo que sostiene toda la funcion.
 *
 * La pantalla lo enseña como «los he añadido»: sus caras salen dentro del grupo
 * desde el primer segundo, apagadas y con su reloj mientras no contesten. Se
 * siente como añadir sin decir nada que no sea verdad (`docs/grupos.md` §3.4).
 *
 * A quien no se pueda invitar (bloqueo en cualquiera de los dos sentidos) SE
 * SALTA EN SILENCIO y el grupo se crea igual. Que la creacion entera fallara
 * porque uno de los diez te tiene bloqueado seria ademas contarte que te tiene
 * bloqueado.
 */
exports.crearGrupo = onCall(async (req) => {
  const u = exigeSesion(req);
  const nombre = String((req.data && req.data.nombre) || '').trim();
  const mood = String((req.data && req.data.mood) || '');
  const uids = [...new Set((req.data && req.data.uids) || [])]
    .filter((x) => typeof x === 'string' && x && x !== u);

  if (uids.length < MIN_AL_CREAR) throw new HttpsError('invalid-argument', 'sin-gente');
  if (uids.length > MAX_AL_CREAR) throw new HttpsError('invalid-argument', 'demasiados');

  const malo = nombreMalo(nombre);
  if (malo) throw new HttpsError('invalid-argument', `nombre:${malo}`);
  if (!MOODS.includes(mood)) throw new HttpsError('invalid-argument', 'mood');
  // Un grupo de un menor no puede ser de fiesta/after ni llamarse con alcohol.
  // El mundo se vuelve a leer más abajo para sellar el grupo; aquí va antes
  // del freno de ritmo para que un «no» no gaste un intento.
  if (!mundos.moodPermitido(await mundos.mundoDe(u), { base: mood, textos: [nombre] })) {
    throw new HttpsError('permission-denied', 'solo-adultos');
  }

  if (!(await dentroDelRitmo(`grupo_crear_${u}`, GRUPOS_POR_MINUTO))) {
    throw new HttpsError('resource-exhausted', 'demasiado-deprisa');
  }

  // ── SE CUENTA LO CREADO, Y CON UN CONTADOR QUE NO BAJA ────────────────
  //
  // Primero se conto por pertenencias actuales: **salirse liberaba el hueco**
  // mientras las invitaciones ya mandadas seguian vivas, y el ciclo crear →
  // invitar → salir no tenia fondo.
  //
  // Luego se conto por `grupos where creador == u`, que parecia la respuesta
  // obvia. **Tampoco vale, y lo destapo el propio barrido** (`grupos-spam.mjs`,
  // caso 2): si el atacante crea un grupo y se sale antes de que nadie acepte,
  // el grupo se queda sin miembros y `onMiembroGrupoBorrado` LO BORRA — que es
  // lo correcto, un grupo sin nadie no es de nadie — asi que la cuenta volvia a
  // cero. El agujero seguia abierto por otra puerta.
  //
  // Por eso es un contador aparte que solo sube. Vive en `contadoresGrupo/{uid}`
  // y no en `users`, que lo lee cualquier sesion, ni en `users/{u}/private`, que
  // lo escribe su dueño: aqui no hay `match` en las reglas, o sea denegado por
  // defecto para todo cliente. Solo lo toca este fichero.
  const mundoGrupo = await mundos.mundoDe(u);
  if (!mundoGrupo) throw new HttpsError('failed-precondition', 'sin-mundo');

  const contador = db.doc(`contadoresGrupo/${u}`);
  const yaCreados = ((await contador.get()).data() || {}).creados || 0;
  if (yaCreados >= MAX_GRUPOS_POR_PERSONA) {
    throw new HttpsError('resource-exhausted', 'demasiados-grupos');
  }

  const ref = db.collection('grupos').doc();
  await db.runTransaction(async (tx) => {
    tx.set(ref, {
      nombre,
      // Cuando y quien puso el nombre. Lo necesita la denuncia: sin esto, tres
      // denuncias viejas retirarian un nombre puesto DESPUES, que nadie ha
      // visto todavia. Mismo par que `fotoAt`/`fotoPor`.
      nombreAt: now(),
      nombrePor: u,
      mood,
      creador: u,
      admins: [],
      miembrosCount: 0, // lo sube `onMiembroGrupoCreado`, para no contarlo dos veces
      lastMessage: '',
      lastSender: null,
      lastUpdate: now(),
      unread: {},
      dormido: false,
      // El mundo del grupo es el de quien lo crea, y no cambia nunca.
      mundo: mundoGrupo,
      createdAt: now(),
    });
    // La pertenencia del creador se escribe aquí porque es quien lo ha pedido:
    // no se está metiendo a nadie. La de cualquier otro la escribe esa persona.
    tx.set(db.doc(`miembrosGrupo/${idMiembro(ref.id, u)}`), {
      grupoId: ref.id,
      uid: u,
      joinedAt: now(),
    });
    // Sube y no baja nunca. Ni al salirse, ni al borrarse el grupo.
    tx.set(contador, { creados: FieldValue.increment(1), ultimo: now() }, { merge: true });
  });

  // Y ahora las INVITACIONES, una por persona. Fuera de la transaccion a
  // proposito: si una falla (bloqueo), el grupo ya existe y las demas siguen.
  const quien = await nombreDeUsuario(u);
  await Promise.all(uids.map(async (otro) => {
    try {
      if (await bloqueadoEntre(u, otro)) return;
      // Del otro mundo, tampoco: en silencio, por lo mismo que lo de abajo.
      if ((await mundos.mundoDe(otro)) !== mundoGrupo) return;
      // Las tres puertas nuevas. Se salta en silencio, como el bloqueo: decir
      // «no se ha podido invitar a Fulano» es contar cosas de Fulano.
      if (!(await hayRelacion(u, otro))) return;
      if (await puertaCerrada(u, otro)) return;
      await db.doc(`invitacionesGrupo/${idMiembro(ref.id, otro)}`).set({
        grupoId: ref.id, de: u, para: otro, estado: 'pendiente',
        // El retrato entero: es lo unico que vera antes de decidir.
        nombre, mood, miembrosCount: 1, fotoUrl: null, descripcion: '',
        deNombre: quien, createdAt: now(),
      });
      await avisa(
        otro,
        { tipo: 'grupoInvitacion', grupoId: ref.id, nombre, deUser: u, deNombre: quien,
          text: `${quien} te ha invitado a ${nombre}` },
        `grupoInv_${otro}_${ref.id}`,
      );
    } catch (e) { /* uno que falla no se lleva por delante a los demas */ }
  }));

  return { grupoId: ref.id, invitados: uids.length };
});

// ── Invitar ─────────────────────────────────────────────────────────────────

/**
 * Invita a alguien. UNA INVITACIÓN ES UNA OFERTA, NO UNA ENTRADA: esto sólo
 * escribe el ofrecimiento; entrar es que la otra persona escriba su propia
 * pertenencia.
 *
 * Sella COPIAS de `nombre`, `mood` y `miembrosCount` dentro de la invitación. No
 * es duplicar por duplicar: quien la recibe no es miembro todavía, así que las
 * reglas no le dejan leer el grupo, y sin las copias la tarjeta no podría decir
 * ni a qué grupo le invitan. Mismo patrón que `autorPrivado` en las fotos.
 */
exports.invitarAGrupo = onCall(async (req) => {
  const u = exigeSesion(req);
  const grupoId = String((req.data && req.data.grupoId) || '');
  const aQuien = String((req.data && req.data.uid) || '');
  if (!grupoId || !aQuien || aQuien === u) throw new HttpsError('invalid-argument', 'datos');

  const grupo = await grupoDe(grupoId);
  if (!(await esMiembro(grupoId, u))) throw new HttpsError('permission-denied', 'no-eres-miembro');
  if (await esMiembro(grupoId, aQuien)) throw new HttpsError('already-exists', 'ya-esta');
  if (grupo.miembrosCount >= MAX_MIEMBROS) throw new HttpsError('resource-exhausted', 'lleno');
  if (await bloqueadoEntre(u, aQuien)) throw new HttpsError('permission-denied', 'bloqueado');
  if (await bloqueadoEntre(grupo.creador, aQuien)) throw new HttpsError('permission-denied', 'bloqueado');
  // Mismo mensaje que «sin relación» a propósito: decir «es de otro mundo»
  // sería contarle a quien invita la edad de esa persona.
  const mundoGrupo = await mundos.mundoDeGrupo(grupo);
  if (!mundoGrupo || (await mundos.mundoDe(aQuien)) !== mundoGrupo
      || (await mundos.mundoDe(u)) !== mundoGrupo) {
    throw new HttpsError('permission-denied', 'sin-relacion');
  }
  // La misma relacion que exige la pantalla, exigida aqui. Un grupo no es una
  // puerta de atras para escribirle a un desconocido.
  if (!(await hayRelacion(u, aQuien))) throw new HttpsError('permission-denied', 'sin-relacion');
  if (await puertaCerrada(u, aQuien)) throw new HttpsError('permission-denied', 'puerta-cerrada');
  if (!(await dentroDelRitmo(`grupo_invitar_${u}`, INVITACIONES_POR_MINUTO))) {
    throw new HttpsError('resource-exhausted', 'demasiado-deprisa');
  }
  if ((await db.doc(`vetadosGrupo/${idMiembro(grupoId, aQuien)}`).get()).exists) {
    throw new HttpsError('permission-denied', 'vetado');
  }

  // RECHAZAR CIERRA LA PUERTA. La invitación rechazada no se borra, y mientras
  // esté ahí nadie de este grupo puede volver a invitar a esta persona. Es lo
  // que corta el «te invito cuarenta veces» (`docs/grupos.md` §3.3).
  const invRef = db.doc(`invitacionesGrupo/${idMiembro(grupoId, aQuien)}`);
  const inv = await invRef.get();
  if (inv.exists && inv.data().estado === 'rechazada') {
    throw new HttpsError('permission-denied', 'rechazada');
  }

  const quien = await nombreDeUsuario(u);
  await invRef.set({
    grupoId,
    de: u,
    para: aQuien,
    estado: 'pendiente',
    ...(await retratoDelGrupo(grupo, u)),
    createdAt: now(),
  });
  await avisa(
    aQuien,
    { tipo: 'grupoInvitacion', grupoId, nombre: grupo.nombre, deUser: u, deNombre: quien,
      text: `${quien} te ha invitado a ${grupo.nombre}` },
    `grupoInv_${aQuien}_${grupoId}`,
  );
  return { ok: true };
});

/**
 * RECHAZAR CIERRA LA PUERTA A ESA PERSONA, no a ese grupo.
 *
 * Rechazar sigue siendo un `update` de quien recibe sobre su propia invitacion
 * (`estado: 'rechazada'`); esto es la consecuencia, y va en el servidor porque
 * el documento que escribe lo leen las comprobaciones de invitar y ningun
 * cliente puede tocarlo.
 *
 * La invitacion rechazada tampoco se borra: sigue cerrando ESE grupo. Las dos
 * cosas juntas son lo que corta el «te invito cuarenta veces», con el mismo
 * grupo o estrenando uno cada vez.
 */
exports.onInvitacionGrupoRechazada = onDocumentUpdated('invitacionesGrupo/{id}', async (event) => {
  const antes = event.data && event.data.before.data();
  const luego = event.data && event.data.after.data();
  if (!luego || luego.estado !== 'rechazada' || (antes && antes.estado === 'rechazada')) return;
  const { de, para } = luego;
  if (!de || !para) return;
  await db.doc(`rechazosGrupo/${idPar(de, para)}`).set({ de, para, at: now() }, { merge: true });
});

// ── Entradas y salidas ──────────────────────────────────────────────────────

exports.onMiembroGrupoCreado = onDocumentCreated('miembrosGrupo/{id}', async (event) => {
  const snap = event.data;
  if (!snap) return;
  const { grupoId, uid } = snap.data();
  if (!grupoId || !uid) return;

  const ref = db.doc(`grupos/${grupoId}`);
  const g = await ref.get();
  if (!g.exists) return snap.ref.delete();

  // LA SEGUNDA PUERTA DE LOS MUNDOS. Las reglas de `miembrosGrupo` ya exigen el
  // mundo del grupo, pero una pertenencia escrita por el SDK de admin (otra
  // invocable, la sala en vivo de `sesiones.js` cuando se enganche…) no pasa por
  // ellas. Se retira sin avisar a nadie ni escribir nada en el hilo.
  //
  // Se SUMA antes de borrarla, y no es un despiste: `onMiembroGrupoBorrado`
  // descuenta a todo el que sale, así que retirarla sin haberla contado dejaría
  // `miembrosCount` uno por debajo de la verdad.
  const mundoGrupo = await mundos.mundoDeGrupo(g.data());
  if (!mundoGrupo || (await mundos.mundoDe(uid)) !== mundoGrupo) {
    await ref.update({ miembrosCount: FieldValue.increment(1) }).catch(() => {});
    return snap.ref.delete();
  }

  // EL TOPE DE 30 lo aplica el servidor porque una regla no puede contar
  // documentos. Se comprueba en transacción y la pertenencia que sobra se borra
  // — igual que hace `onEtiquetaCreada` con el tope de 5 por historia.
  const lleno = await db.runTransaction(async (tx) => {
    const d = await tx.get(ref);
    const n = (d.data().miembrosCount || 0);
    if (n >= MAX_MIEMBROS && d.data().creador !== uid) return true;
    tx.update(ref, {
      miembrosCount: FieldValue.increment(1),
      // Entrar DESPIERTA el grupo: si estaba dormido vuelve a la lista de todos.
      dormido: false,
      [`unread.${uid}`]: 0,
    });
    return false;
  });
  if (lleno) return snap.ref.delete();

  // La invitación queda consumida.
  await db.doc(`invitacionesGrupo/${idMiembro(grupoId, uid)}`).delete().catch(() => {});

  // Y el «cuántos son» de las invitaciones que siguen abiertas, al día. Se
  // sellaba al invitar y ahí se quedaba: quien recibió la invitación el primer
  // día veía «1 persona» aunque dentro ya hubiera doce, y **cuántos son es la
  // mitad de la decisión de entrar**. Lo vi en el barrido, con un grupo de tres
  // que la invitación seguía contando como uno.
  await refrescaInvitaciones(grupoId,
    { miembrosCount: ((await ref.get()).data() || {}).miembrosCount || 0 });

  const grupo = (await ref.get()).data();
  const quien = await nombreDeUsuario(uid);

  // Entrar SÍ se ve, y salir no. No es incoherente: entrar es la decisión de
  // dejarse ver, y la sala necesita saber quién puede leer lo que se escribe.
  if (grupo.creador !== uid) {
    await sistema(grupoId, 'unido', quien, `${quien} se ha unido`);
  }

  // El aviso va SÓLO a quien manda, y colapsado. Avisar a los treinta de cada
  // entrada dejaría la bandeja inservible, que es justo lo que la pantalla de
  // Avisos existe para evitar.
  const jefes = [grupo.creador, ...(grupo.admins || [])].filter((x) => x && x !== uid);
  await Promise.all(jefes.map((j) => avisa(
    j,
    { tipo: 'grupoUnido', grupoId, nombre: grupo.nombre, deUser: uid, deNombre: quien,
      cuantos: FieldValue.increment(1), text: `${quien} se ha unido a ${grupo.nombre}` },
    `grupoUni_${j}_${grupoId}`,
  )));
});

exports.onMiembroGrupoBorrado = onDocumentDeleted('miembrosGrupo/{id}', async (event) => {
  const snap = event.data;
  if (!snap) return;
  const { grupoId, uid } = snap.data();
  if (!grupoId || !uid) return;

  const ref = db.doc(`grupos/${grupoId}`);
  const g = await ref.get();
  if (!g.exists) return;
  const grupo = g.data();

  // SALIR NO AVISA A NADIE. Ni mensaje en el hilo ni aviso: una salida que
  // grita no es una salida, es un cartel diciendo «me he ido de aquí», que es
  // justo lo que uno no quiere publicar cuando se va porque está incómodo.
  await ref.update({
    miembrosCount: FieldValue.increment(-1),
    admins: FieldValue.arrayRemove(uid),
    [`unread.${uid}`]: FieldValue.delete(),
  });

  await refrescaInvitaciones(grupoId,
    { miembrosCount: ((await ref.get()).data() || {}).miembrosCount || 0 });

  const quedan = await db.collection('miembrosGrupo').where('grupoId', '==', grupoId).get();

  // UN GRUPO SIN NADIE SE BORRA, con sus mensajes: ya no es de nadie.
  //
  // Y SE LLEVA SUS INVITACIONES PENDIENTES POR DELANTE, con sus avisos. Sin
  // esto, quien crea un grupo, invita a diez y se sale antes de que nadie
  // conteste deja a esas diez personas con una invitacion —y un aviso— a un
  // grupo QUE YA NO EXISTE: aceptarla no lleva a ninguna parte y la unica forma
  // de quitarsela de encima es rechazarla. Era la mitad silenciosa del ataque
  // que midio seguridad (10 grupos abandonados, 10 invitaciones vivas).
  if (quedan.empty) {
    const [msgs, invs] = await Promise.all([
      db.collection(`grupos/${grupoId}/mensajes`).get(),
      db.collection('invitacionesGrupo').where('grupoId', '==', grupoId).get(),
    ]);
    const lote = db.batch();
    msgs.docs.forEach((m) => lote.delete(m.ref));
    invs.docs.forEach((i) => {
      lote.delete(i.ref);
      lote.delete(db.doc(`notifications/grupoInv_${i.data().para}_${grupoId}`));
    });
    lote.delete(ref);
    return lote.commit();
  }

  // SI SE VA EL CREADOR, SE TRASPASA EL MANDO. La alternativa era cerrar el
  // grupo, y es peor: le daría a una persona un botón para destruir la
  // conversación de otras veintinueve. Hereda el administrador más antiguo y,
  // si no hay ninguno, el miembro más antiguo — y SE LE AVISA, porque heredar
  // una responsabilidad sin enterarte es injusto.
  if (grupo.creador === uid) {
    const vivos = quedan.docs
      .map((d) => ({ uid: d.data().uid, at: d.data().joinedAt }))
      .sort((a, b) => (a.at && a.at.toMillis ? a.at.toMillis() : 0) - (b.at && b.at.toMillis ? b.at.toMillis() : 0));
    const admins = (grupo.admins || []).filter((a) => a !== uid);
    const heredero = vivos.find((v) => admins.includes(v.uid)) || vivos[0];
    if (heredero) {
      await ref.update({ creador: heredero.uid, admins: FieldValue.arrayRemove(heredero.uid) });
      await avisa(
        heredero.uid,
        { tipo: 'grupoMando', grupoId, nombre: grupo.nombre,
          text: `Ahora administras ${grupo.nombre}` },
        `grupoMan_${heredero.uid}_${grupoId}`,
      );
    }
  }

  // El aviso agrupado de ese grupo ya no tiene sentido para quien se ha ido.
  await db.doc(`notifications/msggrupo_${uid}_${grupoId}`).delete().catch(() => {});
});

// ── Expulsar y el veto ──────────────────────────────────────────────────────

/**
 * Expulsar. Es la pieza más delicada del fichero, porque con varios
 * administradores un grupo puede convertirse en el arma de tres personas contra
 * una. Las tres barreras (`docs/grupos.md` §3.3):
 *
 *  · AL CREADOR NO LO EXPULSA NADIE. Es la asimetría que impide el golpe de
 *    estado: en otras apps tres personas se ponen de acuerdo y se quedan con el
 *    grupo de un cuarto.
 *  · UN ADMINISTRADOR NO TOCA A OTRO ADMINISTRADOR. Sólo el creador. El ataque
 *    coordinado se para siempre en el escalón de arriba.
 *  · EXPULSAR DEJA RASTRO A LA VISTA DE TODOS. Es lo único que hace que echar a
 *    alguien tenga coste social.
 *
 * Y el veto lo puede LEVANTAR el creador (`levantarVetoGrupo`): sin eso, una
 * expulsión injusta se quedaría sin arreglo posible dentro del grupo.
 */
exports.expulsarDeGrupo = onCall(async (req) => {
  const u = exigeSesion(req);
  const grupoId = String((req.data && req.data.grupoId) || '');
  const aQuien = String((req.data && req.data.uid) || '');
  const grupo = await grupoDe(grupoId);

  if (!manda(grupo, u)) throw new HttpsError('permission-denied', 'no-mandas');
  if (aQuien === grupo.creador) throw new HttpsError('permission-denied', 'al-creador-no');
  if (u !== grupo.creador && (grupo.admins || []).includes(aQuien)) {
    throw new HttpsError('permission-denied', 'admin-no-toca-admin');
  }
  if (!(await esMiembro(grupoId, aQuien))) throw new HttpsError('not-found', 'no-esta');

  const quien = await nombreDeUsuario(u);
  await db.doc(`vetadosGrupo/${idMiembro(grupoId, aQuien)}`).set({
    grupoId, uid: aQuien, por: u, at: now(),
  });
  // Borrar la pertenencia dispara `onMiembroGrupoBorrado`, que baja el contador
  // y no avisa a nadie — el aviso de esto lo damos aquí, que es distinto.
  await db.doc(`miembrosGrupo/${idMiembro(grupoId, aQuien)}`).delete();
  await sistema(grupoId, 'expulsado', quien, `Expulsado por ${quien}`);
  await avisa(
    aQuien,
    { tipo: 'grupoExpulsado', grupoId, nombre: grupo.nombre,
      text: `Ya no estás en ${grupo.nombre}` },
    `grupoExp_${aQuien}_${grupoId}`,
  );
  return { ok: true };
});

/** Sólo el creador levanta un veto. */
exports.levantarVetoGrupo = onCall(async (req) => {
  const u = exigeSesion(req);
  const grupoId = String((req.data && req.data.grupoId) || '');
  const aQuien = String((req.data && req.data.uid) || '');
  const grupo = await grupoDe(grupoId);
  if (grupo.creador !== u) throw new HttpsError('permission-denied', 'solo-el-creador');
  await db.doc(`vetadosGrupo/${idMiembro(grupoId, aQuien)}`).delete();
  return { ok: true };
});

// ── Administradores ─────────────────────────────────────────────────────────

exports.nombrarAdminGrupo = onCall(async (req) => {
  const u = exigeSesion(req);
  const grupoId = String((req.data && req.data.grupoId) || '');
  const aQuien = String((req.data && req.data.uid) || '');
  const grupo = await grupoDe(grupoId);
  if (!manda(grupo, u)) throw new HttpsError('permission-denied', 'no-mandas');
  if (!(await esMiembro(grupoId, aQuien))) throw new HttpsError('not-found', 'no-esta');
  if ((grupo.admins || []).length >= MAX_ADMINS) throw new HttpsError('resource-exhausted', 'tope-admins');
  await db.doc(`grupos/${grupoId}`).update({ admins: FieldValue.arrayUnion(aQuien) });
  const quien = await nombreDeUsuario(aQuien);
  await sistema(grupoId, 'admin', quien, `${quien} ahora administra`);
  await avisa(
    aQuien,
    { tipo: 'grupoAdmin', grupoId, nombre: grupo.nombre,
      text: `Ahora administras ${grupo.nombre}` },
    `grupoAdm_${aQuien}_${grupoId}`,
  );
  return { ok: true };
});

/** Quitar es SÓLO del creador: si un admin pudiera degradar a otro, tres se
 *  quedarían con el grupo de un cuarto en dos toques. */
exports.quitarAdminGrupo = onCall(async (req) => {
  const u = exigeSesion(req);
  const grupoId = String((req.data && req.data.grupoId) || '');
  const aQuien = String((req.data && req.data.uid) || '');
  const grupo = await grupoDe(grupoId);
  if (grupo.creador !== u) throw new HttpsError('permission-denied', 'solo-el-creador');
  await db.doc(`grupos/${grupoId}`).update({ admins: FieldValue.arrayRemove(aQuien) });
  return { ok: true };
});

// ── Renombrar ───────────────────────────────────────────────────────────────

exports.renombrarGrupo = onCall(async (req) => {
  const u = exigeSesion(req);
  const grupoId = String((req.data && req.data.grupoId) || '');
  const nombre = String((req.data && req.data.nombre) || '').trim();
  const grupo = await grupoDe(grupoId);
  if (!manda(grupo, u)) throw new HttpsError('permission-denied', 'no-mandas');
  const malo = nombreMalo(nombre);
  if (malo) throw new HttpsError('invalid-argument', `nombre:${malo}`);
  await db.doc(`grupos/${grupoId}`).update({
    nombre, nombreAt: now(), nombrePor: u,
    // Renombrar LIMPIA la marca de retirado: si te lo retiraron y pones otro que
    // pasa el filtro, el grupo vuelve a tener nombre y punto. Es lo mismo que
    // hace un mood retirado — desaparece y se puede poner otro.
    nombreRetiradoAt: FieldValue.delete(),
  });
  const quien = await nombreDeUsuario(u);
  await sistema(grupoId, 'renombrado', quien, `${quien} ha cambiado el nombre`);
  await refrescaInvitaciones(grupoId, { nombre });
  return { ok: true };
});

// ── La lista de caras ───────────────────────────────────────────────────────

/**
 * Quién está dentro. Va por invocable y no por consulta porque sin array
 * `miembros` un `list` sobre `miembrosGrupo` obligaría a la regla a hacer un
 * `exists` POR DOCUMENTO DEVUELTO: treinta accesos contra un tope de diez, o
 * sea la lista vacía. Es el mismo motivo por el que `radarLejano` es una
 * invocable. Aquí es un acceso y sin tope, y de paso no se reparten uids a
 * nadie que no esté dentro.
 */
exports.miembrosDeGrupo = onCall(async (req) => {
  const u = exigeSesion(req);
  const grupoId = String((req.data && req.data.grupoId) || '');
  if (!(await esMiembro(grupoId, u))) throw new HttpsError('permission-denied', 'no-eres-miembro');
  const grupo = await grupoDe(grupoId);
  const ms = await db.collection('miembrosGrupo').where('grupoId', '==', grupoId).get();
  const fichas = await Promise.all(ms.docs.map(async (d) => {
    const uid = d.data().uid;
    const s = await db.doc(`users/${uid}`).get();
    return {
      uid,
      // Nombre, foto y MOOD, y nada mas. Ni `lat`, ni `lng`, ni la ciudad:
      // dentro de un grupo no se enseña donde esta nadie (`docs/grupos.md`
      // §3.2). El mood si, y no es un capricho: es la moneda de moodi y la tira
      // de caras era el unico sitio de la app donde un avatar no lo llevaba.
      name: (s.exists && s.data().name) || '',
      photoUrl: (s.exists && s.data().photoUrl) || null,
      mood: moodVigente(s),
      esCreador: uid === grupo.creador,
      esAdmin: (grupo.admins || []).includes(uid),
    };
  }));
  // Y LOS PENDIENTES: invitados que aun no han contestado. Salen aqui y no por
  // una consulta del cliente porque la regla de `invitacionesGrupo` solo deja
  // leer las tuyas — abrirla a los miembros obligaria a un `exists` por
  // documento devuelto, o sea el tope de diez otra vez.
  const invs = await db.collection('invitacionesGrupo')
    .where('grupoId', '==', grupoId).where('estado', '==', 'pendiente').get();
  const pendientes = await Promise.all(invs.docs.map(async (d) => {
    const uid = d.data().para;
    const s = await db.doc(`users/${uid}`).get();
    return {
      uid,
      name: (s.exists && s.data().name) || '',
      photoUrl: (s.exists && s.data().photoUrl) || null,
      pendiente: true,
    };
  }));

  return { miembros: fichas, pendientes };
});

/**
 * ── A QUIEN CONOCES DE ESTE GRUPO ───────────────────────────────────────────
 *
 * Antes de aceptar una invitacion, la unica informacion era «nombre, mood y
 * cuantos son». Decidir con eso es decidir a ciegas: la pregunta real es
 * «¿quien hay ahi dentro?».
 *
 * Y esa pregunta NO se puede contestar entera: repartir los uids del grupo a
 * quien todavia no es miembro es justo lo que evita todo el §5.1 (el documento
 * del grupo no lleva la lista de miembros, y las reglas no dejan listarla).
 *
 * Lo que si se puede, y es lo que hace esto: **devolver solo a los que TU YA
 * CONOCES** — la interseccion entre los miembros del grupo y tus seguidos, tus
 * seguidores y tus conversaciones abiertas. Eso no revela a nadie nuevo: son
 * personas cuya existencia ya conoces y con las que ya tienes relacion. De un
 * grupo de treinta con un solo conocido, sabras que esta ese uno y nada mas.
 *
 * Se calcula AQUI y no en el cliente por la razon de siempre: el cliente no
 * puede leer los miembros del grupo, y darselos para que cruce seria darselos.
 *
 * Hace falta tener una invitacion pendiente (o ser miembro ya). Sin eso,
 * cualquiera preguntaria por cualquier grupo.
 */
exports.conocidosEnGrupo = onCall(async (req) => {
  const u = exigeSesion(req);
  const grupoId = String((req.data && req.data.grupoId) || '');
  if (!grupoId) throw new HttpsError('invalid-argument', 'datos');

  const [inv, miembro] = await Promise.all([
    db.doc(`invitacionesGrupo/${idMiembro(grupoId, u)}`).get(),
    esMiembro(grupoId, u),
  ]);
  const invitado = inv.exists && inv.data().estado === 'pendiente';
  if (!invitado && !miembro) throw new HttpsError('permission-denied', 'no-te-toca');

  // Con quien tengo relacion: a quien sigo, quien me sigue, y con quien hablo.
  const [sigo, meSiguen, chats] = await Promise.all([
    db.collection('follows').where('from', '==', u).get(),
    db.collection('follows').where('to', '==', u).get(),
    db.collection('chats').where('users', 'array-contains', u).get(),
  ]);
  const mios = new Set([
    ...sigo.docs.map((d) => d.data().to),
    ...meSiguen.docs.map((d) => d.data().from),
    ...chats.docs.flatMap((d) => (d.data().users || []).filter((x) => x !== u)),
  ]);

  const ms = await db.collection('miembrosGrupo').where('grupoId', '==', grupoId).get();
  const conocidos = ms.docs.map((d) => d.data().uid).filter((x) => x !== u && mios.has(x));

  // Tres caras y el numero. Mas no caben en una fila y tampoco hacen falta:
  // con «estan Ana y Bruno» ya se decide.
  const fichas = await Promise.all(conocidos.slice(0, 3).map(async (uid) => {
    const s = await db.doc(`users/${uid}`).get();
    return { uid, name: (s.exists && s.data().name) || '',
             photoUrl: (s.exists && s.data().photoUrl) || null };
  }));
  return { conocidos: fichas, total: conocidos.length };
});

/**
 * La FOTO del grupo. Solo quien manda.
 *
 * El fichero lo sube el cliente A SU PROPIA CARPETA (`users/{uid}/perfil/…`),
 * que es la unica que las reglas de Storage le dejan escribir y que ya se sirve
 * a cualquier sesion. Asi la foto de grupo **no necesita tocar
 * `storage.rules`**, que es un fichero que llevan otros.
 *
 * El precio, dicho: la foto vive colgada de quien la subio. Si esa persona
 * borra su cuenta algun dia, el fichero se ira con ella y el grupo se quedara
 * con su inicial de siempre — que es un fallo suave y visible, no una pantalla
 * rota. La forma limpia (una carpeta `grupos/{grupoId}/` con su regla) va en el
 * fragmento que se le pasa a quien lleva las reglas.
 */
exports.ponerFotoGrupo = onCall(async (req) => {
  const u = exigeSesion(req);
  const grupoId = String((req.data && req.data.grupoId) || '');
  const fotoUrl = req.data && req.data.fotoUrl;
  const fotoPath = req.data && req.data.fotoPath;
  const grupo = await grupoDe(grupoId);
  if (!manda(grupo, u)) throw new HttpsError('permission-denied', 'no-mandas');

  // Quitar la foto: se admite `null` a proposito. Una foto que no se puede
  // deshacer es una foto que nadie se atreve a poner.
  if (!fotoUrl) {
    await db.doc(`grupos/${grupoId}`).update({
      fotoUrl: FieldValue.delete(), fotoPath: FieldValue.delete(),
    });
    return { ok: true };
  }
  // La ruta tiene que caer en TU carpeta. Sin esto, un cliente hecho a mano
  // apuntaria la foto del grupo a un fichero ajeno — el mismo candado que ya
  // tienen las fotos del chat en `firestore.rules`.
  if (typeof fotoPath !== 'string' || !fotoPath.startsWith(`users/${u}/`)) {
    throw new HttpsError('invalid-argument', 'ruta');
  }
  // Y LA URL TIENE QUE SER LA DE ESA RUTA. Faltaba, y era el tercer campo de
  // texto libre que el cliente colaba entero (con `actor` y `mood`): `fotoUrl`
  // se guardaba tal cual y lo pinta un `Image.network` en treinta pantallas, o
  // sea que valia para apuntar la foto del grupo a cualquier servidor de fuera
  // —y, de paso, para que ese servidor viera entrar a los treinta—.
  //
  // No se comprueba el HOST, que cambia entre el emulador, la LAN y produccion:
  // se comprueba que la URL CONTIENE la ruta que ya se ha validado arriba, que
  // es como la construye `urlDe` en `data/fotos.dart`
  // (`.../o/<ruta codificada>?alt=media&token=…`). Ata la URL a la ruta sin
  // saber nada del dominio.
  if (typeof fotoUrl !== 'string' || !fotoUrl.includes(encodeURIComponent(fotoPath))) {
    throw new HttpsError('invalid-argument', 'url');
  }
  await db.doc(`grupos/${grupoId}`).update({
    fotoUrl, fotoPath, fotoPor: u, fotoAt: now(),
  });
  await refrescaInvitaciones(grupoId, { fotoUrl });
  return { ok: true };
});

// ── Mensajes ────────────────────────────────────────────────────────────────

exports.onMensajeGrupoCreado = onDocumentCreated('grupos/{grupoId}/mensajes/{mId}', async (event) => {
  const snap = event.data;
  if (!snap) return;
  const m = snap.data();
  const grupoId = event.params.grupoId;
  const ref = db.doc(`grupos/${grupoId}`);
  const g = await ref.get();
  if (!g.exists) return;
  const grupo = g.data();

  const ms = await db.collection('miembrosGrupo').where('grupoId', '==', grupoId).get();
  const uids = ms.docs.map((d) => d.data().uid);

  const autor = m.kind === 'system' ? null : m.sender;
  const quien = autor ? await nombreDeUsuario(autor) : '';

  // ── EL NOMBRE DE QUIEN ESCRIBE, SELLADO SIEMPRE ──────────────────────────
  //
  // El hilo lo necesita en cada burbuja y sin esto habria que ir a buscar la
  // ficha de treinta personas en cada repintado.
  //
  // ⚠️ Esto decia `if (autor && !m.actor)`, o sea «rellena solo si viene
  // vacio», y ESO ERA UN AGUJERO. Seguridad lo vio al aplicar las reglas de
  // responder: `actor` es lo que la gente LEE encima de cada burbuja, asi que un
  // `actor` puesto por el cliente que sobrevive es **un mensaje firmado con el
  // nombre de cualquiera** — el `sender` seguiria siendo el real, pero eso no lo
  // ve nadie. Se cerro quitando `actor` del `hasOnly`, y se cierra otra vez
  // aqui: se sobrescribe SIEMPRE, venga como venga.
  //
  // La leccion, que vale para todo el fichero: **un `hasOnly` es la lista de lo
  // que el cliente puede AFIRMAR, y un campo que el servidor rellena solo si
  // esta vacio es un campo que el cliente puede secuestrar llenandolo primero.**
  // Si un dato lo decide el servidor, el servidor lo escribe siempre; mirar
  // antes es dejar la puerta entornada para el dia que alguien toque la lista.
  if (autor) await snap.ref.update({ actor: quien });

  const cambios = {
    lastMessage: m.kind === 'system' ? '' : (m.text || ''),
    lastSender: autor,
    lastUpdate: now(),
    // Escribir DESPIERTA el grupo: vuelve a la lista de todos, arriba, sin que
    // nadie tenga que administrar nada.
    dormido: false,
  };
  for (const u of uids) {
    if (u !== autor) cambios[`unread.${u}`] = FieldValue.increment(1);
  }
  await ref.update(cambios);

  if (m.kind === 'system') return;

  // UN AVISO POR GRUPO, NO UNO POR MENSAJE: id determinista y `merge`, con la
  // cuenta en `cuantos`. Diez mensajes seguidos son una conversación, no diez
  // cosas que atender. Se va solo al abrir el grupo.
  // Quien lo tenga silenciado no recibe aviso. Se filtra AQUI y no en la
  // pantalla: un aviso que llega y se esconde al pintarlo ya ha sonado.
  const oyentes = [];
  for (const x of uids) {
    if (x === autor) continue;
    if (await silenciado(x, grupoId)) continue;
    oyentes.push(x);
  }
  await Promise.all(oyentes.map((x) => avisa(
    x,
    { tipo: 'grupoMensaje', grupoId, nombre: grupo.nombre, deUser: autor, deNombre: quien,
      mensaje: m.text || '', cuantos: FieldValue.increment(1),
      text: `${quien}: ${m.text || ''}` },
    `msggrupo_${x}_${grupoId}`,
  )));
});

/**
 * LA DESCRIPCION DEL GRUPO. Solo quien manda.
 *
 * Es **texto publico que ven treinta personas**, o sea exactamente el mismo caso
 * que el nombre: pasa por el filtro de palabras, no admite arrobas —«odiamos a
 * @ana» en una descripcion es el mismo ataque dirigido que en un titular— y es
 * **denunciable** con el mismo umbral (`onDenunciaGrupo`).
 *
 * Vacia = quitarla. Una descripcion que no se puede borrar es una descripcion
 * que nadie se atreve a escribir.
 */
exports.ponerDescripcionGrupo = onCall(async (req) => {
  const u = exigeSesion(req);
  const grupoId = String((req.data && req.data.grupoId) || '');
  const texto = String((req.data && req.data.descripcion) || '').trim();
  const grupo = await grupoDe(grupoId);
  if (!manda(grupo, u)) throw new HttpsError('permission-denied', 'no-mandas');

  if (!texto) {
    await db.doc(`grupos/${grupoId}`).update({
      descripcion: FieldValue.delete(),
      descripcionAt: FieldValue.delete(),
      descripcionPor: FieldValue.delete(),
      descripcionRetiradaAt: FieldValue.delete(),
    });
    await refrescaInvitaciones(grupoId, { descripcion: '' });
    return { ok: true };
  }
  if (texto.length > DESCRIPCION_MAX) throw new HttpsError('invalid-argument', 'descripcion:larga');
  if (texto.includes('@')) throw new HttpsError('invalid-argument', 'descripcion:arroba');
  if (moderacion.seRetira(moderacion.revisa(texto).nivel)) {
    throw new HttpsError('invalid-argument', 'descripcion:malsonante');
  }
  await db.doc(`grupos/${grupoId}`).update({
    descripcion: texto,
    descripcionAt: now(),
    descripcionPor: u,
    descripcionRetiradaAt: FieldValue.delete(),
  });
  await refrescaInvitaciones(grupoId, { descripcion: texto });
  return { ok: true };
});

// ── La denuncia alcanza la FOTO, el NOMBRE y la DESCRIPCION del grupo ───────

/** Ventana de la denuncia, la misma que en `denuncias.js`. */
const VENTANA_DENUNCIA_MS = 24 * 3600 * 1000;
/** Tope de documentos que se recorren buscando denuncias del mismo grupo. */
const TOPE_DENUNCIAS = 300;
const msDeTs = (t) => (t && typeof t.toMillis === 'function' ? t.toMillis() : 0);

/**
 * ── POR QUE ESTO TIENE QUE EXISTIR ──────────────────────────────────────────
 *
 * **Toda la moderacion de este proyecto vigila el TEXTO**: listas en cinco
 * idiomas, homoglifos, niveles, denuncias que retiran un mood del catalogo
 * comun. Y la foto de un grupo es un canal **igual de publico y sin vigilar**,
 * y mas dañino que una frase por una razon sencilla: **una imagen no hay que
 * leerla**. Esta delante antes de que decidas mirarla.
 *
 * Esto NO es moderacion automatica de imagenes —eso es un servicio de fuera y
 * hoy no toca—: es **poder retirarla rapido cuando alguien avisa**, con lo que
 * ya existe. El mismo umbral que retira un mood (`MINIMO_BASE`), la misma
 * ventana, y el mismo apunte en `moderacion` para que se pueda revisar despues.
 *
 * TRES DECISIONES DENTRO:
 *
 *  · **se borra tambien el FICHERO**, no solo el campo. La URL de descarga lleva
 *    su `token` y **se salta las reglas** (asi funciona Firebase, en el emulador
 *    y en produccion). Quien ya la tuviera guardada seguiria viendola para
 *    siempre: quitar el campo esconde la foto, borrar el fichero la retira;
 *  · **quien la puso se entera.** Si no, la vuelve a subir mañana sin saber por
 *    que desaparecio, y el aviso acaba siendo un juego del gato y el raton;
 *  · **no cuenta la denuncia de quien la subio.** Retirarse la foto de uno mismo
 *    es un boton, no una denuncia, y dejarla contar seria regalar un voto.
 *
 * El NOMBRE del grupo no se toca aqui, a proposito: ya pasa por el filtro de
 * palabras al crearlo y al renombrarlo. Le falta lo que a los moods les dio la
 * denuncia —un nombre que ofende SIN llevar ninguna palabra de la lista—, y esa
 * es la extension natural de esto; va en `docs/grupos.md` §8 con su recomendacion,
 * porque decidir que se hace con un grupo que se queda sin nombre es de producto.
 */
exports.onDenunciaGrupo = onDocumentCreated('reports/{id}', async (event) => {
  const d = event.data;
  if (!d || !d.exists) return;
  if (d.get('context') !== 'grupo') return;

  const grupoId = d.get('grupoId');
  const dequien = d.get('fromUser');
  if (!grupoId || !dequien) return;

  const ref = db.doc(`grupos/${grupoId}`);
  const g = await ref.get();
  if (!g.exists) return;
  const grupo = g.data();

  const hayFoto = !!(grupo.fotoUrl && grupo.fotoPath);
  const hayNombre = !!(grupo.nombre && grupo.nombre.trim());
  const hayDesc = !!(grupo.descripcion && grupo.descripcion.trim());
  if (!hayFoto && !hayNombre && !hayDesc) return; // nada publico que retirar

  const desde = Date.now() - VENTANA_DENUNCIA_MS;
  const todas = await db.collection('reports')
    .where('grupoId', '==', grupoId).limit(TOPE_DENUNCIAS).get();
  const denunciantes = new Set();
  for (const r of todas.docs) {
    if (r.get('context') !== 'grupo') continue;
    if (msDeTs(r.get('createdAt')) < desde) continue;
    const de = r.get('fromUser');
    if (de) denunciantes.add({ de, at: msDeTs(r.get('createdAt')) });
  }
  // ── SOLO CUENTAN LAS DENUNCIAS DE QUIEN ESTA DENTRO ─────────────────────
  //
  // La regla de `reports` no mira el `grupoId` —solo exige `fromUser == uid()` y
  // `targetUser != uid()`—, asi que sin esto tres cuentas que conozcan el id de
  // un grupo podrian retirarle la foto sin haber estado nunca dentro. Y no hace
  // falta ninguna regla nueva para cerrarlo: quien no es miembro **no puede ver
  // la foto**, asi que su denuncia no significa nada. Se comprueba aqui.
  //
  // Con tope: en el peor caso esto son lecturas, y el umbral son tres.
  const dentro = [];
  for (const x of [...denunciantes].slice(0, 25)) {
    if (await esMiembro(grupoId, x.de)) dentro.push(x);
  }

  /**
   * Los denunciantes que valen PARA ESTA COSA en concreto: los que estan dentro,
   * los que no la pusieron, y los que denunciaron DESPUES de que se pusiera.
   *
   * Lo ultimo importa: sin ello, tres denuncias de ayer por el nombre retirarian
   * la foto que se subio hoy y que nadie ha visto todavia. Cada cosa se juzga
   * por lo que se dijo de ella desde que existe.
   */
  const validosPara = (puestoAt, puestoPor) => {
    const v = new Set();
    for (const x of dentro) {
      if (x.de === puestoPor) continue;
      if (x.at < msDeTs(puestoAt)) continue;
      v.add(x.de);
    }
    return v;
  };

  const cambios = {};
  const apuntes = [];

  // ── LA FOTO ─────────────────────────────────────────────────────────────
  if (hayFoto) {
    const puso = grupo.fotoPor || grupo.creador;
    const v = validosPara(grupo.fotoAt, puso);
    if (v.size >= MINIMO_BASE) {
      Object.assign(cambios, {
        fotoUrl: FieldValue.delete(), fotoPath: FieldValue.delete(),
        fotoPor: FieldValue.delete(), fotoAt: FieldValue.delete(),
        fotoRetiradaAt: now(), fotoRetiradaPor: 'denuncia',
      });
      // El fichero, de verdad. Ver la cabecera: sin esto la foto sigue servida
      // a quien tenga la URL, que es cualquiera que la haya visto una vez.
      try {
        await getStorage().bucket(BUCKET).file(grupo.fotoPath).delete();
      } catch (e) { console.log(`borrar fichero ${grupo.fotoPath}: ${e.message}`); }
      apuntes.push({ campo: 'fotoGrupo', texto: null, uid: puso, quien: puso, v,
                     tipo: 'grupoFotoRetirada', frase: `Se ha retirado la foto de ${grupo.nombre}` });
    } else {
      console.log(`denuncias de la foto de ${grupoId}: ${v.size}/${MINIMO_BASE}`);
    }
  }

  // ── EL NOMBRE ───────────────────────────────────────────────────────────
  //
  // El nombre ya pasa por el filtro de palabras al crearlo y al renombrarlo,
  // pero le falta justo lo que a los moods les dio la denuncia: **lo que de
  // verdad ofende no suele llevar ninguna palabra de la lista**. Y aqui es un
  // texto que treinta personas ven en su lista de Chat.
  //
  // Se retira dejandolo VACIO, no escribiendo «Grupo»: la palabra la pone la
  // app en el idioma de quien mira. El servidor sella datos, no frases — es la
  // regla de todo el proyecto.
  if (hayNombre) {
    const puso = grupo.nombrePor || grupo.creador;
    const v = validosPara(grupo.nombreAt, puso);
    if (v.size >= MINIMO_BASE) {
      Object.assign(cambios, {
        nombre: '', nombreRetiradoAt: now(), nombreRetiradoPor: 'denuncia',
        // Se guarda el que era, como con los moods: sirve para revisarlo y para
        // que el apunte de dentro de un año se pueda juzgar.
        nombreRetirado: grupo.nombre,
      });
      apuntes.push({ campo: 'nombreGrupo', texto: grupo.nombre, uid: puso, quien: puso, v,
                     tipo: 'grupoNombreRetirado', frase: 'Se ha retirado el nombre del grupo' });
    } else {
      console.log(`denuncias del nombre de ${grupoId}: ${v.size}/${MINIMO_BASE}`);
    }
  }

  // ── LA DESCRIPCION ──────────────────────────────────────────────────────
  // Mismo caso que el nombre: texto publico que ven treinta personas, y el
  // filtro de palabras no caza lo que ofende sin usar ninguna de sus palabras.
  if (hayDesc) {
    const puso = grupo.descripcionPor || grupo.creador;
    const v = validosPara(grupo.descripcionAt, puso);
    if (v.size >= MINIMO_BASE) {
      Object.assign(cambios, {
        descripcion: FieldValue.delete(),
        descripcionRetiradaAt: now(),
        descripcionRetirada: grupo.descripcion,
      });
      apuntes.push({ campo: 'descripcionGrupo', texto: grupo.descripcion, uid: puso, quien: puso, v,
                     tipo: 'grupoDescripcionRetirada', frase: 'Se ha retirado la descripcion del grupo' });
    } else {
      console.log(`denuncias de la descripcion de ${grupoId}: ${v.size}/${MINIMO_BASE}`);
    }
  }

  if (!apuntes.length) return;
  await ref.update(cambios).catch((e) => console.log(`retirar de ${grupoId}: ${e.message}`));

  // Las invitaciones pendientes llevan una COPIA del nombre: si no se refresca,
  // el nombre retirado sigue vivo en la tarjeta de quien tenga una abierta.
  // Lo retirado tiene que irse TAMBIEN del retrato de las invitaciones
  // pendientes: si no, la foto o el nombre que acaban de retirarse siguen vivos
  // en la tarjeta de quien tenga una abierta, que es donde mas se ven.
  const limpia = {};
  if (cambios.nombre === '') limpia.nombre = '';
  if (cambios.fotoRetiradaAt) limpia.fotoUrl = null;
  if (cambios.descripcionRetiradaAt) limpia.descripcion = '';
  if (Object.keys(limpia).length) await refrescaInvitaciones(grupoId, limpia);

  for (const a of apuntes) {
    // Quien lo puso se entera, y puede poner otro enseguida (que volvera a
    // pasar por el filtro). Si no, lo vuelve a poner igual mañana sin saber
    // por que desaparecio, y esto acaba siendo el gato y el raton.
    if (a.quien) {
      await avisa(a.quien,
        { tipo: a.tipo, grupoId, nombre: grupo.nombre, text: a.frase },
        `${a.tipo}_${a.quien}_${grupoId}`);
    }
    await db.collection('moderacion').add({
      uid: a.uid || null, campo: a.campo, texto: a.texto, grupoId,
      nivel: 'denuncia', termino: null, idioma: null, retirado: true,
      denunciantes: [...a.v], minimo: MINIMO_BASE, at: now(),
    }).catch((e) => console.log(`apuntar denuncia: ${e.message}`));
    console.log(`${a.campo} retirado por denuncia (${a.v.size}/${MINIMO_BASE}) en ${grupoId}`);
  }
});

/**
 * BORRAR UN MENSAJE DEJA LA LISTA DE CHAT MINTIENDO, si nadie lo arregla.
 *
 * `grupos/{id}.lastMessage` es una COPIA del ultimo mensaje, y esa copia es lo
 * que pinta la fila del grupo en la lista de Chat. Al borrar el ultimo, la copia
 * se queda: la lista sigue enseñando la vista previa de algo que ya no existe, y
 * entrar al grupo y no encontrarlo es de las cosas que hacen dudar de si la app
 * ha borrado algo o no.
 *
 * Se recalcula leyendo el que ha quedado de ultimo. Si no queda ninguno, se
 * vacia — un grupo recien vaciado tiene que verse vacio.
 *
 * Y se baja el `unread` de quien todavia no lo habia leido: un mensaje que ya no
 * existe no puede seguir contando como pendiente. **No baja de cero**, que es la
 * clase de error que deja un contador negativo para siempre.
 */
exports.onMensajeGrupoBorrado = onDocumentDeleted('grupos/{grupoId}/mensajes/{mId}', async (event) => {
  const snap = event.data;
  if (!snap) return;
  const m = snap.data();
  const grupoId = event.params.grupoId;
  const ref = db.doc(`grupos/${grupoId}`);
  const g = await ref.get();
  if (!g.exists) return; // el grupo entero se ha borrado: no hay nada que cuadrar
  const grupo = g.data();

  const cambios = {};

  // ¿Era el ultimo? Se compara por AUTOR Y TEXTO y no por id, porque el
  // documento del grupo no guarda el id del ultimo mensaje. Si no coincide, el
  // borrado era uno de en medio y la vista previa sigue siendo buena.
  const eraElUltimo = grupo.lastSender === m.sender
    && (grupo.lastMessage || '') === (m.text || '');
  if (eraElUltimo) {
    const q = await db.collection(`grupos/${grupoId}/mensajes`)
      .orderBy('createdAt', 'desc').limit(1).get();
    const ahora = q.empty ? null : q.docs[0].data();
    Object.assign(cambios, {
      lastMessage: ahora && ahora.kind !== 'system' ? (ahora.text || '') : '',
      lastSender: ahora && ahora.kind !== 'system' ? ahora.sender : null,
    });
  }

  // El `unread` de quien no lo habia leido. `read` no se usa en los grupos —lo
  // leido se lleva por persona en `unread`— asi que se baja a todos menos al
  // autor, saturando en cero.
  const ms = await db.collection('miembrosGrupo').where('grupoId', '==', grupoId).get();
  for (const d of ms.docs) {
    const u = d.data().uid;
    if (!u || u === m.sender) continue;
    const n = ((grupo.unread || {})[u] || 0);
    if (n > 0) cambios[`unread.${u}`] = n - 1;
  }

  if (Object.keys(cambios).length) {
    await ref.update(cambios).catch((e) => console.log(`cuadrar tras borrado: ${e.message}`));
  }
});

// ── Los grupos dormidos ─────────────────────────────────────────────────────

/**
 * A los 30 días sin un solo mensaje, el grupo se duerme: sale de la lista de
 * Chat y se va al cajón de «Grupos dormidos». **No se borra nada y no se avisa a
 * nadie**, y se despierta solo en cuanto alguien escribe.
 *
 * Automático y no un botón de «archivar» a propósito: el botón lo usa el 3 % de
 * la gente y el problema —la lista llena de grupos muertos— lo tiene el 100 %.
 * Archivar a mano es una decisión que hay que tomar doce veces, una por grupo, y
 * justo por eso no se toma nunca. Ver `docs/grupos.md` §3.1.
 */
exports.dormirGrupos = onSchedule('every day 04:00', async () => {
  const corte = new Date(Date.now() - DIAS_PARA_DORMIR * 24 * 3600 * 1000);
  // ⚠️ TRAMPA DE FIRESTORE: en una consulta por desigualdad se DESCARTAN, sin
  // error, los documentos que no tienen el campo. Por eso `crearGrupo` escribe
  // siempre `dormido: false` y `lastUpdate` desde el primer segundo: un grupo
  // sin esos campos no se dormiría nunca y nadie se enteraría.
  const viejos = await db.collection('grupos')
    .where('lastUpdate', '<', corte)
    .where('dormido', '==', false)
    .limit(400)
    .get();
  if (viejos.empty) return;
  const lote = db.batch();
  viejos.docs.forEach((d) => lote.update(d.ref, { dormido: true }));
  await lote.commit();
});

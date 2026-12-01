/**
 * ── EL RESUMEN DEL MES ──────────────────────────────────────────────────────
 *
 * Los agregados sobre los que se monta «tu agosto». Diseño completo, tarjetas,
 * privacidad y decisiones tomadas: `docs/resumen-mensual.md`.
 *
 * Vive en su propio fichero por lo mismo que `etiquetas.js` y `arrobas.js`:
 * `index.js` lo tocan varios agentes a la vez y esto son dos disparadores y una
 * función que suma. Se engancha allí con un `require` y tres llamadas de una
 * línea dentro de disparadores que ya existían.
 *
 * POR QUÉ CONTADORES Y NO UN BARRIDO A FIN DE MES
 * ----------------------------------------------
 * No es que el barrido sea caro: es que NO FUNCIONA.
 *
 *  · Las historias se BORRAN a las 24 h (`caducarHistorias` en index.js, salvo
 *    `destacada`/`archivar`). La historia del día 3 no existe el día 30. Lo que
 *    no se cuente al publicarla no se puede contar después: no hay dónde.
 *  · `positions` escribe hasta una vez cada 20 segundos con la app abierta
 *    (`state.dart`: `distanceFilter: 5`, umbral de 8 m o 20 s) — unos 180
 *    documentos por hora y persona, entre 5.000 y 15.000 al mes por alguien que
 *    use la app un rato cada noche. Recorrer eso el día 1 para todo el mundo es
 *    un pico de lecturas evitable. Y además `positions` es ilegible por
 *    diseño, así que ninguna tarjeta puede salir de ahí (ver más abajo).
 *
 * Así, esto cuesta UNA escritura de más por cada cosa que ya se escribía, cero
 * lecturas históricas, y leer el resumen del mes es UNA lectura de UN
 * documento.
 *
 * DÓNDE SE GUARDA, Y POR QUÉ NO EN `private`
 * ------------------------------------------
 * `users/{uid}/resumen/{YYYY-MM}`, con una regla propia: `read: isSelf`,
 * `write: if false`. NO puede ir bajo `users/{uid}/private/**`, que hoy es
 * `allow read, write: if isSelf(u)`: ahí el propio usuario podría reescribirse
 * el resumen, y un resumen falsificable no es un resumen.
 *
 * LO QUE ESTE FICHERO NO GUARDA, Y NO ES UN OLVIDO
 * -----------------------------------------------
 *  · NADA de ubicación. Ni sitio, ni barrio, ni celda, ni coordenada. El
 *    resumen se comparte como imagen, y una tarjeta con «tu sitio favorito» es
 *    un mapa de la rutina de alguien publicado por él mismo. Strava publicó un
 *    mapa AGREGADO Y ANÓNIMO y con él se localizaron bases militares; con
 *    cuatro puntos se reidentifica al 95 % de la gente. Agregado no es anónimo.
 *  · NADA de terceros. Ni nombres, ni uids, ni «con quién coincidiste». Ese
 *    dato hoy no existe en moodi —«Cerca» se calcula en vivo en el móvil y
 *    nadie guarda quién estuvo cerca de quién— y crearlo sería construir un
 *    registro de co-ubicación entre personas, que es exactamente la pieza que
 *    esta app no tiene. NO SE AÑADE, ni siquiera agregado: un agregado se
 *    construye recorriendo el detalle, o sea que hay que haberlo guardado.
 *  · El REMITE de los corazones. `heartHits` lo lleva (`fromUser`) y la bandeja
 *    lo enseña a su receptor, pero aquí sólo se suma el TOTAL. En la bandeja lo
 *    ve una persona; en un PNG compartido lo ve internet.
 *
 * IDIOMA. Como todo lo demás del servidor: aquí se sellan CLAVES y NÚMEROS
 * (`after`, `2330`, `{dow: 6}`); la frase la monta la app en los cinco idiomas.
 * Ni una cadena de castellano sale de este fichero hacia Firestore.
 */
const { onDocumentCreated } = require('firebase-functions/v2/firestore');
const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');

const db = getFirestore();

/** Tope de claves distintas en los mapas de texto libre (frases, música). */
const TOPE_TEXTO = 20;

/**
 * El id del recuento que NO es de ningún mes: lo que llevas puesto desde
 * siempre. Vive en la misma subcolección `users/{uid}/resumen/` y por eso
 * hereda su regla tal cual —lee su dueño, escribe sólo el servidor— sin tocar
 * `firestore.rules`.
 *
 * No choca con ningún mes: los meses son `YYYY-MM` (`mesDe`), nunca la palabra
 * «total». Y nadie LISTA esta subcolección: todo el que la lee pide un id
 * concreto, así que un documento más no descuadra ningún resumen.
 */
const TOTAL = 'total';

/**
 * La FECHA que manda es la del servidor, no la del cliente.
 *
 * `repo.setMood()` escribe `createdAt` con `Timestamp.fromDate(now)` — el reloj
 * del móvil. Un reloj adelantado metería moods en el mes siguiente y un resumen
 * saldría con datos de un mes que aún no ha pasado. `event.time` lo pone el
 * propio disparador, así que el mes y la hora salen de ahí.
 */
function fechaDe(event, campo) {
  const t = event.data && event.data.get && event.data.get(campo);
  const delCliente = t && typeof t.toMillis === 'function' ? t.toMillis() : null;
  const delServidor = event.time ? Date.parse(event.time) : Date.now();
  // Se acepta la del cliente sólo si cae dentro de una holgura razonable hacia
  // atrás (los sembradores y las reposiciones sí fechan en el pasado a
  // propósito) y nunca por delante del servidor.
  if (delCliente && delCliente <= delServidor) return new Date(delCliente);
  return new Date(delServidor);
}

const mesDe = (d) => `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}`;

/**
 * La NOCHE a la que pertenece un instante, no el día de calendario.
 *
 * Un mood dura 8 h o hasta el amanecer, 06:00 (`moodExpiry`, `core/mood.dart`),
 * así que en moodi la unidad natural es la noche 06:00→06:00: lo que se pone a
 * las 02:00 del domingo es la noche del sábado. Contar por días partiría cada
 * salida en dos y «tu noche más larga» no encontraría ninguna.
 */
function nocheDe(d) {
  const n = new Date(d.getTime());
  if (n.getHours() < 6) n.setDate(n.getDate() - 1);
  return `${n.getFullYear()}-${String(n.getMonth() + 1).padStart(2, '0')}-${String(n.getDate()).padStart(2, '0')}`;
}

/** Claves de Firestore: ni vacías, ni con puntos, ni infinitas. */
const claveSegura = (s) => {
  // El punto va DENTRO de la lista aunque los mapas vayan anidados: una frase
  // como «hoy no. mañana» daría una clave con punto, y aunque el `set` la
  // guarde bien, cualquier lectura posterior con `get('frases.hoy no. mañana')`
  // la partiría por la mitad. Se sustituye por un espacio en el origen.
  const k = String(s).trim().replace(/[.$/[\]#]/g, ' ').slice(0, 60).trim();
  return k || '-';   // una clave vacía no existe en Firestore
};

/**
 * Suma en el resumen del mes de alguien. Idempotente no es —son incrementos—,
 * pero sí es a prueba de fichas que ya no están: si la cuenta se borró
 * (`deleteAccount`), el `set(..., {merge:true})` recrearía un documento
 * huérfano, así que se comprueba antes.
 */
async function sumar(uid, mes, campos) {
  if (!uid || !mes) return;
  try {
    const ficha = await db.doc(`users/${uid}`).get();
    if (!ficha.exists) return;
    await db.doc(`users/${uid}/resumen/${mes}`).set(campos, { merge: true });
  } catch (e) {
    // Un contador perdido no justifica reintentar un disparador entero. El
    // resumen es un extra: si falla una suma, el mes sale con un número de
    // menos, no se rompe nada de la app.
    console.log(`resumen ${mes} de ${uid}: ${e.message}`);
  }
}

/**
 * Recorta un mapa de texto libre que se haya desmadrado.
 *
 * `frases` y `musica` tienen claves que escribe la gente, así que el espacio no
 * tiene fondo: sin esto, alguien que cambie de frase cada noche acabaría con un
 * documento de miles de claves. Se deja el tope de las más repetidas, que es lo
 * único que la tarjeta usa. Corre sólo cuando el mapa ya pasó del tope, o sea
 * casi nunca.
 */
async function podar(ref, campo) {
  const s = await ref.get();
  const m = (s.exists && s.get(campo)) || {};
  const claves = Object.keys(m);
  if (claves.length <= TOPE_TEXTO * 2) return;
  const top = claves.sort((a, b) => m[b] - m[a]).slice(0, TOPE_TEXTO);
  const limpio = {};
  for (const k of top) limpio[k] = m[k];
  await ref.set({ [campo]: limpio }, { merge: true });
}

/**
 * PONER UN MOOD. La colección `moods` es el único historial de verdad que tiene
 * la app: no se purga nunca y guarda `{userId, mood, estado, createdAt}`.
 *
 * De aquí salen tres tarjetas: el mood dominante, la hora a la que sales y (con
 * `noches`) la noche más movida.
 */
exports.onMoodCreado = onDocumentCreated('moods/{id}', async (event) => {
  const d = event.data && event.data.data();
  if (!d || !d.userId || !d.mood) return;

  const cuando = fechaDe(event, 'createdAt');
  const mes = mesDe(cuando);
  const noche = nocheDe(cuando);

  // OJO: mapas ANIDADOS, no claves con punto.
  //
  // `set({merge:true})` NO interpreta los puntos como ruta de campo: con
  // `{'horas.12': increment(1)}` crea un campo que se LLAMA «horas.12», y el
  // documento acaba con una clave plana por cada hora en vez de un mapa
  // `horas`. (Los puntos sólo son ruta en `update()` y en `FieldPath`.) Medido
  // contra el emulador: la primera versión de esto escribió
  // `{"horas.12":1,"moods.after":1}` y la tarjeta no habría encontrado nada.
  // Anidado, el `merge` funde mapa con mapa y los `increment` van dentro.
  const campos = {
    moods: { [claveSegura(d.mood)]: FieldValue.increment(1) },
    horas: { [String(cuando.getHours()).padStart(2, '0')]: FieldValue.increment(1) },
    noches: { [noche]: { m: FieldValue.increment(1) } },
    // Los minutos van aparte del contador de horas porque la tarjeta enseña la
    // MEDIANA redondeada a la media hora, no la hora en punto: sin los minutos
    // «tus noches empiezan a las 23:00» sería siempre en punto y sonaría falso.
    // Y a la media hora, no al minuto, por lo que dice docs §5.3: una hora
    // exacta compartida en una imagen es un horario.
    minutos: { [cuando.getMinutes() < 30 ? '00' : '30']: FieldValue.increment(1) },
    actualizado: FieldValue.serverTimestamp(),
  };

  const frase = typeof d.estado === 'string' ? d.estado.trim() : '';
  if (frase) campos.frases = { [claveSegura(frase)]: FieldValue.increment(1) };

  await sumar(d.userId, mes, campos);
  if (frase) await podar(db.doc(`users/${d.userId}/resumen/${mes}`), 'frases').catch(() => {});

  // ── EL MISMO RECUENTO, PERO DE SIEMPRE ──────────────────────────────────
  //
  // El dueño (21-ago-2026): «aquí abajo han de salir por orden de más usado a
  // menos, en elegir el mood del Home». Para ordenar esa hoja hace falta saber
  // cuántas veces has puesto CADA frase, y el recuento de arriba está partido
  // por meses: sumarlos obligaría a listar la subcolección entera y a sumar a
  // mano cada vez que se abre la hoja — justo lo que no puede hacer una hoja
  // que tiene que aparecer al instante.
  //
  // Así que se lleva también un documento sin mes, [TOTAL], con la misma forma
  // y la misma poda. La hoja lo lee de UN `get` y ya viene hecho: contar al
  // publicar, no al mirar.
  //
  // NO se copian `noches`, `horas` ni `minutos`: en un documento que no acaba
  // nunca, `noches` sumaría una clave por cada noche de la vida de la cuenta.
  // Del total sólo interesa qué se pone, no cuándo.
  const siempre = { moods: campos.moods, actualizado: FieldValue.serverTimestamp() };
  if (frase) siempre.frases = { [claveSegura(frase)]: FieldValue.increment(1) };
  await sumar(d.userId, TOTAL, siempre);
  if (frase) await podar(db.doc(`users/${d.userId}/resumen/${TOTAL}`), 'frases').catch(() => {});

  // ── Y LO MISMO PARA EL PAÍS, POR MESES ──────────────────────────────────
  // Es lo que le falta a la tarjeta «Tú, After. España, Buen rollo»: los
  // documentos de `paises/{cc}` que escribe `recuentoPaises` son una FOTO DE
  // AHORA MISMO —quién tiene el mood vivo en este instante—, y la tarjeta
  // necesita el mes entero.
  //
  // Y por eso NO se acumula desde `recuentoPaises`: esa función corre cada 10
  // minutos sobre los moods vivos, así que sumar su foto a un contador mensual
  // contaría a la misma persona una vez por vuelta mientras le durase el mood
  // —seis veces por hora, y más cuanto más largo el mood—. El número diría
  // «duración», no «gente». Aquí, colgado de la CREACIÓN, un mood cuenta una
  // vez y sólo una, igual que en el agregado personal.
  await sumarPaisDelMes(d.userId, mes, d.mood);
});

/**
 * Suma un mood al recuento MENSUAL de su país.
 *
 * El país sale de `paisDerivado`, que lo resuelve `recuentoPaises` a ratos y
 * no en el momento de crear el mood. Si todavía no está, **este mood no se
 * cuenta y no se reintenta**: un país de menos en una media de miles no mueve
 * la tarjeta, y la alternativa —geocodificar aquí— metería una llamada de red
 * en el camino de crear un mood, que es lo más caliente de la app.
 *
 * Nunca tumba al que llama: esto es un extra de una tarjeta, y no puede
 * hacer que falle el agregado personal, que es el dato de verdad.
 */
async function sumarPaisDelMes(uid, mes, mood) {
  try {
    const u = await db.doc(`users/${uid}`).get();
    const cc = u.get('paisDerivado');
    if (!cc || typeof cc !== 'string') return;
    await db.doc(`paises/${cc}/meses/${mes}`).set({
      pais: cc,
      mes,
      moods: { [claveSegura(mood)]: FieldValue.increment(1) },
      total: FieldValue.increment(1),
      actualizado: FieldValue.serverTimestamp(),
    }, { merge: true });
  } catch (e) {
    console.log(`resumen: país del mes de ${uid}: ${e.message}`);
  }
}

/**
 * El mood que más se vio en tu país ese mes. Para la tarjeta de comparación.
 *
 * Devuelve `null` sin país, sin datos o **sin masa suficiente**: el umbral es
 * lo que separa «el mood de un país» de «el mood de los cuatro que había». Con
 * pocos, la frase sería un señalamiento con nombre de país.
 */
const MIN_PAIS_MES = 50;

async function paisDelMes(uid, mes) {
  try {
    const u = await db.doc(`users/${uid}`).get();
    const cc = u.get('paisDerivado');
    if (!cc) return null;
    const s = await db.doc(`paises/${cc}/meses/${mes}`).get();
    if (!s.exists) return null;
    const r = s.data();
    if ((r.total || 0) < MIN_PAIS_MES) return null;
    const t = top(r.moods);
    return t ? { pais: cc, mood: t.clave, total: r.total || 0 } : null;
  } catch (_) {
    return null;
  }
}

/**
 * PUBLICAR UNA HISTORIA. Es el único sitio donde se puede contar: a las 24 h
 * `caducarHistorias` borra el documento y con él se van su música, sus vistas y
 * sus me gusta. Sin este disparador, la tarjeta de la noche más movida no
 * sabría nunca cuántas historias hubo.
 *
 * Sólo `kind === 'historia'`: las fotos de perfil se crean y se reemplazan por
 * motivos que no son actividad de nadie.
 */
exports.onHistoriaCreada = onDocumentCreated('fotos/{id}', async (event) => {
  const d = event.data && event.data.data();
  if (!d || d.kind !== 'historia' || !d.userId) return;

  const cuando = fechaDe(event, 'createdAt');
  const mes = mesDe(cuando);

  const campos = {
    historias: FieldValue.increment(1),
    noches: { [nocheDe(cuando)]: { h: FieldValue.increment(1) } },
    actualizado: FieldValue.serverTimestamp(),
  };

  // La música se cuenta, pero la tarjeta NO se enciende todavía: hoy sólo 1 de
  // cada 18 historias lleva. Se guarda para poder mirar el ratio y encenderla
  // cuando pase del 30 %; una tarjeta que casi siempre sale vacía envejece mal
  // el resumen entero (docs §3.7).
  const titulo = typeof d.musicaTitulo === 'string' ? d.musicaTitulo.trim() : '';
  if (titulo) {
    campos.conMusica = FieldValue.increment(1);
    campos.musica = { [claveSegura(titulo)]: FieldValue.increment(1) };
  }

  await sumar(d.userId, mes, campos);
  if (titulo) await podar(db.doc(`users/${d.userId}/resumen/${mes}`), 'musica').catch(() => {});
});

/**
 * CORAZONES. Se llama desde `onHeartCreated` (index.js), que ya tiene delante
 * el par y el `revealAt` calculado.
 *
 * El recibido se apunta en el mes de su REVELADO, no en el de su creación. No
 * es un detalle: el retardo de `franjaDeRevelado` existe para que nadie pueda
 * atar «me ha subido el contador» con «esta persona me acaba de mirar». Si el
 * resumen lo fechara en la creación, el mes en que aparece la cifra
 * reintroduciría justo esa señal.
 *
 * `dados` y `recibidos` van a resúmenes de personas distintas y ninguno lleva
 * remite: el de quien lo dio no dice a quién, y el de quien lo recibe no dice
 * de quién.
 */
exports.corazon = async function corazon({ fromUser, toUser, revealAt }) {
  const ahora = new Date();
  if (fromUser) await sumar(fromUser, mesDe(ahora), { corazonesDados: FieldValue.increment(1) });
  if (toUser) {
    const rev = revealAt && typeof revealAt.toMillis === 'function' ? new Date(revealAt.toMillis()) : ahora;
    await sumar(toUser, mesDe(rev), { corazonesRecibidos: FieldValue.increment(1) });
  }
};

/**
 * SEGUIDORES NUEVOS. Se llama desde `sumarSeguimiento` (index.js) sólo cuando
 * suma: perder un seguidor no descuenta aquí. Un contador de resumen que baja
 * convertiría el resumen en un marcador, y además dejaría el mes en falso si
 * alguien te sigue en enero y te deja de seguir en marzo.
 */
exports.seguidor = async function seguidor(toUid) {
  await sumar(toUid, mesDe(new Date()), { seguidoresNuevos: FieldValue.increment(1) });
};

// Se exportan también para el guión de cierre de mes y para las pruebas.
exports._mesDe = mesDe;
exports._nocheDe = nocheDe;

// ── SERVIR EL RESUMEN ───────────────────────────────────────────────────────

/** Umbral: por debajo NO hay resumen. Ver docs §5.5. */
const MIN_MOODS = 5;
const MIN_NOCHES = 3;

/** El más repetido de un mapa `{clave: veces}`, o null. */
function top(m) {
  const e = Object.entries(m || {});
  if (!e.length) return null;
  e.sort((a, b) => b[1] - a[1]);
  return { clave: e[0][0], veces: e[0][1] };
}

/**
 * La HORA a la que sale, en mediana y redondeada a la media hora.
 *
 * Dos decisiones dentro, y las dos se notan si faltan:
 *
 *  1. MEDIANA, no media: una noche que arranca a las seis de la mañana
 *     desplaza la media y deja de describir a nadie.
 *  2. El eje se ROTA a «horas desde las 06:00» antes de ordenar. Las noches
 *     cruzan la medianoche, así que en el eje 0-23 las horas {23, 00, 01} se
 *     ordenan {00, 01, 23} y la mediana sale 01:00 cuando la noche empezó a
 *     las 23. Las 06:00 son el mismo corte que usa `moodDawn` en la app.
 */
function horaPunta(horas, minutos) {
  const lista = [];
  for (const [h, n] of Object.entries(horas || {})) for (let i = 0; i < n; i += 1) lista.push(Number(h));
  if (!lista.length) return null;
  lista.sort((a, b) => ((a + 18) % 24) - ((b + 18) % 24));
  const h = lista[Math.floor(lista.length / 2)];
  const m = (top(minutos) || { clave: '00' }).clave;
  return h * 100 + (m === '30' ? 30 : 0);          // 2330 = 23:30
}

/**
 * DEVUELVE TU RESUMEN DEL MES. Claves y números; ni una frase.
 *
 * POR QUÉ UNA CALLABLE Y NO LEER EL DOCUMENTO DESDE LA APP
 * -------------------------------------------------------
 * Porque el documento no es lo que se enseña: hay que sacar de él la moda, la
 * mediana y el umbral, y eso no se hace en cinco pantallas distintas. Y porque
 * así el umbral lo decide el servidor: si lo decidiera el cliente, «no tienes
 * resumen» sería un `if` que se puede saltar.
 *
 * LA COMPROBACIÓN VA AQUÍ AUNQUE LA REGLA YA LA HAGA. El Admin SDK **se salta
 * las reglas de Firestore**: dentro de esta función `users/{u}/resumen/{mes}`
 * se lee con permisos totales, así que la regla `read: if isSelf(u)` no protege
 * NADA de lo que pase aquí dentro. Si esto aceptara un `uid` por parámetro,
 * cualquiera pediría el resumen de cualquiera y la regla ni se enteraría. Por
 * eso el uid sale SIEMPRE de `req.auth` y no se acepta ninguno de fuera.
 */
exports.miResumen = onCall(async (req) => {
  const uid = req.auth && req.auth.uid;
  if (!uid) throw new HttpsError('unauthenticated', 'Necesitas iniciar sesión.');

  const mes = String((req.data && req.data.mes) || '').trim();
  if (!/^\d{4}-(0[1-9]|1[0-2])$/.test(mes)) throw new HttpsError('invalid-argument', 'mes inválido.');

  const s = await db.doc(`users/${uid}/resumen/${mes}`).get();
  if (!s.exists) return { hay: false, motivo: 'sinDatos', mes };
  const r = s.data();

  const nMoods = Object.values(r.moods || {}).reduce((a, b) => a + b, 0);
  const noches = Object.entries(r.noches || {});
  if (nMoods < MIN_MOODS || noches.length < MIN_NOCHES) {
    // «No llegas» NO lleva las cifras: un resumen recortado que te dice cuánto
    // te ha faltado es el reproche que este diseño evita a propósito.
    return { hay: false, motivo: 'pocoUso', mes };
  }

  const moodTop = top(r.moods);
  const fraseTop = top(r.frases);
  const nocheTop = noches
    .map(([n, v]) => ({ n, total: (v.m || 0) + (v.h || 0), m: v.m || 0, h: v.h || 0 }))
    .sort((a, b) => b.total - a.total)[0];

  return {
    hay: true,
    mes,
    // El mood es una CLAVE del catálogo de seis; la app la pinta con su emoji,
    // su color y su nombre traducido.
    moodTop: moodTop.clave,
    moodVeces: moodTop.veces,
    moodsTotal: nMoods,
    // La frase es texto del usuario: viaja tal cual, no se traduce nunca.
    frase: fraseTop ? fraseTop.clave : null,
    fraseVeces: fraseTop ? fraseTop.veces : 0,
    horaPunta: horaPunta(r.horas, r.minutos),
    // De la noche sale el DÍA DE LA SEMANA y los números, nunca la fecha: una
    // fecha exacta en una imagen compartida es un horario (docs §5.3).
    nocheDow: nocheTop ? new Date(`${nocheTop.n}T12:00:00Z`).getUTCDay() : null,
    nocheCosas: nocheTop ? nocheTop.total : 0,
    nochesTotal: noches.length,
    corazones: r.corazonesRecibidos || 0,
    historias: r.historias || 0,
    generadoAt: r.generadoAt && r.generadoAt.toMillis ? r.generadoAt.toMillis() : null,
    // El mood de tu país ese mes, o `null`. La tarjeta de comparación se
    // esconde entera con `null`: sin masa detrás no hay frase que valga.
    // No hace falta regla de Firestore para esto — `paises/{cc}/meses/{mes}`
    // lo lee el SDK de admin aquí dentro y el cliente no lo toca nunca.
    pais: await paisDelMes(uid, mes),
  };
});

/**
 * ¿HAY QUE ENSEÑARLO EN LA TIRA DE HISTORIAS? Y si sí, ¿el de qué mes?
 *
 * En Ajustes el resumen está siempre; esto es lo otro: que APAREZCA delante,
 * como algo que acaba de llegar. Y por eso tiene reglas propias.
 *
 * CUÁNTO SE QUEDA: [DIAS_EN_TIRA] días **desde que se generó**, no «los
 * primeros días del mes». Contar por días de calendario deja fuera a quien no
 * abrió la app esa semana —se pierde su resumen sin haberlo visto nunca— y
 * además ata la ventana a un cierre mensual que todavía no corre. Contando
 * desde `generadoAt`, cada uno tiene sus días completos.
 *
 * SIN `generadoAt`, NO SALE. Es deliberado: los agregados se escriben solos
 * mientras el mes corre, así que un agregado a medias NO es un resumen
 * cerrado. La marca la pone quien cierra el mes. Ante la duda, no aparecer:
 * con el umbral, cuatro de cada cinco personas no tienen resumen, y una
 * entrada de más en la tira de quien no lo tiene es peor que una de menos.
 *
 * QUÉ MES: se mira el anterior y luego el actual, y gana **el más recién
 * generado**. En marcha el que sale es el del mes que acaba de cerrar; que
 * mire también el actual es lo que permite enseñar uno recién cerrado a mano
 * sin esperar al día 1.
 */
const DIAS_EN_TIRA = 7;

exports.resumenParaTira = onCall(async (req) => {
  const uid = req.auth && req.auth.uid;
  if (!uid) throw new HttpsError('unauthenticated', 'Necesitas iniciar sesión.');

  const ahora = new Date();
  const anterior = new Date(ahora.getFullYear(), ahora.getMonth() - 1, 1);
  const corte = ahora.getTime() - DIAS_EN_TIRA * 24 * 3600e3;

  let mejor = null;
  // El último mes CERRADO, sin mirar la ventana. No es para la tira: es para
  // que la fila de Ajustes sepa qué abrir. Abría siempre el mes en curso, y
  // eso significa que el 10 de septiembre —con la entrada de la tira ya
  // caducada— te enseñaba un septiembre a medias en vez del agosto que venías
  // a volver a ver. La tira caduca a propósito; la puerta de repuesto no
  // puede caducar con ella o no es una puerta.
  let ultimoMes = null;
  for (const d of [anterior, ahora]) {
    const mes = mesDe(d);
    const s = await db.doc(`users/${uid}/resumen/${mes}`).get();
    if (!s.exists) continue;
    const r = s.data();
    const gen = r.generadoAt && r.generadoAt.toMillis ? r.generadoAt.toMillis() : null;
    if (!gen) continue;

    // El umbral se vuelve a comprobar AQUÍ. No basta con que exista el
    // documento: si no llega, no hay entrada en la tira — ni apagada, ni con
    // un «este mes no hay». A quien no le toca, no le sale nada.
    const nMoods = Object.values(r.moods || {}).reduce((a, b) => a + b, 0);
    const noches = Object.keys(r.noches || {}).length;
    if (nMoods < MIN_MOODS || noches < MIN_NOCHES) continue;

    // Pasa el umbral y está cerrado: sirve como puerta de repuesto aunque ya
    // no salga en la tira.
    ultimoMes = mes;

    // Para la TIRA, además, tiene que estar dentro de la ventana.
    if (gen < corte) continue;
    if (!mejor || gen > mejor.generadoAt) {
      mejor = { hay: true, mes, generadoAt: gen, moodTop: (top(r.moods) || {}).clave || null };
    }
  }
  return { ...(mejor || { hay: false }), ultimoMes };
});

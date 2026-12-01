/**
 * ── EL CATÁLOGO DE MOODS, ORDENADO POR USO ─────────────────────────────────
 *
 * Dos cosas que son la misma pieza:
 *
 *  1 · `recuentoCatalogo` — cuántas veces se ha ELEGIDO cada frase, para poder
 *      ordenar el catálogo de más usada a menos.
 *  2 · `onMoodRetirado` — la retirada EN CALIENTE: cuando un texto se retira,
 *      quitarlo también de las fichas que ya lo llevan puestas. Sin esto, un
 *      catálogo común es una forma de repartir un mood retirado.
 *
 * Van juntas porque abrir el catálogo exige las dos: la primera es lo que hace
 * que ordenarlo signifique algo, y la segunda es lo que hace que se pueda abrir
 * sin que sea un problema. El diseño entero —incluidas las condiciones que
 * BLOQUEAN la apertura— está en `docs/catalogo-moods.md`.
 *
 * ── POR QUÉ SE CUENTA EL REGISTRO Y NO QUIÉN LO LLEVA PUESTO ──────────────
 *
 * La primera idea era contar los moods VIVOS, que es lo que ya hace
 * `recuentoPaises`. No sirve, y con números: hay 1.540 frases en el catálogo y
 * en el mejor momento del día hay 41 personas con un mood puesto. Aunque las 41
 * eligieran una distinta, se cubriría el 2,7 % del catálogo y todas las filas
 * valdrían 1. Ordenar por eso no es ordenar: es barajar.
 *
 * Lo que sí dice algo es cuántas veces se ha elegido cada frase A LO LARGO DEL
 * TIEMPO. Y eso ya está escrito: `moods/` es un registro de altas —una fila por
 * cada `setMood`, con `mood`, `estado` y `createdAt`—, así que no hay que
 * montar ningún contador nuevo.
 *
 * ── Se RECALCULA sobre una ventana, no se acumula ─────────────────────────
 * Por lo mismo que el recuento por país, y aquí con más razón: un `increment`
 * por cada mood puesto es un documento caliente por familia, y los disparadores
 * son al-menos-una-vez. Recalcular sobre una ventana cerrada de [DIAS_VENTANA]
 * días es idempotente por construcción —no arrastra nada— y además hace que el
 * orden sea el de AHORA y no el de siempre: una frase de Nochevieja no puede
 * quedarse en lo alto de la lista todo enero.
 *
 * ── La trampa de la desigualdad, otra vez ─────────────────────────────────
 * La ventana se pide con `where('createdAt', '>=', desde)`, y Firestore descarta
 * en una desigualdad los documentos QUE NO TIENEN EL CAMPO, sin dar ningún
 * error. Un apunte sin `createdAt` no se puede situar en el tiempo, así que no
 * se puede contar; pero **se cuentan aparte y se dicen en el registro** en vez
 * de desaparecer en silencio, que es como esto muerde.
 *
 * ── EL LÍMITE QUE HAY QUE SABER ───────────────────────────────────────────
 * Cada vuelta lee la ventana entera. Con el volumen de hoy es gratis; el día que
 * la ventana pase de [TOPE_APUNTES] apuntes, esto hay que trocearlo en cubos
 * diarios (calcular el día de AYER —que ya está cerrado y no cambia— y sumar los
 * últimos 90 cubos). Se avisa en el registro para que se note ahí y no en la
 * factura. El diseño del troceo está en `docs/catalogo-moods.md` §4.
 */
const { onDocumentCreated } = require('firebase-functions/v2/firestore');
const { onSchedule } = require('firebase-functions/v2/scheduler');
const { getFirestore, FieldValue, Timestamp } = require('firebase-admin/firestore');

// El filtro de palabras. Se usa para dos cosas en el recuento, las dos en el
// mismo sitio (ver «EL ESCAPARATE» más abajo): volver a pasar por el filtro lo
// que ya está en el catálogo, y separar lo que se puede usar de lo que además
// se puede recomendar. Ver `docs/moderacion.md` §10.
const { revisa, seRetira } = require('./moderacion');

const db = getFirestore();
const ahora = () => FieldValue.serverTimestamp();

/** Cuántos días entran en el recuento. */
const DIAS_VENTANA = 90;
/** Por encima de esto, toca trocear en cubos diarios (ver la cabecera). */
const TOPE_APUNTES = 200000;
/** Cuántas frases del catálogo se guardan por familia. */
const TOPE_FRASES = 400;
/** Cuántos moods inventados se guardan como candidatos por familia. */
const TOPE_PROPIOS = 100;

/**
 * ── CUÁNDO EL ORDEN POR USO SIGNIFICA ALGO (y cuándo es una promesa vacía) ─
 *
 * Un recuento pequeño no es un orden: es ruido con pinta de orden. Si dos
 * frases van 3 a 2, la de 2 puede perfectamente ser la más usada — el error
 * típico de un recuento de k es del orden de √k, así que con k=3 el error es
 * mayor que la diferencia.
 *
 * Para distinguir de verdad a dos vecinas de la lista hace falta que la
 * diferencia supere ese error, y eso pide del orden de **30 usos** en las que
 * están arriba. Con 1.540 frases y el reparto típico —la cabeza se lleva la
 * mayor parte—, eso son:
 *
 *   · unas 7.500 elecciones en la ventana (≈ 85 al día) para que la CABEZA de
 *     la lista —las 100 primeras— esté bien ordenada;
 *   · del orden de 50.000 para ordenar el catálogo ENTERO, cola incluida.
 *
 * Hoy el registro entero tiene decenas de apuntes. O sea que ordenar por uso
 * ahora mismo sería inventarse un orden y presentarlo como si midiera algo.
 *
 * Por eso cada familia sale marcada con `fiable`. Mientras sea `false`, la
 * pantalla tiene que seguir enseñando el ORDEN DEL CATÁLOGO —que no es
 * arbitrario: está repartido a mano por familia y por momento del día— y no
 * éste. No es un apaño: es la diferencia entre decir «esto es lo que más se
 * lleva» y decirlo sin que sea verdad.
 */
const MINIMO_FIABLE = 7500;

/**
 * ── (b) ENTRAR EN EL CATÁLOGO NO ES AUTOMÁTICO ────────────────────────────
 *
 * Un mood inventado NO pasa a ser adoptable por haberse usado mucho. Esto sólo
 * calcula CANDIDATOS y los marca `apto`; publicarlos es un paso aparte y con
 * repaso humano (`docs/catalogo-moods.md` §3).
 *
 * El umbral se mide en AUTORES DISTINTOS y no en veces usado, y la diferencia
 * es todo: una persona que se pone el mismo texto cincuenta veces no ha
 * demostrado nada, y cinco personas distintas sí. Contar usos invitaría a que
 * uno solo empujara su frase al catálogo común.
 */
const MINIMO_AUTORES = 5;

/** Las seis familias. Un mood inventado cuelga de una de ellas (`base`). */
const FAMILIAS = ['conocer_gente', 'fiesta', 'relax', 'after', 'buen_rollo', 'no_molestar'];

/**
 * ── EL ESCAPARATE: usable no es lo mismo que recomendable ───────────────────
 *
 * El filtro de palabras tiene un nivel, `dudoso`, para las palabras que son un
 * insulto en un país y una palabra corriente en otro: `concha`, `coger`,
 * `culo`, `pija`. **No se bloquean**, y esa decisión no se toca: bloquearlas es
 * censurar a media Hispanoamérica por hablar su idioma.
 *
 * Pero a 500 m y en un catálogo común no significan lo mismo. A 500 m quien lo
 * lee está donde quien lo escribe, y comparte su idioma; en una lista que ve
 * todo el mundo, ponerlas **en el escaparate** —en «los moods de hoy», en lo
 * que se enseña por defecto— es la app recomendándoselas a alguien que las lee
 * de otra manera. Una cosa es dejar que exista y otra es empujarla.
 *
 * De ahí `promocionable`. Quien construya «los moods de hoy» o cualquier lista
 * por defecto **tiene que filtrar por `promocionable !== false`**; quien busque
 * o adopte un mood concreto, no.
 *
 * Y de paso, la misma pasada hace algo que sólo se puede hacer aquí: **volver a
 * pasar por el filtro lo que ya estaba dentro**. Las listas se amplían — es su
 * naturaleza— y un texto que entró limpio hace dos meses puede no serlo hoy.
 * `ponerMoodPropio` sólo mira lo que entra; esto mira lo que ya está.
 *
 * OJO: al documento va **sólo el booleano, nunca el nivel**. `catalogo/{fam}`
 * lo lee cualquier cliente, y publicar «esta frase es `dudoso`» sería repartir
 * la lista de palabras — o sea, el manual de evasión.
 */
const cajon = () => ({ frases: new Map(), propios: new Map(), total: 0 });

exports.recuentoCatalogo = onSchedule('every 24 hours', async () => {
  const desde = Timestamp.fromMillis(Date.now() - DIAS_VENTANA * 24 * 3600 * 1000);
  const porFamilia = new Map(FAMILIAS.map((f) => [f, cajon()]));
  const de = (f) => {
    if (!porFamilia.has(f)) porFamilia.set(f, cajon());
    return porFamilia.get(f);
  };

  // ── 1 · Las frases DEL CATÁLOGO, del registro de moods ───────────────────
  //
  // Se cuenta por el TEXTO y no por una clave, porque hoy el texto ES el
  // identificador: `estados.dart` lo dice y por eso el catálogo está en
  // castellano a propósito, sin traducir — traducirlo rompería los perfiles ya
  // guardados. El día que se haga la migración a ids estables (docs/i18n.md §7)
  // hay que cambiar esta línea y sólo esta.
  const apuntes = await db.collection('moods').where('createdAt', '>=', desde)
    .limit(TOPE_APUNTES).get();
  for (const d of apuntes.docs) {
    const fam = d.get('mood');
    if (typeof fam !== 'string' || !fam) continue;
    const c = de(fam);
    c.total += 1;
    const frase = (d.get('estado') || '').trim();
    if (!frase) continue;                       // mood a secas: cuenta en total y ya
    const k = frase.slice(0, 80);
    c.frases.set(k, (c.frases.get(k) || 0) + 1);
  }

  // ── 2 · Los moods INVENTADOS por la gente ────────────────────────────────
  //
  // Van en su propia colección y no en `moods/` a propósito: `moods/` lo
  // consume además el resumen mensual (`resumen.js`), donde una fila es «has
  // puesto un mood» y cuenta para tus horas y tus noches. Un mood propio NO
  // renueva la caducidad ni sube `moodsCount` —está decidido así en
  // `repo.dart`—, así que meterlo ahí le inflaría a cada uno su resumen.
  //
  // Y aquí está lo que hay que contar con ello DESDE EL PRINCIPIO: estos son
  // los que van a poder entrar en el catálogo público.
  let sinFecha = 0;
  const propios = await db.collection('moodsPropios').where('createdAt', '>=', desde)
    .limit(TOPE_APUNTES).get();
  for (const d of propios.docs) {
    const fam = d.get('base');
    const clave = d.get('clave');
    const texto = d.get('texto');
    const autor = d.get('userId');
    if (typeof fam !== 'string' || !clave || !texto) continue;
    const c = de(fam);
    c.total += 1;
    const p = c.propios.get(clave) || { texto, cuantos: 0, autores: new Set() };
    p.cuantos += 1;
    // ── (d) EL AUTOR NO VIAJA CON EL MOOD ─────────────────────────────────
    // El uid entra en un Set que sólo sirve para CONTAR cuántas personas
    // distintas lo han usado, y ese Set no sale de esta función: al documento
    // va un número. Si el autor viajara con el mood, el catálogo dejaría de ser
    // una lista de frases y sería un directorio de personas — y para quien
    // escribe algo que luego se hace popular, una diana.
    if (autor) p.autores.add(autor);
    // El texto que se guarda es el de la PRIMERA vez que se vio esa clave, para
    // que dos grafías de lo mismo no se turnen el rótulo en cada vuelta.
    c.propios.set(clave, p);
  }

  // ── 3 · Escribir un documento por familia ────────────────────────────────
  let aptos = 0;
  /** Candidatos que hoy ya no pasan el filtro, y candidatos que no se promocionan. */
  let fuera = 0;
  let sinEscaparate = 0;
  for (const [familia, c] of porFamilia) {
    const frases = [...c.frases].sort((a, b) => b[1] - a[1]).slice(0, TOPE_FRASES)
      .map(([texto, cuantos]) => ({ texto, cuantos }));
    const inventados = [...c.propios]
      .map(([clave, p]) => ({ clave, texto: p.texto, cuantos: p.cuantos, autores: p.autores.size, nivel: revisa(p.texto).nivel }))
      // Lo que HOY no pasaría el filtro sale del catálogo, aunque entrara
      // limpio en su día: es el repaso de lo que ya está dentro.
      .filter((p) => { if (seRetira(p.nivel)) { fuera += 1; return false; } return true; })
      .sort((a, b) => b.autores - a.autores || b.cuantos - a.cuantos)
      .slice(0, TOPE_PROPIOS)
      // `apto` NO es «publicado». Ver [MINIMO_AUTORES] y docs §3.
      // `promocionable` no es «usable»: ver «EL ESCAPARATE» arriba. Y el nivel
      // se queda aquí dentro: al documento va sólo el booleano.
      .map(({ nivel, ...p }) => ({ ...p, apto: p.autores >= MINIMO_AUTORES, promocionable: nivel === 'limpio' }));
    aptos += inventados.filter((p) => p.apto).length;
    sinEscaparate += inventados.filter((p) => !p.promocionable).length;

    // ── EL ESCAPARATE, YA SERVIDO ────────────────────────────────────────
    //
    // `promocionable` es un contrato, y los contratos se pudren: no falla, no
    // avisa, y el día que alguien monte «los moods de hoy» leyendo `candidatos`
    // sin filtrar, una palabra sensible sale recomendada y nadie se entera.
    //
    // Así que la lista segura se sirve HECHA. Quien quiera lo de por defecto lee
    // `escaparate` y no puede equivocarse; quien busca o adopta un mood concreto
    // lee `candidatos` a propósito, sabiendo lo que hace. Un contrato que hay que
    // recordar es una promesa; una estructura donde lo inseguro no está a mano
    // es una garantía.
    //
    // (Y cuando exista `catalogoPublicado`, lo mismo llevado al final: a los no
    // promocionables **no se les escribe documento**. Si no están, no hay filtro
    // que olvidar.)
    const escaparate = inventados.filter((p) => p.promocionable !== false);

    await db.doc(`catalogo/${familia}`).set({
      familia,
      frases,
      // LO QUE SE ENSEÑA POR DEFECTO. Ya viene sin los no promocionables.
      escaparate,
      // Candidatos, no catálogo, y **sin filtrar por escaparate**: esto es
      // para buscar y para el repaso humano. Para enseñar por defecto está
      // `escaparate`, arriba. Lo que se enseña como adoptable sale de
      // `catalogoPublicado`, que escribe el repaso y no esto.
      candidatos: inventados,
      minimoAutores: MINIMO_AUTORES,
      ventanaDias: DIAS_VENTANA,
      total: c.total,
      // ¿Se puede ordenar la pantalla por esto, o todavía es ruido? Ver
      // [MINIMO_FIABLE]. Mientras sea false, Home enseña el orden del catálogo.
      fiable: c.total >= MINIMO_FIABLE,
      minimoFiable: MINIMO_FIABLE,
      actualizado: ahora(),
    }, { merge: true });
  }

  const tope = apuntes.size >= TOPE_APUNTES || propios.size >= TOPE_APUNTES;
  console.log(
    `recuento del catálogo: ${apuntes.size} moods · ${propios.size} propios · `
    + `${aptos} candidatos aptos · ${sinEscaparate} sin escaparate · ${fuera} caídos por el filtro`
    + ` · ventana ${DIAS_VENTANA} d`
    + (sinFecha ? ` · ${sinFecha} SIN FECHA (no contados)` : '')
    + (tope ? ' · TOPE ALCANZADO: toca trocear en cubos diarios (docs/catalogo-moods.md §4)' : ''),
  );
});

/**
 * ── (c) LA RETIRADA EN CALIENTE ────────────────────────────────────────────
 *
 * Hoy, cuando el filtro o tres denuncias retiran un mood inventado, se le quita
 * a UNA ficha: la de quien lo llevaba. Con un catálogo común eso deja de valer,
 * porque el mismo texto puede estar puesto en N fichas a la vez, y retirar la
 * del primero mientras las otras siguen enseñándolo es no haberlo retirado.
 *
 * El mecanismo, y por qué cada pieza:
 *
 *  1 · UNA COLECCIÓN DE RETIRADOS, `moodsRetirados/{clave}`, donde la clave es
 *      la canónica de `moderacion.js` (`canon(texto, true)`) — la misma con la
 *      que las denuncias juntan las grafías. Es el registro de la decisión, y
 *      existe aparte porque tiene que sobrevivir a las fichas: hace falta para
 *      que el texto no pueda volver a entrar mañana.
 *
 *  2 · ESTE DISPARADOR, que barre las fichas que lo llevan puesto. Y las
 *      encuentra con una CONSULTA y no con un barrido de toda la colección
 *      porque cada ficha guarda `moodPropioClave` (lo escribe `ponerMoodPropio`
 *      en `moderacion.js`). Sin ese campo, retirar un texto sería recorrer
 *      `users` entero, y entonces no se haría en caliente: se haría cuando se
 *      pudiera.
 *
 *  3 · LA PUERTA DE ENTRADA. `ponerMoodPropio` mira `moodsRetirados/{clave}`
 *      ANTES de escribir. Es lo que cierra la carrera evidente: entre que se
 *      retira y termina el barrido, alguien puede ponérselo. Con la puerta, ese
 *      alguien no llega a ponérselo nunca.
 *
 *  4 · Y LA RECONCILIACIÓN. Los disparadores son al-menos-una-vez y de mejor
 *      esfuerzo, así que un barrido puede quedarse a medias sin que nadie se
 *      entere. La red es que `recuentoCatalogo` vuelve a pasar cada día; ver
 *      docs §5.
 *
 * Lo que este disparador NO hace, a propósito: castigar a nadie. Se quita el
 * cartel y nada más, igual que hace la retirada por denuncia. Quien lo llevaba
 * puesto sin saber nada no ha hecho nada.
 */
/** ¿Tiene `uid` inmunidad vigente (de `reclamarMood`) sobre el texto `clave`?
 *  Si no se puede leer, NO: el barrido retira, que es lo prudente. */
async function inmuneA(uid, clave) {
  const i = await db.doc(`moderacionInmunidad/${uid}`).get().catch(() => null);
  if (!i || !i.exists || i.get('clave') !== clave) return false;
  const h = i.get('hasta');
  return (h && typeof h.toMillis === 'function' ? h.toMillis() : 0) > Date.now();
}

exports.onMoodRetirado = onDocumentCreated('moodsRetirados/{clave}', async (event) => {
  const clave = event.params.clave;
  if (!clave) return;
  const d = event.data && event.data.data();
  const motivo = (d && d.motivo) || 'retirado';

  let quitados = 0;
  // De 400 en 400: el `batch` admite 500 escrituras y cada ficha es una.
  for (;;) {
    const q = await db.collection('users').where('moodPropioClave', '==', clave).limit(400).get();
    if (q.empty) break;
    const b = db.batch();
    let enEsta = 0;
    for (const f of q.docs) {
      // ── QUIEN YA RECLAMÓ Y GANÓ NO SE BARRE ────────────────────────────
      //
      // `reclamarMood` devuelve el mood y escribe `moodPropioClave`, y este
      // disparador es al-menos-una-vez y llega cuando llega: con la máquina
      // cargada, o en un reintento, pasaba DESPUÉS de la reclamación y le
      // volvía a quitar el mood a quien ya se lo habían devuelto (cazado por
      // `qa/seguridad-reclamar-mood.mjs`). La inmunidad sobre ESTE texto es la
      // misma llave que deja pasar a esa persona por `ponerMoodPropio`.
      if (await inmuneA(f.id, clave)) continue;
      enEsta++;
      b.update(f.ref, {
        moodPropio: FieldValue.delete(),
        moodPropioClave: FieldValue.delete(),
        moodRetiradoAt: ahora(),
        moodRetiradoNivel: motivo,
        moodRetiradoMood: f.get('moodPropio') || null,
        moodRetiradoClave: clave,
      });
    }
    if (!enEsta) break; // sólo quedan inmunes: no hay nada más que quitar
    await b.commit();
    quitados += enEsta;
    // Sin freno: si la consulta devolviera siempre lo mismo (una escritura que
    // no cuaja), esto daría vueltas para siempre. Con menos de 400 ya no queda
    // nada que pedir.
    if (q.size < 400) break;
  }

  console.log(`mood retirado "${clave}" (${motivo}): quitado de ${quitados} fichas`);
});

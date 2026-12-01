/**
 * ── EL BLOQUEO, SELLADO EN EL TOKEN DE QUIEN LO SUFRE ─────────────────────
 *
 * Problema (docs/seguridad.md §5): las reglas de LECTURA de `fotos` y
 * `destacados` no miraban el bloqueo, así que alguien a quien has bloqueado
 * seguía listando tus historias y tus destacados. En el `get` basta con
 * `notBlocked()` (es un documento suelto), pero en un `list` no: serían dos
 * `get()` POR CADA documento devuelto, y la tira de Home (un `whereIn` de 30
 * autores) se denegaría entera — el accidente que ya se pagó una vez.
 *
 * La salida es la misma que la de la edad: llevarlo en el TOKEN, que la regla
 * tiene resuelto con la petición sin abrir ningún documento. Cada cuenta lleva
 * la reclamación `bp` («bloqueado por»): los uids de quien la ha bloqueado. La
 * regla de lista exige `!(resource.data.userId in request.auth.token.bp)`, y
 * eso el motor SÍ lo demuestra con lo que acota la consulta (`userId ==` o
 * `userId in [...]`): comprobado contra un emulador aparte el 6-nov-2026.
 *
 * Por qué sólo «quien me bloqueó» y no también «a quien bloqueé yo»: lo que
 * hay que proteger es a quien bloquea. Lo que tú hayas bloqueado ya lo filtra
 * tu propia app con tu propia lista, y no gasta sitio en el token.
 *
 * Límites, para que nadie se lleve sorpresas:
 *  · Las reclamaciones caben en 1000 bytes. Se guardan como mucho
 *    `TOPE_BP` uids (~30 bytes cada uno): los primeros
 *    que devuelva la consulta. Pasar de ahí es alguien bloqueado por más de
 *    25 personas, y para esa cuenta el resto sigue cerrado en el `get`.
 *  · El token se renueva solo cada hora como mucho. Hasta entonces el
 *    bloqueado conserva la reclamación vieja en el `list`; el `get` (ficha,
 *    historia suelta, destacado suelto) se cierra AL INSTANTE porque mira las
 *    fichas en vivo.
 *  · El `list` de `users` (Cerca) NO se puede cerrar así: en una regla de
 *    lista el id del documento no está disponible y un `not-in` no demuestra
 *    nada (el motor lo da por bueno con cualquier valor). Ver el comentario
 *    del `allow list` de `users` en firestore.rules.
 */
const { onDocumentWritten } = require('firebase-functions/v2/firestore');
const { getFirestore } = require('firebase-admin/firestore');
const { getAuth } = require('firebase-admin/auth');

const db = getFirestore();
const TOPE_BP = 25;

async function sellarBloqueadoPor(uid) {
  const q = await db.collection('users').where('blocked', 'array-contains', uid).limit(TOPE_BP).get();
  const bp = q.docs.map((d) => d.id).filter((x) => x !== uid).sort();
  // Dos intentos: `sellarEdadDe` también reescribe las reclamaciones (leer,
  // mezclar, escribir) y, si las dos coinciden en el tiempo, la que escribe
  // segunda pisa a la primera. Se escribe, se relee y, si no quedó, se repite.
  for (let i = 0; i < 3; i++) {
    const u = await getAuth().getUser(uid).catch(() => null);
    if (!u) return null;
    const antes = u.customClaims || {};
    const ya = Array.isArray(antes.bp) ? [...antes.bp].sort() : [];
    if (JSON.stringify(ya) === JSON.stringify(bp)) return bp;
    const nuevas = { ...antes };
    if (bp.length) nuevas.bp = bp; else delete nuevas.bp;
    await getAuth().setCustomUserClaims(uid, nuevas);
    await new Promise((r) => setTimeout(r, 300));
  }
  return bp;
}

/**
 * Cada vez que cambia la lista `blocked` de alguien, se re-sella a los que
 * entran y a los que salen de ella. Sin cambio en `blocked` no hace nada (la
 * ficha se escribe a menudo: `lastOnline`, la posición…).
 */
exports.onBloqueoCambiado = onDocumentWritten('users/{uid}', async (event) => {
  const antes = (event.data && event.data.before && event.data.before.exists)
    ? (event.data.before.get('blocked') || []) : [];
  const despues = (event.data && event.data.after && event.data.after.exists)
    ? (event.data.after.get('blocked') || []) : [];
  const a = new Set(antes), d = new Set(despues);
  const tocados = [...new Set([...antes, ...despues])].filter((x) => a.has(x) !== d.has(x));
  if (!tocados.length) return;
  await Promise.all(tocados.map((t) => sellarBloqueadoPor(t)
    .catch((e) => console.log(`sello de bloqueo de ${t}: ${e.message}`))));
});

exports._sellarBloqueadoPor = sellarBloqueadoPor;

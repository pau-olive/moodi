/**
 * ── LA MODERACIÓN DEL TEXTO LIBRE (el «mood propio») ─────────────────────────
 *
 * Un mood es un CARTEL PÚBLICO. No es un mensaje a un amigo: es lo único que
 * ve de ti la gente que pasa a menos de 500 m, junto a tu cara y tu nombre. Lo
 * escribe cualquiera, lo lee cualquiera y nadie lo ha aceptado antes de verlo.
 * Por eso hay un filtro, y por eso el filtro está AQUÍ y no sólo en la pantalla.
 *
 * ── POR QUÉ EN EL SERVIDOR ───────────────────────────────────────────────────
 * La app avisa mientras se escribe (`app/lib/core/moderacion.dart`) porque es
 * lo único que da una buena experiencia: te lo dice antes de pulsar, sin ir a
 * la red. Pero eso NO es el filtro. Un cliente hecho a mano —o un `curl` con el
 * token de sesión— escribe en `users/{uid}.moodPropio` sin pasar por ninguna
 * pantalla. Si la comprobación viviera sólo allí, el filtro sería decorativo.
 *
 * Es el mismo reparto que ya tienen `arroba.dart` / `arrobas.js` y
 * `normaliza` / `normalizaNombre`: los dos lados dicen lo mismo, y el que
 * MANDA es éste. **Si tocas una regla aquí, tócala en `moderacion.dart`.**
 *
 * ── POR QUÉ UN DISPARADOR Y NO UNA REGLA DE FIRESTORE ────────────────────────
 * Porque las reglas no pueden hacer esto. `firestore.rules` sabe comprobar
 * tipos y longitudes (y ya lo hace: `moodPropio.texto` ≤ 24), pero no sabe
 * quitar tildes, deshacer `p0rn0`, colapsar letras repetidas ni recorrer una
 * lista de doscientas palabras. Se puede escribir un `matches()` con un regex
 * gigante, y es exactamente el filtro tonto que se salta un `0` por una `o`.
 *
 * Así que el guardia es un disparador `onDocumentWritten` que RETIRA el mood en
 * cuanto se escribe. Eso deja una ventana de ~1 s en la que un mood prohibido
 * existe en la base de datos, y hay que decirlo claro (está en el resumen y en
 * `docs/moderacion.md`). Cerrarla del todo pide prohibir en las reglas que el
 * cliente escriba `moodPropio` y hacerlo pasar por una callable, como ya se
 * hizo con la arroba — es la ampliación recomendada, y toca `firestore.rules`,
 * que no se cambia sin avisar al dueño.
 *
 * ── LOS TEXTOS ───────────────────────────────────────────────────────────────
 * Aquí no hay ni una frase de las que ve la gente. Se sella un CÓDIGO
 * (`bloqueo`, `grave`) y datos sueltos; la frase la monta la app en los cinco
 * idiomas (`app/lib/core/moderacion_textos.dart`). Mismo criterio que
 * `arrobas.js` y que el resto de `index.js`.
 *
 * ── LAS LISTAS NO ESTÁN AQUÍ ─────────────────────────────────────────────────
 * Están en `moderacion-listas.json`, que es un fichero de DATOS. Ampliar el
 * filtro es editar una línea de ese fichero: no se toca este código nunca.
 */
const { onDocumentWritten } = require('firebase-functions/v2/firestore');
const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');

const LISTAS = require('./moderacion-listas.json');

const db = getFirestore();
const ahora = () => FieldValue.serverTimestamp();

// ─────────────────────────────────────────────────────────────────────────────
// 1 · NORMALIZAR: deshacer los disfraces antes de comparar
// ─────────────────────────────────────────────────────────────────────────────
//
// Sin esto el filtro no sirve de nada: `PUTA`, `p u t a`, `p.u.t.a`, `pu7a`,
// `put@`, `putaaaa` y `pütá` son la misma palabra para quien la lee y siete
// cadenas distintas para un `indexOf`.
//
// ── Y EL DISFRAZ QUE CASI SE NOS COLA: Unicode ───────────────────────────────
// Una auditoría atacó esto el 21-ago-2026 y encontró un agujero que dejaba
// pasar términos de nivel `grave` **cambiando una sola letra**:
//
//     mаricon   ← la `a` es CIRÍLICA (U+0430). Idéntica a la vista.
//     ｍａｒｉｃｏｎ  ← ancho completo.
//     𝐦𝐚𝐫𝐢𝐜𝐨𝐧  ← matemático negrita.
//
// La causa era una línea: la función que reducía a letras admitía `a-z` y las
// tildes y **descartaba el resto en silencio**. El homoglifo no se normalizaba,
// desaparecía, y con él la palabra: `mаricon` se quedaba en `mricon`. Y lo peor
// es que al quedar «limpio» tampoco se registraba: ni rastro que revisar.
//
// Se arregla en tres capas, y hacen falta las tres:
//
//  1 · **Deshacer la decoración** (ancho completo, matemáticas, círculos). Son
//      letras latinas con otro dibujo, así que se convierten y ya está.
//  2 · **Un mapa de confundibles** cirílicos y griegos: `а`→`a`, `о`→`o`, `р`→`p`…
//  3 · **La red para lo que no está enumerado**: si dentro de UNA palabra se
//      mezcla el alfabeto latino con otro que sabe imitarlo, eso no es nadie
//      escribiendo en su idioma, es alguien escondiéndose. Un mood legítimo en
//      cirílico estaría ENTERO en cirílico; una `а` suelta dentro de una
//      palabra latina no tiene ninguna explicación buena.
//
// La tercera es la que da cobertura contra lo que no se ha enumerado, y por eso
// no basta con las dos primeras.
//
// ── Por qué NO se usa `normalize('NFKD')`, que era lo primero que se pensó ───
// Porque NFKD **descompone las tildes**: `coño` se convierte en `con` + tilde
// suelta, la tilde se descarta como cualquier otro signo y queda `cono`. Eso se
// lleva por delante la pieza que salva a `cono` de bloquearse (ver §5 de
// `docs/moderacion.md`), que es justo el falso positivo más caro del fichero.
// Lo que sí se usa aquí es **NFKC**, que hace la misma limpieza de ancho
// completo y matemáticas pero deja `ñ` y `é` de una pieza.
//
// La app (`moderacion.dart`) no tiene NFKC —Dart no trae normalización
// Unicode— y se queda con las tablas explícitas de abajo, que son las mismas.
// La diferencia deja al servidor **igual o más estricto** que la pantalla, que
// es la dirección segura: la pantalla puede no avisar de algo que el servidor
// luego rechaza; nunca al revés.

/** Lo que sustituye a una letra en el teclado de cualquiera. */
const LEET = {
  '0': 'o', '1': 'i', '3': 'e', '4': 'a', '5': 's', '7': 't', '8': 'b', '9': 'g',
  '@': 'a', '$': 's', '€': 'e', '!': 'i', '|': 'i', '+': 't', '(': 'c', '¢': 'c',
};

/** Los símbolos de arriba que NO son letra ni número: los que parten palabras. */
const SIMBOLOS = ['@', '$', '€', '!', '|', '+', '(', '¢'];

// Tabla de tildes a mano, y no `normalize('NFD')`, para que la app pueda decir
// EXACTAMENTE lo mismo: Dart no trae normalización Unicode.
const CON = 'áàäâãåéèëêíìïîóòöôõúùüûñçÿýšž';
const SIN = 'aaaaaaeeeeiiiiooooouuuuncyysz';

const esLetra = (c) => (c >= 'a' && c <= 'z') || CON.indexOf(c) >= 0;

/**
 * Letras latinas en sentido amplio: las de siempre más los bloques con tildes,
 * cedillas y demás (Latin-1, Extended-A/B, Extended Additional). Es lo que
 * cuenta como «esta palabra está escrita en nuestro alfabeto».
 */
function esLatina(c) {
  return (c >= 0x61 && c <= 0x7a) || (c >= 0x41 && c <= 0x5a)
      || (c >= 0x00c0 && c <= 0x024f)
      || (c >= 0x1e00 && c <= 0x1eff);
}

const esDigito = (c) => c >= 0x30 && c <= 0x39;

/**
 * Escrituras que **saben imitar** al alfabeto latino. Sólo éstas cuentan para
 * la sospecha de la capa 3.
 *
 * Lo que NO está aquí es tan importante como lo que está: el chino, el japonés,
 * el coreano, el árabe, el hebreo y el devanagari **no pueden disfrazar una
 * palabra latina** —no se parecen— así que mezclarlos con letras latinas no es
 * sospechoso, es escribir. `iPhone買った` no puede caer aquí.
 */
function esConfundible(c) {
  return (c >= 0x0370 && c <= 0x03ff)   // griego
      || (c >= 0x1f00 && c <= 0x1fff)   // griego politónico
      || (c >= 0x0400 && c <= 0x052f)   // cirílico y su suplemento
      || (c >= 0x0530 && c <= 0x058f)   // armenio
      || (c >= 0x13a0 && c <= 0x13ff)   // cheroqui
      || (c >= 0xab70 && c <= 0xabbf)   // cheroqui minúsculas
      || (c >= 0x2c80 && c <= 0x2cff)   // copto
      || (c >= 0x02b0 && c <= 0x02ff)   // modificadoras latinas (ᵃ ʰ ˢ)
      || (c >= 0x1d00 && c <= 0x1d7f);  // versalitas y superíndices latinos
}

/**
 * Escrituras que **no pueden imitar** al alfabeto latino: no se parecen en
 * nada, así que una palabra que las mezcle con letras latinas es alguien
 * escribiendo, no alguien escondiéndose. `iPhone買った` no puede caer aquí, ni
 * `שלוםhola`, ni un nombre en coreano con una marca en latín al lado.
 *
 * Va como lista NEGRA y no como lista blanca a propósito: lo que no está aquí
 * cuenta como confundible. Así, el bloque raro que se invente un atacante
 * —cheroqui, copto, deseret, lo que sea— salta solo sin haberlo enumerado, y lo
 * único que hay que mantener al día es esta lista de escrituras de verdad, que
 * son pocas y no cambian.
 */
function esEscrituraLejana(c) {
  return (c >= 0x0590 && c <= 0x05ff)   // hebreo
      || (c >= 0x0600 && c <= 0x077f)   // árabe y suplementos
      || (c >= 0x0780 && c <= 0x07bf)   // thaana
      || (c >= 0x0900 && c <= 0x0dff)   // índicas
      || (c >= 0x0e00 && c <= 0x0fff)   // tailandés, lao, tibetano
      || (c >= 0x10a0 && c <= 0x10ff)   // georgiano
      || (c >= 0x1100 && c <= 0x11ff)   // jamo
      || (c >= 0x1200 && c <= 0x137f)   // etíope
      || (c >= 0x1780 && c <= 0x17ff)   // jemer
      || (c >= 0x3040 && c <= 0x30ff)   // kana
      || (c >= 0x3100 && c <= 0x312f)   // bopomofo
      || (c >= 0x3400 && c <= 0x9fff)   // CJK
      || (c >= 0xa000 && c <= 0xa4cf)   // yi
      || (c >= 0xac00 && c <= 0xd7af)   // hangul
      || (c >= 0xf900 && c <= 0xfaff)   // CJK compatibilidad
      || (c >= 0x20000 && c <= 0x3ffff); // CJK extendido
}

/**
 * Los confundibles, uno a uno. Se comparan **en minúscula**, así que las
 * mayúsculas cirílicas y griegas ya vienen resueltas por `toLowerCase()`.
 *
 * Está pensado para ampliarse: es un objeto y añadir una línea es todo.
 */
const CONFUSABLES = {
  // cirílico
  'а': 'a', 'б': 'b', 'в': 'b', 'г': 'r', 'д': 'd', 'е': 'e', 'ё': 'e', 'ж': 'x',
  'з': 'z', 'и': 'u', 'й': 'u', 'к': 'k', 'л': 'n', 'м': 'm', 'н': 'h', 'о': 'o',
  'п': 'n', 'р': 'p', 'с': 'c', 'т': 't', 'у': 'y', 'ф': 'o', 'х': 'x', 'ц': 'u',
  'ч': 'y', 'ш': 'w', 'щ': 'w', 'ъ': 'b', 'ы': 'b', 'ь': 'b', 'э': 'e', 'ю': 'o',
  'я': 'r', 'і': 'i', 'ј': 'j', 'ѕ': 's', 'ԁ': 'd', 'ԛ': 'q', 'ѵ': 'v', 'ѡ': 'w',
  'ґ': 'r', 'ї': 'i', 'є': 'e', 'ѐ': 'e', 'ў': 'y',
  // griego
  'α': 'a', 'β': 'b', 'γ': 'y', 'δ': 'd', 'ε': 'e', 'ζ': 'z', 'η': 'n', 'θ': 'o',
  'ι': 'i', 'κ': 'k', 'λ': 'l', 'μ': 'u', 'µ': 'u', 'ν': 'v', 'ξ': 'e', 'ο': 'o',
  'π': 'n', 'ρ': 'p', 'σ': 'o', 'ς': 's', 'τ': 't', 'υ': 'u', 'φ': 'o', 'χ': 'x',
  'ψ': 'y', 'ω': 'w',
  // versalitas y letras voladas: son latinas con otro cuerpo. Ni NFKC las
  // arregla todas (las versalitas son letras distintas para Unicode, no
  // variantes), así que van a mano.
  'ᴀ': 'a', 'ᴃ': 'b', 'ᴄ': 'c', 'ᴅ': 'd', 'ᴇ': 'e', 'ꜰ': 'f', 'ɢ': 'g', 'ʜ': 'h',
  'ɪ': 'i', 'ᴊ': 'j', 'ᴋ': 'k', 'ʟ': 'l', 'ᴍ': 'm', 'ɴ': 'n', 'ᴏ': 'o', 'ᴘ': 'p',
  'ꞯ': 'q', 'ʀ': 'r', 'ꜱ': 's', 'ᴛ': 't', 'ᴜ': 'u', 'ᴠ': 'v', 'ᴡ': 'w', 'ʏ': 'y',
  'ᴢ': 'z',
  'ᵃ': 'a', 'ᵇ': 'b', 'ᶜ': 'c', 'ᵈ': 'd', 'ᵉ': 'e', 'ᶠ': 'f', 'ᵍ': 'g', 'ʰ': 'h',
  'ⁱ': 'i', 'ʲ': 'j', 'ᵏ': 'k', 'ˡ': 'l', 'ᵐ': 'm', 'ⁿ': 'n', 'ᵒ': 'o', 'ᵖ': 'p',
  'ʳ': 'r', 'ˢ': 's', 'ᵗ': 't', 'ᵘ': 'u', 'ᵛ': 'v', 'ʷ': 'w', 'ˣ': 'x', 'ʸ': 'y',
  'ᶻ': 'z',
};

/** Los bloques de letras matemáticas: 26 mayúsculas y 26 minúsculas cada uno. */
const MATE_LETRAS = [
  0x1d400, 0x1d434, 0x1d468, 0x1d49c, 0x1d4d0, 0x1d504, 0x1d538,
  0x1d56c, 0x1d5a0, 0x1d5d4, 0x1d608, 0x1d63c, 0x1d670,
];
/** Y los de cifras, de diez en diez. */
const MATE_DIGITOS = [0x1d7ce, 0x1d7d8, 0x1d7e2, 0x1d7ec, 0x1d7f6];

/**
 * Deshace la DECORACIÓN: ancho completo, matemáticas y letras en círculo. Son
 * letras latinas con otro dibujo, no otro alfabeto.
 *
 * Las banderas (indicadores regionales 🇪🇸) se dejan a propósito: son emoji, no
 * letras, y convertirlas metería un `ES` dentro de cualquier mood con bandera.
 */
function desdecora(c) {
  if (c >= 0xff01 && c <= 0xff5e) return c - 0xfee0;               // ancho completo
  if (c >= 0x24b6 && c <= 0x24cf) return 0x41 + (c - 0x24b6);      // Ⓐ..Ⓩ
  if (c >= 0x24d0 && c <= 0x24e9) return 0x61 + (c - 0x24d0);      // ⓐ..ⓩ
  if (c >= 0x1f130 && c <= 0x1f149) return 0x41 + (c - 0x1f130);   // 🄰..🅉
  for (const s of MATE_LETRAS) {
    if (c >= s && c < s + 26) return 0x41 + (c - s);
    if (c >= s + 26 && c < s + 52) return 0x61 + (c - s - 26);
  }
  for (const s of MATE_DIGITOS) {
    if (c >= s && c < s + 10) return 0x30 + (c - s);
  }
  return c;
}

/**
 * La decoración, quitada del texto ENTERO y **antes de trocearlo en palabras**.
 *
 * Tiene que ir antes: para Unicode, `ⓟ` y `🄿` no son letras (son símbolos), así
 * que el troceador los toma por separadores y la palabra desaparece antes de
 * que nadie pueda mirarla. `ⓟⓤⓣⓐ` no es «una palabra rara»: son cuatro
 * separadores seguidos.
 *
 * NFKC ya hace casi todo esto; la tabla se aplica igual porque es la que tiene
 * la app, y las dos mitades tienen que decir lo mismo.
 */
function desdecoraTexto(s) {
  let r = '';
  for (const ch of String(s || '')) r += String.fromCodePoint(desdecora(ch.codePointAt(0)));
  return r;
}

/**
 * Prepara UNA palabra: le quita la decoración, traduce los confundibles y
 * decide si eso era un DISFRAZ o el idioma de alguien.
 *
 * Devuelve `{ texto, sospechosa }`.
 *
 * ── La traducción se hace SIEMPRE ────────────────────────────────────────────
 * Tanto en `mаricon` (mezcla) como en `привет` (todo cirílico). No cuesta nada:
 * antes de esto, las letras que no eran nuestras se descartaban, así que una
 * palabra entera en otro alfabeto se quedaba en la cadena vacía y no se
 * comparaba con nada. Traducirla sólo puede mejorar eso — si el resultado
 * coincide con un término de la lista, se bloquea al nivel que le toque; si no
 * (`привет` → `npubet`), no coincide con nada y sigue su camino.
 *
 * ── La SOSPECHA, en cambio, sólo la levanta la MEZCLA ────────────────────────
 * Y aquí está la regla que evita el falso positivo caro. Escribir en ruso o en
 * griego **no es sospechoso**: es escribir. Lo sospechoso es mezclar los dos
 * alfabetos DENTRO DE UNA MISMA PALABRA, porque eso no lo hace ningún idioma:
 * un mood legítimo en cirílico está entero en cirílico, y una `а` cirílica
 * suelta en medio de una palabra latina no tiene ninguna explicación buena.
 *
 * Se probó marcar también la palabra entera en otro alfabeto y se descartó: con
 * la tabla de abajo casi cualquier palabra rusa o griega tiene una lectura
 * latina, así que `привет` y `γεια σου` se bloqueaban. Bloquear a quien escribe
 * en su idioma para tapar un ataque raro es exactamente el trato que este
 * fichero se pasa la vida evitando.
 *
 * Y la sospecha se levanta **aunque la letra rara no esté en la tabla**: ésa es
 * la red que cubre lo que no se ha enumerado. Da igual el alfabeto que se
 * invente el atacante: si la mete dentro de una palabra latina, salta.
 */
function preparaPalabra(tk) {
  let latinas = 0;
  let confundibles = 0;
  const puntos = [];
  for (const ch of tk) {
    const c = desdecora(ch.codePointAt(0));
    const s = String.fromCodePoint(c).toLowerCase();
    puntos.push(s);
    const p = s.codePointAt(0);
    if (esLatina(p) || esDigito(p) || LEET[s]) latinas += 1;
    else if (/\p{L}/u.test(s) && !esEscrituraLejana(p)) confundibles += 1;
  }
  return {
    texto: puntos.map((s) => CONFUSABLES[s] || s).join(''),
    sospechosa: latinas > 0 && confundibles > 0,
  };
}

/**
 * Reduce un trozo de texto a letras.
 *
 * Con `laxo = false` se conservan las tildes y la `ñ`. **Eso es lo que salva a
 * `cono`**: el término de la lista es `coño`, y con la `ñ` puesta no se parecen.
 * Con `laxo = true` se quitan, para cazar a quien escribe `pütá`; ahí es donde
 * entra la lista de palabras seguras.
 */
function canon(s, laxo) {
  let r = '';
  // `for…of` recorre PUNTOS DE CÓDIGO, no unidades de 16 bits: un emoji o una
  // letra matemática ocupan dos unidades y partirlas por la mitad daba basura.
  for (const ch0 of String(s || '').toLowerCase()) {
    let ch = LEET[ch0] || ch0;
    if (laxo) {
      const i = CON.indexOf(ch);
      if (i >= 0) ch = SIN[i];
    }
    if (esLetra(ch)) r += ch;
  }
  return r;
}

/**
 * ¿La palabra ES el término, admitiendo letras estiradas?
 *
 * No es `===` ni es `includes`. Cada tramo de letras iguales del término tiene
 * que estar en la palabra **al menos** tantas veces:
 *
 *   `puta`  ⊂  `putaaaa`, `ppppppputa`, `puuutaaa`      →  sí
 *   `ass`   ⊂  `assss`                                   →  sí
 *   `ass`   ⊄  `as`                                      →  NO  ← lo importante
 *
 * Ese último caso es el motivo de escribir esto en vez de «colapsa las letras
 * repetidas y compara»: colapsar convierte `ass` en `as`, y entonces `as` —una
 * palabra normal en castellano y en inglés— queda bloqueada para siempre.
 *
 * Y compara la palabra ENTERA. Comparar por subcadena es el error clásico que
 * le da a estos filtros su fama: bloquearía `disputa`, `reputación`,
 * `computadora`, `análisis`, `titular` y `Scunthorpe`.
 */
function coincide(palabra, termino) {
  let i = 0;
  let j = 0;
  while (j < termino.length) {
    const c = termino[j];
    let k = 0;
    while (j + k < termino.length && termino[j + k] === c) k += 1;
    let m = 0;
    while (i + m < palabra.length && palabra[i + m] === c) m += 1;
    if (m < k) return false;
    i += m;
    j += k;
  }
  return i === palabra.length;
}

/** La misma comparación, perdonando el plural. Ahorra media lista. */
function pega(palabra, termino) {
  if (coincide(palabra, termino)) return true;
  if (palabra.endsWith('es') && coincide(palabra.slice(0, -2), termino)) return true;
  if (palabra.endsWith('s') && coincide(palabra.slice(0, -1), termino)) return true;
  return false;
}

/**
 * Todo lo que hay que mirar en un texto.
 *
 * Dos variantes del texto (con los símbolos como separadores y con los símbolos
 * convertidos en letras, para que `puta!` y `put@` caigan las dos), y de cada
 * una: cada palabra suelta **y cada tramo de palabras seguidas pegadas**.
 *
 * Ese pegado es lo que caza `p u t a`, `p.u.t.a`, `mier da` y `te voy a matar`,
 * sin abrir la puerta a los falsos positivos por subcadena: lo pegado se
 * compara ENTERO contra el término, así que `dis puta` da `disputa`, que no es
 * ningún término, y `disputa` sigue siendo una palabra normal.
 *
 * Un mood cabe en 24 caracteres: aunque se escriba letra a letra no pasa de una
 * docena de trozos, y el coste de mirarlos todos es ninguno.
 */
const VENTANA = 12;

function candidatos(texto) {
  const vistos = new Map();
  // NFKC deshace ancho completo, matemáticas y ligaduras SIN descomponer las
  // tildes (eso lo haría NFKD, y se llevaría por delante la `ñ` de `coño`).
  // La app no tiene NFKC y se apaña con `desdecora`; ver la cabecera del §1.
  let base = String(texto || '');
  try { base = base.normalize('NFKC'); } catch (_) { /* da igual: queda la tabla */ }
  base = desdecoraTexto(base);
  const duro = SIMBOLOS.reduce((t, sim) => t.split(sim).join(LEET[sim]), base);
  let sospechoso = false;
  for (const variante of [base, duro]) {
    const tk = variante.split(/[^0-9\p{L}]+/u).filter(Boolean);
    const limpios = tk.map((t) => {
      const p = preparaPalabra(t);
      if (p.sospechosa) sospechoso = true;
      return p.texto;
    });
    for (let i = 0; i < limpios.length; i += 1) {
      let acc = '';
      for (let j = i; j < limpios.length && j - i < VENTANA; j += 1) {
        acc += limpios[j];
        const est = canon(acc, false);
        if (!est || vistos.has(est)) continue;
        vistos.set(est, { estricto: est, laxo: canon(acc, true), compuesto: j > i });
      }
    }
  }
  return { lista: [...vistos.values()], sospechoso };
}

// ─────────────────────────────────────────────────────────────────────────────
// 2 · LAS LISTAS, ya normalizadas
// ─────────────────────────────────────────────────────────────────────────────

/** Los tres niveles, de más grave a menos. El orden ES el de la respuesta. */
const NIVELES = ['grave', 'bloqueo', 'dudoso'];

const TERMINOS = [];
for (const nivel of NIVELES) {
  for (const [idioma, palabras] of Object.entries(LISTAS[nivel] || {})) {
    for (const p of palabras) {
      const est = canon(p, false);
      if (est) TERMINOS.push({ nivel, idioma, est, laxo: canon(p, true) });
    }
  }
}

/**
 * La red anti-tonterías, por las dos formas: `cono` y `coño` se escriben
 * distinto pero sin tildes son la misma, y lo que se pide es que `cono` NUNCA
 * se bloquee, ni hoy ni el día que alguien amplíe la lista de arriba.
 */
const SEGURAS = new Set();
for (const p of LISTAS.seguras || []) {
  SEGURAS.add(canon(p, false));
  SEGURAS.add(canon(p, true));
}

const COMBOS = (LISTAS.combos || []).map((c) => ({
  id: c.id,
  nivel: c.nivel || 'grave',
  a: (c.a || []).map((p) => canon(p, false)).filter(Boolean),
  b: (c.b || []).map((p) => canon(p, false)).filter(Boolean),
}));

/** Los compuestos («pu ta» pegado) sólo se comparan con términos de 4+ letras. */
const MINIMO_COMPUESTO = 4;

// ─────────────────────────────────────────────────────────────────────────────
// 3 · REVISAR
// ─────────────────────────────────────────────────────────────────────────────

/**
 * El orden de gravedad. `sospechoso` va entre lo que se deja pasar y el taco:
 * bloquea —no se publica— pero, a diferencia del taco, **se registra**. Ése es
 * el punto: un disfraz no puede quedar sin rastro, porque debajo puede haber
 * cualquier cosa y precisamente no hemos podido leerla.
 */
const PESO = { limpio: 0, dudoso: 1, sospechoso: 2, bloqueo: 3, grave: 4 };

/**
 * Revisa un texto libre.
 *
 * Devuelve `{ nivel, termino, idioma }` con `nivel` en:
 *
 *   `limpio`   · adelante.
 *   `dudoso`   · adelante, pero queda apuntado. Palabras que son un insulto en
 *                un país y una palabra corriente en otro.
 *   `bloqueo`  · no se publica. Tacos e insultos.
 *   `grave`    · no se publica Y se registra. Odio, amenazas, menores.
 *
 * `termino` es la palabra de la LISTA que ha saltado (no lo que escribió el
 * usuario). Se devuelve para poder afinar las listas leyendo los registros; NO
 * se le enseña a nadie: dar la palabra prohibida es dar el manual de evasión.
 */
function revisa(texto) {
  const { lista: cands, sospechoso } = candidatos(texto);
  if (!cands.length && !sospechoso) return { nivel: 'limpio', termino: null, idioma: null };

  // El disfraz es el SUELO, no el techo: si además hay una palabra de la lista,
  // manda ella (y su nivel, que puede ser `grave`).
  let peor = sospechoso
    ? { nivel: 'sospechoso', termino: 'disfraz', idioma: null }
    : { nivel: 'limpio', termino: null, idioma: null };
  const tocados = new Set();

  for (const c of cands) {
    // Las dos vueltas NO se miran igual, y el orden es toda la gracia:
    //
    //  1 · Con las tildes puestas. Aquí `coño` es `coño` y no se parece a nada
    //      normal, así que se compara SIEMPRE, esté o no `cono` en las seguras.
    //  2 · Sin tildes, para cazar a quien escribe `pütá`. Ahí sí manda la lista
    //      de seguras: es donde `cono` y `coño` se vuelven la misma palabra y
    //      donde un filtro descuidado se lleva por delante a los inocentes.
    const exento = SEGURAS.has(c.estricto);
    const exentoLaxo = exento || SEGURAS.has(c.laxo);

    for (const t of TERMINOS) {
      if (c.compuesto && t.est.length < MINIMO_COMPUESTO) continue;
      if (PESO[t.nivel] <= PESO[peor.nivel]) continue;
      if ((!exento && pega(c.estricto, t.est)) || (!exentoLaxo && pega(c.laxo, t.laxo))) {
        peor = { nivel: t.nivel, termino: t.est, idioma: t.idioma };
      }
    }
    // Las piezas de los combos SÍ se apuntan aunque la palabra sea «segura»
    // por separado: la gracia del combo es justo que las dos mitades lo sean.
    tocados.add(c.estricto);
  }

  for (const combo of COMBOS) {
    if (PESO[combo.nivel] <= PESO[peor.nivel]) continue;
    const hayA = combo.a.some((t) => [...tocados].some((c) => pega(c, t)));
    if (!hayA) continue;
    const hayB = combo.b.some((t) => [...tocados].some((c) => pega(c, t)));
    if (hayB) peor = { nivel: combo.nivel, termino: `combo:${combo.id}`, idioma: null };
  }

  return peor;
}

/** ¿Se publica o no? Un solo sitio donde se decide qué niveles pasan. */
const seRetira = (nivel) => nivel === 'bloqueo' || nivel === 'grave' || nivel === 'sospechoso';

// ─────────────────────────────────────────────────────────────────────────────
// 4 · EL REGISTRO
// ─────────────────────────────────────────────────────────────────────────────

/**
 * `moderacion/{auto}` — lo que hay que MIRAR, no todo lo que pasa.
 *
 * Se apunta lo `grave` (odio, amenazas, menores: alguien tiene que leerlo) y lo
 * `dudoso` (que se ha DEJADO pasar: es el único sitio de donde salen los datos
 * para afinar las listas). Lo `bloqueo` no se apunta: un taco bloqueado no le
 * dice nada a nadie y guardar el texto de todo el que suelta un taco es
 * quedarse con una base de datos de tacos.
 *
 * La colección no tiene regla en `firestore.rules`, así que **ningún cliente la
 * lee ni la escribe** (Firestore niega lo que no está permitido). Aquí se
 * escribe con credenciales de servidor, que se saltan las reglas.
 */
async function registra(uid, campo, texto, r) {
  await db.collection('moderacion').add({
    uid,
    campo,
    texto,
    nivel: r.nivel,
    termino: r.termino,
    idioma: r.idioma,
    retirado: seRetira(r.nivel),
    at: ahora(),
  }).catch((e) => console.log(`moderacion registro: ${e.message}`));
}

// ─────────────────────────────────────────────────────────────────────────────
// 5 · LOS DISPARADORES
// ─────────────────────────────────────────────────────────────────────────────

/**
 * LOS TRES TEXTOS PÚBLICOS DE UNA FICHA, en un solo disparador.
 *
 * Van juntos porque son la misma escritura: `users/{uid}`. Dos disparadores
 * sobre el mismo documento se pisan (los dos leen el estado de antes y los dos
 * escriben) y encima cuestan el doble.
 *
 * ── Qué se hace con cada uno cuando salta ────────────────────────────────────
 * No es lo mismo, y ésta es la decisión de diseño de todo el fichero:
 *
 *  · **El mood** se BORRA. Es un cartel: sin él la persona sigue siendo ella.
 *    No se toca `currentMood` a propósito — sin mood vigente no ves a nadie ni
 *    te ve nadie (lo dicen las reglas), así que quitarlo entero por un taco
 *    sería echar a alguien de la app. Se le quita el cartel, no la puerta.
 *
 *  · **El nombre** se VACÍA, y eso hace una cosa más: `AppUser.isComplete` es
 *    `name.isNotEmpty && birthDate != null && consentAt != null`, y `main.dart`
 *    manda a `CreateProfileScreen` a quien no lo cumple. O sea que vaciar el
 *    nombre **le pide uno nuevo por un camino que ya existe**, sin pantallas
 *    nuevas y sin dejar a nadie sin identidad más de lo que tarda en escribirla.
 *
 *    Lo que NO se hace, y se pensó: ponerle un nombre nosotros («Usuario4821»,
 *    o su arroba). Es peor por dos motivos. Uno, no se entera de nada: se
 *    encuentra otro nombre puesto y no sabe por qué. Y dos, la arroba también
 *    la eligió esa persona, así que puede ser el mismo insulto con otra ropa.
 *
 *  · **La biografía** se VACÍA y ya está. Es opcional: no hay nada que pedirle.
 *
 * Mientras tanto, el nombre en blanco sale en Cerca durante los segundos que
 * tarde en volver a entrar. Un hueco es mejor que un insulto, y es el precio de
 * no inventarle una identidad a nadie.
 */
//
// ── Y por qué sigue llamándose «onMoodPropioModerado» ────────────────────────
// Por lo que nació haciendo. Hoy modera los tres textos, y el nombre se queda
// corto — pero **renombrar un export tumba el disparador**: el emulador de
// funciones deja registrado el nombre viejo, no lo encuentra en el módulo
// recargado y cada escritura de `users` empieza a fallar («Failed to find
// function … in the loaded module») hasta que alguien reinicia los emuladores.
// Con una docena de agentes trabajando sobre ellos, eso no lo puede provocar
// una mejora de nombre. Se renombra el día que haya que reiniciarlos por otra
// cosa.
exports.onMoodPropioModerado = onDocumentWritten('users/{uid}', async (event) => {
  const despues = event.data && event.data.after;
  if (!despues || !despues.exists) return;
  const antes = event.data.before && event.data.before.exists ? event.data.before : null;
  const uid = event.params.uid;

  const cambios = {};
  const apuntes = [];
  /** El mood retirado, si lo hay: hace falta después para el catálogo común. */
  let retirado = null;

  // ── 1 · el mood que lleva puesto ──────────────────────────────────────────
  // Sin cambio de frase no se revisa: la ficha se escribe en cada `lastOnline`
  // y no hay que pagar una revisión (ni un apunte repetido) por cada latido.
  const mp = despues.get('moodPropio');
  const texto = mp && typeof mp.texto === 'string' ? mp.texto : '';
  const mpAntes = antes ? antes.get('moodPropio') : null;
  if (texto.trim() && !(mpAntes && mpAntes.texto === texto)) {
    const r = revisa(texto);
    if (r.nivel !== 'limpio') {
      // El taco no se apunta (ver `registra`); lo demás sí.
      if (r.nivel !== 'bloqueo') apuntes.push(['moodPropio', texto, r]);
      if (seRetira(r.nivel)) {
        retirado = { texto, nivel: r.nivel };
        cambios.moodPropio = FieldValue.delete();
        // La clave se va con él: es por donde `onMoodRetirado` (catalogo.js)
        // busca a quien lleva puesto un texto retirado, y dejarla apuntando a un
        // mood que ya no está es dejar basura en la consulta del catálogo.
        cambios.moodPropioClave = FieldValue.delete();
        cambios.moodRetiradoAt = ahora();
        cambios.moodRetiradoNivel = r.nivel;
      }
    }
  }

  // ── 2 · el nombre visible ─────────────────────────────────────────────────
  // Aquí SÍ se apunta también el `bloqueo`, al revés que en el mood. Un mood es
  // un desahogo de un día; un nombre se elige una vez y a conciencia, y quien
  // se pone uno así suele volver a intentarlo.
  const nombre = typeof despues.get('name') === 'string' ? despues.get('name') : '';
  if (nombre.trim() && (!antes || antes.get('name') !== nombre)) {
    const r = revisa(nombre);
    if (r.nivel !== 'limpio') apuntes.push(['name', nombre, r]);
    if (seRetira(r.nivel)) {
      cambios.name = '';
      cambios.nombreRetiradoAt = ahora();
      cambios.nombreRetiradoNivel = r.nivel;
    }
  }

  // ── 3 · la biografía ──────────────────────────────────────────────────────
  const bio = typeof despues.get('bio') === 'string' ? despues.get('bio') : '';
  if (bio.trim() && (!antes || antes.get('bio') !== bio)) {
    const r = revisa(bio);
    if (r.nivel !== 'limpio' && r.nivel !== 'bloqueo') apuntes.push(['bio', bio, r]);
    if (seRetira(r.nivel)) {
      cambios.bio = '';
      cambios.bioRetiradaAt = ahora();
    }
  }

  for (const [campo, t, r] of apuntes) await registra(uid, campo, t, r);

  // ── Y LA RETIRADA LLEGA AL CATÁLOGO COMÚN ───────────────────────────────
  //
  // Con el catálogo público, quitarle el mood a quien lo escribió **no es
  // retirarlo**: el mismo texto puede estar puesto en otras N fichas, que lo
  // eligieron del catálogo cuando todavía no lo miraba nadie. La puerta de
  // `ponerMoodPropio` impide que entren nuevos, pero a los que ya lo llevan no
  // les hace nada.
  //
  // `moodsRetirados/{clave}` es el registro de la decisión, y su disparador
  // (`catalogo.js`) barre por consulta las fichas que lo lleven. Es la línea que
  // pide `docs/catalogo-moods.md` §7.5, y hace falta también para el filtro
  // —no sólo para las denuncias— por un caso muy concreto: cuando se AMPLÍA la
  // lista de palabras. El término nuevo empieza a bloquear a quien lo escriba a
  // partir de ahora, y sin esto los que ya lo llevaban puesto se lo quedan.
  if (retirado) {
    const clave = canon(retirado.texto, true);
    if (clave) {
      await db.doc(`moodsRetirados/${clave}`).set(
        { texto: retirado.texto, motivo: retirado.nivel, cuando: ahora() },
        { merge: true },
      ).catch((e) => console.log(`retirar del catalogo ${clave}: ${e.message}`));
    }
  }

  if (!Object.keys(cambios).length) return;
  await despues.ref.update(cambios).catch((e) => console.log(`moderar ficha ${uid}: ${e.message}`));
  console.log(`ficha moderada ${uid}: ${Object.keys(cambios).join(', ')}`);
});

/**
 * El CAJÓN de moods guardados (`users/{uid}/misMoods`), que es privado.
 *
 * Se limpia igual, y no por pudor —ahí no lo ve nadie— sino porque de ese cajón
 * se sacan los moods para ponérselos: dejar uno prohibido guardado es dejarlo a
 * un toque de ser público otra vez. Se borra el apunte; no se registra nada (ya
 * se registró, si tocaba, al ponérselo).
 */
exports.onMiMoodModerado = onDocumentWritten('users/{uid}/misMoods/{id}', async (event) => {
  const despues = event.data && event.data.after;
  if (!despues || !despues.exists) return;
  const texto = despues.get('texto');
  if (typeof texto !== 'string' || !texto.trim()) return;
  const r = revisa(texto);
  if (!seRetira(r.nivel)) return;
  await despues.ref.delete().catch((e) => console.log(`borrar miMood: ${e.message}`));
});

/**
 * El nombre de una historia DESTACADA, que se lee en la portada del perfil.
 *
 * Se vacía en vez de borrar el destacado: las historias que hay dentro no han
 * hecho nada, y borrarlas por el rótulo sería castigar el contenido por la
 * etiqueta. Su dueño lo renombra desde la pantalla que ya existe.
 */
exports.onDestacadoModerado = onDocumentWritten('destacados/{id}', async (event) => {
  const despues = event.data && event.data.after;
  if (!despues || !despues.exists) return;
  const antes = event.data.before && event.data.before.exists ? event.data.before : null;
  const nombre = typeof despues.get('nombre') === 'string' ? despues.get('nombre') : '';
  if (!nombre.trim() || (antes && antes.get('nombre') === nombre)) return;
  const r = revisa(nombre);
  if (r.nivel !== 'limpio' && r.nivel !== 'bloqueo') {
    await registra(despues.get('userId') || null, 'destacado', nombre, r);
  }
  if (!seRetira(r.nivel)) return;
  await despues.ref.update({ nombre: '', nombreRetiradoAt: ahora() })
    .catch((e) => console.log(`moderar destacado ${event.params.id}: ${e.message}`));
});

// ─────────────────────────────────────────────────────────────────────────────
// 6 · LA PUERTA BUENA: poner el mood pasando por el servidor
// ─────────────────────────────────────────────────────────────────────────────

/** Los seis. Copiados de `app/lib/core/mood.dart`; no cambian. */
const MOODS = ['conocer_gente', 'fiesta', 'buen_rollo', 'after', 'relax', 'no_molestar'];

/** El mismo tope que `kMoodPropioMaxLen` y que la regla de Firestore. */
const TEXTO_MAX = 24;
const EMOJI_MAX = 32;

/**
 * Pone (o quita) el mood propio.
 *
 * ── Por qué existe ───────────────────────────────────────────────────────────
 * El disparador de arriba retira el mood DESPUÉS de escribirlo, así que un mood
 * prohibido existe en la base de datos durante ~1 s. Esta callable es la puerta
 * que cierra esa ventana: se comprueba ANTES y no llega a escribirse nada.
 *
 * Sirve de poco mientras las reglas dejen escribir `moodPropio` directamente —
 * quien quiera saltársela sólo tiene que no llamarla—. Va acompañada del cambio
 * de `firestore.rules` que prohíbe esa escritura, que está en el resumen del
 * encargo y **lo aplica otra mano**: hay un agente de seguridad en ese fichero.
 *
 * ── Y por qué repite lo que ya dice la regla ─────────────────────────────────
 * Porque en cuanto la regla prohíba el camino directo, esta función pasa a ser
 * el ÚNICO sitio donde se comprueban el tipo, la longitud y la familia. Una
 * callable que da por hecho lo que comprobaba la regla que acaba de sustituir
 * es un agujero con dos dueños y ninguno mirando: toda función que sirva o
 * acepte contenido tiene que repetir lo que comprobaba la regla.
 *
 * Devuelve `{ ok: true }` o lanza un CÓDIGO. Ni una frase para el usuario: la
 * monta la app en los cinco idiomas (`moderacion_textos.dart`).
 */
/** Cuántos moods inventados DISTINTOS puede ponerse una persona en una hora.
 * Volver a ponerse uno que ya contó en la ventana no gasta. Ver (e). */
const MOODS_PROPIOS_POR_HORA = 10;

/**
 * Ventana fija por persona, en `limites/`. Es el mismo motor que el freno del
 * buscador y el del mapa (`dentroDelRitmo` en index.js), escrito aquí para no
 * hacer que este módulo dependa de aquél —`index.js` ya depende de éste, y una
 * dependencia de vuelta sería un ciclo—.
 *
 * Si el contador falla, se deja pasar: un freno roto no puede dejar a nadie sin
 * poder ponerse un mood.
 *
 * `distinto` (opcional) es la clave canónica del texto. Con ella se cuentan
 * TEXTOS distintos, no llamadas: la app llama a `ponerMoodPropio` también al
 * REUTILIZAR uno de «Mis moods» (fila de Home, hoja, pantalla de todos), y
 * contando llamadas quien alternaba entre dos moods guardados se quedaba
 * bloqueado a la décima vez con «Demasiados moods nuevos» sin haber inventado
 * ninguno. Cazado el 6-nov por `qa/mis-moods-home.mjs`. Lo que el freno quiere
 * parar —probar textos en serie para colar uno— sigue igual de parado.
 */
async function dentroDelRitmo(clave, tope, ventanaMs, distinto = null) {
  const ref = db.doc(`limites/${clave}`);
  try {
    return await db.runTransaction(async (tx) => {
      const d = await tx.get(ref);
      const t = Date.now();
      const inicio = d.exists ? d.get('inicio') || 0 : 0;
      const cuenta = d.exists ? d.get('cuenta') || 0 : 0;
      const previos = d.exists && Array.isArray(d.get('vistos')) ? d.get('vistos') : [];
      if (t - inicio >= ventanaMs) {
        tx.set(ref, { inicio: t, cuenta: 1, vistos: distinto ? [distinto] : [] });
        return true;
      }
      if (distinto && previos.includes(distinto)) return true;
      if (cuenta >= tope) return false;
      tx.set(ref, { inicio, cuenta: cuenta + 1, vistos: distinto ? [...previos, distinto] : previos });
      return true;
    });
  } catch (e) {
    console.log(`freno ${clave}: ${e.message}`);
    return true;
  }
}

exports.ponerMoodPropio = onCall(async (req) => {
  const uid = req.auth && req.auth.uid;
  if (!uid) throw new HttpsError('unauthenticated', 'sin sesión');

  const m = req.data && req.data.mood;
  if (m === null || m === undefined) {
    // La clave se va con el mood: es lo que usa el barrido de retirada
    // (`onMoodRetirado`) para encontrar quién lo lleva puesto, y una clave
    // huérfana haría que le retiraran a alguien un mood que ya no tiene.
    await db.doc(`users/${uid}`).update({
      moodPropio: FieldValue.delete(),
      moodPropioClave: FieldValue.delete(),
    });
    return { ok: true, quitado: true };
  }
  if (typeof m !== 'object' || Array.isArray(m)) throw new HttpsError('invalid-argument', 'mood');

  // Lo mismo que comprobaba la regla, otra vez. Ver la cabecera.
  const texto = typeof m.texto === 'string' ? m.texto.replace(/\s+/g, ' ').trim() : '';
  const emoji = typeof m.emoji === 'string' ? m.emoji : '';
  const base = typeof m.base === 'string' ? m.base : '';
  if (!texto || texto.length > TEXTO_MAX) throw new HttpsError('invalid-argument', 'texto');
  if (!emoji || emoji.length > EMOJI_MAX) throw new HttpsError('invalid-argument', 'emoji');
  if (!MOODS.includes(base)) throw new HttpsError('invalid-argument', 'base');
  // Un MENOR (o alguien sin mundo conocido) no puede ponerse fiesta/after ni
  // un texto con alcohol: ver `moodPermitido` en mundos.js. Se mira la ficha,
  // no el token, que es la verdad del servidor. Se carga aquí y no arriba
  // porque mundos.js coge Firestore al cargarse.
  const mundos = require('./mundos');
  if (!mundos.moodPermitido(await mundos.mundoDe(uid), { base, textos: [texto] })) {
    throw new HttpsError('permission-denied', 'solo-adultos');
  }

  // El emoji por piezas: un mapa de enteros y nada más. La regla se conformaba
  // con `is map`; aquí se puede afinar, y se afina — un mapa con cualquier cosa
  // dentro viaja en TODAS las consultas de Cerca.
  let comp = null;
  if (m.comp && typeof m.comp === 'object' && !Array.isArray(m.comp)) {
    comp = {};
    for (const [k, v] of Object.entries(m.comp)) {
      if (typeof k === 'string' && k.length <= 24 && Number.isInteger(v)) comp[k] = v;
    }
    // ── LOS AÑADIDOS (`x`) SON UNA LISTA, no un entero ─────────────────────
    //
    // El filtro de arriba sólo deja pasar enteros, y `x` (gafas, corona,
    // orejas…) es una lista de índices: se caía SIN AVISAR. El mood se ponía,
    // pero en la ficha —y por tanto en la Home, Cerca y el mapa— salía la bola
    // pelada, mientras «Mis moods» (que escribe la app directamente) sí los
    // tenía. Cazado el 6-nov por `qa/mood-propio.mjs` comparando capturas.
    // Se acepta afinado: enteros pequeños, sin repetir y como mucho
    // `kEmojiMaxExtras` (3), igual que lee `EmojiComp.fromMap`.
    if (Array.isArray(m.comp.x)) {
      const x = [];
      for (const e of m.comp.x) {
        if (Number.isInteger(e) && e >= 0 && e < 64 && !x.includes(e)) x.push(e);
        if (x.length >= 3) break;
      }
      comp.x = x;
    }
  }

  const r = revisa(texto);
  if (r.nivel !== 'limpio' && r.nivel !== 'bloqueo') await registra(uid, 'moodPropio', texto, r);
  if (seRetira(r.nivel)) throw new HttpsError('invalid-argument', 'moderacion', { nivel: r.nivel });

  // ── LA CLAVE CANÓNICA, EN LA FICHA ──────────────────────────────────────
  //
  // Es la misma que juntan las denuncias (`canon(texto, true)`), y está aquí
  // por una razón concreta: cuando un texto se retira hay que quitárselo a
  // TODAS las fichas que lo lleven puesto, no sólo a la primera. Con este campo
  // eso es una consulta; sin él, sería recorrer `users` entero — y entonces la
  // retirada dejaría de ser en caliente. Ver `functions/catalogo.js`.
  const clave = canon(texto, true);

  // ── LA PUERTA: lo que ya se retiró no vuelve a entrar ───────────────────
  //
  // Cierra la carrera evidente del catálogo común: entre que un texto se retira
  // y termina el barrido de las fichas, alguien puede ponérselo. Con esto no
  // llega a ponérselo nunca. Cuesta una lectura.
  if (clave) {
    // ── ESTA LECTURA FALLA CERRADA, y es a propósito ──────────────────────
    //
    // Llevaba `.catch(() => null)`, o sea que **si la lectura fallaba, la
    // puerta se abría**: un texto ya retirado volvía a publicarse. Y no era
    // teórico — el 21-ago el emulador saturado devolvía `DEADLINE_EXCEEDED` a
    // cualquier lectura, así que el camino de fallo estaba abierto de verdad.
    // Es el mismo fallo que tenía `minimoDenunciantes` y la misma cura: cuando
    // no se puede comprobar algo, se dice que no y se pide reintentar. Cuesta
    // un mood que tarda un segundo más; lo otro cuesta republicar lo retirado.
    const fuera = await db.doc(`moodsRetirados/${clave}`).get().catch(() => 'fallo');
    if (fuera === 'fallo') throw new HttpsError('unavailable', 'reintenta');
    if (fuera.exists) {
      // ── Salvo que ESTA persona tenga inmunidad sobre ESTE texto ─────────
      //
      // Es lo que deja `reclamarMood` cuando a alguien le retiraron su mood por
      // denuncia y resulta que el texto estaba limpio. Antes, reclamar BORRABA
      // `moodsRetirados`, o sea que una sola persona reabría el texto para toda
      // la app — deshacer con un toque lo que costó N denuncias. Ahora la
      // reapertura es sólo para quien reclamó; que se reabra para todos es una
      // decisión de una persona, y la toma mirando `reclamada: true`.
      const inm = await db.doc(`moderacionInmunidad/${uid}`).get().catch(() => 'fallo');
      if (inm === 'fallo') throw new HttpsError('unavailable', 'reintenta');
      const hasta = inm.exists ? inm.get('hasta') : null;
      const vale = inm.exists && inm.get('clave') === clave
        && (hasta && typeof hasta.toMillis === 'function' ? hasta.toMillis() : 0) > Date.now();
      if (!vale) throw new HttpsError('invalid-argument', 'moderacion', { nivel: 'retirado' });
    }
  }

  // ── (e) TOPE DE CREACIÓN POR PERSONA ───────────────────────────────────
  //
  // Inventarse moods es barato y, con catálogo común, inventárselos en serie es
  // la forma de intentar colar uno. El cajón ya está topado en 20
  // (`kMisMoodsMax`), pero eso limita lo GUARDADO, no lo puesto.
  //
  // Si el contador falla se DEJA PASAR: un freno roto no puede dejar a nadie sin
  // poder ponerse un mood.
  if (!(await dentroDelRitmo(`moodPropio_${uid}`, MOODS_PROPIOS_POR_HORA, 3600 * 1000, clave || null))) {
    throw new HttpsError('resource-exhausted', 'Demasiados moods nuevos seguidos. Espera un rato.');
  }

  await db.doc(`users/${uid}`).update({
    moodPropio: { texto, emoji, base, ...(comp && Object.keys(comp).length ? { comp } : {}) },
    moodPropioClave: clave,
  });

  // ── EL REGISTRO, para poder ordenar el catálogo por uso ─────────────────
  //
  // Colección propia y NO `moods/`, que es donde van los del catálogo: ese
  // registro lo consume además el resumen mensual (`resumen.js`), donde una
  // fila es «has puesto un mood» y cuenta para tus horas y tus noches. Un mood
  // propio no renueva la caducidad ni sube `moodsCount` —está decidido así en
  // `repo.dart`—, así que meterlo ahí le inflaría a cada uno su resumen.
  //
  // Sin esto, los moods que se inventa la gente serían invisibles para el
  // recuento del catálogo: contaría cero de ellos, para siempre. Ver
  // `functions/catalogo.js`.
  await db.collection('moodsPropios').add({
    userId: uid, texto, clave, base, createdAt: FieldValue.serverTimestamp(),
  }).catch((e) => console.log(`apuntar mood propio de ${uid}: ${e.message}`));

  return { ok: true };
});

/**
 * ── LÁPIDA: `onFichaModerada`. No hace nada, y tiene que estar. ──────────────
 *
 * Este export existió durante media hora (fue el nombre nuevo del disparador de
 * arriba) y se revirtió. El emulador de funciones **no olvida un disparador que
 * desaparece**: se queda registrado, y en CADA escritura de `users` —o sea, en
 * cada `lastOnline`, que es la escritura más frecuente de la app— intenta
 * invocarlo, no lo encuentra («Failed to find function … in the loaded module»),
 * mata el runtime y se lleva por delante las invocaciones que iban en él. Medido:
 * 192 veces en un rato, y con ellas media docena de falsos negativos en el
 * barrido de QA que parecían fallos del filtro y no lo eran.
 *
 * La cura de verdad es reiniciar los emuladores, y eso no lo puede provocar un
 * nombre: hay una docena de agentes trabajando encima. Así que se le da un
 * cuerpo vacío para que la invocación termine bien y no mate nada.
 *
 * **Se borra el día que se reinicien los emuladores por cualquier otro motivo.**
 * Si al borrarlo vuelven los «Failed to find function», es que aún no se habían
 * reiniciado: volver a ponerlo.
 */
exports.onFichaModerada = onDocumentWritten('users/{uid}', async () => {});

// Para los guiones de QA, el test y el repaso de lo que ya estaba escrito.
exports.revisa = revisa;
exports.canon = canon;
exports.coincide = coincide;
exports.candidatos = candidatos;
exports.seRetira = seRetira;
exports.registra = registra;
exports.LISTAS = LISTAS;

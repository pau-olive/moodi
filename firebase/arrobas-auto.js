/**
 * ── PONERLE ARROBA A QUIEN NACE SIN ELLA ───────────────────────────────────
 *
 * El motor, aparte del guión, porque hacen falta LOS DOS SITIOS:
 *
 *  · `asignar-arrobas.js` — la pasada a mano, con simulación y `--aplicar`.
 *  · `demo.sh` (paso 6) y `barrido-qa.sh` (cada 20 min) — la red que se
 *    ejecuta sola.
 *
 * ── Por qué la red, y no sólo el guión ────────────────────────────────────
 * Porque esto ya ha pasado dos veces con dos campos distintos. `arroba` es un
 * campo que **sólo escribe el alta**: los sembradores y los barridos crean la
 * ficha con el SDK de admin y se lo saltan sin dar ningún error. Se pusieron
 * las 101 arrobas de demostración y QA a mano, y la siguiente siembra dejó 39
 * fichas sin ninguna otra vez. Exactamente lo mismo que pasó con
 * `verMeEdadMin/Max` (un documento sin el campo se cae de la consulta de Cerca)
 * y con `colorPerfil` (todas las fichas del mismo violeta).
 *
 * La lección, escrita donde se ve: **o el valor se deriva de algo que toda
 * ficha tiene —como el color, que sale del uid—, o hay una red que lo escribe
 * sola cada rato.** Confiar en que 38 barridos y media docena de sembradores se
 * acuerden no ha funcionado ni una vez.
 *
 * ── LO QUE NO HACE: tocar a las personas de verdad ────────────────────────
 * A las cuentas de personas (ni `demo_*` ni `esQA`) NO se les pone nada, y esto
 * no es prudencia: **una arroba generada TE OCUPA LA BUENA**. Las arrobas se
 * comparan por su esqueleto, así que ponerle `@pau.olive` a Pau le quita
 * `@pauolivee` — para el sistema son la misma. Se la eligen ellos al entrar
 * (hoja no descartable en el portero). Sólo con `todas: true` se salta esto, y
 * está ahí para el día que se prefiera, no porque se recomiende.
 *
 * ── ESTABLE POR PERSONA ───────────────────────────────────────────────────
 * Sale del nombre (`Nerea` → `@nerea`), y a quien ya tiene una NO se le toca.
 * Como los ids de la demostración son fijos (`demo_nerea`) y las siembras
 * escriben con `merge`, Nerea tiene la misma arroba entre siembras: no una
 * distinta cada vez.
 */
const arrobas = require('./functions/arrobas');
const { claveArroba, validaArroba } = arrobas;

/** Cuántas colas (`marta.ruiz2`, `marta.ruiz3`…) se prueban antes de rendirse. */
const MAX_INTENTOS = 30;

/**
 * ── ARROBAS QUE NO SE LE DAN A UNA CUENTA DE MENTIRA ──────────────────────
 *
 * Salió al revisar la lista antes de aplicarla: en la demostración hay una
 * persona que se llama **Pau**, y el generador le ponía `@pau`. Que es
 * exactamente el fallo del que avisa la cabecera de `asignar-arrobas.js`, sólo
 * que por la puerta de atrás: una ficha de mentira le habría quitado al dueño
 * la arroba que va a querer, y no se la puede devolver nadie —para el sistema
 * `@pau` está cogida y punto—.
 *
 * Así que hay una lista corta de arrobas apartadas para personas de verdad. A
 * la cuenta de demostración le toca la siguiente libre (`@pau2`), que en una
 * captura no se nota, y la buena sigue en el estante.
 *
 * **Hay que ampliarla** cuando entre alguien más del equipo: es más barato
 * añadir aquí un nombre que explicarle a alguien que su arroba se la quedó una
 * cuenta de prueba.
 */
const PARA_PERSONAS = new Set(['pau'].map(claveArroba));

/**
 * Copia de `proponArroba` y `proponArrobas` de `app/lib/core/arroba.dart`.
 * **Si cambia una regla allí, cámbiala aquí.** `app/test/arroba_propuesta_test.dart`
 * comprueba la de allí con nombres de verdad.
 *
 * NUNCA se parte una palabra por la mitad: se quitan palabras ENTERAS por el
 * final hasta que cabe. Antes se cortaba por el carácter 20 y a cualquiera con
 * dos apellidos le salía su nombre partido (`@jose.luis.garcia.per`).
 */
const CON = 'áàäâãåéèëêíìïîóòöôõøúùüûñçÿýšž';
const SIN = 'aaaaaaeeeeiiiioooooouuuuncyysz';

/** Las palabras aprovechables. Las de UNA letra se caen (iniciales, «i», «y»). */
function partesDeNombre(nombre) {
  const partes = [];
  let w = '';
  const cierra = () => { if (w.length > 1) partes.push(w); w = ''; };
  for (const c of String(nombre || '').toLowerCase()) {
    const i = CON.indexOf(c);
    const ch = i >= 0 ? SIN[i] : c;
    if ((ch >= 'a' && ch <= 'z') || (ch >= '0' && ch <= '9')) w += ch;
    else cierra();
  }
  cierra();
  return partes;
}

const sirve = (c) => c.length <= arrobas.ARROBA_MAX && validaArroba(c) === null;

function proponArroba(nombre) {
  const partes = partesDeNombre(nombre);
  if (!partes.length) return '';
  for (let n = partes.length; n >= 1; n--) {
    const c = partes.slice(0, n).join('.');
    if (sirve(c)) return c;
  }
  let uno = partes[0];
  if (uno.length > arrobas.ARROBA_MAX) uno = uno.slice(0, arrobas.ARROBA_MAX);
  return sirve(uno) ? uno : '';
}

/** Alternativas del PROPIO nombre, de mejor a peor. Nunca números. */
function proponArrobas(nombre, cuantas = 8) {
  const partes = partesDeNombre(nombre);
  const out = [];
  const ofrece = (c) => {
    if (out.length >= cuantas || !c || !sirve(c)) return;
    const k = claveArroba(c);
    if (out.some((x) => claveArroba(x) === k)) return;
    out.push(c);
  };
  ofrece(proponArroba(nombre));
  if (partes.length >= 2) {
    const [n, a1] = partes;
    ofrece(`${n}.${a1}`);
    ofrece(`${n}${a1}`);
    ofrece(`${n}_${a1}`);
    if (partes.length >= 3) {
      const a2 = partes[2];
      ofrece(`${n}.${a2}`);
      ofrece(`${n}${a2}`);
    }
    ofrece(`${n[0]}${a1}`);
    ofrece(`${a1}.${n}`);
  }
  if (partes.length) ofrece(partes[0]);
  return out;
}

/** ¿Es una ficha de demostración o de pruebas? */
const esDePruebas = (id, d) => id.startsWith('demo_') || d.esQA === true;

/**
 * Le pone arroba a quien no tenga.
 *
 * `aplicar: false` (lo normal) sólo calcula y devuelve lo que haría.
 * Devuelve `{ fichas, sinArroba, objetivo, personas, puestas, fallos, filas }`.
 */
async function ponArrobasQueFalten(db, { aplicar = false, todas = false, alDecir = null } = {}) {
  const di = alDecir || (() => {});
  const todosDocs = await db.collection('users').get();
  const sinArroba = todosDocs.docs.filter((d) => !d.get('arroba'));
  const objetivo = sinArroba.filter((d) => todas || esDePruebas(d.id, d.data()));

  // Las claves ya cogidas, para no proponer dos veces la misma en la misma
  // pasada: en simulación no hay documentos de reserva que lo delaten.
  const cogidas = new Set((await db.collection('arrobas').get()).docs.map((d) => d.id));

  const filas = [];
  let puestas = 0;
  let fallos = 0;
  for (const d of objetivo) {
    const nombre = d.get('name') || '';
    const base = proponArroba(nombre) || `moodi${d.id.slice(0, 6).toLowerCase().replace(/[^a-z0-9]/g, '')}`;
    // Primero las combinaciones del PROPIO nombre (`marta.lopez`, `martaruiz`,
    // `mruiz`) y sólo cuando se acaban, los números. Un número pegado detrás no
    // es el identificador de nadie, es un número de orden.
    const candidatas = [
      ...proponArrobas(nombre),
      ...Array.from({ length: MAX_INTENTOS }, (_, n) => {
        const cola = String(n + 2);
        return (base.slice(0, arrobas.ARROBA_MAX - cola.length) + cola).replace(/[._]+$/, '');
      }),
    ];
    let elegida = null;
    for (const cand of candidatas) {
      if (validaArroba(cand) !== null) continue;
      // Apartadas para personas de verdad, salvo que sea una persona de verdad
      // quien la pide (`todas`). Ver [PARA_PERSONAS].
      if (!todas && PARA_PERSONAS.has(claveArroba(cand))) continue;
      if (cogidas.has(claveArroba(cand))) continue;
      elegida = cand;
      break;
    }
    if (!elegida) {
      di(`   ?? ${d.id}  "${nombre}"  → no salió ninguna libre`);
      fallos += 1;
      continue;
    }
    cogidas.add(claveArroba(elegida));
    filas.push({ uid: d.id, nombre, arroba: elegida });
    di(`   ${aplicar ? '→ ' : '  '}${(nombre || '(sin nombre)').padEnd(24).slice(0, 24)}  @${elegida}`);
    if (!aplicar) continue;
    try {
      await arrobas.reservar(d.id, elegida);
      puestas += 1;
    } catch (e) {
      di(`      MAL ${e.message || e}`);
      fallos += 1;
    }
  }

  return {
    fichas: todosDocs.size,
    sinArroba: sinArroba.length,
    objetivo: objetivo.length,
    personas: sinArroba.length - objetivo.length,
    puestas,
    fallos,
    filas,
  };
}

module.exports = { ponArrobasQueFalten, proponArroba, proponArrobas, esDePruebas, MAX_INTENTOS };

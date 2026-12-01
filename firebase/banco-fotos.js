/**
 * EL BANCO DE FOTOS DE LA DEMO: caras y escenas fotorrealistas.
 *
 *   node banco-fotos.js            → descarga lo que falte y cuenta lo que hay
 *   node banco-fotos.js --caras 60 → cuántas caras quieres en total
 *
 * ── Por qué esto existe ────────────────────────────────────────────────────
 * Hasta ahora los avatares se DIBUJABAN con ImageMagick (ver `seed-fotos.js`).
 * Se leían bien en un círculo, pero en cuanto la ficha se abre a pantalla
 * completa cantan: son monigotes. El dueño lo pidió claro: *«genera los
 * usuarios falsos también con fotos de verdad y todo»*.
 *
 * ── De dónde salen, y por qué de ahí y no de un banco de fotos ─────────────
 * Las caras son **generadas**: `thispersondoesnotexist.com` devuelve un retrato
 * de 1024×1024 de una persona **que no existe**. Fotorrealista, y sin nadie
 * detrás.
 *
 * Lo fácil habría sido tirar de un banco de avatares (`randomuser.me`,
 * `xsgames.co`): son fotos de personas REALES. Poner la cara de alguien de
 * verdad en un perfil inventado de una app para conocer gente —con su mood, su
 * sitio y sus conversaciones— es un problema de derechos y de imagen que no se
 * arregla luego: esas capturas acaban en tiendas de aplicaciones, en
 * presentaciones y en el repositorio para siempre. La nota que ya estaba en la
 * cabecera de `seed-fotos.js` decía exactamente esto, y sigue valiendo; lo que
 * cambia es que ahora hay una tercera opción que antes no se usó: caras que
 * parecen fotos y no son de nadie.
 *
 * Las escenas (historias) son fotos reales de sitios y de cosas, pedidas POR
 * TEMA a Openverse con licencia `cc0` (dominio público: uso comercial y sin
 * atribución obligatoria). Se piden por tema y no al azar porque una historia
 * de alguien que ha salido de fiesta con foto de un teclado no se sostiene:
 * cada mood tiene sus temas —concierto y neón para «fiesta», amanecer para
 * «after», terraza y café para «relax»—. Openverse es el mismo catálogo que ya
 * usa la búsqueda de música de la app; el detalle de que en anónimo el tope de
 * página es 20 (21 da 401, y no es cupo) está en `docs/openverse.md`.
 *
 * De quién es cada foto queda apuntado en `data/banco/escenas/creditos.json`.
 * En CC0 no hace falta citar, pero saber de dónde salió una imagen que acaba en
 * una captura de la tienda de aplicaciones sí.
 *
 * ── HAY QUE REPASAR LAS CARAS A OJO ───────────────────────────────────────
 * El generador saca **de todo, también menores**: de las 200 primeras, 26 eran
 * caras de niños o de adolescentes. Una de ellas acabó de foto de perfil de la
 * cuenta de demostración, la de alguien de 29 años, en una app para conocer
 * gente. Eso no es un detalle de calidad: es inaceptable, y no lo detecta nadie
 * automáticamente.
 *
 * Así que cuando se baje banco nuevo hay que MIRARLO, en hojas de contactos:
 *
 *     cd banco-fotos/caras
 *     montage $(ls *.jpg | head -50) -tile 10x5 -geometry 96x96+2+2 /tmp/hoja.png
 *
 * y mover lo que no valga a `banco-fotos/descartadas/` (no borrarlo: si se
 * borra, la siguiente descarga vuelve a bajar hasta el mismo número y se puede
 * repetir el trabajo sobre las mismas caras). `repartirCaras` sólo mira
 * `caras/`, así que con moverlas basta.
 *
 * ── Se descarga UNA VEZ ────────────────────────────────────────────────────
 * Queda en `data/banco/`, fuera de git (son megas de JPEG). Volver a lanzar la
 * siembra no baja nada: si el banco está, se usa. Y por eso mismo el reparto
 * es ESTABLE — ver `repartirCaras`.
 */
const { execFileSync } = require('child_process');
const fs = require('fs');
const path = require('path');

// FUERA de `firebase/data/`: esa carpeta es la del EMULADOR (de ahí importa y
// ahí exporta), y se vacía sola. El banco entero desapareció una vez por estar
// dentro, con las 200 caras ya bajadas.
const DIR = path.join(__dirname, '..', 'banco-fotos');
const CARAS = path.join(DIR, 'caras');
const ESCENAS = path.join(DIR, 'escenas');

const UA = 'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 Chrome/126 Safari/537.36';

const listar = (d) => (fs.existsSync(d) ? fs.readdirSync(d).filter((f) => f.endsWith('.jpg')).sort() : []);

/** Baja una URL a un fichero. Devuelve `false` si no salió una imagen. */
function baja(url, destino, referente) {
  const tmp = destino + '.parte';
  try {
    const args = ['-s', '-L', '--max-time', '45', '-A', UA];
    if (referente) args.push('-e', referente);
    args.push('-o', tmp, url);
    execFileSync('curl', args, { stdio: 'ignore' });
    // Que pese poco casi siempre significa que ha llegado un HTML de error, no
    // una foto. Comprobarlo aquí ahorra descubrirlo con 200 avatares rotos.
    if (!fs.existsSync(tmp) || fs.statSync(tmp).size < 8000) throw new Error('respuesta demasiado corta');
    execFileSync('identify', [tmp], { stdio: 'ignore' });
    fs.renameSync(tmp, destino);
    return true;
  } catch {
    try { fs.unlinkSync(tmp); } catch { /* no estaba */ }
    return false;
  }
}

/**
 * Deja `cuantas` caras en el banco. Las que ya estén NO se vuelven a bajar.
 *
 * Cada petición devuelve un retrato distinto, así que se comprueba por huella
 * que no haya repetidos: dos personas con la misma cara en una lista de gente
 * cercana se ve al instante.
 */
function descargaCaras(cuantas) {
  fs.mkdirSync(CARAS, { recursive: true });
  const { createHash } = require('crypto');
  const huellas = new Set(
    listar(CARAS).map((f) => createHash('md5').update(fs.readFileSync(path.join(CARAS, f))).digest('hex')),
  );
  let n = listar(CARAS).length;
  let fallos = 0;
  while (n < cuantas && fallos < 25) {
    const destino = path.join(CARAS, String(n).padStart(3, '0') + '.jpg');
    const ok = baja(
      `https://thispersondoesnotexist.com/random-person.jpeg?${Date.now()}${n}`,
      destino,
      'https://thispersondoesnotexist.com/',
    );
    if (!ok) { fallos += 1; continue; }
    const h = createHash('md5').update(fs.readFileSync(destino)).digest('hex');
    if (huellas.has(h)) { fs.unlinkSync(destino); fallos += 1; continue; }
    huellas.add(h);
    // 1024 es más de lo que hace falta y son medio mega cada una: a 640 se ve
    // igual en la ficha a pantalla completa y el banco entero baja a un tercio.
    execFileSync('magick', [destino, '-resize', '640x640^', '-gravity', 'center',
      '-extent', '640x640', '-quality', '86', destino]);
    n += 1;
    fallos = 0;
    if (n % 10 === 0) console.log(`   caras: ${n}/${cuantas}`);
  }
  if (n < cuantas) console.log(`   AVISO: sólo ${n} caras (la fuente dejó de contestar)`);
  return n;
}

/**
 * Los temas, y a qué mood pega cada uno.
 *
 * El nombre del fichero lleva el tema delante (`fiesta-003.jpg`) para que
 * `escenaDe` pueda elegir por mood sin más índice que el listado del directorio.
 */
const TEMAS = {
  fiesta: ['concert crowd night', 'nightclub neon lights', 'live music stage',
    'disco ball party', 'festival night lights', 'dj booth club', 'crowd hands up'],
  after: ['city sunrise rooftop', 'empty street dawn', 'morning skyline city',
    'first light city', 'breakfast morning table'],
  // «park bench trees» traía tanto parque nevado y tanto árbol pelado que una
  // historia de relax parecía de otra estación. Las de ahora son de sitio
  // templado y con gente o con mesa, que es lo que cuenta «estoy tranquilo».
  relax: ['cafe terrace table', 'sunset beach calm', 'coffee cup window',
    'summer park picnic', 'rooftop pool evening', 'hammock garden'],
  // Se pedían cuatro cosas y una —«street food market»— devolvía el mismo
  // puesto una y otra vez: la mitad de las escenas de «conocer» eran la misma
  // parada de brochetas, y el mercadillo abarrotado que salía acabó de fondo
  // de «Quiero conocer gente», que no es lo mismo. Ahora se pide gente en una
  // mesa o en una barra, no multitudes ni puestos.
  conocer: ['restaurant table friends', 'bar counter drinks', 'coffee shop people',
    'rooftop bar people', 'city street evening', 'bookshop interior'],
  // SIN GRAFITI. Era la mitad del tema y es la mitad del problema: una pared
  // pintada trae TEXTO que no ha elegido nadie —salieron un «BEND OVER», un
  // «ORGY VANS» y, lo peor, un tag que ponía «Pulse», que delante de un cliente
  // se lee como el memorial de la matanza de Orlando y acabó de fondo en la
  // tarjeta de Alex—. No hay forma de repasar el texto de una pared a escala,
  // así que el tema se pide sin ellas: gente pasándolo bien de día.
  buen_rollo: ['picnic blanket park', 'friends laughing outdoors', 'beach friends summer',
    'summer terrace plants', 'bicycle city sunny', 'ice cream summer',
    'festival day crowd', 'sunny park friends'],
};

/**
 * DEL MOOD AL TEMA DEL BANCO. No son la misma lista y por eso hace falta:
 * los moods de la app son seis (`app/lib/core/mood.dart`) y los temas del banco
 * son cinco, con dos nombres que NO coinciden. Sin esta traducción,
 * `escenaDe(clave, 'conocer_gente')` no encontraba ni un fichero que empezara
 * por `conocer_gente-`, se caía al «vale cualquiera» y a la gente que quiere
 * conocer gente le salían fotos de discoteca; igual con `no_molestar`.
 *
 *   · `conocer_gente` → `conocer`, que es como se bajaron.
 *   · `no_molestar`   → `relax`: quien no quiere que le molesten está en casa,
 *                       no en un concierto. Es el tema que menos desentona.
 *   · sin mood        → `relax`, por lo mismo.
 */
const TEMA_DE_MOOD = {
  conocer_gente: 'conocer',
  no_molestar: 'relax',
  fiesta: 'fiesta',
  after: 'after',
  relax: 'relax',
  buen_rollo: 'buen_rollo',
};

const temaDeMood = (mood) => TEMA_DE_MOOD[mood] || 'relax';

/** Recorta una foto a 9:16 sin deformarla y la deja a 720×1280. */
function aVertical(fichero) {
  execFileSync('magick', [fichero, '-auto-orient', '-resize', '720x1280^',
    '-gravity', 'center', '-extent', '720x1280', '-quality', '84', fichero]);
}

/**
 * Deja escenas verticales en el banco, `porTema` de cada tema.
 *
 * Openverse devuelve la ficha, no la foto: hay que bajar el `url` de cada
 * resultado aparte. Se piden más de las que hacen falta porque una parte se
 * cae (enlaces muertos de Flickr, imágenes diminutas, GIF disfrazados de JPEG).
 */
function descargaEscenas(porTema) {
  fs.mkdirSync(ESCENAS, { recursive: true });
  const creditos = fs.existsSync(path.join(ESCENAS, 'creditos.json'))
    ? JSON.parse(fs.readFileSync(path.join(ESCENAS, 'creditos.json'), 'utf8'))
    : {};

  // Lo que YA se miró: lo que está puesto y lo que se apartó a mano por malo.
  // Sin esto, cada descarga volvía a bajar la misma foto —Openverse contesta lo
  // mismo a la misma consulta—, así que el parque nevado que alguien descartó
  // reaparecía a la pasada siguiente, y de paso salían repetidas dentro de la
  // misma tanda (había cuatro fotos del mismo puesto de brochetas).
  const descartados = path.join(DIR, 'descartadas-escenas', 'creditos.json');
  const vistas = new Set(
    [creditos, fs.existsSync(descartados) ? JSON.parse(fs.readFileSync(descartados, 'utf8')) : {}]
      .flatMap((c) => Object.values(c).map((v) => v.origen))
      .filter(Boolean),
  );

  for (const [tema, consultas] of Object.entries(TEMAS)) {
    let n = listar(ESCENAS).filter((f) => f.startsWith(tema + '-')).length;
    for (const q of consultas) {
      if (n >= porTema) break;
      const api = 'https://api.openverse.org/v1/images/?q=' + encodeURIComponent(q)
        // 20 y no más: en anónimo, 21 devuelve 401. Ver `docs/openverse.md`.
        + '&license=cc0&page_size=20&mature=false';
      let ficha;
      try {
        ficha = JSON.parse(execFileSync('curl', ['-s', '-A', UA, '--max-time', '30', api],
          { encoding: 'utf8', maxBuffer: 8 << 20 }));
      } catch { continue; }
      for (const r of ficha.results || []) {
        if (n >= porTema) break;
        if (vistas.has(r.foreign_landing_url)) continue;
        const destino = path.join(ESCENAS, `${tema}-${String(n).padStart(3, '0')}.jpg`);
        if (!baja(r.url, destino)) continue;
        try { aVertical(destino); } catch { fs.unlinkSync(destino); continue; }
        creditos[path.basename(destino)] = {
          titulo: r.title, autor: r.creator, licencia: r.license, origen: r.foreign_landing_url,
        };
        vistas.add(r.foreign_landing_url);
        n += 1;
      }
    }
    console.log(`   escenas ${tema}: ${n}`);
  }
  fs.writeFileSync(path.join(ESCENAS, 'creditos.json'), JSON.stringify(creditos, null, 1));
  return listar(ESCENAS).length;
}

// ── Lo que usa la siembra ──────────────────────────────────────────────────

const hayBanco = () => listar(CARAS).length > 0;

/**
 * LA CLASIFICACIÓN DEL BANCO, repasada a ojo.
 *
 * `caras/clasificacion.json` dice de cada retrato si es de mujer u hombre y si
 * se ve joven (veintipocos-treintaipocos) o mayor:
 *
 *     mj = mujer joven   mm = mujer mayor
 *     hj = hombre joven  hm = hombre mayor
 *
 * Está escrito en un fichero y no adivinado en tiempo de ejecución **porque
 * aquí no hay nada que lo pueda adivinar**: son caras generadas, sin etiqueta
 * ninguna, y meter un clasificador de sexo y edad para sembrar una demo es
 * peor negocio que mirarlas una vez. Cómo se rehace, si algún día se baja banco
 * nuevo: hojas de contactos con `montage` (ver la nota de arriba sobre repasar
 * las caras) y se anota. Ese repaso es además el que aparta a los MENORES, que
 * es la razón por la que hay que hacerlo sí o sí.
 *
 * Si el fichero no está, todo esto se apaga solo y se reparte como siempre.
 */
function clasificacion() {
  const f = path.join(CARAS, 'clasificacion.json');
  if (!fs.existsSync(f)) return null;
  try { return JSON.parse(fs.readFileSync(f, 'utf8')); } catch { return null; }
}

/**
 * **Reparte las caras entre la gente, sin repetir.**
 *
 * No se coge la cara por un hash del uid: con 148 personas y 200 caras eso da
 * parejas repetidas casi seguro (el problema del cumpleaños), y dos vecinos
 * con la misma cara en «Cerca» es lo primero que se ve.
 *
 * Se ordena la gente por uid y se le da a cada uno la siguiente cara de LA
 * COLA QUE LE TOCA. Es ESTABLE: mientras el banco y la lista no cambien, Laura
 * sigue teniendo la cara de Laura entre siembras, que es lo que permite
 * comparar las capturas de QA de un día con las del siguiente.
 *
 * ── Por qué hay colas y no una sola lista ─────────────────────────────────
 * Dos motivos, y el primero es el que manda:
 *
 *  1. **El nombre y la cara tienen que pegar.** La gente sembrada se llama
 *     Aitana, Bruno, Claudia, Iván… Repartiendo por orden alfabético a secas,
 *     a Bruno le tocaba lo que tocase, y una cara de mujer en la ficha de
 *     Bruno se ve al instante — es de lo primero que canta en una demo.
 *  2. **La demo es de salir.** Con las colas ordenadas «joven primero», la
 *     mayoría de las fichas que se ven en Home y en Cerca son de gente de
 *     veintipocos-treintaipocos, que es de quien va la app, sin que
 *     desaparezcan los demás: cuando se acaban las jóvenes se sigue por las
 *     mayores, así que el barrio no queda convertido en un anuncio.
 *
 * `personas` admite las dos formas: `'uid'` a secas (y entonces esto se
 * comporta como antes) o `{ uid, mujer }`, que es lo que manda la siembra.
 * A quien venga con `mujer` sin decidir se le da cola de mujer joven: es la
 * más larga, y es hacia donde tiene que caer la duda en esta demo.
 */
function repartirCaras(personas) {
  const caras = listar(CARAS);
  const reparto = new Map();
  if (!caras.length) return reparto;

  const gente = [...personas]
    .map((p) => (typeof p === 'string' ? { uid: p, mujer: null } : p))
    .sort((a, b) => (a.uid < b.uid ? -1 : 1));

  const clas = clasificacion();
  if (!clas) {
    // Sin clasificación, el reparto de siempre: una cara a cada uno, por orden.
    gente.forEach((p, i) => {
      reparto.set(p.uid, fs.readFileSync(path.join(CARAS, caras[i % caras.length])));
    });
    return reparto;
  }

  const de = (...codigos) => caras.filter((f) => codigos.includes(clas[f]));
  // Jóvenes delante y mayores detrás, en cada cola. Y las que no estén
  // clasificadas al final del todo, para que no se cuelen antes que una que sí
  // se miró.
  const colas = {
    mujer: [...de('mj'), ...de('mm'), ...de(undefined)],
    hombre: [...de('hj'), ...de('hm'), ...de(undefined)],
  };
  const usadas = new Set();
  const siguiente = (cola) => {
    const libre = colas[cola].find((f) => !usadas.has(f));
    // Si una cola se agota (más hombres que caras de hombre, por ejemplo), se
    // tira de lo que quede antes que dejar a alguien sin cara: una ficha sin
    // foto en medio del reparto se lee como un fallo, no como una decisión.
    const f = libre || caras.find((x) => !usadas.has(x)) || caras[0];
    usadas.add(f);
    return f;
  };

  for (const p of gente) {
    reparto.set(p.uid, fs.readFileSync(path.join(CARAS, siguiente(p.mujer === false ? 'hombre' : 'mujer'))));
  }
  return reparto;
}

/**
 * Una escena para una historia, **del tema que pega con el mood**.
 *
 * La misma clave da siempre la misma foto: si cambiara en cada siembra, las
 * capturas de QA de ayer dejarían de valer para comparar con las de hoy.
 *
 * Si de ese mood no hay nada bajado, vale cualquiera antes que devolver nada:
 * una historia sin foto es un agujero negro a pantalla completa.
 */
function escenaDe(clave, mood) {
  const todas = listar(ESCENAS);
  if (!todas.length) return null;
  const tema = temaDeMood(mood);
  const suyas = todas.filter((f) => f.startsWith(tema + '-'));
  const fotos = suyas.length ? suyas : todas;
  let h = 2166136261;
  for (const c of String(clave)) { h ^= c.charCodeAt(0); h = Math.imul(h, 16777619); }
  return fs.readFileSync(path.join(ESCENAS, fotos[(h >>> 0) % fotos.length]));
}

module.exports = { hayBanco, repartirCaras, escenaDe, temaDeMood, CARAS, ESCENAS };

if (require.main === module) {
  const arg = (n, d) => {
    const i = process.argv.indexOf(n);
    return i > 0 ? parseInt(process.argv[i + 1], 10) : d;
  };
  const nCaras = arg('--caras', 200);
  // Por TEMA, no en total: son cinco temas.
  const nEscenas = arg('--escenas', 14);
  console.log(`Banco de fotos en ${DIR}`);
  console.log(`  caras (generadas, no existe nadie): ${descargaCaras(nCaras)}`);
  console.log(`  escenas (Openverse cc0, por tema): ${descargaEscenas(nEscenas)}`);
}

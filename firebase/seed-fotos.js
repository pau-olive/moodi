/**
 * Siembra FOTOS de la gente de la beta: una foto de perfil a cada uno y, a
 * unos cuantos, historias — vivas, y también alguna destacada ya caducada, que
 * es el caso interesante (la que se queda en el perfil).
 *
 *   node seed-fotos.js
 *
 * Va aparte de `seed.js` porque necesita el emulador de Storage levantado y
 * porque tarda (unas cuantas imágenes). Si se vuelve a lanzar, no duplica:
 * borra antes las fotos `demo: true`.
 *
 * ── De dónde salen las imágenes ────────────────────────────────────────────
 * Se DIBUJAN aquí con ImageMagick, con un azar reproducible a partir del uid.
 * No hay ni una cara real, ni un banco de imágenes, ni un solo byte de foto en
 * el repositorio: son datos de demostración de una app de conocer gente, y una
 * cara de verdad ahí es un problema de derechos y de privacidad para siempre.
 *
 *   · perfil   → avatar ilustrado (fondo en degradado + persona plana). A
 *                tamaño de círculo se lee como una foto de perfil, y cada
 *                persona sale distinta y reconocible: piel, pelo, corte, ropa,
 *                gafas y fondo salen del uid, así que Laura es siempre Laura.
 *   · historia → una noche inventada: cielo en degradado, luces desenfocadas
 *                y siluetas a contraluz. Vertical (9:16), que es como la pinta
 *                el visor a pantalla completa.
 *
 * Eso es lo que queda de RESPALDO. Lo que se siembra de verdad sale de los dos
 * bancos, que se bajan aparte y no viven en git: `banco-fotos.js` (caras
 * generadas de gente que no existe + escenas de licencia libre) y
 * `banco-videos.js` (clips de Coverr, licencia comercial comprobable). Unas
 * cuantas historias son VÍDEO: la app sabe reproducirlo desde siempre y la
 * demo lo enseñaba todo congelado.
 *
 * Antes eran rectángulos de color con la inicial encima. Se veían como lo que
 * eran —marcadores— y con eso no se puede juzgar ni el diseño ni el producto:
 * el visor de historias enseñaba una "A!" a pantalla completa.
 */
// Una siembra cada vez: el porqué y el cómo, en `cerrojo.js`.
//
// SÓLO al llamarlo a mano, igual que en `seed.js` y por lo mismo:
// `cerrojo.js` relanza el guion por debajo de `flock`, así que si se tomara
// al importarlo, un `require('./seed-fotos.js')` para reutilizar los dibujos
// volvería a arrancar este fichero como programa principal y resembraría de
// rebote.
if (require.main === module) require('./cerrojo.js').tomar(__filename);

process.env.FIRESTORE_EMULATOR_HOST ||= '127.0.0.1:8181';
process.env.FIREBASE_AUTH_EMULATOR_HOST ||= '127.0.0.1:9099';
process.env.FIREBASE_STORAGE_EMULATOR_HOST ||= '127.0.0.1:9199';

const { execFileSync } = require('child_process');
const { randomUUID } = require('crypto');
const fs = require('fs');
const os = require('os');
const path = require('path');

const { initializeApp } = require('firebase-admin/app');
const { getFirestore, Timestamp, FieldValue } = require('firebase-admin/firestore');
const { getStorage } = require('firebase-admin/storage');

// El banco de fotos: caras generadas y escenas de licencia libre. Si no está
// bajado, todo lo de abajo se cae a los dibujos de siempre. Ver
// `banco-fotos.js`, que además explica por qué las caras son GENERADAS y no de
// un banco de avatares de personas reales.
const banco = require('./banco-fotos.js');
// Y el de VÍDEOS: los mismos cinco temas, pero en movimiento. Va aparte porque
// un clip son dos ficheros (el mp4 y su portada) y porque su origen y su
// licencia no son los del banco de fotos. Ver `banco-videos.js`.
const bancoVideo = require('./banco-videos.js');

const BUCKET = process.env.STORAGE_BUCKET || 'demo-moodi.appspot.com';

initializeApp({ projectId: process.env.GCLOUD_PROJECT || 'demo-moodi', storageBucket: BUCKET });
const db = getFirestore();
const bucket = getStorage().bucket(BUCKET);

/** Host por el que la app pedirá la foto. Mismo criterio que `Backend`. */
// El host por defecto es el subdominio HTTPS, no la IP de la LAN: la app se
// abre casi siempre por https://app-moodi… y una URL en claro la bloquea el
// navegador por mixed content, así que las fotos sembradas no se veían.
// Para sembrar contra la LAN: MOODI_FOTOS_HOST=http://<ip-de-la-lan>:9199
const HOST_FOTOS = process.env.MOODI_FOTOS_HOST || 'http://localhost:9199';

// ── Azar reproducible ──────────────────────────────────────────────────────
// El mismo uid da siempre el mismo avatar. Importa: si cada siembra cambiara
// la cara de Laura, nadie podría reconocerla entre Home, Cerca y su ficha, y
// las capturas de QA de ayer dejarían de valer para comparar.
function semilla(txt) {
  let h = 2166136261;
  for (const c of txt) { h ^= c.charCodeAt(0); h = Math.imul(h, 16777619); }
  return h >>> 0;
}
function dados(txt) {
  let s = semilla(txt) || 1;
  return () => { s ^= s << 13; s >>>= 0; s ^= s >> 17; s ^= s << 5; s >>>= 0; return s / 4294967296; };
}
const elige = (d, a) => a[Math.min(a.length - 1, Math.floor(d() * a.length))];
const entre = (d, a, b) => a + d() * (b - a);
const ent = (d, a, b) => Math.round(entre(d, a, b));

// ── Avatares ───────────────────────────────────────────────────────────────
const FONDOS = [
  ['#7C5CFF', '#FFA8C5'], ['#FF6E8A', '#FFC97A'], ['#2FB6C9', '#9FE8CE'],
  ['#5A6BFF', '#C3B4FF'], ['#FF8A4C', '#FFD79A'], ['#2FC08D', '#C6F2D8'],
  ['#9B5DE5', '#FFC0E5'], ['#0EA5B7', '#96DCFB'], ['#F0567A', '#FFC0A8'],
  ['#6D5BD0', '#F6B7D2'], ['#E8574B', '#FFCDB2'], ['#3F8EFC', '#B7DDFF'],
];
const PIELES = ['#F5D5BB', '#EFC3A4', '#DEA87F', '#C48A5D', '#A06B45', '#7E5334', '#5F3E27'];
// Pesada a propósito hacia los tonos oscuros: con la lista plana salían
// demasiadas canas y las 27 fichas parecían un club de jubilados.
const PELOS = ['#241C18', '#241C18', '#3E2A1E', '#3E2A1E', '#6B4226', '#6B4226',
  '#A9683A', '#D8A33F', '#3A2C52', '#9E3D2C', '#8E939B', '#EDE7DE'];
const ROPAS = ['#20293A', '#31405F', '#432F4C', '#17544A', '#5E2739', '#123B63', '#4B4F70', '#7C4131', '#2C2C34'];

/**
 * Avatar ilustrado de 640×640, estable para cada `clave`.
 *
 * Se dibuja con las primitivas de ImageMagick y no con un SVG: el renderizador
 * de SVG que trae ImageMagick aquí **ignora los degradados** (el fondo salía
 * negro), así que el degradado lo pone `magick` y las formas van encima con
 * `-draw`.
 */
function avatar(clave, tam = 640) {
  const d = dados('av:' + clave);
  const [c1, c2] = elige(d, FONDOS);
  const piel = elige(d, PIELES);
  const pelo = elige(d, PELOS);
  const ropa = elige(d, ROPAS);
  const S = 640;
  const cx = 320, cy = ent(d, 276, 296);
  const rx = ent(d, 116, 130), ry = Math.round(rx * entre(d, 1.02, 1.10));
  const corte = elige(d, ['corto', 'flequillo', 'melena', 'melena', 'mono', 'rizos', 'gorro', 'rapado', 'corto']);
  const gafas = d() < 0.22;
  const barba = d() < 0.28 && corte !== 'melena' && corte !== 'mono';
  const pendientes = d() < 0.3;

  const dib = [];
  const D = (s) => dib.push('-draw', s);

  // 1 · halo suave detrás de la cabeza: da profundidad y evita el sello plano.
  D(`fill rgba(255,255,255,0.15) circle ${cx},${cy + 18} ${cx},${cy + 18 + Math.round(ry * 1.8)}`);
  // 2 · cuello, DEBAJO de los hombros (si va encima parece una columna).
  const cuelloY = cy + ry - 26;
  D(`fill "${piel}" roundrectangle ${cx - 40},${cuelloY} ${cx + 40},${cuelloY + 130} 34,34`);
  D(`fill rgba(0,0,0,0.10) roundrectangle ${cx - 40},${cuelloY} ${cx + 40},${cuelloY + 46} 34,34`);
  // 3 · hombros.
  const hombroY = cy + ry + ent(d, 96, 122);
  D(`fill "${ropa}" ellipse ${cx},${hombroY + 200} ${ent(d, 238, 280)},262 0,360`);
  // 4 · pelo de detrás (melena, rizos, moño).
  if (corte === 'melena') D(`fill "${pelo}" roundrectangle ${cx - rx - 26},${cy - ry - 6} ${cx + rx + 26},${cy + ry + 108} ${rx},${rx}`);
  if (corte === 'rizos') {
    for (let i = 0; i <= 12; i++) {
      const a = Math.PI * (0.02 + 0.96 * (i / 12));
      const px = Math.round(cx - Math.cos(a) * (rx + 12));
      const py = Math.round(cy - 16 - Math.sin(a) * (ry + 10));
      D(`fill "${pelo}" circle ${px},${py} ${px + ent(d, 34, 46)},${py}`);
    }
  }
  if (corte === 'mono') D(`fill "${pelo}" circle ${cx},${cy - ry - 22} ${cx + 58},${cy - ry - 22}`);
  // 5 · orejas.
  D(`fill "${piel}" circle ${cx - rx + 6},${cy + 16} ${cx - rx + 29},${cy + 16}`);
  D(`fill "${piel}" circle ${cx + rx - 6},${cy + 16} ${cx + rx + 17},${cy + 16}`);
  // 6 · masa de pelo: elipse un poco mayor y SUBIDA. Con menos de 40 px de
  //     subida la elipse de la cara se la come entera y salen todos calvos.
  const alto = corte === 'gorro' ? 46 : corte === 'rapado' ? 30 : ent(d, 42, 58);
  const gordo = corte === 'rapado' ? 4 : 14;
  if (corte !== 'gorro') D(`fill "${pelo}" ellipse ${cx},${cy - alto} ${rx + gordo},${ry + gordo + 4} 0,360`);
  // 7 · cara.
  D(`fill "${piel}" ellipse ${cx},${cy} ${rx},${ry} 0,360`);
  // 8 · flequillo, mechones y gorro, por delante de la cara.
  if (corte === 'flequillo') D(`fill "${pelo}" ellipse ${cx},${cy - ry + 34} ${rx - 2},52 0,180`);
  if (corte === 'melena') {
    D(`fill "${pelo}" ellipse ${cx - rx - 4},${cy - 10} 26,${ry - 6} 0,360`);
    D(`fill "${pelo}" ellipse ${cx + rx + 4},${cy - 10} 26,${ry - 6} 0,360`);
  }
  if (corte === 'gorro') {
    D(`fill "${pelo}" ellipse ${cx},${cy - ry + 40} ${rx + 12},${ry - 6} 180,360`);
    D(`fill rgba(0,0,0,0.18) roundrectangle ${cx - rx - 16},${cy - ry + 26} ${cx + rx + 16},${cy - ry + 58} 16,16`);
  }
  // 9 · cejas, ojos, mejillas y boca.
  const ojoY = cy + ent(d, -2, 14), sep = Math.round(rx * entre(d, 0.40, 0.47));
  D(`fill "${pelo}" fill-opacity 0.9 roundrectangle ${cx - sep - 25},${ojoY - 44} ${cx - sep + 25},${ojoY - 35} 5,5`);
  D(`fill "${pelo}" fill-opacity 0.9 roundrectangle ${cx + sep - 25},${ojoY - 44} ${cx + sep + 25},${ojoY - 35} 5,5`);
  D(`fill "#23272F" ellipse ${cx - sep},${ojoY} 12,${ent(d, 13, 16)} 0,360`);
  D(`fill "#23272F" ellipse ${cx + sep},${ojoY} 12,${ent(d, 13, 16)} 0,360`);
  D(`fill rgba(255,120,120,0.16) ellipse ${cx - sep - 16},${ojoY + 54} 34,20 0,360`);
  D(`fill rgba(255,120,120,0.16) ellipse ${cx + sep + 16},${ojoY + 54} 34,20 0,360`);
  const bocaY = cy + Math.round(ry * entre(d, 0.46, 0.56)), ba = ent(d, 28, 42);
  D(`fill none stroke rgba(70,38,34,0.70) stroke-width 9 stroke-linecap round path "M ${cx - ba},${bocaY - 5} q ${ba},${ent(d, 24, 38)} ${2 * ba},0"`);
  if (barba) D(`fill "${pelo}" fill-opacity 0.8 ellipse ${cx},${cy + Math.round(ry * 0.42)} ${rx - 12},${Math.round(ry * 0.56)} 0,180`);
  if (gafas) {
    D(`fill none stroke rgba(30,34,42,0.85) stroke-width 8 circle ${cx - sep},${ojoY} ${cx - sep + 39},${ojoY}`);
    D(`fill none stroke rgba(30,34,42,0.85) stroke-width 8 circle ${cx + sep},${ojoY} ${cx + sep + 39},${ojoY}`);
    D(`stroke rgba(30,34,42,0.85) stroke-width 7 line ${cx - sep + 39},${ojoY} ${cx + sep - 39},${ojoY}`);
  }
  if (pendientes) {
    D(`fill "#FFD166" circle ${cx - rx + 6},${cy + 44} ${cx - rx + 17},${cy + 44}`);
    D(`fill "#FFD166" circle ${cx + rx - 6},${cy + 44} ${cx + rx + 5},${cy + 44}`);
  }

  // El fondo gira sólo en múltiplos de 90°: en diagonal asoman las esquinas
  // vacías del lienzo y el avatar sale con forma de octógono.
  const radial = d() < 0.45;
  const giro = elige(d, ['0', '90', '180', '270']);
  return conMagick([
    '-size', `${S}x${S}`, radial ? `radial-gradient:${c2}-${c1}` : `gradient:${c1}-${c2}`,
    '-rotate', giro,
    ...dib,
    '-resize', `${tam}x${tam}`, '-quality', '88',
  ]);
}

// ── Historias ──────────────────────────────────────────────────────────────
/** Paleta de cada mood: cielo, luces y si en primer plano hay gente o ciudad. */
const AMBIENTES = {
  fiesta: { cielo: ['#150826', '#6A1B9A', '#E91E63'], luces: ['#FFD166', '#FF5FA2', '#B388FF', '#FFFFFF'], gente: true },
  after: { cielo: ['#0C0A1A', '#452063', '#FF7043'], luces: ['#FFB27A', '#FF7043', '#FFE0B2', '#C77DFF'], gente: true },
  relax: { cielo: ['#050F1B', '#123A52', '#2E8B8B'], luces: ['#9FE8DE', '#FFE0A3', '#7FD1FF'], gente: false },
  conocer_gente: { cielo: ['#1A0718', '#8E2A5B', '#FF8A65'], luces: ['#FFD9A0', '#FF9EC4', '#FFFFFF'], gente: true },
  buen_rollo: { cielo: ['#170F04', '#7A4A12', '#FFB74D'], luces: ['#FFE0A3', '#FFC46B', '#FFFFFF'], gente: true },
  no_molestar: { cielo: ['#0A0A12', '#20223A', '#4A4E7A'], luces: ['#8E9BFF', '#C9CCFF'], gente: false },
};

/**
 * Historia: una noche inventada, en vertical (9:16, como la pinta el visor).
 *
 * Tres capas, y las tres hacen falta. El cielo solo es un degradado bonito; las
 * luces desenfocadas ya parecen un local; y las siluetas a contraluz son lo que
 * convierte el degradado en "una foto hecha entre gente".
 */
function historia(clave, mood, ancho = 720, alto = 1280) {
  const d = dados('hi:' + clave);
  const amb = AMBIENTES[mood] || AMBIENTES.fiesta;
  const [c0, c1, c2] = amb.cielo;
  const W = ancho, H = alto;
  const corte = Math.round(H * 0.62);

  // 1 · cielo: dos franjas en degradado, una encima de otra.
  const cielo = [
    '(', '-size', `${W}x${corte}`, `gradient:${c0}-${c1}`, ')',
    '(', '-size', `${W}x${H - corte}`, `gradient:${c1}-${c2}`, ')',
    '-append',
  ];

  // 2 · luces desenfocadas. Se pintan sobre negro y se suman en modo `Screen`:
  //     así iluminan el cielo en vez de taparlo, que es lo que hace una luz.
  const focos = [];
  const F = (s) => focos.push('-draw', s);
  const n = ent(d, 26, 46);
  for (let i = 0; i < n; i++) {
    const x = ent(d, -40, W + 40), y = ent(d, 40, Math.round(H * 0.78)), r = ent(d, 8, 54);
    F(`fill-opacity ${(0.10 + d() * 0.42).toFixed(2)} fill "${elige(d, amb.luces)}" circle ${x},${y} ${x + r},${y}`);
  }
  // Tres resplandores grandes: el "fondo de local", lo que da color a la escena.
  for (let i = 0; i < 3; i++) {
    const x = ent(d, 60, W - 60), y = ent(d, 80, Math.round(H * 0.66)), r = ent(d, 150, 300);
    F(`fill-opacity 0.30 fill "${elige(d, amb.luces)}" circle ${x},${y} ${x + r},${y}`);
  }
  const luces = ['(', '-size', `${W}x${H}`, 'xc:black', ...focos, '-blur', `0x${ent(d, 14, 26)}`, ')', '-compose', 'Screen', '-composite'];

  // 3 · siluetas en primer plano, casi negras.
  const sil = [];
  const Sl = (s) => sil.push('-draw', s);
  if (amb.gente) {
    // Cabeza + hombros, solapados y a alturas distintas: así es una multitud a
    // contraluz. Una fila de bolas iguales no lo es.
    let x = ent(d, -40, 40);
    while (x < W + 70) {
      const rc = ent(d, 42, 74);
      const hy = Math.round(H * entre(d, 0.74, 0.84));
      Sl(`fill rgba(6,4,12,0.95) circle ${x},${hy} ${x + rc},${hy}`);
      Sl(`fill rgba(6,4,12,0.95) ellipse ${x},${hy + Math.round(rc * 2.7)} ${Math.round(rc * 1.9)},${Math.round(rc * 2.3)} 0,360`);
      x += ent(d, 84, 155);
    }
  } else {
    let x = -20;                                        // horizonte de edificios
    while (x < W + 40) {
      const w = ent(d, 60, 140), h = ent(d, 90, 260);
      Sl(`fill rgba(6,4,12,0.90) rectangle ${x},${H - h} ${x + w},${H}`);
      x += w + ent(d, 6, 26);
    }
  }

  return conMagick([
    ...cielo, ...luces, ...sil,
    '-blur', '0x1.2',
    // Grano: sin él el degradado sale a bandas y canta a "esto está generado".
    '-attenuate', '0.5', '+noise', 'Gaussian',
    '-quality', '82',
  ]);
}

/** Lanza `magick` con esos argumentos y devuelve el JPEG resultante. */
function conMagick(args) {
  const f = path.join(os.tmpdir(), `moodi-foto-${randomUUID()}.jpg`);
  try {
    execFileSync('magick', [...args, f]);
    return fs.readFileSync(f);
  } finally {
    fs.rmSync(f, { force: true });
  }
}

/**
 * Sube el fichero y devuelve la URL de descarga.
 *
 * El `firebaseStorageDownloadTokens` es lo que hace que la URL `?alt=media&
 * token=…` funcione: subiendo con credenciales de admin nadie lo pone solo, y
 * sin él la foto daría 403 al pintarla.
 */
async function subir(ruta, bytes, contentType = 'image/jpeg') {
  const token = randomUUID();
  // REINTENTOS (14-ago-2026): con el emulador cargado —cinco agentes probando a
  // la vez— alguna subida se corta con `write EPIPE` y, sin reintento, el
  // guion abortaba a la primera. Como lo PRIMERO que hace es borrar las fotos
  // de la siembra anterior, cada intento fallido dejaba la demo peor que
  // antes: gente sin avatar, sin aro de historia y sin destacadas. No es un
  // fallo del emulador, es un corte pasajero: al segundo intento entra.
  let ultimo;
  for (let intento = 1; intento <= 5; intento++) {
    try {
      await bucket.file(ruta).save(bytes, {
        resumable: false,
        contentType,
        metadata: { metadata: { firebaseStorageDownloadTokens: token } },
      });
      return `${HOST_FOTOS}/v0/b/${BUCKET}/o/${encodeURIComponent(ruta)}?alt=media&token=${token}`;
    } catch (e) {
      ultimo = e;
      await new Promise((r) => setTimeout(r, 400 * intento));
    }
  }
  throw ultimo;
}

/**
 * PRIMERO SE SUBE LO NUEVO Y AL FINAL SE CAMBIA EL PUNTERO.
 *
 * Esto empezaba borrando las 61 fotos de la demo y tardaba minutos en volver a
 * subirlas. Entre una cosa y la otra la app estaba legitimamente vacia, y a
 * quien mirase justo ahi le salia rota: el 21-ago-2026 le enseño «Crea tu
 * perfil» al dueño en mitad de una resiembra. El estado intermedio no era un
 * fallo, era el metodo.
 *
 * Ahora se construye al lado y se cambia al final, que es el patron de
 * siempre: se apunta QUE HABIA al empezar, se siembra encima sin tocarlo, y
 * solo cuando todo lo nuevo esta escrito se retira lo viejo. En ningun
 * instante hay cero fotos.
 *
 * El pico de ficheros en Storage dura lo que dura la siembra —dos juegos a la
 * vez— y se limpia solo al terminar. Y si el guion muere a medias, lo peor que
 * queda es lo viejo entero mas un trozo de lo nuevo: fotos de sobra, nunca de
 * menos. La pasada siguiente se lleva las dos cosas, porque apunta como
 * «anteriores» todo lo que encuentre.
 */
async function retirar(anteriores) {
  if (!anteriores.length) return;
  let n = 0;
  for (const v of anteriores) {
    // El fichero primero: si se cae aqui, el apunte sigue y la proxima pasada
    // lo vuelve a intentar. Al reves quedaria un fichero sin nadie que lo
    // nombre, que es exactamente la basura que llevamos todo el dia limpiando.
    if (v.path) await bucket.file(v.path).delete({ ignoreNotFound: true }).catch(() => {});
    if (v.videoPath) await bucket.file(v.videoPath).delete({ ignoreNotFound: true }).catch(() => {});
    await v.ref.delete().catch(() => {});
    n += 1;
  }
  console.log(`Retiradas ${n} fotos de la siembra anterior (ya estaban sustituidas)`);
}

/**
 * Sube el fichero y escribe su apunte. Si el apunte falla, SE RETIRA EL
 * FICHERO: un JPEG en Storage que no nombra ningun documento no lo encuentra
 * ni lo borra nadie nunca, y asi es como se llena el bucket de huerfanas.
 */
async function apunte(ruta, bytes, datos) {
  const url = await subir(ruta, bytes);
  try {
    await db.collection('fotos').add({ ...datos, url, path: ruta });
    return url;
  } catch (e) {
    await bucket.file(ruta).delete({ ignoreNotFound: true }).catch(() => {});
    throw e;
  }
}

/**
 * Igual que `apunte`, pero para una historia EN VÍDEO: sube las DOS piezas y
 * escribe un solo documento que las nombra a las dos.
 *
 * El reparto de campos no es arbitrario, es el que espera la app (ver
 * `core/models.dart` y `widgets/video_historia.dart`):
 *
 *   url / path            → LA PORTADA. Es lo que pinta cualquier sitio que no
 *                           sepa de vídeo: la tira de historias de Home, la
 *                           rejilla del archivo, las carpetas de destacados. Y
 *                           es lo que el visor enseña mientras el mp4 abre.
 *   videoUrl / videoPath  → el mp4. Sólo lo llevan los vídeos, y `esVideo` es
 *                           exactamente «tiene videoUrl».
 *   videoDuracion         → segundos, para que la diapositiva dure lo que el
 *                           vídeo y no los 5 s de una foto.
 *
 * Y el mismo cuidado que en `apunte`, por partida doble: si el documento falla,
 * SE RETIRAN LOS DOS FICHEROS. Un mp4 en Storage que no nombra ningún
 * documento no lo encuentra ni lo borra nadie nunca.
 */
async function apunteVideo(base, clip, datos) {
  const rutaPortada = `${base}.jpg`;
  const rutaVideo = `${base}.mp4`;
  const url = await subir(rutaPortada, clip.portada);
  let videoUrl;
  try {
    videoUrl = await subir(rutaVideo, clip.video, 'video/mp4');
  } catch (e) {
    await bucket.file(rutaPortada).delete({ ignoreNotFound: true }).catch(() => {});
    throw e;
  }
  try {
    await db.collection('fotos').add({
      ...datos,
      url, path: rutaPortada,
      videoUrl, videoPath: rutaVideo,
      videoDuracion: clip.duracion,
    });
    return url;
  } catch (e) {
    await bucket.file(rutaPortada).delete({ ignoreNotFound: true }).catch(() => {});
    await bucket.file(rutaVideo).delete({ ignoreNotFound: true }).catch(() => {});
    throw e;
  }
}

// ── Quién tiene qué ────────────────────────────────────────────────────────
//
// El reparto va escrito a mano, por persona, y no con un `i % 3`. Es lo que
// hace que la demo cuente algo: hay quien lleva la noche entera publicando,
// quien ha subido una sola cosa, quien no ha subido nada —la MAYORÍA, como en
// la vida— y quien tiene una destacada de otro día en su perfil.
//
// LA MAYORÍA PUBLICA, PERO NO TODOS. De 67 personas, 56 tienen historia viva y
// 11 no. El reparto de antes (13 de 67) estaba pensado para probar el caso de
// «casi nadie ha publicado», y como prueba estaba bien; enseñado a un cliente
// era una tira medio vacía y una app que parece que no la usa nadie. Los once
// que quedan fuera no son al azar: son los seis que van SIN FOTO de perfil
// —así se sigue viendo qué hace la app con las iniciales—, los tres de «no
// molestar» —que es justo lo que dice ese mood— y los dos que no tienen mood
// puesto.
//
//   horas     = hace cuánto se publicó (la historia dura 24 h desde entonces)
//   frase     = el pie que enseña el visor; no todas lo llevan
//   destacada = se quedará en el perfil cuando caduque
//   musica    = título y mp3 de fondo (Pixabay Music), como los pone la app
const MUSICA_FIESTA = {
  titulo: 'Neon Nights',
  url: 'https://cdn.pixabay.com/audio/2022/03/15/audio_1b1b1b1b1b.mp3',
  inicio: 12,
  duracion: 15,
};
const MUSICA_AFTER = {
  titulo: 'Slow Sunrise',
  url: 'https://cdn.pixabay.com/audio/2023/07/02/audio_2c2c2c2c2c.mp3',
  inicio: 30,
  duracion: 15,
};

const HISTORIAS_VIVAS = {
  // Tres personas con varias: son las que llenan el visor de diapositivas.
  laura: [
    { horas: 6, frase: 'La cola valía la pena' },
    { horas: 3, musica: MUSICA_FIESTA },
    // En VÍDEO, y la última de las tres a propósito: el visor tiene que pasar
    // de dos fotos a un clip dentro de la MISMA historia sin cortarse.
    { horas: 1, frase: 'Esto no baja', video: true },
  ],
  marina: [{ horas: 5, frase: 'Primera parada', video: true }, { horas: 2, musica: MUSICA_AFTER }],
  // La primera de Javi es vídeo Y destacada: cuando caduque se queda en el
  // perfil, así que el archivo y las carpetas de destacados también tienen que
  // saber pintar la portada de un vídeo.
  javi: [{ horas: 4, frase: 'Delante de la cabina', destacada: true, video: true }, { horas: 1 }],
  // Una sola cada uno.
  aitana: [{ horas: 3 }],
  bruno: [{ horas: 7, frase: 'Hoy no acabo en el de siempre' }],
  ivan: [{ horas: 2, frase: '¿Alguien sigue?', video: true }],
  rocio: [{ horas: 9 }],
  pau: [{ horas: 1, frase: 'Directo del concierto', video: true }],
  nerea: [{ horas: 5, frase: 'He salido, mamá' }],
  // Vídeo CON música: las dos cosas a la vez sonando serían ruido, así que el
  // visor tiene que silenciar el clip y dejar la canción. Sin este caso
  // sembrado, esa rama no la mira nadie.
  txell: [{ horas: 4, frase: 'Día tres de cumpleaños', musica: MUSICA_FIESTA, video: true }],
  // Las dos privadas que importan, y son el contraste que hay que poder ver:
  // el dueño SIGUE a Claudia (su historia se ve) y NO sigue a Lucía (la suya
  // queda cerrada). Las dos publican lo mismo; lo que cambia es la relación.
  claudia: [{ horas: 8, frase: 'Terraza y punto', video: true }],
  lucia: [{ horas: 3, frase: 'Esto no lo ve cualquiera' }],
  // Uno de lejos, para que la vista amplia también tenga contenido detrás.
  l3: [{ horas: 2, video: true }],
  // El resto del barrio. Una cada uno y con las horas repartidas a mano: si
  // todas fueran de hace la misma hora, la tira saldría ordenada como una
  // tabla y se notaría que está sembrada.
  sergi: [{ horas: 6, frase: 'Me han dicho que aquí se cena bien' }],
  alex: [{ horas: 2 }],
  dani: [{ horas: 7, frase: 'Modo domingo' }],
  emma: [{ horas: 4 }],
  iris: [{ horas: 10, frase: 'Sin planes y encantada' }],
  gerard: [{ horas: 3, frase: 'Los de siempre' }],
  bilal: [{ horas: 5 }],
  saray: [{ horas: 1, frase: 'Todavía queda noche' }],
  // Los de lejos: la vista amplia y el mapa también tienen que tener algo
  // detrás, no sólo los de al lado.
  l1: [{ horas: 4, frase: 'Sala pequeña, buen sonido' }],
  l2: [{ horas: 8 }],
  l4: [{ horas: 2, frase: 'Domingo de manta' }],
  l5: [{ horas: 6 }],
  l6: [{ horas: 3, frase: 'Amaneciendo' }],
  l7: [{ horas: 9 }],
  l8: [{ horas: 5, frase: 'Café y punto' }],
  l10: [{ horas: 1 }],
  l11: [{ horas: 7, frase: '¿Alguien conoce el sitio nuevo?' }],
  l12: [{ horas: 2 }],
  // Y la gente del padrón grande (`pp_…`), que es la que llena «Cerca» y el
  // mapa. Tres de ellas en vídeo para que el movimiento no se concentre todo
  // en el mismo rincón de la tira.
  pp_abril: [{ horas: 3, frase: 'Recién llegada al barrio' }],
  pp_alba: [{ horas: 6 }],
  pp_carla: [{ horas: 2, frase: 'Vistas desde el sofá' }],
  pp_chloe: [{ horas: 1, frase: 'Empieza fuerte', video: true }],
  pp_dario: [{ horas: 8 }],
  pp_elena: [{ horas: 4, frase: 'Mesa para quien quiera' }],
  pp_enzo: [{ horas: 5 }],
  pp_gonzalo: [{ horas: 2, frase: 'Domingo de mercado' }],
  pp_greta: [{ horas: 7 }],
  pp_hector: [{ horas: 3, frase: 'Esto sí es un plan', video: true }],
  pp_ines: [{ horas: 9 }],
  pp_kevin: [{ horas: 1, frase: 'Primera vez por aquí' }],
  pp_luna: [{ horas: 4 }],
  pp_manu: [{ horas: 6, frase: 'Sonando lo bueno' }],
  pp_mireia: [{ horas: 2 }],
  pp_nico: [{ horas: 10, frase: 'De vuelta a casa' }],
  pp_noa: [{ horas: 3, frase: 'Aquí no se para', video: true }],
  pp_omar: [{ horas: 5 }],
  pp_paula: [{ horas: 7, frase: 'Con la bici a todas partes' }],
  pp_raul: [{ horas: 2 }],
  pp_said: [{ horas: 4, frase: 'Se admiten recomendaciones' }],
  pp_sofia: [{ horas: 8 }],
  pp_xavi: [{ horas: 1, frase: 'Amanece y seguimos' }],
  pp_yaiza: [{ horas: 6 }],
  pp_zoe: [{ horas: 3, frase: 'La última, de verdad' }],
  // Y no hay más. Sin historia se quedan: Hugo, Teo, Nour, Lluc, Rubén y Vera
  // (los que van sin foto de perfil), Adrià, Nadia y Tomás («no molestar») y
  // Aleix y Pepa (sin mood).
};

// Destacadas YA CADUCADAS: sin `expiresAt`, exactamente como las deja
// `expireStories` al caducar. Es el caso que hay que poder ver: se quedan en el
// perfil aunque hayan pasado las 24 h. Y son, además, las que `seed-social.js`
// mete en las carpetas de destacados.
const DESTACADAS_VIEJAS = {
  alex: [{ hace: 30, frase: 'El finde pasado' }],
  sergi: [{ hace: 52, frase: 'Mi primera noche aquí' }],
  lucia: [{ hace: 76 }],
  gerard: [{ hace: 40, frase: 'La cena de los viernes' }],
  // Laura y Javi llevan varias porque son quienes tienen CARPETAS de
  // destacados en el perfil (ver `seed-social.js`): una carpeta con una sola
  // historia dentro no enseña que sea una carpeta.
  laura: [
    { hace: 28, frase: 'La del sábado', video: true },
    { hace: 44 },
    { hace: 60, frase: 'Nochevieja' },
    { hace: 92, frase: 'Sónar' },
  ],
  javi: [
    { hace: 34, frase: 'Cabina, otra vez', video: true },
    { hace: 58 },
    { hace: 80, frase: 'El de Poble Sec' },
  ],
};

const H = 3600 * 1000;

/**
 * Los nombres de mujer de la demo, para que la cara pegue con el nombre.
 *
 * Va por NOMBRE y no por un campo de la ficha porque **ese campo no existe**:
 * `users` no guarda el sexo de nadie (ni falta que le hace a la app), así que
 * lo único que hay para saber que Aitana no puede salir con cara de señor es
 * cómo se llama. La lista es la de la población sembrada —`seed.js` y
 * `seed-poblacion.js`—; si se añade gente nueva y su nombre no está aquí, cae
 * en la cola de mujer joven, que es la más larga.
 *
 * Sí, es una lista a mano. Cualquier heurística por la terminación se equivoca
 * justo con los que hay: Nil, Guim, Roc, Marc, Teo, Jon y Aleix acabarían en
 * el saco contrario.
 */
const NOMBRES_MUJER = new Set([
  'Aitana', 'Claudia', 'Emma', 'Iris', 'Laura', 'Lucía', 'Marina', 'Nerea',
  'Nour', 'Rocío', 'Saray', 'Txell', 'Nadia', 'Ona', 'Sara', 'Berta', 'Idoia',
  'Ari', 'Vega', 'Abril', 'Alba', 'Carla', 'Chloe', 'Elena', 'Greta', 'Inés',
  'Luna', 'Mireia', 'Noa', 'Paula', 'Pepa', 'Sofía', 'Vera', 'Yaiza', 'Zoe',
]);

/** Nombres de hombre de la demo. Lo que no esté en ninguna de las dos listas
 * cae en la cola de mujer joven a propósito (ver `repartirCaras`). */
const NOMBRES_HOMBRE = new Set([
  'Adrià', 'Alex', 'Bilal', 'Bruno', 'Dani', 'Gerard', 'Hugo', 'Iván', 'Javi',
  'Pau', 'Sergi', 'Roc', 'Guim', 'Nil', 'Marc', 'Teo', 'Jon', 'Aleix', 'Darío',
  'Enzo', 'Gonzalo', 'Héctor', 'Kevin', 'Lluc', 'Manu', 'Nico', 'Omar', 'Raúl',
  'Rubén', 'Said', 'Tomás', 'Xavi',
]);

async function main() {
  // Lo que hay AHORA. Se retira al final, cuando lo nuevo ya este puesto, y se
  // retira ESTO y nada mas: una lista de documentos concretos, no una consulta
  // que se vuelva a lanzar luego y pueda llevarse por delante lo recien
  // sembrado.
  const anteriores = (await db.collection('fotos').where('demo', '==', true).get())
    // `videoPath` va aquí desde que hay historias en vídeo: un apunte de vídeo
    // nombra DOS ficheros, y retirar sólo la portada dejaba el mp4 en el bucket
    // sin nadie que lo nombrase — o sea, basura que ya no encuentra ni borra
    // nadie nunca.
    .docs.map((d) => ({ ref: d.ref, path: d.get('path'), videoPath: d.get('videoPath') }));
  if (anteriores.length) console.log(`Habia ${anteriores.length} fotos; se retiran al final, no ahora`);

  // Quién es "gente de demostración" se decide por el ID, no por el campo
  // `demo`. Es el mismo criterio que la limpieza de QA (`docs/qa-cuentas.md`):
  // llegó a haber 68 cuentas de barrido con `demo: true` que no eran de la
  // demo, y aquí se llevaban un avatar dibujado cada una — y, peor, una de
  // ellas la borró otro agente entre el `get` y el `update` y el guion entero
  // se cayó con «no entity to update: users/qa_aviso_ana», dejando la siembra
  // a medias (unos con cara y otros sin ella).
  const todos = await db.collection('users').get();
  const gente = { docs: todos.docs.filter((d) => d.id.startsWith('demo_') && d.get('demo') === true) };
  gente.size = gente.docs.length;
  gente.empty = gente.size === 0;
  if (gente.empty) {
    console.error('No hay gente de prueba. Lanza antes `node seed.js`.');
    process.exit(1);
  }

  // Las caras se reparten de una vez y para toda la pasada: sin repetir, y
  // siempre la misma a la misma persona. El porqué, en `repartirCaras`.
  // Se le pasa el SEXO de cada uno, no sólo el uid: es lo que evita que a Bruno
  // le toque cara de chica. Ver `repartirCaras`.
  const caras = banco.repartirCaras(gente.docs.map((d) => {
    const nombre = (d.get('name') || '').trim();
    return { uid: d.id, mujer: NOMBRES_HOMBRE.has(nombre) ? false : true };
  }));
  console.log(caras.size
    ? `Banco de fotos: ${caras.size} caras repartidas (retratos generados)`
    : 'Sin banco de fotos: avatares DIBUJADOS (baja el banco con `node banco-fotos.js`)');
  console.log(bancoVideo.hayVideos()
    ? 'Banco de vídeos: hay clips, las historias marcadas se siembran EN VÍDEO'
    : 'Sin banco de vídeos: todo en foto fija (baja el banco con `node banco-videos.js`)');

  let perfiles = 0, historias = 0, destacadas = 0, sinCara = 0, conMusica = 0, enVideo = 0;

  for (const doc of gente.docs) {
    const uid = doc.id;
    const quien = uid.replace(/^demo_/, '');
    const mood = doc.get('currentMood') || 'fiesta';
    // Cada apunte lleva copiado si su autor es privado. Ver `autorPrivado` más
    // abajo: es lo que decide si el contenido entra en la consulta pública de
    // la tira o hay que pedirlo aparte, por seguimiento.
    const privado = doc.get('profilePrivate') === true;

    // 1) Foto de perfil (principal) — es la que sale de avatar en Cerca, en la
    //    tira de Home y en el visor de historias.
    //
    //    Salvo a quien la siembra marca SIN CARA (`demoSinFoto`): no todo el
    //    mundo sube foto, y una demo en la que todos la tienen no deja ver qué
    //    hace la app con las iniciales. A esos hay que BORRARLES el `photoUrl`
    //    además de no ponérselo: el de una siembra anterior seguiría ahí.
    // Si a alguien lo borran mientras esto corre (cinco agentes comparten el
    // emulador), se salta y se sigue: antes tumbaba la pasada entera.
    if (!(await doc.ref.get()).exists) continue;

    if (doc.get('demoSinFoto') === true) {
      await doc.ref.update({ photoUrl: FieldValue.delete() });
      sinCara += 1;
    } else {
      const ruta = `users/${uid}/perfil/${Date.now()}-${quien}.jpg`;
      const url = await apunte(ruta, caras.get(uid) || avatar(uid), {
        userId: uid, kind: 'perfil',
        createdAt: Timestamp.now(), principal: true, demo: true,
        autorPrivado: privado,
      });
      // El puntero de la ficha se cambia AQUI, con la foto nueva ya subida: el
      // avatar salta de una a otra sin pasar por ninguna.
      await doc.ref.update({ photoUrl: url });
      perfiles += 1;
    }

    // 2) Historias vivas.
    const suyas = HISTORIAS_VIVAS[quien] || [];
    for (let i = 0; i < suyas.length; i++) {
      const s = suyas[i];
      const base = `users/${uid}/historias/${Date.now()}-viva-${i}`;
      // Si la historia es de vídeo pero el banco no está bajado, se cae a la
      // foto fija en vez de no sembrarla: media demo es peor que una demo
      // entera con menos movimiento.
      const clip = s.video ? bancoVideo.videoDe(`${uid}:${i}`, mood) : null;
      const comun = {
        userId: uid, kind: 'historia',
        createdAt: Timestamp.fromMillis(Date.now() - s.horas * H),
        expiresAt: Timestamp.fromMillis(Date.now() + (24 - s.horas) * H),
        mood,
        frase: s.frase || '',
        destacada: s.destacada === true,
        // El sello del autor, igual que lo escribiría la app. SIN ÉL LA
        // HISTORIA NO SALE EN LA TIRA: Home pide
        // `.where('autorPrivado', isEqualTo: false)` para que las reglas
        // puedan demostrar el permiso sin abrir un documento por autor
        // (`watchHistoriasDe(soloPublicas: true)`), y a un apunte sin el campo
        // esa consulta no le llega nunca.
        autorPrivado: privado,
        ...(s.musica ? {
          musicaUrl: s.musica.url,
          musicaTitulo: s.musica.titulo,
          musicaInicio: s.musica.inicio,
          musicaDuracion: s.musica.duracion,
        } : {}),
        demo: true,
      };
      if (clip) {
        await apunteVideo(base, clip, comun);
        enVideo += 1;
      } else {
        await apunte(`${base}.jpg`,
          banco.escenaDe(`${uid}:${i}`, mood) || historia(`${uid}:${i}`, mood), comun);
      }
      historias += 1;
      if (s.musica) conMusica += 1;
    }

    // 3) Destacadas de otros días, ya caducadas: siguen en el perfil, y son
    //    las que `seed-social.js` reparte en carpetas con nombre.
    for (const vieja of DESTACADAS_VIEJAS[quien] || []) {
      const base = `users/${uid}/historias/${Date.now()}-dest-${quien}-${vieja.hace}`;
      const clip = vieja.video ? bancoVideo.videoDe(`${uid}:destacada:${vieja.hace}`, mood) : null;
      const comun = {
        userId: uid, kind: 'historia',
        createdAt: Timestamp.fromMillis(Date.now() - vieja.hace * H),
        // Sin `expiresAt`: es justo lo que le deja `expireStories` a una
        // historia destacada al caducar. Y por eso el temporizador de la demo
        // (`refrescar-demo.js`) no la revive: solo toca las que lo tienen.
        caducadaAt: Timestamp.fromMillis(Date.now() - (vieja.hace - 24) * H),
        mood,
        frase: vieja.frase || '',
        destacada: true,
        autorPrivado: privado,
        demo: true,
      };
      if (clip) {
        await apunteVideo(base, clip, comun);
        enVideo += 1;
      } else {
        await apunte(`${base}.jpg`, banco.escenaDe(`${uid}:destacada:${vieja.hace}`, mood)
          || historia(`${uid}:destacada:${vieja.hace}`, mood), comun);
      }
      destacadas += 1;
    }
  }

  // Ya esta todo lo nuevo escrito: ahora, y solo ahora, se va lo viejo.
  await retirar(anteriores);

  console.log(`Sembradas ${perfiles + historias + destacadas} fotos de ${gente.size} personas (host ${HOST_FOTOS}).`);
  console.log(`  · ${perfiles} avatares de perfil · ${sinCara} personas a propósito SIN foto`);
  console.log(`  · ${historias} historias vivas (${conMusica} con música) · ${destacadas} destacadas ya caducadas`);
  console.log(`  · ${enVideo} de ellas EN VÍDEO (mp4 + portada), el resto foto fija`);
  console.log(`  · ${gente.size - Object.keys(HISTORIAS_VIVAS).length} personas SIN historia viva: la tira de Home tiene que aguantarlo`);
}

// Sembrar SÓLO cuando se llama a este fichero a mano (misma guarda que
// `seed.js`): sin ella, importarlo para reutilizar los dibujos sembraría la
// demo entera de rebote.
if (require.main === module) {
  main()
    .then(() => process.exit(0))
    .catch((e) => {
      console.error(e);
      process.exit(1);
    });
}

// Los DIBUJOS y la SUBIDA, para quien tenga que sembrar más imágenes sin
// copiarlas: una copia se queda vieja el día que se toque este fichero, y
// entonces las fotos de una siembra y las de otra dejan de parecerse.
module.exports = { avatar, historia, subir, apunte, HOST_FOTOS, BUCKET, bucket };

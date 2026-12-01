/**
 * EL BANCO DE VÍDEOS DE LA DEMO: clips reales para las historias.
 *
 *   node banco-videos.js             → descarga lo que falte y cuenta lo que hay
 *   node banco-videos.js --por 8     → cuántos clips quieres por tema
 *
 * ── Por qué existe, aparte del banco de fotos ──────────────────────────────
 * `banco-fotos.js` ya dejó de dibujar las historias: son fotos de verdad. Pero
 * una historia de una app para salir es, la mitad de las veces, un VÍDEO —la
 * pista sonando, la gente moviéndose—, y una demo en la que todas las
 * diapositivas están congeladas no enseña el producto. El visor ya sabe
 * reproducir (`widgets/video_historia.dart`), la capa de datos ya tiene los
 * campos (`videoUrl`, `videoPath`, `videoDuracion` en `core/models.dart`) y las
 * reglas ya los aceptan: lo único que faltaba era contenido.
 *
 * ── De dónde salen, y por qué de ahí ───────────────────────────────────────
 * De **Coverr** (`coverr.co`), por su API pública. La licencia es explícita y
 * comprobable —https://coverr.co/license—: uso comercial, sin atribución
 * obligatoria y sin registro. Lo único que prohíbe es revender el clip como
 * clip, que no es lo que hace una demo.
 *
 * Lo que se descartó, y por qué, para que nadie lo vuelva a intentar:
 *
 *   · **Openverse**, que es de donde salen las escenas fijas y la música, NO
 *     tiene catálogo de vídeo: `/v1/video/` contesta 404 (medido). Sólo
 *     `/v1/images/` y `/v1/audio/`.
 *   · **Wikimedia Commons** sí contesta (la API de búsqueda con
 *     `filetype:video` da 200 y miles de resultados), pero lo que hay es
 *     material de archivo y de noticias: la búsqueda de «nightclub» devuelve,
 *     en los tres primeros puestos, grabaciones de la matanza de Pulse. No es
 *     un problema de licencia, es que no vale para lo que se necesita.
 *   · **Pixabay** exige clave y en este repositorio NO HAY (ver
 *     `app/lib/core/pixabay.dart`: `kPixabayApiKey` sale de `--dart-define` y
 *     nadie la ha dado de alta). Sin clave, `/api/videos/` contesta 400.
 *   · **Mixkit** funciona y sus mp4 se pueden sacar del propio listado, pero su
 *     licencia prohíbe expresamente meter el material en aplicaciones y
 *     plantillas que se distribuyan. Una demo que acaba en capturas de tienda
 *     roza demasiado ese borde para el poco que aporta.
 *   · Nada de bancos de gente real ni de búsquedas de imágenes: la nota de
 *     `banco-fotos.js` sobre derechos y caras vale igual, o más, en vídeo.
 *
 * De quién es cada clip queda apuntado en `banco-videos/creditos.json`, con su
 * ficha de origen. En esta licencia no hace falta citar; poder demostrar de
 * dónde salió algo que aparece en una captura de la tienda, sí.
 *
 * ── Qué se guarda ──────────────────────────────────────────────────────────
 * Por cada clip, DOS ficheros con el mismo nombre:
 *
 *   fiesta-000.mp4  el vídeo, ya recortado a 9:16 (720×1280), H.264 y SIN AUDIO
 *   fiesta-000.jpg  su PORTADA, un fotograma suyo
 *
 * Los dos hacen falta y no es duplicar: el visor pinta `Foto.url` —la portada—
 * mientras el vídeo abre, y sin ella la historia empieza en negro y parece
 * rota. Ver la cabecera de `widgets/video_historia.dart`.
 *
 * Sin audio a propósito: pesa la mitad, y una historia de moodi puede llevar
 * música elegida por su autor, que es la que manda (el visor silencia el vídeo
 * cuando hay canción). Un clip mudo nunca estorba.
 *
 * ── Se descarga UNA VEZ ────────────────────────────────────────────────────
 * Queda en `banco-videos/`, fuera de git y fuera de `firebase/data/` —esa
 * carpeta es del emulador y se vacía sola; el banco de fotos entero desapareció
 * una vez por vivir dentro—. Volver a sembrar no baja nada.
 */
const { execFileSync } = require('child_process');
const fs = require('fs');
const path = require('path');

const DIR = path.join(__dirname, '..', 'banco-videos');

// La traducción de mood a tema vive en `banco-fotos.js` y se importa en vez de
// copiarse: los dos bancos usan los MISMOS cinco temas, y dos copias de esa
// tabla acabarían diciendo cosas distintas el día que se toque una.
const { temaDeMood } = require('./banco-fotos.js');

const UA = 'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 Chrome/126 Safari/537.36';

/** La licencia, escrita entera en cada crédito: un enlace se muere, el texto no. */
const LICENCIA = 'Coverr License — uso comercial, sin atribución obligatoria (https://coverr.co/license)';

const listar = (ext) => (fs.existsSync(DIR)
  ? fs.readdirSync(DIR).filter((f) => f.endsWith(ext)).sort()
  : []);

/**
 * Los temas, LOS MISMOS CINCO que las escenas fijas de `banco-fotos.js`, y por
 * el mismo motivo: el nombre del fichero lleva el mood delante para que
 * `videoDe` pueda elegir sin más índice que el listado del directorio, y para
 * que una historia de «relax» no salga con un clip de discoteca.
 *
 * Las consultas son de VÍDEO, no las de foto: en fotografía «concert crowd»
 * devuelve un escenario; en vídeo devuelve gente saltando, que es lo que aquí
 * cuenta algo.
 */
//
// UNA PALABRA POR CONSULTA. El buscador de Coverr exige que estén TODAS, así
// que «nightclub dancing» devuelve cero resultados y «dancing» devuelve
// dieciocho: la primera pasada se quedó sin un solo clip de fiesta ni de after
// por pedirlos con dos palabras.
const TEMAS = {
  fiesta: ['nightlife', 'dancing', 'party', 'neon', 'celebration'],
  after: ['sunrise', 'skyline', 'dawn', 'morning', 'rooftop'],
  relax: ['coffee', 'beach', 'sunset', 'rain'],
  conocer: ['friends', 'bar', 'terrace', 'market'],
  buen_rollo: ['laughing', 'picnic', 'summer', 'bicycle'],
};

/**
 * Los clips que sirven: ni un plano de dos segundos ni un minuto de dron.
 * El visor da a cada diapositiva lo que dure el vídeo, así que uno largo
 * secuestra la historia entera y uno corto parpadea.
 */
const DURA_MIN = 4;
const DURA_MAX = 25;
/** Y el que se guarda se corta aquí: una historia son segundos, no medio minuto. */
const DURA_CORTE = 10;

/** Baja una URL a un fichero. Devuelve `false` si no llegó nada aprovechable. */
function baja(url, destino, minBytes) {
  const tmp = destino + '.parte';
  try {
    execFileSync('curl', ['-s', '-L', '--max-time', '180', '-A', UA, '-o', tmp, url], { stdio: 'ignore' });
    // Que pese poco casi siempre significa que ha llegado un HTML de error y no
    // un vídeo. Comprobarlo aquí ahorra descubrirlo con el banco entero roto.
    if (!fs.existsSync(tmp) || fs.statSync(tmp).size < minBytes) throw new Error('respuesta demasiado corta');
    fs.renameSync(tmp, destino);
    return true;
  } catch {
    try { fs.unlinkSync(tmp); } catch { /* no estaba */ }
    return false;
  }
}

/**
 * Deja el clip como lo quiere el visor: 720×1280, H.264, sin audio y corto.
 *
 * `increase` + `crop` y no `fit`: el visor pinta con `BoxFit.cover` a pantalla
 * completa, así que las bandas negras de un 16:9 metido con calzador se leen
 * como un fallo. Se recorta por el centro, que en un plano de gente es donde
 * está la gente.
 *
 * `yuv420p` y `+faststart` no son adorno: sin lo primero Safari no reproduce, y
 * sin lo segundo el índice del mp4 queda al final del fichero y el vídeo no
 * empieza hasta que se ha descargado entero — en una historia, eso es la
 * diferencia entre que arranque y que no.
 */
function aVertical(origen, destino) {
  execFileSync('ffmpeg', ['-y', '-loglevel', 'error', '-i', origen,
    '-t', String(DURA_CORTE), '-an',
    '-vf', 'scale=720:1280:force_original_aspect_ratio=increase,crop=720:1280',
    '-c:v', 'libx264', '-preset', 'veryfast', '-crf', '26',
    '-pix_fmt', 'yuv420p', '-movflags', '+faststart', destino], { stdio: 'ignore' });
}

/** La portada: un fotograma del propio vídeo, ya en vertical. */
function portadaDe(video, destino) {
  execFileSync('ffmpeg', ['-y', '-loglevel', 'error', '-ss', '1', '-i', video,
    '-frames:v', '1', '-q:v', '4', destino], { stdio: 'ignore' });
}

/** Duración real del fichero ya convertido, en segundos enteros. */
function duracionDe(video) {
  const s = execFileSync('ffprobe', ['-v', 'error', '-show_entries', 'format=duration',
    '-of', 'csv=p=0', video], { encoding: 'utf8' });
  return Math.max(1, Math.round(parseFloat(s)));
}

/** Deja `porTema` clips de cada tema. Los que ya estén NO se vuelven a bajar. */
function descarga(porTema) {
  fs.mkdirSync(DIR, { recursive: true });
  const fichero = path.join(DIR, 'creditos.json');
  const creditos = fs.existsSync(fichero) ? JSON.parse(fs.readFileSync(fichero, 'utf8')) : {};
  // Un mismo clip sale en varias búsquedas ("party lights" y "dj mixing"
  // comparten mitad del catálogo): sin esto, dos historias distintas de la
  // misma noche enseñarían el mismo plano.
  const yaVistos = new Set(Object.values(creditos).map((c) => c.id));

  for (const [tema, consultas] of Object.entries(TEMAS)) {
    let n = listar('.mp4').filter((f) => f.startsWith(tema + '-')).length;
    for (const q of consultas) {
      if (n >= porTema) break;
      const api = 'https://coverr.co/api/videos?urls=true&page=1&query=' + encodeURIComponent(q);
      let ficha;
      try {
        ficha = JSON.parse(execFileSync('curl', ['-s', '-A', UA, '--max-time', '30', api],
          { encoding: 'utf8', maxBuffer: 16 << 20 }));
      } catch { continue; }
      for (const r of ficha.hits || []) {
        if (n >= porTema) break;
        if (yaVistos.has(r.id)) continue;
        // LOS DE PAGO LLEVAN MARCA DE AGUA. Coverr los sirve por la misma API y
        // por la misma URL, pero con un «coverr» translúcido pintado encima: se
        // colaron tres en la primera tanda y uno acabó de historia de Iván, con
        // la marca a media pantalla. Se reconocen por `is_premium` y, por si
        // ese campo faltara algún día, por el `coverr-premium-` del fichero.
        if (r.is_premium || /coverr-premium-/.test(r.base_filename || '')) continue;
        const dur = parseFloat(r.duration || 0);
        if (!(dur >= DURA_MIN && dur <= DURA_MAX)) continue;
        // El de 1080p y no el `mp4_preview` de 360p: se ve a pantalla completa
        // y el recorte a 720 de ancho parte de ahí.
        const fuente = (r.urls || {}).mp4;
        if (!fuente) continue;

        const base = `${tema}-${String(n).padStart(3, '0')}`;
        const crudo = path.join(DIR, base + '.crudo.mp4');
        const video = path.join(DIR, base + '.mp4');
        const portada = path.join(DIR, base + '.jpg');
        if (!baja(fuente, crudo, 100 * 1024)) continue;
        try {
          aVertical(crudo, video);
          portadaDe(video, portada);
        } catch {
          // Un clip que ffmpeg no sabe abrir no vale: fuera los tres ficheros,
          // que si no queda un .mp4 a medias que la siembra creería bueno.
          for (const f of [crudo, video, portada]) { try { fs.unlinkSync(f); } catch { /* no estaba */ } }
          continue;
        }
        fs.unlinkSync(crudo);

        creditos[base + '.mp4'] = {
          id: r.id,
          titulo: r.title,
          licencia: LICENCIA,
          origen: `https://coverr.co/videos/${r.slug || r.base_filename || r.id}`,
          descarga: fuente,
          duracion: duracionDe(video),
        };
        yaVistos.add(r.id);
        n += 1;
        console.log(`   ${base}  ${r.title}`);
      }
    }
    console.log(`   vídeos ${tema}: ${n}`);
  }
  fs.writeFileSync(fichero, JSON.stringify(creditos, null, 1));
  return listar('.mp4').length;
}

// ── Lo que usa la siembra ──────────────────────────────────────────────────

const hayVideos = () => listar('.mp4').length > 0;

/**
 * Un vídeo para una historia, **del tema que pega con el mood**.
 *
 * Devuelve las DOS piezas —vídeo y portada— más la duración, porque un apunte
 * de historia en vídeo las necesita todas: `url` es la portada, `videoUrl` el
 * mp4 y `videoDuracion` lo que tiene que durar la diapositiva.
 *
 * La misma clave da siempre el mismo clip, igual que en `escenaDe` y por lo
 * mismo: si cambiara en cada siembra, las capturas de QA de ayer dejarían de
 * valer para comparar con las de hoy.
 *
 * Devuelve `null` si no hay banco: quien llame se cae a la foto fija, que es
 * peor que un vídeo pero muchísimo mejor que un agujero negro.
 */
function videoDe(clave, mood) {
  const todos = listar('.mp4');
  if (!todos.length) return null;
  const tema = temaDeMood(mood);
  const suyos = todos.filter((f) => f.startsWith(tema + '-'));
  const lista = suyos.length ? suyos : todos;
  let h = 2166136261;
  for (const c of String(clave)) { h ^= c.charCodeAt(0); h = Math.imul(h, 16777619); }
  const nombre = lista[(h >>> 0) % lista.length];
  const portada = path.join(DIR, nombre.replace(/\.mp4$/, '.jpg'));
  // Sin portada no se sirve el vídeo: el visor la necesita mientras abre, y una
  // historia que empieza en negro se lee como rota.
  if (!fs.existsSync(portada)) return null;
  const video = path.join(DIR, nombre);
  return {
    nombre,
    video: fs.readFileSync(video),
    portada: fs.readFileSync(portada),
    duracion: duracionDe(video),
  };
}

module.exports = { hayVideos, videoDe, DIR };

if (require.main === module) {
  const i = process.argv.indexOf('--por');
  // Por TEMA, no en total: son cinco temas.
  const porTema = i > 0 ? parseInt(process.argv[i + 1], 10) : 6;
  console.log(`Banco de vídeos en ${DIR}`);
  console.log(`  clips (Coverr, licencia libre): ${descarga(porTema)}`);
}

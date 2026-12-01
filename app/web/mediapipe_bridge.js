// Puente mínimo hacia MediaPipe Face Landmarker (SDK JS oficial de Google,
// gratis) para que los filtros de realidad aumentada de S70 funcionen en
// Flutter Web — `google_mlkit_face_detection` no tiene soporte web, así que
// aquí se hace el mismo trabajo (encontrar la cara y saber hacia dónde mira)
// por el lado del navegador. Se carga como <script type="module"> desde
// index.html y expone `window.moodiDetectFace(dataUrl)`.
//
// El runtime WASM sale de jsdelivr (no es dominio de Firebase/Google Cloud,
// así que el cortafuegos de `vendor/firebase_auth_web` lo deja pasar). El
// MODELO (.task) NO puede salir a `storage.googleapis.com`: ese cortafuegos
// bloquea a propósito cualquier `*.googleapis.com` para que la demo contra el
// emulador no pueda fugarse a Firebase de producción, y de paso pilla también
// Cloud Storage aunque no tenga nada que ver — no es cosa de tocar ese parche
// de seguridad por esto. Por eso el modelo va vendorizado en
// `web/mp/face_landmarker.task` y se sirve en local, mismo origen, sin red
// externa de por medio.
//
// La carpeta es `web/mp/` y NO `web/assets/`: `flutter build web` escribe ahí
// su propio bundle de assets (AssetManifest, fuentes...) y mezclar nuestro
// modelo con lo que genera la herramienta es pedir que un día se lo lleve por
// delante. `web/mp/` lo copia tal cual y no lo toca nadie.
//
// Hay DOS detectores y no uno: MediaPipe no deja mezclar `runningMode: IMAGE`
// (foto suelta) y `VIDEO` (seguimiento continuo, que lleva su propio estado
// temporal) en la misma instancia sin reconfigurarla entera, y reconfigurarla
// a cada disparo era perder el seguimiento en vivo justo al hacer la foto. El
// modelo se descarga UNA sola vez: la segunda instancia lo saca de la caché
// del navegador.
const MAX_CARAS = 4;

const landmarkers = { IMAGE: null, VIDEO: null };

function cargarLandmarker(modo = "IMAGE") {
  if (!landmarkers[modo]) {
    landmarkers[modo] = (async () => {
      const vision = await import(
        "https://cdn.jsdelivr.net/npm/@mediapipe/tasks-vision@0.10.14"
      );
      const filesetResolver = await vision.FilesetResolver.forVisionTasks(
        "https://cdn.jsdelivr.net/npm/@mediapipe/tasks-vision@0.10.14/wasm"
      );
      return vision.FaceLandmarker.createFromOptions(filesetResolver, {
        baseOptions: {
          // Absoluta contra `document.baseURI` y no relativa a secas: quien
          // resuelve esta ruta es el loader WASM que vive en jsdelivr, y una
          // relativa se le puede resolver contra el CDN en vez de contra
          // nosotros. Con `baseURI` respeta además el `--base-href` con el que
          // se haya compilado.
          modelAssetPath: new URL("mp/face_landmarker.task", document.baseURI).href,
          // CPU y no GPU: es más lento por foto, pero mucho más compatible —
          // el delegate de GPU falla en según qué navegador/GPU (WebGL2
          // incompleto, drivers de software...) y aquí es mejor un filtro
          // algo más lento que uno que no funciona.
          delegate: "CPU",
        },
        runningMode: modo,
        // Cuatro caras y no una: en una foto de grupo el filtro tiene que
        // ponerse a todo el mundo, no al primero que pille. Cuatro es donde
        // deja de merecer la pena — la deteccion va por CPU (WASM) y cada cara
        // de mas cuesta, y a partir de ahi las caras salen tan pequenas en el
        // encuadre que el adorno no se aprecia.
        numFaces: MAX_CARAS,
        // La matriz de la cabeza es lo que hace que los filtros parezcan 3D:
        // MediaPipe devuelve la transformación completa de la cara canónica al
        // espacio de la cámara, y de ahí salen los tres ángulos (giro,
        // cabeceo, inclinación). Sin esto sólo se podía rotar el adorno en el
        // plano y al girar la cara se quedaba de frente, como una pegatina.
        outputFacialTransformationMatrixes: true,
        // Para animar: `jawOpen` saca la lengua del perrito, hace latir los
        // corazones al sonreír... de momento sólo se publica el valor.
        outputFaceBlendshapes: true,
      });
    })();
  }
  return landmarkers[modo];
}

// ¿Puede este navegador dar una cámara EN VIVO? No es lo mismo que "tener
// cámara": fuera de contexto seguro —o sea, por HTTP, que es como se sirve la
// app por la LAN— el navegador ni siquiera expone `navigator.mediaDevices`, y
// `getUserMedia` no existe. La pantalla de la cámara lo pregunta ANTES de
// abrirse para no plantar un visor que no puede funcionar: ahí se va derecha
// al selector del sistema, que sí funciona por HTTP y es lo que hacía la app
// antes de tener cámara propia.
//
// Se mira aquí y no en Dart porque `Uri.base.scheme != 'https'` miente en los
// dos sentidos: `http://localhost` SÍ es contexto seguro por decreto del
// navegador, y por HTTPS puede faltar la cámara por otros motivos.
window.moodiHayCamara = function () {
  try {
    return !!(window.isSecureContext && navigator.mediaDevices && navigator.mediaDevices.getUserMedia);
  } catch (e) {
    return false;
  }
};

// Cuántas cámaras ve el navegador, contadas de antemano.
//
// `moodiHayCamara` sólo dice que la PUERTA existe (contexto seguro + API), no
// que detrás haya un aparato: en un ordenador de sobremesa sin webcam la API
// está entera y `getUserMedia` revienta con NotFoundError. Ese era el callejón
// sin salida: la pantalla de la cámara se abría, tardaba, y acababa en "aquí no
// hay cámara" cuando lo suyo era ir directos al selector de archivos.
//
// `enumerateDevices()` es una promesa y la comprobación tiene que ser INSTANTÁNEA
// (si el hilo se para a esperar, el navegador da por frío el gesto del dedo y ya
// no deja abrir el selector de archivos). Por eso se cuenta aquí, al cargar y
// cada vez que se enchufa o desenchufa algo, y Dart sólo lee el número guardado.
//
// -1 = todavía no se sabe (o el navegador no deja contar) → que lo intente.
//  0 = no hay ninguna → al selector de archivos sin dar el rodeo.
var _moodiCamaras = -1;
function _moodiContarCamaras() {
  try {
    if (!navigator.mediaDevices || !navigator.mediaDevices.enumerateDevices) return;
    navigator.mediaDevices.enumerateDevices().then(function (lista) {
      var n = 0;
      for (var i = 0; i < lista.length; i++) if (lista[i].kind === 'videoinput') n++;
      _moodiCamaras = n | 0;
    }).catch(function () {});
  } catch (e) {}
}
_moodiContarCamaras();
try {
  if (navigator.mediaDevices && navigator.mediaDevices.addEventListener) {
    // Al conceder el permiso la lista cambia (aparecen las etiquetas), y al
    // enchufar una webcam USB también: se vuelve a contar sola.
    navigator.mediaDevices.addEventListener('devicechange', _moodiContarCamaras);
  }
} catch (e) {}

window.moodiCamarasConocidas = function () {
  return _moodiCamaras;
};

// Si el aparato PEDIDO no abre, que abra el que el navegador quiera.
//
// Windows enumera cosas que no son webcams usables: la de infrarrojos de
// Windows Hello, las virtuales de OBS o del fabricante (existen aunque el
// programa esté cerrado)… Salen en la lista con su `deviceId` y a veces van
// primero. Pedir "la que sea" (`video: true`) lo resuelve el navegador solo y
// coge la buena; pedir una CONCRETA revienta con NotReadableError.
//
// Y el plugin de Flutter pide siempre concretas: para averiguar si cada cámara
// mira hacia delante o hacia atrás, `availableCameras()` las ABRE una a una. Con
// que UNA falle, la llamada entera se va al traste —ni siquiera devuelve las
// buenas— y la app se quedaba en "la cámara no arranca" con una webcam sana
// enchufada. Reproducido en el banco de pruebas con `ROTA=1`.
//
// Así que el remiendo va aquí, en la puerta por la que pasan todos: si falla una
// petición con `deviceId` y el motivo es de los que se arreglan cambiando de
// aparato, se repite sin `deviceId`. Los motivos que NO se arreglan así
// —permiso denegado, no hay ninguna cámara— se dejan pasar tal cual: taparlos
// sería mentir dos veces.
(function remiendoDeCamara() {
  if (!navigator.mediaDevices || !navigator.mediaDevices.getUserMedia) return;
  var md = navigator.mediaDevices;
  var original = md.getUserMedia.bind(md);
  var RECUPERABLES = ['NotReadableError', 'TrackStartError', 'OverconstrainedError', 'ConstraintNotSatisfiedError', 'AbortError'];
  md.getUserMedia = function (restricciones) {
    return original(restricciones).catch(function (err) {
      var v = restricciones && restricciones.video;
      var pideAparato = v && typeof v === 'object' && v.deviceId;
      if (!pideAparato || RECUPERABLES.indexOf(err && err.name) < 0) throw err;
      var video = {};
      for (var k in v) if (k !== 'deviceId') video[k] = v[k];
      var copia = {};
      for (var j in restricciones) copia[j] = restricciones[j];
      copia.video = Object.keys(video).length ? video : true;
      console.warn('moodi: la cámara pedida no abre (' + err.name + '); se pide la que el navegador quiera');
      return original(copia);
    });
  };
})();

// Empieza a bajar el runtime WASM y el modelo (~3,6 MB) SIN esperar a nada.
// Lo llama la pantalla de la cámara nada más abrirse: el visor no depende de
// esto para nada —se abre al instante—, pero cuando llega el disparo el
// modelo ya suele estar listo y la foto sale casi sin espera. Antes la primera
// foto con filtro AR se comía toda la descarga con el disparador girando.
window.moodiPrecargarFiltros = function () {
  cargarLandmarker("IMAGE").catch((e) => console.warn("moodi: precarga de MediaPipe fallida", e));
};

function cargarImagen(dataUrl) {
  return new Promise((resolve, reject) => {
    const img = new Image();
    img.onload = () => resolve(img);
    img.onerror = () => reject(new Error("no se pudo decodificar la imagen"));
    img.src = dataUrl;
  });
}

// ── Orientación de la cabeza ────────────────────────────────────────────────
// `facialTransformationMatrixes[0]` es una matriz 4x4 (`data`, 16 números por
// filas) que lleva la cara canónica de MediaPipe al sitio y la orientación en
// que está la cara de verdad. La parte 3x3 de arriba a la izquierda es la
// rotación, y de ella salen los tres ángulos de Euler en el orden Y·X·Z:
//
//   giro (yaw)         mirar a izquierda/derecha
//   cabeceo (pitch)    mirar arriba/abajo
//   inclinación (roll) ladear la cabeza hacia un hombro
//
// La inclinación NO se usa de aquí: se calcula en Dart con los dos puntos de
// las sienes, que están ya en coordenadas de pantalla y por tanto no hay que
// acordarse de deshacer el espejo. Los otros dos sí, porque en 2D no hay forma
// de sacarlos.
function angulosDe(resultado, i = 0) {
  const m = resultado &&
    resultado.facialTransformationMatrixes &&
    resultado.facialTransformationMatrixes[i];
  if (!m || !m.data || m.data.length < 16) return [0, 0];
  const d = m.data;
  const r02 = d[2], r12 = d[6], r22 = d[10];
  const giro = Math.atan2(r02, r22);
  const cabeceo = Math.asin(Math.max(-1, Math.min(1, -r12)));
  return [giro, cabeceo];
}

// ── GESTOS DE LA CARA ───────────────────────────────────────────────────────
// MediaPipe no sólo dice dónde está la cara: con `outputFaceBlendshapes` da 52
// coeficientes de expresión por fotograma (abrir la boca, sonreír, guiñar,
// levantar las cejas, sacar la lengua...). Eso es lo que permite que los
// filtros REACCIONEN a lo que haces con la cara y no sólo se muevan solos.
//
// Cada gesto se resume aquí en un número 0..1 y viaja en el mismo array plano
// que los landmarks. Los umbrales son por gesto porque los coeficientes no son
// comparables entre sí: `jawOpen` casi nunca pasa de 0,6 con la boca bien
// abierta, mientras que `eyeBlink` llega a 1 en un parpadeo normal.
//
// El orden es el que espera `core/filtros.dart` (`_gestoBoca`, `_gestoSonrisa`…):
// si se toca aquí hay que tocarlo allí.
const GESTOS = [
  { nombre: "boca", campos: ["jawOpen"], bajo: 0.16, alto: 0.42 },
  { nombre: "sonrisa", campos: ["mouthSmileLeft", "mouthSmileRight"], bajo: 0.25, alto: 0.62 },
  { nombre: "guiñoI", campos: ["eyeBlinkLeft"], bajo: 0.35, alto: 0.70 },
  { nombre: "guiñoD", campos: ["eyeBlinkRight"], bajo: 0.35, alto: 0.70 },
  { nombre: "cejas", campos: ["browInnerUp"], bajo: 0.25, alto: 0.60 },
  { nombre: "lengua", campos: ["tongueOut"], bajo: 0.20, alto: 0.50 },
  { nombre: "morros", campos: ["mouthPucker"], bajo: 0.35, alto: 0.72 },
  { nombre: "carrillos", campos: ["cheekPuff"], bajo: 0.25, alto: 0.60 },
];

/// Los coeficientes en crudo de una cara, en el orden de `GESTOS`.
function gestosCrudos(resultado, i = 0) {
  const fuera = new Array(GESTOS.length).fill(0);
  const b = resultado && resultado.faceBlendshapes && resultado.faceBlendshapes[i];
  if (!b || !b.categories) return fuera;
  const puntua = {};
  for (const c of b.categories) puntua[c.categoryName] = c.score;
  for (let g = 0; g < GESTOS.length; g++) {
    let v = 0;
    for (const campo of GESTOS[g].campos) v = Math.max(v, puntua[campo] || 0);
    fuera[g] = v;
  }
  return fuera;
}

/// De crudo a 0..1 con los umbrales del gesto, SIN estado. Es lo que se usa en
/// la foto ya disparada, donde no hay fotograma anterior del que acordarse.
function gestosDeFoto(resultado, i = 0) {
  const c = gestosCrudos(resultado, i);
  return c.map((v, g) => {
    const { bajo, alto } = GESTOS[g];
    return Math.max(0, Math.min(1, (v - bajo) / (alto - bajo)));
  });
}

// Devuelve `{width, height, caras: [{puntos, giro, cabeceo, boca}, ...]}` en
// píxeles de la imagen original, o `null` si no hay ninguna cara. `puntos` son
// los 478 landmarks del face mesh, ya escalados (vienen normalizados 0..1).
//
// Es una LISTA porque en una foto de grupo el filtro va a todas las caras.
window.moodiDetectFace = async function (dataUrl) {
  try {
    const landmarker = await cargarLandmarker();
    const img = await cargarImagen(dataUrl);
    const resultado = landmarker.detect(img);
    if (!resultado.faceLandmarks || resultado.faceLandmarks.length === 0) {
      return null;
    }
    const w = img.naturalWidth, h = img.naturalHeight;
    const caras = resultado.faceLandmarks.map((puntos, i) => {
      const [giro, cabeceo] = angulosDe(resultado, i);
      return {
        puntos: puntos.map((p) => [p.x * w, p.y * h]),
        giro: giro,
        cabeceo: cabeceo,
        gestos: gestosDeFoto(resultado, i),
      };
    });
    return { width: w, height: h, caras: caras };
  } catch (e) {
    console.error("moodi: MediaPipe Face Landmarker falló", e && e.name, e && e.message, e);
    return null;
  }
};

// ── Filtro de color EN DIRECTO sobre el visor ───────────────────────────────
// En web el visor de la cámara es un `<video>` del navegador metido en la
// página con `HtmlElementView`. La capa de Flutter se dibuja POR ENCIMA de
// ese vídeo, así que un `ColorFiltered` de Dart no lo tiñe: el filtro se veía
// bien en la foto ya disparada pero el visor seguía en color, y desde fuera
// parecía que deslizar no hacía nada.
//
// Lo único que puede teñir ese vídeo es el propio navegador, con `filter:` de
// CSS. `css` es el valor entero de la propiedad ('grayscale(1)', 'sepia(1)'…)
// o cadena vacía para quitarlo. Se aplica a TODOS los `<video>` de la página
// porque sólo hay uno vivo a la vez (el visor) y así no hay que depender de
// cómo llame `camera_web` a sus nodos, que es detalle interno suyo.
window.moodiFiltroVisor = function (css) {
  const videos = document.querySelectorAll("video");
  for (const v of videos) {
    v.style.filter = css || "";
    // Sin esto Safari/iOS a veces no repinta el vídeo hasta el siguiente
    // fotograma "de verdad" y el cambio se ve con retraso.
    v.style.willChange = css ? "filter" : "";
  }
  return videos.length;
};

// ── Seguimiento de las caras EN VIVO sobre el visor ─────────────────────────
// El overlay de realidad aumentada tiene que verse mientras apuntas, no sólo
// en la foto ya hecha. Aquí se buscan las caras en el `<video>` del visor una y
// otra vez y se deja el resultado en `window.__moodiCara`; el dibujo lo hace
// Dart, con las MISMAS piezas que se hornean luego en la foto (ver
// `pintarOverlayVivo` en `core/filtros.dart`). Así no hay dos coronas
// distintas que mantener, una en JS y otra en Dart.
//
// **Varias caras a la vez** (hasta `MAX_CARAS`): en una foto de grupo el
// filtro va a todo el mundo. Antes sólo se publicaba la primera y el resto se
// quedaba sin adorno.
//
// Se comparte por un array plano de números y no por objetos: Dart lo lee una
// vez por fotograma y cruzar el borde JS↔Dart con objetos y arrays anidados 30
// veces por segundo cuesta más que la propia detección.
//
//   [0] cuántas caras   [1] ancho del vídeo   [2] alto del vídeo
//   y luego, por cada cara, 27 números seguidos a partir de 3 + i*27:
//     +0,1 ojo I    +2,3 ojo D    +4,5 nariz
//     +6,7 boca I   +8,9 boca D   +10,11 boca abajo
//     +12..15 caja (izq, arr, der, aba)
//     +16,17 frente +18,19 barbilla +20,21 sien I +22,23 sien D
//     +24 giro      +25 cabeceo
//     +26..+33 los ocho GESTOS de la cara (ver `GESTOS`), cada uno 0..1 y ya
//              suavizado y con histéresis: boca, sonrisa, guiño izquierdo,
//              guiño derecho, cejas, lengua, morros, carrillos
//
// La inclinación (ladear la cabeza) NO viaja aquí: Dart la saca del ángulo de
// la recta entre las dos sienes, que ya vienen desespejadas.
const MP = {
  ojoI: 33, ojoD: 263, nariz: 1, bocaI: 61, bocaD: 291, bocaAbajo: 17,
  frente: 10, barbilla: 152, sienI: 234, sienD: 454,
};

const POR_CARA = 26 + GESTOS.length;
window.__moodiCara = new Float64Array(3 + MAX_CARAS * POR_CARA);

let siguiendo = false;
let ultimoVisto = 0;
// Medición de ritmo real de detección, para poder decir un número y no "va
// fluido": `window.moodiFpsCara()` devuelve las detecciones por segundo.
let detecciones = 0;
let desdeCuando = 0;

// ¿El visor está espejado? `camera_web` le da la vuelta al `<video>` de la
// cámara frontal para que se vea como un espejo, que es lo que espera
// cualquiera. MediaPipe mira los píxeles SIN esa vuelta, así que sus
// coordenadas salen al revés que lo que se ve — las orejas se pegaban al lado
// contrario en cuanto te movías del centro. Se deshace aquí, en el sitio donde
// se sabe, y Dart recibe coordenadas que ya casan con lo que hay en pantalla.
function estaEspejado(video) {
  const t = getComputedStyle(video).transform;
  if (!t || t === "none") return false;
  const m = t.match(/matrix\(([-\d.]+)/);
  return !!m && Number(m[1]) < 0;
}

/// El `<video>` del visor. Nunca el duplicado que usa la mezcla de filtros.
function videoVisor() {
  return document.querySelector("video:not([data-moodi-mezcla])");
}

// De coeficiente crudo a NIVEL 0..1 utilizable, con las dos cosas que hacen
// falta para que un filtro reaccione sin dar el cante:
//
//  · **histéresis**: se enciende por encima del umbral alto y no se apaga hasta
//    por debajo del bajo. Con un solo umbral, estando justo en el límite el
//    adorno parpadeaba a 15 Hz.
//  · **rampa**: el nivel no salta de 0 a 1, va hacia el destino con una
//    constante de ~150 ms. Así la lengua BAJA, no aparece.
//
// El estado va por hueco de cara (hasta cuatro a la vez).
const nivelesPorCara = [];

// Costura para la QA: fija un gesto a un valor y deja de hacer caso a la cara.
// Es la única forma de capturar el "antes y después" de gestos para los que no
// hay una foto libre decente (guiñar, sacar la lengua, hinchar los carrillos):
// que MediaPipe los LEE está medido aparte, sobre fotos de verdad, en
// `qa/banco-gestos.mjs`; esto sirve para ver qué hace el adorno cuando llegan.
// `moodiForzarGesto(i, null)` lo suelta.
const gestosForzados = {};
window.moodiForzarGesto = function (i, v) {
  if (v === null || v === undefined) delete gestosForzados[i];
  else gestosForzados[i] = v;
  return Object.keys(gestosForzados).length;
};

function nivelGestos(n, crudos, espejo, dt) {
  if (!nivelesPorCara[n]) nivelesPorCara[n] = new Array(GESTOS.length).fill(0);
  if (!nivelesPorCara[n].encendido) nivelesPorCara[n].encendido = new Array(GESTOS.length).fill(false);
  const niveles = nivelesPorCara[n];
  // El guiño izquierdo de MediaPipe es el ojo izquierdo DE QUIEN MIRA A CÁMARA;
  // con el visor espejado, el ojo que se ve cerrarse a la izquierda de la
  // pantalla es el otro. Se cruzan aquí para que "guiña el de la izquierda"
  // signifique lo que se ve.
  if (espejo) { const t = crudos[2]; crudos[2] = crudos[3]; crudos[3] = t; }
  const k = dt > 0 ? 1 - Math.pow(0.5, dt / 0.15) : 1;
  for (let g = 0; g < GESTOS.length; g++) {
    const { bajo, alto } = GESTOS[g];
    if (niveles.encendido[g]) {
      if (crudos[g] < bajo) niveles.encendido[g] = false;
    } else if (crudos[g] > alto) {
      niveles.encendido[g] = true;
    }
    const destino = niveles.encendido[g] ? 1 : 0;
    niveles[g] += (destino - niveles[g]) * k;
  }
  for (const g of Object.keys(gestosForzados)) niveles[g] = gestosForzados[g];
  return niveles;
}

async function bucleSeguimiento() {
  let landmarker;
  try {
    landmarker = await cargarLandmarker("VIDEO");
  } catch (e) {
    console.warn("moodi: no se pudo cargar el detector en vivo", e);
    siguiendo = false;
    return;
  }
  const paso = () => {
    if (!siguiendo) return;
    const video = videoVisor();
    const c = window.__moodiCara;
    if (!video || !video.videoWidth || video.readyState < 2) {
      c[0] = 0;
      setTimeout(paso, 120);
      return;
    }
    try {
      // `detectForVideo` exige marcas de tiempo estrictamente crecientes: con
      // dos iguales devuelve vacío y el overlay parpadea.
      const ts = Math.max(performance.now(), ultimoVisto + 1);
      const dt = Math.min(0.5, Math.max(0, (ts - ultimoVisto) / 1000));
      ultimoVisto = ts;
      const r = landmarker.detectForVideo(video, ts);
      const caras = (r && r.faceLandmarks) || [];
      const w = video.videoWidth, h = video.videoHeight;
      const espejo = estaEspejado(video);
      c[0] = Math.min(caras.length, MAX_CARAS);
      c[1] = w; c[2] = h;
      for (let n = 0; n < c[0]; n++) {
        const p = caras[n];
        const b = 3 + n * POR_CARA;
        const px = (i) => (espejo ? w - p[i].x * w : p[i].x * w);
        const py = (i) => p[i].y * h;
        let iz = Infinity, ar = Infinity, de = -Infinity, ab = -Infinity;
        for (let i = 0; i < p.length; i++) {
          const x = espejo ? w - p[i].x * w : p[i].x * w;
          const y = p[i].y * h;
          if (x < iz) iz = x;
          if (x > de) de = x;
          if (y < ar) ar = y;
          if (y > ab) ab = y;
        }
        c[b + 0] = px(MP.ojoI); c[b + 1] = py(MP.ojoI);
        c[b + 2] = px(MP.ojoD); c[b + 3] = py(MP.ojoD);
        c[b + 4] = px(MP.nariz); c[b + 5] = py(MP.nariz);
        c[b + 6] = px(MP.bocaI); c[b + 7] = py(MP.bocaI);
        c[b + 8] = px(MP.bocaD); c[b + 9] = py(MP.bocaD);
        c[b + 10] = px(MP.bocaAbajo); c[b + 11] = py(MP.bocaAbajo);
        c[b + 12] = iz; c[b + 13] = ar; c[b + 14] = de; c[b + 15] = ab;
        c[b + 16] = px(MP.frente); c[b + 17] = py(MP.frente);
        c[b + 18] = px(MP.barbilla); c[b + 19] = py(MP.barbilla);
        c[b + 20] = px(MP.sienI); c[b + 21] = py(MP.sienI);
        c[b + 22] = px(MP.sienD); c[b + 23] = py(MP.sienD);
        const [giro, cabeceo] = angulosDe(r, n);
        // El espejo le da la vuelta al giro: si en los píxeles la cara mira a
        // su derecha, en pantalla la vemos mirando a la nuestra. El cabeceo no
        // se entera de un espejo horizontal.
        c[b + 24] = espejo ? -giro : giro;
        c[b + 25] = cabeceo;
        const gestos = nivelGestos(n, gestosCrudos(r, n), espejo, dt);
        for (let g = 0; g < GESTOS.length; g++) c[b + 26 + g] = gestos[g];
      }
      if (c[0] > 0) detecciones++;
    } catch (e) {
      c[0] = 0;
    }
    // Ni `requestAnimationFrame` a pelo ni 60 Hz: la detección va por CPU
    // (WASM) y comerse todos los fotogramas dejaba el visor a tirones, que es
    // justo de lo que se quejaba el dueño. ~15 Hz basta de sobra para que el
    // overlay se vea pegado a la cara, y lo que quede entre medias lo suaviza
    // Dart interpolando.
    setTimeout(paso, 66);
  };
  paso();
}

// Enciende o apaga el seguimiento. Se enciende sólo cuando hay un filtro AR
// puesto o el carrusel está enseñando vistas previas: sin nada de eso no hay
// nada que dibujar y no tiene sentido tener el procesador buscando caras.
window.moodiSeguirCara = function (activar) {
  if (activar && !siguiendo) {
    siguiendo = true;
    detecciones = 0;
    desdeCuando = performance.now();
    bucleSeguimiento();
  } else if (!activar) {
    siguiendo = false;
    window.__moodiCara[0] = 0;
  }
  return siguiendo;
};

// Detecciones por segundo desde que se encendió el seguimiento. Sirve para
// medir de verdad en vez de decir "va fluido" (lo usa `qa/camara.mjs`).
window.moodiFpsCara = function () {
  const s = (performance.now() - desdeCuando) / 1000;
  return s > 0 ? detecciones / s : 0;
};

// Los números de la última tanda de caras. Dart los lee una vez por fotograma.
window.moodiCaraViva = function () {
  return window.__moodiCara;
};

// ── Un fotograma del visor, recortado a la cara ─────────────────────────────
// Para las miniaturas del carrusel: cada burbuja enseña TU cara con ese filtro
// puesto, no un monigote genérico. Dart no puede leer los píxeles del `<video>`
// (es un nodo del navegador, no una textura de Flutter), así que aquí se copia
// un cuadrado centrado en la cara a un lienzo pequeño y se devuelve como JPEG
// en base64, junto con el recorte en coordenadas del vídeo para que Dart sepa
// dónde cae cada punto de la cara dentro de la miniatura.
//
// Se pide unas 6 veces por segundo y sale a ~11 KB por fotograma: una
// miniatura no necesita más, y así el coste no se nota al lado de la propia
// detección.
let lienzoMini = null;

window.moodiFotogramaCara = function (lado) {
  const video = videoVisor();
  const c = window.__moodiCara;
  if (!video || !video.videoWidth || video.readyState < 2) return null;
  const w = video.videoWidth, h = video.videoHeight;
  // Cuadrado centrado en la cara (si la hay) o en el centro del encuadre.
  let cx = w / 2, cy = h / 2, corte = Math.min(w, h) * 0.6;
  if (c[0] > 0) {
    const b = 3;
    const iz = c[b + 12], ar = c[b + 13], de = c[b + 14], ab = c[b + 15];
    cx = (iz + de) / 2;
    // Un poco por encima del centro de la cara: los adornos que van sobre la
    // cabeza (corona, orejas, aureola) tienen que caber en la miniatura.
    cy = (ar + ab) / 2 - (ab - ar) * 0.22;
    corte = Math.max(de - iz, ab - ar) * 2.15;
  }
  corte = Math.max(48, Math.min(corte, Math.min(w, h)));
  const x0 = Math.max(0, Math.min(w - corte, cx - corte / 2));
  const y0 = Math.max(0, Math.min(h - corte, cy - corte / 2));

  if (!lienzoMini || lienzoMini.width !== lado) {
    lienzoMini = document.createElement("canvas");
    lienzoMini.width = lado;
    lienzoMini.height = lado;
  }
  const g = lienzoMini.getContext("2d");
  const espejo = estaEspejado(video);
  g.save();
  if (espejo) {
    // El vídeo se ve espejado y las coordenadas de `__moodiCara` ya vienen
    // desespejadas: hay que espejar también el recorte para que casen.
    g.translate(lado, 0);
    g.scale(-1, 1);
    g.drawImage(video, w - x0 - corte, y0, corte, corte, 0, 0, lado, lado);
  } else {
    g.drawImage(video, x0, y0, corte, corte, 0, 0, lado, lado);
  }
  g.restore();
  return {
    datos: lienzoMini.toDataURL("image/jpeg", 0.72),
    x0: x0,
    y0: y0,
    corte: corte,
  };
};

// ── EL ADORNO, PINTADO AQUÍ ─────────────────────────────────────────────────
//
// El vídeo que se graba sale de un `<canvas>` nuestro (ver más abajo,
// `moodiEmpezarVideo`). Hasta ahora el adorno de realidad aumentada lo pintaba
// Flutter, lo exportaba a PNG y lo dejaba aquí para componerlo encima de cada
// fotograma. Medido con `qa/video-filtro.mjs`, eso daba **4,5 refrescos por
// segundo**: en el vídeo grabado la corona avanzaba a saltos de ~220 ms
// mientras el color y el sonido iban finos. El cuello de botella no era la
// detección de caras sino generar un PNG de 28-73 KB por fotograma en el hilo
// principal y volver a decodificarlo aquí.
//
// Así que el adorno se pinta AQUÍ, directamente en el lienzo de la grabación,
// con los landmarks que MediaPipe ya deja en `__moodiCara`. Ya no tiene una
// tasa propia: se pinta en TODOS los fotogramas que se graban, por
// construcción, y lo que cuesta es 0,6-0,7 ms de los 16-17 ms que tarda cada
// fotograma (el resto se lo lleva volcar el vídeo con el `ctx.filter` del color
// sobre 720×1280). Medido con `qa/video-filtro.mjs` en este servidor —sin GPU,
// con MediaPipe en WASM y el codificador VP9 en la misma CPU—: **de 4,5 a 9,4
// refrescos por segundo**, que es exactamente el ritmo al que el lienzo entero
// consigue ir aquí. En un aparato con GPU el lienzo va a 30-60 y el adorno con
// él; lo que se puede afirmar con números es que el adorno ya no es el cuello
// de botella, porque se lleva el 4% del fotograma.
//
// **Y sin duplicar la lógica.** Las piezas ya son PNG (las vistas renderizadas
// de cada modelo 3D), así que aquí no se dibuja ningún adorno: sólo se COLOCAN
// y se TRANSFORMAN. Y ni siquiera se decide dónde: los números —dónde va cada
// pieza, cómo de grande, cómo se mueve, con qué ángulos está renderizada, cómo
// rebota el muelle— llegan en una receta desde `core/filtros.dart`
// (`recetaFiltrosJson`), que es el único sitio donde están escritos. Lo único
// que hay dos veces es el intérprete: la aritmética de estas ~200 líneas y su
// gemela en Dart. Y eso se comprueba de un vistazo, porque el visor (Dart) y el
// vídeo (esto) se ven a la vez en la misma pantalla.
let receta = null;
const imagenes = new Map(); // 'corona-frente' → HTMLImageElement
const siluetas = new Map(); // 'corona-frente' → <canvas> con la sombra ya difuminada

// Dart manda la receta una vez, al abrir la cámara.
window.moodiRecetaFiltros = function (json) {
  try {
    receta = JSON.parse(json);
  } catch (e) {
    console.warn("moodi: receta de filtros ilegible", e);
    return false;
  }
  // Las piezas se piden YA, no al empezar a grabar: son los mismos PNG que ya
  // tiene el bundle de Flutter (`assets/assets/filtros/`), así que salen de la
  // caché del navegador y no cuestan red.
  for (const f of receta.ficheros || []) {
    if (imagenes.has(f)) continue;
    const img = new Image();
    img.src = new URL("assets/assets/filtros/" + f + ".png", document.baseURI).href;
    imagenes.set(f, img);
  }
  return true;
};

const listo = (img) => img && img.complete && img.naturalWidth > 0;

// ── Colocar una pieza ───────────────────────────────────────────────────────
// La misma matriz que `_pegar` en Dart:
//
//   Traslación(centro) · Perspectiva · Rz(inclinación) · Rx(cabeceo) ·
//   Ry(giro) · Traslación(posición local) · Rz(giro propio) ·
//   Rx(inclinación propia) · Escala
//
// El `canvas` 2D no sabe de perspectiva —su transformación es afín—, así que la
// pieza se trata como lo que es: un rectángulo plano en el espacio. Se
// proyectan sus esquinas (y los puntos de una rejilla, para que el escorzo no
// se note a trozos) y cada celda se pinta como dos triángulos con la afín que
// lleva su trozo de imagen a su trozo de pantalla. Es el truco de toda la vida
// para mapear una textura sobre un cuadrilátero en canvas 2D.
function proyectar(pose, o, ux, uy) {
  const r = pose.radio;
  // 1) escala 2) Rx(inclinaPropia) 3) Rz(giroPropio)
  let x = ux * o.escala, y = uy * o.escala, z = 0;
  let c = Math.cos(o.inclinaPropia), s = Math.sin(o.inclinaPropia);
  let y1 = y * c - z * s, z1 = y * s + z * c;
  y = y1; z = z1;
  c = Math.cos(o.giroPropio); s = Math.sin(o.giroPropio);
  const x1 = x * c - y * s;
  y = x * s + y * c;
  x = x1;
  // 4) posición dentro de la cabeza
  x += o.x * r;
  y += -o.y * r;
  z += -o.z * r;
  // 5) Ry(giro) 6) Rx(cabeceo) 7) Rz(inclinación de la cabeza)
  c = Math.cos(o.giro); s = Math.sin(o.giro);
  const x2 = x * c + z * s;
  z = -x * s + z * c;
  x = x2;
  c = Math.cos(pose.cabeceo); s = Math.sin(pose.cabeceo);
  const y2 = y * c - z * s;
  z = y * s + z * c;
  y = y2;
  c = Math.cos(pose.inclinacion); s = Math.sin(pose.inclinacion);
  const x3 = x * c - y * s;
  y = x * s + y * c;
  x = x3;
  // 8) perspectiva y traslación al centro del cráneo
  const w = 1 + z / (r * receta.distanciaCamara);
  if (w <= 0.05) return null; // detrás de la cámara: no se pinta
  return [x / w + pose.cx, y / w + pose.cy];
}

// Un triángulo de imagen sobre un triángulo de pantalla. `crecer` separa un
// pelín los vértices del centro para que no se vea la costura entre celdas.
function triangulo(g, img, d0, d1, d2, s0, s1, s2, crecer) {
  const cx = (d0[0] + d1[0] + d2[0]) / 3, cy = (d0[1] + d1[1] + d2[1]) / 3;
  const p = [d0, d1, d2].map((d) => {
    const dx = d[0] - cx, dy = d[1] - cy;
    const l = Math.hypot(dx, dy) || 1;
    return [d[0] + (dx / l) * crecer, d[1] + (dy / l) * crecer];
  });
  const ax = s1[0] - s0[0], ay = s1[1] - s0[1], bx = s2[0] - s0[0], by = s2[1] - s0[1];
  const det = ax * by - bx * ay;
  if (!det) return;
  const x1 = d1[0] - d0[0], y1 = d1[1] - d0[1], x2 = d2[0] - d0[0], y2 = d2[1] - d0[1];
  const a = (x1 * by - x2 * ay) / det;
  const c = (x2 * ax - x1 * bx) / det;
  const b = (y1 * by - y2 * ay) / det;
  const d = (y2 * ax - y1 * bx) / det;
  g.save();
  g.beginPath();
  g.moveTo(p[0][0], p[0][1]);
  g.lineTo(p[1][0], p[1][1]);
  g.lineTo(p[2][0], p[2][1]);
  g.closePath();
  g.clip();
  g.transform(a, b, c, d, d0[0] - a * s0[0] - c * s0[1], d0[1] - b * s0[0] - d * s0[1]);
  g.drawImage(img, 0, 0);
  g.restore();
}

function pegar(g, img, pose, o, rejilla) {
  // `ancho`/`alto` son los del BITMAP (que en la sombra lleva el margen del
  // difuminado); el ancla se mide sobre la pieza sin margen, que es a lo que se
  // refieren los números de la receta.
  const ancho = img.naturalWidth || img.width, alto = img.naturalHeight || img.height;
  if (!ancho) return;
  const x0 = -(ancho - 2 * o.margen) * o.anclaX - o.margen;
  const y0 = -(alto - 2 * o.margen) * o.anclaY - o.margen;
  const n = rejilla;
  const pts = [];
  for (let j = 0; j <= n; j++) {
    for (let i = 0; i <= n; i++) {
      const p = proyectar(pose, o, x0 + (ancho * i) / n, y0 + (alto * j) / n);
      if (!p) return; // si un vértice se va detrás de la cámara, mejor no pintar
      pts.push(p);
    }
  }
  for (let j = 0; j < n; j++) {
    for (let i = 0; i < n; i++) {
      const q = (a, b) => pts[b * (n + 1) + a];
      const s = (a, b) => [(ancho * a) / n, (alto * b) / n];
      triangulo(g, img, q(i, j), q(i + 1, j), q(i, j + 1), s(i, j), s(i + 1, j), s(i, j + 1), 0.6);
      triangulo(g, img, q(i + 1, j + 1), q(i + 1, j), q(i, j + 1), s(i + 1, j + 1), s(i + 1, j), s(i, j + 1), 0.6);
    }
  }
}

// La sombra de contacto: la MISMA silueta en negro y difuminada. Se prepara una
// vez por pieza en un lienzo aparte (con margen para que quepa el difuminado) y
// luego se coloca como una pieza más. Difuminar dentro de cada triángulo daría
// costuras.
function silueta(nombre, img) {
  let c = siluetas.get(nombre);
  if (c) return c;
  const sigma = img.naturalWidth * 0.06;
  const m = Math.ceil(sigma * 3);
  c = document.createElement("canvas");
  c.width = img.naturalWidth + 2 * m;
  c.height = img.naturalHeight + 2 * m;
  const g = c.getContext("2d");
  g.filter = `blur(${sigma}px)`;
  g.drawImage(img, m, m);
  g.filter = "none";
  // El color se tira y se queda sólo el alfa, como el `srcIn` de Dart.
  g.globalCompositeOperation = "source-in";
  g.fillStyle = "#000";
  g.fillRect(0, 0, c.width, c.height);
  c.margen = m;
  siluetas.set(nombre, c);
  return c;
}

// ── La cabeza como un sólido ────────────────────────────────────────────────
// Mismo cálculo que `_poseDe` en Dart, sobre los mismos 27 números por cara.
function poseDe(c, b) {
  let ax = c[b + 20], ay = c[b + 21], bx = c[b + 22], by = c[b + 23]; // sienes
  let factor = 1;
  if (Math.hypot(bx - ax, by - ay) < 4) {
    ax = c[b + 0]; ay = c[b + 1]; bx = c[b + 2]; by = c[b + 3]; // ojos
    factor = receta.anchoPorLosOjos;
  }
  let vx = bx - ax, vy = by - ay;
  if (Math.hypot(vx, vy) < 4) return null;
  if (vx < 0) { vx = -vx; vy = -vy; }
  const inclinacion = Math.atan2(vy, vx);
  const radio = (Math.hypot(vx, vy) * factor) / 2;
  const arribaX = Math.sin(inclinacion), arribaY = -Math.cos(inclinacion);
  const derX = Math.cos(inclinacion), derY = Math.sin(inclinacion);
  const cx = (ax + bx) / 2 + arribaX * radio * receta.centroSobreLasSienes;
  const cy = (ay + by) / 2 + arribaY * radio * receta.centroSobreLasSienes;
  const donde = (px, py, siNo) =>
    px || py
      ? [((px - cx) * derX + (py - cy) * derY) / radio, ((px - cx) * arribaX + (py - cy) * arribaY) / radio]
      : siNo;
  return {
    cx: cx, cy: cy, radio: radio, inclinacion: inclinacion,
    giro: c[b + 24] * receta.signoGiro,
    cabeceo: c[b + 25] * receta.signoCabeceo,
    gestos: Array.from({ length: receta.gestos }, (_, g) => c[b + 26 + g]),
    nariz: donde(c[b + 4], c[b + 5], receta.narizPorDefecto),
    boca: donde(c[b + 10], c[b + 11], receta.bocaPorDefecto),
  };
}

// El muelle de la inercia, igual que en Dart. El estado vive aquí porque sólo
// hay una grabación a la vez.
const muelle = { valor: 0, velocidad: 0, ultimaInclinacion: 0, ultimoInstante: 0 };

function rebote(pose, t) {
  const m = receta.muelle;
  const dt = Math.min(0.1, Math.max(0, t - muelle.ultimoInstante));
  muelle.ultimoInstante = t;
  if (dt <= 0) return muelle.valor;
  let delta = pose.inclinacion - muelle.ultimaInclinacion;
  muelle.ultimaInclinacion = pose.inclinacion;
  if (Math.abs(delta) > 0.5) delta = 0; // la cara ha saltado: no es un gesto
  muelle.velocidad += -delta * m.empuje - muelle.valor * m.rigidez * dt - muelle.velocidad * m.amortigua * dt;
  muelle.valor += muelle.velocidad * dt;
  muelle.valor = Math.max(-m.tope, Math.min(m.tope, muelle.valor));
  return muelle.valor;
}

const valor = (a, t, reb, gestos) =>
  a[0] +
  (a[1] ? a[1] * Math.sin(a[2] * t + a[3]) : 0) +
  a[4] * reb +
  a[5] * t +
  (a[6] ? a[6] * (gestos[a[7]] || 0) : 0);

/// La vista renderizada más cercana al giro de la cabeza, y cuánto giro lleva
/// ya dentro esa imagen (para no girarlo dos veces).
function vistaDe(base, giro) {
  const vistas = (receta.vistas && receta.vistas[base]) || { izq: -32, frente: 0, der: 32 };
  let mejor = "frente", gastado = 0, dist = Infinity;
  for (const s of Object.keys(vistas)) {
    const rad = (vistas[s] * Math.PI) / 180;
    const d = Math.abs(rad - giro);
    if (d < dist) { dist = d; mejor = s; gastado = rad; }
  }
  return [base + "-" + mejor, gastado];
}

/// Profundidad de una pieza dentro de la cabeza: para pintar de atrás hacia
/// delante. Igual que `_profundidad` en Dart.
function profundidad(pose, x, y, z) {
  const zg = -x * Math.sin(pose.giro) + -z * Math.cos(pose.giro);
  return -y * Math.sin(pose.cabeceo) + zg * Math.cos(pose.cabeceo);
}

let refrescos = 0;
// Reparto del tiempo del lienzo, para saber a quién echarle la culpa cuando el
// vídeo no va fino: el fondo (vídeo + filtro de color) o el adorno.
const gasto = { fotogramas: 0, msFondo: 0, msAdorno: 0 };

/// Pinta el adorno `id` sobre TODAS las caras del array `c`, en coordenadas del
/// vídeo. `t` en segundos, para las animaciones.
function pintarAdorno(g, id, c, t) {
  if (!receta || !id || !c || !c[0]) return false;
  const filtro = receta.filtros[id];
  if (!filtro) return false;
  let pintado = false;
  for (let n = 0; n < c[0]; n++) {
    const pose = poseDe(c, receta.cabecera + n * receta.numerosPorCara);
    if (!pose || Math.abs(pose.giro) > receta.topeGiro) continue;
    const reb = rebote(pose, t);
    // Se evalúa la receta entera y se ordena por profundidad: si no, la pieza
    // de detrás acaba encima de la de delante en cuanto giras la cabeza.
    const puestas = [];
    for (const col of filtro) {
      const z = valor(col.z, t, reb, pose.gestos);
      // Colgada de un landmark (nariz, boca): el punto es una medida en
      // PANTALLA y la pieza va algo metida hacia delante, donde la perspectiva
      // la agranda. Se deshace esa división, igual que `_sobreElLandmark` en
      // Dart.
      const ref = col.refY === 1 ? pose.nariz : col.refY === 2 ? pose.boca : [0, 0];
      const k = 1 - z / receta.distanciaCamara;
      const x = valor(col.x, t, reb, pose.gestos) + ref[0] * k;
      const y = ref[1] * k + valor(col.y, t, reb, pose.gestos);
      puestas.push({ col: col, x: x, y: y, z: z, hondo: profundidad(pose, x, y, z) });
    }
    puestas.sort((a, b) => b.hondo - a.hondo);

    for (const p of puestas) {
      const col = p.col;
      const [nombre, gastado] = col.vistas ? vistaDe(col.pieza, pose.giro) : [col.pieza, 0];
      const img = imagenes.get(nombre);
      if (!listo(img)) continue;
      const o = {
        x: p.x, y: p.y, z: p.z,
        giro: pose.giro - gastado,
        anclaX: col.anclaX, anclaY: col.anclaY,
        giroPropio: valor(col.giroPropio, t, reb, pose.gestos),
        inclinaPropia: valor(col.inclinaPropia, t, reb, pose.gestos),
        escala: (valor(col.ancho, t, reb, pose.gestos) * pose.radio) / img.naturalWidth,
        margen: 0,
      };
      if (col.sombra > 0) {
        const s = silueta(nombre, img);
        g.globalAlpha = col.sombra;
        // La sombra va un poco más abajo, un pelín detrás y algo más pequeña,
        // igual que en Dart.
        pegar(g, s, pose, {
          ...o,
          y: p.y - col.sombraAbajo,
          z: p.z - 0.05,
          escala: o.escala * 0.97,
          margen: s.margen,
        }, 1);
      }
      g.globalAlpha = Math.max(0, Math.min(1, valor(col.opacidad, t, reb, pose.gestos)));
      pegar(g, img, pose, o, 2);
      g.globalAlpha = 1;
      pintado = true;
    }
  }
  if (pintado) refrescos++;
  return pintado;
}

// Las caras llegan a ~15 Hz y el lienzo pinta a 60: entre detección y detección
// se interpola, igual que hace `camara.dart` para el visor, para que el adorno
// no vaya a escalones aunque el vídeo sí vaya fino.
let carasSuaves = null;
let ultimoSuavizado = 0;

function carasParaPintar(ahora) {
  const crudo = window.__moodiCara;
  if (!crudo || !crudo[0]) { carasSuaves = null; return null; }
  if (!carasSuaves || carasSuaves.length !== crudo.length || carasSuaves[0] !== crudo[0]) {
    carasSuaves = Float64Array.from(crudo);
    ultimoSuavizado = ahora;
    return carasSuaves;
  }
  // El 0,4 cada 33 ms de `camara.dart`, pero por tiempo: aquí se pinta al
  // ritmo del vídeo, que no tiene por qué ser el mismo.
  const dt = Math.max(0, Math.min(0.2, ahora - ultimoSuavizado));
  ultimoSuavizado = ahora;
  const paso = 1 - Math.pow(0.6, dt / 0.033);
  for (let i = receta.cabecera; i < carasSuaves.length; i++) {
    carasSuaves[i] += (crudo[i] - carasSuaves[i]) * paso;
  }
  return carasSuaves;
}

// ── Grabar el VÍDEO desde un lienzo, no desde la cámara ─────────────────────
// El vídeo salía sin filtro y sin sonido, y las dos cosas tienen la misma
// causa: `camera_web` graba el flujo CRUDO de la cámara. El tinte del visor es
// un `filter:` de CSS sobre el `<video>` (no toca los píxeles del flujo) y el
// adorno de realidad aumentada lo pinta Flutter en su propia capa, por encima:
// ninguno de los dos está en lo que se graba. Y el audio depende de con qué
// restricciones se abrió la cámara.
//
// Aquí se graba de otra manera: un `<canvas>` propio donde CADA FOTOGRAMA se
// pinta (1) el vídeo con el `ctx.filter` que se le pase y (2) encima, el
// adorno, que Dart va dejando aquí ya pintado (`moodiOverlayVideo`). De ese
// lienzo sale `captureStream()`, se le engancha la pista del MICRÓFONO pedida
// aparte, y eso es lo que graba el `MediaRecorder`. Lo que se ve es lo que se
// graba, y con sonido.
//
// **Hoy `css` llega VACÍO siempre**, y no es un olvido: desde que el filtro de
// color se elige DESPUÉS de capturar (`screens/editor_historia.dart`), en la
// cámara ya no hay color puesto que copiar aquí. El parámetro se queda porque
// el lienzo sí sabe teñir y porque el día que se decida recodificar el vídeo
// para meterle el color elegido después, éste es el sitio. Ver `_empezarVideo`
// en `screens/camara.dart` para la decisión entera.
//
// Si algo de esto falla (navegador sin `captureStream`, sin `MediaRecorder`,
// micro denegado) se devuelve `false` y la cámara se graba como siempre: es
// preferible un vídeo sin filtro a no poder grabar.
let grabadora = null;
let trozos = [];
let lienzoVideo = null;
let pintarVideo = null;
let filtroArVideo = null; // qué adorno hay que pintar mientras se graba
let desdeGrabando = 0;
let audioPuesto = false;
let tipoVideo = "";

window.moodiEmpezarVideo = async function (css, filtroAr) {
  try {
    const video = videoVisor();
    if (!video || !video.videoWidth) return false;
    if (typeof MediaRecorder === "undefined") return false;
    const w = video.videoWidth, h = video.videoHeight;
    lienzoVideo = document.createElement("canvas");
    lienzoVideo.width = w;
    lienzoVideo.height = h;
    if (!lienzoVideo.captureStream) return false;
    const g = lienzoVideo.getContext("2d");
    filtroArVideo = filtroAr || null;
    refrescos = 0;
    gasto.fotogramas = 0; gasto.msFondo = 0; gasto.msAdorno = 0;
    segundosFinal = 0;
    desdeGrabando = performance.now();
    const espejo = estaEspejado(video);

    const dibuja = () => {
      if (!lienzoVideo) return;
      const t0 = performance.now();
      const t = t0 / 1000;
      g.save();
      // El filtro de color, si se pide alguno. `ctx.filter` acepta la misma
      // sintaxis que el `filter:` de CSS, así que no hay dos fórmulas que
      // mantener: la de `cssFiltroDe` vale para las dos. Vacío = "none", que
      // es lo que llega hoy (ver la cabecera de este bloque).
      g.filter = css || "none";
      // Y ESPEJADO si el visor lo está (cámara frontal): lo que se ve es lo que
      // se graba. Sin esto el vídeo salía al revés que el visor y, peor, el
      // adorno caía al otro lado — las coordenadas de las caras vienen ya
      // desespejadas, o sea en el sistema de lo que se ve.
      if (espejo) { g.translate(w, 0); g.scale(-1, 1); }
      g.drawImage(video, 0, 0, w, h);
      g.restore();
      const t1 = performance.now();
      // El adorno, encima y sin filtro de color: la corona es dorada también en
      // un vídeo en blanco y negro, igual que en la foto.
      pintarAdorno(g, filtroArVideo, carasParaPintar(t), t);
      const t2 = performance.now();
      gasto.fotogramas++;
      gasto.msFondo += t1 - t0;
      gasto.msAdorno += t2 - t1;
      pintarVideo = requestAnimationFrame(dibuja);
    };
    dibuja();

    const flujo = lienzoVideo.captureStream(30);
    audioPuesto = false;
    try {
      const mic = await navigator.mediaDevices.getUserMedia({ audio: true });
      for (const p of mic.getAudioTracks()) { flujo.addTrack(p); audioPuesto = true; }
    } catch (e) {
      // Sin micro se graba mudo, pero se graba: y se dice, para que la app
      // pueda avisar en vez de dejar un vídeo silencioso sin explicación.
      console.warn("moodi: sin micrófono para el vídeo", e);
    }

    const tipos = [
      "video/webm;codecs=vp9,opus",
      "video/webm;codecs=vp8,opus",
      "video/webm",
      "video/mp4",
    ];
    tipoVideo = tipos.find((t) => MediaRecorder.isTypeSupported && MediaRecorder.isTypeSupported(t)) || "";
    grabadora = new MediaRecorder(flujo, tipoVideo ? { mimeType: tipoVideo } : undefined);
    trozos = [];
    grabadora.ondataavailable = (e) => { if (e.data && e.data.size) trozos.push(e.data); };
    grabadora.start(250);
    return true;
  } catch (e) {
    console.warn("moodi: no se pudo grabar desde el lienzo", e);
    window.moodiPararVideo();
    return false;
  }
};

// Cuántas veces por segundo se ha refrescado el ADORNO dentro del lienzo de la
// grabación. Es la cifra que hay que dar cuando se pregunta si el adorno del
// vídeo va a saltos: antes eran 4,5/s (lo pintaba Flutter y venía en PNG), y
// ahora es lo que dé este contador. Lo lee `qa/video-filtro.mjs`.
// Se CONGELA al parar: si no, el contador se sigue diluyendo con el tiempo que
// pasa entre que se suelta el disparador y la QA lo lee, y sale un número que no
// es el de la grabación.
let segundosFinal = 0;
const segundosGrabando = () => (segundosFinal || (performance.now() - desdeGrabando) / 1000);
window.moodiFpsAdorno = function () {
  const s = segundosGrabando();
  return s > 0 ? refrescos / s : 0;
};

// Un fotograma de lo que se está grabando AHORA MISMO, tal cual va al fichero
// (vídeo + color + adorno). Es la única forma de comprobar de verdad que el
// adorno entra en el vídeo y no sólo en el visor: lo usa `qa/video-filtro.mjs`
// para guardar una captura del lienzo mientras graba.
window.moodiPerfVideo = function () {
  const s = segundosGrabando();
  return {
    fotogramas: gasto.fotogramas,
    porSegundo: s > 0 ? gasto.fotogramas / s : 0,
    msFondo: gasto.fotogramas ? gasto.msFondo / gasto.fotogramas : 0,
    msAdorno: gasto.fotogramas ? gasto.msAdorno / gasto.fotogramas : 0,
  };
};

window.moodiLienzoVideo = function () {
  return lienzoVideo ? lienzoVideo.toDataURL("image/jpeg", 0.85) : null;
};

window.moodiPararVideo = async function () {
  const g = grabadora;
  grabadora = null;
  segundosFinal = (performance.now() - desdeGrabando) / 1000;
  if (pintarVideo) cancelAnimationFrame(pintarVideo);
  pintarVideo = null;
  filtroArVideo = null;
  if (!g) { lienzoVideo = null; return null; }
  const fin = new Promise((res) => { g.onstop = res; });
  try { g.stop(); } catch (e) { /* ya estaba parada */ }
  await fin;
  for (const p of g.stream.getTracks()) { try { p.stop(); } catch (e) {} }
  lienzoVideo = null;
  if (!trozos.length) return null;
  const blob = new Blob(trozos, { type: tipoVideo || "video/webm" });
  trozos = [];
  const datos = new Uint8Array(await blob.arrayBuffer());
  return { datos: datos, tipo: blob.type || "video/webm", audio: audioPuesto };
};

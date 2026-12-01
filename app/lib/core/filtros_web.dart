/// Puente hacia `web/mediapipe_bridge.js` (MediaPipe Face Landmarker) para
/// detectar caras en Flutter Web, donde `google_mlkit_face_detection` no
/// funciona. Sólo lo usa `core/filtros.dart`, y sólo cuando `kIsWeb` es
/// verdad — en móvil este archivo se importa pero sus `external` de
/// `dart:js_interop` no llegan a invocarse nunca.
library;

import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

@JS('moodiDetectFace')
external JSPromise<_ResultadoJS?> _moodiDetectFace(JSString dataUrl);

/// Forma del objeto que devuelve `window.moodiDetectFace` en JS:
/// `{width, height, caras: [{puntos: [[x,y], ...], giro, cabeceo, gestos}, ...]}`.
/// Los `external` de tipo primitivo (`double`) se convierten solos en el borde
/// JS↔Dart — no hace falta pasar por `JSNumber` a mano.
extension type _ResultadoJS._(JSObject _) implements JSObject {
  external double get width;
  external double get height;
  external JSArray<_CaraJS> get caras;
}

extension type _CaraJS._(JSObject _) implements JSObject {
  external JSArray<JSArray<JSNumber>> get puntos;
  external double get giro;
  external double get cabeceo;
  external JSArray<JSNumber> get gestos;
}

/// Un landmark en píxeles de la imagen original (ya escalado: la función JS
/// hace `punto_normalizado * ancho/alto`).
class PuntoWeb {
  const PuntoWeb(this.x, this.y);
  final double x;
  final double y;
}

/// Una cara detectada: sus 478 landmarks del face mesh, hacia dónde mira
/// (`giro` = izquierda/derecha, `cabeceo` = arriba/abajo, en radianes; salen de
/// la matriz de transformación facial, no de los puntos) y los ocho GESTOS
/// (boca abierta, sonrisa, guiños, cejas, lengua, morros, carrillos), cada uno
/// de 0 a 1, que salen de los `faceBlendshapes`.
class CaraWeb {
  const CaraWeb(this.puntos, this.giro, this.cabeceo, this.gestos);
  final List<PuntoWeb> puntos;
  final double giro;
  final double cabeceo;
  final List<double> gestos;
}

/// TODAS las caras de la foto (hasta cuatro) y el tamaño de la imagen sobre la
/// que se detectaron. Es una lista porque en una foto de grupo el filtro se le
/// pone a todo el mundo, no al primero que pille.
class ResultadoDeteccionWeb {
  const ResultadoDeteccionWeb(this.width, this.height, this.caras);
  final double width;
  final double height;
  final List<CaraWeb> caras;
}

/// Corre MediaPipe Face Landmarker sobre los bytes de la foto (se codifican
/// a data URL en base64, que es lo que entiende el `<img>` que arma el JS).
/// Devuelve `null` si no hay cara o si algo falla — nunca lanza, para que
/// quien llama pueda tratarlo igual que "ML Kit no encontró nada".
Future<ResultadoDeteccionWeb?> detectarCaraWeb(Uint8List bytes) async {
  final dataUrl = 'data:image/png;base64,${base64Encode(bytes)}';
  final resultado = await _moodiDetectFace(dataUrl.toJS).toDart;
  if (resultado == null) return null;

  final caras = <CaraWeb>[
    for (final cara in resultado.caras.toDart)
      CaraWeb(
        [for (final par in cara.puntos.toDart) PuntoWeb(par[0].toDartDouble, par[1].toDartDouble)],
        cara.giro,
        cara.cabeceo,
        [for (final g in cara.gestos.toDart) g.toDartDouble],
      ),
  ];
  return ResultadoDeteccionWeb(resultado.width, resultado.height, caras);
}

@JS('moodiHayCamara')
external bool _moodiHayCamara();

/// ¿Puede el navegador dar una cámara EN VIVO (`getUserMedia`)?
///
/// Se pregunta ANTES de abrir la pantalla de la cámara. Fuera de contexto
/// seguro —la app por la LAN va por HTTP— el navegador ni siquiera expone
/// `navigator.mediaDevices`, así que el visor no puede abrirse pase lo que
/// pase: enseñarlo sólo planta un aviso y un botón de reintentar que no puede
/// funcionar nunca. Ver `window.moodiHayCamara` en `web/mediapipe_bridge.js`.
///
/// Si el puente no está (caché vieja del JS) se contesta que SÍ: es mejor
/// intentar abrir el visor y caer al aviso de siempre que dar por perdida una
/// cámara que a lo mejor está.
bool hayCamaraDeNavegador() {
  try {
    return _moodiHayCamara();
  } catch (_) {
    return true;
  }
}

@JS('moodiCamarasConocidas')
external int _moodiCamarasConocidas();

/// ¿Cuántas cámaras ve el navegador? `-1` si no se sabe.
///
/// [hayCamaraDeNavegador] sólo mira que la API esté; esto mira que además haya
/// un aparato detrás. En un ordenador sin webcam la API está completa y quien
/// falla es `getUserMedia`, ya dentro del visor y después de la espera: para
/// entonces el aviso llega tarde y mal. Con esto se sabe ANTES y se va derecho
/// al selector de archivos.
///
/// El número lo lleva contado `web/mediapipe_bridge.js` (ver
/// `window.moodiCamarasConocidas`), porque contar es asíncrono y aquí no se
/// puede esperar sin enfriar el gesto del dedo. Si el puente no está —caché
/// vieja del JS— se contesta `-1`, que es "ni idea, inténtalo": nunca se da por
/// perdida una cámara que a lo mejor está.
int camarasDelNavegador() {
  try {
    return _moodiCamarasConocidas();
  } catch (_) {
    return -1;
  }
}

@JS('moodiPrecargarFiltros')
external void _moodiPrecargarFiltros();

/// Pide que MediaPipe empiece a bajarse YA, en segundo plano. No devuelve nada
/// ni hay que esperarla: es sólo un empujón para que el modelo esté caliente
/// cuando se dispare la foto. Nunca lanza — con una versión vieja del JS en
/// caché la función no existe y lo único que pasa es que la primera foto con
/// filtro AR tarda lo que tardaba antes.
void precargarDeteccionWeb() {
  try {
    _moodiPrecargarFiltros();
  } catch (_) {}
}

@JS('moodiFiltroVisor')
external void _moodiFiltroVisor(JSString css);

/// Tiñe EN DIRECTO el `<video>` del visor con un `filter:` de CSS. En web el
/// visor es un nodo del navegador metido en la página, y la capa de Flutter se
/// pinta por encima: un `ColorFiltered` de Dart no lo toca. Ver
/// `web/mediapipe_bridge.js` y `cssFiltroDe` en `core/filtros.dart`.
///
/// Nunca lanza: si alguien se quedó con una versión vieja del JS en caché, la
/// función no existe y lo peor que pasa es que el visor no se tiñe — la foto
/// disparada sale igual de bien, que es lo que cuenta.
void ponerFiltroVisorWeb(String css) {
  try {
    _moodiFiltroVisor(css.toJS);
  } catch (_) {}
}

@JS('moodiSeguirCara')
external void _moodiSeguirCara(JSBoolean activar);

@JS('moodiCaraViva')
external JSFloat64Array _moodiCaraViva();

@JS('moodiFpsCara')
external double _moodiFpsCara();

/// Enciende o apaga la búsqueda continua de cara sobre el `<video>` del visor.
/// Sólo hace falta con un filtro de realidad aumentada puesto: sin filtro no
/// hay nada que dibujar y tener el procesador buscando caras para nada calienta
/// el móvil y se come la batería.
void seguirCaraWeb(bool activar) {
  try {
    _moodiSeguirCara(activar.toJS);
  } catch (_) {}
}

/// La última cara vista sobre el visor, en píxeles del vídeo y ya
/// desespejada, o `null` si ahora mismo no hay ninguna. Ver el bloque de
/// "seguimiento en vivo" de `web/mediapipe_bridge.js` para qué es cada número:
/// es un array plano de 32 huecos a propósito, porque esto se lee una vez por
/// fotograma y cruzar el borde JS↔Dart con objetos cuesta más que la detección.
Float64List? caraVivaWeb() {
  try {
    final datos = _moodiCaraViva().toDart;
    return datos.isEmpty || datos[0] == 0 ? null : datos;
  } catch (_) {
    return null;
  }
}

/// Detecciones de cara por segundo desde que se encendió el seguimiento. Para
/// medir de verdad el coste del filtro en vez de decir "va fluido"; 0 si el JS
/// es viejo o el seguimiento está apagado.
double fpsCaraWeb() {
  try {
    return _moodiFpsCara();
  } catch (_) {
    return 0;
  }
}

@JS('moodiFotogramaCara')
external _FotogramaJS? _moodiFotogramaCara(JSNumber lado);

extension type _FotogramaJS._(JSObject _) implements JSObject {
  external String get datos;
  external double get x0;
  external double get y0;
  external double get corte;
}

/// Un cuadrado del visor centrado en la cara, en JPEG base64, con el recorte
/// que se hizo (en píxeles del vídeo). Es lo que hace que cada burbuja del
/// carrusel enseñe TU cara con ese filtro puesto en vez de un monigote: Dart no
/// puede leer los píxeles del `<video>` —es un nodo del navegador, no una
/// textura de Flutter— así que el recorte lo hace el JS y aquí sólo llegan los
/// bytes ya listos para decodificar.
///
/// `null` si no hay visor todavía. Nunca lanza.
({Uint8List bytes, double x0, double y0, double corte})? fotogramaCaraWeb(int lado) {
  try {
    final r = _moodiFotogramaCara(lado.toJS);
    if (r == null) return null;
    final coma = r.datos.indexOf(',');
    if (coma < 0) return null;
    return (
      bytes: base64Decode(r.datos.substring(coma + 1)),
      x0: r.x0,
      y0: r.y0,
      corte: r.corte,
    );
  } catch (_) {
    return null;
  }
}

// ── Grabar el vídeo desde el lienzo (web) ──────────────────────────────────

@JS('moodiEmpezarVideo')
external JSPromise<JSBoolean> _moodiEmpezarVideo(JSString css, JSString? filtroAr);

@JS('moodiPararVideo')
external JSPromise<_VideoJS?> _moodiPararVideo();

@JS('moodiRecetaFiltros')
external void _moodiRecetaFiltros(JSString json);

@JS('moodiFpsAdorno')
external double _moodiFpsAdorno();

extension type _VideoJS._(JSObject _) implements JSObject {
  external JSUint8Array get datos;
  external String get tipo;
  external bool get audio;
}

/// Empieza a grabar **desde un lienzo propio** en el que se pinta el vídeo con
/// el filtro de color puesto y el adorno de realidad aumentada encima, con la
/// pista del micrófono enganchada. Ver el bloque de grabación de
/// `web/mediapipe_bridge.js` para el porqué.
///
/// `filtroAr` es el nombre del filtro de realidad aumentada puesto (el `.name`
/// del `FiltroId`) o `null` si no hay ninguno: el adorno lo pinta el propio
/// lienzo, fotograma a fotograma, con la receta que se le mandó en
/// `ponerRecetaFiltrosWeb`.
///
/// Devuelve `false` si el navegador no puede (sin `captureStream`, sin
/// `MediaRecorder`, o el JS es viejo): quien llama debe entonces grabar por el
/// camino de siempre, el del paquete `camera`.
Future<bool> empezarVideoLienzoWeb(String css, String? filtroAr) async {
  try {
    return (await _moodiEmpezarVideo(css.toJS, filtroAr?.toJS).toDart).toDart;
  } catch (_) {
    return false;
  }
}

/// Para la grabación y devuelve el fichero. `audio` dice si de verdad entró el
/// micrófono, para poder avisar en vez de entregar un vídeo mudo sin más.
Future<({Uint8List bytes, String tipo, bool audio})?> pararVideoLienzoWeb() async {
  try {
    final r = await _moodiPararVideo().toDart;
    if (r == null) return null;
    return (bytes: r.datos.toDart, tipo: r.tipo, audio: r.audio);
  } catch (_) {
    return null;
  }
}

/// Le pasa al JS la RECETA de los adornos (ver `recetaFiltrosJson` en
/// `core/filtros.dart`): dónde va cada pieza, con qué ángulos está renderizada
/// y cómo se mueve. Se manda una vez, al abrir la cámara.
///
/// Antes el adorno del vídeo lo pintaba Flutter y se le pasaba al JS como PNG
/// en una data URL, uno por fotograma. Medido con `qa/video-filtro.mjs`, eso
/// daba **4,5 refrescos por segundo**: el adorno salía a saltos en el vídeo
/// grabado. El cuello de botella era generar el PNG y cruzarlo, no la
/// detección. Ahora el JS pinta el adorno él mismo en el lienzo de la
/// grabación, con estos números y con los PNG de las piezas que ya están en el
/// bundle — colocarlos y transformarlos, no volver a dibujarlos. Medido otra
/// vez: **9,4/s**, que es el ritmo al que va el lienzo entero en el servidor de
/// QA (sin GPU); el adorno cuesta 0,7 ms de los 17 ms del fotograma, o sea que
/// ya no manda él.
void ponerRecetaFiltrosWeb(String json) {
  try {
    _moodiRecetaFiltros(json.toJS);
  } catch (_) {}
}

/// Cuántas veces por segundo se ha refrescado el adorno dentro del lienzo de la
/// grabación. Para poder dar la cifra en vez de decir "va fluido"; 0 si no se
/// está grabando o el JS es viejo.
double fpsAdornoWeb() {
  try {
    return _moodiFpsAdorno();
  } catch (_) {
    return 0;
  }
}

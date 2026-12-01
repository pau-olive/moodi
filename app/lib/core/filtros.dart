import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/fotos.dart';
// En web, el puente de MediaPipe; fuera de web, el sustituto que no hace
// nada. Condicional y no directo: `filtros_web.dart` importa
// `dart:js_interop` y fuera del navegador NO COMPILA, así que importarlo a
// secas tumbaba la compilación de cualquier test que llegara hasta aquí.
// Ver `core/filtros_stub.dart`.
import 'filtros_stub.dart' if (dart.library.js_interop) 'filtros_web.dart' as web_ar;
import 'i18n.dart';
import 'tokens.dart';

/// Catálogo de filtros de la cámara propia (S70).
///
/// Dos familias, mezcladas a propósito en el mismo carrusel: los de
/// **imagen** son un tratamiento de color (matriz, viñeta, grano, halo) sobre
/// los píxeles y no necesitan saber dónde está la cara; los de **realidad
/// aumentada** sí — se apoyan en MediaPipe (web) o ML Kit (móvil) para saber
/// dónde está la cabeza y **hacia dónde mira**, y pegan encima una pieza de
/// verdad.
///
/// **Las piezas no las dibujamos nosotros.** Antes eran triángulos y bolitas
/// pintadas a mano sobre un `Canvas` y se veían de juguete. Ahora cada adorno
/// sale de un **modelo 3D libre de verdad** (Poly Pizza: CC0 y CC-BY),
/// renderizado aquí con three.js a tres vistas —girado a la izquierda, de
/// frente y a la derecha— con luces de estudio y materiales PBR. Procedencia,
/// autor y licencia de cada fichero en `assets/filtros/README.md`; el
/// generador es `tools/render3d.mjs` sobre `tools/modelos.json`.
///
/// **Y no se pegan planas.** MediaPipe devuelve la matriz de transformación de
/// la cabeza, de la que salen el giro (mirar a los lados) y el cabeceo (mirar
/// arriba/abajo); la inclinación se saca de la recta entre las dos sienes. Con
/// esos tres ángulos, cada pieza se coloca como un plano en un espacio 3D
/// centrado en el cráneo y se proyecta con perspectiva: la corona se escorza al
/// girar la cara y se ladea con la cabeza, en vez de quedarse de frente como
/// una pegatina. Es el mismo truco que usan los filtros "3D" de las apps
/// grandes — no son modelos, son planos bien orientados.
///
/// **Y reaccionan a tu cara.** MediaPipe devuelve, además de los puntos, 52
/// coeficientes de expresión (`faceBlendshapes`); el puente los resume en ocho
/// gestos —boca abierta, sonrisa, guiño de cada ojo, cejas, lengua, morros,
/// carrillos—, ya suavizados y con histéresis, y cada filtro reacciona al SUYO:
/// la lengua del perrito sale al abrir la boca, los corazones saltan con el
/// guiño de su ojo, la chistera se levanta con las cejas, la diadema de flores
/// se abre al sonreír. Uno distinto por filtro a propósito: es lo que hace que
/// apetezca probarlos todos.
///
/// Y **todos se mueven** además solos: nada se queda clavado. Cada pieza tiene su bucle
/// suelto de uno o dos segundos (la corona se mece, las orejas rebotan con
/// inercia, la aureola flota, los auriculares laten, las chispas parpadean),
/// además de la inercia que le da el propio movimiento de la cabeza. Un adorno
/// quieto sobre una cara que se mueve se lee como una pegatina, que es
/// exactamente la queja que había.
///
/// El catálogo es **corto a propósito**: adornos que se ven bien, en vez de
/// doce mediocres.
///
/// **Y no todo sale de un banco.** El perrito y los cascos están modelados a
/// medida en `tools/piezas3d.mjs` (geometría de verdad: cápsulas deformadas
/// vértice a vértice, toros, cilindros) y pasan por el mismo renderizador. Del
/// perrito no hay modelo libre decente —los de cabeza de perro vienen enteros y
/// recortar el hocico canta—, y de los cascos había uno pero se veía de juguete
/// y era chato, que es lo que hacía que de perfil una cazoleta cruzara la cara.
///
/// **La colocación es una receta de datos** (`_recetas`), no un `switch` con
/// llamadas a mano: los mismos números los interpreta Dart para el visor, la
/// foto y las burbujas, y el JS del puente para el adorno del vídeo grabado.
/// Ver el bloque "Colocación de cada filtro".
enum FiltroId {
  normal,
  byn,
  altoContraste,
  vintage,
  sepia,
  calido,
  frio,
  saturado,
  vinieta,
  comic,
  neon,
  sueno,
  orejas,
  corazones,
  gafas,
  flores,
  corona,
  aureola,
  sombrero,
  auriculares,
  perro,
}

/// Filtros de COLOR/ESTILO, los que se cambian **deslizando el dedo sobre el
/// visor**. `normal` va el primero: es "sin efecto", no un filtro más.
///
/// Los tres últimos (`comic`, `neon`, `sueno`) no son un tono, son un
/// tratamiento entero: color fuerte + viñeta + grano o halo. Cambian el aspecto
/// de la foto de arriba abajo.
const kFiltrosColor = [
  FiltroId.normal,
  FiltroId.byn,
  FiltroId.altoContraste,
  FiltroId.vintage,
  FiltroId.sepia,
  FiltroId.calido,
  FiltroId.frio,
  FiltroId.saturado,
  FiltroId.vinieta,
  FiltroId.comic,
  FiltroId.neon,
  FiltroId.sueno,
];

/// Filtros de REALIDAD AUMENTADA, los de las burbujas de abajo. `normal`
/// vuelve a ir el primero, y aquí significa "sin nada en la cara".
const kFiltrosAr = [
  FiltroId.normal,
  FiltroId.corona,
  FiltroId.orejas,
  FiltroId.perro,
  FiltroId.corazones,
  FiltroId.gafas,
  FiltroId.flores,
  FiltroId.aureola,
  FiltroId.sombrero,
  FiltroId.auriculares,
];

// ── Qué filtros se llevan puestos ──────────────────────────────────────────
// El carrusel no tiene por qué enseñarlos TODOS: en la galería (la burbuja de
// "más", al final de la fila) se encienden y se apagan uno a uno, y lo que se
// apague desaparece de la fila. Un carrusel de doce burbujas por el que hay que
// pasar de una en una es peor que uno de cuatro con las que de verdad usas.
//
// Se guarda en el aparato (`SharedPreferences`, misma clave `moodi_` que el
// resto de las preferencias) para que la elección sobreviva a cerrar la app.

const _clavePrefs = 'moodi_filtros_ar_apagados';
final Set<FiltroId> _apagados = <FiltroId>{};

/// Los filtros AR que salen en el carrusel. `normal` **nunca** se puede apagar:
/// es la salida, el "quítamelo todo".
List<FiltroId> get filtrosArVisibles => [
  for (final f in kFiltrosAr)
    if (f == FiltroId.normal || !_apagados.contains(f)) f,
];

bool filtroArEncendido(FiltroId f) => f == FiltroId.normal || !_apagados.contains(f);

/// Enciende o apaga un filtro y lo deja guardado. No devuelve nada porque
/// quien lo llama ya sabe el estado nuevo: lo que hace falta es que la fila se
/// reconstruya, y de eso se encarga su `setState`.
Future<void> ponerFiltroAr(FiltroId f, bool encendido) async {
  if (f == FiltroId.normal) return;
  encendido ? _apagados.remove(f) : _apagados.add(f);
  try {
    final p = await SharedPreferences.getInstance();
    await p.setStringList(_clavePrefs, [for (final x in _apagados) x.name]);
  } catch (e) {
    // Sin disco se queda en memoria: peor es no dejar apagarlo.
    debugPrint('moodi: no se pudo guardar los filtros apagados: $e');
  }
}

/// Lee del aparato qué filtros estaban apagados. La llama la cámara al abrirse.
Future<void> cargarFiltrosArApagados() async {
  try {
    final p = await SharedPreferences.getInstance();
    final guardados = p.getStringList(_clavePrefs) ?? const [];
    _apagados
      ..clear()
      ..addAll([
        for (final n in guardados)
          FiltroId.values.firstWhere((f) => f.name == n, orElse: () => FiltroId.normal),
      ].where((f) => f != FiltroId.normal));
  } catch (e) {
    debugPrint('moodi: no se pudieron leer los filtros apagados: $e');
  }
}

/// La despensa: adornos que YA están renderizados y con licencia comprobada
/// (`tools/render-3d/`, ver `tools/modelos.json`) pero que **no viajan dentro
/// de la app** para no engordar el bundle con piezas que no todo el mundo va a
/// usar. La galería los enseña apagados, con el aviso de que se bajan del
/// servidor.
///
/// El día que haya servidor de filtros, esto es lo que se le pide: la app se
/// baja `<pieza>-izq/frente/der.png` de `/filtros/`, los mete en el mismo
/// `_cachePiezas` que los de dentro y a partir de ahí no hay ninguna
/// diferencia — el resto del código no sabe de dónde salió el PNG.
class FiltroDelServidor {
  const FiltroDelServidor(this.pieza, this.titulo, this.autor, this.licencia);
  final String pieza;
  final String titulo;
  final String autor;
  final String licencia;
}

const kFiltrosDelServidor = <FiltroDelServidor>[
  FiltroDelServidor('orejas-gato', 'Orejas de gato', 'Poly by Google', 'CC-BY 3.0'),
  FiltroDelServidor('cuerno', 'Cuernos', 'Poly by Google', 'CC-BY 3.0'),
  FiltroDelServidor('gafas-fiesta', 'Gafas de fiesta', 'iPoly3D', 'CC0'),
  FiltroDelServidor('corona-quaternius', 'Corona de rey', 'Quaternius', 'CC0 1.0'),
];

/// Nombre del filtro en el idioma de quien mira. Va aparte del catálogo (que
/// es `const`, y `AppLocalizations` no lo es) — mismo patrón que
/// `mood.etiqueta(t)` en `core/mood.dart`.
String nombreFiltro(AppLocalizations t, FiltroId id) => switch (id) {
  FiltroId.normal => t.filterNormal,
  FiltroId.byn => t.filterByn,
  FiltroId.altoContraste => t.filterContraste,
  FiltroId.vintage => t.filterVintage,
  FiltroId.sepia => t.filterSepia,
  FiltroId.calido => t.filterCalido,
  FiltroId.frio => t.filterFrio,
  FiltroId.saturado => t.filterSaturado,
  FiltroId.vinieta => t.filterVinieta,
  FiltroId.comic => t.filterComic,
  FiltroId.neon => t.filterNeon,
  FiltroId.sueno => t.filterSueno,
  FiltroId.orejas => t.filterOrejas,
  FiltroId.corazones => t.filterCorazones,
  FiltroId.gafas => t.filterGafas,
  FiltroId.flores => t.filterFlores,
  FiltroId.corona => t.filterCorona,
  FiltroId.aureola => t.filterAureola,
  FiltroId.sombrero => t.filterSombrero,
  FiltroId.auriculares => t.filterAuriculares,
  FiltroId.perro => t.filterPerro,
};

// ── Piezas (renders de modelos 3D libres) ──────────────────────────────────
// Modelos de Poly Pizza (CC0 y CC-BY), renderizados con `tools/render3d.mjs`.
// Autor y licencia de cada uno en `assets/filtros/README.md`.

/// Las piezas que tienen TRES vistas renderizadas del mismo modelo 3D
/// (girado a la izquierda, de frente y a la derecha). No hace falta un motor 3D
/// en el móvil para que un filtro parezca tridimensional: basta con tener el
/// objeto fotografiado desde tres ángulos y elegir la vista según hacia dónde
/// mire la cabeza, que ya lo sabemos por MediaPipe. Es lo que hacen muchos
/// filtros que parecen 3D.
const _piezas3D = <String>[
  'corona',
  'gafas',
  'orejas-conejo',
  'aureola',
  'sombrero',
  'auriculares',
  'perro-orejas',
  'perro-nariz',
  'perro-lengua',
];

/// Las que son una sola imagen (adornos sueltos que no tienen "delante" ni
/// "detrás": un corazón o una flor se ven igual desde cualquier lado).
const _piezasPlanas = <String>['corazon', 'brillos', 'flor-cerezo', 'flor-margarita', 'flor-roseton'];

/// Qué vistas tiene renderizada cada pieza y a cuántos GRADOS se renderizó
/// cada una: `{'corona': {'izq': -32, 'frente': 0, 'der': 32}}`.
///
/// No está escrito a mano aquí: lo genera `tools/render3d.mjs` en
/// `assets/filtros/vistas.json` a partir de `tools/modelos.json`, que es donde
/// se decide con qué ángulos se renderiza. Tenerlo escrito en los dos sitios
/// era pedir que un día no coincidieran y el adorno girase de más.
///
/// Y por eso el número de vistas es **por pieza**: los cascos llevan cinco
/// (±62° además de ±32° y de frente) porque son lo que peor aguanta el perfil,
/// y el resto se apaña con tres.
Map<String, Map<String, double>> _vistasPieza = const {};

/// Lo que se usa mientras no haya manifiesto (o si no se pudo leer): las tres
/// vistas de siempre.
const _vistasPorDefecto = <String, double>{'izq': -32, 'frente': 0, 'der': 32};

Map<String, double> _vistasDe(String pieza) => _vistasPieza[pieza] ?? _vistasPorDefecto;

List<String> get _piezas => [
  for (final n in _piezas3D)
    for (final v in _vistasDe(n).keys) '$n-$v',
  ..._piezasPlanas,
];

final Map<String, ui.Image> _cachePiezas = {};
Future<void>? _cargando;

/// Deja los PNG de los adornos decodificados en memoria. Hay que llamarla
/// **antes** de pintar: el overlay se dibuja dentro de un `CustomPainter`, que
/// es síncrono y no puede esperar a que se decodifique nada. Mientras no estén,
/// los filtros de realidad aumentada simplemente no pintan (nunca revientan).
///
/// Son nueve PNG de 512 px de lado como mucho; se decodifican una vez por
/// sesión de cámara y se quedan.
Future<void> precargarPiezasFiltros() {
  return _cargando ??= Future(() async {
    // Primero el manifiesto: dice cuántas vistas tiene cada pieza, así que sin
    // él no se sabe siquiera qué ficheros hay que cargar.
    try {
      final crudo = jsonDecode(await rootBundle.loadString('assets/filtros/vistas.json'));
      _vistasPieza = {
        for (final e in (crudo as Map<String, dynamic>).entries)
          e.key: {
            for (final v in (e.value as Map<String, dynamic>).entries)
              v.key: (v.value as num).toDouble(),
          },
      };
    } catch (e) {
      debugPrint('moodi: sin manifiesto de vistas, se usan las tres de siempre: $e');
    }
    for (final nombre in _piezas) {
      if (_cachePiezas.containsKey(nombre)) continue;
      try {
        final datos = await rootBundle.load('assets/filtros/$nombre.png');
        final codec = await ui.instantiateImageCodec(datos.buffer.asUint8List());
        _cachePiezas[nombre] = (await codec.getNextFrame()).image;
      } catch (e) {
        debugPrint('moodi: no se pudo cargar la pieza $nombre: $e');
      }
    }
  });
}

/// ¿Están ya las piezas en memoria? Lo mira la cámara para repintar las
/// burbujas en cuanto acaba la precarga.
bool get piezasListas => _cachePiezas.length == _piezas.length;

ui.Image? _pieza(String nombre) => _cachePiezas[nombre];

/// La vista del modelo 3D que toca para este giro de cabeza, y cuánto giro se
/// queda ya "gastado" dentro de esa imagen. Devolver el gasto es lo que hace
/// que el cambio de una vista a otra no dé un salto: el resto del giro se
/// sigue aplicando con la perspectiva de siempre.
///
/// Se elige la vista **más cercana** al giro de la cabeza, sea cual sea el
/// número de vistas que tenga la pieza: con tres el corte cae en 16° y con
/// cinco en 16° y 47°, sin tener que tocar nada aquí.
///
/// **El signo, y cómo se comprueba de verdad.** Estuvo AL REVÉS mucho tiempo y
/// la pareja `girada-a`/`girada-b` del banco —la misma foto y su espejo— no lo
/// cazaba: al ser simétrica, cambiar el signo global la deja igual de bien (o
/// igual de mal). Lo que sí lo caza es medir. Sobre `023.jpg`, MediaPipe da
/// `giro = -0,50` y la punta de la nariz cae 133 px a la DERECHA del punto
/// medio de las sienes: o sea, en los píxeles de la imagen, **giro negativo =
/// la cara mira a la derecha**. El puente le da la vuelta si el visor está
/// espejado (`web/mediapipe_bridge.js`), así que lo que llega aquí, ya en
/// coordenadas de lo que se ve, cumple `giro > 0` = **la cara mira a la
/// izquierda de la pantalla**, y de ahí `_signoGiro = +1`.
///
/// Con el signo cambiado sólo se notaba en las piezas que van muy por delante
/// de la cara (`z` grande): la nariz del perro aterrizaba en el carrillo del
/// lado contrario y la cazoleta CERCANA de los cascos se pintaba en el lado de
/// allá, o sea cruzando la cara — que era justo la queja.
({ui.Image? img, double gastado}) _pieza3D(String base, double giro) {
  String mejor = 'frente';
  var gastado = 0.0, dist = double.infinity;
  _vistasDe(base).forEach((sufijo, grados) {
    final rad = grados * math.pi / 180;
    final d = (rad - giro).abs();
    if (d < dist) {
      dist = d;
      mejor = sufijo;
      gastado = rad;
    }
  });
  return (img: _pieza('$base-$mejor'), gastado: gastado);
}

/// El `ColorFilter` de los filtros de imagen — es lo que se le pone también,
/// EN VIVO, al `CameraPreview` con un `ColorFiltered`: lo que se ve en el
/// visor es exactamente el color-matrix que luego se hornea en la foto.
/// `null` = sin matriz (el original y los de realidad aumentada, que no tocan
/// el color).
ColorFilter? matrizDe(FiltroId id) {
  final m = _matriz(id);
  return m == null ? null : ColorFilter.matrix(m);
}

List<double>? _matriz(FiltroId id) {
  switch (id) {
    case FiltroId.byn:
      return const [
        0.2126, 0.7152, 0.0722, 0, 0, //
        0.2126, 0.7152, 0.0722, 0, 0,
        0.2126, 0.7152, 0.0722, 0, 0,
        0, 0, 0, 1, 0,
      ];
    case FiltroId.altoContraste:
      return _contraste(1.45);
    case FiltroId.sepia:
      return const [
        0.393, 0.769, 0.189, 0, 0, //
        0.349, 0.686, 0.168, 0, 0,
        0.272, 0.534, 0.131, 0, 0,
        0, 0, 0, 1, 0,
      ];
    case FiltroId.vintage:
      // Sepia suave + un poco menos de saturación: el aire "foto de carrete"
      // sin llegar al monocromo del sepia puro.
      return const [
        0.6, 0.35, 0.12, 0, 12, //
        0.28, 0.62, 0.12, 0, 6,
        0.22, 0.28, 0.42, 0, -6,
        0, 0, 0, 1, 0,
      ];
    case FiltroId.calido:
      return const [
        1.14, 0, 0, 0, 6, //
        0, 1.04, 0, 0, 0,
        0, 0, 0.82, 0, 0,
        0, 0, 0, 1, 0,
      ];
    case FiltroId.frio:
      return const [
        0.88, 0, 0, 0, 0, //
        0, 1.0, 0, 0, 0,
        0, 0, 1.18, 0, 6,
        0, 0, 0, 1, 0,
      ];
    case FiltroId.saturado:
      return _saturacion(1.65);
    case FiltroId.vinieta:
      // El oscurecido de bordes lo pinta `_extras` aparte (necesita el tamaño
      // del lienzo); aquí sólo va el empujón de saturación que le da cuerpo al
      // centro.
      return _saturacion(1.2);
    case FiltroId.comic:
      // Contraste y color muy subidos: los medios tonos se van a los extremos
      // y la piel queda plana, como una viñeta impresa. El contorno lo aporta
      // el propio contraste, no hay detección de bordes.
      return const [
        1.75, 0.28, -0.18, 0, -62, //
        -0.12, 1.85, -0.20, 0, -62,
        -0.10, 0.20, 1.75, 0, -62,
        0, 0, 0, 1, 0,
      ];
    case FiltroId.neon:
      // Duotono violeta/cian: la luminancia se reparte entre magenta y azul y
      // se le suma un halo (ver `_extras`), que es lo que hace el efecto de
      // luz de neón.
      return const [
        1.15, 0.35, 0.55, 0, -22, //
        0.10, 0.55, 0.75, 0, -34,
        0.55, 0.35, 1.35, 0, 6,
        0, 0, 0, 1, 0,
      ];
    case FiltroId.sueno:
      // Pastel: contraste bajo, negros levantados y un empujón rosa. Con el
      // halo suave y el grano de `_extras` queda el aire de foto soñada.
      return const [
        0.90, 0.08, 0.06, 0, 26, //
        0.05, 0.88, 0.06, 0, 20,
        0.06, 0.06, 0.94, 0, 32,
        0, 0, 0, 1, 0,
      ];
    case FiltroId.normal:
    case FiltroId.orejas:
    case FiltroId.corazones:
    case FiltroId.gafas:
    case FiltroId.flores:
    case FiltroId.corona:
    case FiltroId.aureola:
    case FiltroId.sombrero:
    case FiltroId.auriculares:
    case FiltroId.perro:
      return null;
  }
}

List<double> _contraste(double c) {
  final o = 128 * (1 - c);
  return [c, 0, 0, 0, o, 0, c, 0, 0, o, 0, 0, c, 0, o, 0, 0, 0, 1, 0];
}

/// Matriz de saturación que conserva la luminancia (Rec. 709), para que subir
/// el color no cambie el brillo percibido.
List<double> _saturacion(double s) {
  const lr = 0.2126, lg = 0.7152, lb = 0.0722;
  final ir = lr * (1 - s), ig = lg * (1 - s), ib = lb * (1 - s);
  return [
    ir + s, ig, ib, 0, 0, //
    ir, ig + s, ib, 0, 0,
    ir, ig, ib + s, 0, 0,
    0, 0, 0, 1, 0,
  ];
}

bool esAr(FiltroId id) => id != FiltroId.normal && kFiltrosAr.contains(id);

/// Hornea en los píxeles de la foto el filtro de color Y el de realidad
/// aumentada —se combinan: blanco y negro CON corona es una combinación
/// legítima— y devuelve una nueva `FotoElegida` en PNG. Si no hay nada que
/// hacer se devuelve la misma foto tal cual, sin recodificar: no tiene sentido
/// perder calidad por nada.
///
/// `rutaArchivo` es el camino en disco de la foto recién disparada — lo pide
/// ML Kit para los de realidad aumentada en Android/iOS. En web no hay
/// fichero (un `XFile` de la cámara no tiene camino en disco) y se detecta
/// la cara con MediaPipe Face Landmarker directamente sobre los bytes de la
/// foto (ver `filtros_web.dart`). Si ninguno de los dos encuentra cara, se
/// avisa por el `VoidCallback` `sinDeteccion` y la foto sale sin el overlay
/// (pero SÍ con el filtro de color, que no depende de que haya cara).
Future<FotoElegida> aplicarFiltros(
  FotoElegida foto, {
  required FiltroId color,
  required FiltroId ar,
  String? rutaArchivo,
  VoidCallback? sinDeteccion,
}) async {
  final hayAr = esAr(ar);
  if (color == FiltroId.normal && !hayAr) return foto;

  var caras = const <_Cara>[];
  if (hayAr) {
    await precargarPiezasFiltros();
    caras = kIsWeb ? await _detectarCarasWeb(foto.bytes) : await _detectarCarasMlKit(rutaArchivo);
    if (caras.isEmpty) sinDeteccion?.call();
  }
  // Sin color y sin cara no queda nada que dibujar: mejor devolver el original
  // que recodificarlo a PNG para dejarlo igual.
  if (color == FiltroId.normal && caras.isEmpty) return foto;

  final img = await _decodificar(foto.bytes);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final w = img.width.toDouble(), h = img.height.toDouble();
  canvas.drawImage(img, Offset.zero, Paint()..colorFilter = matrizDe(color));
  _extras(canvas, img, color, w, h);
  // El overlay va DESPUÉS del tratamiento de color y sin filtrar: la corona es
  // dorada también en una foto en blanco y negro, como en las apps grandes.
  for (final cara in caras) {
    _dibujarOverlay(canvas, ar, cara, 0);
  }
  final salida = await _cerrar(recorder, img.width, img.height);
  return FotoElegida(bytes: salida, contentType: 'image/png');
}

/// Lo que un filtro de estilo hace **además** del color-matrix y que necesita
/// saber el tamaño del lienzo: viñeta, halo (los píxeles claros desenfocados y
/// sumados encima, que es lo que da el brillo de neón o el aire de sueño) y
/// grano.
void _extras(Canvas canvas, ui.Image img, FiltroId id, double w, double h) {
  switch (id) {
    case FiltroId.vinieta:
      _pintarVinieta(canvas, w, h, 0.45, 0.72);
    case FiltroId.comic:
      _pintarVinieta(canvas, w, h, 0.40, 0.68);
      _pintarGrano(canvas, w, h, 0.05);
    case FiltroId.neon:
      _pintarHalo(canvas, img, w, 0.028, 0.55, matrizDe(id));
      _pintarVinieta(canvas, w, h, 0.30, 0.62);
    case FiltroId.sueno:
      _pintarHalo(canvas, img, w, 0.045, 0.42, matrizDe(id));
      _pintarGrano(canvas, w, h, 0.07);
    default:
      break;
  }
}

/// Degradado radial oscuro por encima de la foto, en `multiply`: el centro se
/// queda igual y las esquinas se comen hacia negro.
void _pintarVinieta(Canvas canvas, double w, double h, double desde, double hasta) {
  final centro = Offset(w / 2, h / 2);
  final radio = math.sqrt(w * w + h * h) / 2;
  final paint = Paint()
    ..blendMode = BlendMode.multiply
    ..shader = ui.Gradient.radial(centro, radio, const [
      Color(0xFFFFFFFF),
      Color(0xFFFFFFFF),
      Color(0xFF1A1A1A),
    ], [desde, hasta, 1.0]);
  canvas.drawRect(Rect.fromLTWH(0, 0, w, h), paint);
}

/// La foto otra vez, desenfocada y sumada en `screen`: las zonas claras se
/// desbordan sobre las oscuras. Es el brillo del neón y el velo del filtro
/// "sueño" — el mismo truco de siempre, un *bloom* pobre pero convincente.
void _pintarHalo(
  Canvas canvas,
  ui.Image img,
  double w,
  double sigmaRel,
  double fuerza,
  ColorFilter? color, {
  Rect? origen,
  Rect? destino,
}) {
  final src = origen ?? Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble());
  final dst = destino ?? Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble());
  canvas.saveLayer(null, Paint()..blendMode = BlendMode.screen);
  canvas.drawImageRect(
    img,
    src,
    dst,
    Paint()
      ..colorFilter = color
      ..imageFilter = ui.ImageFilter.blur(sigmaX: w * sigmaRel, sigmaY: w * sigmaRel)
      ..color = Colors.white.withValues(alpha: fuerza),
  );
  canvas.restore();
}

/// Grano de película: puntos sueltos, claros y oscuros, con semilla fija para
/// que la misma foto salga siempre igual. No es ruido por píxel (eso sería
/// carísimo); son ~1 punto cada 40 px², que a tamaño de pantalla se lee igual.
void _pintarGrano(Canvas canvas, double w, double h, double fuerza) {
  final azar = math.Random(7);
  final cuantos = (w * h / 40).clamp(0, 120000).toInt();
  final claros = <Offset>[];
  final oscuros = <Offset>[];
  for (var i = 0; i < cuantos; i++) {
    final p = Offset(azar.nextDouble() * w, azar.nextDouble() * h);
    (azar.nextBool() ? claros : oscuros).add(p);
  }
  final grosor = math.max(1.0, w / 700);
  canvas.drawPoints(
    ui.PointMode.points,
    claros,
    Paint()
      ..color = Colors.white.withValues(alpha: fuerza)
      ..strokeWidth = grosor
      ..strokeCap = StrokeCap.round,
  );
  canvas.drawPoints(
    ui.PointMode.points,
    oscuros,
    Paint()
      ..color = Colors.black.withValues(alpha: fuerza)
      ..strokeWidth = grosor
      ..strokeCap = StrokeCap.round,
  );
}

// Detección de cara. Los dos caminos (ML Kit en Android/iOS, MediaPipe en web)
// convergen en `_Cara`, así que la colocación de las piezas no sabe ni le
// importa de qué plataforma vino la detección.

/// Android/iOS: ML Kit necesita el fichero en disco. Sin ruta (no debería
/// pasar fuera de web, pero por si acaso) se trata como "sin cara".
Future<List<_Cara>> _detectarCarasMlKit(String? ruta) async {
  if (ruta == null) return const [];
  final detector = FaceDetector(
    options: FaceDetectorOptions(enableLandmarks: true, performanceMode: FaceDetectorMode.accurate),
  );
  List<Face> caras;
  try {
    caras = await detector.processImage(InputImage.fromFilePath(ruta));
  } catch (e) {
    debugPrint('ML Kit no pudo procesar la foto: $e');
    caras = const [];
  } finally {
    await detector.close();
  }
  return caras.map(_deMlKit).toList();
}

/// Web: MediaPipe Face Landmarker sobre los bytes de la foto ya disparada
/// (ver `filtros_web.dart` y `web/mediapipe_bridge.js`). `numFaces: 1` en el
/// JS, así que como mucho sale una cara.
Future<List<_Cara>> _detectarCarasWeb(Uint8List bytes) async {
  try {
    // Con cuenta atrás: la primera detección tiene que bajar el runtime WASM
    // y cargar el modelo, y si algo de eso se atasca (red mala, caché rara) la
    // promesa no vuelve nunca y el disparador se queda girando para siempre.
    // Quedarse sin corona es un mal menor; quedarse sin foto, no.
    final r = await web_ar.detectarCaraWeb(bytes).timeout(const Duration(seconds: 20));
    if (r == null || r.caras.isEmpty) return const [];
    return [for (final cara in r.caras) _deMediaPipe(cara)];
  } catch (e) {
    debugPrint('MediaPipe no pudo procesar la foto: $e');
    return const [];
  }
}

Offset? _pt(Face f, FaceLandmarkType t) {
  final p = f.landmarks[t]?.position;
  return p == null ? null : Offset(p.x.toDouble(), p.y.toDouble());
}

/// Lo que necesita la colocación de las piezas, ya en el mismo formato venga la
/// detección de ML Kit (móvil) o de MediaPipe (web).
///
/// `giro` y `cabeceo` son la orientación de la cabeza en radianes: mirar a los
/// lados y mirar arriba/abajo. La inclinación (ladear hacia un hombro) NO está
/// aquí porque se calcula en `_poseDe` a partir de la recta entre las sienes —
/// en 2D es exacta y no hay que acordarse de deshacer ningún espejo.
class _Cara {
  const _Cara({
    this.ojoI,
    this.ojoD,
    this.nariz,
    this.bocaI,
    this.bocaD,
    this.bocaAbajo,
    this.frente,
    this.barbilla,
    this.sienI,
    this.sienD,
    this.giro = 0,
    this.cabeceo = 0,
    this.gestos = _sinGestos,
    required this.boundingBox,
  });

  final Offset? ojoI;
  final Offset? ojoD;
  final Offset? nariz;
  final Offset? bocaI;
  final Offset? bocaD;
  final Offset? bocaAbajo;
  final Offset? frente;
  final Offset? barbilla;
  final Offset? sienI;
  final Offset? sienD;
  final double giro;
  final double cabeceo;
  /// Los ocho GESTOS de la cara, cada uno de 0 a 1: boca abierta, sonrisa,
  /// guiño izquierdo, guiño derecho, cejas, lengua, morros y carrillos. Salen
  /// de los `faceBlendshapes` de MediaPipe (ver `GESTOS` en
  /// `web/mediapipe_bridge.js`), ya suavizados y con histéresis. Es lo que
  /// permite que un filtro REACCIONE a lo que haces con la cara.
  final List<double> gestos;
  final Rect boundingBox;
}

/// ML Kit sí da los tres ángulos de Euler de la cabeza, en grados
/// (`headEulerAngleY` = giro, `X` = cabeceo). Se pasan a radianes y con el
/// signo que espera `_pegar`; la inclinación (`Z`) se ignora porque se saca de
/// los ojos, que es más fiable.
_Cara _deMlKit(Face f) => _Cara(
  ojoI: _pt(f, FaceLandmarkType.leftEye),
  ojoD: _pt(f, FaceLandmarkType.rightEye),
  nariz: _pt(f, FaceLandmarkType.noseBase),
  bocaI: _pt(f, FaceLandmarkType.leftMouth),
  bocaD: _pt(f, FaceLandmarkType.rightMouth),
  bocaAbajo: _pt(f, FaceLandmarkType.bottomMouth),
  giro: (f.headEulerAngleY ?? 0) * math.pi / 180,
  cabeceo: (f.headEulerAngleX ?? 0) * math.pi / 180,
  // ML Kit no da blendshapes, pero sí sonrisa y ojos abiertos: es lo único de
  // los ocho gestos que se puede rellenar en móvil, y con eso el filtro ya
  // reacciona a lo más visible.
  gestos: [
    0,
    f.smilingProbability ?? 0,
    1 - (f.leftEyeOpenProbability ?? 1),
    1 - (f.rightEyeOpenProbability ?? 1),
    0, 0, 0, 0,
  ],
  boundingBox: f.boundingBox,
);

/// Los ocho gestos que publica el puente, en su orden. Si se toca aquí hay que
/// tocar `GESTOS` en `web/mediapipe_bridge.js`.
const _gestoBoca = 0,
    _gestoSonrisa = 1,
    _gestoGuinoI = 2,
    _gestoGuinoD = 3,
    _gestoCejas = 4,
    _gestoLengua = 5,
    _gestoMorros = 6,
    _gestoCarrillos = 7;

/// Cuántos gestos viajan por cara.
const kNumeroGestos = 8;

const _sinGestos = <double>[0, 0, 0, 0, 0, 0, 0, 0];

/// Índices del face mesh de 478 puntos de MediaPipe. Los mismos que usa
/// `web/mediapipe_bridge.js` para el seguimiento en vivo: si se tocan aquí hay
/// que tocarlos allí.
const _mpOjoI = 33,
    _mpOjoD = 263,
    _mpNariz = 1,
    _mpBocaI = 61,
    _mpBocaD = 291,
    _mpBocaAbajo = 17,
    _mpFrente = 10,
    _mpBarbilla = 152,
    _mpSienI = 234,
    _mpSienD = 454;

_Cara _deMediaPipe(web_ar.CaraWeb r) {
  Offset p(int i) => Offset(r.puntos[i].x, r.puntos[i].y);
  final xs = r.puntos.map((e) => e.x);
  final ys = r.puntos.map((e) => e.y);
  final caja = Rect.fromLTRB(xs.reduce(math.min), ys.reduce(math.min), xs.reduce(math.max), ys.reduce(math.max));
  return _Cara(
    ojoI: p(_mpOjoI),
    ojoD: p(_mpOjoD),
    nariz: p(_mpNariz),
    bocaI: p(_mpBocaI),
    bocaD: p(_mpBocaD),
    bocaAbajo: p(_mpBocaAbajo),
    frente: p(_mpFrente),
    barbilla: p(_mpBarbilla),
    sienI: p(_mpSienI),
    sienD: p(_mpSienD),
    giro: r.giro,
    cabeceo: r.cabeceo,
    gestos: r.gestos,
    boundingBox: caja,
  );
}

/// Pinta el overlay de realidad aumentada **EN VIVO** sobre el visor, con las
/// MISMAS piezas y la misma colocación que se hornean luego en la foto: aquí no
/// hay una segunda corona dibujada aparte que mantener al día, se llama al
/// mismo `_dibujarOverlay`. Lo que cambia es de dónde salen los datos de la
/// cara —del seguimiento continuo de `web/mediapipe_bridge.js` en vez de una
/// detección sobre la foto ya hecha— y que hay que llevar las coordenadas del
/// vídeo a las de la pantalla.
///
/// `cara` son los 32 números planos que deja el JS (ver `caraVivaWeb` en
/// `filtros_web.dart`), en píxeles del vídeo. `lienzo` es el tamaño en el que
/// se está pintando el visor. El visor se dibuja a CUBRIR, así que aquí se
/// repite exactamente esa cuenta —escala mayor de las dos y centrado— para que
/// la corona caiga sobre la cabeza y no a un palmo.
void pintarOverlayVivo(Canvas canvas, FiltroId id, List<double> caras, Size lienzo) {
  if (!esAr(id) || caras.length < kCabeceraCaras || caras[0] == 0) return;
  final vw = caras[1], vh = caras[2];
  if (vw <= 0 || vh <= 0 || lienzo.isEmpty) return;
  final escala = math.max(lienzo.width / vw, lienzo.height / vh);
  canvas.save();
  canvas.translate((lienzo.width - vw * escala) / 2, (lienzo.height - vh * escala) / 2);
  canvas.scale(escala);
  final t = _relojFiltros.elapsedMilliseconds / 1000;
  // TODAS las caras, no sólo la primera: en una foto de grupo el filtro va a
  // todo el mundo. `caras[0]` dice cuántas hay.
  for (var i = 0; i < caras[0].toInt(); i++) {
    _dibujarOverlay(canvas, id, _deVivo(caras, i), t);
  }
  canvas.restore();
}

/// Lo mismo, pero sobre una MINIATURA del carrusel: debajo se pinta un recorte
/// del vídeo en vivo, así que hay que llevar las coordenadas del vídeo a las
/// del cuadradito. `recorte` es el cuadrado (en píxeles del vídeo) que copió el
/// JS; `lado` es el lado de la miniatura en píxeles de pantalla.
///
/// Sólo la PRIMERA cara: la miniatura está recortada alrededor de ella y las
/// demás caen fuera del cuadrado.
void pintarOverlayMiniatura(Canvas canvas, FiltroId id, List<double> caras, Rect recorte, double lado) {
  if (!esAr(id) || caras.length < kCabeceraCaras || caras[0] == 0 || recorte.width <= 0) return;
  final escala = lado / recorte.width;
  canvas.save();
  canvas.scale(escala);
  canvas.translate(-recorte.left, -recorte.top);
  _dibujarOverlay(canvas, id, _deVivo(caras, 0), _relojFiltros.elapsedMilliseconds / 1000, inercia: false);
  canvas.restore();
}

/// El reloj de las animaciones. Uno solo para toda la app: las piezas laten y
/// se balancean en fase entre ellas, y así dos filtros seguidos no arrancan la
/// animación desde cero cada vez que se cambia de burbuja.
final Stopwatch _relojFiltros = Stopwatch()..start();

/// Cuántos números ocupa cada cara en el array plano que comparte el JS y
/// dónde empieza la primera. Si se tocan aquí hay que tocarlos también en
/// `web/mediapipe_bridge.js`.
const kNumerosPorCara = 34;
const kCabeceraCaras = 3;

/// El máximo de caras que publica el JS a la vez.
const kMaxCaras = 4;

_Cara _deVivo(List<double> c, int i) {
  final b = kCabeceraCaras + i * kNumerosPorCara;
  return _Cara(
    ojoI: Offset(c[b], c[b + 1]),
    ojoD: Offset(c[b + 2], c[b + 3]),
    nariz: Offset(c[b + 4], c[b + 5]),
    bocaI: Offset(c[b + 6], c[b + 7]),
    bocaD: Offset(c[b + 8], c[b + 9]),
    bocaAbajo: Offset(c[b + 10], c[b + 11]),
    boundingBox: Rect.fromLTRB(c[b + 12], c[b + 13], c[b + 14], c[b + 15]),
    frente: Offset(c[b + 16], c[b + 17]),
    barbilla: Offset(c[b + 18], c[b + 19]),
    sienI: Offset(c[b + 20], c[b + 21]),
    sienD: Offset(c[b + 22], c[b + 23]),
    giro: c[b + 24],
    cabeceo: c[b + 25],
    gestos: [for (var g = 0; g < kNumeroGestos; g++) c[b + 26 + g]],
  );
}

// ── La cabeza como un sólido ───────────────────────────────────────────────

/// Dónde está la cabeza y cómo está puesta, que es todo lo que necesita
/// `_pegar` para colocar una pieza.
///
/// `radio` es la media anchura de la cara (de sien a sien): **la unidad de
/// medida de todo lo demás**. Las posiciones de las piezas se dan en múltiplos
/// de `radio`, así que al acercarte o alejarte la corona crece y encoge sola,
/// sin ninguna cuenta aparte.
class _Pose {
  const _Pose({
    required this.centro,
    required this.radio,
    required this.giro,
    required this.cabeceo,
    required this.inclinacion,
    required this.gestos,
    this.nariz = const Offset(0, -0.95),
    this.boca = const Offset(0, -1.40),
  });

  final Offset centro;
  final double radio;
  final double giro;
  final double cabeceo;
  final double inclinacion;

  /// Los ocho gestos de la cara, 0..1 (ver `_Cara.gestos`). Es lo que hace que
  /// la lengua del perrito baje al abrir la boca o que los corazones salten al
  /// guiñar: la receta los pide por su índice.
  final List<double> gestos;

  /// Dónde caen la punta de la NARIZ y el borde de abajo de la BOCA en ESTA
  /// cara, en radios y en el sistema de la cabeza (x a su derecha, y hacia
  /// arriba, con el 0 en el centro del cráneo). Las piezas del perrito se
  /// cuelgan de aquí y no de una posición fija: una cara alargada tiene la
  /// nariz mucho más baja que una redonda, y con un número a ojo el hocico se
  /// le iba a la boca a media clase de gente.
  ///
  /// Se usan las DOS coordenadas, no sólo la altura. Colgarlas sólo de la
  /// altura y dejar que el giro de la cabeza las moviera de lado (que es lo que
  /// se probó primero) ponía el hocico en el carrillo en cuanto la cara se
  /// giraba un poco: el punto de la nariz que se ve en pantalla y el que sale
  /// de girar el centro del cráneo no son el mismo. Por eso estas piezas van
  /// además con poca `z` — pegadas al plano de la cara —, que es lo que hace
  /// que el residuo del giro sea despreciable.
  ///
  /// Los valores por defecto son los de una cara de frente, para cuando no hay
  /// landmark (ML Kit no siempre los da).
  final Offset nariz;
  final Offset boca;
}

/// Cuánto se escorzan las piezas: la "cámara" se pone a 4,2 radios de la
/// cabeza. Más cerca exagera la perspectiva y la corona parece un sombrero de
/// dibujos; más lejos y el 3D deja de notarse. Está calibrado a ojo con
/// `tools/calibrar-filtros.py`, que repite esta misma matriz en Python sobre un
/// fotograma real para poder afinar sin recompilar Flutter.
const _distanciaCamara = 4.2;

/// Signos con los que entran el giro y el cabeceo de MediaPipe en el espacio de
/// pantalla (x a la derecha, y hacia abajo, z hacia dentro). Están aquí sueltos
/// porque son justo lo que hay que darle la vuelta si un día cambia el
/// convenio del SDK, y así se toca en un sitio y no en seis.
const _signoGiro = 1.0;
const _signoCabeceo = -1.0;

/// Cuánto por encima de la recta de las sienes está el centro del cráneo, en
/// radios. Es el eje sobre el que orbitan los adornos al girar la cara.
const _centroSobreLasSienes = 0.18;

/// De esquina externa a esquina externa de los ojos hay ~0,72 de la anchura de
/// la cara: es el apaño cuando no hay sienes (ML Kit no las da).
const _anchoPorLosOjos = 1.38;

/// Por encima de este giro (~70°) el plano de la pieza se ve de canto y el
/// adorno se convierte en una raya: mejor no pintar nada.
const _topeGiro = 1.22;

_Pose? _poseDe(_Cara c) {
  Offset? a = c.sienI, b = c.sienD;
  var factorAncho = 1.0;
  if (a == null || b == null || (b - a).distance < 4) {
    // Sin sienes (ML Kit no las da) se tira de los ojos: de esquina externa a
    // esquina externa hay ~0,72 de la anchura de la cara.
    a = c.ojoI;
    b = c.ojoD;
    factorAncho = _anchoPorLosOjos;
  }
  if (a == null || b == null || (b - a).distance < 4) {
    // Ni ojos: queda la caja. Sin inclinación, pero mejor eso que nada.
    final caja = c.boundingBox;
    if (caja.width < 8) return null;
    return _Pose(
      centro: Offset(caja.center.dx, caja.top + caja.height * 0.34),
      radio: caja.width / 2,
      giro: c.giro * _signoGiro,
      cabeceo: c.cabeceo * _signoCabeceo,
      inclinacion: 0,
      gestos: c.gestos,
    );
  }
  // Que la recta apunte siempre hacia la derecha de la pantalla: así la
  // inclinación sale siempre en (-90°, 90°) y da igual cuál de los dos puntos
  // haya quedado a cada lado tras el espejo del visor.
  var v = b - a;
  if (v.dx < 0) v = -v;
  final inclinacion = math.atan2(v.dy, v.dx);
  final radio = v.distance * factorAncho / 2;
  final medio = Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2);
  // El centro del cráneo no está en la recta de las sienes, está un poco por
  // encima: ahí es donde tiene que estar el eje de giro para que la corona
  // orbite la cabeza al girar la cara en vez de deslizarse por delante.
  final arriba = Offset(math.sin(inclinacion), -math.cos(inclinacion));
  final centro = medio + arriba * (radio * _centroSobreLasSienes);
  // Altura de la nariz y de la boca, medidas sobre ESTA cara: se proyecta el
  // punto sobre la vertical de la cabeza (la recta perpendicular a las sienes)
  // y se pasa a radios. Sale bien esté la cabeza ladeada o no.
  final derecha = Offset(math.cos(inclinacion), math.sin(inclinacion));
  Offset donde(Offset? p, Offset siNoHay) {
    if (p == null) return siNoHay;
    final d = p - centro;
    return Offset(
      (d.dx * derecha.dx + d.dy * derecha.dy) / radio,
      (d.dx * arriba.dx + d.dy * arriba.dy) / radio,
    );
  }

  return _Pose(
    centro: centro,
    radio: radio,
    giro: c.giro * _signoGiro,
    cabeceo: c.cabeceo * _signoCabeceo,
    inclinacion: inclinacion,
    gestos: c.gestos,
    nariz: donde(c.nariz, const Offset(0, -0.95)),
    boca: donde(c.bocaAbajo, const Offset(0, -1.40)),
  );
}

/// Pega una pieza como un plano en el espacio de la cabeza y lo proyecta con
/// perspectiva.
///
/// - `x`, `y`, `z` son la posición en múltiplos de `pose.radio`, con el origen
///   en el centro del cráneo: **x** a la derecha de la cabeza, **y** hacia
///   arriba, **z** hacia delante (hacia la cara).
/// - `ancho` es el ancho de la pieza, también en múltiplos de `radio`.
/// - `ancla` dice qué punto del PNG cae en esa posición (0,0 = arriba a la
///   izquierda; 0.5,1 = abajo en el centro, que es lo que quiere una corona
///   para apoyarse).
///
/// La matriz sale `Traslación · Perspectiva · Rotaciones de la cabeza ·
/// Posición local · Rotaciones propias · Escala`. La perspectiva va **antes**
/// de la traslación al centro a propósito: si fuera al revés, el propio centro
/// de la cabeza se movería al cambiar la profundidad.
void _pegar(
  Canvas canvas,
  ui.Image? img,
  _Pose pose, {
  required double x,
  required double y,
  required double z,
  required double ancho,
  Offset ancla = const Offset(0.5, 0.5),
  double giroPropio = 0,
  double inclinaPropia = 0,
  double opacidad = 1,
  double sombra = 0,
  double sombraAbajo = 0.05,
  double giroGastado = 0,
}) {
  if (img == null || img.width == 0) return;
  final escala = ancho * pose.radio / img.width;
  final esquina = Offset(-img.width * ancla.dx, -img.height * ancla.dy);

  Matrix4 matriz(double dy, double dz, double extra) {
    final d = pose.radio * _distanciaCamara;
    final m = Matrix4.identity()
      ..translateByDouble(pose.centro.dx, pose.centro.dy, 0, 1)
      ..multiply(Matrix4.identity()..setEntry(3, 2, 1 / d))
      ..rotateZ(pose.inclinacion)
      ..rotateX(pose.cabeceo)
      // El giro que ya lleva dentro la vista renderizada NO se vuelve a
      // aplicar aquí: si no, el adorno giraría el doble que la cabeza.
      ..rotateY(pose.giro - giroGastado)
      ..translateByDouble(x * pose.radio, -(y + dy) * pose.radio, -(z + dz) * pose.radio, 1)
      ..rotateZ(giroPropio)
      ..rotateX(inclinaPropia);
    final e = escala * extra;
    return m..scaleByDouble(e, e, e, 1);
  }

  // Sombra de contacto: la MISMA silueta, en negro, difuminada, un poco más
  // abajo y un pelín detrás. Es lo que hace que el adorno se apoye en la
  // cabeza en vez de parecer una pegatina flotando por encima — sin esto,
  // por bien orientado que esté, se ve pegado.
  if (sombra > 0) {
    canvas.save();
    canvas.transform(matriz(-sombraAbajo, -0.05, 0.97).storage);
    canvas.drawImage(
      img,
      esquina,
      Paint()
        // `srcIn` con un negro ya semitransparente: se queda el alfa de la
        // pieza, se tira su color y sale con la opacidad que toca. La opacidad
        // va AQUÍ y no en `paint.color` porque con un `colorFilter` puesto el
        // alfa del color no siempre llega a modular el dibujo.
        ..colorFilter = ColorFilter.mode(
          Color.fromARGB((sombra * 255).round(), 0, 0, 0),
          BlendMode.srcIn,
        )
        // `decal` y NO el `clamp` de serie: al difuminar, `clamp` repite el
        // borde del rectángulo de la imagen y la sombra sale como una banda
        // gris con esquinas rectas cruzando la frente, en vez de la silueta
        // del adorno. Se vio tal cual en la primera prueba con la corona.
        ..imageFilter = ui.ImageFilter.blur(
          sigmaX: img.width * 0.06,
          sigmaY: img.width * 0.06,
          tileMode: TileMode.decal,
        ),
    );
    canvas.restore();
  }

  canvas.save();
  canvas.transform(matriz(0, 0, 1).storage);
  canvas.drawImage(
    img,
    esquina,
    Paint()
      ..filterQuality = FilterQuality.medium
      ..color = Colors.white.withValues(alpha: opacidad),
  );
  canvas.restore();
}

// ── Inercia ────────────────────────────────────────────────────────────────
// Las orejas y la corona no van clavadas a la cabeza: se quedan un pelín atrás
// y rebotan al parar, como si pesaran. Es un muelle amortiguado alimentado por
// cuánto ha cambiado la inclinación de la cabeza entre fotograma y fotograma.
//
// El estado vive aquí, a nivel de módulo, y no en el `CustomPainter`, porque el
// painter se reconstruye entero en cada repintado y perdería el rebote. Sólo
// hay una cámara viva a la vez, así que un único muelle basta.

/// Rigidez y amortiguación elegidas para un rebote corto (se apaga en ~0,4 s) y
/// nada de oscilación tonta. Están sueltas porque viajan al JS del puente: el
/// adorno del vídeo se dibuja allí y tiene que rebotar igual que aquí.
const _muelleRigidez = 190.0;
const _muelleAmortigua = 17.0;
const _muelleEmpuje = 26.0;
const _muelleTope = 0.35;

class _Muelle {
  double valor = 0;
  double velocidad = 0;

  /// `dt` en segundos, `empuje` en radianes.
  void paso(double dt, double empuje) {
    velocidad += empuje * _muelleEmpuje - valor * _muelleRigidez * dt - velocidad * _muelleAmortigua * dt;
    valor += velocidad * dt;
    valor = valor.clamp(-_muelleTope, _muelleTope);
  }
}

final _muelle = _Muelle();
double _ultimaInclinacion = 0;
double _ultimoInstante = 0;

/// Actualiza el muelle con la pose de este fotograma y devuelve el ángulo de
/// rebote (radianes) que hay que sumarle a lo que cuelga de la cabeza.
double _rebote(_Pose pose, double t) {
  final dt = (t - _ultimoInstante).clamp(0.0, 0.1);
  _ultimoInstante = t;
  if (dt <= 0) return _muelle.valor;
  final delta = pose.inclinacion - _ultimaInclinacion;
  _ultimaInclinacion = pose.inclinacion;
  // Un salto enorme es que la cara ha desaparecido y ha vuelto en otro sitio;
  // no es un movimiento de cabeza y no debe disparar el rebote.
  _muelle.paso(dt, delta.abs() > 0.5 ? 0 : -delta);
  return _muelle.valor;
}

// ── Colocación de cada filtro ──────────────────────────────────────────────
//
// La colocación de los adornos es **una receta de datos**, no código: cada
// filtro es una lista de piezas con dónde va cada una, cómo de grande y cómo
// se mueve. Antes era un `switch` con las llamadas a `_pegar` escritas a mano.
//
// Se cambió por esto porque el adorno del vídeo grabado ya no lo pinta Flutter:
// lo pinta el lienzo del navegador (`web/mediapipe_bridge.js`), que es de donde
// sale la grabación. Si la colocación viviera en código Dart habría que
// escribirla otra vez en JavaScript y mantener DOS verdades — el día que se
// subiera la corona un dedo en el visor, en el vídeo seguiría abajo. Con la
// receta como datos, los números están **sólo aquí**: Dart la interpreta para
// el visor, la foto y las burbujas, y el JS recibe estos mismos números
// (`recetaFiltrosJson`) y los interpreta igual. Lo único que hay dos veces es
// el intérprete —unas cuarenta líneas de aritmética a cada lado—, y eso sí se
// puede comprobar de un vistazo comparando visor y vídeo.

/// Un número que puede ANIMARSE, en ocho huecos:
///
///   [0] valor de partida
///   [1] amplitud del vaivén   [2] frecuencia (rad/s)   [3] fase
///   [4] cuánto le afecta el rebote del muelle (la inercia de la cabeza)
///   [5] giro continuo (rad/s), para lo que da vueltas sin parar
///   [6] cuánto le afecta un GESTO de la cara, y [7] cuál (índice en `gestos`)
///
/// Ocho números y no una expresión porque tiene que poder cruzar a JavaScript
/// tal cual: una fórmula habría que interpretarla, y una lista de números se
/// evalúa igual en los dos lados sin margen para que difieran.
typedef Anim = List<double>;

Anim _an(
  double base, {
  double amp = 0,
  double frec = 0,
  double fase = 0,
  double rebote = 0,
  double vel = 0,
  double reaccion = 0,
  int gesto = 0,
}) => [base, amp, frec, fase, rebote, vel, reaccion, gesto.toDouble()];

const Anim _quieto = [0, 0, 0, 0, 0, 0, 0, 0];
const Anim _entero = [1, 0, 0, 0, 0, 0, 0, 0];

double _valor(Anim a, double t, double rebote, List<double> gestos) =>
    a[0] +
    (a[1] == 0 ? 0 : a[1] * math.sin(a[2] * t + a[3])) +
    a[4] * rebote +
    a[5] * t +
    (a[6] == 0 ? 0 : a[6] * gestos[a[7].toInt()]);

/// Dónde se cuelga la altura de una pieza: del centro del cráneo, de la punta
/// de la nariz o del borde de abajo de la boca (ver `_Pose.altoNariz`).
const _refCraneo = 0, _refNariz = 1, _refBoca = 2;

/// Una pieza puesta en la cabeza. Los ejes son los de `_pegar`: **x** a la
/// derecha de la cabeza, **y** hacia arriba y **z** hacia delante, todo en
/// múltiplos del radio de la cara.
class _Colocacion {
  const _Colocacion(
    this.pieza, {
    required this.x,
    required this.y,
    required this.z,
    required this.ancho,
    this.vistas = true,
    this.refY = _refCraneo,
    this.ancla = const Offset(0.5, 0.5),
    this.giroPropio = _quieto,
    this.inclinaPropia = _quieto,
    this.opacidad = _entero,
    this.sombra = 0,
    this.sombraAbajo = 0.05,
  });

  /// El nombre base del PNG. Con `vistas` en cierto se le pega el sufijo de la
  /// vista que toque (`-izq`, `-frente`…); con falso es un adorno plano que se
  /// ve igual desde cualquier lado (un corazón, una flor).
  final String pieza;
  final bool vistas;
  final int refY;
  final Anim x, y, z, ancho, giroPropio, inclinaPropia, opacidad;
  final double sombra, sombraAbajo;
  final Offset ancla;

  Map<String, dynamic> aJson() => {
    'pieza': pieza,
    'vistas': vistas,
    'refY': refY,
    'x': x,
    'y': y,
    'z': z,
    'ancho': ancho,
    'anclaX': ancla.dx,
    'anclaY': ancla.dy,
    'giroPropio': giroPropio,
    'inclinaPropia': inclinaPropia,
    'opacidad': opacidad,
    'sombra': sombra,
    'sombraAbajo': sombraAbajo,
  };
}

/// El catálogo de adornos, pieza a pieza. Los números salen del banco de
/// calibración (`qa/banco-filtros.mjs`): se pone el filtro sobre caras reales
/// de frente, giradas a un lado, al otro y ladeadas, y se mira la captura.
final Map<FiltroId, List<_Colocacion>> _recetas = {
  // Apoyada por su base en lo alto del cráneo. Con la escalera de alturas
  // encima de una cara real se ve que el pelo acaba sobre y=1,3 radios, no en
  // 1,6 como se había supuesto a ojo (la malla de MediaPipe no incluye el pelo).
  //
  // Animación: un mecerse lento de ±1,5°, como si estuviera apoyada de verdad y
  // no clavada, más la inercia del muelle cuando ladeas la cabeza.
  FiltroId.corona: [
    _Colocacion(
      'corona',
      x: _quieto,
      // Reacción: al LEVANTAR LAS CEJAS la corona da un saltito y se ladea,
      // como si se te levantara de la cabeza. Es el gesto que pega con una
      // corona y se ve al instante.
      y: _an(1.16, amp: 0.015, frec: 1.05, reaccion: 0.22, gesto: _gestoCejas),
      z: _an(0.06),
      ancho: _an(2.35),
      ancla: const Offset(0.5, 0.90),
      giroPropio: _an(0, amp: 0.026, frec: 1.05, rebote: 0.55, reaccion: 0.09, gesto: _gestoCejas),
      sombra: 0.32,
    ),
  ],

  // Orejas de conejo. Más bajas que la corona y menos anchas: tienen que SALIR
  // del pelo, con la base metida dentro. Puestas a la altura de la corona
  // flotaban por encima de la cabeza como dos hojas sueltas.
  //
  // Animación: el bamboleo es lo que las hace parecer de goma — se ladean ±3°
  // en un ciclo de ~1,7 s y se estiran un poco a contratiempo.
  FiltroId.orejas: [
    _Colocacion(
      'orejas-conejo',
      x: _quieto,
      // Reacción: al SONREÍR las orejas se estiran y se enderezan, como las de
      // un conejo cuando algo le hace gracia.
      y: _an(0.98, reaccion: 0.16, gesto: _gestoSonrisa),
      z: _quieto,
      ancho: _an(2.20, amp: 0.040, frec: 1.8, fase: 1.2),
      ancla: const Offset(0.5, 0.86),
      giroPropio: _an(0, amp: 0.055, frec: 1.8, rebote: 1.0),
      inclinaPropia: _an(0, reaccion: -0.16, gesto: _gestoSonrisa),
      sombra: 0.26,
    ),
  ],

  // ── Perrito ───────────────────────────────────────────────────────────────
  // El que más veces se ha pedido y el único que no salía de ningún banco: no
  // hay modelo libre decente de cabeza de perro (vienen enteras, y recortar el
  // hocico canta). Así que las tres piezas están MODELADAS a medida en
  // `tools/piezas3d.mjs` —orejas caídas, nariz y lengua, cada una por su
  // lado— y renderizadas con las mismas luces y las mismas vistas que el resto.
  //
  // Van por separado a propósito: cada una se cuelga de donde le toca. Las
  // orejas del borde de arriba del cráneo, la nariz de la PUNTA DE LA NARIZ de
  // verdad y la lengua del borde de abajo de la boca (`refY`), no de una altura
  // fija — una cara alargada tiene la nariz mucho más baja que una redonda.
  FiltroId.perro: [
    // Orejas: nacen en lo alto de la cabeza y cuelgan por fuera de la cara. Se
    // ponen las primeras, pero el orden real lo decide la profundidad.
    _Colocacion(
      'perro-orejas',
      x: _quieto,
      y: _an(1.28),
      z: _an(-0.05),
      ancho: _an(3.15, amp: 0.030, frec: 1.5, fase: 0.6),
      ancla: const Offset(0.5, 0.05),
      // Inercia fuerte: son de trapo y es lo que las hace parecer de trapo.
      giroPropio: _an(0, amp: 0.045, frec: 1.5, rebote: 0.30),
      sombra: 0.24,
      sombraAbajo: 0.06,
    ),
    // Nariz: en la punta de la nariz y bien por delante de la cara.
    _Colocacion(
      'perro-nariz',
      refY: _refNariz,
      x: _quieto,
      y: _an(0.02),
      z: _an(0.30),
      // Reacción: HINCHA LOS CARRILLOS y el hocico se hincha contigo.
      ancho: _an(0.72, reaccion: 0.26, gesto: _gestoCarrillos),
      giroPropio: _an(0, rebote: 0.10),
      sombra: 0.22,
      sombraAbajo: 0.04,
    ),
    // Lengua: colgando del borde de abajo de la boca, balanceándose. Y baja un
    // poco más cuando abres la boca (`jawOpen` de MediaPipe), que es el detalle
    // que hace que parezca viva.
    _Colocacion(
      'perro-lengua',
      refY: _refBoca,
      x: _quieto,
      // LA REACCIÓN PRINCIPAL: en reposo asoma sólo la punta; al ABRIR LA BOCA
      // la lengua sale entera, baja casi medio radio y se ensancha. Es el gesto
      // que pidió el dueño ("animaciones al sacar la lengua") y va con
      // histéresis y rampa (ver `nivelGestos` en el puente), así que sale y
      // entra suave en vez de parpadear cuando estás justo en el límite.
      y: _an(-0.02, reaccion: -0.30, gesto: _gestoBoca),
      // Y si SACAS LA LENGUA de verdad (`tongueOut`, que MediaPipe también
      // publica), la del perro se adelanta todavía más.
      z: _an(0.26, reaccion: 0.30, gesto: _gestoLengua),
      ancho: _an(0.44, amp: 0.02, frec: 2.4, reaccion: 0.22, gesto: _gestoBoca),
      ancla: const Offset(0.5, 0.06),
      giroPropio: _an(0, amp: 0.10, frec: 2.4, rebote: 0.9),
      sombra: 0.20,
      sombraAbajo: 0.04,
    ),
  ],

  // Flotando por encima, tumbada hacia atrás para que se vea como un aro en el
  // aire y no como un plato de frente, y con un vaivén lento. **Sin sombra de
  // contacto**: una aureola no se apoya en nada.
  FiltroId.aureola: [
    _Colocacion(
      'aureola',
      x: _quieto,
      // Reacción: al SONREÍR sube y se enciende. Un ángel que se porta bien.
      y: _an(1.78, amp: 0.07, frec: 1.5, reaccion: 0.20, gesto: _gestoSonrisa),
      z: _an(-0.10),
      ancho: _an(1.62, reaccion: 0.12, gesto: _gestoSonrisa),
      inclinaPropia: _an(1.18, amp: 0.05, frec: 0.9),
      giroPropio: _an(0, rebote: 0.3),
      opacidad: _an(0.82, amp: 0.10, frec: 2.6, reaccion: 0.16, gesto: _gestoSonrisa),
    ),
  ],

  // Sobre la línea de los ojos y por delante de la cara: al girar la cabeza
  // entra la vista lateral del modelo, con su patilla, que es lo que de verdad
  // vende el 3D. Casi no se anima a propósito — unas gafas puestas no se
  // bambolean; sólo se asientan medio grado con la inercia.
  FiltroId.gafas: [
    _Colocacion(
      'gafas',
      x: _quieto,
      // Reacción: al LEVANTAR LAS CEJAS las gafas se suben, como cuando te las
      // recolocas. Casi nada más: unas gafas puestas no se bambolean.
      y: _an(0.10, reaccion: 0.13, gesto: _gestoCejas),
      z: _an(0.55),
      ancho: _an(2.30),
      giroPropio: _an(0, rebote: 0.12),
      sombra: 0.18,
    ),
  ],

  // Chistera: apoyada por el ala en lo alto del cráneo, un poco echada hacia
  // atrás (como se lleva un sombrero de verdad) y ladeada un pelín para que no
  // parezca un cilindro centrado a plomo. Cabecea ±2° muy despacio.
  FiltroId.sombrero: [
    _Colocacion(
      'sombrero',
      x: _quieto,
      // Reacción: al LEVANTAR LAS CEJAS la chistera se levanta y se ladea — el
      // saludo de toda la vida, sin usar las manos.
      y: _an(0.72, amp: 0.02, frec: 0.85, reaccion: 0.30, gesto: _gestoCejas),
      z: _an(-0.04),
      ancho: _an(1.95),
      ancla: const Offset(0.5, 0.88),
      giroPropio: _an(-0.06, amp: 0.035, frec: 0.85, rebote: 0.8, reaccion: 0.16, gesto: _gestoCejas),
      inclinaPropia: _an(-0.10),
      sombra: 0.34,
      sombraAbajo: 0.06,
    ),
  ],

  // Cascos. Era el filtro más flojo del catálogo por dos motivos, y los dos
  // están arreglados: (1) el modelo libre se veía de juguete y era chato, así
  // que ahora es geometría propia (`tools/piezas3d.mjs`) con las cazoletas
  // separadas a la anchura de una cabeza; y (2) estaban mal puestos —salían a
  // la altura de los ojos y demasiado pequeños—, así que van a la altura de las
  // OREJAS y con la anchura que hace falta para envolver la cabeza. Además son
  // la única pieza con cinco vistas: a ±62° la imagen ya enseña los cascos de
  // perfil, que es lo que impedía que la cazoleta cercana se plantara en mitad
  // de la cara al girar.
  //
  // Animación: laten al compás (~110 pulsaciones por minuto).
  FiltroId.auriculares: [
    _Colocacion(
      'auriculares',
      x: _quieto,
      // Reacción: al SONREÍR suben el volumen — laten más fuerte y crecen.
      y: _an(-0.22, amp: 0.012, frec: 11.5),
      z: _quieto,
      ancho: _an(2.95, amp: 0.055, frec: 11.5, reaccion: 0.16, gesto: _gestoSonrisa),
      ancla: const Offset(0.5, 0.70),
      giroPropio: _an(0, rebote: 0.6),
      sombra: 0.28,
      sombraAbajo: 0.04,
    ),
  ],

  // Uno sobre cada ojo, latiendo en contrafase, y unos brillos girando despacio
  // arriba a un lado.
  FiltroId.corazones: [
    _Colocacion(
      'corazon',
      vistas: false,
      // Reacción: cada corazón salta con SU guiño. Cierras el ojo izquierdo y
      // el corazón de ese ojo pega el bote; es de las cosas que más apetece
      // probar delante del espejo.
      // Y con MORROS (cara de beso) los dos se juntan hacia el centro.
      x: _an(-0.34, reaccion: 0.16, gesto: _gestoMorros),
      y: _an(0.10, reaccion: 0.14, gesto: _gestoGuinoI),
      z: _an(0.52),
      ancho: _an(0.66, amp: 0.073, frec: 3.4, reaccion: 0.30, gesto: _gestoGuinoI),
      giroPropio: _an(-0.12, reaccion: -0.22, gesto: _gestoGuinoI),
      sombra: 0.22,
      sombraAbajo: 0.04,
    ),
    _Colocacion(
      'corazon',
      vistas: false,
      x: _an(0.34, reaccion: -0.16, gesto: _gestoMorros),
      y: _an(0.10, reaccion: 0.14, gesto: _gestoGuinoD),
      z: _an(0.52),
      ancho: _an(0.66, amp: 0.073, frec: 3.4, fase: math.pi, reaccion: 0.30, gesto: _gestoGuinoD),
      giroPropio: _an(0.12, reaccion: 0.22, gesto: _gestoGuinoD),
      sombra: 0.22,
      sombraAbajo: 0.04,
    ),
    _Colocacion(
      'brillos',
      vistas: false,
      x: _an(0.70),
      y: _an(0.74),
      z: _an(0.40),
      // Y los brillos se encienden al SONREÍR.
      ancho: _an(0.42, reaccion: 0.26, gesto: _gestoSonrisa),
      giroPropio: _an(0, vel: 0.6),
      opacidad: _an(0.55, amp: 0.20, frec: 2.2, reaccion: 0.35, gesto: _gestoSonrisa),
    ),
  ],

  // Diadema: cinco flores repartidas en un arco por encima de la cabeza, cada
  // una balanceándose con su propia fase para que no vayan a la vez.
  FiltroId.flores: [
    for (var i = 0; i < 5; i++)
      _Colocacion(
        const ['flor-cerezo', 'flor-margarita', 'flor-roseton', 'flor-margarita', 'flor-cerezo'][i],
        vistas: false,
        // -1..1 de un lado al otro; ±66° es el arco que dibuja la diadema.
        x: _an(math.sin(((i / 4) * 2 - 1) * 1.15) * 1.12),
        y: _an(math.cos(((i / 4) * 2 - 1) * 1.15) * 1.42, reaccion: 0.10, gesto: _gestoSonrisa),
        z: _an(0.16),
        // Reacción: al SONREÍR las flores se abren (crecen y suben un poco),
        // como si floreciera la diadema entera.
        ancho: _an(const [0.40, 0.48, 0.58, 0.48, 0.40][i], reaccion: 0.14, gesto: _gestoSonrisa),
        giroPropio: _an(
          ((i / 4) * 2 - 1) * 1.15 * 0.7,
          amp: 0.07,
          frec: 1.9,
          fase: i.toDouble(),
          rebote: 0.5,
        ),
        sombra: 0.20,
      ),
  ],
};

/// Lo lejos que queda una pieza, para pintar de atrás hacia delante. Es la
/// coordenada Z del sitio donde cae, ya girada con la cabeza: con la cara de
/// perfil, la cazoleta de los cascos del lado de allá tiene que quedar DEBAJO
/// del arco y no encima, y la nariz del perro por delante de las orejas.
/// Dónde hay que poner una pieza para que caiga sobre un landmark (la nariz,
/// la boca), deshecha la perspectiva.
///
/// El landmark es una medida en PANTALLA; la pieza va algo metida hacia delante
/// y ahí la división de la perspectiva la agranda, así que puesta en el punto
/// medido caía un cuarto de radio más abajo — la nariz aterrizaba en la boca.
/// Deshacer esa división es multiplicar por el mismo denominador.
Offset _sobreElLandmark(Offset punto, double z) => punto * (1 - z / _distanciaCamara);

double _profundidad(_Pose pose, double x, double y, double z) {
  // Ry(giro) y luego Rx(cabeceo); la inclinación gira en el plano y no cambia
  // la profundidad. Signos como en `_pegar`: el eje local es (x, -y, -z).
  final zg = -x * math.sin(pose.giro) + (-z) * math.cos(pose.giro);
  return -y * math.sin(pose.cabeceo) + zg * math.cos(pose.cabeceo);
}

/// `inercia` en falso deja el muelle QUIETO en vez de alimentarlo con esta
/// pose. Lo usan las burbujas del carrusel: pintan diez caritas por fotograma,
/// cada una en su sitio, y si cada una empujara el muelle el adorno del visor
/// se quedaba ladeado sin que nadie hubiera movido la cabeza.
void _dibujarOverlay(Canvas canvas, FiltroId id, _Cara cara, double t, {bool inercia = true}) {
  final receta = _recetas[id];
  if (receta == null) return;
  final pose = _poseDe(cara);
  if (pose == null) return;
  // Con la cabeza casi de perfil el plano se ve de canto y la pieza se
  // convierte en una raya.
  if (pose.giro.abs() > _topeGiro) return;
  final rebote = t <= 0 ? 0.0 : (inercia ? _rebote(pose, t) : _muelle.valor);

  // Se evalúa la receta entera primero y se ordena por profundidad: pintar en
  // el orden en que está escrita deja la pieza de detrás encima de la de
  // delante en cuanto giras la cabeza.
  final puestas = <({_Colocacion c, double x, double y, double z, double hondo})>[];
  for (final c in receta) {
    final x = _valor(c.x, t, rebote, pose.gestos);
    final z = _valor(c.z, t, rebote, pose.gestos);
    final base = switch (c.refY) {
      _refNariz => _sobreElLandmark(pose.nariz, z),
      _refBoca => _sobreElLandmark(pose.boca, z),
      _ => Offset.zero,
    };
    final x2 = x + base.dx;
    final y = base.dy + _valor(c.y, t, rebote, pose.gestos);
    puestas.add((c: c, x: x2, y: y, z: z, hondo: _profundidad(pose, x2, y, z)));
  }
  puestas.sort((a, b) => b.hondo.compareTo(a.hondo));

  for (final p in puestas) {
    final c = p.c;
    final img = c.vistas ? _pieza3D(c.pieza, pose.giro) : (img: _pieza(c.pieza), gastado: 0.0);
    _pegar(
      canvas,
      img.img,
      pose,
      x: p.x,
      y: p.y,
      z: p.z,
      ancho: _valor(c.ancho, t, rebote, pose.gestos),
      ancla: c.ancla,
      giroPropio: _valor(c.giroPropio, t, rebote, pose.gestos),
      inclinaPropia: _valor(c.inclinaPropia, t, rebote, pose.gestos),
      opacidad: _valor(c.opacidad, t, rebote, pose.gestos).clamp(0.0, 1.0),
      sombra: c.sombra,
      sombraAbajo: c.sombraAbajo,
      giroGastado: img.gastado,
    );
  }
}

/// La receta entera en JSON, para el puente de JavaScript.
///
/// El adorno del VÍDEO GRABADO ya no lo pinta Flutter: lo pinta el lienzo del
/// navegador, que es de donde sale la grabación (ver `web/mediapipe_bridge.js`).
/// Para eso hace falta que allí se sepan los mismos números que aquí — dónde va
/// cada pieza, con qué ángulos está renderizada, cómo se mueve, cuánto rebota
/// el muelle— y este JSON es justo eso. Se manda una vez al abrir la cámara.
///
/// Lo que NO viaja es ninguna imagen: las piezas ya son PNG del bundle y el JS
/// los pide por su cuenta a `assets/assets/filtros/`. Allí sólo se colocan y se
/// transforman; no se vuelve a dibujar nada.
String recetaFiltrosJson() => jsonEncode({
  'distanciaCamara': _distanciaCamara,
  'signoGiro': _signoGiro,
  'signoCabeceo': _signoCabeceo,
  'topeGiro': _topeGiro,
  'centroSobreLasSienes': _centroSobreLasSienes,
  'anchoPorLosOjos': _anchoPorLosOjos,
  'narizPorDefecto': [0.0, -0.95],
  'bocaPorDefecto': [0.0, -1.40],
  'muelle': {
    'rigidez': _muelleRigidez,
    'amortigua': _muelleAmortigua,
    'empuje': _muelleEmpuje,
    'tope': _muelleTope,
  },
  'numerosPorCara': kNumerosPorCara,
  'gestos': kNumeroGestos,
  'cabecera': kCabeceraCaras,
  'vistas': _vistasPieza,
  'planas': _piezasPlanas,
  'ficheros': _piezas,
  'filtros': {
    for (final e in _recetas.entries) e.key.name: [for (final c in e.value) c.aJson()],
  },
});

// ── Miniaturas del carrusel ──────────────────────────────────────────────
/// Pinta la chapa de `id` en un lienzo cuadrado de lado `s`, para el carrusel
/// de S70. **No hay emoji ni fuente de por medio**: es el propio filtro
/// enseñándose a sí mismo.
///
/// - Los de imagen se pintan como una muestra de color de verdad —el mismo
///   degradado en todas las chapas, cada una con SU `ColorFilter` encima—, así
///   que la chapa del sepia se ve sepia y la del blanco y negro, gris. Es
///   literalmente el efecto que va a llevar la foto.
/// - Los de realidad aumentada se pintan como una carita esquemática con SU
///   pieza puesta, reutilizando `_dibujarOverlay` (el mismo código que hornea
///   la foto): la chapa de "corona" lleva la corona de verdad. Si mañana se
///   cambia la colocación, la miniatura se cambia sola.
///
/// `comoAr` fuerza la carita aunque el filtro sea `normal`: es lo que quiere
/// la burbuja de "sin filtro AR" de la fila de abajo, que si no saldría con la
/// muestra de color de los filtros de color y confundiría las dos familias.
void pintarMiniatura(Canvas canvas, FiltroId id, double s, {bool comoAr = false, VistaVivaFiltro? vivo}) {
  if (comoAr || esAr(id)) {
    _miniaturaAr(canvas, id, s, vivo);
  } else {
    _miniaturaImagen(canvas, id, s);
  }
}

/// Un recorte reciente del visor, centrado en la cara, con las caras que había
/// en ese momento. Es lo que hace que cada burbuja del carrusel enseñe **tu
/// propia cara** con ese filtro puesto, como en Instagram, en vez de un
/// monigote genérico que no dice nada.
///
/// Lo alimenta `screens/camara.dart` unas 6 veces por segundo: para una
/// miniatura de 60 px sobra, y así no compite con la detección de caras, que es
/// lo que de verdad cuesta.
class VistaVivaFiltro {
  const VistaVivaFiltro(this.imagen, this.recorte, this.caras);

  /// El cuadrado del visor ya decodificado.
  final ui.Image imagen;

  /// Ese mismo cuadrado, pero en píxeles del vídeo: hace falta para llevar los
  /// puntos de la cara a coordenadas de la miniatura.
  final Rect recorte;

  /// El array plano de caras (ver `pintarOverlayVivo`).
  final List<double> caras;
}

/// El mismo filtro de color, pero como valor de la propiedad CSS `filter`.
///
/// En **web** el visor de la cámara es un `<video>` del navegador metido en la
/// página (`HtmlElementView`), no un trozo de lienzo de Flutter: el
/// `ColorFiltered` de Dart pinta POR ENCIMA de la capa de Flutter y no llega a
/// tocar ese vídeo, así que el filtro no se veía en directo por mucho que la
/// foto luego saliera bien. La única forma de teñir el vídeo es la del propio
/// navegador — `filter:` en CSS —, y de eso se encarga
/// `window.moodiFiltroVisor` (ver `web/mediapipe_bridge.js`).
///
/// No es la MISMA fórmula que el color-matrix que se hornea en la foto (CSS no
/// tiene matrices arbitrarias), es su equivalente más cercano: sirve para que
/// el visor enseñe de qué va el filtro, y lo que vale es lo que se hornea. Los
/// de estilo pierden aquí el grano y el halo, que sí van en la foto.
/// Cadena vacía = sin filtro.
String cssFiltroDe(FiltroId id) => switch (id) {
  FiltroId.byn => 'grayscale(1)',
  FiltroId.altoContraste => 'contrast(1.45)',
  FiltroId.vintage => 'sepia(0.45) saturate(0.9) contrast(1.05)',
  FiltroId.sepia => 'sepia(1)',
  FiltroId.calido => 'sepia(0.3) saturate(1.35) hue-rotate(-12deg)',
  FiltroId.frio => 'saturate(1.1) hue-rotate(14deg) brightness(1.03)',
  FiltroId.saturado => 'saturate(1.65)',
  FiltroId.vinieta => 'saturate(1.2) brightness(0.94)',
  FiltroId.comic => 'contrast(1.85) saturate(1.7) brightness(0.98)',
  FiltroId.neon => 'saturate(2.2) contrast(1.3) hue-rotate(-35deg) brightness(1.05)',
  FiltroId.sueno => 'contrast(0.86) brightness(1.14) saturate(1.1) sepia(0.16)',
  _ => '',
};

/// Muestra de color con el color-matrix del filtro aplicado. El degradado es
/// fijo (rosa→lila→ámbar de la marca, más un cielo claro) para que todas las
/// chapas sean comparables entre sí: lo único que cambia de una a otra es el
/// filtro.
void _miniaturaImagen(Canvas canvas, FiltroId id, double s) {
  final rect = Rect.fromLTWH(0, 0, s, s);
  final paint = Paint()
    ..shader = ui.Gradient.linear(Offset.zero, Offset(s, s), const [
      Color(0xFFFFC24B),
      Color(0xFFFF3E7F),
      Color(0xFFB36BFF),
      Color(0xFF3AC0E8),
    ], const [0.0, 0.36, 0.7, 1.0])
    ..colorFilter = matrizDe(id);
  canvas.drawRect(rect, paint);
  switch (id) {
    case FiltroId.vinieta:
      _pintarVinieta(canvas, s, s, 0.45, 0.72);
    case FiltroId.comic:
      _pintarVinieta(canvas, s, s, 0.40, 0.68);
    case FiltroId.neon:
      _pintarVinieta(canvas, s, s, 0.30, 0.62);
    default:
      break;
  }
}

/// Carita esquemática + la pieza de verdad. Las medidas están elegidas para
/// que lo que sale por arriba de la cabeza (orejas, corona, flores, aureola)
/// quepa dentro del cuadrado sin recortarse.
void _miniaturaAr(Canvas canvas, FiltroId id, double s, [VistaVivaFiltro? vivo]) {
  // Con visor en marcha, la chapa es TU cara con el filtro puesto: el mismo
  // recorte de vídeo debajo y el mismo overlay encima, a tamaño de burbuja.
  if (vivo != null) {
    canvas.drawImageRect(
      vivo.imagen,
      Rect.fromLTWH(0, 0, vivo.imagen.width.toDouble(), vivo.imagen.height.toDouble()),
      Rect.fromLTWH(0, 0, s, s),
      Paint()..filterQuality = FilterQuality.medium,
    );
    pintarOverlayMiniatura(canvas, id, vivo.caras, vivo.recorte, s);
    return;
  }
  // Sin visor (móvil, o el primer instante antes del primer fotograma) queda
  // la carita esquemática: es fea, pero es un respaldo, no lo que se ve.
  canvas.drawRect(
    Rect.fromLTWH(0, 0, s, s),
    Paint()
      ..shader = ui.Gradient.linear(Offset.zero, Offset(0, s), const [
        Color(0xFF32333A),
        Color(0xFF1A1B20),
      ]),
  );

  // La carita va pequeña y baja a propósito: la corona, las orejas y la
  // aureola salen bastante por encima de la cabeza y tienen que caber.
  final caja = Rect.fromLTWH(s * 0.32, s * 0.55, s * 0.36, s * 0.38);
  final ojoI = Offset(s * 0.41, s * 0.70);
  final ojoD = Offset(s * 0.59, s * 0.70);
  final cara = _Cara(
    ojoI: ojoI,
    ojoD: ojoD,
    nariz: Offset(s * 0.50, s * 0.76),
    bocaI: Offset(s * 0.45, s * 0.82),
    bocaD: Offset(s * 0.55, s * 0.82),
    bocaAbajo: Offset(s * 0.50, s * 0.84),
    sienI: Offset(s * 0.32, s * 0.70),
    sienD: Offset(s * 0.68, s * 0.70),
    frente: Offset(s * 0.50, s * 0.55),
    barbilla: Offset(s * 0.50, s * 0.93),
    boundingBox: caja,
  );

  // Cabeza + ojos + boca: sin ellos la pieza flota en el vacío y no se
  // entiende dónde se pone.
  canvas.drawOval(caja, Paint()..color = const Color(0xFFF3C9A8));
  final tinta = Paint()..color = const Color(0xFF4A3B32);
  canvas.drawCircle(ojoI, s * 0.024, tinta);
  canvas.drawCircle(ojoD, s * 0.024, tinta);
  canvas.drawArc(
    Rect.fromCenter(center: Offset(s * 0.50, s * 0.80), width: s * 0.13, height: s * 0.09),
    0.35,
    2.44,
    false,
    Paint()
      ..color = const Color(0xFF4A3B32)
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.018,
  );

  _dibujarOverlay(canvas, id, cara, 0, inercia: false);
}

Future<ui.Image> _decodificar(Uint8List bytes) async {
  final codec = await ui.instantiateImageCodec(bytes);
  final frame = await codec.getNextFrame();
  return frame.image;
}

Future<Uint8List> _cerrar(ui.PictureRecorder recorder, int w, int h) async {
  final picture = recorder.endRecording();
  final img = await picture.toImage(w, h);
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}


// ── El carrusel de color, DESPUÉS de la foto ───────────────────────────────
// Hasta ahora el filtro de color se elegía con la cámara en directo y la foto
// salía con el color ya horneado. El dueño lo pidió al revés: «los filtros de
// deslizar a la izquierda, eso va después de la foto». Así que el gesto —el
// mismo de siempre: se acumula el arrastre y AL SOLTAR se salta de UNO en uno,
// en los dos sentidos y con la lista circular— se mudó a la pantalla de
// revisar/editar, encima de la foto ya hecha.
//
// Lo que va aquí y no en el editor es lo REUTILIZABLE: la foto va a dos
// destinos (la historia y el chat) y cada uno tiene su editor. Poniéndolo en
// el catálogo, los dos usan exactamente el mismo carrusel, el mismo gesto y el
// mismo pintado, y el color queda horneado sin que ninguno de los dos tenga
// que saber cómo se pinta una viñeta.

/// El filtro de color siguiente (o el anterior) al que hay puesto. La lista es
/// **circular**: del último se pasa al primero por los dos lados.
FiltroId siguienteFiltroColor(FiltroId actual, {required bool haciaDelante}) {
  final n = kFiltrosColor.length;
  final i = kFiltrosColor.indexOf(actual);
  if (i < 0) return kFiltrosColor.first;
  return kFiltrosColor[(i + (haciaDelante ? 1 : -1) + n) % n];
}

/// El recorte de la imagen que se ve cuando se pinta a `cover` dentro de
/// `size`: lo mismo que hace `BoxFit.cover`, pero en coordenadas de la imagen,
/// que es lo que necesita `drawImageRect`.
Rect _recorteCover(ui.Image img, Size size) {
  final iw = img.width.toDouble(), ih = img.height.toDouble();
  if (size.width <= 0 || size.height <= 0) return Rect.fromLTWH(0, 0, iw, ih);
  final escala = math.max(size.width / iw, size.height / ih);
  final aw = size.width / escala, ah = size.height / escala;
  return Rect.fromLTWH((iw - aw) / 2, (ih - ah) / 2, aw, ah);
}

/// Pinta la foto con el filtro de color puesto, ajustada a `cover` dentro de
/// `size`. Es **el mismo tratamiento que hornea `aplicarFiltros`** —la misma
/// matriz de color y los mismos extras (viñeta, halo, grano)—, sólo que sobre
/// el lienzo de la pantalla en vez de sobre los píxeles del PNG.
///
/// Que sea el mismo código es justo lo que hace que no haga falta un segundo
/// pase al publicar: el editor captura su propio lienzo con
/// `RepaintBoundary.toImage`, así que **lo que se ve es exactamente lo que se
/// hornea**. Un "previsualiza con CSS y hornea con matrices" habría dado dos
/// resultados distintos, que es la clase de sorpresa que se descubre cuando ya
/// está publicado.
void pintarFotoConColor(Canvas canvas, ui.Image img, FiltroId color, Size size) {
  final w = size.width, h = size.height;
  final src = _recorteCover(img, size);
  final dst = Rect.fromLTWH(0, 0, w, h);
  canvas.drawImageRect(
    img,
    src,
    dst,
    Paint()
      ..filterQuality = FilterQuality.medium
      ..colorFilter = matrizDe(color),
  );
  switch (color) {
    case FiltroId.vinieta:
      _pintarVinieta(canvas, w, h, 0.45, 0.72);
    case FiltroId.comic:
      _pintarVinieta(canvas, w, h, 0.40, 0.68);
      _pintarGrano(canvas, w, h, 0.05);
    case FiltroId.neon:
      _pintarHalo(canvas, img, w, 0.028, 0.55, matrizDe(color), origen: src, destino: dst);
      _pintarVinieta(canvas, w, h, 0.30, 0.62);
    case FiltroId.sueno:
      _pintarHalo(canvas, img, w, 0.045, 0.42, matrizDe(color), origen: src, destino: dst);
      _pintarGrano(canvas, w, h, 0.07);
    default:
      break;
  }
}

/// La foto de fondo con el filtro de color aplicado, a `cover`.
///
/// Decodifica los bytes UNA vez y se queda con la `ui.Image`: cambiar de
/// filtro es entonces sólo repintar, que es lo que hace que el carrusel vaya
/// suelto aunque la foto sea de doce megapíxeles.
///
/// Mientras decodifica (unos milisegundos) enseña la foto sin filtro con un
/// `Image.memory` normal, para que no haya un parpadeo en negro al entrar.
class FotoConColor extends StatefulWidget {
  const FotoConColor({super.key, required this.bytes, required this.color});

  final Uint8List bytes;
  final FiltroId color;

  @override
  State<FotoConColor> createState() => _FotoConColorState();
}

class _FotoConColorState extends State<FotoConColor> {
  ui.Image? _img;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void didUpdateWidget(FotoConColor viejo) {
    super.didUpdateWidget(viejo);
    // Los bytes no cambian en la vida de un editor, pero si cambiaran habría
    // que volver a decodificar: quedarse con la imagen vieja sería pintar otra
    // foto.
    if (!identical(viejo.bytes, widget.bytes)) {
      _img?.dispose();
      _img = null;
      _cargar();
    }
  }

  Future<void> _cargar() async {
    final bytes = widget.bytes;
    try {
      final codec = await ui.instantiateImageCodec(bytes);
      final cuadro = await codec.getNextFrame();
      codec.dispose();
      if (!mounted || !identical(bytes, widget.bytes)) {
        cuadro.image.dispose();
        return;
      }
      setState(() => _img = cuadro.image);
    } catch (e) {
      debugPrint('moodi: no se pudo decodificar la foto para el filtro: $e');
    }
  }

  @override
  void dispose() {
    _img?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final img = _img;
    if (img == null) return Image.memory(widget.bytes, fit: BoxFit.cover);
    return CustomPaint(painter: _PintorFotoColor(img, widget.color), size: Size.infinite);
  }
}

class _PintorFotoColor extends CustomPainter {
  const _PintorFotoColor(this.img, this.color);
  final ui.Image img;
  final FiltroId color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    pintarFotoConColor(canvas, img, color, size);
  }

  @override
  bool shouldRepaint(_PintorFotoColor viejo) => viejo.color != color || viejo.img != img;
}

/// Envuelve la foto ya hecha y deja **elegir el filtro de color deslizando el
/// dedo encima**, con el rótulo del nombre que se desvanece solo.
///
/// El gesto es el que el dueño se quedó: mientras se arrastra no cambia nada
/// —nada de mezclar dos filtros a medias—, y **al soltar** salta de uno en uno.
/// Vale el arrastre rápido (por velocidad) y el lento (por recorrido), va en
/// los dos sentidos, la lista es circular y funciona igual con el dedo que con
/// el ratón.
///
/// El rótulo va DENTRO de este widget y por encima del `child`: quien lo use
/// tiene que meter aquí sólo lo que se captura (la foto), porque el nombre del
/// filtro no debe acabar horneado en la publicación. En el editor de historia
/// el `child` es el `RepaintBoundary` del lienzo, así que el rótulo queda
/// fuera de la captura por construcción.
class CarruselColor extends StatefulWidget {
  const CarruselColor({
    super.key,
    required this.color,
    required this.onColor,
    required this.child,
    this.activo = true,
  });

  final FiltroId color;
  final ValueChanged<FiltroId> onColor;
  final Widget child;

  /// Falso deja el gesto muerto sin sacar el widget del árbol: hace falta
  /// mientras se dibuja con el pincel o cuando la historia es un vídeo (ahí no
  /// hay color que elegir, ver `screens/camara.dart`).
  final bool activo;

  @override
  State<CarruselColor> createState() => _CarruselColorState();
}

class _CarruselColorState extends State<CarruselColor> {
  /// Cuánto dedo (o ratón) lleva recorrido el gesto. Se acumula durante el
  /// arrastre y se decide AL SOLTAR.
  double _arrastre = 0;
  bool _nombreVisible = false;
  Timer? _reloj;

  @override
  void dispose() {
    _reloj?.cancel();
    super.dispose();
  }

  void _arrastrar(DragUpdateDetails d) => _arrastre += d.delta.dx;

  void _soltar(DragEndDetails d) {
    final v = d.primaryVelocity ?? 0;
    final recorrido = _arrastre;
    _arrastre = 0;
    final rapido = v.abs() >= 100;
    // 48 px: lo justo para no confundirlo con un toque tembloroso.
    if (!rapido && recorrido.abs() < 48) return;
    final haciaDelante = rapido ? v < 0 : recorrido < 0;
    widget.onColor(siguienteFiltroColor(widget.color, haciaDelante: haciaDelante));
    _anunciar();
  }

  /// Enseña el nombre del filtro en mitad de la foto y lo retira solo.
  ///
  /// **Pequeño y de paso**, como quedó: antes era un rótulo enorme (y antes de
  /// eso, una tira entera de nombres desplazándose con el dedo) y tapaba la
  /// foto, que es la protagonista. El nombre sólo tiene que confirmar en qué
  /// filtro has caído.
  void _anunciar() {
    _reloj?.cancel();
    setState(() => _nombreVisible = true);
    _reloj = Timer(const Duration(milliseconds: 900), () {
      if (mounted) setState(() => _nombreVisible = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragUpdate: widget.activo ? _arrastrar : null,
          onHorizontalDragEnd: widget.activo ? _soltar : null,
          child: widget.child,
        ),
        IgnorePointer(
          child: Center(
            child: AnimatedOpacity(
              opacity: _nombreVisible ? 1 : 0,
              duration: T.mFast,
              child: AnimatedScale(
                // Un pelín de entrada, que es lo que hace que el cambio se lea
                // como un cambio y no como un texto que estaba ahí.
                scale: _nombreVisible ? 1 : 0.92,
                duration: T.mFast,
                curve: Curves.easeOutBack,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: T.s3, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.38),
                    borderRadius: T.brFull,
                  ),
                  child: Text(
                    nombreFiltro(context.t, widget.color),
                    maxLines: 1,
                    softWrap: false,
                    style: T.label.copyWith(fontSize: 13, color: T.white),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

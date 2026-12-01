import 'dart:async';
import 'dart:ui' as ui;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../core/filtros.dart';
import '../core/menores.dart';
import '../core/filtros_stub.dart'
    if (dart.library.js_interop) '../core/filtros_web.dart' as web_ar;
import '../core/i18n.dart';
import '../core/mood.dart';
import '../core/tokens.dart';
import '../core/widgets.dart';
import '../data/fotos.dart';
import '../state.dart';
import 'editor_historia.dart';
// Sólo por `showMoodPickerSheet`: la hoja pequeña de moods, la misma que usan
// Cerca y el editor. Sin mood no se puede publicar, y antes eso obligaba a una
// pantalla entera (S71); ahora, en el caso raro de no llevar ninguno, se
// pregunta con la hoja de siempre y se sigue.
import 'nearby.dart' show showMoodPickerSheet;
import 'share.dart';

/// Flujo de la foto: S70 (cámara) → editor de historia → S73 (compartir).
///
/// **Ya no hay S71 ("Publicar").** Era una pantalla entre "quiero compartir
/// esto" y compartirlo que volvía a preguntar «¿Con qué mood?» cuando el mood
/// ya estaba elegido —el editor lo pregunta al dar a compartir, con la hoja
/// pequeña de siempre—. Lo demás que había allí, resuelto sin pantalla:
/// la frase se pone con el botón **Aa** encima de la foto (que además la deja
/// donde tú quieras, no en un pie), lo de las 24 h lo dice el aviso al
/// publicar (`toastStoryPublished`), y el alcance queda fijo en "sólo para
/// quien está cerca", que es como venía marcado por defecto. Ver `_publicar`.
///
/// Lo abre el FAB central de la barra, que en el handoff nuevo ya no es
/// "Compartir" sino la cámara. Va en un `Navigator.push` a pantalla completa y
/// no como una pestaña más: es un flujo con principio y final, y al acabar te
/// devuelve donde estabas en vez de dejarte en una pestaña muerta.
Future<void> abrirFlujoFoto(BuildContext context) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CamaraScreen(), fullscreenDialog: true));

/// Misma pantalla de cámara, pero DEVOLVIENDO la foto en vez de publicarla: no
/// pasa por S71 (publicar historia, con mood y frase) — se entrega tal cual, ya
/// con el filtro horneado, y decide quien la pidió.
///
/// La usan los tres sitios que ofrecen "Hacer una foto" en una hoja: el
/// compositor del chat (`chat_foto.dart`, que elige si va normal o de ver una
/// vez), el "+" de historias y galería del perfil (`anadirFoto`) y la historia
/// de ver una vez (`home_historias.dart`).
///
/// **Por qué esto y no `elegirFoto(ImageSource.camera)`**, que es lo que hacían
/// esas hojas hasta el 18-ago-2026: en WEB `image_picker` no abre ninguna
/// cámara. Lo único que hace es marcar el `<input type="file">` con el atributo
/// `capture`, que es una PISTA para el navegador; los de escritorio la ignoran
/// y los de móvil sólo la respetan a veces. El resultado era el mismo selector
/// de archivos de "Elegir de la galería": dos opciones distintas en la hoja que
/// llevaban al mismo sitio, y la cámara de verdad —la que ya tenemos aquí, con
/// visor y filtros de realidad aumentada— sin usar.
///
/// Si no hay visor (sin permiso, sin sensor, o servida por HTTP sin contexto
/// seguro), esta pantalla se convierte en OTRA COSA: no enseña ni disparador ni
/// mandos de cámara, sino el motivo escrito y un único botón, "Elegir de la
/// galería", que abre el selector del sistema. Es decir: se gana la cámara
/// donde la hay y no se pierde nada donde no.
/// **Pedir una foto: la hoja de «Hacer una foto / Elegir de la galería» y todo
/// lo que viene detrás.**
///
/// Existe porque esto estaba escrito DOS VECES, palabra por palabra: en
/// `anadirFoto` (perfil, galería e historias) y en la historia de ver una vez.
/// Las dos hojas, las dos ramas y hasta el mismo mensaje de error. Dos copias
/// de una hoja no son un problema el día que se escriben; lo son el día que
/// alguien arregla una —y el trampolín de web ya obligó a arreglarla una vez—
/// y la otra se queda con el fallo, en la pantalla que nadie estaba mirando.
///
/// Devuelve `null` si se cancela **y también si falla**: el aviso ya lo da esta
/// función, así que quien llama no tiene que distinguir entre las dos cosas —no
/// hay nada distinto que hacer con ellas.
Future<FotoElegida?> pedirFoto(BuildContext context) async {
  final t = context.t;
  final fuente = await showMSheet<ImageSource>(
    context,
    (c) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: T.s2),
        SettingsRow(t.photoSourceCamera,
            onTap: () => Navigator.of(c).pop(ImageSource.camera)),
        SettingsRow(t.photoSourceGallery,
            onTap: () => Navigator.of(c).pop(ImageSource.gallery)),
        const SizedBox(height: T.s4),
      ],
    ),
  );
  if (fuente == null || !context.mounted) return null;
  try {
    // "Hacer una foto" abre NUESTRA cámara (`CamaraScreen`), no el selector del
    // sistema. En web `elegirFoto(ImageSource.camera)` no abre cámara ninguna:
    // `image_picker` sólo le pone `capture` al `<input type="file">` y el
    // navegador de escritorio lo ignora, así que caía en el explorador de
    // archivos — las dos filas de la hoja llevaban al mismo sitio y parecía que
    // "Hacer una foto" estuviera roto. Ver `abrirCamaraParaFoto`.
    return fuente == ImageSource.camera
        ? await abrirCamaraParaFoto(context)
        : await elegirFoto(fuente);
  } catch (e) {
    // En web sin cámara, o sin permiso, el plugin lanza. No es un fallo de la
    // app y no debe parecerlo.
    debugPrint('no se pudo abrir el selector de fotos: $e');
    if (context.mounted) showToast(context, t.toastCameraOpenError);
    return null;
  }
}

Future<FotoElegida?> abrirCamaraParaFoto(BuildContext context) {
  // **Sin `getUserMedia` no hay visor posible, así que ni se abre.** Por la LAN
  // la app se sirve por HTTP y ahí el navegador no expone `navigator.mediaDevices`
  // siquiera: la pantalla se abría, esperaba, y acababa en un aviso con un botón
  // de reintentar que no podía funcionar nunca. Para quien la usaba, "ya no deja
  // hacer fotos" — y antes del 18-ago-2026 sí dejaba, porque esta hoja llamaba
  // directamente al selector del sistema.
  //
  // Así que ahí se va DERECHO al selector, que por HTTP funciona igual que
  // siempre. Y se decide AQUÍ, dentro del mismo toque que abrió la hoja, porque
  // los navegadores sólo dejan abrir el selector de archivos con el gesto aún
  // caliente: hacerlo más tarde, ya dentro de la pantalla y tras la espera de la
  // cámara, es justo cuando lo bloquean.
  //
  // Lo mismo cuando el navegador ya sabe que NO HAY NINGUNA cámara enchufada
  // (un ordenador de sobremesa pelado): ahí la API está entera y quien revienta
  // es `getUserMedia`, pero ya dentro del visor y después de la espera. `-1` es
  // "todavía no se sabe" y entonces sí se abre: nunca se da por perdida una
  // cámara que a lo mejor está.
  if (kIsWeb && (!web_ar.hayCamaraDeNavegador() || web_ar.camarasDelNavegador() == 0)) {
    return elegirFoto(ImageSource.camera);
  }
  return Navigator.of(context).push<FotoElegida?>(
    MaterialPageRoute(builder: (_) => const CamaraScreen(devuelveFoto: true), fullscreenDialog: true),
  );
}

// ── S70 · Subir foto ─────────────────────────────────────────────────────
/// Pantalla a sangre de verdad: **el visor ocupa toda la pantalla** (edge to
/// edge) y todo lo demás flota encima sobre un velo degradado — cabecera
/// (cerrar · "Nueva foto" · flash) arriba, burbujas de filtros AR y disparador
/// de 76 con aro blanco abajo. Una sola entrada a la galería: el icono de
/// abajo a la izquierda.
///
/// **Un solo mando aquí, y el otro después de disparar**:
///
/// - **Las burbujas de abajo**, y sólo ellas, cambian el filtro de REALIDAD
///   AUMENTADA (corona, orejas, gafas…). Se eligen ANTES de disparar porque
///   son los únicos que necesitan verte la cara: sin visor en directo no hay
///   dónde colocar una corona. Al final de la fila hay una burbuja con un
///   **+** que abre la galería: ahí se encienden y se apagan los filtros uno a
///   uno (se guarda en el aparato). En web **se ven en vivo**: MediaPipe va
///   buscando la cara sobre el `<video>` del visor (`moodiSeguirCara`, en
///   `web/mediapipe_bridge.js`) y Dart pinta encima las mismas formas que
///   luego se hornean en la foto — no hay dos perritos que mantener. Al
///   disparar se vuelve a detectar sobre la foto ya hecha, que sale más fina
///   que un fotograma del visor. En Android/iOS la detección en vivo no está:
///   allí el overlay sigue apareciendo sólo en la foto.
/// - **Los filtros de COLOR ya no se eligen aquí.** Blanco y negro, vintage,
///   sepia, cálido, frío, saturado, viñeta… se eligen **después de disparar**,
///   deslizando el dedo sobre la foto ya hecha, en el editor
///   (`editor_historia.dart`). Lo pidió el dueño así: «los filtros de deslizar
///   a la izquierda, eso va después de la foto». Antes se elegían con el visor
///   en directo y la foto salía con el color ya horneado, sin posibilidad de
///   cambiar de idea. El gesto es el mismo de siempre —de uno en uno, al
///   soltar, en los dos sentidos y circular—, sólo que sobre la foto.
///
/// Los dos se combinan igual que antes: se dispara con orejas y luego se le
/// pone el blanco y negro, y la foto sale con las dos cosas.
///
/// **El disparador hace dos cosas**: un toque es una foto y mantenerlo pulsado
/// graba vídeo mientras se aguante, con aro de progreso y contador, hasta 20 s.
/// En **web el vídeo se graba de un lienzo nuestro**, no del flujo crudo de la
/// cámara: ahí se pinta el vídeo, encima el adorno de realidad aumentada (que
/// pinta el propio lienzo, ver `web/mediapipe_bridge.js`) y se le engancha la
/// pista del micrófono. Antes el vídeo salía mudo y sin adorno, porque
/// `camera_web` graba el flujo tal cual sale del sensor. **El vídeo va sin
/// filtro de color** desde que el color se elige después de capturar: ver
/// `_empezarVideo`, donde se explica por qué y qué se hizo en su lugar.
///
/// **La cámara no publica nada.** Captura y entrega: al chat le devuelve el
/// fichero (`abrirCamaraParaFoto`) y en el flujo de historia lo pasa por el
/// editor (`editor_historia.dart`) antes de llegar a S71. Ver `_entregar`.
///
/// **La cámara no está garantizada en ningún sitio.** En web el navegador sólo
/// da `getUserMedia` en contexto seguro — es la misma trampa que ya tiene la
/// geolocalización, y por la LAN la app se sirve por HTTP —, en el emulador de
/// Android no siempre hay sensor, y en un portátil puede no haber ninguna. Por
/// eso el visor es lo único que se pierde: sin él la pantalla lo dice, ofrece
/// reintentar y deja UN solo camino, "Elegir de la galería" (`image_picker`),
/// que es exactamente lo que hace el resto de la app para las fotos de perfil.
///
/// **Sin visor no se pinta nada de cámara.** Hasta el 21-ago-2026 la pantalla
/// decía "aquí no hay cámara disponible" y debajo dejaba tres caminos para lo
/// mismo — un botón "Hacer una foto", la frase "toca el disparador y elige la
/// foto" y el disparador rosa gigante—, y el que parecía el bueno abría el
/// selector de ficheros. Ahora, sin visor, la fila de mandos y el velo de abajo
/// no existen: sólo el motivo, el botón que dice la verdad y reintentar.
/// Lo que NO puede pasar —y pasaba— es quedarse en "Abriendo la cámara…" para
/// siempre: por eso toda espera tiene cuenta atrás (ver `_arrancar`).
class CamaraScreen extends ConsumerStatefulWidget {
  const CamaraScreen({super.key, this.devuelveFoto = false});

  /// Devolver la foto a quien abrió la pantalla en vez de publicarla.
  ///
  /// Se llamaba `paraChat` porque el chat fue el primero en necesitarlo, pero
  /// el comportamiento nunca tuvo nada de chat: es "captura y entrega". Ahora
  /// lo usan también las hojas de "Hacer una foto" del perfil y de la historia
  /// de ver una vez, y con el nombre viejo `paraChat: true` para subir una foto
  /// de perfil no había forma de leerlo sin pararse. Ver `abrirCamaraParaFoto`.
  final bool devuelveFoto;

  @override
  ConsumerState<CamaraScreen> createState() => _CamaraScreenState();
}

class _CamaraScreenState extends ConsumerState<CamaraScreen> with WidgetsBindingObserver {
  /// Lo que se espera como mucho a que el navegador/sistema conteste. Sin
  /// esto, `availableCameras()` o `initialize()` se pueden quedar colgados sin
  /// resolver nunca —pasa en web cuando el aviso de permiso se queda en el
  /// aire, y pasó en producción— y la pantalla se quedaba en "Abriendo la
  /// cámara…" para siempre, sin decir nada y sin salida.
  ///
  /// 15 s y no 5: quien está leyendo el aviso de permiso del navegador tarda
  /// lo suyo en decidirse, y cortarle antes sería llamar avería a una persona
  /// pensando.
  static const _espera = Duration(seconds: 15);

  CameraController? _ctrl;
  List<CameraDescription> _camaras = const [];
  int _indice = 0;
  bool _flash = false;
  bool _ocupado = false;

  /// Filtro de REALIDAD AUMENTADA (corona, orejas, gafas…), el de las
  /// burbujas de abajo. Empieza en "normal": un filtro puesto por defecto se
  /// olvida y sorprende luego en la publicación.
  ///
  /// **Aquí ya NO hay filtro de color.** Los de color (blanco y negro,
  /// vintage, sepia…) se eligen DESPUÉS de disparar, sobre la foto ya hecha,
  /// en el editor de historia (`editor_historia.dart`) — lo pidió el dueño con
  /// todas las letras: «los filtros de deslizar a la izquierda, eso va después
  /// de la foto». En el visor en directo se quedan sólo los de realidad
  /// aumentada, que son los que necesitan verte la cara para tener sentido
  /// antes de disparar.
  FiltroId _ar = FiltroId.normal;

  Timer? _relojVisor;

  /// Por qué no hay visor. `null` = lo hay o se está abriendo (`_abriendo`
  /// distingue esos dos). Se guarda el motivo y no la frase porque el idioma
  /// se resuelve al pintar, no al detectar el fallo.
  _SinVisor? _aviso;

  /// El fallo en crudo (qué aparato y qué dijo el navegador). Sólo se pinta en
  /// compilación de desarrollo: sin esto, averiguar por qué no abre en el
  /// ordenador de otra persona es ir a ciegas —el `debugPrint` se queda en la
  /// consola del navegador, que nadie mira— y el aviso de arriba está escrito
  /// para quien usa la app, no para quien la arregla.
  String? _detalle;
  bool _abriendo = true;

  /// Cuántas veces se ha intentado abrir la cámara. Sirve de matasellos: si se
  /// pulsa "reintentar" mientras el intento anterior sigue en el aire, el
  /// viejo caduca y ya no puede pisar el resultado del nuevo — que es cómo se
  /// acababa con dos visores peleándose o con un error tardío borrando un
  /// visor que ya funcionaba.
  int _intento = 0;

  /// Tope de un vídeo del disparador. 20 s es el término medio de las apps de
  /// referencia (Instagram graba 15, TikTok deja más pero con otra pantalla), y
  /// además es lo que cabe holgado en el límite de subida sin recodificar.
  static const _topeVideo = Duration(seconds: 20);

  /// Si la cámara se abrió CON micrófono. Ver `_abrirUno`: el primer intento
  /// pide sonido y los de repuesto no, así que esto no siempre es cierto.
  bool _conSonido = false;

  /// Grabando vídeo (mantener pulsado el disparador). `_desdeVideo` es cuándo
  /// empezó, para pintar el aro de progreso y el contador.
  bool _grabando = false;
  DateTime? _desdeVideo;
  Timer? _relojVideo;

  /// La cara que se está viendo AHORA MISMO en el visor, para pintarle el
  /// overlay encima antes de disparar. Es un `ValueNotifier` y no un campo del
  /// estado a propósito: cambia ~15 veces por segundo y con `setState` se
  /// reconstruiría la pantalla entera —visor, burbujas y botones— cada vez.
  /// Así sólo se repinta la capa del overlay.
  final _caraViva = ValueNotifier<List<double>?>(null);

  /// ¿La grabación en curso sale de nuestro lienzo (web) o del paquete
  /// `camera` (móvil, o navegador que no puede)? Ver `_empezarVideo`.
  bool _videoDeLienzo = false;

  Timer? _relojCara;

  /// Un recorte reciente del visor con las caras que había: es lo que pinta
  /// cada burbuja del carrusel para enseñar TU cara con ese filtro puesto en
  /// vez de un monigote. Va aparte del `setState` por lo mismo que `_caraViva`:
  /// cambia varias veces por segundo y no puede reconstruir la pantalla.
  final _vistaViva = ValueNotifier<VistaVivaFiltro?>(null);
  Timer? _relojVista;
  bool _decodificando = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _arrancar();
    // Qué filtros dejó apagados en la galería la última vez. Va sin esperar:
    // si tarda, la fila se pinta entera y se recorta al llegar la respuesta.
    cargarFiltrosArApagados().then((_) {
      if (mounted) setState(() {});
    });
    // El modelo de MediaPipe pesa ~3,6 MB y sólo hace falta al DISPARAR, así
    // que se pide sin esperarlo: la cámara se abre igual de rápido —el visor no
    // depende de esto para nada— y cuando llega la foto el modelo ya está
    // caliente. Esperarlo antes de enseñar el visor era exactamente lo que no
    // se podía hacer.
    //
    // Y con siglo y medio de retraso a propósito: montar el WASM y el modelo
    // sí ocupa el hilo principal un rato, y lanzándolo en el mismo fotograma
    // que se abre la cámara se comía los primeros gestos — deslizabas para
    // cambiar de filtro nada más entrar y no pasaba nada. Primero que la
    // pantalla responda; el modelo puede esperar un segundo y medio.
    if (kIsWeb) {
      Future.delayed(const Duration(milliseconds: 1500), () {
        if (mounted) web_ar.precargarDeteccionWeb();
      });
    }
    // Los adornos de los filtros son PNG del bundle y hay que decodificarlos
    // antes de poder pintarlos: el overlay vive en un `CustomPainter`, que es
    // sincrono y no puede esperar a nadie. Son nueve imagenes pequenas, van en
    // milisegundos; el `setState` de despues es para que las burbujas de abajo
    // se repinten ya con su corona en cuanto esten.
    precargarPiezasFiltros().then((_) {
      if (!mounted) return;
      setState(() {});
      // Y la RECETA de los adornos al puente de JS: el adorno del vídeo grabado
      // lo pinta el lienzo del navegador (ver `web/mediapipe_bridge.js`), y
      // necesita los mismos números que usa Dart para el visor. Va detrás de la
      // precarga porque la receta lleva dentro el manifiesto de vistas, que se
      // lee ahí.
      if (kIsWeb) web_ar.ponerRecetaFiltrosWeb(recetaFiltrosJson());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _relojVisor?.cancel();
    _relojVideo?.cancel();
    _pararSeguimiento();
    _caraViva.dispose();
    _vistaViva.value?.imagen.dispose();
    _vistaViva.dispose();
    _ctrl?.dispose();
    super.dispose();
  }

  /// Enciende o apaga el seguimiento de cara en vivo según haga falta: sólo
  /// hay algo que dibujar con un filtro AR puesto, y tener a MediaPipe
  /// buscando caras para nada calienta el aparato y se come la batería.
  void _ajustarSeguimiento() {
    if (!kIsWeb) return;
    // Con visor abierto SIEMPRE, no sólo con un filtro AR puesto: las burbujas
    // del carrusel enseñan tu cara con cada filtro, y para eso hace falta
    // saber dónde está aunque ahora mismo no lleves ninguno.
    final quiero = _ctrl != null;
    if (quiero == (_relojCara != null)) return;
    if (quiero) {
      web_ar.seguirCaraWeb(true);
      // 30 Hz al LEER, aunque el JS detecte a ~15: entre dos detecciones se
      // interpola, y así el overlay se mueve suave en vez de a saltos.
      _relojCara = Timer.periodic(const Duration(milliseconds: 33), (_) => _leerCara());
      // Las miniaturas van a 6 Hz: son de 60 px y ahí no se nota, y así no le
      // quitan tiempo a la detección de caras, que es lo que de verdad cuesta.
      _relojVista = Timer.periodic(const Duration(milliseconds: 160), (_) => _leerVista());
    } else {
      _pararSeguimiento();
      _caraViva.value = null;
    }
  }

  void _pararSeguimiento() {
    _relojCara?.cancel();
    _relojCara = null;
    _relojVista?.cancel();
    _relojVista = null;
    if (kIsWeb) web_ar.seguirCaraWeb(false);
  }

  /// Pide al JS un cuadrado del visor centrado en la cara y lo deja
  /// decodificado para las burbujas. Con un candado (`_decodificando`) para no
  /// encadenar decodificaciones si una tarda más que el intervalo.
  Future<void> _leerVista() async {
    if (_decodificando || !mounted) return;
    _decodificando = true;
    try {
      final f = web_ar.fotogramaCaraWeb(_ladoVista);
      final caras = _caraViva.value;
      if (f == null || caras == null) return;
      final codec = await ui.instantiateImageCodec(f.bytes);
      final img = (await codec.getNextFrame()).image;
      if (!mounted) {
        img.dispose();
        return;
      }
      final antes = _vistaViva.value;
      _vistaViva.value = VistaVivaFiltro(
        img,
        Rect.fromLTWH(f.x0, f.y0, f.corte, f.corte),
        caras,
      );
      // La anterior se suelta a mano: son 6 imágenes por segundo y sin esto la
      // memoria de la pestaña sube sin parar mientras la cámara esté abierta.
      antes?.imagen.dispose();
    } catch (e) {
      debugPrint('moodi: no se pudo leer el fotograma del visor: $e');
    } finally {
      _decodificando = false;
    }
  }

  /// El lado, en píxeles, del cuadrado que se le pide al JS. La burbuja se ve
  /// a ~54 px lógicos; 180 da margen para pantallas de 3x sin encarecer el JPEG.
  static const _ladoVista = 180;

  /// Lee la última cara del JS y la acerca a la anterior en vez de saltar a
  /// ella. Sin este suavizado el overlay tiembla: la detección tiene su ruido
  /// y a tamaño de pantalla se nota como un baile de orejas.
  void _leerCara() {
    final crudo = web_ar.caraVivaWeb();
    if (crudo == null) {
      _caraViva.value = null;
      return;
    }
    final antes = _caraViva.value;
    // Si cambia el número de caras (entra o sale alguien del encuadre) no hay
    // nada que suavizar: los huecos del array pasan a ser de otra persona y
    // mezclarlos haría que un adorno cruzara la pantalla volando.
    if (antes == null || antes.length != crudo.length || antes[0] != crudo[0]) {
      _caraViva.value = List<double>.from(crudo);
      return;
    }
    const paso = 0.4;
    final suave = List<double>.from(crudo);
    for (var i = kCabeceraCaras; i < suave.length; i++) {
      suave[i] = antes[i] + (crudo[i] - antes[i]) * paso;
    }
    _caraViva.value = suave;
  }

  /// La cámara es un recurso del sistema y hay que soltarla al irse a segundo
  /// plano: en Android, si no, al volver el visor se queda congelado.
  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    final c = _ctrl;
    if (c == null || !c.value.isInitialized) return;
    if (estado == AppLifecycleState.inactive) {
      _ctrl = null;
      c.dispose();
      if (mounted) setState(() {});
    } else if (estado == AppLifecycleState.resumed) {
      _abrir(_indice);
    }
  }

  /// Abre la cámara. **Nunca puede acabar en un giro eterno**, que es el bug
  /// que se vio en producción: en web, `availableCameras()` es la llamada que
  /// pide el permiso de cámara al navegador, y si el aviso se queda sin
  /// contestar la promesa no se resuelve jamás.
  ///
  /// La cuenta atrás no *cancela* la petición, sólo deja de esperarla EN
  /// PANTALLA: pasados `_espera` segundos se pinta el motivo y el botón de
  /// reintentar, pero la promesa sigue viva, así que si contestas al aviso del
  /// navegador un minuto más tarde el visor se abre solo, sin tocar nada. Una
  /// espera con `timeout` a secas tiraba ese permiso recién concedido a la
  /// basura y dejaba la pantalla en un error mentiroso.
  Future<void> _arrancar() async {
    final mio = ++_intento;
    if (mounted) {
      setState(() {
        _aviso = null;
        _abriendo = true;
      });
    }
    // Fuera de contexto seguro no hay nada que esperar: el navegador no expone
    // la cámara y `availableCameras()` sólo puede fallar. Sin esto, el FAB de la
    // barra —que sí abre esta pantalla siempre, porque también publica— dejaba
    // un giro de "Abriendo la cámara…" antes de dar la mala noticia.
    if (kIsWeb && !web_ar.hayCamaraDeNavegador()) {
      _sinVisor();
      return;
    }
    // Ni tampoco cuando el navegador ya ha contado las cámaras y no hay ninguna:
    // `availableCameras()` tarda lo suyo para acabar en el mismo sitio.
    if (kIsWeb && web_ar.camarasDelNavegador() == 0) {
      _sinVisor(_SinVisor.sinCamara);
      return;
    }
    final reloj = Timer(_espera, () {
      if (mio == _intento && _abriendo) {
        debugPrint('la cámara no contestó en ${_espera.inSeconds}s (se sigue esperando de fondo)');
        _sinVisor();
      }
    });
    List<CameraDescription> camaras;
    try {
      camaras = await availableCameras();
    } catch (e) {
      reloj.cancel();
      debugPrint('no se pudo listar la cámara: $e');
      _detalle = 'availableCameras: $e';
      if (mio == _intento) _sinVisor(_porQueNo(e));
      return;
    }
    reloj.cancel();
    if (mio != _intento || !mounted) return;
    _camaras = camaras;
    _detalle = '${camaras.length} aparato(s): ${camaras.map((c) => c.name).join(' · ')}';
    debugPrint('cámaras encontradas → $_detalle');
    if (camaras.isEmpty) {
      _sinVisor();
      return;
    }
    await _abrir(_indice);
  }

  /// Traduce el fallo de la cámara al motivo que se le enseña a la persona.
  ///
  /// Antes todo acababa en "aquí no hay cámara disponible", que con una webcam
  /// enchufada y el permiso concedido es sencillamente mentira: quien lo lee no
  /// puede saber si le falta hardware, si el permiso está denegado o si la
  /// cámara la tiene cogida otro programa —que es lo único que puede arreglar—.
  /// Los códigos son los del navegador (`camera_web` los pasa tal cual en
  /// `CameraException.code`) y los de los plugins de móvil.
  _SinVisor _porQueNo(Object e) {
    final codigo = e is CameraException ? e.code : '$e';
    final c = codigo.toLowerCase();
    if (c.contains('denied') || c.contains('notallowed') || c.contains('permission')) {
      return _SinVisor.permiso;
    }
    // NotReadableError / TrackStartError: el aparato está, pero lo tiene otro
    // (Teams, Meet, otra pestaña) o el sistema lo ha bloqueado.
    if (c.contains('notreadable') || c.contains('trackstart') || c.contains('inuse')) {
      return _SinVisor.ocupada;
    }
    return _SinVisor.sinCamara;
  }

  void _sinVisor([_SinVisor? motivo]) {
    if (!mounted) return;
    setState(() {
      _ctrl = null;
      _abriendo = false;
      // Mismo caso que el GPS: sin contexto seguro el navegador no da la
      // cámara, y por la LAN la app va por HTTP. Se le PREGUNTA al navegador en
      // vez de mirar el esquema, que mentía en los dos sentidos:
      // `http://localhost` sí es contexto seguro, y por HTTPS la cámara puede
      // faltar por otros motivos.
      _aviso = kIsWeb && !web_ar.hayCamaraDeNavegador()
          ? _SinVisor.https
          : (motivo ?? _SinVisor.sinCamara);
    });
  }

  /// Abre la cámara `i`, y **si esa no puede, prueba con las demás**.
  ///
  /// Windows enumera cosas que no son webcams usables: la cámara de infrarrojos
  /// de Windows Hello, las virtuales de OBS o del fabricante del portátil (que
  /// existen aunque el programa no esté abierto)… Todas salen en la lista con su
  /// `deviceId` y algunas van primero. Pedir "la que sea" (`video: true`) el
  /// navegador lo resuelve solo y coge la buena, pero el plugin pide SIEMPRE un
  /// aparato concreto, y si le toca una de esas el sistema contesta
  /// `NotReadableError`. Antes eso era el final del camino con una webcam
  /// perfectamente sana enchufada al lado.
  Future<void> _abrir(int i) async {
    final mio = _intento;
    final anterior = _ctrl;
    _ctrl = null;
    await anterior?.dispose();
    if (i >= _camaras.length) return;
    // La pedida primero y luego el resto, en orden.
    final orden = [i, for (var n = 0; n < _camaras.length; n++) if (n != i) n];
    Object ultimo = '';
    for (final n in orden) {
      if (!mounted || mio != _intento) return;
      final c = await _intentarAbrir(n, mio, (e) => ultimo = e);
      if (c == null) continue;
      if (!mounted || mio != _intento) {
        await c.dispose();
        return;
      }
      if (n != i) debugPrint('la cámara ${_camaras[i].name} no abría; se usa ${_camaras[n].name}');
      _montarVisor(c, n);
      return;
    }
    // Aquí sí se abandona de verdad (a diferencia de `_arrancar`): el permiso ya
    // está concedido a estas alturas, así que colgarse es avería, no una persona
    // pensándose el aviso del navegador.
    if (mio == _intento) _sinVisor(_porQueNo(ultimo));
  }

  /// Un solo aparato, con varios intentos. Devuelve `null` si no hubo manera.
  Future<CameraController?> _intentarAbrir(int i, int mio, void Function(Object) apunta) async {
    // **Se prueba varias veces, bajando el listón y dejando respirar en medio.**
    //
    // - **Con sonido primero**: manteniendo el disparador se graba vídeo, y un
    //   vídeo mudo no es un vídeo. Si el micrófono no está (denegado, o no hay)
    //   se reintenta sin él en vez de quedarse sin cámara: perder el sonido es
    //   molesto, perder el visor entero es la avería que se venía arrastrando.
    // - **Con una pausa entre intentos**, que es lo que arregla el
    //   `NotReadableError` de Windows. `availableCameras()` acaba de abrir la
    //   cámara dos veces para sondearla y la ha soltado hace un instante, pero
    //   `track.stop()` vuelve enseguida y el sistema tarda un poco más en
    //   soltarla de verdad: si se reabre en el mismo suspiro —y encima con otra
    //   resolución y pidiendo micrófono— el driver contesta que está ocupada.
    //   Reintentar sin pausa daba tres portazos seguidos y un aviso mintiendo
    //   sobre "otro programa" cuando no había ninguno.
    // - **Y bajando la resolución al final**: más vale visor de 640 que ninguno.
    const intentos = [
      (sonido: true, calidad: ResolutionPreset.high, pausa: Duration.zero),
      (sonido: false, calidad: ResolutionPreset.high, pausa: Duration(milliseconds: 700)),
      (sonido: false, calidad: ResolutionPreset.medium, pausa: Duration(milliseconds: 900)),
    ];
    for (final intento in intentos) {
      if (intento.pausa > Duration.zero) await Future<void>.delayed(intento.pausa);
      if (!mounted || mio != _intento) return null;
      final candidato = CameraController(_camaras[i], intento.calidad, enableAudio: intento.sonido);
      try {
        await candidato.initialize().timeout(_espera);
        // Con qué intento se ha abierto: es lo ÚNICO que sabe si el micrófono
        // está dentro o no, y hay que decirlo mientras se graba (ver
        // `_contadorVideo`). Sin esto, el aviso de "se está grabando el sonido"
        // sería un adorno que a veces mentiría: en el segundo y tercer intento
        // la cámara se abre SIN audio.
        _conSonido = intento.sonido;
        return candidato;
      } catch (e) {
        // `TimeoutException` incluida: da igual si falló o si se quedó colgada,
        // el resultado para quien mira es el mismo.
        apunta(e);
        _detalle = '${_camaras[i].name}: $e';
        debugPrint('no abrió "${_camaras[i].name}" (sonido: ${intento.sonido}, ${intento.calidad.name}): $e');
        await candidato.dispose();
      }
    }
    return null;
  }

  void _montarVisor(CameraController c, int i) {
    setState(() {
      _ctrl = c;
      _indice = i;
      _aviso = null;
      _abriendo = false;
      _flash = false;
    });
    // El visor en directo va SIEMPRE limpio: el color se elige después de la
    // foto. Se limpia igualmente el `filter:` del `<video>` de web —al acabar
    // el fotograma y otra vez un pelín después, que el nodo tarda en montarse—
    // porque una pestaña vieja o una recarga en caliente pueden dejar puesto
    // el CSS del filtro anterior y entonces el visor sale teñido sin que nadie
    // lo haya pedido. Es idempotente.
    WidgetsBinding.instance.addPostFrameCallback((_) => _limpiarVisor());
    _relojVisor?.cancel();
    _relojVisor = Timer(const Duration(milliseconds: 500), _limpiarVisor);
    _ajustarSeguimiento();
  }

  Future<void> _girar() async {
    if (_camaras.length < 2 || _ocupado) return;
    await _abrir((_indice + 1) % _camaras.length);
  }

  Future<void> _alternarFlash() async {
    final c = _ctrl;
    if (c == null || !c.value.isInitialized) return;
    final quiero = !_flash;
    try {
      await c.setFlashMode(quiero ? FlashMode.always : FlashMode.off);
      setState(() => _flash = quiero);
    } catch (e) {
      // En web (y en cámaras frontales de muchos móviles) no hay flash.
      debugPrint('sin flash: $e');
      if (mounted) showToast(context, context.t.cameraNoFlash);
    }
  }

  /// **El disparador sólo dispara.** Si no hay visor no se pinta siquiera (ver
  /// `build`), así que aquí ya no hay rama de "sin cámara": la que había caía
  /// al selector de ficheros, y era la que hacía que un botón llamado "Hacer
  /// una foto" no hiciera ninguna foto. Sin cámara la pantalla ofrece
  /// "Elegir de la galería", que es `_galeria` y dice lo que hace.
  Future<void> _disparar() async {
    final c = _ctrl;
    if (_ocupado || c == null || !c.value.isInitialized) return;
    setState(() => _ocupado = true);
    try {
      final x = await c.takePicture();
      // En web un `XFile` no tiene camino en disco (y ML Kit lo pide): ahí
      // la cara la busca MediaPipe sobre los bytes, ver `core/filtros.dart`.
      final ruta = kIsWeb ? null : x.path;
      final elegida = await fotoDesdeArchivo(x);
      if (mounted) {
        final procesada = await _procesarFiltro(elegida, ruta);
        if (mounted) await _entregar(procesada);
      }
    } catch (e) {
      debugPrint('no se pudo hacer la foto: $e');
      if (mounted) showToast(context, context.t.toastPhotoTakeError);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  /// Hornea el adorno de realidad aumentada sobre la foto recién disparada.
  /// Sólo se llama con fotos del visor propio: la foto de galería y la del
  /// selector del sistema (cuando no hay visor) salen sin tocar.
  ///
  /// **El color no se hornea aquí**: se elige después, en el editor, y se
  /// hornea allí al publicar o enviar (ver `editor_historia.dart`).
  Future<FotoElegida> _procesarFiltro(FotoElegida foto, String? ruta) {
    if (_ar == FiltroId.normal) return Future.value(foto);
    return aplicarFiltros(
      foto,
      color: FiltroId.normal,
      ar: _ar,
      rutaArchivo: ruta,
      sinDeteccion: () {
        if (mounted) showToast(context, context.t.cameraFilterUnavailable);
      },
    );
  }

  Future<void> _galeria() async {
    if (_ocupado) return;
    setState(() => _ocupado = true);
    try {
      final elegida = await elegirFoto(ImageSource.gallery);
      if (elegida != null && mounted) await _entregar(elegida);
    } catch (e) {
      debugPrint('no se pudo elegir la foto: $e');
      if (mounted) showToast(context, context.t.toastGalleryError);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  // ── Vídeo: mantener pulsado el disparador ───────────────────────────────
  /// Toque corto en el disparador = foto. **Mantener pulsado = vídeo**, y se
  /// para al soltar, como en Instagram o WhatsApp. No hay botón de "modo
  /// vídeo" a propósito: el gesto ya lo dice, y un modo más es un sitio más
  /// donde quedarse atrapado.
  Future<void> _empezarVideo() async {
    final c = _ctrl;
    if (c == null || !c.value.isInitialized || _ocupado || _grabando) return;
    // En web se graba desde un LIENZO propio (vídeo + adorno AR + micrófono),
    // no del flujo crudo de la cámara: ver `empezarVideoLienzoWeb`. Si el
    // navegador no puede, se cae al camino de siempre — un vídeo sin adorno es
    // mejor que ningún vídeo.
    //
    // **El vídeo se graba SIN filtro de color, y es una decisión, no un
    // descuido.** Antes el lienzo pintaba el `filter:` de CSS que estuviera
    // puesto en el visor, porque el color se elegía antes de grabar. Ahora el
    // color se elige después, sobre lo ya capturado, y un vídeo ya grabado no
    // se puede volver a teñir sin recodificarlo entero (20 s de espera en el
    // botón de publicar) ni pintarle el color al reproducirlo sin tocar el
    // reproductor de historias, que es de otro. Así que el carrusel de color
    // **no se ofrece con vídeo** (ver `editor_historia.dart`): el vídeo sale
    // como sale de la cámara, con su adorno de realidad aumentada horneado
    // igual que antes. Lo que se pierde es el color EN el vídeo; lo que se gana
    // es que nadie elija un filtro que luego no iba a salir.
    _videoDeLienzo = kIsWeb &&
        await web_ar.empezarVideoLienzoWeb(
          '',
          esAr(_ar) ? _ar.name : null,
        );
    if (!_videoDeLienzo) {
      try {
        await c.startVideoRecording();
      } catch (e) {
        debugPrint('no se pudo empezar a grabar: $e');
        if (mounted) showToast(context, context.t.toastPhotoTakeError);
        return;
      }
    }
    if (!mounted) {
      await _cerrarGrabacion();
      return;
    }
    setState(() {
      _grabando = true;
      _desdeVideo = DateTime.now();
    });
    // Refresca el aro de progreso y el contador, y corta solo al llegar al
    // tope: un vídeo sin tope acaba siendo un fichero que no se puede subir.
    _relojVideo?.cancel();
    _relojVideo = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (!mounted || !_grabando) return;
      if (DateTime.now().difference(_desdeVideo!) >= _topeVideo) {
        _pararVideo();
      } else {
        setState(() {});
      }
    });
  }

  Future<void> _pararVideo() async {
    final c = _ctrl;
    if (!_grabando || c == null) return;
    _relojVideo?.cancel();
    _relojVideo = null;
    setState(() {
      _grabando = false;
      _ocupado = true;
    });
    try {
      Uint8List bytes;
      String tipo;
      if (_videoDeLienzo) {
        if (kDebugMode) debugPrint('adorno del vídeo: ${web_ar.fpsAdornoWeb().toStringAsFixed(1)}/s');
        final r = await web_ar.pararVideoLienzoWeb();
        _videoDeLienzo = false;
        if (r == null) {
          if (mounted) showToast(context, context.t.toastPhotoTakeError);
          return;
        }
        bytes = r.bytes;
        tipo = r.tipo.startsWith('video/') ? r.tipo : 'video/webm';
        // Sin micro se graba igual, pero mudo: se dice, en vez de entregar un
        // vídeo silencioso y que parezca que la app está rota.
        if (!r.audio && mounted) showToast(context, context.t.cameraNoMic);
      } else {
        final x = await c.stopVideoRecording();
        bytes = await x.readAsBytes();
        // El tipo del `XFile` puede venir vacío en web. `camera_web` graba con
        // `MediaRecorder`, que en la práctica escupe WebM en todos los
        // navegadores que soportan grabar; en móvil el paquete da MP4.
        tipo = x.mimeType ?? '';
        if (!tipo.startsWith('video/')) tipo = kIsWeb ? 'video/webm' : 'video/mp4';
      }
      final video = FotoElegida(bytes: bytes, contentType: tipo);
      if (!mounted) return;
      // El vídeo no pasa por `aplicarFiltros` (eso hornea PÍXELES de una
      // imagen): en web ya sale con el filtro dentro porque se ha grabado del
      // lienzo donde se pintaban vídeo y adorno. En móvil sigue saliendo
      // crudo — ahí el visor es una textura de Flutter y no hay lienzo del
      // navegador del que grabar.
      await _entregar(video);
    } catch (e) {
      debugPrint('no se pudo cerrar el vídeo: $e');
      if (mounted) showToast(context, context.t.toastPhotoTakeError);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  /// Corta la grabación pase lo que pase (se usa al desmontar la pantalla).
  Future<void> _cerrarGrabacion() async {
    if (_videoDeLienzo) {
      _videoDeLienzo = false;
      await web_ar.pararVideoLienzoWeb();
    } else {
      try {
        await _ctrl?.stopVideoRecording();
      } catch (_) {}
    }
  }

  /// Cuánto lleva grabado, de 0 a 1, para el aro del disparador.
  double get _progresoVideo {
    final d = _desdeVideo;
    if (d == null) return 0;
    return (DateTime.now().difference(d).inMilliseconds / _topeVideo.inMilliseconds).clamp(0.0, 1.0);
  }

  /// Entrega la captura a quien abrió la cámara. **La cámara no publica ni
  /// envía nada**: captura y suelta.
  ///
  /// - De las hojas de "Hacer una foto" (chat, perfil, historia de ver una
  ///   vez) se devuelve tal cual y decide quien la pidió — ver
  ///   `abrirCamaraParaFoto`.
  /// - Del flujo de historia se pasa primero por el **editor de historia**
  ///   (texto, stickers, música, pincel — `editor_historia.dart`) y de ahí a
  ///   S71, que es donde se elige el mood y se publica. Antes se iba directo a
  ///   publicar y no había forma de escribir nada encima de la foto.
  ///
  /// El vídeo pasa por el MISMO editor que la foto. Antes se lo saltaba
  /// —"el editor aplana capas sobre una imagen y no sabe pintar sobre vídeo"—
  /// y grabar un vídeo se comía el texto, los stickers, el pincel y la música.
  /// Ya sí sabe: con vídeo, el editor lo pone de fondo en bucle y lo que aplana
  /// es **sólo la capa de adornos**, que el visor vuelve a poner encima mientras
  /// el vídeo se reproduce. Ver `editor_historia.dart` (`_aplanar`).
  Future<void> _entregar(FotoElegida f) async {
    if (widget.devuelveFoto) {
      Navigator.of(context).pop(f);
      return;
    }
    final esVideo = f.contentType.startsWith('video/');
    // Con vídeo, lo que se le pasa al editor como "foto" es el propio vídeo:
    // el editor ya sabe que ahí no hay imagen que pintar.
    final edicion = await abrirEditorHistoria(context, f, video: esVideo ? f : null);
    // Cancelar el editor cancela la publicación, no la cámara: se vuelve al
    // visor y se puede repetir la toma.
    if (edicion == null || !mounted) return;
    await _publicar(edicion);
  }

  /// **Dar a compartir publica.** Sin pantalla intermedia.
  ///
  /// Aquí había un `push(PublicarScreen)`: una pantalla que preguntaba otra vez
  /// «¿Con qué mood?» con la lista entera de moods, cuando el editor ACABA de
  /// preguntarlo al dar a compartir. Un paso de más entre querer compartir algo
  /// y compartirlo, y encima el mismo paso dos veces. Lo que llevaba dentro no
  /// se ha tirado, se ha repartido:
  ///
  /// - **el mood** — lo trae `EdicionHistoria.mood`, que es lo que eligió la
  ///   hoja del editor; si no hay, vale el que lleves puesto hoy. Cambiarlo
  ///   sigue siendo posible y sin estorbar: es esa hoja, no una pantalla.
  /// - **"Añade una frase (opcional)"** — se ha ido, porque es redundante: el
  ///   editor tiene el botón **Aa**, que pone el texto ENCIMA de la foto, con
  ///   su fuente y donde tú lo pongas. Un pie de foto aparte era otra caja para
  ///   lo mismo, peor.
  /// - **"a las 24 h se va a tu archivo"** — no se pierde: lo dice el aviso de
  ///   después de publicar (`toastStoryPublished`, que ya existía y usa el
  ///   perfil), y la propia tarjeta de la historia lleva su pastilla de "24 h".
  /// - **"Solo para quien está cerca · a menos de 500 m"** — esto es QUIÉN VE
  ///   tu foto, así que no se ha borrado sin más: queda **fijo en activado**,
  ///   que es exactamente como estaba el interruptor por defecto. Nadie
  ///   publica para más gente que antes; en todo caso para menos. Ampliarlo a
  ///   "todo el mundo" con un interruptor que casi nadie lee sería el único
  ///   cambio de verdad peligroso, y ése no se hace aquí.
  Future<void> _publicar(EdicionHistoria e) async {
    var mood = e.mood ?? ref.read(meProvider).value?.activeMood;
    // "No molestar" no es un mood con el que enseñar una foto: publicar es
    // justo lo contrario de no querer que te molesten.
    if (mood == Mood.noMolestar) mood = null;
    if (mood == null) {
      // El caso raro: ni el editor lo devolvió ni llevas mood puesto hoy. Se
      // pregunta con la hoja pequeña de siempre, no con una pantalla.
      await showMoodPickerSheet(context, ref);
      if (!mounted) return;
      mood = ref.read(meProvider).value?.activeMood;
      if (mood == null || mood == Mood.noMolestar) return;
    }
    final m = mood;
    setState(() => _ocupado = true);
    try {
      final fotoId = await ref
          .read(repoProvider)
          .publicarHistoria(
            e.foto,
            mood: m,
            // Ver la nota de arriba: el alcance queda como venía marcado.
            soloCerca: true,
            video: e.video,
            videoDuracion: e.videoDuracion,
            // Si se silenció en el editor, la historia se publica callada. Ver
            // `Foto.sinSonido`: el mp4 conserva su audio, lo que se apaga es el
            // volumen al verla.
            sinSonido: e.sinSonido,
            musicaTitulo: e.musica?.titulo,
            musicaUrl: e.musica?.url,
            musicaInicio: e.musica?.inicio ?? 0,
            musicaDuracion: e.musica?.duracion ?? 0,
          );
      // ── LAS ETIQUETAS, DESPUÉS DE PUBLICAR Y APARTE ────────────────────
      // Después y no dentro a propósito: si esto falla, la historia YA está
      // publicada y no se pierde. Lo peor que puede pasar es una historia sin
      // los nombres, no una foto perdida por un permiso.
      //
      // Las que no entren —alguien que dejó de seguirte entre abrir la hoja y
      // darle a compartir— se caen solas dentro de `etiquetar`, sin error rojo:
      // lo único que no ha pasado es que salga esa persona.
      if (fotoId != null && e.etiquetados.isNotEmpty) {
        await ref.read(repoProvider).etiquetar(fotoId, e.etiquetados.map((u) => u.uid));
      }
      if (!mounted) return;
      // Lo de las 24 h, que era el único dato útil de la pantalla que se ha
      // ido. La clave ya existía: la usa publicar desde el perfil.
      showToast(context, context.t.toastStoryPublished);
      await Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => CompartirFotoScreen(bytes: e.foto.bytes, mood: m)));
    } on FotoError catch (err) {
      if (mounted) showToast(context, mensajeFotoError(context.t, err));
    } on MoodSoloAdultos {
      // Menor con fiesta/after o alcohol en la frase (`core/menores.dart`).
      if (mounted) showToast(context, context.t.moodSoloAdultos);
    } catch (err) {
      debugPrint('no se pudo publicar la historia: $err');
      if (mounted) showToast(context, context.t.toastPublishError);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  /// El visor en directo va limpio de color. En web hay que decírselo al
  /// `<video>` con CSS: el `filter:` que pusiera una sesión anterior (o una
  /// recarga en caliente) se queda pegado al nodo. Ver `core/filtros_web.dart`.
  void _limpiarVisor() {
    if (kIsWeb) web_ar.ponerFiltroVisorWeb('');
  }

  @override
  Widget build(BuildContext context) {
    final c = _ctrl;
    final hayVisor = c != null && c.value.isInitialized;
    // Pantalla completa de verdad: la imagen es el fondo de la pantalla entera
    // (edge to edge) y TODO lo demás flota encima. Antes el visor era un
    // rectángulo con margen dentro de una `Column` y quedaban dos franjas
    // negras enormes arriba y abajo — media pantalla desperdiciada.
    return Scaffold(
      backgroundColor: T.ink,
      body: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onDoubleTap: _girar,
            child: hayVisor ? _visor(c) : _placeholder(context),
          ),
          // El overlay AR EN VIVO, pegado a la cara mientras apuntas. Va justo
          // encima del visor y debajo de todo lo demás, y sólo se repinta él:
          // se cuelga del `ValueNotifier` de la cara, no del `setState` de la
          // pantalla.
          if (hayVisor && esAr(_ar))
            Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(
                  // `ClipRect` por lo mismo que el visor: el overlay repite la
                  // cuenta de "cubrir" del vídeo y, con la ventana muy ancha,
                  // una corona puede caer fuera del área de la cámara. Un
                  // `CustomPaint` no recorta solo.
                  child: ClipRect(
                    child: CustomPaint(painter: _PintorArVivo(_caraViva, _ar)),
                  ),
                ),
              ),
            ),
          // Velos de arriba y abajo: los controles son blancos y sin esto se
          // pierden sobre una foto clara. `IgnorePointer` para que el gesto de
          // deslizar siga llegando a la imagen que hay debajo.
          const _Velo(alineacion: Alignment.topCenter, alto: 170),
          // El velo de abajo existe para que los mandos blancos se lean sobre
          // una foto clara. Sin visor no hay ni foto ni mandos: pintarlo sólo
          // ensuciaba el fondo del aviso.
          if (hayVisor) const _Velo(alineacion: Alignment.bottomCenter, alto: 320),
          SafeArea(
            child: Column(
              children: [
                _cabecera(context),
                const Spacer(),
                if (_grabando) _contadorVideo(),
                // Los filtros sólo tienen sentido con visor propio: la cámara
                // del sistema y la galería no pasan por aquí. Grabando se
                // esconden: no se cambia de filtro a media toma.
                if (hayVisor && !_grabando)
                  _BurbujasAr(
                    elegido: _ar,
                    vista: _vistaViva,
                    onElegir: (f) => setState(() {
                      _ar = f;
                      _ajustarSeguimiento();
                    }),
                  ),
                // **Sin visor no hay mandos de cámara.** Ni galería, ni
                // disparador, ni girar: el disparador rosa gigante prometía una
                // foto que ahí no se puede hacer (abría el selector de ficheros)
                // y encima competía con el botón del aviso y con la frase
                // "toca el disparador". Tres puertas para lo mismo, y la que
                // parecía la buena mentía. Ahora, sin visor, la pantalla es
                // otra cosa: el aviso de `_placeholder` con UN solo camino.
                if (hayVisor) _controles(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Cabecera flotante: cerrar · "Nueva foto" · flash. Los iconos van sobre
  /// una chapa translúcida para que se lean encima de cualquier foto.
  Widget _cabecera(BuildContext context) {
    // El flash es de la cámara: sin visor no enciende nada. Pintarlo allí era
    // un mando más de cámara en la pantalla que acaba de decir que no hay
    // cámara, y pulsarlo sólo sacaba el aviso de "esta cámara no tiene flash".
    final hayVisor = _ctrl?.value.isInitialized ?? false;
    return SizedBox(
      height: T.hHeader,
      child: Row(
        children: [
          const SizedBox(width: T.s3),
          _Chapa(
            icono: Icons.close,
            color: T.white,
            etiqueta: context.t.commonClose,
            onTap: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: Center(
              child: Text(
                context.t.cameraTitle,
                style: T.label.copyWith(fontSize: 16, color: T.white, shadows: _sombraTexto),
              ),
            ),
          ),
          if (hayVisor)
            _Chapa(
              icono: _flash ? Icons.flash_on : Icons.flash_off,
              color: _flash ? T.pink : T.white,
              // El botón se llama "Flash" (`cameraFlash`), que es distinto del
              // aviso de que esta cámara no lo tiene (`cameraNoFlash`): con
              // aquél, un lector de pantalla anunciaba una avería donde hay un
              // botón. Sin etiqueta, sencillamente no existía.
              etiqueta: context.t.cameraFlash,
              onTap: _alternarFlash,
            )
          else
            const SizedBox(width: 40),
          const SizedBox(width: T.s3),
        ],
      ),
    );
  }

  /// Fila de abajo: galería · disparador · girar cámara. **La galería tiene
  /// una sola entrada**, este icono. La píldora "Ahora / Galería" que había
  /// encima se ha quitado: no era un selector de modo con lógica detrás —
  /// "Ahora" estaba fija en activa con un `onTap` vacío y "Galería" llamaba a
  /// `_galeria`, exactamente lo mismo que este icono. Eran dos puertas a la
  /// misma habitación.
  Widget _controles() => Padding(
    padding: const EdgeInsets.fromLTRB(36, 12, 36, 24),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        // **Los tres mandos van etiquetados.** No es sólo cortesía con quien usa
        // lector de pantalla: sin `Semantics` no existen en el árbol de
        // accesibilidad, y ahí es donde los busca el QA de navegador — el
        // barrido de la cámara los daba por "no encontrados" estando en
        // pantalla, y una avería en un botón que no se puede ni pulsar desde la
        // prueba no la ve nadie hasta que la cuenta el dueño.
        Semantics(
          button: true,
          label: context.t.cameraGallery,
          child: GestureDetector(
            onTap: _galeria,
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(color: T.white.withValues(alpha: 0.18), borderRadius: T.brSm),
              child: const Icon(Icons.photo_library_outlined, size: 22, color: T.white),
            ),
          ),
        ),
        // **Toque = foto · mantener pulsado = vídeo.** Los dos gestos caben en
        // el mismo `GestureDetector`: `onTap` sólo salta si se suelta pronto y
        // `onLongPressStart` a los ~0,5 s de aguantar, así que no compiten.
        // `onLongPressEnd` y `onLongPressCancel` cierran el vídeo pase lo que
        // pase — si sólo se cerrara al soltar limpio, arrastrar el dedo fuera
        // del botón dejaba la cámara grabando para siempre.
        Semantics(
          button: true,
          label: context.t.photoSourceCamera,
          child: GestureDetector(
            onTap: _grabando ? null : _disparar,
            onLongPressStart: (_) => _empezarVideo(),
            onLongPressEnd: (_) => _pararVideo(),
            onLongPressCancel: _pararVideo,
            child: SizedBox(
              width: 76,
              height: 76,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // El aro de fuera: blanco quieto, y mientras se graba se va
                  // rellenando de rosa hasta el tope de 20 s. Es la única pista
                  // de cuánto queda, y sin ella grabar es a ciegas.
                  if (_grabando)
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: _progresoVideo,
                        strokeWidth: 4,
                        color: T.pink,
                        backgroundColor: T.white.withValues(alpha: 0.35),
                      ),
                    )
                  else
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.fromBorderSide(BorderSide(color: T.white, width: 4)),
                      ),
                      child: SizedBox.expand(),
                    ),
                  if (_ocupado)
                    const SizedBox(
                      width: 30,
                      height: 30,
                      child: CircularProgressIndicator(strokeWidth: 2.4, color: T.white),
                    )
                  else
                    // Grabando, el botón se encoge a un cuadrado rojo: la forma
                    // de "parar" de toda la vida.
                    AnimatedContainer(
                      duration: T.mFast,
                      width: _grabando ? 30 : 60,
                      height: _grabando ? 30 : 60,
                      decoration: BoxDecoration(
                        color: _grabando ? const Color(0xFFE5342B) : T.pink,
                        shape: _grabando ? BoxShape.rectangle : BoxShape.circle,
                        borderRadius: _grabando ? T.brSm : null,
                      ),
                    ),
                ],
              ),
            ),
            ),
        ),
        Semantics(
          button: true,
          enabled: _camaras.length > 1,
          label: context.t.callSwitchCamera,
          child: GestureDetector(
            onTap: _girar,
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(color: T.white.withValues(alpha: 0.18), borderRadius: T.brSm),
              child: Icon(
                Icons.cameraswitch_outlined,
                size: 24,
                color: _camaras.length > 1 ? T.white : T.gray400,
              ),
            ),
          ),
        ),
      ],
    ),
  );

  /// Contador mm:ss mientras se graba, con el punto rojo delante. Va encima
  /// del disparador y sustituye a las burbujas de filtros, que ahí no pintan
  /// nada mientras se graba.
  Widget _contadorVideo() {
    final seg = DateTime.now().difference(_desdeVideo ?? DateTime.now()).inSeconds;
    final tope = _topeVideo.inSeconds;
    return Padding(
      padding: const EdgeInsets.only(bottom: T.s3),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: T.s3, vertical: 6),
            decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.45), borderRadius: T.brFull),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const DecoratedBox(
                  decoration: BoxDecoration(color: Color(0xFFE5342B), shape: BoxShape.circle),
                  child: SizedBox(width: 8, height: 8),
                ),
                const SizedBox(width: 8),
                Text(
                  '0:${seg.toString().padLeft(2, '0')} / 0:${tope.toString().padLeft(2, '0')}',
                  style: T.label.copyWith(fontSize: 13, color: T.white, shadows: _sombraTexto),
                ),
              ],
            ),
          ),
          // **Que se está grabando el SONIDO se dice.** No estaba en ninguna
          // parte: podías grabar en un bar sin saber que te llevabas la
          // conversación de la mesa de al lado. Va debajo del contador, encendido
          // y con el micrófono dibujado, mientras dura la toma.
          //
          // Sólo cuando de verdad hay micrófono (`_conSonido`): la cámara se
          // abre sin audio en los intentos de repuesto, y un aviso que a veces
          // miente es peor que no tenerlo.
          if (_conSonido) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: T.s3, vertical: 5),
              decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.45), borderRadius: T.brFull),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.mic, size: 14, color: T.white),
                  const SizedBox(width: 6),
                  Text(
                    context.t.cameraRecordingSound,
                    style: T.caption.copyWith(fontSize: 12, color: T.white, shadows: _sombraTexto),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// El visor a sangre: se escala a cubrir la pantalla entera y **lo que sobra
  /// se recorta**, como el visor de cualquier cámara de móvil.
  ///
  /// El recorte es lo importante y no estaba: `BoxFit.cover` hace, por
  /// definición, que el hijo sea MÁS GRANDE que el hueco, y un `FittedBox`
  /// viene con `clipBehavior: Clip.none`. En un móvil no se notaba —el hueco
  /// es la pantalla entera y lo que se sale se queda fuera del cristal—, pero
  /// en el navegador de escritorio, con la app en una columna estrecha en
  /// mitad del monitor, el vídeo se derramaba de lado a lado y tapaba media
  /// pantalla por fuera de la app. `ClipRect` lo corta en el borde.
  ///
  /// **Los lados sólo se cambian fuera de web.** En Android/iOS `previewSize`
  /// viene con la orientación del SENSOR (horizontal aunque el visor se vea
  /// vertical) y hay que dárselos al revés. En web no: `camera_web` saca la
  /// medida del propio `<video>`, que ya viene como se ve. Cambiarlos allí
  /// metía un zoom disparatado —una cara entera se quedaba en media boca a
  /// pantalla completa— porque se estaba metiendo un vídeo vertical en un
  /// hueco horizontal.
  Widget _visor(CameraController c) {
    final p = c.value.previewSize;
    if (p == null) return ClipRect(child: CameraPreview(c));
    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        clipBehavior: Clip.hardEdge,
        child: SizedBox(
          width: kIsWeb ? p.width : p.height,
          height: kIsWeb ? p.height : p.width,
          child: CameraPreview(c),
        ),
      ),
    );
  }

  /// Lo que se ve cuando no hay visor. **Nunca se queda en "Abriendo la
  /// cámara…" para siempre**: o hay visor, o hay un motivo escrito, un botón
  /// de reintentar y la salida por la galería. El giro eterno era el bug que
  /// se vio en producción.
  Widget _placeholder(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: T.s8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_abriendo) ...[
            const SizedBox(width: 34, height: 34, child: CircularProgressIndicator(strokeWidth: 2.4, color: T.white)),
            const SizedBox(height: T.s4),
            Text(
              context.t.cameraOpening,
              textAlign: TextAlign.center,
              style: T.body.copyWith(fontSize: 15, color: T.white),
            ),
          ] else ...[
            const Icon(Icons.videocam_off_outlined, size: 48, color: T.gray400),
            const SizedBox(height: T.s3),
            Text(
              switch (_aviso) {
                _SinVisor.https => context.t.cameraNoHttps,
                _SinVisor.permiso => context.t.cameraBlocked,
                _SinVisor.ocupada => context.t.cameraBusy,
                _ => context.t.cameraUnavailable,
              },
              textAlign: TextAlign.center,
              style: T.body.copyWith(fontSize: 15, color: T.white),
            ),
            const SizedBox(height: T.s2),
            // Qué SÍ se puede hacer aquí. Antes esta línea decía "toca el
            // disparador y elige la foto": mandaba a un botón que ya no está y
            // llamaba "disparador" a lo que abría el selector de ficheros.
            Text(
              context.t.cameraPickInstead,
              textAlign: TextAlign.center,
              // Sobre el fondo negro del visor apagado: blanco atenuado, para
              // que quede por debajo del aviso de arriba sin desaparecer.
              style: T.caption.copyWith(color: T.white.withValues(alpha: 0.75)),
            ),
            const SizedBox(height: T.s2),
            // Sólo en desarrollo: qué aparatos vio y qué dijo el navegador al
            // abrirlos. Es lo único que permite arreglar esto en el ordenador de
            // otra persona sin pedirle que abra la consola.
            if (kDebugMode && _detalle != null) ...[
              const SizedBox(height: T.s2),
              Text(
                _detalle!,
                textAlign: TextAlign.center,
                style: T.caption.copyWith(fontSize: 11, color: T.gray400),
              ),
            ],
            const SizedBox(height: T.s4),
            // **La salida, y una sola.** Elegir una foto del aparato es lo
            // único que funciona sin cámara, así que es lo único que se ofrece
            // — y el botón dice exactamente eso. Antes ponía "Hacer una foto"
            // y no hacía ninguna: llamaba a `_disparar`, que sin visor cae al
            // selector de ficheros. Prometer una cámara en la pantalla que
            // acaba de decir que no hay cámara era el sinsentido.
            SizedBox(
              width: 220,
              child: PrimaryButton(context.t.photoSourceGallery, onTap: _ocupado ? null : _galeria),
            ),
            // Reintentar sólo si el navegador PUEDE dar cámara y no la dio
            // (permiso denegado, sensor ocupado, otra pestaña usándola). Por
            // HTTP no la va a dar por mucho que se insista, y un botón que no
            // puede funcionar es peor que no tenerlo. Va con icono y sin texto
            // para no inventar una clave de idioma nueva en los cinco `.arb`.
            if (_aviso != _SinVisor.https) ...[
              const SizedBox(height: T.s3),
              _Chapa(icono: Icons.refresh, color: T.white, onTap: _arrancar),
            ],
          ],
        ],
      ),
    ),
  );
}

/// Por qué no hay visor de cámara.
///
/// No es cosmética: cada motivo se arregla de una manera (o de ninguna), y
/// enseñar siempre "aquí no hay cámara" mandaba a buscar un aparato que estaba
/// enchufado. `permiso` se quita en el candado de la barra de direcciones,
/// `ocupada` cerrando el programa que la tiene cogida, `https` no se quita.
enum _SinVisor { https, sinCamara, permiso, ocupada }

/// Sombra bajo los textos blancos que van encima de la foto: sin ella, un
/// texto blanco sobre cielo blanco desaparece.
const _sombraTexto = [Shadow(color: Color(0xB3000000), blurRadius: 6, offset: Offset(0, 1))];

/// Degradado negro→transparente pegado a un borde de la pantalla. Es sólo
/// decoración: no captura toques, para que el gesto de deslizar el filtro
/// siga llegando al visor que hay debajo.
class _Velo extends StatelessWidget {
  const _Velo({required this.alineacion, required this.alto});

  final Alignment alineacion;
  final double alto;

  @override
  Widget build(BuildContext context) {
    final arriba = alineacion == Alignment.topCenter;
    return IgnorePointer(
      child: Align(
        alignment: alineacion,
        child: Container(
          height: alto,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: arriba ? Alignment.topCenter : Alignment.bottomCenter,
              end: arriba ? Alignment.bottomCenter : Alignment.topCenter,
              colors: [Colors.black.withValues(alpha: arriba ? 0.55 : 0.7), Colors.transparent],
            ),
          ),
        ),
      ),
    );
  }
}

/// Botón redondo translúcido de la cabecera flotante.
class _Chapa extends StatelessWidget {
  const _Chapa({required this.icono, required this.color, required this.onTap, this.etiqueta});

  final IconData icono;
  final Color color;
  final VoidCallback onTap;

  /// Cómo se llama este botón para quien no ve el icono (y para el QA de
  /// navegador, que busca por ahí). Opcional: la chapa de reintentar ya va
  /// debajo de un texto que lo explica y ponerle nombre sería repetirlo.
  final String? etiqueta;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: etiqueta,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: T.touchMin,
          height: T.touchMin,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.28), shape: BoxShape.circle),
          child: Icon(icono, size: 21, color: color),
        ),
      ),
    );
  }
}

/// Fila de burbujas de los filtros de realidad aumentada, justo encima del
/// disparador, al estilo Instagram/Snapchat: **la elegida va siempre en el
/// centro y más grande**, las vecinas se ven más pequeñas y difuminadas, y al
/// cambiar todo se desliza con animación en vez de saltar.
///
/// Es un `PageView` y no un `ListView` por tres cosas que salen gratis y a
/// mano no: engancha (nunca se queda a medio filtro), la página elegida queda
/// centrada por construcción, y **no se desborda de la pantalla** — cada
/// página mide una fracción del ancho, sea cual sea el aparato.
///
/// Las burbujas no llevan emoji, llevan la miniatura del filtro pintada por
/// nosotros (`pintarMiniatura`, en `core/filtros.dart`): en la build web no
/// hay fuente de emoji en color y salían cuadraditos vacíos. Además así la
/// burbuja del perrito lleva sus orejas y su lengua — se elige por lo que se
/// ve, no por adivinar qué quería decir el emoji.
class _BurbujasAr extends StatefulWidget {
  const _BurbujasAr({required this.elegido, required this.onElegir, required this.vista});

  final FiltroId elegido;
  final ValueChanged<FiltroId> onElegir;

  /// El recorte del visor que enseña cada burbuja. Ver `VistaVivaFiltro`.
  final ValueListenable<VistaVivaFiltro?> vista;

  @override
  State<_BurbujasAr> createState() => _BurbujasArState();
}

class _BurbujasArState extends State<_BurbujasAr> {
  /// Los filtros que hay ahora mismo en la fila. Se relee en cada `build`
  /// porque la galería puede haber apagado o encendido alguno.
  List<FiltroId> get _lista => filtrosArVisibles;
  /// Ancho de cada página en fracción de pantalla. Con ~0,21 caben cinco
  /// burbujas de lado a lado en un móvil: la elegida en medio y dos a cada
  /// lado asomando.
  static const _fraccion = 0.21;
  static const _burbuja = 62.0;

  /// Tope de ancho de la fila (ver `build`). Un `SizedBox` más ancho que su
  /// hueco se recorta al hueco, así que esto funciona como máximo y no como
  /// ancho fijo: en un móvil manda la pantalla, en un portátil manda esto.
  static const _anchoMax = 380.0;

  late final PageController _pc;
  double _pagina = 0;

  @override
  void initState() {
    super.initState();
    final i = _lista.indexOf(widget.elegido);
    _pagina = (i < 0 ? 0 : i).toDouble();
    _pc = PageController(initialPage: _pagina.round(), viewportFraction: _fraccion);
    // Redibuja mientras el dedo arrastra para que las escalas acompañen al
    // gesto en vez de saltar al soltar.
    _pc.addListener(() {
      final p = _pc.page;
      if (p != null && p != _pagina && mounted) setState(() => _pagina = p);
    });
  }

  @override
  void didUpdateWidget(covariant _BurbujasAr anterior) {
    super.didUpdateWidget(anterior);
    final i = _lista.indexOf(widget.elegido);
    if (i >= 0 && _pc.hasClients && (_pc.page ?? _pagina).round() != i) {
      _pc.animateToPage(i, duration: T.mBase, curve: Curves.easeOut);
    }
  }

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lista = _lista;
    final enMas = _pagina.round() >= lista.length;
    final elegido = lista[_pagina.round().clamp(0, lista.length - 1)];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // El nombre del filtro elegido, entero y centrado. Aquí hay todo el
        // ancho de la pantalla, así que no hace falta cortarlo nunca.
        Padding(
          padding: const EdgeInsets.only(bottom: T.s2),
          child: Text(
            enMas ? context.t.filterGalleryTitle : nombreFiltro(context.t, elegido),
            maxLines: 1,
            textAlign: TextAlign.center,
            style: T.label.copyWith(fontSize: 14, color: T.white, shadows: _sombraTexto),
          ),
        ),
        // El ancho de la fila se topa en `_anchoMax`. `viewportFraction` es
        // una fracción del ancho del PageView, así que en una ventana de
        // escritorio ancha cada página medía cientos de píxeles y las burbujas
        // quedaban desperdigadas por la pantalla. Con el tope, la fila se ve
        // igual de compacta en un móvil que en un portátil, y sigue sin
        // desbordarse en la pantalla más estrecha porque es un máximo, no un
        // ancho fijo.
        SizedBox(
          height: _burbuja + 12,
          width: _anchoMax,
          // El ratón arrastra esta fila igual que el dedo sin remiendo local:
          // lo declara `MoodiScrollBehavior` (core/theme.dart) una sola vez en
          // el `MaterialApp`.
          child: PageView.builder(
            controller: _pc,
            // Una más que filtros hay: la última es la de "descargar más",
            // que no es un filtro sino la puerta a la galería.
            itemCount: lista.length + 1,
            onPageChanged: (i) {
              if (i < lista.length) widget.onElegir(lista[i]);
            },
            itemBuilder: (_, i) => i < lista.length ? _pintarBurbuja(i) : _burbujaMas(),
          ),
        ),
      ],
    );
  }

  /// Una burbuja. Su tamaño y su opacidad salen de lo lejos que esté del
  /// centro (`_pagina`, que se refresca mientras el dedo arrastra), así que la
  /// que está elegida crece y las vecinas se apagan **siguiendo al gesto** en
  /// vez de dar un salto seco al soltar.
  Widget _pintarBurbuja(int i) {
    // 0 = está en el centro, 1 = está a una página o más.
    final d = (_pagina - i).abs().clamp(0.0, 1.0);
    final activo = d < 0.5;
    return Center(
      child: GestureDetector(
        onTap: () => _pc.animateToPage(i, duration: T.mBase, curve: Curves.easeOut),
        child: Transform.scale(
          scale: 1 - 0.28 * d,
          child: Opacity(
            opacity: 1 - 0.35 * d,
            child: Container(
              width: _burbuja,
              height: _burbuja,
              padding: const EdgeInsets.all(2.5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: activo ? T.pink : T.white.withValues(alpha: 0.5),
                  width: activo ? 2.5 : 1.5,
                ),
                boxShadow: activo ? T.eFab : null,
              ),
              child: ClipOval(
                child: CustomPaint(
                  size: const Size.square(_burbuja - 5),
                  // `comoAr`: hasta la burbuja de "sin filtro" enseña la
                  // carita pelada, para que se lea como "sin bicho" y no como
                  // una muestra de color de la otra familia.
                  painter: _PintorMiniatura(
                    _lista[i],
                    comoAr: true,
                    listo: piezasListas,
                    vista: widget.vista,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// La burbuja del final: **descargar más**. No es un filtro, es la puerta a
  /// la galería — se distingue a propósito (borde discontinuo y un signo de
  /// más) para que nadie la confunda con un adorno.
  Widget _burbujaMas() {
    final d = (_pagina - _lista.length).abs().clamp(0.0, 1.0);
    return Center(
      child: GestureDetector(
        onTap: _abrirGaleria,
        child: Transform.scale(
          scale: 1 - 0.28 * d,
          child: Opacity(
            opacity: 1 - 0.35 * d,
            child: Container(
              width: _burbuja,
              height: _burbuja,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.black.withValues(alpha: 0.35),
                border: Border.all(color: T.white.withValues(alpha: d < 0.5 ? 0.95 : 0.5), width: d < 0.5 ? 2.5 : 1.5),
              ),
              child: const Icon(Icons.add, color: T.white, size: 26),
            ),
          ),
        ),
      ),
    );
  }

  /// Galería de filtros: enciende y apaga los que ya viajan dentro de la app, y
  /// enseña los que están listos para servirse desde el servidor.
  ///
  /// Está pensada para el día que haya servidor: los de abajo ya tienen pieza
  /// renderizada, autor y licencia (`kFiltrosDelServidor`), sólo falta la
  /// descarga. Mientras tanto se ven, pero no se pueden encender — y se dice
  /// por qué, en vez de esconderlos.
  Future<void> _abrirGaleria() async {
    await showMSheet<void>(context, (c) {
      final t = c.t;
      return StatefulBuilder(
        builder: (c2, refrescar) => SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: T.s4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(t.filterGalleryTitle, style: T.title),
              const SizedBox(height: T.s1),
              Text(t.filterGallerySubtitle, style: T.body.copyWith(color: T.gray500)),
              const SizedBox(height: T.s3),
              for (final f in kFiltrosAr.where((x) => x != FiltroId.normal))
                _filaGaleria(
                  nombre: nombreFiltro(t, f),
                  pintor: _PintorMiniatura(f, comoAr: true, listo: piezasListas, vista: widget.vista),
                  encendido: filtroArEncendido(f),
                  onCambio: (v) async {
                    await ponerFiltroAr(f, v);
                    refrescar(() {});
                    if (mounted) setState(() {});
                  },
                ),
              const SizedBox(height: T.s3),
              Text(t.filterGalleryServer, style: T.label.copyWith(color: T.gray500)),
              const SizedBox(height: T.s1),
              for (final f in kFiltrosDelServidor)
                _filaGaleria(
                  nombre: f.titulo,
                  subtitulo: '${f.autor} · ${f.licencia}',
                  pintor: null,
                  encendido: false,
                  onCambio: null,
                ),
              const SizedBox(height: T.s2),
            ],
          ),
        ),
      );
    });
  }

  Widget _filaGaleria({
    required String nombre,
    required bool encendido,
    required CustomPainter? pintor,
    String? subtitulo,
    ValueChanged<bool>? onCambio,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        ClipOval(
          child: SizedBox(
            width: 44,
            height: 44,
            child: pintor == null
                ? Container(color: T.gray100, child: const Icon(Icons.cloud_download_outlined, size: 20, color: T.gray400))
                : CustomPaint(size: const Size.square(44), painter: pintor),
          ),
        ),
        const SizedBox(width: T.s3),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(nombre, style: T.body),
              if (subtitulo != null) Text(subtitulo, style: T.caption.copyWith(color: T.gray400)),
            ],
          ),
        ),
        Switch(value: encendido, onChanged: onCambio),
      ],
    ),
  );
}

/// Pinta el overlay de realidad aumentada EN VIVO sobre el visor.
///
/// `repaint` es el `ValueNotifier` de la cara: el pintor se suscribe a él y se
/// repinta solo cuando llega una cara nueva (~30 veces por segundo), **sin
/// pasar por `setState`**. Eso es lo que evita reconstruir la pantalla entera
/// —visor, burbujas, botones— a esa cadencia, que era la receta segura para
/// que el visor fuera a tirones.
///
/// El dibujo en sí no está aquí: lo hace `pintarOverlayVivo`, en
/// `core/filtros.dart`, con las mismas formas que se hornean en la foto.
class _PintorArVivo extends CustomPainter {
  _PintorArVivo(this.cara, this.filtro) : super(repaint: cara);

  final ValueListenable<List<double>?> cara;
  final FiltroId filtro;

  @override
  void paint(Canvas canvas, Size size) {
    final c = cara.value;
    if (c == null) return;
    pintarOverlayVivo(canvas, filtro, c, size);
  }

  @override
  bool shouldRepaint(_PintorArVivo anterior) =>
      anterior.filtro != filtro || anterior.cara != cara;
}

/// Envoltorio de `pintarMiniatura` para el `CustomPaint` de la burbuja. Todo
/// el dibujo vive en `core/filtros.dart`, junto al filtro que representa.
class _PintorMiniatura extends CustomPainter {
  _PintorMiniatura(this.id, {this.comoAr = false, this.listo = true, this.vista})
    : super(repaint: vista);

  final FiltroId id;
  final bool comoAr;

  /// Si las piezas PNG ya estan decodificadas. Sirve solo para forzar el
  /// repintado cuando terminan de cargarse: hasta entonces la chapa sale con la
  /// carita pelada y sin adorno.
  final bool listo;

  /// El recorte del visor, para que la chapa sea TU cara con este filtro y no
  /// un monigote. `null` fuera de la camara (no hay visor del que recortar).
  final ValueListenable<VistaVivaFiltro?>? vista;

  @override
  void paint(Canvas canvas, Size size) =>
      pintarMiniatura(canvas, id, size.shortestSide, comoAr: comoAr, vivo: vista?.value);

  @override
  bool shouldRepaint(_PintorMiniatura anterior) =>
      anterior.id != id || anterior.comoAr != comoAr || anterior.listo != listo || anterior.vista != vista;
}

// ── S71 · Publicar — BORRADA ─────────────────────────────────────────────
// Aquí vivían `PublicarScreen` y su `_ChipPublicar`: la pantalla que salía
// después del editor y preguntaba otra vez «¿Con qué mood?». El dueño la vio y
// dijo lo que era: «al darle a compartir y ya elegido el mood, esto no tiene
// sentido». Compartir publica; ver `_publicar`, que explica dónde ha ido a
// parar cada una de las cuatro cosas que había en esta pantalla.

import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

import '../core/filtros.dart';
import '../core/i18n.dart';
import '../core/mood.dart';
import '../core/models.dart';
import '../core/pegatinas.dart';
import '../core/sticker_musica.dart';
import '../core/tokens.dart';
import '../core/widgets.dart';
import '../data/fotos.dart';
import '../widgets/blob_url.dart';
import '../widgets/video_historia.dart';
import '../state.dart';
import 'editor_sticker_musica.dart';
import 'editor_texto.dart';
import 'hoja_pegatinas.dart';
import 'musica.dart';
import 'etiquetar.dart';
import 'nearby.dart' show showMoodPickerSheet;

/// S·Historia · Editor de historia.
///
/// Lo que devuelve al publicar: la foto **ya aplanada** (con el texto, los
/// stickers y el dibujo pintados dentro) y, aparte, la música y la
/// descripción, que no son píxeles.
///
/// **Por qué se aplana.** Una historia se guarda como una URL de imagen y
/// cuatro campos de música: no hay sitio en el modelo para "una capa de texto
/// rotada 12° en el 30% del alto". Aplanar es lo que hace que lo que colocas
/// sea exactamente lo que ve quien la abre, hoy y sin migrar nada. El precio
/// es que la historia publicada ya no se puede reeditar, que es también como
/// funciona en las apps de referencia.
class EdicionHistoria {
  const EdicionHistoria({
    required this.foto,
    this.musica,
    this.video,
    this.videoDuracion = 0,
    this.mood,
    this.etiquetados = const [],
    this.sinSonido = false,
  });

  final FotoElegida foto;
  final MusicaElegida? musica;

  /// El VÍDEO, cuando la historia es un vídeo. En ese caso [foto] deja de ser
  /// la historia y pasa a ser **la capa de adornos**: ver [EdicionHistoria] y
  /// `_aplanar`.
  final FotoElegida? video;

  /// Lo que dura el vídeo, en segundos, medido por el propio reproductor.
  final int videoDuracion;

  bool get esVideo => video != null;

  // AQUÍ HABÍA un interruptor "Se queda" / "Solo 24 h" (`permanente`) y se ha
  // QUITADO, no movido. Escribía `destacada` al publicar, y por eso cada
  // historia acababa sola en la fila de destacadas del perfil sin que nadie lo
  // pidiera — el fallo que se vino a arreglar.
  //
  // Y no se ha sustituido por otro interruptor, aunque se estudió ("guárdala en
  // mi archivo al caducar"), porque el dueño lo dijo con todas las letras: «las
  // historias normales se van en 24 h, y las otras son estas» (la fila de
  // destacadas). Sólo hay dos estados y ninguno se elige en esta pantalla:
  //
  //  · historia normal — dura 24 h y deja de estar viva. SIEMPRE se guarda en
  //    tu archivo privado (S·Archivo), que sólo ves tú: eso no es un tercer
  //    estado, es que no se tira nada tuyo a la basura.
  //  · destacada — sólo si tú la metes a mano en una carpeta que tú creas.
  //
  // Un botón aquí volvería a meter una decisión en el momento de publicar, que
  // es justo de donde había que sacarla.

  /// Con qué mood se publica. `null` = con el que lleves puesto.
  final Mood? mood;

  /// El vídeo se publica callado. Ver `Foto.sinSonido` y `_silenciar`.
  final bool sinSonido;

  /// **A quién se etiqueta**, ya elegido en la hoja de mutuos.
  ///
  /// Aquí van FICHAS y no uids porque la pantalla enseña el nombre en el botón
  /// ("con Marta") sin tener que ir a buscarlo otra vez; quien publica sólo usa
  /// los uids (ver `Repo.etiquetar`).
  ///
  /// Y esto NO es una capa del lienzo, que es lo que lo hace posible: el editor
  /// APLANA la historia a píxeles (`_aplanar`), así que un nombre pintado sobre
  /// la foto sería un nombre DIBUJADO —no tocable, no comprobable por el
  /// servidor y, lo que importa, imposible de quitar para quien sale en él—.
  /// Por eso en la v1 la etiqueta es un DATO que viaja aparte y el visor la
  /// pinta en el pie, fuera de la imagen. El punto sobre la foto es otra
  /// versión; está razonado en `docs/etiquetar.md` §5.5.
  final List<AppUser> etiquetados;
}

/// Abre el editor sobre una foto —o sobre un **vídeo**— recién capturado.
/// `null` si se cancela.
///
/// Con `video`, `foto` sobra: el fondo del editor pasa a ser el vídeo en bucle
/// y lo que se devuelve como `foto` es la capa de adornos (ver [_aplanar]).
Future<EdicionHistoria?> abrirEditorHistoria(
  BuildContext context,
  FotoElegida foto, {
  FotoElegida? video,
}) {
  return Navigator.of(context).push<EdicionHistoria>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => _EditorHistoria(foto: foto, video: video),
    ),
  );
}

/// Un trazo del pincel: los puntos en fracción del lienzo, su color y su
/// grosor. En fracciones por lo mismo que todo lo demás: el lienzo de la
/// pantalla y la imagen final no miden igual.
class _Trazo {
  _Trazo(this.color, this.grosor);
  final Color color;
  final double grosor;
  final List<Offset> puntos = [];
}

class _EditorHistoria extends ConsumerStatefulWidget {
  const _EditorHistoria({required this.foto, this.video});

  final FotoElegida foto;

  /// El vídeo recién grabado, si lo hay. Cambia el fondo del editor y lo que
  /// se devuelve al publicar.
  final FotoElegida? video;

  @override
  ConsumerState<_EditorHistoria> createState() => _EditorHistoriaState();
}

class _EditorHistoriaState extends ConsumerState<_EditorHistoria> {
  final _lienzo = GlobalKey();

  /// El fondo, cuando la historia es una FOTO. Con vídeo no hay imagen que
  /// valga —`widget.foto` son los bytes del propio vídeo— y queda `null`.
  late final ImageProvider? _imagen = widget.video == null ? MemoryImage(widget.foto.bytes) : null;

  bool get _esVideo => widget.video != null;

  /// El vídeo recién grabado sólo está en memoria: para que un reproductor lo
  /// pueda abrir hace falta una URL, y la que sirve en las dos plataformas es
  /// un `blob:` (web) o un fichero temporal. `VideoHistoria` habla por URL, así
  /// que se fabrica una aquí y se suelta al salir.
  String? _urlVideo;

  /// Lo que dura el vídeo de verdad, en cuanto el reproductor lo sabe.
  int _videoDuracion = 0;

  final List<CapaTexto> _capas = [];
  final List<_Trazo> _trazos = [];
  MusicaElegida? _musica;

  bool _dibujando = false;

  /// El filtro de COLOR de la foto (blanco y negro, vintage, sepia…), que se
  /// elige **aquí**, deslizando el dedo sobre la imagen ya hecha.
  ///
  /// Antes se elegía en la cámara, con el visor en directo, y la foto llegaba
  /// aquí con el color ya horneado y sin posibilidad de cambiar de idea. El
  /// dueño lo pidió al revés —«los filtros de deslizar a la izquierda, eso va
  /// después de la foto»— y tiene razón de sobra: eligiendo el color sobre la
  /// foto de verdad se ve lo que va a salir, y equivocarse ya no obliga a
  /// repetir la toma.
  ///
  /// El gesto, el salto de uno en uno al soltar y el rótulo que se desvanece
  /// viven en `CarruselColor` (`core/filtros.dart`), que es el mismo widget
  /// que puede usar el editor de foto del chat: la foto tiene dos destinos y
  /// no puede haber dos carruseles distintos.
  ///
  /// **Se hornea solo.** El fondo del lienzo se pinta ya con el filtro puesto
  /// (`FotoConColor`, el mismo tratamiento que `aplicarFiltros`) y el lienzo es
  /// justo lo que se captura al publicar (ver `_aplanar`): lo que se ve es lo
  /// que se publica, sin un segundo pase que pudiera dar otro resultado.
  ///
  /// **Con vídeo no hay color** y el carrusel no se ofrece: un vídeo ya
  /// grabado no se puede volver a teñir sin recodificarlo entero, y aquí lo
  /// que se aplana es sólo la capa de adornos. Ver `_empezarVideo` en
  /// `screens/camara.dart`, donde está la decisión entera.
  FiltroId _color = FiltroId.normal;

  // El "velo" (oscurecer la foto para que se lea el texto) ESTABA aquí y se ha
  // quitado a propósito: para eso están los filtros de color de arriba
  // (viñeta, vintage, sueño), que hacen lo mismo y mejor. Aparte del color,
  // aquí sólo se le ponen cosas ENCIMA — texto, pegatinas, música, dibujo.
  bool _publicando = false;

  /// El vídeo se publica callado. Sólo tiene sentido con vídeo: una foto no
  /// suena. Ver `_silenciar`.
  bool _sinSonido = false;
  Color _tinta = T.pink;
  double _grosor = 8;

  /// Las pegatinas colocadas. Van en su propia lista y no mezcladas con las
  /// capas de texto: una es una imagen y la otra son letras, y meterlas en la
  /// misma lista obligaba a que una capa de texto supiera pintar imágenes.
  final List<CapaPegatina> _pegatinas = [];

  /// Índice de la pegatina que se está arrastrando, para pintarla por encima.
  int? _arrastrandoPegatina;

  /// Mientras se aplana, todo lo que se menea se para.
  ///
  /// La historia publicada es una imagen, y una imagen no se mueve: lo que se
  /// capturaría con las pegatinas animadas es el fotograma que hubiera tocado,
  /// que puede ser una a medio girar o encogida. Parándolas primero, lo que se
  /// publica es la postura de reposo, que es la que el usuario tenía delante
  /// cuando decidió que le gustaba.
  bool _aplanando = false;

  /// Índice de la capa que se está arrastrando, para pintarla por encima.
  int? _arrastrando;

  // ── LA PINZA A DISTANCIA ────────────────────────────────────────────────
  //
  // El encargo, textual: *«quiero que si un dedo mantengo el objeto, con el
  // otro pueda hacer grande con el gesto de ampliar sin estar encima, porque
  // si no, si es muy pequeño es difícil marcarle»*. Y es exactamente el
  // problema: para hacer grande una pegatina pequeña hay que poner DOS dedos
  // encima de algo que mide menos que dos dedos.
  //
  // No se puede resolver con un `GestureDetector` más: la arena de Flutter
  // reparte cada puntero según lo que haya DEBAJO al pulsar, así que un
  // segundo dedo que cae fuera de la pegatina no llega nunca a su
  // reconocedor. Un `Listener` sí: no compite en la arena, sólo mira. Envuelve
  // el lienzo entero y ve todos los dedos, caigan donde caigan.
  //
  // Mientras haya algo cogido y aparezca un segundo dedo, la distancia entre
  // los dos manda el tamaño y su ángulo manda el giro. La posición sigue
  // siendo del primer dedo, que es el que tiene la cosa agarrada.
  final Map<int, Offset> _dedos = {};
  double? _distancia0, _angulo0, _escalaAlPellizcar, _rotacionAlPellizcar;

  /// Lo que hay cogido ahora mismo, si hay algo: `(escala, rotación)` y cómo
  /// devolverlas cambiadas. `null` cuando no se está arrastrando nada.
  ({double escala, double rotacion, void Function(double, double) pon})? get _cogido {
    final i = _arrastrando;
    if (i != null && i >= 0 && i < _capas.length) {
      final c = _capas[i];
      return (
        escala: c.escala,
        rotacion: c.rotacion,
        pon: (e, r) => setState(() => _capas[i] = c.copia()
          ..escala = e
          ..rotacion = r),
      );
    }
    final j = _arrastrandoPegatina;
    if (j != null && j >= 0 && j < _pegatinas.length) {
      final g = _pegatinas[j];
      return (
        escala: g.escala,
        rotacion: g.rotacion,
        pon: (e, r) => setState(() => _pegatinas[j] = g.copyWith(escala: e, rotacion: r)),
      );
    }
    return null;
  }

  void _dedoBaja(PointerDownEvent e) {
    _dedos[e.pointer] = e.position;
    _rearmaPellizco();
  }

  void _dedoSube(PointerEvent e) {
    _dedos.remove(e.pointer);
    _rearmaPellizco();
  }

  /// Se llama cada vez que cambia el NÚMERO de dedos: al llegar al segundo se
  /// toma la medida de partida, y al bajar de dos se olvida.
  ///
  /// Volver a tomarla en cada cambio es lo que permite levantar un dedo y
  /// volver a ponerlo sin que la pegatina pegue un salto: la referencia es
  /// siempre la de ahora mismo, no la del principio del gesto.
  void _rearmaPellizco() {
    final c = _cogido;
    if (c == null || _dedos.length < 2) {
      _distancia0 = _angulo0 = null;
      return;
    }
    final p = _dedos.values.toList();
    final v = p[1] - p[0];
    _distancia0 = v.distance;
    _angulo0 = v.direction;
    _escalaAlPellizcar = c.escala;
    _rotacionAlPellizcar = c.rotacion;
  }

  void _dedoMueve(PointerMoveEvent e) {
    if (!_dedos.containsKey(e.pointer)) return;
    _dedos[e.pointer] = e.position;
    final c = _cogido;
    final d0 = _distancia0;
    if (c == null || d0 == null || d0 < 1 || _dedos.length < 2) return;
    final p = _dedos.values.toList();
    final v = p[1] - p[0];
    if (v.distance < 1) return;
    c.pon(
      (_escalaAlPellizcar! * (v.distance / d0)).clamp(0.3, 4.0),
      _rotacionAlPellizcar! + (v.direction - _angulo0!),
    );
  }

  /// Si tienes cogido el **sticker de música**. Es la tercera pata de lo
  /// mismo que `_arrastrando` y `_arrastrandoPegatina`: comparte `_Colocable`
  /// con las capas de texto, así que comparte también la pelea con el carrusel
  /// de color, que envuelve la foto entera. Sin esto, mover la canción de
  /// sitio te cambiaba el filtro de paso.
  ///
  /// Aquí basta un `bool` (de sticker de música sólo hay uno) mientras que las
  /// otras dos guardan el índice, que además les sirve para pintar la capa
  /// cogida la última.
  bool _arrastrandoMusica = false;

  @override
  void initState() {
    super.initState();
    // SIN MÚSICA. No es el valor por defecto de una pregunta: es el estado.
    //
    // Aquí se elegía una canción al azar y se publicaba con ella sin que nadie
    // la pidiera, y abajo salía una barra preguntando —«♪ Disco Funk Simple
    // Mix» / «Sin música»— con la pista ya puesta. El dueño lo dijo claro: «no
    // tiene sentido esta pregunta. Siempre sin; si no, ya la pondré». Una
    // historia es la foto de quien la hace; ponerle una canción que no ha
    // elegido la firma en su nombre.
    //
    // Quien quiera música la añade a propósito con el botón ♪ de la columna
    // de la derecha, que lleva al buscador de siempre ([_elegirMusica]).
    // El vídeo recién grabado sólo está en memoria: se le fabrica una URL para
    // que el reproductor lo pueda abrir.
    final v = widget.video;
    if (v != null) _urlVideo = urlDeBytes(v.bytes, v.contentType);
  }

  @override
  void dispose() {
    // Sin soltarla, el navegador se queda con los bytes del vídeo retenidos
    // hasta que se recargue la página.
    soltarUrl(_urlVideo);
    super.dispose();
  }

  // ── Herramientas ────────────────────────────────────────────────────────

  Future<void> _texto([int? i]) async {
    final cerca = ref.read(nearbyProvider).value ?? const <NearbyUser>[];
    final capa = await showEditorTexto(
      context,
      inicial: i == null ? null : _capas[i],
      fondo: _imagen,
      menciones: cerca.map((p) => p.name).where((n) => n.isNotEmpty).take(20).toList(),
      pedirUbicacion: _pedirUbicacion,
    );
    if (capa == null) return;
    setState(() {
      if (i == null) {
        _capas.add(capa);
      } else {
        _capas[i] = capa;
      }
    });
  }

  /// La hoja de pegatinas.
  ///
  /// Son **imágenes** (renders 3D de Fluent Emoji, ver `core/pegatinas.dart`) y
  /// no emoji escritos como texto. Antes eran texto y en web no se veía nada:
  /// Flutter web no trae fuente de emoji en color, así que la pegatina se
  /// colocaba, se podía arrastrar, y era invisible.
  ///
  /// La hoja en sí vive en `hoja_pegatinas.dart`: con 347 pegatinas, doce
  /// categorías y buscador, ya no es una rejilla suelta sino una pantalla con
  /// estado propio, y no pinta nada dentro del editor.
  Future<void> _sticker() async {
    final elegida = await showHojaPegatinas(context);
    if (elegida == null || !mounted) return;
    setState(() => _pegatinas.add(CapaPegatina(nombre: elegida)));
  }

  /// **Callar el vídeo, sin tener que ponerle una canción.**
  ///
  /// Hasta hoy la única forma de silenciar un vídeo era elegir música, porque
  /// la música apaga el sonido original. O sea que quien había grabado la
  /// conversación de la mesa de al lado y no la quería tenía que publicar con
  /// una canción que no había pedido. Éste es el interruptor que faltaba, y va
  /// **junto al de música a propósito**: es la misma decisión —qué se oye—, y
  /// tenerlas separadas era lo que las hacía chocar.
  ///
  /// Dos estados y nada más: **el sonido del sitio** (lo de serie, porque en
  /// moodi el ruido de un bar o de una plaza es contenido) o **una canción**.
  /// No se mezclan: mezclar suena mal casi siempre y abre un control de volumen
  /// que nadie ha pedido.
  void _silenciar() {
    setState(() => _sinSonido = !_sinSonido);
    showToast(
      context,
      _sinSonido ? context.t.storyEditorMute : context.t.storyEditorUnmute,
      icon: _sinSonido ? Icons.volume_off : Icons.volume_up,
    );
  }

  Future<void> _elegirMusica() async {
    final track = await showSelectorMusica(context);
    if (track == null || !mounted) return;
    final m = await showEditorStickerMusica(
      context,
      track,
      fondo: _imagen,
      // Se entra por la PORTADA GRANDE, que es el formato que pidió el dueño.
      inicial: _musica?.sticker.copyWith(track: track, formato: FormatoSticker.portada),
    );
    if (m == null || !mounted) return;
    setState(() => _musica = m);
    // **Y se dice.** Elegir canción apaga el sonido del vídeo, y hasta hoy lo
    // hacía en silencio: te ponías una canción y la voz de tu amigo
    // desaparecía sin que nadie te avisara.
    if (_esVideo) showToast(context, context.t.storyEditorMusicMutes, icon: Icons.volume_off);
  }

  /// Nombre del sitio donde estás, para el acceso de "📍 Ubicación".
  ///
  /// Se resuelve con Nominatim (OpenStreetMap), que es el mismo proveedor de
  /// las teselas del mapa de moodi: no se mete un servicio nuevo ni una clave
  /// más por una etiqueta de texto. Si no hay permiso, no hay red o el sitio
  /// no tiene nombre, se pide a mano en vez de dejar el botón muerto.
  Future<String?> _pedirUbicacion() async {
    String? sugerencia;
    try {
      final p = await Geolocator.getLastKnownPosition() ??
          await Geolocator.getCurrentPosition().timeout(const Duration(seconds: 6));
      final r = await http.get(
        Uri.parse(
          'https://nominatim.openstreetmap.org/reverse?format=jsonv2&zoom=14&lat=${p.latitude}&lon=${p.longitude}',
        ),
        headers: const {'Accept': 'application/json'},
      ).timeout(const Duration(seconds: 8));
      if (r.statusCode == 200) {
        final d = jsonDecode(r.body) as Map<String, dynamic>;
        final a = (d['address'] as Map?)?.cast<String, dynamic>() ?? const {};
        sugerencia = (a['neighbourhood'] ?? a['suburb'] ?? a['city'] ?? a['town'] ?? a['village'] ?? a['state'])
            as String?;
      }
    } catch (e) {
      debugPrint('no se pudo resolver la ubicación: $e');
    }
    if (!mounted) return null;
    final ctrl = TextEditingController(text: sugerencia ?? '');
    final sitio = await showMSheet<String>(context, (c) {
      return Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          bottom: MediaQuery.viewInsetsOf(c).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.t.storyTextLocation, style: T.title.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: T.s3),
            MField(controller: ctrl, hint: context.t.storyLocationHint),
            const SizedBox(height: T.s4),
            PrimaryButton(context.t.commonAdd, onTap: () => Navigator.of(c).pop(ctrl.text.trim())),
            const SizedBox(height: T.s3),
          ],
        ),
      );
    });
    ctrl.dispose();
    return (sitio ?? '').isEmpty ? null : sitio;
  }

  // ── Aplanado y publicación ──────────────────────────────────────────────

  /// **Con qué mood se publica**, preguntado DESPUÉS de editar.
  ///
  /// Reutiliza la hoja de moods de siempre (`showMoodPickerSheet`, la de Cerca:
  /// catálogo predefinido + "Mis moods" del creador de emoji propio) en vez de
  /// construir otra. Esa hoja **pone el mood del día**, y aquí se acepta a
  /// propósito: en moodi el mood es lo que te hace visible, y publicar una
  /// historia diciendo "estoy de fiesta" mientras tu ficha sigue diciendo
  /// "relax" sería contarlo de dos maneras a la vez. Además la historia guarda
  /// el mood en la propia foto (`publicarHistoria`), así que la historia
  /// conserva el suyo aunque el del día caduque a las 8 h.
  ///
  /// Si se cierra la hoja sin elegir, se publica con el que ya llevabas puesto:
  /// no se bloquea la publicación por esto.
  ///
  /// **Y sólo se pregunta si hace falta.** Si ya llevas un mood puesto, ése es
  /// el de la historia y compartir publica y punto: «al darle a compartir y ya
  /// elegido el mood, esto no tiene sentido». Cambiarlo sigue estando a mano,
  /// pero sin estorbar: es el botón redondo de la columna del editor, que
  /// además lleva escrito el mood que llevas.
  Future<Mood?> _elegirMoodDePublicacion() async {
    final actual = ref.read(meProvider).value?.activeMood;
    if (actual != null && actual != Mood.noMolestar) return actual;
    await showMoodPickerSheet(context, ref);
    if (!mounted) return null;
    return ref.read(meProvider).value?.activeMood;
  }

  /// A quién se etiqueta. Se elige en la hoja de mutuos y viaja hasta quien
  /// publica dentro de [EdicionHistoria]; **no es una capa del lienzo** (ver
  /// `EdicionHistoria.etiquetados` para por qué eso importa tanto aquí).
  List<AppUser> _etiquetados = const [];

  Future<void> _etiquetar() async {
    final elegidos = await abrirHojaEtiquetar(context, yaPuestos: _etiquetados);
    // `null` es "he cerrado la hoja", que no es lo mismo que "no quiero a
    // nadie": cerrar no deshace lo que ya habías elegido.
    if (elegidos == null || !mounted) return;
    setState(() => _etiquetados = elegidos);
  }

  Future<void> _publicar() async {
    if (_publicando) return;
    setState(() => _publicando = true);
    EdicionHistoria hecho(FotoElegida f, Mood? mood) => EdicionHistoria(
      foto: f,
      musica: _musica,
      mood: mood,
      sinSonido: _sinSonido,
      video: widget.video,
      videoDuracion: _videoDuracion,
      etiquetados: _etiquetados,
    );
    try {
      // Primero se aplana y sólo después se pregunta el mood: si se preguntara
      // antes, cancelar la hoja dejaría el trabajo de aplanar tirado y, peor,
      // el usuario habría contestado una pregunta sobre algo que todavía no ha
      // decidido publicar.
      final bytes = await _aplanar();
      if (!mounted) return;
      final mood = await _elegirMoodDePublicacion();
      if (!mounted) return;
      Navigator.of(context).pop(hecho(FotoElegida(bytes: bytes, contentType: 'image/png'), mood));
    } catch (e) {
      debugPrint('no se pudo aplanar la historia: $e');
      if (!mounted) return;
      setState(() => _publicando = false);
      // Si el aplanado falla, la foto se publica **sin** los adornos antes que
      // perderla: el usuario ya ha hecho el trabajo de elegirla.
      showToast(context, context.t.storyEditorFlattenError);
      Navigator.of(context).pop(hecho(widget.foto, null));
    }
  }

  /// Aplana lo que se ha puesto encima.
  ///
  /// **En una foto** sale la historia entera: la imagen con el texto, los
  /// stickers y el dibujo pintados dentro. Es lo que se publica y se acabó.
  ///
  /// **En un vídeo sale sólo la capa de adornos, sobre fondo transparente**, y
  /// eso es a propósito. Un vídeo no se puede "aplanar" a una imagen sin dejar
  /// de ser un vídeo: si se pegaran los adornos sobre un fotograma, al
  /// reproducirlo se verían los adornos congelados encima o no se verían. Por
  /// eso el vídeo va **por fuera** del `RepaintBoundary` (ver `build`): lo que
  /// se captura es sólo lo de encima, y el visor lo vuelve a poner encima del
  /// vídeo mientras se reproduce (ver `historia.dart`). Así los adornos se
  /// quedan donde se pusieron y el vídeo sigue corriendo debajo.
  Future<Uint8List> _aplanar() async {
    // Primero se paran las animaciones y se deja pasar un fotograma, para que
    // lo que se capture sea la postura de reposo y no un fotograma cualquiera
    // del meneo.
    if (mounted && !_aplanando) {
      setState(() => _aplanando = true);
      await WidgetsBinding.instance.endOfFrame;
      await WidgetsBinding.instance.endOfFrame;
    }
    final obj = _lienzo.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    // 2× la pantalla: suficiente para que el texto no salga pixelado en un
    // móvil moderno sin subir una imagen de varios megas.
    final img = await obj.toImage(pixelRatio: 2.0);
    final bd = await img.toByteData(format: ui.ImageByteFormat.png);
    img.dispose();
    if (bd == null) throw StateError('sin bytes');
    return bd.buffer.asUint8List();
  }

  // ── Interfaz ────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Scaffold(
      backgroundColor: T.ink,
      resizeToAvoidBottomInset: false,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // El vídeo de fondo, **en bucle**, mientras se edita. Va FUERA del
          // `RepaintBoundary` por lo que se explica en `_aplanar`: lo que se
          // captura al publicar es sólo la capa de adornos, no el vídeo.
          if (_esVideo && _urlVideo != null)
            VideoHistoria(
              url: _urlVideo!,
              // Si has elegido canción, manda la canción: el editor suena como
              // va a sonar la historia publicada.
              // La previa suena como va a sonar la historia publicada: manda la
              // canción si la hay, y si no, lo que diga el silenciador.
              silenciado: _musica != null || _sinSonido,
              onDuracion: (d) {
                if (!mounted || _videoDuracion == d.inSeconds) return;
                setState(() => _videoDuracion = d.inSeconds);
              },
            ),

          // El lienzo: **sólo** lo que va dentro de la foto final. Los botones
          // quedan fuera del RepaintBoundary a propósito, si no acabarían
          // pintados en la historia.
          // El carrusel de color envuelve al lienzo: el gesto se coge sobre la
          // foto entera y el rótulo del nombre se pinta ENCIMA pero FUERA del
          // `RepaintBoundary`, así que no acaba horneado en la publicación.
          //
          // Va desactivado mientras se dibuja (ahí el dedo es un pincel) y con
          // vídeo (no hay color que elegir). Los arrastres de las pegatinas y
          // de las capas de texto se los queda su propio gesto, que está más
          // adentro y gana la puja.
          // El `Listener` va POR FUERA del carrusel y del lienzo para ver
          // todos los dedos. No estorba a nadie: mira, no reclama.
          Listener(
            onPointerDown: _dedoBaja,
            onPointerMove: _dedoMueve,
            onPointerUp: _dedoSube,
            onPointerCancel: _dedoSube,
            child: CarruselColor(
            color: _color,
            // **Y apagado mientras se arrastra una capa.** Sin esto, el
            // arrastre del texto y el del carrusel ocurrían a la vez: movías la
            // frase y de paso te cambiaba el filtro de color. Ver `_EscalaTerca`.
            activo: !_esVideo && !_dibujando && !_publicando &&
                _arrastrando == null && _arrastrandoPegatina == null && !_arrastrandoMusica,
            onColor: (c) => setState(() => _color = c),
            child: RepaintBoundary(
              key: _lienzo,
              child: LayoutBuilder(
                builder: (context, c) => _Lienzo(
                  imagen: _imagen,
                  bytes: _esVideo ? null : widget.foto.bytes,
                  color: _color,
                  // Con vídeo, el lienzo no pinta imagen de fondo: el fondo es el
                  // vídeo que corre por debajo y el lienzo tiene que ser
                  // transparente para dejarlo ver (y para que el aplanado salga
                  // con transparencia).
                  sinFondo: _esVideo,
                  capas: _capas,
                  animadas: !_aplanando,
                  pegatinas: _pegatinas,
                  arrastrandoPegatina: _arrastrandoPegatina,
                  onPegatinaMueve: (i, p) => setState(() {
                    _pegatinas[i] = p;
                    _arrastrandoPegatina = i;
                  }),
                  onPegatinaSuelta: () => setState(() => _arrastrandoPegatina = null),
                  onPegatinaQuita: (i) => setState(() => _pegatinas.removeAt(i)),
                  trazos: _trazos,
                  musica: _musica,
                  tam: Size(c.maxWidth, c.maxHeight),
                  dibujando: _dibujando,
                  tinta: _tinta,
                  grosor: _grosor,
                  arrastrando: _arrastrando,
                  onTrazoNuevo: (p) => setState(() => _trazos.add(_Trazo(_tinta, _grosor)..puntos.add(p))),
                  onTrazoSigue: (p) => setState(() => _trazos.last.puntos.add(p)),
                  onCapaMueve: (i, capa) => setState(() {
                    _capas[i] = capa;
                    _arrastrando = i;
                  }),
                  onCapaSuelta: () => setState(() => _arrastrando = null),
                  onCapaToca: _texto,
                  onMusicaCambia: (pos, escala) => setState(() {
                    _musica = MusicaElegida(sticker: _musica!.sticker.copyWith(pos: pos, escala: escala));
                    _arrastrandoMusica = true;
                  }),
                  onMusicaSuelta: () => setState(() => _arrastrandoMusica = false),
                  onMusicaToca: _elegirMusica,
                ),
              ),
            ),
          ),
          ),

          SafeArea(
            child: Stack(
              children: [
                // ── Flecha atrás, arriba a la izquierda ────────────────
                Positioned(
                  left: T.s2,
                  top: T.s2,
                  child: _Redondo(
                    icono: Icons.arrow_back,
                    etiqueta: t.commonBack,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                ),

                // ── Columna vertical de botones, a la derecha ──────────
                Positioned(
                  right: T.s2,
                  top: T.s2,
                  child: Column(
                    children: [
                      // **Con qué mood se publica**, aquí y no en una pantalla
                      // aparte. La etiqueta es el nombre del mood que llevas
                      // puesto, así que se ve de un vistazo con cuál va a salir
                      // la historia; si no llevas ninguno, pregunta.
                      Builder(
                        builder: (_) {
                          final mio = ref.watch(meProvider).value?.activeMood;
                          return _Redondo(
                            icono: Icons.mood,
                            etiqueta: mio?.etiqueta(t) ?? t.publishQuestion,
                            hijo: mio == null ? null : MoodEmoji3D(mio, size: 21),
                            onTap: () => showMoodPickerSheet(context, ref),
                          );
                        },
                      ),
                      _Redondo(icono: Icons.text_fields, etiqueta: t.storyEditorText, onTap: _texto),
                      _Redondo(icono: Icons.emoji_emotions_outlined, etiqueta: t.storyEditorSticker, onTap: _sticker),
                      _Redondo(icono: Icons.music_note, etiqueta: t.storyEditorMusic, onTap: _elegirMusica),
                      // **El silenciador, pegado al de música**: es la misma
                      // decisión (qué se oye). Sólo con vídeo, que una foto no
                      // suena, y apagado cuando manda una canción — ahí el
                      // sonido original ya está callado y un segundo
                      // interruptor para lo mismo sólo confunde.
                      if (_esVideo && _musica == null)
                        _Redondo(
                          icono: _sinSonido ? Icons.volume_off : Icons.volume_up,
                          etiqueta: _sinSonido ? context.t.storyEditorUnmute : context.t.storyEditorMute,
                          activo: _sinSonido,
                          onTap: _silenciar,
                        ),
                      _Redondo(
                        icono: Icons.brush,
                        etiqueta: t.storyEditorDraw,
                        activo: _dibujando,
                        onTap: () => setState(() => _dibujando = !_dibujando),
                      ),
                      // ETIQUETAR. Va en la columna de siempre y NO detrás de
                      // "más opciones": es lo único de esta pantalla que
                      // escribe el nombre de otra persona en tu contenido, y
                      // una cosa así se decide a la vista, no escondida.
                      //
                      // La etiqueta del botón enseña a CUÁNTOS llevas puestos,
                      // que es lo que permite darse cuenta de que hay alguien
                      // ahí antes de dar a compartir.
                      _Redondo(
                        icono: Icons.person_add_alt,
                        etiqueta: _etiquetados.isEmpty
                            ? context.t.storyTagPeople
                            : '${context.t.storyTagPeople} · ${_etiquetados.length}',
                        activo: _etiquetados.isNotEmpty,
                        onTap: _etiquetar,
                      ),
                      // Aqui estaban «mas opciones» y, detras, «deshacer» y
                      // «ubicacion». Los tres fuera, por encargo del dueno.
                      //
                      // Y el cajon se lleva un duplicado con el: la ubicacion
                      // se pone tambien desde el editor de texto
                      // (`editor_texto.dart`, mismo icono y misma clave), que
                      // es donde tiene sentido —una ubicacion es una capa de
                      // texto mas—. Tenerla en dos sitios era justo lo que el
                      // dueno habia senalado: «hay muchas funciones duplicadas
                      // de este estilo, como el etiquetar ubicacion».
                      //
                      // Un cajon de «mas» con dos cosas dentro tampoco ahorra
                      // nada: cuesta un toque encontrar lo que cabia a la vista.
                    ],
                  ),
                ),

                // ── Paleta del pincel ─────────────────────────────────
                if (_dibujando)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 150,
                    child: _PaletaPincel(
                      tinta: _tinta,
                      grosor: _grosor,
                      onTinta: (c) => setState(() => _tinta = c),
                      onGrosor: (g) => setState(() => _grosor = g),
                    ),
                  ),

                // ── Abajo: música, descripción y barra de envío ────────
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Padding(
                    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Aquí estaba la barra de música: una píldora con una
                        // canción ya elegida y otra para quitarla. Se ha
                        // quitado entera, no cambiado de valor por defecto —
                        // la pregunta sobraba. La música se pone desde el
                        // botón ♪ de la columna de la derecha, junto al resto
                        // de lo que se le puede añadir a una historia (texto,
                        // pegatinas, dibujo), que es donde toca: es una cosa
                        // que se AÑADE, no algo que haya que quitar.
                        // Aquí había un campo "Añade una descripción...". Se
                        // ha quitado: el texto de una historia se pone con el
                        // botón **Aa**, encima de la imagen, con su fuente, su
                        // color y su sitio. Un campo aparte hacía la misma
                        // función peor y obligaba a decidir dos veces dónde se
                        // escribe.
                        const SizedBox(height: T.s2),
                        _barraEnvio(t),
                        const SizedBox(height: T.s3),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _barraEnvio(AppLocalizations t) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: T.s4),
    child: Row(
      children: [
        // Aquí había una píldora de destino ("Tu historia"). Se ha quitado: en
        // moodi no hay varios destinos entre los que elegir —"Mejores amigos"
        // se descartó—, así que era un selector de una sola opción, es decir,
        // una etiqueta que ocupaba sitio y parecía un botón.
        // Y aquí había el interruptor "Se queda" / "Solo 24 h". También se ha
        // quitado: escribía `destacada` y destacaba la historia al publicarla.
        // Ver [EdicionHistoria] para por qué no se ha puesto otro en su sitio.
        // La barra se queda con lo que de verdad es esta pantalla: publicar.
        const Spacer(),
        // "Compartir" se queda solo a la derecha y con peso: es LA acción de
        // esta pantalla y ahora no compite con una etiqueta de destino que no
        // decidía nada.
        Semantics(
          button: true,
          label: t.storyEditorSend,
          child: GestureDetector(
            onTap: _publicar,
            behavior: HitTestBehavior.opaque,
            child: Container(
              height: 52,
              padding: const EdgeInsets.symmetric(horizontal: 28),
              decoration: BoxDecoration(color: T.pink, borderRadius: T.brFull, boxShadow: T.eFab),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    t.storyEditorSend,
                    style: T.label.copyWith(fontSize: 16, color: T.white, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(width: 8),
                  _publicando
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: T.white),
                        )
                      : const Icon(Icons.send, size: 17, color: T.white),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// Lo que acaba dentro de la foto: la imagen, el velo, el dibujo, las capas de
/// texto y el sticker de música.
class _Lienzo extends StatelessWidget {
  const _Lienzo({
    required this.imagen,
    this.bytes,
    this.color = FiltroId.normal,
    this.sinFondo = false,
    required this.capas,
    required this.animadas,
    required this.pegatinas,
    required this.arrastrandoPegatina,
    required this.onPegatinaMueve,
    required this.onPegatinaSuelta,
    required this.onPegatinaQuita,
    required this.trazos,
    required this.musica,
    required this.tam,
    required this.dibujando,
    required this.tinta,
    required this.grosor,
    required this.arrastrando,
    required this.onTrazoNuevo,
    required this.onTrazoSigue,
    required this.onCapaMueve,
    required this.onCapaSuelta,
    required this.onCapaToca,
    required this.onMusicaCambia,
    required this.onMusicaSuelta,
    required this.onMusicaToca,
  });

  final ImageProvider? imagen;

  /// Los bytes de la foto, para pintarla con el filtro de color puesto. Con
  /// vídeo no hay foto y queda `null`.
  final Uint8List? bytes;

  /// El filtro de color elegido deslizando. `normal` = sin tratamiento.
  final FiltroId color;

  /// Sin fondo: el lienzo se queda transparente y sólo pinta lo de encima. Es
  /// lo que hace falta con vídeo.
  final bool sinFondo;

  final List<CapaTexto> capas;

  /// Si las pegatinas se menean. Falso justo mientras se aplana.
  final bool animadas;

  final List<CapaPegatina> pegatinas;
  final int? arrastrandoPegatina;
  final void Function(int, CapaPegatina) onPegatinaMueve;
  final VoidCallback onPegatinaSuelta;
  final ValueChanged<int> onPegatinaQuita;
  final List<_Trazo> trazos;
  final MusicaElegida? musica;
  final bool dibujando;
  final Size tam;
  final Color tinta;
  final double grosor;
  final int? arrastrando;
  final ValueChanged<Offset> onTrazoNuevo, onTrazoSigue;
  final void Function(int, CapaTexto) onCapaMueve;
  final VoidCallback onCapaSuelta;
  final ValueChanged<int> onCapaToca;
  final void Function(Offset pos, double escala) onMusicaCambia;

  /// Has soltado el sticker de música. Lo que hace es devolverle el gesto al
  /// carrusel de color; ver `_arrastrandoMusica`.
  final VoidCallback onMusicaSuelta;
  final VoidCallback onMusicaToca;

  Offset _frac(Offset local) => Offset(
    (local.dx / tam.width).clamp(0.0, 1.0),
    (local.dy / tam.height).clamp(0.0, 1.0),
  );

  @override
  Widget build(BuildContext context) {
    final m = musica;
    final orden = [
      for (var i = 0; i < capas.length; i++)
        if (i != arrastrando) i,
      ?arrastrando,
    ];
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onPanStart: dibujando ? (d) => onTrazoNuevo(_frac(d.localPosition)) : null,
      onPanUpdate: dibujando ? (d) => onTrazoSigue(_frac(d.localPosition)) : null,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // El fondo se pinta con el filtro de color YA aplicado, y con el
          // mismo código que lo hornearía `aplicarFiltros`: así el aplanado de
          // esta capa (que es lo que se publica) sale idéntico a lo que se
          // está viendo. Ver `FotoConColor` en `core/filtros.dart`.
          if (!sinFondo && bytes != null)
            FotoConColor(bytes: bytes!, color: color)
          else if (!sinFondo && imagen != null)
            Image(image: imagen!, fit: BoxFit.cover),
          CustomPaint(painter: _PintaTrazos(trazos, tam), size: tam),
          // Las pegatinas. La que se está arrastrando, la última, para que no
          // se meta por debajo de las demás mientras la mueves.
          for (final i in [
            for (var j = 0; j < pegatinas.length; j++)
              if (j != arrastrandoPegatina) j,
            ?arrastrandoPegatina,
          ])
            _Colocable(
              pos: pegatinas[i].pos,
              escala: pegatinas[i].escala,
              rotacion: pegatinas[i].rotacion,
              tam: tam,
              activo: !dibujando,
              // Tocarla la quita: es la forma de arrepentirse sin tener que
              // arrastrarla fuera de la pantalla.
              onToca: () => onPegatinaQuita(i),
              onCambia: (pos, escala, rot) =>
                  onPegatinaMueve(i, pegatinas[i].copyWith(pos: pos, escala: escala, rotacion: rot)),
              onSuelta: onPegatinaSuelta,
              child: PegatinaView(nombre: pegatinas[i].nombre, lado: 120, animada: animadas),
            ),
          if (m != null && m.sticker.formato != FormatoSticker.ninguno)
            _Colocable(
              pos: m.sticker.pos,
              escala: m.sticker.escala,
              rotacion: 0,
              tam: tam,
              activo: !dibujando,
              onToca: onMusicaToca,
              onCambia: (pos, escala, _) => onMusicaCambia(pos, escala),
              // Igual que el texto y las pegatinas: al soltarlo, el carrusel de
              // color vuelve a mandar sobre la foto.
              onSuelta: onMusicaSuelta,
              child: StickerMusicaView(
                sticker: m.sticker,
                girando: animadas,
                anchoLetra: tam.width - 60,
              ),
            ),
          for (final i in orden)
            _Colocable(
              pos: capas[i].pos,
              escala: capas[i].escala,
              rotacion: capas[i].rotacion,
              tam: tam,
              activo: !dibujando,
              onToca: () => onCapaToca(i),
              onCambia: (pos, escala, rot) {
                final c = capas[i].copia()
                  ..pos = pos
                  ..escala = escala
                  ..rotacion = rot;
                onCapaMueve(i, c);
              },
              onSuelta: onCapaSuelta,
              child: SizedBox(
                width: tam.width * 0.9,
                child: Center(child: TextoHistoria(capas[i])),
              ),
            ),
        ],
      ),
    );
  }
}

/// Envoltorio que hace que algo se pueda arrastrar, girar y escalar con
/// pellizco encima de la foto. Lo usan tanto las capas de texto como el
/// sticker de música: es el mismo gesto y sería absurdo escribirlo dos veces.
class _Colocable extends StatefulWidget {
  const _Colocable({
    required this.pos,
    required this.escala,
    required this.rotacion,
    required this.tam,
    required this.child,
    required this.onCambia,
    this.onSuelta,
    this.onToca,
    this.activo = true,
  });

  final Offset pos;
  final double escala, rotacion;
  final Size tam;
  final Widget child;
  final void Function(Offset pos, double escala, double rotacion) onCambia;
  final VoidCallback? onSuelta, onToca;
  final bool activo;

  @override
  State<_Colocable> createState() => _ColocableState();
}

/// **El reconocedor que no se deja robar el arrastre.**
///
/// Aquí estaba el problema que el dueño resumió como «el texto cuesta un huevo
/// de moverlo». No era el área de agarre —la caja de una capa de texto ya
/// ocupa el 90 % del ancho— ni el ratón —`ScaleGestureRecognizer` lo acepta—:
/// era que **el carrusel de filtros de color envuelve la foto entera** con un
/// `onHorizontalDragUpdate` (`CarruselColor`, en `core/filtros.dart`).
///
/// Dos reconocedores sobre el mismo puntero se pelean en la arena de Flutter y
/// gana **el primero que se declara**. Un arrastre horizontal pasa el umbral
/// del reconocedor horizontal antes que el de escala, así que el carrusel se
/// llevaba el gesto: arrastrabas el texto de lado y lo que se movía era el
/// filtro. Sólo se dejaba mover en vertical, y de ahí la pelea.
///
/// `rejectGesture` → `acceptGesture` es el remedio de siempre: cuando la arena
/// le dice a este reconocedor que ha perdido, lo acepta igual. Y para que no
/// pasen las dos cosas a la vez, en cuanto se coge una capa el editor apaga el
/// carrusel (ver `onCambia` desde `onScaleStart`). Un arrastre que EMPIEZA
/// sobre un texto o una pegatina la mueve; uno que empieza sobre la foto sigue
/// cambiando el filtro, que es como tiene que ser.
class _EscalaTerca extends ScaleGestureRecognizer {
  @override
  void rejectGesture(int pointer) => acceptGesture(pointer);
}

class _ColocableState extends State<_Colocable> {
  late Offset _pos0;
  late double _esc0, _rot0;
  Offset _foco0 = Offset.zero;

  /// Si lo tienes cogido ahora mismo. Sólo para que se note: crece un pelín y
  /// coge sombra. Un elemento que se arrastra sin acusar el toque no dice si lo
  /// has agarrado o si te has quedado a un pelo.
  bool _cogido = false;

  void _empieza(ScaleStartDetails d) {
    _pos0 = widget.pos;
    _esc0 = widget.escala;
    _rot0 = widget.rotacion;
    _foco0 = d.focalPoint;
    setState(() => _cogido = true);
    // Se avisa al editor SIN mover nada: es lo que apunta esta capa como "la
    // que se está arrastrando" y, de paso, apaga el carrusel de color antes de
    // que le dé tiempo a robar el gesto.
    widget.onCambia(widget.pos, widget.escala, widget.rotacion);
  }

  void _sigue(ScaleUpdateDetails d) {
    final delta = d.focalPoint - _foco0;
    widget.onCambia(
      Offset(
        // **De borde a borde.** El 0,02 de margen impedia llevar nada al
        // filo: el dueno lo pidio claro, <<que la caja sea toda la pantalla>>.
        // Se puede dejar medio colgando, como en cualquier editor, y como el
        // que queda dentro sigue siendo la mitad, se puede volver a coger.
        (_pos0.dx + delta.dx / widget.tam.width).clamp(0.0, 1.0),
        (_pos0.dy + delta.dy / widget.tam.height).clamp(0.0, 1.0),
      ),
      // **Con UN dedo no se toca ni el tamaño ni el giro.** Antes se
      // recalculaban siempre, y con un solo puntero `d.scale` vale 1: cada vez
      // que movías el dedo, el tamaño volvía al que tenía al empezar el
      // arrastre. Eso pisaba lo que hace el segundo dedo desde fuera (ver
      // `_SegundoDedo` en el editor), así que la pinza a distancia no podía
      // funcionar: cambiaba el tamaño y el siguiente milímetro de arrastre lo
      // deshacía.
      //
      // Con dos dedos ENCIMA sigue funcionando como siempre.
      d.pointerCount >= 2 ? (_esc0 * d.scale).clamp(0.3, 4.0) : widget.escala,
      d.pointerCount >= 2 ? _rot0 + d.rotation : widget.rotacion,
    );
  }

  void _suelta() {
    if (mounted) setState(() => _cogido = false);
    widget.onSuelta?.call();
  }

  @override
  Widget build(BuildContext context) {
    final x = widget.pos.dx * widget.tam.width;
    final y = widget.pos.dy * widget.tam.height;
    return Positioned(
      left: 0,
      top: 0,
      child: Transform.translate(
        offset: Offset(x, y),
        child: FractionalTranslation(
          translation: const Offset(-0.5, -0.5),
          child: Transform.rotate(
            angle: widget.rotacion,
            // Al cogerlo crece un 5 %: no es adorno, es la única señal de que
            // el gesto ha prendido. Va por FUERA de la escala del usuario para
            // no ensuciar la que se guarda.
            child: AnimatedScale(
              scale: _cogido ? 1.05 : 1.0,
              duration: T.mFast,
              child: Transform.scale(
                scale: widget.escala,
                child: IgnorePointer(
                  ignoring: !widget.activo,
                  // En el escritorio, el cursor dice que esto se mueve antes de
                  // intentarlo.
                  child: MouseRegion(
                    cursor: _cogido ? SystemMouseCursors.grabbing : SystemMouseCursors.grab,
                    child: RawGestureDetector(
                      behavior: HitTestBehavior.opaque,
                      gestures: <Type, GestureRecognizerFactory>{
                        // El toque sigue existiendo (editar el texto, quitar la
                        // pegatina), y va con el arrastre en el mismo sitio.
                        TapGestureRecognizer: GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                          TapGestureRecognizer.new,
                          (r) => r.onTap = widget.onToca,
                        ),
                        _EscalaTerca: GestureRecognizerFactoryWithHandlers<_EscalaTerca>(
                          _EscalaTerca.new,
                          (r) => r
                            // `down` y no `start`: el movimiento se cuenta
                            // desde donde pulsaste, así que lo que arrastras no
                            // pega un salto de un dedo al empezar.
                            ..dragStartBehavior = DragStartBehavior.down
                            ..onStart = _empieza
                            ..onUpdate = _sigue
                            ..onEnd = (_) => _suelta(),
                        ),
                      },
                      child: Padding(
                        // Margen de agarre. La caja de un texto es ancha pero
                        // MUY baja —lo alto que sean las letras—, así que sin
                        // esto cogerlo por arriba o por abajo era puntería.
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: widget.child,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PintaTrazos extends CustomPainter {
  const _PintaTrazos(this.trazos, this.tam);

  final List<_Trazo> trazos;
  final Size tam;

  @override
  void paint(Canvas c, Size s) {
    for (final t in trazos) {
      if (t.puntos.isEmpty) continue;
      final p = Paint()
        ..color = t.color
        ..strokeWidth = t.grosor
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      final path = Path();
      final p0 = Offset(t.puntos.first.dx * s.width, t.puntos.first.dy * s.height);
      path.moveTo(p0.dx, p0.dy);
      for (final q in t.puntos.skip(1)) {
        path.lineTo(q.dx * s.width, q.dy * s.height);
      }
      c.drawPath(path, p);
    }
  }

  @override
  bool shouldRepaint(_PintaTrazos o) => true;
}

class _PaletaPincel extends StatelessWidget {
  const _PaletaPincel({
    required this.tinta,
    required this.grosor,
    required this.onTinta,
    required this.onGrosor,
  });

  final Color tinta;
  final double grosor;
  final ValueChanged<Color> onTinta;
  final ValueChanged<double> onGrosor;

  static const _colores = [T.pink, T.lilac, T.amber, T.white, T.ink, T.pinkOn, T.lilacOn];

  @override
  Widget build(BuildContext context) => Column(
    children: [
      SizedBox(
        width: 220,
        child: Slider(value: grosor, min: 2, max: 28, onChanged: onGrosor),
      ),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (final c in _colores)
            GestureDetector(
              onTap: () => onTinta(c),
              child: Container(
                width: 30,
                height: 30,
                margin: const EdgeInsets.symmetric(horizontal: 5),
                decoration: BoxDecoration(
                  color: c,
                  shape: BoxShape.circle,
                  border: Border.all(color: tinta == c ? T.white : T.white.withValues(alpha: 0.4), width: tinta == c ? 3 : 1),
                ),
              ),
            ),
        ],
      ),
    ],
  );
}

/// Botón circular de la columna de la derecha (y la flecha de volver).
class _Redondo extends StatelessWidget {
  const _Redondo({required this.icono, required this.etiqueta, required this.onTap, this.activo = false, this.hijo});

  final IconData icono;
  final String etiqueta;
  final VoidCallback onTap;
  final bool activo;

  /// Lo que va dentro del círculo en vez del icono. Lo usa el botón del mood
  /// para enseñar el emoji del mood que llevas: con un icono de carita se
  /// confundía con el de pegatinas, que es otra carita.
  final Widget? hijo;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: etiqueta,
    child: Tooltip(
      message: etiqueta,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          width: 42,
          height: 42,
          margin: const EdgeInsets.symmetric(vertical: 5, horizontal: 6),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: activo ? T.white : T.ink.withValues(alpha: 0.42),
            border: Border.all(color: T.white.withValues(alpha: 0.35)),
          ),
          alignment: Alignment.center,
          child: hijo ?? Icon(icono, size: 21, color: activo ? T.ink : T.white),
        ),
      ),
    ),
  );
}

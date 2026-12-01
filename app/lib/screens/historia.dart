import 'dart:async';
import 'dart:math' show max, min, pi;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/emoji_builder.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/mood_propio.dart';
import '../core/mood.dart';
import '../core/fechas.dart';
import '../core/portada_destacado.dart';
import '../core/tokens.dart';
import '../core/widgets.dart';
import '../data/fotos.dart' show urlFoto;
import '../state.dart';
// El corazón y el menú de moderación son los MISMOS que en Cerca: se importan
// en vez de duplicarlos para que el visor no acabe con su propia versión.
import '../widgets/video_historia.dart';
import '../core/catalogo_musica.dart';
import 'musica.dart' show sonarFragmentoEnBucle;
import 'nearby.dart' show toggleHeart, showBlockReportSheet, PersonDetailScreen, chatParaResponder;
import 'seguidores.dart' show fichaDeProvider;

/// ¿Puedo ver el CONTENIDO de esta persona? Es decir: sus historias, sus
/// destacados y sus fotos.
///
/// Es el espejo exacto de `puedeVerContenidoDe` de `firestore.rules`: lo mío
/// siempre, lo de un perfil público también, y lo de un perfil privado sólo si
/// me ha aceptado como seguidor.
///
/// **No es un adorno de la interfaz: es lo que evita PEDIR lo que el servidor
/// va a denegar.** Y eso no se arregla después: una consulta a `fotos` que no
/// acote `autorPrivado == false` y meta a un privado al que no sigues no
/// devuelve "unas fotos menos", falla ENTERA con `permission-denied` y la tira
/// se queda en blanco. Por eso se filtra antes de consultar
/// (`uidsCercaProvider`) y no al recibir.
///
/// Mientras no se sabe si alguien es privado se contesta que NO. Equivocarse
/// hacia "no lo pidas" sólo cuesta que el aro aparezca un instante más tarde;
/// equivocarse al revés es la consulta rota.
///
/// SEGUIR NO ES PODER HABLAR: esto abre el contenido y nada más. La
/// conversación sigue dependiendo de la solicitud de mood, que va por su lado.
/// Y tampoco tiene que ver con Cerca: quien tiene el perfil privado sigue
/// saliendo en la lista y en el mapa con su nombre, su foto y su mood — que es
/// justo lo que hace falta para decidir si seguirle.
///
/// Vive aquí, en el visor, porque las tres pantallas que enseñan historias
/// (`nearby.dart`, `home_historias.dart` y este fichero) ya importan éste, así
/// que no hace falta ningún import nuevo entre ellas.
final puedoVerContenidoDeProvider = Provider.family<bool, String>((ref, uid) {
  final yo = ref.watch(meProvider).value;
  if (yo == null) return false;
  if (yo.uid == uid) return true;
  final privado = ref.watch(perfilPrivadoProvider(uid)).value;
  if (privado == null) return false;
  if (!privado) return true;
  return (ref.watch(siguiendoProvider).value ?? const <String, EstadoSeguimiento>{})[uid] ==
      EstadoSeguimiento.siguiendo;
});

/// Una foto del visor.
///
/// Lleva un `ImageProvider` y no una URL a propósito: así el visor sirve tanto
/// para una historia ya publicada (`NetworkImage`) como para la que acabas de
/// hacer y todavía sólo está en memoria (`MemoryImage`, S73). Sin eso habría
/// que esperar a que Firestore devolviera el apunte para poder enseñarla.
class DiapositivaHistoria {
  const DiapositivaHistoria({
    required this.imagen,
    this.mood,
    this.moodPropio,
    this.creada,
    this.frase,
    this.id,
    this.musicaTitulo,
    this.musicaUrl,
    this.musicaInicio = 0,
    this.musicaDuracion = 0,
    this.videoUrl,
    this.videoDuracion = 0,
    this.sinSonido = false,
    this.etiquetas = const [],
  });

  final ImageProvider imagen;

  /// El mood **de la historia**, el que tenía puesto quien la publicó cuando la
  /// publicó. No es el de su autor de ahora: ver `Foto.mood`.
  final Mood? mood;

  /// Y su cara, si se publicó con un mood inventado: emoji, frase y la bola
  /// compuesta, copiadas en la propia historia. Ver `Foto.moodPropio`.
  ///
  /// `null` no significa "sin cara": significa que esta historia no trae una
  /// suya. Quien pinta decide entonces si cae a la del autor —sólo tiene
  /// sentido en las historias de antes, que tampoco traen [mood]— o pinta la
  /// del mood de la app. Ver `_MoodDeLaHistoria`.
  final MoodPropio? moodPropio;

  final DateTime? creada;
  final String? frase;

  /// El id de `fotos/{id}`, si viene de un apunte ya publicado. `null` en las
  /// dos que no lo tienen: la vista previa que acabas de publicar (todavía no
  /// hay respuesta de Firestore) y la de ver una vez, que ya se ha gastado.
  /// Hace falta para dos cosas que sólo aplican a historias de verdad: apuntar
  /// que la he visto (`marcarVistaHistoria`) y, si es la mía, poder pedir quién
  /// la ha visto.
  final String? id;

  /// Música de fondo (Pixabay Music), opcional. Ver `Foto.musicaUrl`.
  final String? musicaTitulo, musicaUrl;
  final int musicaInicio, musicaDuracion;

  bool get tieneMusica => (musicaUrl ?? '').isNotEmpty;

  /// El mp4, si esta diapositiva es un vídeo. `imagen` sigue estando y sigue
  /// haciendo falta: es la PORTADA (un fotograma), lo que se ve mientras el
  /// vídeo abre y lo que queda si no llega a abrir.
  final String? videoUrl;

  /// Lo que dura el vídeo, en segundos. Manda sobre los 5 s de una foto: una
  /// historia de 12 s que se cortara a los 5 no sería la historia.
  final int videoDuracion;

  bool get esVideo => (videoUrl ?? '').isNotEmpty;

  /// Se publicó callado a propósito. Ver `Foto.sinSonido`.
  final bool sinSonido;

  /// El vídeo va sin voz: o porque manda una canción, o porque quien lo
  /// publicó lo silenció. Desde aquí las dos cosas se ven igual.
  bool get mudo => tieneMusica || sinSonido;

  /// **Quién sale etiquetado**, por uid. Es el espejo `fotos.etiquetas`, que
  /// escribe sólo el servidor (ver `Foto.etiquetas`).
  ///
  /// Se pinta EN EL PIE y no sobre la foto, y eso no es una simplificación
  /// gratuita: el editor APLANA la historia a píxeles, así que un nombre
  /// colocado encima de la imagen sería un nombre dibujado —no tocable, no
  /// comprobable y, sobre todo, imposible de quitar para quien sale en él—.
  /// Aquí es un widget de verdad: lleva a la ficha, y a quien está etiquetado
  /// le ofrece quitarse de un toque. El punto sobre la foto es otra versión
  /// (`docs/etiquetar.md` §5.5).
  final List<String> etiquetas;

  /// Desde un apunte de `fotos/{id}`, que es de donde saldrán casi todas.
  factory DiapositivaHistoria.deFoto(Foto f) => DiapositivaHistoria(
    id: f.id,
    imagen: NetworkImage(f.url),
    mood: f.mood,
    moodPropio: f.moodPropio,
    creada: f.createdAt,
    frase: f.frase.isEmpty ? null : f.frase,
    musicaTitulo: f.musicaTitulo,
    musicaUrl: f.musicaUrl,
    musicaInicio: f.musicaInicio,
    musicaDuracion: f.musicaDuracion,
    videoUrl: f.videoUrl,
    videoDuracion: f.videoDuracion,
    sinSonido: f.sinSonido,
    etiquetas: f.etiquetas,
  );
}

/// Las historias de **una** persona dentro de la cola del visor.
///
/// El visor no recibe una lista de fotos sino una lista de estas: quién es el
/// autor va pegado a sus diapositivas, no en parámetros sueltos del visor. Sin
/// eso, encadenar personas obligaría a llevar cinco listas paralelas (nombres,
/// uids, moods, fotos, distancias) en el mismo orden y a mano.
class HistoriasDePersona {
  const HistoriasDePersona({
    required this.diapositivas,
    required this.autor,
    this.autorUid,
    this.autorMood,
    this.autorMoodPropio,
    this.autorFoto,
    this.distancia,
  });

  final List<DiapositivaHistoria> diapositivas;
  final String autor;
  final String? autorUid, autorFoto, distancia;
  final Mood? autorMood;

  /// Su mood inventado, si se ha hecho uno (`users.moodPropio`). Va aparte de
  /// `autorMood` y no en su lugar: el mood propio **cuelga** de uno de la app,
  /// que es de donde salen el color del aro y el del chip. Lo que cambia es la
  /// cara: la compuesta si la hay, y si no la del mood de siempre.
  final MoodPropio? autorMoodPropio;
}

/// El emoji de alguien: el compuesto si se lo ha hecho, el de su mood propio
/// escrito con el teclado si no, y el del mood de la app en último caso.
/// Nunca vacío — ese es justo el criterio.
Widget emojiDePersona({required MoodPropio? propio, required Mood? mood, double size = 18}) {
  final emoji = propio?.emoji.isNotEmpty == true
      ? propio!.emoji
      // `mood.emoji3d` y no una tabla de aquí. Había una copia local de los
      // seis emojis, y había hecho lo que hacen todas las copias: divergir.
      // El After salía 🍸 aquí y 🍹 en el resto de la app, o sea el mismo
      // mood con dos caras según la pantalla. Y cualquier emoji que se
      // escriba aquí y no esté en `assets/moods3d/` cae al glifo de la
      // fuente, que en web puede no existir y deja un hueco. Con el enum como
      // única fuente eso no puede volver a pasar: los seis del catálogo están
      // comprobados.
      : (mood == null ? '🙂' : mood.emoji3d);
  return EmojiMoodOTexto(comp: propio?.comp, emoji: emoji, size: size);
}

/// **El mood de una historia es el de la historia, no el de su autor.**
///
/// Una historia es la foto de un momento y el mood es parte de ese momento: si
/// cambias de mood, lo que publicaste ayer no cambia con él. Aquí estaba el
/// fallo que se arregla —la pastilla del visor y la tarjeta de la tira sacaban
/// la cara y la frase del autor EN VIVO (`users.moodPropio`), así que cambiar
/// de mood, editarlo o borrarlo de "Mis moods" reescribía historias ya
/// publicadas.
///
/// La regla, en una línea: **si la historia trae mood, manda la historia y sólo
/// la historia** —incluida su cara, que puede no tenerla y entonces se pinta el
/// mood de la app, que es lo que se publicó—. Del autor no se coge nada.
///
/// El único caso en que se cae al autor es la historia que **no trae mood**:
/// las publicadas antes de que esto se guardara. Ahí no hay nada de lo que
/// tirar, y dejarlas sin pastilla sería borrarles algo que hoy se ve. Es lo
/// conservador: se quedan exactamente como estaban.
({Mood? mood, MoodPropio? propio}) moodDeHistoria({
  required Mood? historia,
  required MoodPropio? historiaPropio,
  required Mood? autor,
  required MoodPropio? autorPropio,
}) => historia == null
    ? (mood: autor, propio: autorPropio)
    : (mood: historia, propio: historiaPropio);

/// S72 · Visor de historia (24 h) de **una sola** persona.
///
/// Abre a pantalla completa. `autorUid` sólo hace falta para el corazón; si la
/// historia es tuya (`propia`) no hay ni corazón ni barra de respuesta —
/// responderte a ti mismo no lleva a ninguna parte — y en su lugar se dice lo
/// que le queda de vida.
///
/// Se queda porque hay dos aperturas que **no** se encadenan con nadie y no
/// tendría sentido pedirles una cola de una persona: la vista previa de la
/// historia que acabas de publicar (`share.dart`, `propia: true`) y la historia
/// de ver una vez (`home_historias.dart`), que se gasta al abrirla. Para lo
/// demás, `abrirColaHistorias`.
Future<void> abrirVisorHistoria(
  BuildContext context, {
  required List<DiapositivaHistoria> diapositivas,
  required String autor,
  int inicial = 0,
  String? autorUid,
  Mood? autorMood,
  MoodPropio? autorMoodPropio,
  String? autorFoto,
  String? distancia,
  bool propia = false,
}) {
  if (diapositivas.isEmpty) return Future.value();
  return abrirColaHistorias(
    context,
    cola: [
      HistoriasDePersona(
        diapositivas: diapositivas,
        autor: autor,
        autorUid: autorUid,
        autorMood: autorMood,
        autorMoodPropio: autorMoodPropio,
        autorFoto: autorFoto,
        distancia: distancia,
      ),
    ],
    inicial: inicial,
    propia: propia,
  );
}

/// S72 · Visor de historias **encadenadas**, como en Instagram.
///
/// `cola` son las personas en el orden en el que las enseña la pantalla que
/// abre el visor (en moodi, por cercanía) y `persona` es por cuál se empieza.
/// Al acabarse las diapositivas de alguien se salta a la primera del siguiente,
/// y sólo cuando se acaban todas se cierra.
///
/// Las personas sin diapositivas se caen aquí: es más seguro filtrarlas en un
/// sitio que confiar en que las cinco pantallas que abren el visor lo hagan.
///
/// Y por lo mismo se cae aquí quien tiene el **perfil privado** y no le sigues:
/// es la última puerta antes de pedirle las fotos al servidor, que las va a
/// denegar. En vez de entrar a una pantalla negra o a un error de permisos, no
/// se entra y se dice por qué.
Future<void> abrirColaHistorias(
  BuildContext context, {
  required List<HistoriasDePersona> cola,
  int persona = 0,
  int inicial = 0,
  bool propia = false,
}) {
  final conFotos = cola.where((p) => p.diapositivas.isNotEmpty).toList();

  // A quién se iba a abrir, apuntado ANTES de filtrar: el índice que trae quien
  // llama señala a su lista, y si por el camino se cae alguien deja de señalar
  // a la misma persona. Sin esto, dejar fuera a un privado abriría al vecino.
  final objetivo = persona >= 0 && persona < cola.length ? cola[persona] : null;

  final container = propia ? null : ProviderScope.containerOf(context, listen: false);
  bool visible(HistoriasDePersona p) {
    final u = p.autorUid;
    if (container == null || u == null) return true;
    return container.read(puedoVerContenidoDeProvider(u));
  }

  final utiles = conFotos.where(visible).toList();
  final bloqueados = conFotos.where((p) => !visible(p)).toList();

  // Se pedía justo lo que no se puede ver: se dice, y no se entra.
  if (utiles.isEmpty || (objetivo != null && bloqueados.contains(objetivo))) {
    if (bloqueados.isNotEmpty) showToast(context, context.t.profilePrivateLocked);
    return Future.value();
  }

  final desde = objetivo == null ? -1 : utiles.indexOf(objetivo);
  return Navigator.of(context).push(
    // ── LA RUTA TIENE QUE SER TRANSPARENTE ────────────────────────────────
    //
    // Al tirar de una historia hacia abajo para cerrarla, detras se tiene que
    // ver LA PANTALLA DE LA QUE VIENES: Home con su tira y su barra de
    // pestanas, o Cerca. La historia se despega, se encoge y va destapando la
    // app, como en Instagram.
    //
    // Esto era un `MaterialPageRoute(fullscreenDialog: true)`, y una ruta de
    // Material es OPACA: Flutter da por tapado todo lo que queda debajo y deja
    // de pintarlo. Por eso no bastaba con poner transparente el `Scaffold` del
    // visor —lo unico que asomaba era negro, no habia nada pintado detras—.
    // Con `opaque: false` la pantalla de debajo se sigue construyendo Y
    // pintando durante todo el gesto, que es justo lo que se pide.
    //
    // `barrierColor: Colors.transparent` para que no se cuele ningun velo
    // entre las dos: el unico negro que se ve es el de la propia tarjeta de la
    // historia, y ese va DENTRO de lo que se encoge (ver `_cerrable`).
    //
    // Se conserva la entrada de `fullscreenDialog` —la historia sube desde
    // abajo— porque es la que ya se conoce y porque casa con la salida, que la
    // baja: entra por donde se va. Hay que escribirla a mano porque
    // `PageRouteBuilder` no trae ninguna transicion propia; el `reverseCurve`
    // es el que hace que al cerrar acompane al dedo en vez de frenar al final.
    PageRouteBuilder<void>(
      opaque: false,
      barrierColor: Colors.transparent,
      fullscreenDialog: true,
      transitionDuration: const Duration(milliseconds: 260),
      reverseTransitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (context, animacion, secundaria) => VisorHistoria(
        cola: utiles,
        persona: desde < 0 ? 0 : desde,
        inicial: inicial,
        propia: propia,
      ),
      transitionsBuilder: (context, animacion, secundaria, hijo) => SlideTransition(
        position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(
          CurvedAnimation(
            parent: animacion,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          ),
        ),
        child: hijo,
      ),
    ),
  );
}

class VisorHistoria extends ConsumerStatefulWidget {
  const VisorHistoria({
    super.key,
    required this.cola,
    this.persona = 0,
    this.inicial = 0,
    this.propia = false,
  });

  /// Las personas a recorrer, en orden. Nunca vacía y sin nadie sin fotos:
  /// de eso se encarga `abrirColaHistorias`.
  final List<HistoriasDePersona> cola;

  /// Por qué persona de la cola se empieza, y por qué diapositiva suya.
  final int persona, inicial;

  final bool propia;

  @override
  ConsumerState<VisorHistoria> createState() => _VisorHistoriaState();
}

class _VisorHistoriaState extends ConsumerState<VisorHistoria> with SingleTickerProviderStateMixin {
  /// Lo que dura una FOTO en pantalla, como en cualquier visor de historias.
  /// Un vídeo dura lo suyo: ver [_duracionDe].
  static const _porFoto = Duration(seconds: 5);

  /// Duraciones de vídeo averiguadas al abrirlos, por url. El apunte de
  /// Firestore trae `videoDuracion`, pero los vídeos subidos antes de que
  /// existiera ese campo vienen a 0; en cuanto el reproductor abre uno, dice
  /// cuánto dura y se apunta aquí para que la barra deje de mentir.
  final Map<String, Duration> _duracionVideo = {};

  /// Lo que tiene que durar esta diapositiva.
  ///
  /// Con tope de un minuto: un vídeo largo con la barra corriendo media hora
  /// dejaría la cola de historias colgada de él, y la referencia tampoco pasa
  /// de ahí.
  Duration _duracionDe(DiapositivaHistoria d) {
    if (!d.esVideo) return _porFoto;
    final medida = _duracionVideo[d.videoUrl];
    final v = medida ?? (d.videoDuracion > 0 ? Duration(seconds: d.videoDuracion) : null);
    if (v == null || v.inMilliseconds <= 0) return _porFoto;
    return v > const Duration(minutes: 1) ? const Duration(minutes: 1) : v;
  }

  /// ¿Ha llegado ya la foto de la que se está viendo? ¿O ha fallado?
  ///
  /// **La barra no corre sobre una pantalla negra.** Antes arrancaba a la vez
  /// que la diapositiva pasara lo que pasara con la imagen: si la foto tardaba
  /// -o no llegaba nunca- se veía un rectángulo negro, mudo, con la barra
  /// avanzando encima como si se estuviera viendo algo, y a los cinco segundos
  /// pasaba a la siguiente. No había forma de saber si aquello estaba roto o
  /// cargando, y la historia se consumía sin haberse visto.
  ///
  /// Ahora la diapositiva no empieza a contar hasta que hay algo que mirar, y
  /// si la foto no llega se dice y la barra se queda quieta.
  bool _fotoLista = false;
  bool _fotoRota = false;

  /// La foto ya está: la diapositiva empieza a contar AHORA.
  void _fotoHaLlegado() {
    if (!mounted || _fotoLista) return;
    setState(() => _fotoLista = true);
    _reanudar();
  }

  /// La foto no va a llegar: se dice y la barra se para donde esté. No se pasa
  /// a la siguiente sola —sería saltarse una historia sin haberla enseñado—:
  /// se queda con el aviso puesto y quien mira decide si toca para avanzar o
  /// se sale.
  void _fotoHaFallado() {
    if (!mounted || _fotoRota) return;
    setState(() => _fotoRota = true);
    _barra.stop();
  }

  /// Arranca la barra desde cero con la duración de LA diapositiva que toca.
  /// Antes se llamaba a `_barra.forward(from: 0)` a pelo desde cinco sitios y
  /// todos daban 5 s: con vídeos eso corta unos y deja otros congelados.
  void _arrancarBarra() {
    final d = _diapositivas[_i.clamp(0, _diapositivas.length - 1)];
    _barra.duration = _duracionDe(d);
    // Cada diapositiva estrena su espera: lo que cargó la anterior no dice
    // nada de esta.
    _fotoLista = false;
    _fotoRota = false;
    if (d.esVideo) {
      // El vídeo se cuece aparte (`VideoHistoria` avisa de su duración y se
      // para con la barra); aquí no hay foto a la que esperar.
      _fotoLista = true;
      _barra.forward(from: 0);
      return;
    }
    // **Sin `forward`.** Se deja a cero y arranca `_fotoHaLlegado()` cuando
    // haya algo en pantalla. Si la imagen ya estaba en memoria, el propio
    // `Image` lo dice en el primer fotograma y esto no se nota.
    _barra.value = 0;
  }

  late final AnimationController _barra = AnimationController(vsync: this, duration: _porFoto)
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) _siguiente();
    });

  final _respuesta = TextEditingController();
  final _foco = FocusNode();

  /// La cola de verdad. Empieza siendo la que llega en el widget y **puede
  /// crecer**: al abrir una carpeta de destacados desde tu perfil llega una
  /// sola (esa carpeta) y `_expandirCarpetasDestacados` la completa con las
  /// hermanas para que también ahí haya cubo. Ver ese método.
  late List<HistoriasDePersona> _cola = widget.cola;

  /// Por dónde va el visor: `_p` es la persona dentro de la cola y `_i` la
  /// diapositiva dentro de esa persona. Los dos avanzan juntos en `_siguiente`.
  late int _p = widget.persona.clamp(0, _cola.length - 1);
  late int _i = widget.inicial.clamp(0, _cola[_p].diapositivas.length - 1);

  HistoriasDePersona get _persona => _cola[_p];
  List<DiapositivaHistoria> get _diapositivas => _persona.diapositivas;

  // ── Cubo 3D entre personas ──────────────────────────────────────────────
  /// El visor está montado sobre un `PageView` **de personas** (no de
  /// diapositivas): una página por cada uno de la cola. Eso es lo que permite
  /// el pliegue de cubo de Instagram al pasar de alguien al siguiente, con la
  /// rotación siguiendo el dedo en tiempo real, y no sólo una animación al
  /// soltar.
  ///
  /// Dentro de una misma persona **no hay cubo**: sus diapositivas siguen
  /// cambiando como siempre (toque a izquierda/derecha, corte seco). Es la
  /// gramática de la referencia y también la sensata: el cubo cuenta "cambio
  /// de persona", y usarlo para todo le quitaría el significado.
  ///
  /// **No es `final`**: si la cola crece (carpetas de destacados, ver
  /// `_expandirCarpetasDestacados`) hace falta uno nuevo que arranque ya en la
  /// carpeta abierta. El `PageView` lleva una `ValueKey` con el tamaño de la
  /// cola justo por eso: sin ella se quedaría pegado al controlador viejo.
  late PageController _paginas = PageController(initialPage: _p);

  /// Con una sola persona en la cola no hay nada entre lo que girar: el visor
  /// se pinta directamente, sin `PageView`. Así la vista previa de lo que
  /// acabas de publicar y la historia de ver una vez se comportan exactamente
  /// como antes.
  bool get _hayCubo => _cola.length > 1;

  /// La diapositiva por la que hay que empezar en la persona a la que se está
  /// yendo. La pone `_anterior()` (última de la persona de antes) y la limpia
  /// `_alCambiarPagina`.
  int? _diapoPendiente;

  /// Ids ya apuntados como "vistos" en esta sesión del visor, para no repetir
  /// la llamada al servidor cada vez que se reconstruye.
  final Set<String> _vistasMarcadas = {};

  /// Apunta que HE VISTO la diapositiva actual, si es de otra persona (nunca
  /// la mía) y tiene id (una que ya está en Firestore, no la vista previa que
  /// acabas de publicar ni una de ver una vez, que tiene su propio camino).
  void _marcarVistaActual() {
    if (widget.propia) return;
    final id = _diapositivas[_i].id;
    if (id == null || !_vistasMarcadas.add(id)) return;
    ref.read(repoProvider).marcarVistaHistoria(id);
  }

  // ── Música de fondo (S·Música) ──────────────────────────────────────────
  /// Un solo reproductor para todo el visor: cambiar de diapositiva para o
  /// cambia la canción, nunca hay dos sonando a la vez.
  final _audio = AudioPlayer();
  StreamSubscription<Duration>? _audioPos;

  /// Arranca (o para) la música de la diapositiva actual. El fragmento suena
  /// **en bucle** mientras dura la diapositiva en pantalla: si el usuario se
  /// entretiene escribiendo una respuesta (lo que pausa la barra), el bucle
  /// sigue sonando en vez de cortarse a los pocos segundos.
  Future<void> _actualizarMusica() async {
    await _audioPos?.cancel();
    _audioPos = null;
    await _audio.stop();
    final d = _diapositivas[_i];
    if (!d.tieneMusica) return;
    try {
      // El MISMO reproductor de fragmento que la previsualización del editor
      // (`musica.dart`), no una copia a mano: pone el modo bucle, arranca en la
      // marca elegida y corrige tanto el pasarse del final como el quedarse por
      // detrás del principio. La versión de aquí saltaba y rebobinaba por su
      // cuenta y le faltaban las dos últimas cosas, así que el visor sonaba
      // distinto a lo que el usuario acababa de oír al montar la historia.
      _audioPos = await sonarFragmentoEnBucle(
        _audio, d.musicaUrl!,
        inicio: d.musicaInicio, duracion: d.musicaDuracion,
      );
    } catch (e) {
      debugPrint('no se pudo reproducir la música de la historia: $e');
    }
  }

  void _pausarMusica() => _audio.pause();

  void _reanudarMusica() {
    if (_diapositivas[_i].tieneMusica) _audio.resume();
  }

  @override
  void initState() {
    super.initState();
    // Escribir pausa la historia; soltar el campo la reanuda. Sin esta segunda
    // mitad la barra se quedaba parada para siempre y el visor no avanzaba ni
    // se cerraba nunca (QA 10-ago-2026 #7). La música sigue la misma pareja de
    // gestos: se calla mientras se escribe, sigue al soltar el campo.
    _foco.addListener(() {
      if (_foco.hasFocus) {
        _barra.stop();
        _pausarMusica();
      } else {
        _reanudar();
        _reanudarMusica();
      }
    });
    // Por `_arrancarBarra` y no por `forward()` a pelo: así la primera
    // diapositiva espera a su foto igual que las demás.
    _arrancarBarra();
    _marcarVistaActual();
    _actualizarMusica();
    _expandirCarpetasDestacados();
  }

  // ── El cubo TAMBIÉN entre carpetas de destacados ────────────────────────
  /// Completa la cola con las **carpetas hermanas** cuando lo que se ha abierto
  /// es una carpeta de destacados del perfil propio.
  ///
  /// El perfil abre una carpeta con `abrirHistoriasDelPerfil`, que manda una
  /// cola de UNA sola entrada: sin más gente entre la que girar, `_hayCubo` era
  /// `false` y el visor de destacados se quedaba plano mientras el de Cerca sí
  /// plegaba. El dueño lo pidió explícito: *"al desplazarte entre historias de
  /// tu perfil también ha de salir la animación entre carpeta de destacados"*.
  ///
  /// Se resuelve **aquí y no en el perfil** a propósito: así la transición es
  /// literalmente la misma (el mismo `PageView`, el mismo `_cubo`) y ninguna de
  /// las cinco pantallas que abren el visor tiene que aprender a montar colas.
  /// El visor se pinta enseguida con la carpeta que se ha pedido y las hermanas
  /// entran cuando llegan; si no llegan, todo sigue como antes.
  ///
  /// **Cómo sabe que lo abierto ES una carpeta**: comparando los ids de las
  /// diapositivas con los `fotoIds` de cada destacado. Tiene que coincidir el
  /// conjunto entero, no basta con que se solapen: las "fotos de hoy" y las
  /// destacadas sueltas se abren con listas que pasan por las mismas carpetas y
  /// no son ninguna de ellas — ahí no hay hermanas y no debe crecer nada.
  Future<void> _expandirCarpetasDestacados() async {
    // Sólo tiene sentido en el perfil PROPIO y sólo si nadie ha mandado ya una
    // cola de verdad (Cerca, Home): esa manda y no se toca.
    if (!widget.propia || widget.cola.length > 1) return;
    final abiertos = {for (final d in widget.cola.first.diapositivas) if (d.id != null) d.id!};
    if (abiertos.isEmpty) return;

    final me = ref.read(meProvider).value;
    final uid = me?.uid;
    if (uid == null || uid.isEmpty) return;
    final repo = ref.read(repoProvider);

    final List<Destacado> destacados;
    final List<Foto> fotos;
    try {
      // Una sola lectura de cada uno: el visor no necesita seguir escuchando,
      // y dejar dos suscripciones vivas por historia abierta sería caro.
      destacados = await repo.watchDestacados(uid).first;
      fotos = await repo.watchFotos(uid).first;
    } catch (e) {
      debugPrint('no se pudieron leer las carpetas de destacados: $e');
      return;
    }
    if (!mounted) return;

    final porId = {for (final f in fotos) f.id: f};
    // Mismo criterio que la fila del perfil: los archivados no se pintan, y el
    // orden es el que trae `watchDestacados` (por antigüedad). Así el cubo va
    // en la misma dirección en la que se ven los círculos.
    final carpetas = <(Destacado, List<Foto>)>[];
    for (final d in destacados.where((d) => !d.archivada)) {
      final fs = [for (final id in d.fotoIds) if (porId[id] != null) porId[id]!];
      if (fs.isNotEmpty) carpetas.add((d, fs));
    }
    if (carpetas.length < 2) return;

    final actual = carpetas.indexWhere((c) {
      final ids = {for (final f in c.$2) f.id};
      return ids.length == abiertos.length && ids.containsAll(abiertos);
    });
    if (actual < 0) return;

    final cola = [
      for (final (d, fs) in carpetas)
        HistoriasDePersona(
          diapositivas: [for (final f in fs) DiapositivaHistoria.deFoto(f)],
          autor: d.nombre,
          autorFoto: portadaDe(d, porId),
          autorMood: me?.activeMood,
          autorMoodPropio: me?.activeMoodPropio,
        ),
    ];
    // La diapositiva que se estaba viendo se conserva por su id: entre que se
    // abrió y llegan las hermanas la barra puede haber pasado de página, y
    // volver a la primera sería un salto hacia atrás delante del usuario.
    final vista = _diapositivas[_i].id;
    final i = vista == null ? _i : cola[actual].diapositivas.indexWhere((d) => d.id == vista);

    // Tirar el controlador aquí mismo es seguro: hasta ahora la cola era de
    // una, o sea que `_hayCubo` era `false` y NO había ningún `PageView`
    // enganchado a él.
    _paginas.dispose();
    setState(() {
      _cola = cola;
      _p = actual;
      _i = i < 0 ? 0 : i;
      _paginas = PageController(initialPage: actual);
    });
  }



  @override
  void dispose() {
    _barra.dispose();
    _paginas.dispose();
    _respuesta.dispose();
    _foco.dispose();
    _audioPos?.cancel();
    _audio.dispose();
    super.dispose();
  }

  /// Vuelve a poner la barra en marcha desde donde se quedó. No se llama a
  /// `forward()` a ciegas: con la barra al final dispararía el paso a la
  /// siguiente foto por sorpresa.
  void _reanudar() {
    if (!mounted || _menuAbierto || _barra.isAnimating || _barra.value >= 1) return;
    // Y no se reanuda sobre una foto que no está: soltar el dedo, cerrar el
    // menú o salir del campo de respuesta no puede poner a correr la barra
    // sobre un rectángulo negro.
    if (!_fotoLista || _fotoRota) return;
    _barra.forward();
  }

  /// Con el menú abierto la historia se queda quieta. Hace falta bandera y no
  /// sólo un `stop()`: abrir la hoja le quita el foco al campo de respuesta, y
  /// eso dispara la reanudación por el `FocusNode` — la historia se acababa
  /// debajo de la hoja y se llevaba el visor por delante.
  bool _menuAbierto = false;

  /// Cuantos dedos hay puestos ahora mismo sobre la historia.
  ///
  /// Se cuenta en vez de mirar un simple si/no porque con dos dedos puestos,
  /// levantar uno solo no puede reanudar: el otro sigue ahi y la historia
  /// tiene que seguir quieta.
  int _dedos = 0;

  /// **Mantener pulsado congela la historia**, como en cualquier visor de
  /// historias: mientras el dedo este puesto no corre la barra, ni el video,
  /// ni la musica.
  ///
  /// Sin esto la historia se le iba de las manos al dueno: medido el
  /// 28-ago-2026 con el dedo puesto 12 s seguidos, se le pasaron DOS personas
  /// por debajo sin tocar nada (Claudia -> Dani -> Gerard, ~5 s por
  /// diapositiva). Es la mitad de lo que el llamaba "se vuelve loco".
  ///
  /// Va en un `Listener` y no en el `GestureDetector`: los eventos crudos no
  /// entran en el ring de gestos, asi que esto NO compite con el toque de
  /// cambiar de diapositiva ni con los arrastres — que es justo lo que
  /// pasaria con un `onTapDown`, que si pelearia por el gesto con las zonas
  /// de toque de `_anterior`/`_siguiente`.
  ///
  /// El video no hay que tocarlo: ya sigue a la barra por su cuenta
  /// (`enPausa: !_barra.isAnimating`). La musica si, y va emparejada con la
  /// barra igual que en el listener del foco.
  void _dedoPuesto() {
    _dedos++;
    if (_menuAbierto || _foco.hasFocus) return;
    if (_barra.isAnimating) _barra.stop();
    _pausarMusica();
  }

  void _dedoLevantado() {
    _dedos = (_dedos - 1).clamp(0, 9);
    if (_dedos > 0) return;
    // No hace falta blindar el orden contra el `_siguiente()` del toque
    // normal: si el toque gana primero, `_arrancarBarra` deja la foto nueva
    // sin cargar y `_reanudar` se planta solo en su guarda `!_fotoLista`; y si
    // reanuda primero, `_arrancarBarra` la reinicia acto seguido. Lo mismo con
    // el menu y con el campo de respuesta, que paran la barra ellos al
    // activarse.
    if (_menuAbierto || _foco.hasFocus) return;
    _reanudar();
    _reanudarMusica();
  }

  // ── Cerrar empujando hacia abajo ────────────────────────────────────────
  /// Lo que llevas arrastrado hacia abajo, en píxeles. Mueve y encoge la
  /// historia mientras arrastras: sin eso el gesto no se descubre —no hay nada
  /// que diga que se puede— y al soltar la pantalla desaparecería de golpe.
  double _bajando = 0;

  /// A partir de aquí, soltar cierra. Por debajo, la historia vuelve a su
  /// sitio. 110 px es bastante más que el arranque de un desplazamiento
  /// vertical accidental y bastante menos que media pantalla.
  static const _umbralCerrar = 110.0;

  /// Un empujón rápido hacia abajo cierra aunque no se hayan recorrido los
  /// 110 px: es como se cierra de verdad, de un manotazo.
  static const _velocidadCerrar = 700.0;

  /// Lo que llevas arrastrado hacia ARRIBA, en píxeles. No mueve nada en
  /// pantalla —el panel es una hoja que sale al soltar—, pero se cuenta por lo
  /// mismo que `_bajando`: para poder abrirlo por RECORRIDO y no sólo por un
  /// golpe rápido. Ver `_finArrastreVertical`.
  double _subiendo = 0;

  /// A partir de aquí, soltar abre el panel. Menos que el umbral de cerrar
  /// (110) porque subir no tiene el respaldo visual de ver la historia
  /// encogerse: si el recorrido fuera igual de largo, sin nada que lo acompañe
  /// parecería que no pasa nada.
  static const _umbralPanel = 90.0;

  /// Un empujón rápido hacia arriba abre el panel aunque no se hayan recorrido
  /// los 90 px, igual que el manotazo hacia abajo cierra.
  static const _velocidadPanel = 250.0;

  void _arrastreVertical(DragUpdateDetails d) {
    final dy = d.delta.dy;
    // Sólo hacia abajo encoge la historia. Hacia arriba manda el panel de
    // estadísticas, y mezclarlos haría que subir un poco encogiera la historia
    // por sorpresa; pero el recorrido hacia arriba **sí se cuenta**, que es lo
    // que permite abrir el panel arrastrando despacio.
    if (_bajando <= 0 && dy < 0) {
      _subiendo = (_subiendo - dy).clamp(0.0, 900.0);
      if (_barra.isAnimating) _barra.stop();
      return;
    }
    _subiendo = 0;
    setState(() => _bajando = (_bajando + dy).clamp(0.0, 600.0));
    // Mientras se arrastra, la historia se para: si sigue corriendo puede
    // saltar de diapositiva debajo del dedo.
    if (_bajando > 0 && _barra.isAnimating) _barra.stop();
  }

  void _finArrastreVertical(DragEndDetails d) {
    final vy = d.primaryVelocity ?? 0;
    // Hacia arriba y sin haber bajado nada: es el gesto del panel de
    // estadísticas, que sólo tiene sentido sobre la propia.
    if (_bajando == 0) {
      final subido = _subiendo;
      _subiendo = 0;
      // Por RECORRIDO o por velocidad. Antes sólo valía la velocidad, y con eso
      // el gesto era casi imposible con el ratón: se arrastra despacio y hasta
      // el borde, se suelta con la mano quieta y `primaryVelocity` sale casi a
      // cero. Con el dedo colaba porque nadie desliza despacio en una historia.
      if (widget.propia && (subido > _umbralPanel || vy < -_velocidadPanel)) {
        _verQuienVio();
      } else {
        _reanudar();
      }
      return;
    }
    _subiendo = 0;
    if (_bajando > _umbralCerrar || vy > _velocidadCerrar) {
      Navigator.of(context).maybePop();
      return;
    }
    // No ha llegado: vuelve a su sitio y la historia sigue donde estaba.
    setState(() => _bajando = 0);
    _reanudar();
  }

  /// Siguiente diapositiva; si era la última de esta persona, la **primera de
  /// la siguiente**, que es lo que hace cualquier visor de historias. Sólo
  /// cuando se acaba la última persona de la cola se cierra el visor.
  ///
  /// Al cambiar de persona se cierra el teclado y se vacía lo que hubiera
  /// escrito: una respuesta a medias no puede acabar yéndose al chat de otro.
  void _siguiente() {
    if (_i + 1 < _diapositivas.length) {
      setState(() => _i++);
      _arrancarBarra();
      _marcarVistaActual();
      _actualizarMusica();
      return;
    }
    if (_p + 1 < _cola.length) {
      _cambiarDePersona(_p + 1, 0);
      return;
    }
    Navigator.of(context).maybePop();
  }

  /// Anterior diapositiva; en la primera de alguien, la **última de la persona
  /// de antes**. En la primera de la primera persona no hay a dónde ir: se
  /// reinicia la que se está viendo, como hasta ahora.
  void _anterior() {
    if (_i > 0) {
      setState(() => _i--);
      _arrancarBarra();
      _marcarVistaActual();
      _actualizarMusica();
      return;
    }
    if (_p > 0) {
      _cambiarDePersona(_p - 1, _cola[_p - 1].diapositivas.length - 1);
      return;
    }
    _arrancarBarra();
  }

  /// Salta a otra persona de la cola. Con cubo, **no** cambia el estado a
  /// mano: se lo pide al `PageView` y deja que la página gire; el estado lo
  /// aplica `_alCambiarPagina` cuando la página ya es la nueva. Así el salto
  /// automático (se acabaron sus historias) se ve exactamente igual que el
  /// deslizamiento con el dedo, que es justo lo que se pedía.
  void _cambiarDePersona(int p, int i) {
    if (_hayCubo && _paginas.hasClients) {
      _diapoPendiente = i;
      // La barra se para durante el giro: si sigue corriendo, puede llegar al
      // final a mitad de animación y encadenar un segundo salto.
      _barra.stop();
      _audio.stop();
      _paginas.animateToPage(p, duration: const Duration(milliseconds: 420), curve: Curves.easeInOut);
      return;
    }
    _aplicarPersona(p, i);
  }

  /// Lo que hay que hacer cuando la persona visible ya ES otra.
  void _aplicarPersona(int p, int i) {
    _respuesta.clear();
    if (_foco.hasFocus) _foco.unfocus();
    if (!mounted) return;
    setState(() {
      _p = p;
      _i = i.clamp(0, _cola[p].diapositivas.length - 1);
    });
    _arrancarBarra();
    _marcarVistaActual();
    _actualizarMusica();
  }

  /// El `PageView` ha cambiado de página: o porque se lo hemos pedido
  /// (`_cambiarDePersona`) o porque el usuario ha deslizado con el dedo. Las
  /// dos acaban aquí, que es lo que hace que el resultado sea el mismo.
  void _alCambiarPagina(int p) {
    final i = _diapoPendiente ?? 0;
    _diapoPendiente = null;
    _aplicarPersona(p, i);
  }

  /// Da o quita el corazón, igual que en Cerca. El estado no es local: sale de
  /// `heartsGivenProvider`, así que el visor sabe si ya se lo habías dado antes
  /// de abrirlo y se puede retirar desde aquí (QA 10-ago-2026 #9).
  Future<void> _corazon(bool dado) async {
    final uid = _persona.autorUid;
    if (uid == null) return;
    await toggleHeart(context, ref, uid, dado);
  }

  /// El menú del "⋯". Antes ese icono **cerraba** la historia, que es lo que
  /// hace la X, y en la ficha de la misma persona sí abría menú: el mismo icono
  /// hacía dos cosas (QA 10-ago-2026 #8). Ahora abre lo que promete y reutiliza
  /// la hoja de moderación de Cerca, con una fila más para la propia historia.
  Future<void> _menu() async {
    final uid = _persona.autorUid;
    if (uid == null) return;
    final t = context.t;
    // El corazón a la PERSONA (anónimo, el mismo de Cerca) vive aquí desde que
    // se quitó de la barra de abajo, donde era indistinguible del me gusta de
    // la historia. Se lee antes de abrir la hoja: dentro de ella el `ref` de
    // esta pantalla ya no manda, y de todas formas la hoja no se rehace sola.
    final dadoCorazon = (ref.read(heartsGivenProvider).value ?? const <String>{}).contains(uid);
    _menuAbierto = true;
    _barra.stop();
    _pausarMusica();
    // La hoja **devuelve** lo elegido y se actúa después de que se cierre. Si se
    // actúa dentro, la segunda hoja (la de moderación) se abre mientras la
    // primera todavía se está yendo y no llega a verse.
    final elegido = await showMSheet<String>(context, (c) {
      Widget fila(IconData icon, String label, VoidCallback onTap, {Color? color}) => GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          height: 60,
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: T.gray100))),
          child: Row(
            children: [
              Icon(icon, size: 20, color: color ?? T.gray700),
              const SizedBox(width: T.s3),
              Expanded(child: Text(label, style: T.body.copyWith(fontSize: 15, color: color ?? T.ink))),
            ],
          ),
        ),
      );

      return Padding(
        padding: T.screenPad,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Primero lo que se le hace a la persona en bueno; después la
            // moderación. Al revés, el menú se leería como una denuncia con un
            // corazón de propina.
            fila(
              dadoCorazon ? Icons.favorite : Icons.favorite_border,
              dadoCorazon
                  ? t.nearbyA11yHeartRemove(_persona.autor)
                  : t.nearbyA11yHeartGive(_persona.autor),
              () => Navigator.of(c).pop('corazon'),
              color: dadoCorazon ? T.pink : null,
            ),
            // El CREDITO de la musica. Va aqui y no en un boton propio para no
            // ensuciar la historia: el sticker ya ensena titulo y artista, y lo
            // que falta —licencia, autor completo y de donde sale— es cosa de
            // quien la busca, no de quien mira la foto. Pero tiene que estar
            // ACCESIBLE DESDE DONDE SUENA: media licencia CC-BY se cumple
            // citando al autor, y citarlo solo en un documento del repositorio
            // no vale de nada.
            if (_diapositivas[_i].tieneMusica)
              fila(
                Icons.music_note_outlined,
                // PROVISIONAL, solo castellano (ver docs/musica-catalogo.md).
                context.t.storyMusicMenuItem(_diapositivas[_i].musicaTitulo ?? ''),
                () => Navigator.of(c).pop('credito'),
              ),
            fila(Icons.flag_outlined, t.storyMenuReport, () => Navigator.of(c).pop('denunciar')),
            // Bloquear y reportar el perfil entero: la misma hoja que el "⋯" de
            // la ficha, para que no haya dos moderaciones distintas.
            fila(Icons.person_outline, t.storyMenuProfileOptions, () => Navigator.of(c).pop('perfil')),
            const SizedBox(height: T.s4),
            GhostButton(t.commonCancel, onTap: () => Navigator.of(c).pop()),
          ],
        ),
      );
    });
    if (!mounted) {
      _menuAbierto = false;
      return;
    }
    if (elegido == 'corazon') {
      await _corazon(dadoCorazon);
    } else if (elegido == 'denunciar') {
      try {
        await ref.read(repoProvider).report(uid, 'story');
        if (mounted) showToast(context, t.toastReportThanks);
      } catch (_) {
        if (mounted) showToast(context, t.toastReportError);
      }
    } else if (elegido == 'credito') {
      await _creditoMusica();
    } else if (elegido == 'perfil') {
      await showBlockReportSheet(context, ref, uid, _persona.autor, _persona.autorMood);
    }
    _menuAbierto = false;
    _reanudar();
    _reanudarMusica();
  }

  /// La hoja del credito de la cancion.
  ///
  /// **Por que existe.** Casi todo el catalogo de moodi es CC-BY, que permite
  /// usar la musica en un producto comercial **a cambio de citar al autor**. El
  /// sticker de la historia ya lleva titulo y artista a la vista, que es lo que
  /// ve quien mira; esto es lo que falta para cerrarlo: el nombre de la
  /// licencia, el texto de credito exacto que pide cada fuente y el enlace a la
  /// ficha original, para que cualquiera pueda comprobar dentro de dos anos que
  /// esa cancion se podia usar.
  ///
  /// Si la pista no es del catalogo (una de las que viajan dentro de la app, o
  /// una de Openverse) no hay ficha que ensenar: se dice el titulo y el autor y
  /// se para ahi, en vez de inventarse una licencia.
  Future<void> _creditoMusica() async {
    final d = _diapositivas[_i];
    if (!d.tieneMusica) return;
    await aseguraCatalogo();
    if (!mounted) return;
    final ficha = fichaPorUrl(d.musicaUrl!);
    _menuAbierto = true;
    _barra.stop();
    _pausarMusica();
    await showMSheet<void>(context, (c) => Padding(
      padding: T.screenPad,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // PROVISIONAL, solo castellano (ver docs/musica-catalogo.md).
          Text(context.t.storyMusicTitle, style: T.title),
          const SizedBox(height: T.s3),
          Text(d.musicaTitulo ?? '', style: T.body.copyWith(fontWeight: FontWeight.w700)),
          if (ficha != null) ...[
            const SizedBox(height: 4),
            Text(ficha.track.artista, style: T.caption),
            const SizedBox(height: T.s3),
            Text(ficha.licenciaNombre, style: T.caption),
            if (ficha.credito.isNotEmpty) ...[
              const SizedBox(height: T.s2),
              SelectableText(ficha.credito, style: T.caption.copyWith(fontSize: 11)),
            ],
            if (ficha.origen.isNotEmpty) ...[
              const SizedBox(height: T.s2),
              SelectableText(ficha.origen, style: T.caption.copyWith(fontSize: 11)),
            ],
          ] else ...[
            const SizedBox(height: T.s3),
            // Sin ficha no se afirma nada sobre la licencia. Es la misma regla
            // que en el resto de la app: mejor callar que afirmar de mas.
            Text('Musica libre. Los datos de la licencia no estan a mano ahora mismo.',
                style: T.caption),
          ],
          const SizedBox(height: T.s4),
          GhostButton(context.t.commonCancel, onTap: () => Navigator.of(c).pop()),
        ],
      ),
    ));
    if (!mounted) return;
    _menuAbierto = false;
    _reanudar();
    _reanudarMusica();
  }

  /// A DÓNDE VA LA RESPUESTA, que ya no es "al chat que hubiera abierto".
  ///
  /// Aquí vivía el mundo de antes: si no había conversación abierta se soltaba
  /// "Para escribirle hace falta un mood aceptado" y se acababa la historia.
  /// Esa frase daba por cerrada una puerta que hoy tiene tres llaves —hay
  /// conversación, le sigo (chat directo), o de verdad está cerrada—, así que
  /// saltaba con gente a la que sí se puede escribir. Y saltaba también
  /// mientras las listas venían de camino, que es el caso peor: **afirmar que
  /// no se puede cuando todavía no se sabe**.
  ///
  /// La decisión entera está en [chatParaResponder] (`nearby.dart`), que es la
  /// misma puerta que usan la fila de Cerca y la ficha. `null` de ahí significa
  /// "no hay conversación en la que dejar esto", y puede venir con aviso (la
  /// puerta cerrada, que sí se dice) o **en silencio** (todavía no se sabe).
  /// Por eso aquí no se dice nada más: lo escrito se queda en el campo tal cual
  /// y se vuelve a pulsar.
  Future<void> _responder() async {
    final texto = _respuesta.text.trim();
    if (texto.isEmpty) return;
    // Sin `autorUid` no hay a quién escribir. Es opcional en
    // `HistoriasDePersona` —hay caminos que abren el visor sin él, ver
    // `abrirVisorHistoria`— y ahí la respuesta no tiene destino: se calla, que
    // es lo mismo que hacía antes al no encontrar conversación.
    final uid = _persona.autorUid;
    if (uid == null) return;
    // EL REPO Y LA LISTA DE CHATS, ANTES DE NINGUNA ESPERA.
    //
    // Porque el visor puede irse en mitad del envío y no es un caso raro: al
    // enviar, el campo suelta el foco, y soltar el foco REANUDA la historia
    // (ver el listener de `_foco`). Si estaba acabándose —que es justo cuando
    // más se responde, al final de lo que acabas de ver—, se pasa a la
    // siguiente o cierra el visor mientras la respuesta va por el aire. Con un
    // `ref.read` después de eso ya no hay de dónde leer.
    final repo = ref.read(repoProvider);
    // El modo con el que se sella el mensaje tiene que ser el de la
    // conversación: las reglas comparan los dos y rechazan el que no cuadra.
    // Se busca por id y no por persona porque la conversación puede acabar de
    // nacer ahí abajo —el camino directo— y entonces todavía no ha llegado a
    // `chatsProvider`; en ese caso vale `fijo`, que es como nace.
    final chats = ref.read(chatsProvider).value ?? const <Chat>[];

    final chatId = await chatParaResponder(context, ref, uid);
    if (chatId == null) return;
    final modo = chats.where((c) => c.id == chatId).firstOrNull?.mode ?? ChatMode.fijo;
    if (mounted) {
      _respuesta.clear();
      FocusScope.of(context).unfocus();
    }
    try {
      // **Se envía aunque el visor ya no esté.** Antes esto colgaba de un
      // `mounted` y ahí se perdía lo escrito sin decir nada: la persona daba a
      // enviar, la historia se acababa sola, y el mensaje no llegaba. Mandar no
      // necesita pantalla; lo único que la necesita es el aviso de después.
      await repo.sendMessage(chatId, texto, mode: modo);
      if (mounted) showToast(context, context.t.toastReplySent);
    } catch (e) {
      debugPrint('no se pudo responder a la historia: $e');
      if (mounted) showToast(context, context.t.toastReplyError);
    }
  }

  /// Da o quita el ME GUSTA de ESTA historia. Es otra cosa que el corazón de
  /// arriba: aquél va a la persona y es anónimo, éste va a la foto y el dueño
  /// ve quién se lo dio (S·MeGusta).
  Future<void> _meGusta(String fotoId, bool dado) async {
    final me = ref.read(meProvider).value;
    try {
      await ref
          .read(repoProvider)
          .setMeGustaHistoria(fotoId, !dado, nombre: me?.name ?? '', photoUrl: me?.photoUrl);
    } catch (e) {
      debugPrint('no se pudo cambiar el me gusta de la historia: $e');
    }
  }

  /// S·Vistas · Deslizar hacia arriba sobre tu PROPIA historia: el panel de
  /// estadísticas (quién la ha visto, quién le ha dado me gusta, y las acciones
  /// de la historia). Sobre la de otra persona el gesto no hace nada — ahí no
  /// hay nada que enseñar y menos aún que pedir.
  Future<void> _verQuienVio() async {
    if (!widget.propia || _diapositivas[_i].id == null) return;
    _menuAbierto = true;
    _barra.stop();
    _pausarMusica();
    // La hoja **devuelve** la acción y se actúa después de cerrarla, por lo
    // mismo que en `_menu`: una segunda hoja (la confirmación de borrado) que
    // se abre mientras la primera se va no llega a verse.
    final accion = await showMSheet<(_AccionPanel, String)>(context, (c) {
      return _PanelEstadisticas(
        diapositivas: _diapositivas,
        inicial: _i,
        // Tocar una miniatura mueve TAMBIÉN la historia de detrás: el panel es
        // el de la que estás viendo, no una pantalla aparte.
        onSaltar: (i) {
          if (!mounted || i == _i) return;
          setState(() => _i = i);
          _barra.value = 0;
          _actualizarMusica();
          _pausarMusica();
        },
      );
    });
    if (!mounted) return;
    if (accion != null) await _accionPanel(accion.$1, accion.$2);
    if (!mounted) return;
    _menuAbierto = false;
    _reanudar();
    _reanudarMusica();
  }

  /// Lo que pide el panel: destacar (diamante) o borrar (papelera). Las dos
  /// trabajan sobre el apunte de verdad — se lee por id y se delega en los
  /// métodos de siempre, que son los que comprueban que la historia es tuya.
  Future<void> _accionPanel(_AccionPanel accion, String fotoId) async {
    final t = context.t;
    final repo = ref.read(repoProvider);
    final foto = await repo.fotoPorId(fotoId);
    if (!mounted || foto == null) return;

    if (accion == _AccionPanel.destacar) {
      final nueva = !foto.destacada;
      try {
        await repo.setDestacada(foto, nueva);
        if (mounted) showToast(context, nueva ? t.toastStoryKept : t.toastStoryWillExpire);
      } catch (e) {
        debugPrint('no se pudo destacar la historia: $e');
        if (mounted) showToast(context, t.toastStoryHighlightError);
      }
      return;
    }

    // Borrar es irreversible: se pregunta antes y con el botón en rojo, igual
    // que en el perfil.
    final seguro = await showMSheet<bool>(context, (c) {
      return Padding(
        padding: T.screenPad,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(c.t.storyStatsDeleteTitle, style: T.title),
            const SizedBox(height: T.s2),
            Text(c.t.storyStatsDeleteBody, style: T.body.copyWith(fontSize: 15, color: T.gray500)),
            const SizedBox(height: T.s5),
            PrimaryButton(c.t.commonDelete, color: T.danger, onTap: () => Navigator.of(c).pop(true)),
            const SizedBox(height: T.s3),
            GhostButton(c.t.commonCancel, onTap: () => Navigator.of(c).pop(false)),
          ],
        ),
      );
    });
    if (!mounted || seguro != true) return;
    try {
      await repo.borrarFoto(foto);
      if (!mounted) return;
      showToast(context, t.toastStoryRemovedForever);
      // La diapositiva que se estaba viendo ya no existe: el visor no puede
      // quedarse enseñándola. Se cierra, que es lo honesto — la cola de la que
      // salió tampoco vale ya.
      Navigator.of(context).maybePop();
    } catch (e) {
      debugPrint('no se pudo borrar la historia: $e');
      if (mounted) showToast(context, t.toastPhotoDeleteError);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Última red, y la que cubre lo que pasa CON EL VISOR YA ABIERTO: que la
    // persona ponga su perfil en privado, o que dejes de seguirla desde otra
    // pestaña, mientras estás mirando sus historias. El servidor deja de
    // servirle las fotos en ese mismo instante; si no se mirara aquí, lo que
    // quedaría es un rectángulo negro sin explicación.
    final autorActual = _persona.autorUid;
    if (!widget.propia &&
        autorActual != null &&
        !ref.watch(puedoVerContenidoDeProvider(autorActual))) {
      // La barra corre sola y al acabarse salta de persona: parada, o el visor
      // se pasearía por la cola con este cartel puesto.
      if (_barra.isAnimating) _barra.stop();
      return _HistoriaPrivada(nombre: _persona.autor);
    }
    // ESC CIERRA.
    //
    // El visor se cierra empujando la historia hacia abajo, y con ratón
    // también: el gesto acepta el ratón (`supportedDevices`, más abajo) y vale
    // por recorrido además de por velocidad, así que arrastrar despacio y
    // soltar con la mano quieta cierra igual — está comprobado con el ratón,
    // no supuesto. Aquí NO va una ✕: ya se quitó a propósito el 14-ago y no
    // vuelve por la puerta de atrás.
    //
    // Lo que sí faltaba es el Esc, que en un teclado es la salida de todo lo
    // que se abre a pantalla completa y no le cambia la cara a nada. Es una
    // salida más, no la sustituta del gesto.
    //
    // Escribiendo NO cierra: con el foco en la barra de respuesta, Esc suelta
    // el campo y deja el visor donde estaba, que es lo que espera cualquiera
    // que esté a mitad de una frase.
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (_foco.hasFocus) {
            _foco.unfocus();
            return;
          }
          Navigator.of(context).maybePop();
        },
      },
      child: Focus(autofocus: true, child: _pantalla(context)),
    );
  }

  Widget _pantalla(BuildContext context) {
    return Scaffold(
      // TRANSPARENTE, y no por capricho: es la otra mitad de la ruta
      // `opaque: false` de `abrirColaHistorias`. Si aqui hubiera color, taparia
      // la pantalla de debajo y el gesto de cerrar volveria a destapar un
      // agujero liso en vez de la app.
      //
      // El negro no desaparece, se muda: ahora vive DENTRO de la tarjeta que se
      // encoge (`_cerrable`), que es donde tiene que estar para que siga
      // haciendo de fondo de la foto sin transparentar la historia mientras la
      // miras.
      backgroundColor: Colors.transparent,
      // La barra de respuesta tiene que subir con el teclado.
      resizeToAvoidBottomInset: true,
      body: GestureDetector(
        // Los gestos verticales viven FUERA del `PageView` (que sólo escucha
        // horizontales), así que el cubo no se los come, y se reparten así:
        //
        //   · abajo  → cerrar el visor, acompañando al dedo
        //   · arriba → el panel de estadísticas, sólo en la tuya
        //   · lados  → cambiar de persona (del `PageView`, con el cubo)
        //   · toque  → cambiar de diapositiva
        //
        // Que no se pisen es cosa del reparto por eje —Flutter ya decide si un
        // arrastre es vertical u horizontal por su dirección dominante— y de
        // los umbrales: un toque tembloroso no llega a los 110 px de cierre ni
        // a los 90 de apertura del panel.
        //
        // **Con ratón también.** El `PageView` de aquí abajo ya lo hereda de
        // `MoodiScrollBehavior` (core/theme.dart), pero un `GestureDetector`
        // NO lee el `ScrollBehavior`: filtra por su propio `supportedDevices`,
        // así que esta lista sigue haciendo falta. Es la tercera vez que un
        // gesto de este visor se da por roto porque el dueño lo prueba con el
        // ratón en el navegador de escritorio.
        supportedDevices: const {
          PointerDeviceKind.touch,
          PointerDeviceKind.mouse,
          PointerDeviceKind.stylus,
          PointerDeviceKind.trackpad,
          PointerDeviceKind.invertedStylus,
          PointerDeviceKind.unknown,
        },
        onVerticalDragUpdate: _arrastreVertical,
        onVerticalDragEnd: _finArrastreVertical,
        onVerticalDragCancel: () {
          _subiendo = 0;
          if (_bajando == 0) return;
          setState(() => _bajando = 0);
          _reanudar();
        },
        child: Listener(
          // Mantener pulsado congela la historia. Ver `_dedoPuesto`.
          onPointerDown: (_) => _dedoPuesto(),
          onPointerUp: (_) => _dedoLevantado(),
          onPointerCancel: (_) => _dedoLevantado(),
          child: _cerrable(_hayCubo
              // El raton arrastra el cubo igual que el dedo sin remiendo local:
              // lo declara `MoodiScrollBehavior` (core/theme.dart) una sola vez
              // en el `MaterialApp` y baja por el arbol hasta aqui.
              ? PageView.builder(
                  // La clave lleva el tamano de la cola porque la cola puede
                  // CRECER en marcha (`_expandirCarpetasDestacados`): sin ella
                  // el `PageView` se quedaria con el controlador que ya tiro.
                  key: ValueKey(_cola.length),
                  controller: _paginas,
                  // Nada de `viewportFraction`: cualquier valor por debajo de 1
                  // deja a la vista un trozo de la pagina de al lado y una
                  // franja de fondo entre ellas, que es lo contrario de un
                  // cubo. Las caras tienen que ocupar la pantalla entera.
                  itemCount: _cola.length,
                  onPageChanged: _alCambiarPagina,
                  itemBuilder: (context, p) => _cubo(p, _paginaPersona(p)),
                )
              : _paginaPersona(_p)),
        ),
      ),
    );
  }

  /// La historia, movida y encogida según lo que lleves arrastrado hacia
  /// abajo. Es lo que hace que el gesto de cerrar se sienta: la historia se
  /// despega y va dejando ver el fondo, en vez de irse de golpe al soltar.
  ///
  /// ── LA GEOMETRÍA TIENE QUE DESTAPAR LA BARRA DE PESTAÑAS ───────────
  ///
  /// Aquí la historia iba pegada al dedo 1:1 y encogía un 12 %, y con eso el
  /// gesto NO cumplía lo que se pedía (*«se ha de ver la pestaña de
  /// detrás»*): bajar mueve la tarjeta HACIA la barra, así que a más
  /// arrastre más la tapaba. Con 12 % de encogido el borde de abajo subía
  /// como mucho medio centenar de píxeles —menos que los 56 de la barra— y
  /// el desplazamiento se los comía enteros. La app de detrás asomaba por
  /// arriba y no por donde importa.
  ///
  /// Ahora manda el encogido y el desplazamiento va de acompañante:
  ///
  ///   · **encoge hasta un 38 %** y con una curva ADELANTADA
  ///     (`1-(1-t)²`), o sea que la mitad del encogido está hecha en el
  ///     primer tercio del recorrido. Es lo que hace que la barra se destape
  ///     pronto y no al final, cuando ya has soltado;
  ///   · **se encoge desde arriba** (`Alignment.topCenter`) y no desde el
  ///     centro: encogiendo por el centro, la mitad de lo que sube el borde
  ///     de abajo se gasta en bajar el de arriba, y hace falta el doble de
  ///     encogido para destapar lo mismo;
  ///   · **baja a media velocidad del dedo**, con un tope: nunca más de lo
  ///     que el encogido ha dejado libre por abajo. Sin ese tope, un arrastre
  ///     largo volvía a tapar la barra —el encogido se planta al llegar al
  ///     final del recorrido y el desplazamiento seguía creciendo—.
  ///
  /// El recorrido de referencia es el 45 % del alto de la pantalla y no una
  /// cifra fija: la misma cuenta tiene que valer en un móvil y en una ventana
  /// de escritorio, que aquí puede ser el doble de alta.
  ///
  /// Con eso, en una pantalla de 800: a los 110 px —justo el umbral de
  /// cerrar— la tarjeta está al 80 %, con el borde de abajo a 697 y la barra
  /// (744–800) despejada entera. La app de detrás se ve por los cuatro
  /// lados, que es de lo que iba el encargo.
  ///
  /// ── EL ENVOLTORIO NO SE PUEDE QUITAR CUANDO NO SE ARRASTRA ──────────
  ///
  /// Aqui habia un `if (_bajando <= 0) return hijo;` que parecia un atajo
  /// inofensivo —sin arrastre, nada que transformar— y era el fallo que el
  /// dueno describia asi: *"mientras arrastras hacia abajo, lo que se ve
  /// encogiendose es la PRIMERA historia, no la que estabas viendo"*.
  ///
  /// El motivo es de arbol de widgets, no de pintura. Con ese `return`, el
  /// hijo del `GestureDetector` cambia de FORMA en cuanto empieza el gesto:
  /// pasa de ser el `PageView` a ser un `Transform` (con el `PageView`
  /// dentro). Flutter no reconcilia eso: en ese hueco habia un `PageView` y
  /// ahora hay un `Transform`, asi que **desmonta el elemento del `PageView` y
  /// crea uno nuevo**. El `PageView` nuevo se engancha al mismo
  /// `PageController`, pero ya sin la posicion de scroll de antes —esa se fue
  /// con el elemento viejo—, y una posicion recien creada arranca donde diga
  /// `initialPage`, que se fijo al abrir el visor (linea 484,
  /// `PageController(initialPage: _p)`).
  ///
  /// Resultado: al primer pixel de arrastre el cubo salta de golpe a la
  /// persona por la que ENTRASTE, y como esa pagina ya no es `_p`,
  /// `_paginaPersona` la pinta como inactiva, o sea **por su primera
  /// diapositiva y con la barra a cero**. Lo que se encoge no es lo que
  /// estabas mirando.
  ///
  /// Medido el 28-ago-2026 parando el arrastre a 200 px sin soltar: abriendo
  /// por Abril (indice 2 de la cola) y estando ya en Hector, durante el gesto
  /// la cabecera decia "Abril · hace 3 h" —su PRIMERA historia—, y la captura
  /// enseñaba su foto a pantalla completa, no una vecina asomando por el
  /// lado. Abriendo por Bruno (indice 0) volvia a Bruno. O sea: vuelve a
  /// `initialPage`, no "a la primera" por casualidad.
  ///
  /// El arreglo es no cambiar nunca la forma del arbol: se devuelve SIEMPRE el
  /// mismo envoltorio y, sin arrastre, con valores neutros —desplazamiento 0,
  /// escala 1 y radio 0—, que se ve exactamente igual que no tenerlo. Cuesta
  /// una capa de recorte de mas cuando no pasa nada; a cambio el `PageView`
  /// conserva su elemento y su posicion durante todo el gesto.
  /// ── EL NEGRO VA AQUI DENTRO, NO EN EL `Scaffold` ────────────────────
  ///
  /// La foto no llena siempre la pantalla (una vertical estrecha deja bandas
  /// arriba y abajo) y detras suyo tiene que haber negro. Ese negro estaba en
  /// el `backgroundColor` del `Scaffold`, y ahi ya no puede estar: el
  /// `Scaffold` es transparente para que se vea la pantalla de debajo.
  ///
  /// Asi que el negro se mete DENTRO del `ClipRRect`, o sea dentro de la
  /// tarjeta que se desplaza y se encoge. Con eso pasan las dos cosas a la vez:
  /// mientras miras la historia el negro sigue tapando todo (la historia NO se
  /// transparenta), y en cuanto empiezas a tirar el negro se va con ella —se
  /// mueve, se encoge y se le redondean las esquinas— destapando la app de
  /// verdad por los bordes.
  ///
  /// Va dentro del recorte y no fuera para que las esquinas redondeadas
  /// recorten tambien el negro: fuera del `ClipRRect` asomaria por las cuatro
  /// esquinas y la tarjeta dejaria de parecer una tarjeta.
  Widget _cerrable(Widget hijo) {
    // El `LayoutBuilder` está SIEMPRE, se arrastre o no, por lo mismo que el
    // resto del envoltorio: la forma del árbol no puede cambiar a mitad del
    // gesto (ver arriba). Sin arrastre sus cuentas dan la identidad
    // —desplazamiento 0, escala 1, radio 0— y no se ve.
    return LayoutBuilder(
      builder: (context, medidas) {
        // En un `Scaffold` a pantalla completa esto es el alto de la pantalla.
        // Si por lo que sea llegara sin acotar, 600 es el mismo tope que ya
        // usaba `_bajando`: nunca se divide por infinito.
        final alto = medidas.maxHeight.isFinite ? medidas.maxHeight : 600.0;

        // Cuánto llevas del gesto, de 0 a 1.
        final t = (_bajando / (alto * 0.45)).clamp(0.0, 1.0);
        // Curva adelantada: el encogido va por delante del dedo para que la
        // app de detrás se destape desde el principio.
        final avance = 1 - (1 - t) * (1 - t);
        final escala = 1 - 0.38 * avance;

        // Lo que el encogido ha dejado libre por abajo, menos la barra de
        // pestañas y un margen: es hasta donde puede bajar la tarjeta sin
        // volver a taparla. Al principio sale negativo —todavía no ha
        // encogido lo bastante— y entonces la tarjeta no baja: primero
        // despeja, luego acompaña.
        final tope = max(0.0, alto * (1 - escala) - (T.hTabBar + 8));
        final bajada = min(_bajando * 0.5, tope);

        return Transform.translate(
          offset: Offset(0, bajada),
          child: Transform.scale(
            scale: escala,
            alignment: Alignment.topCenter,
            child: ClipRRect(
              // El radio va compensado por la escala: el recorte está DENTRO
              // del `Transform`, así que lo que se pinta se encoge con él y
              // sin compensar las esquinas se quedarían en dos tercios de lo
              // pedido justo cuando más tienen que leerse como tarjeta.
              borderRadius: BorderRadius.circular(avance * 28 / escala),
              child: ColoredBox(color: T.ink, child: hijo),
            ),
          ),
        );
      },
    );
  }

  /// El pliegue de cubo. `Matrix4` con perspectiva (`setEntry(3, 2, …)`) y giro
  /// sobre Y; la bisagra es el borde por el que la cara está pegada a la
  /// siguiente: la que se va gira sobre su borde izquierdo, la que entra sobre
  /// el derecho. Con eso las dos parecen dos caras del mismo cubo y no dos
  /// láminas que se cruzan.
  ///
  /// El velo negro que se va oscureciendo con el ángulo es lo que vende el
  /// volumen: una cara girada 60° recibe menos luz, y sin eso el efecto parece
  /// plano por muy bien que gire.
  Widget _cubo(int p, Widget hijo) => AnimatedBuilder(
    animation: _paginas,
    builder: (context, child) {
      // Antes del primer layout el controlador todavía no sabe por dónde va.
      final actual = _paginas.hasClients && _paginas.position.haveDimensions
          ? (_paginas.page ?? _p.toDouble())
          : _p.toDouble();
      final v = (actual - p).clamp(-1.0, 1.0);
      if (v == 0) return child!;
      // **La bisagra es el borde por el que las dos caras se tocan**, y ese
      // borde es siempre el que queda en medio de la pantalla mientras se
      // arrastra:
      //
      //   · la que se VA (v > 0, ya la hemos pasado) se queda a la izquierda,
      //     así que su borde compartido es el DERECHO;
      //   · la que ENTRA (v < 0, viene por la derecha) tiene el compartido en
      //     su borde IZQUIERDO.
      //
      // Estaba justo al revés —cada cara giraba sobre su borde de fuera— y por
      // eso el pliegue salía sucio: las dos caras se separaban y se veía el
      // fondo entre ellas, y como el punto de fuga caía lejos del borde que
      // hacía de eje, la imagen daba un tirón de escala al pasar ("un zoom
      // raro"). Girando cada una sobre el borde que comparten, los dos lados se
      // tocan durante todo el recorrido y no hay hueco ni tirón: es un cubo y
      // no dos láminas cruzándose.
      //
      // **El sentido del giro: se ve el cubo POR FUERA.**
      //
      // Con la bisagra bien puesta pero el ángulo al revés, el pliegue seguía
      // saliendo limpio y aun así se leía mal: parecía que estabas metido
      // DENTRO del cubo girando la cabeza, en vez de hacerlo rodar delante de
      // ti. Es la misma geometría vista desde el otro lado, y de palabra es
      // fácil confundirla; en una captura a medio arrastre se ve enseguida.
      //
      // Lo que tiene que pasar al arrastrar hacia la izquierda (ir a la persona
      // siguiente): la cara actual se aleja plegándose hacia el fondo por su
      // borde derecho, como una puerta que se cierra, y la siguiente entra por
      // la derecha abriéndose hasta quedar de frente.
      final m = Matrix4.identity()
        ..setEntry(3, 2, 0.0012)
        ..rotateY(v * pi / 2);
      return Transform(
        alignment: v > 0 ? Alignment.centerRight : Alignment.centerLeft,
        transform: m,
        child: Stack(
          fit: StackFit.expand,
          children: [
            child!,
            IgnorePointer(
              child: ColoredBox(color: T.ink.withValues(alpha: (v.abs() * 0.7).clamp(0.0, 0.7))),
            ),
          ],
        ),
      );
    },
    child: hijo,
  );

  /// Una cara del cubo: el visor entero de UNA persona de la cola.
  ///
  /// Las páginas que no son la activa se pintan por su primera diapositiva y
  /// con la barra de progreso a cero: son las que asoman durante el giro y
  /// tienen que enseñar por dónde va a empezar la siguiente, no una foto suya
  /// al azar.
  Widget _paginaPersona(int p) {
    final persona = _cola[p];
    final activa = p == _p;
    final i = activa ? _i : 0;
    final d = persona.diapositivas[i.clamp(0, persona.diapositivas.length - 1)];
    // El mood CON EL QUE SE PUBLICÓ, cara incluida. Ver `moodDeHistoria`.
    final suyo = moodDeHistoria(
      historia: d.mood,
      historiaPropio: d.moodPropio,
      autor: persona.autorMood,
      autorPropio: persona.autorMoodPropio,
    );
    final mood = suyo.mood;
    final propio = suyo.propio;
    return Stack(
        fit: StackFit.expand,
        children: [
          // Vídeo o foto.
          //
          // En una foto, `d.imagen` ES la historia entera (ya viene aplanada
          // con el texto y los stickers dentro).
          //
          // En un vídeo, `d.imagen` es la **capa de adornos** que puso el
          // editor: transparente donde se ve el vídeo. Por eso se pinta encima
          // y no en su lugar — es lo que hace que el texto y los stickers se
          // queden quietos en su sitio mientras el vídeo corre por debajo. Ver
          // `editor_historia.dart` (`_aplanar`).
          if (d.esVideo)
            AnimatedBuilder(
              animation: _barra,
              builder: (_, _) => VideoHistoria(
                url: d.videoUrl!,
                portada: d.imagen,
                // Manda la música que eligió el autor: las dos cosas sonando a
                // la vez no es una mezcla, es ruido.
                // `mudo` y no `tieneMusica`: además de la canción, ahora se
                // puede silenciar el vídeo a mano en el editor. Esto era lo que
                // hacía que la ÚNICA forma de callar un vídeo fuese ponerle
                // música encima.
                silenciado: d.mudo,
                // El vídeo se para exactamente cuando se para la historia:
                // dedo mantenido, menú abierto, respondiendo por el teclado.
                // La barra ya sabe todo eso, así que se sigue a la barra.
                enPausa: !_barra.isAnimating,
                onDuracion: (v) {
                  if (_duracionVideo[d.videoUrl] == v) return;
                  _duracionVideo[d.videoUrl!] = v;
                  // Ya se sabe lo que dura: si es esta la que se está viendo,
                  // se recoloca la barra sin dar un salto — se conserva lo que
                  // ya llevaba recorrido.
                  if (!mounted || !activa) return;
                  final llevaba = _barra.value;
                  _barra.duration = _duracionDe(d);
                  if (_barra.isAnimating) _barra.forward(from: llevaba);
                },
              ),
            )
          else
            _Foto(
              imagen: d.imagen,
              // Sólo la cara activa manda sobre la barra: la que está girando
              // por detrás no tiene que arrancar ni parar nada.
              onLista: activa ? _fotoHaLlegado : null,
              onFallo: activa ? _fotoHaFallado : null,
            ),
          // Los adornos del vídeo, encima y sin comerse los toques.
          if (d.esVideo)
            IgnorePointer(child: Image(image: d.imagen, fit: BoxFit.cover)),

          // Toques: mitad derecha avanza, mitad izquierda retrocede. Van debajo
          // de los controles para no comerse sus pulsaciones. Sólo en la cara
          // activa: tocar la que está girando no debe hacer nada.
          if (activa)
            Row(
              children: [
                Expanded(
                  child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: _anterior),
                ),
                Expanded(
                  child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: _siguiente),
                ),
              ],
            ),

          // Degradados: sin ellos el texto blanco desaparece sobre una foto clara.
          const IgnorePointer(
            child: Align(
              alignment: Alignment.topCenter,
              child: SizedBox(
                height: 220,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x9E000000), Color(0x00000000)],
                    ),
                  ),
                  child: SizedBox.expand(),
                ),
              ),
            ),
          ),
          const IgnorePointer(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: SizedBox(
                height: 220,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [Color(0xB8000000), Color(0x00000000)],
                    ),
                  ),
                  child: SizedBox.expand(),
                ),
              ),
            ),
          ),

          SafeArea(
            child: Column(
              children: [
                _progreso(persona, i, activa),
                _cabecera(mood, propio, persona, d),
                const Spacer(),
                // A LA IZQUIERDA, no centrado. Esta `Column` centra a sus
                // hijos —es lo que quiere para las barritas y la cabecera—, y
                // como la frase y el pie sólo ocupan lo que miden, quedaban
                // flotando en mitad de la pantalla, cada uno con un margen
                // distinto según lo largo que fuera su texto. Ocupando el
                // ancho entero, el `CrossAxisAlignment.start` de dentro manda:
                // la pastilla del mood, la música y la frase arrancan todas en
                // el mismo margen lateral de la app.
                if (d.frase != null)
                  SizedBox(
                    width: double.infinity,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(T.s4, 0, T.s4, 14),
                      child: Text(d.frase!, style: T.body.copyWith(color: T.white)),
                    ),
                  ),
                SizedBox(width: double.infinity, child: _pie(mood, propio, d, persona)),
              ],
            ),
          ),
        ],
    );
  }

  /// La tira de arriba: UNA barrita por cada historia de esta persona, con
  /// hueco entre ellas. El hueco no es adorno: es lo único que dice de un
  /// vistazo cuántas historias tiene alguien y por cuál vas. Pegadas, cuatro
  /// historias se leen como una sola barra larga.
  ///
  /// Se pinta a mano —carril y relleno, dos cajas— y no con
  /// `LinearProgressIndicator`. El de Material trae su propia idea de los
  /// bordes, del hueco del carril y, desde Material 3, hasta un punto al final;
  /// a 3 px de alto eso se comía la separación que aquí es justo lo que hay que
  /// ver. Pintándolo se sabe exactamente qué sale.
  ///
  /// Tres estados que tienen que distinguirse solos:
  ///   · ya vista  → llena del todo
  ///   · actual    → llenándose con la animación de `_barra`
  ///   · pendiente → sólo el carril translúcido
  Widget _progreso(HistoriasDePersona persona, int i, bool activa) {
    final n = persona.diapositivas.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(T.s4, 10, T.s4, 0),
      child: SizedBox(
        height: 3,
        child: Row(
          children: [
            for (var j = 0; j < n; j++) ...[
              // El hueco es FIJO, no proporcional. Con quince historias las
              // barritas se estrechan —eso es inevitable y está bien—, pero si
              // el hueco encogiera con ellas volverían a leerse pegadas justo
              // cuando más falta hace poder contarlas.
              if (j > 0) const SizedBox(width: 4),
              Expanded(
                child: ClipRRect(
                  // Extremos redondeados en cada barrita, no en el conjunto:
                  // con la tira entera redondeada sólo se redondean la primera
                  // y la última y las de en medio salen cuadradas.
                  borderRadius: BorderRadius.circular(2),
                  child: AnimatedBuilder(
                    animation: _barra,
                    builder: (_, _) {
                      final v = !activa
                          ? 0.0
                          : j < i
                          ? 1.0
                          : j > i
                          ? 0.0
                          : _barra.value.clamp(0.0, 1.0);
                      return Stack(
                        fit: StackFit.expand,
                        children: [
                          // El carril. Va sobre el degradado oscuro de la
                          // cabecera, así que el blanco al 35 % se lee y el
                          // hueco entre barritas se ve oscuro.
                          ColoredBox(color: T.white.withValues(alpha: 0.35)),
                          if (v > 0)
                            FractionallySizedBox(
                              alignment: Alignment.centerLeft,
                              widthFactor: v,
                              child: const ColoredBox(color: T.white),
                            ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Historias de las que YA me he quitado en esta sesión.
  ///
  /// El espejo de la foto lo actualiza el servidor y llega por su cuenta, pero
  /// tarda lo que tarde el disparador (~1 s) y la cola del visor puede venir de
  /// una consulta ya hecha. Quitarse tiene que sentirse INSTANTÁNEO: se apaga
  /// aquí en el acto y el servidor confirma detrás. Para los demás desaparece
  /// en cuanto el disparador corre — eso no depende de esto.
  final Set<String> _etiquetasQuitadas = {};

  /// **QUITARME de esta historia.** Un toque y fuera: sin confirmación, sin
  /// preguntar por qué y **sin avisar al autor** (lo garantiza
  /// `onEtiquetaBorrada`, que no manda nada a nadie).
  ///
  /// Es la salida de emergencia de toda la función —el dueño decidió que no
  /// hubiera aprobación previa, así que quitarse es lo único que le queda a
  /// quien no quería salir—, y por eso no lleva ni un paso más de los
  /// imprescindibles. Una hoja de "¿seguro?" aquí sería poner una puerta con
  /// llave en la salida de incendios.
  Future<void> _quitarmeDe(String fotoId) async {
    setState(() => _etiquetasQuitadas.add(fotoId));
    try {
      await ref.read(repoProvider).quitarmeDeEtiqueta(fotoId);
      if (mounted) showToast(context, context.t.storyTagRemovedMe);
    } catch (e) {
      debugPrint('no se pudo quitar la etiqueta de $fotoId: $e');
      // Si falló de verdad, vuelve a salir: mentirle a alguien diciéndole que
      // ya no aparece cuando sí aparece es peor que el error.
      if (mounted) setState(() => _etiquetasQuitadas.remove(fotoId));
    }
  }

  /// La ficha de una persona ETIQUETADA (no la del autor: para eso está
  /// `_verFicha`).
  ///
  /// Va por `PersonDetailScreen` como todo lo demás, y con la misma limitación
  /// honesta: si esa persona no está en la lista de Cerca no hay ficha que
  /// abrir. Tocar el nombre entonces no hace nada, que es mejor que abrir una
  /// ficha a medias. Y no revela nada nuevo: `users` ya se lee con `get` desde
  /// cualquier sesión, así que la etiqueta **no amplía la audiencia de nada**.
  Future<void> _verFichaDe(String uid) async {
    final cerca = ref.read(nearbyProvider).value ?? const <NearbyUser>[];
    final p = cerca.where((x) => x.uid == uid).firstOrNull;
    if (p == null) return;
    _menuAbierto = true;
    _barra.stop();
    _pausarMusica();
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => PersonDetailScreen(person: p)),
    );
    if (!mounted) return;
    _menuAbierto = false;
    _reanudar();
    _reanudarMusica();
  }

  /// Abre la ficha de quien firma la historia.
  ///
  /// La ficha se pide por `NearbyUser`, y el visor sólo lleva el uid y cuatro
  /// datos sueltos del autor; se busca en la lista de Cerca, que es de donde
  /// salió la cola. Si esa persona ya no está cerca no hay ficha que abrir
  /// —sus datos son justo los que ya no tenemos— y entonces no se hace nada,
  /// antes que abrir una ficha a medias.
  Future<void> _verFicha() async {
    final uid = _persona.autorUid;
    if (uid == null) return;
    final cerca = ref.read(nearbyProvider).value ?? const <NearbyUser>[];
    final p = cerca.where((x) => x.uid == uid).firstOrNull;
    if (p == null) return;
    // La historia se para mientras se mira la ficha: si sigue corriendo, se
    // acaba por debajo y al volver ya no estás donde lo dejaste.
    _menuAbierto = true;
    _barra.stop();
    _pausarMusica();
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => PersonDetailScreen(person: p)),
    );
    if (!mounted) return;
    _menuAbierto = false;
    _reanudar();
    _reanudarMusica();
  }

  Widget _cabecera(Mood? mood, MoodPropio? propio, HistoriasDePersona persona, DiapositivaHistoria d) {
    final trozos = [if (d.creada != null) haceTexto(context.t, d.creada!), if (persona.distancia != null) persona.distancia!];
    return SizedBox(
      height: T.hHeader,
      child: Row(
        children: [
          const SizedBox(width: T.s4),
          // Avatar y nombre abren la FICHA de esa persona. Van juntos dentro
          // del mismo tocable porque son lo mismo: "quién es esto". El toque no
          // se confunde con el de avanzar diapositiva porque la cabecera se
          // pinta ENCIMA de las dos mitades tocables (ver `_paginaPersona`), y
          // en una zona que ya no avanzaba nada.
          // El avatar con su emoji pegado abajo a la derecha: el aro sigue
          // dando el color del mood y la cara dice CUÁL es, incluido el
          // compuesto por piezas. A 15 px el emoji compuesto es vectorial y
          // sigue leyéndose; el círculo oscuro de debajo es lo que lo despega
          // de la foto.
          _AbreFicha(
            onTap: _verFicha,
            etiqueta: context.t.storyOpenProfile(persona.autor),
            child: SizedBox(
            width: 44,
            height: 44,
            child: Stack(
              children: [
                MAvatar(persona.autor, mood: mood, size: 38, ringWidth: 2, photoUrl: persona.autorFoto),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    width: 20,
                    height: 20,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: T.white,
                      shape: BoxShape.circle,
                      border: Border.all(color: mood?.solid ?? T.pink, width: 1.5),
                    ),
                    child: emojiDePersona(propio: propio, mood: mood, size: 11),
                  ),
                ),
              ],
            ),
          ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _AbreFicha(
              onTap: _verFicha,
              etiqueta: context.t.storyOpenProfile(persona.autor),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    persona.autor,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.label.copyWith(color: T.white),
                  ),
                  if (trozos.isNotEmpty)
                    Text(
                      trozos.join(' · '),
                      style: T.overline.copyWith(
                        fontWeight: FontWeight.w500,
                        letterSpacing: 0,
                        color: T.white.withValues(alpha: 0.75),
                      ),
                    ),
                ],
              ),
            ),
          ),
          // El ♪ del CRÉDITO. Va aquí, en la barra de arriba, y no sólo dentro
          // del menú del "⋯" como estaba: ese menú es el de moderación de la
          // persona y **sólo se pinta sobre la historia de otro**, así que
          // desde la tuya propia no había manera de llegar al crédito. Y el
          // crédito tiene que poder consultarse **desde donde la música
          // suena**, sea de quien sea la historia: es lo que cierra la
          // condición de CC-BY, que es la licencia de casi todo el catálogo.
          //
          // Sólo aparece si esta diapositiva lleva música, para no poner un
          // botón que no hace nada en las que no la llevan.
          if (_diapositivas[_i].tieneMusica)
            Semantics(
              button: true,
              label: context.t.storyMusicTitle,
              child: IconAction(Icons.music_note, color: T.white, onTap: _creditoMusica),
            ),
          // El "⋯" sólo tiene sentido sobre la historia de otra persona: en la
          // tuya no hay a quién denunciar ni bloquear.
          if (!widget.propia && persona.autorUid != null)
            Semantics(
              button: true,
              label: context.t.storyA11yMenu,
              child: IconAction(Icons.more_vert, color: T.white, onTap: _menu),
            ),
          // **Aquí NO va una ✕**, y ya ha vuelto una vez. El visor se cierra
          // **empujando la historia hacia abajo**, con el gesto siguiendo al
          // dedo (`_arrastreVertical` / `_finArrastreVertical` en `build`), y
          // ese es el cierre: es el de las apps de referencia y el que devuelve
          // a donde estabas sin apuntar a un botón pequeño en una esquina, a
          // pantalla completa y con el pulgar.
          //
          // El argumento con el que volvió —"con ratón nadie arrastra hacia
          // abajo"— ya está atendido donde toca y no hace falta un botón para
          // taparlo: el `GestureDetector` declara `supportedDevices` con el
          // ratón dentro, y el cierre vale **por recorrido** (110 px) además de
          // por velocidad, así que arrastrar despacio y soltar con la mano
          // quieta cierra igual. Si alguna vez deja de funcionar, lo que hay
          // que arreglar es el gesto, no ponerle una equis al lado.
          const SizedBox(width: T.s2),
        ],
      ),
    );
  }

  /// El pie del visor: la pastilla del mood y, debajo, la música.
  ///
  /// Las dos **a la izquierda y alineadas entre sí**, al margen lateral de
  /// siempre (`T.s4`). Van pegadas al borde izquierdo y no centradas porque es
  /// una firma de la historia, no un titular: centrado, y con el ancho
  /// cambiando según lo que midan el nombre del mood y el de la canción, cada
  /// línea empezaba en un sitio distinto. Quien lo estira a todo lo ancho para
  /// que este `start` valga es el `SizedBox` de quien llama.
  Widget _pie(Mood? mood, MoodPropio? propio, DiapositivaHistoria d, HistoriasDePersona persona) => Padding(
    padding: const EdgeInsets.fromLTRB(T.s4, 0, T.s4, 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── QUIÉN SALE ETIQUETADO ─────────────────────────────────────
        // Encima de la pastilla del mood porque es lo que MÁS puede necesitar
        // alguien que abre esta historia: si sales tú, la salida está aquí y
        // no escondida detrás de un menú.
        if (d.id != null && d.etiquetas.isNotEmpty && !_etiquetasQuitadas.contains(d.id))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _TiraEtiquetas(
              fotoId: d.id!,
              uids: d.etiquetas,
              onFicha: _verFichaDe,
              onQuitarme: () => _quitarmeDe(d.id!),
            ),
          ),
        if (mood != null)
          Container(
            height: T.hChipSmall,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(color: mood.solid.withValues(alpha: 0.9), borderRadius: T.brFull),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // El emoji en vez del icono de línea: el mood propio se ve tal
                // y como su dueño lo compuso, y el de la app tiene cara.
                //
                // 17 y no 13: la pastilla mide `T.hChipSmall` (32) y cabe de
                // sobra, y por debajo de 17 el confeti de Fiesta y la copa del
                // After se quedan en mancha de color —encima aquí van sobre la
                // foto, que es donde peor se ve—. Es el mismo número que la
                // pastilla de `MoodChipSmall`, que es la misma pastilla.
                emojiDePersona(propio: propio, mood: mood, size: 17),
                const SizedBox(width: 6),
                Text(
                  propio?.texto.isNotEmpty == true
                      ? propio!.texto
                      : mood.etiqueta(context.t),
                  style: T.caption.copyWith(fontWeight: FontWeight.w600, color: T.white),
                ),
              ],
            ),
          ),
        if (d.tieneMusica) ...[
          if (mood != null) const SizedBox(height: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.music_note, size: 14, color: T.white),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  d.musicaTitulo ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.caption.copyWith(color: T.white.withValues(alpha: 0.85)),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 14),
        // Aquí iba "Tu historia · quedan 22 h  ^ Visto por". Se ha quitado
        // entera: el panel de estadísticas se abre deslizando hacia arriba, y
        // un rótulo que anuncia un gesto ocupa sitio para decir lo que el
        // gesto ya hace. Lo de "quedan 22 h" tampoco pinta ahí — todas las
        // historias duran lo mismo y el dato está en el panel.
        if (!widget.propia)
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Container(
                  height: 48,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  decoration: BoxDecoration(
                    borderRadius: T.brFull,
                    border: Border.all(color: T.white.withValues(alpha: 0.55), width: 1.5),
                  ),
                  child: TextField(
                    controller: _respuesta,
                    focusNode: _foco,
                    textAlignVertical: TextAlignVertical.center,
                    style: T.body.copyWith(fontSize: 15, color: T.white),
                    cursorColor: T.white,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _responder(),
                    // Mientras escribes la historia no puede seguir corriendo.
                    // Reanudar es cosa del `FocusNode` (ver `initState`).
                    onTap: () => _barra.stop(),
                    decoration: InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      hintText: context.t.storyReplyHint(persona.autor),
                      hintStyle: T.body.copyWith(fontSize: 15, color: T.white.withValues(alpha: 0.8)),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              // UN solo corazón, y es el de ESTA historia: lleva remite (su
              // dueño ve quién se lo dio) y alimenta el panel de estadísticas.
              //
              // Antes había dos seguidos —éste y el de la persona, que es
              // anónimo y va a su ficha—, con el mismo icono, el mismo tamaño y
              // el mismo sitio. Sobre el papel eran dos cosas distintas; en la
              // pantalla eran el mismo botón pintado dos veces, y no había
              // forma de adivinar cuál hacía qué. El de la persona no se ha
              // perdido: se ha mudado al menú del "⋯", donde va con su nombre
              // escrito ("Dar un corazón a Ana") y ya no compite con éste.
              if (d.id != null) _meGustaBoton(d.id!),
            ],
          ),
      ],
    ),
  );

  /// El ME GUSTA de la historia (S·MeGusta). Se pinta relleno en rosa cuando ya
  /// se lo has dado, con el mismo idioma que el resto de corazones de la app,
  /// pero sobre un círculo translúcido para que no se confunda con el de la
  /// persona, que va a su lado.
  Widget _meGustaBoton(String fotoId) {
    return StreamBuilder<bool>(
      // El flujo se pide aquí y no se guarda en un campo: `build` sólo se
      // rehace al cambiar de diapositiva, que es justo cuando hace falta otro,
      // y el de Firestore contesta al momento desde su caché. Guardarlo en un
      // mapa obligaba a convertirlo en `broadcast`, y ahí volver a una historia
      // ya vista dejaba el corazón vacío hasta el siguiente cambio.
      stream: ref.read(repoProvider).watchMeGustaMio(fotoId),
      builder: (c, snap) {
        final dado = snap.data ?? false;
        return Semantics(
          button: true,
          label: dado ? c.t.storyLikeRemove : c.t.storyLikeGive,
          child: GestureDetector(
            onTap: () => _meGusta(fotoId, dado),
            child: Container(
              width: 48,
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: T.white.withValues(alpha: dado ? 0.28 : 0.16),
                shape: BoxShape.circle,
              ),
              child: Icon(
                dado ? Icons.favorite : Icons.favorite_border,
                size: 21,
                color: dado ? T.pink : T.white,
              ),
            ),
          ),
        );
      },
    );
  }

}

/// La foto de una historia, **diciendo siempre en qué punto está**.
///
/// Tres estados y ninguno mudo:
///
///   · cargando → un indicador, para que se vea que hay algo en camino
///   · cargada  → la foto, y avisa para que la barra empiece a contar
///   · rota     → se dice con palabras, y la barra se queda quieta
///
/// Antes era un `Image` a secas. Cuando la foto no llegaba —una url caducada,
/// el permiso del almacenamiento vencido, la red caída— lo que quedaba era un
/// rectángulo negro sin una palabra, con la barra corriendo por encima como si
/// se estuviera viendo algo, y a los cinco segundos la historia pasaba. No
/// había forma de distinguir "esto está roto" de "espera un momento".
///
/// El aviso va sobre fondo oscuro y centrado, no en un `SnackBar`: el visor
/// ocupa la pantalla entera y un aviso que se va solo en tres segundos, en una
/// historia que dura cinco, no lo lee nadie.
class _Foto extends StatelessWidget {
  const _Foto({required this.imagen, this.onLista, this.onFallo});

  final ImageProvider imagen;
  final VoidCallback? onLista;
  final VoidCallback? onFallo;

  /// Avisar DESPUÉS del fotograma.
  ///
  /// `frameBuilder` y `errorBuilder` se llaman en mitad del `build`, y desde
  /// ahí no se puede tocar el estado de nadie: Flutter revienta con el clásico
  /// "setState() called during build". Se aplaza al final del fotograma, que
  /// es un latido más tarde y no se nota.
  void _avisar(VoidCallback? f) {
    if (f == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => f());
  }

  @override
  Widget build(BuildContext context) => Image(
    image: imagen,
    fit: BoxFit.cover,
    width: double.infinity,
    height: double.infinity,
    frameBuilder: (context, child, frame, deSopeton) {
      // `deSopeton` = ya estaba en memoria y se pintó sin esperar; `frame`
      // deja de ser nulo en cuanto hay algo dibujado. Cualquiera de las dos
      // cosas significa que ya hay foto.
      if (frame != null || deSopeton) {
        _avisar(onLista);
        return child;
      }
      return const _EsperandoFoto();
    },
    errorBuilder: (context, error, pila) {
      _avisar(onFallo);
      return _FotoRota(context.t.viewerLoadError);
    },
  );
}

/// Mientras la foto viene. Sobre el mismo negro del visor, para que no dé un
/// fogonazo blanco antes de la foto.
class _EsperandoFoto extends StatelessWidget {
  const _EsperandoFoto();

  @override
  Widget build(BuildContext context) => const ColoredBox(
    color: T.ink,
    child: Center(
      child: SizedBox(
        width: 28,
        height: 28,
        child: CircularProgressIndicator(strokeWidth: 2.5, color: T.white),
      ),
    ),
  );
}

/// Cuando la foto no va a llegar. Con palabras, no con un icono a secas: "no se
/// pudo cargar la foto" lo entiende todo el mundo y un triángulo amarillo no.
class _FotoRota extends StatelessWidget {
  const _FotoRota(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: T.ink,
    child: Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: T.s6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.image_not_supported_outlined, size: 34, color: T.white.withValues(alpha: 0.7)),
            const SizedBox(height: T.s3),
            Text(
              texto,
              textAlign: TextAlign.center,
              style: T.label.copyWith(color: T.white.withValues(alpha: 0.9)),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Lo que el panel de estadísticas puede pedirle al visor. El panel no las hace
/// él: se cierra devolviendo la acción y el id de la historia, y actúa el visor
/// (ver `_accionPanel`), que es quien puede cerrarse o seguir.
enum _AccionPanel { destacar, borrar }

/// S·MeGusta · El panel de estadísticas de TU historia: se abre deslizando
/// hacia arriba y lleva, de arriba abajo, las miniaturas de tus historias para
/// saltar entre ellas, las acciones, y quién la ha visto y quién le ha dado me
/// gusta.
///
/// Es un widget aparte y con estado propio porque dentro se cambia de historia
/// sin cerrarlo: el `sel` es suyo. `onSaltar` avisa al visor para que la foto de
/// detrás cambie a la vez — si no, el panel enseñaría las estadísticas de una
/// historia distinta de la que se está viendo.
class _PanelEstadisticas extends ConsumerStatefulWidget {
  const _PanelEstadisticas({required this.diapositivas, required this.inicial, required this.onSaltar});

  final List<DiapositivaHistoria> diapositivas;
  final int inicial;
  final ValueChanged<int> onSaltar;

  @override
  ConsumerState<_PanelEstadisticas> createState() => _PanelEstadisticasState();
}

class _PanelEstadisticasState extends ConsumerState<_PanelEstadisticas> {
  late int _sel = widget.inicial.clamp(0, widget.diapositivas.length - 1);

  /// Para que el icono de las personas lleve a la lista de vistas aunque se
  /// esté mirando la de me gusta, más abajo.
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Cuántas de TUS historias vivas ha visto cada persona.
  ///
  /// Se cuenta una sola vez al abrir el panel, recorriendo las vistas de todas
  /// las diapositivas que el visor ya tiene en la mano. No se guarda un
  /// contador acumulado en el perfil a propósito: habría que escribirlo en
  /// cada vista (una escritura más por cada historia que alguien abre) y se
  /// desincroniza en cuanto una escritura falla. Esto no escribe nada y dice
  /// la verdad de las últimas 24 h, que es lo que dura una historia.
  Map<String, int> _vecesQueMeVe = const {};

  @override
  void initState() {
    super.initState();
    _contarVistas();
  }

  Future<void> _contarVistas() async {
    final repo = ref.read(repoProvider);
    final cuenta = <String, int>{};
    for (final d in widget.diapositivas) {
      final id = d.id;
      if (id == null) continue;
      try {
        final vistas = await repo.watchVistasDe(id).first;
        for (final v in vistas) {
          cuenta[v.uid] = (cuenta[v.uid] ?? 0) + 1;
        }
      } catch (_) {
        // Una historia que no se deja leer no puede dejar sin orden a las
        // demás: se cuenta lo que se pueda.
      }
    }
    if (!mounted) return;
    setState(() => _vecesQueMeVe = cuenta);
  }

  String? get _id => widget.diapositivas[_sel].id;

  void _elegir(int i) {
    if (i == _sel) return;
    setState(() => _sel = i);
    widget.onSaltar(i);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final id = _id;
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.72,
      child: Padding(
        padding: T.screenPad,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _miniaturas(),
            const SizedBox(height: T.s2),
            _filaAjustes(t),
            _filaAcciones(t, id),
            const Divider(height: T.s4, color: T.gray100),
            Expanded(
              child: id == null
                  ? Center(child: Text(t.storyViewersEmpty, style: T.caption, textAlign: TextAlign.center))
                  : _lista(id),
            ),
          ],
        ),
      ),
    );
  }

  /// La tira de miniaturas de TUS historias, para saltar de una a otra sin
  /// cerrar el panel. La que se está mirando lleva marco.
  /// La tira de miniaturas de arriba: una por historia.
  ///
  /// **Con una sola historia no se pinta nada.** Antes salía la tira igual y,
  /// como el `ListView` se reparte el ancho, quedaban un recuadro con foto y
  /// tres marcos vacíos al lado: parecía que faltaban tres historias por
  /// cargar. Una tira de un solo elemento no sirve para navegar entre nada,
  /// así que no hay tira.
  Widget _miniaturas() {
    if (widget.diapositivas.length < 2) return const SizedBox.shrink();
    return SizedBox(
      height: 62,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      itemCount: widget.diapositivas.length,
      separatorBuilder: (_, _) => const SizedBox(width: T.s2),
      itemBuilder: (_, i) {
          final elegida = i == _sel;
          return GestureDetector(
            onTap: () => _elegir(i),
            child: Container(
              width: 44,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(T.rSm),
                border: Border.all(color: elegida ? T.ink : T.gray100, width: elegida ? 2 : 1),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(T.rSm),
                child: Opacity(
                  opacity: elegida ? 1 : 0.55,
                  child: Image(image: widget.diapositivas[i].imagen, fit: BoxFit.cover),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _filaAjustes(AppLocalizations t) => Row(
    children: [
      Semantics(
        button: true,
        label: t.storyStatsSettings,
        // Los ajustes de la historia todavía no tienen pantalla propia: el
        // icono está donde va a estar y avisa de que llega, en vez de mentir
        // con un menú vacío.
        child: IconAction(Icons.settings_outlined, onTap: () => showToast(context, t.storyStatsSoon)),
      ),
      // Aquí había una segunda ✕ y sobraba: **la hoja ya trae la suya**
      // (`showMSheet`, en `core/widgets.dart`, pinta el asa de arrastre y una
      // equis a su derecha), así que se veían dos cruces casi pegadas y
      // haciendo lo mismo. El panel se cierra por las tres salidas de
      // cualquier hoja: esa equis, arrastrar el asa hacia abajo y tocar fuera.
    ],
  );

  Widget _filaAcciones(AppLocalizations t, String? id) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
    children: [
      // Aquí había un icono de personas que subía la lista del todo, para
      // llegar a "visto por" estando en "me gusta". Se ha ido con el orden que
      // lo justificaba: ahora los me gusta son lo PRIMERO de la lista, así que
      // ese botón llevaba a la cabecera de la otra sección — un atajo que ya
      // no atajaba nada.
      // Diamante: guardar la historia en el perfil (destacadas), que es la
      // lógica que ya existe (`setDestacada`). La papelera, borrarla.
      Semantics(
        button: true,
        label: t.storyHighlight,
        child: IconAction(
          Icons.diamond_outlined,
          onTap: id == null ? null : () => Navigator.of(context).pop((_AccionPanel.destacar, id)),
        ),
      ),
      Semantics(
        button: true,
        label: t.commonDelete,
        child: IconAction(
          Icons.delete_outline,
          color: T.danger,
          onTap: id == null ? null : () => Navigator.of(context).pop((_AccionPanel.borrar, id)),
        ),
      ),
    ],
  );

  /// La cabecera de una sección, con **cuántos** hay al lado.
  ///
  /// La cifra va aquí y no en cada fila, y es un número a secas y no una frase:
  /// así no estrena ninguna clave de traducción —un número se lee igual en los
  /// cinco idiomas— y no hace falta el rodeo de un plural por idioma para decir
  /// algo que la propia lista ya está enseñando.
  ///
  /// En "visto por" la cifra son **todas** las vistas, incluidas las de quien
  /// además le dio me gusta y por eso sale arriba en vez de abajo (ver
  /// [_lista]). Si contara sólo las filas de debajo, el panel diría que tu
  /// historia la han visto menos personas de las que la han visto.
  Widget _titulo(IconData icon, String texto, int cuantos) => Padding(
    padding: const EdgeInsets.only(bottom: T.s2),
    child: Row(
      children: [
        Icon(icon, size: 18, color: T.gray700),
        const SizedBox(width: T.s2),
        Text(texto, style: T.heading),
        if (cuantos > 0) ...[
          const SizedBox(width: 6),
          Text('$cuantos', style: T.tabular(T.caption)),
        ],
      ],
    ),
  );

  /// Una fila: **la cara y el nombre, y nada más**.
  ///
  /// Sin aro. El aro significa "tiene historia y al tocarlo se abre"
  /// (`MAvatar.conHistoria`), y aquí ni se sabe si la tiene ni el toque llevaría
  /// a ninguna parte: sería una promesa falsa. `MAvatar` a secas no lo pinta.
  ///
  /// Y sin corazón pegado al avatar, sin la hora, sin "⋯" y sin la flecha de
  /// reenviar, que es lo que llevaba antes. El corazón sobra porque ahora quien
  /// lo dio está en su propia sección, arriba; los otros tres eran adorno o
  /// llevaban a un aviso de "esto todavía no está".
  Widget _fila(String nombre, String? photoUrl) => Padding(
    padding: const EdgeInsets.only(bottom: T.s2),
    child: Row(
      children: [
        MAvatar(nombre, size: 40, photoUrl: urlFoto(photoUrl)),
        const SizedBox(width: T.s3),
        Expanded(child: Text(nombre, style: T.label, maxLines: 1, overflow: TextOverflow.ellipsis)),
      ],
    ),
  );

  /// Lo que se enseña mientras una lista no ha llegado.
  ///
  /// **Nunca un cargador eterno.** Antes esto era un `CircularProgressIndicator`
  /// a secas mientras el `Stream` estuviera en `waiting`, y si el escucha de
  /// Firestore no llegaba a emitir —permiso denegado que no se propaga, canal
  /// cortado, falta de índice— la rueda se quedaba girando para siempre y no
  /// había forma de saber si es que no había nadie o es que estaba roto. Ahora:
  ///
  ///   · error         → se dice que ha fallado
  ///   · nada en 8 s   → se deja de girar y se dice que no ha llegado
  ///   · lista vacía   → "todavía nadie"
  ///
  /// Un cargador que no termina es un fallo por sí mismo, aunque el dato de
  /// debajo esté bien.
  Widget _cargando(AsyncSnapshot<Object?> snap, String vacio, AppLocalizations t) {
    if (snap.hasError) {
      return _aviso(Icons.error_outline, t.storyStatsError);
    }
    if (snap.connectionState == ConnectionState.waiting) {
      return _EsperaConTope(vacio: () => _aviso(Icons.cloud_off, t.storyStatsNoAnswer));
    }
    return Text(vacio, style: T.caption);
  }

  Widget _aviso(IconData icono, String texto) => Row(
    children: [
      Icon(icono, size: 16, color: T.gray500),
      const SizedBox(width: 6),
      Expanded(child: Text(texto, style: T.caption)),
    ],
  );

  /// **UNA LISTA SIMPLE: los me gusta arriba, el visto por abajo.**
  ///
  /// Es lo que pidió el dueño con estas palabras —"este formato no me gusta
  /// nada, ha de ser una simple lista con los me gusta arriba y visto por
  /// abajo"—, y sustituye a las dos listas de antes, que iban al revés y
  /// llevaban encima corazones pegados al avatar, la hora de cada visita, un
  /// "⋯" y una flecha de reenviar.
  ///
  /// QUIEN LO VIO **Y ADEMÁS** LE DIO ME GUSTA SALE UNA SOLA VEZ, arriba. Es lo
  /// normal —para darle me gusta hay que haberla visto—, así que dejarle en las
  /// dos listas sería enseñar a casi todo el mundo por duplicado y volver a
  /// hacer del panel lo que se acaba de quitar. La cuenta de "visto por" sí las
  /// incluye a todas (ver [_titulo]): sale arriba, pero cuenta abajo.
  ///
  /// LAS DOS LISTAS SE PIDEN JUNTAS porque una depende de la otra: sin saber
  /// quién dio me gusta no se puede quitar a esa gente de las vistas.
  ///
  /// AGUANTA MUCHAS FILAS. Va por `SliverList.builder`, así que sólo se
  /// construyen las filas que caben en pantalla —antes eran dos `Column` con
  /// todo dentro, construido de golpe— y **ninguna fila lee nada**: el nombre y
  /// la foto vienen ya en el propio apunte de la vista o del me gusta, así que
  /// una lista de doscientas personas son las mismas dos consultas que una de
  /// dos.
  Widget _lista(String id) => StreamBuilder<List<MeGustaHistoria>>(
    stream: ref.read(repoProvider).watchMeGustaDe(id),
    builder: (cg, sg) {
      final gustos = sg.data ?? const <MeGustaHistoria>[];
      final dieronMeGusta = {for (final g in gustos) g.uid};
      return StreamBuilder<List<VistaHistoria>>(
        stream: ref.read(repoProvider).watchVistasDe(id),
        builder: (cv, sv) {
          final t = cv.t;
          final todasLasVistas = sv.data ?? const <VistaHistoria>[];
          // Abajo, sólo quien la vio y NO le dio me gusta.
          final vistas = todasLasVistas.where((v) => !dieronMeGusta.contains(v.uid)).toList();
          // El resto, por **quién ve más tus historias**, que es el orden que
          // pidió el dueño en su día. Sale de `_vecesQueMeVe`, que cuenta
          // apariciones en las vistas de tus historias vivas —las que el visor
          // ya lleva en la mano— y no de un contador acumulado en el perfil:
          // no hay que escribir nada en cada vista ni mantener un número que se
          // desincroniza. A cambio sólo mira las últimas 24 h, que es
          // justamente lo que dura una historia.
          vistas.sort((a, b) => (_vecesQueMeVe[b.uid] ?? 0).compareTo(_vecesQueMeVe[a.uid] ?? 0));
          return CustomScrollView(
            controller: _scroll,
            slivers: [
              SliverToBoxAdapter(child: _titulo(Icons.favorite_border, t.storyLikesTitle, gustos.length)),
              if (gustos.isEmpty)
                SliverToBoxAdapter(child: _cargando(sg, t.storyLikesEmpty, t))
              else
                SliverList.builder(
                  itemCount: gustos.length,
                  itemBuilder: (_, i) => _fila(gustos[i].nombre, gustos[i].photoUrl),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: T.s5)),
              SliverToBoxAdapter(
                child: _titulo(Icons.visibility_outlined, t.storyViewersTitle, todasLasVistas.length),
              ),
              // El "todavía no la ha visto nadie" sólo cuando de verdad no la
              // ha visto NADIE. Si la han visto y resulta que todos le dieron
              // me gusta, aquí abajo no queda ninguna fila —están todos
              // arriba—, y escribir ahí que no la ha visto nadie sería mentir
              // con la cifra de la cabecera al lado diciendo lo contrario.
              if (todasLasVistas.isEmpty)
                SliverToBoxAdapter(child: _cargando(sv, t.storyViewersEmpty, t))
              else
                SliverList.builder(
                  itemCount: vistas.length,
                  itemBuilder: (_, i) => _fila(vistas[i].nombre, vistas[i].photoUrl),
                ),
            ],
          );
        },
      );
    },
  );
}

/// Lo que se ve si se llega a las historias de un perfil privado al que no
/// sigues. No debería llegarse —`abrirColaHistorias` no deja entrar y las tiras
/// ni siquiera piden sus fotos—, pero el permiso puede caerse **estando ya
/// dentro**, y entonces esto es lo que evita la pantalla negra.
///
/// Dice quién es y por qué no se ve, que es la mitad del asunto: el nombre y la
/// foto de un perfil privado son públicos a propósito, y lo único que falta es
/// seguirle. No lleva botón de seguir: seguir se hace en su ficha, con el
/// contexto delante, no a oscuras y a bocajarro.
class _HistoriaPrivada extends StatelessWidget {
  const _HistoriaPrivada({required this.nombre});

  final String nombre;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: T.ink,
        body: SafeArea(
          child: Stack(
            children: [
              Align(
                alignment: Alignment.topLeft,
                child: Padding(
                  padding: const EdgeInsets.all(T.s2),
                  child: Semantics(
                    button: true,
                    label: context.t.commonClose,
                    child: IconButton(
                      icon: const Icon(Icons.close, color: T.white),
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                  ),
                ),
              ),
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: T.s8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.lock_outline, color: T.white, size: 44),
                      const SizedBox(height: T.s4),
                      Text(
                        nombre,
                        textAlign: TextAlign.center,
                        style: T.title.copyWith(color: T.white),
                      ),
                      const SizedBox(height: T.s2),
                      Text(
                        context.t.profilePrivateLocked,
                        textAlign: TextAlign.center,
                        style: T.body.copyWith(color: T.gray200),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
}


/// Envoltorio de "esto abre la ficha".
///
/// Existe para no repetir tres veces el mismo `GestureDetector` con su
/// `Semantics` en la cabecera del visor, y sobre todo para que el toque sea
/// **opaco**: sin eso, un toque en el hueco entre el nombre y el borde se
/// colaba hasta la mitad tocable de debajo y avanzaba la historia en vez de
/// abrir la ficha.
class _AbreFicha extends StatelessWidget {
  const _AbreFicha({required this.child, required this.onTap, required this.etiqueta});

  final Widget child;
  final VoidCallback onTap;
  final String etiqueta;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: etiqueta,
    child: GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: child,
    ),
  );
}

/// Un cargador **con fecha de caducidad**.
///
/// Gira mientras se espera, y pasados 8 segundos se rinde y enseña [vacio].
/// Existe porque un `Stream` de Firestore puede no emitir nunca —permiso
/// denegado que no se propaga como error, canal cortado, índice que falta— y
/// entonces la rueda giraba para siempre: el panel de estadísticas se quedaba
/// dando vueltas y no había manera de distinguir "no te ha visto nadie" de
/// "esto está roto". Un cargador que no termina es un fallo por sí mismo.
class _EsperaConTope extends StatefulWidget {
  const _EsperaConTope({required this.vacio});

  /// Lo que se enseña cuando se acaba la paciencia.
  final Widget Function() vacio;

  @override
  State<_EsperaConTope> createState() => _EsperaConTopeState();
}

class _EsperaConTopeState extends State<_EsperaConTope> {
  static const _paciencia = Duration(seconds: 8);
  bool _harto = false;
  Timer? _reloj;

  @override
  void initState() {
    super.initState();
    _reloj = Timer(_paciencia, () {
      if (mounted) setState(() => _harto = true);
    });
  }

  @override
  void dispose() {
    _reloj?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _harto
      ? widget.vacio()
      : const Padding(
          padding: EdgeInsets.symmetric(vertical: T.s4),
          child: Center(child: CircularProgressIndicator()),
        );
}


/// La tira de «con Marta» del pie del visor, y el botón de quitarse.
///
/// Dos piezas, y la segunda es la que importa:
///
///  · **los nombres**, tocables, que llevan a la ficha. Se resuelven por uid
///    con `fichaDeProvider` (que cachea) y NO se guardan copiados en la foto:
///    un nombre copiado se queda viejo en cuanto esa persona se lo cambia.
///    Mientras la ficha no ha llegado no se pinta nada — un uid crudo no le
///    dice nada a nadie, y un hueco de medio segundo es mejor que un galimatías.
///  · **QUITARME**, que sólo lo ve quien está etiquetado y va AQUÍ, al lado de
///    su propio nombre, no detrás de un menú. Sin aprobación previa, la
///    etiqueta ya está publicada cuando te enteras: la única compensación
///    honesta es que quitarla cueste un toque y se encuentre sin buscarla.
class _TiraEtiquetas extends ConsumerWidget {
  const _TiraEtiquetas({
    required this.fotoId,
    required this.uids,
    required this.onFicha,
    required this.onQuitarme,
  });

  final String fotoId;
  final List<String> uids;
  final void Function(String uid) onFicha;
  final VoidCallback onQuitarme;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final yo = ref.watch(meProvider).value?.uid;
    final salgoYo = yo != null && uids.contains(yo);

    // El primero que tenga ficha resuelta es el que da nombre a la tira; el
    // resto se cuentan. Si sales tú, el nombre que se enseña es EL TUYO: es la
    // información que más te importa de esta historia.
    final orden = salgoYo ? [yo, ...uids.where((u) => u != yo)] : uids;
    String? nombre;
    for (final u in orden) {
      final f = ref.watch(fichaDeProvider(u)).value;
      if (f != null && f.name.isNotEmpty) { nombre = f.name; break; }
    }
    if (nombre == null) return const SizedBox.shrink();

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          button: true,
          label: nombre,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onFicha(orden.first),
            child: Container(
              height: T.hChipSmall,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: const Color(0x59000000),
                borderRadius: T.brFull,
                border: Border.all(color: T.white.withValues(alpha: 0.35)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.person_outline, size: 15, color: T.white),
                  const SizedBox(width: 6),
                  Text(
                    // «con Marta» o «con Marta y 2 más»: dos claves y no una
                    // frase pegada a trozos, porque la "y" no se coloca igual
                    // en los cinco idiomas.
                    uids.length <= 1
                        ? context.t.storyTagWithOne(nombre)
                        : context.t.storyTagWithMore(nombre, uids.length - 1),
                    style: T.caption.copyWith(color: T.white, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (salgoYo) ...[
          const SizedBox(width: 8),
          Semantics(
            button: true,
            label: context.t.storyTagRemoveMe,
            child: GestureDetector(
              key: const Key('quitarme-etiqueta'),
              behavior: HitTestBehavior.opaque,
              onTap: onQuitarme,
              child: Container(
                height: T.hChipSmall,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(color: T.white, borderRadius: T.brFull),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.close, size: 15, color: T.ink),
                    const SizedBox(width: 6),
                    Text(
                      context.t.storyTagRemoveMe,
                      style: T.caption.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

/// Reproductor de los vídeos de moodi (historias y, cuando toque, mensajes).
///
/// **Vive aquí y no dentro del visor a propósito.** El chat necesita
/// exactamente este mismo reproductor para las notas de vídeo, y dos copias del
/// mismo `VideoPlayerController` con dos ciclos de vida distintos es la clase
/// de duplicado que acaba arreglándose sólo en una de las dos. Quien lo
/// necesite, que importe este fichero.
///
/// Lo que hace, y por qué así:
///
///  · **La portada mientras carga.** Un vídeo de red tarda en abrirse. Sin
///    nada debajo, la historia empieza con un rectángulo negro y parece rota;
///    con la portada —que es un fotograma del propio vídeo y viaja siempre en
///    `Foto.url`— el cambio no se nota.
///  · **En bucle**, como cualquier visor de historias: la diapositiva dura lo
///    que dura, y si el vídeo es más corto que el turno, se repite en vez de
///    quedarse congelado en el último fotograma.
///  · **Sin sonido cuando hay música.** Una historia puede llevar canción de
///    fondo Y ser vídeo. Las dos cosas sonando a la vez no es una mezcla, es
///    ruido; manda la música que el autor eligió a propósito y el vídeo va
///    callado. Lo decide quien lo usa, con [silenciado].
///  · **Se puede parar desde fuera** ([enPausa]): el visor ya pausa la historia
///    al mantener el dedo, al abrir un menú o al escribir una respuesta, y el
///    vídeo tiene que enterarse.
class VideoHistoria extends StatefulWidget {
  const VideoHistoria({
    super.key,
    required this.url,
    this.portada,
    this.silenciado = false,
    this.enPausa = false,
    this.onDuracion,
  });

  /// El mp4. Sale de `Foto.videoUrl`.
  final String url;

  /// El fotograma de portada (`Foto.url`), lo que se ve mientras el vídeo abre.
  ///
  /// Puede faltar: un vídeo **recién grabado** no tiene portada todavía (nadie
  /// ha sacado un fotograma), y ahí lo honrado es negro y no una imagen que no
  /// existe. En una historia ya publicada siempre la hay.
  final ImageProvider? portada;

  /// Sin sonido. Se pone cuando la historia lleva música de fondo.
  final bool silenciado;

  /// Parado por el visor (dedo mantenido, menú abierto, teclado…).
  final bool enPausa;

  /// La duración REAL en cuanto se sabe. El visor la usa para que la
  /// diapositiva dure lo que el vídeo y no los 5 s de una foto: el apunte de
  /// Firestore trae `videoDuracion`, pero puede venir a 0 en los vídeos
  /// subidos antes de que existiera el campo, y entonces esto es lo único
  /// que lo sabe.
  final ValueChanged<Duration>? onDuracion;

  @override
  State<VideoHistoria> createState() => _VideoHistoriaState();
}

class _VideoHistoriaState extends State<VideoHistoria> {
  VideoPlayerController? _c;
  bool _listo = false;

  @override
  void initState() {
    super.initState();
    _abrir();
  }

  Future<void> _abrir() async {
    final c = VideoPlayerController.networkUrl(Uri.parse(widget.url));
    _c = c;
    try {
      await c.initialize();
      if (!mounted) {
        await c.dispose();
        return;
      }
      await c.setLooping(true);
      await c.setVolume(widget.silenciado ? 0 : 1);
      if (!widget.enPausa) await c.play();
      setState(() => _listo = true);
      widget.onDuracion?.call(c.value.duration);
    } catch (e) {
      // Un vídeo que no abre no puede dejar la historia en negro: se queda la
      // portada, que es un fotograma suyo y se parece bastante a la verdad.
      debugPrint('no se pudo abrir el vídeo de la historia: $e');
    }
  }

  @override
  void didUpdateWidget(VideoHistoria viejo) {
    super.didUpdateWidget(viejo);
    final c = _c;
    if (c == null || !_listo) return;
    if (widget.url != viejo.url) {
      // Otra diapositiva: el reproductor de la anterior no sirve.
      _listo = false;
      c.dispose();
      _abrir();
      return;
    }
    if (widget.silenciado != viejo.silenciado) c.setVolume(widget.silenciado ? 0 : 1);
    if (widget.enPausa != viejo.enPausa) {
      widget.enPausa ? c.pause() : c.play();
    }
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    // `cover` y no `contain`: una historia ocupa la pantalla entera, y las
    // bandas negras a los lados de un vídeo grabado en horizontal se leen como
    // un fallo. Es el mismo encuadre que ya tienen las fotos.
    if (!_listo || c == null) {
      final portada = widget.portada;
      if (portada == null) return const ColoredBox(color: Color(0xFF000000));
      return Image(image: portada, fit: BoxFit.cover);
    }
    return FittedBox(
      fit: BoxFit.cover,
      clipBehavior: Clip.hardEdge,
      child: SizedBox(
        width: c.value.size.width,
        height: c.value.size.height,
        child: VideoPlayer(c),
      ),
    );
  }
}

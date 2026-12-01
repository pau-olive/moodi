part of 'chat.dart';

/// NOTAS DE VOZ del chat: grabarlas, mandarlas y escucharlas.
///
/// Es un `part` de `chat.dart` por lo mismo que `chat_foto.dart`: comparte la
/// paleta del hilo y las piezas de la burbuja, y son detalles de esta pantalla
/// y de ninguna otra.
///
/// ── De dónde sale y a dónde va ────────────────────────────────────────────
///
///  · **Grabar** con `record`. Es el único paquete que graba igual en web (por
///    `MediaRecorder`, el mismo que ya usa la cámara para el vídeo) y en
///    Android, así que no hay una implementación por plataforma que mantener.
///  · **Guardar** por el mismo camino que una foto del chat: `Fotos.subir` por
///    REST a Storage, carpeta `users/{uid}/audio/`, y el mensaje después. Ni
///    bucket nuevo ni ruta inventada — las reglas de `storage.rules` para esa
///    carpeta son las mismas que las de `chat/`.
///  · **Escuchar** con `audioplayers`, que ya estaba en el proyecto para la
///    música de las historias. Meter un segundo paquete de audio habría sido
///    cargar dos reproductores en la misma app.
///
/// ── Lo que NO se ha hecho, y por qué ──────────────────────────────────────
///
/// La onda que se ve en la burbuja **no es el sonido real**: es un dibujo
/// estable derivado del id del mensaje. Sacar la onda de verdad exige
/// descodificar el audio entero en el cliente —bajarse todas las notas de una
/// conversación sólo por abrirla— y no cambia en nada lo que se puede hacer con
/// ella. Lo que sí es real es todo lo demás: la posición, la duración, y que se
/// pueda arrastrar para saltar. Mientras grabas, en cambio, las barras SÍ son
/// el nivel del micro (`onAmplitudeChanged`): ahí sí importa ver que entra voz.

/// Tope de la grabación. Dos minutos es lo que dura una nota de voz que alguien
/// escucha entera; más que eso es una llamada, y para eso está el teléfono de la
/// cabecera. Al llegar se corta y se manda lo grabado, que es menos malo que
/// perderlo.
const kNotaVozMax = Duration(minutes: 2);

/// Por debajo de esto no se manda nada: es un toque, no una nota. Sin este
/// mínimo, cada vez que alguien tocara el micro por error saldría una nota de
/// 0 segundos en el hilo.
const _kNotaVozMin = Duration(milliseconds: 700);

/// Cuánto hay que arrastrar hacia la izquierda para cancelar.
const _kCancelarPx = 70.0;

String _mmss(Duration d) {
  final s = d.inSeconds;
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

/// Qué nota de voz está sonando ahora mismo, por id de mensaje.
///
/// Es un único sitio para toda la app y no un estado por burbuja a propósito:
/// arrancar una nota tiene que PARAR la anterior, y para eso alguien tiene que
/// saber cuál era. Cada burbuja escucha esto y se pausa sola en cuanto el id
/// deja de ser el suyo; así no hay dos voces a la vez ni hace falta que las
/// burbujas se conozcan entre ellas.
final ValueNotifier<String?> _vozSonando = ValueNotifier<String?>(null);

/// Lo que devuelve el grabador cuando sueltas: los bytes, su tipo y cuánto
/// duró. Va junto porque las tres cosas se necesitan a la vez para mandar.
class _VozGrabada {
  const _VozGrabada(this.bytes, this.contentType, this.ms);

  final Uint8List bytes;
  final String contentType;
  final int ms;
}

/// El grabador en sí. No pinta nada: es la máquina.
///
/// En web `record` devuelve una URL `blob:` y en móvil una ruta de fichero.
/// `XFile` (el de `image_picker`, que ya está en el proyecto) sabe leer las dos
/// sin que aquí haya que preguntar en qué plataforma estamos ni importar
/// `dart:io`, que en web ni siquiera compila.
class _Grabadora {
  final _rec = AudioRecorder();

  /// El navegador da webm/opus y Android AAC en contenedor MP4. Se declara aquí
  /// el par entero (codificador + `contentType`) para que no puedan separarse:
  /// subir un webm diciendo que es mp4 lo tumba la regla de Storage.
  AudioEncoder get _encoder => kIsWeb ? AudioEncoder.opus : AudioEncoder.aacLc;
  String get contentType => kIsWeb ? 'audio/webm' : 'audio/mp4';

  Future<bool> tienePermiso() => _rec.hasPermission();

  Stream<Amplitude> get nivel => _rec.onAmplitudeChanged(const Duration(milliseconds: 160));

  Future<void> empezar() async {
    // La ruta la ignora la web (el resultado es un blob) y en móvil tiene que
    // existir el directorio; `record` resuelve el temporal con una ruta
    // relativa, que es lo que documenta el paquete.
    await _rec.start(
      RecordConfig(encoder: _encoder, numChannels: 1, bitRate: 64000),
      path: 'moodi-voz-${DateTime.now().microsecondsSinceEpoch}',
    );
  }

  Future<_VozGrabada?> parar(Duration duracion) async {
    final ruta = await _rec.stop();
    if (ruta == null || ruta.isEmpty) return null;
    final bytes = await XFile(ruta).readAsBytes();
    if (bytes.isEmpty) return null;
    return _VozGrabada(bytes, contentType, duracion.inMilliseconds);
  }

  Future<void> cancelar() async {
    try {
      await _rec.cancel();
    } catch (_) {
      // Cancelar es "tira eso a la basura": si el grabador ya estaba parado no
      // hay nada que hacer y desde luego no hay nada que contarle a nadie.
    }
  }

  Future<void> soltar() async => _rec.dispose();
}

/// La barra que sustituye al compositor mientras grabas.
///
/// Va ENCIMA de la fila normal, no en su lugar: el dedo que la disparó sigue
/// apoyado en el micro de abajo, y si esa fila se desmontara a mitad del gesto
/// el `onLongPressEnd` no llegaría nunca — soltarías y la grabación seguiría.
/// Por eso también es `IgnorePointer`: se ve, pero el toque lo sigue recibiendo
/// el micro de debajo.
class _BarraGrabando extends StatelessWidget {
  const _BarraGrabando({
    required this.tiempo,
    required this.niveles,
    required this.cancelando,
    required this.paleta,
    this.onCancelar,
  });

  final Duration tiempo;

  /// Los últimos niveles del micro, de 0 a 1. El más nuevo es el último.
  final List<double> niveles;
  final bool cancelando;
  final _Paleta paleta;

  /// Tirar la nota. Sólo lo lleva la barra cuando se graba SIN el dedo puesto:
  /// sujetando, la barra no recibe toques (ver el `IgnorePointer` del
  /// compositor) y ahí lo que cancela es arrastrar a la izquierda.
  final VoidCallback? onCancelar;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final restante = kNotaVozMax - tiempo;
    // Los últimos 10 s el contador se pone rojo: el corte no puede pillar por
    // sorpresa a nadie.
    final apurando = restante.inSeconds <= 10;
    return Container(
      height: 48,
      padding: const EdgeInsets.only(left: 14, right: 14),
      decoration: BoxDecoration(
        color: paleta.campo,
        borderRadius: T.brFull,
        border: Border.all(color: cancelando ? T.danger : T.pink, width: 1.5),
      ),
      child: Row(
        children: [
          // Manos libres: papelera de verdad, pulsable y con etiqueta.
          // Sujetando: el punto rojo de "estás grabando", que ahí la salida es
          // soltar o arrastrar.
          if (onCancelar != null && !cancelando)
            Semantics(
              button: true,
              label: t.chatVoiceCancel,
              child: GestureDetector(
                onTap: onCancelar,
                behavior: HitTestBehavior.opaque,
                child: const SizedBox(
                  width: 26,
                  height: 40,
                  child: Icon(Icons.delete_outline, size: 20, color: T.danger),
                ),
              ),
            )
          else
            Icon(
              cancelando ? Icons.delete_outline : Icons.fiber_manual_record,
              size: cancelando ? 20 : 12,
              color: cancelando ? T.danger : T.pink,
            ),
          const SizedBox(width: 8),
          SizedBox(
            width: 38,
            child: Text(
              _mmss(tiempo),
              style: T.label.copyWith(
                fontSize: 14,
                color: cancelando ? T.danger : (apurando ? T.danger : paleta.texto),
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: cancelando
                ? Text(
                    t.chatVoiceCancelRelease,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.caption.copyWith(fontSize: 12, color: T.danger),
                  )
                // `ClipRect`: las barras son de ancho fijo y una `Row` no
                // recorta, así que cuando entraban más de las que caben se
                // pintaban ENCIMA del "desliza para cancelar" de al lado.
                // Recortando, lo que sobra se va por la izquierda como en
                // cualquier medidor que avanza.
                : ClipRect(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: _Nivel(niveles: niveles, color: T.pink),
                    ),
                  ),
          ),
          const SizedBox(width: 8),
          if (!cancelando)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // El texto dice la salida QUE HAY: con el dedo puesto, deslizar
                // cancela; con las manos libres, la flecha envía. Decir la que
                // no toca es lo mismo que no decir nada.
                if (onCancelar == null) ...[
                  Icon(Icons.chevron_left, size: 16, color: paleta.tenue),
                  const SizedBox(width: 2),
                ],
                Flexible(
                  child: Text(
                    onCancelar == null ? t.chatVoiceSlideCancel : t.chatVoiceTapToSend,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.overline.copyWith(letterSpacing: 0, fontWeight: FontWeight.w500, color: paleta.tenue),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Las barritas del nivel del micro. Éstas SÍ son el sonido real: salen de
/// `onAmplitudeChanged`, así que si no entra voz se quedan planas y se ve.
class _Nivel extends StatelessWidget {
  const _Nivel({required this.niveles, required this.color});

  final List<double> niveles;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.start,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        for (final n in niveles)
          Padding(
            padding: const EdgeInsets.only(right: 2),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              width: 3,
              height: 4 + n * 22,
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
            ),
          ),
      ],
    );
  }
}

// ── En el hilo ────────────────────────────────────────────────────────────

/// Burbuja de una NOTA DE VOZ: play/pausa, onda arrastrable y duración.
class _BurbujaVoz extends StatefulWidget {
  const _BurbujaVoz({required this.message, required this.mine, required this.paleta});

  final Message message;
  final bool mine;
  final _Paleta paleta;

  @override
  State<_BurbujaVoz> createState() => _BurbujaVozState();
}

class _BurbujaVozState extends State<_BurbujaVoz> {
  final _player = AudioPlayer();
  StreamSubscription<Duration>? _subPos;
  StreamSubscription<void>? _subFin;

  Duration _pos = Duration.zero;
  bool _sonando = false;
  bool _cargando = false;

  /// Duración de referencia: la que vino en el mensaje. Se prefiere a la que
  /// diga el reproductor porque está disponible antes de descargar nada; si el
  /// fichero acaba diciendo otra cosa, manda el fichero.
  Duration get _dur => _duracionReal ?? Duration(milliseconds: widget.message.audioMs);
  Duration? _duracionReal;

  @override
  void initState() {
    super.initState();
    _subPos = _player.onPositionChanged.listen((p) {
      if (mounted) setState(() => _pos = p);
    });
    _subFin = _player.onPlayerComplete.listen((_) async {
      await _player.seek(Duration.zero);
      if (!mounted) return;
      setState(() {
        _pos = Duration.zero;
        _sonando = false;
      });
      if (_vozSonando.value == widget.message.id) _vozSonando.value = null;
    });
    // Si empieza a sonar OTRA nota, ésta se calla. Ver `_vozSonando`.
    _vozSonando.addListener(_miraSiLeTocaCallarse);
  }

  void _miraSiLeTocaCallarse() {
    if (_vozSonando.value != widget.message.id && _sonando) {
      _player.pause();
      if (mounted) setState(() => _sonando = false);
    }
  }

  @override
  void dispose() {
    // Salir del chat tiene que dejar de sonar: el `dispose` de la burbuja llega
    // al cerrar la pantalla, así que basta con soltar aquí el reproductor.
    _vozSonando.removeListener(_miraSiLeTocaCallarse);
    if (_vozSonando.value == widget.message.id) _vozSonando.value = null;
    _subPos?.cancel();
    _subFin?.cancel();
    _player.dispose();
    super.dispose();
  }

  Future<void> _play() async {
    if (_sonando) {
      await _player.pause();
      if (mounted) setState(() => _sonando = false);
      if (_vozSonando.value == widget.message.id) _vozSonando.value = null;
      return;
    }
    setState(() => _cargando = true);
    try {
      _vozSonando.value = widget.message.id;
      await _player.play(UrlSource(widget.message.audioUrl!));
      final d = await _player.getDuration();
      if (!mounted) return;
      setState(() {
        _sonando = true;
        if (d != null && d > Duration.zero) _duracionReal = d;
      });
    } catch (_) {
      if (mounted) showToast(context, context.t.chatVoicePlayError);
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  Future<void> _saltar(double fraccion) async {
    final d = _dur;
    if (d <= Duration.zero) return;
    final destino = Duration(milliseconds: (d.inMilliseconds * fraccion.clamp(0.0, 1.0)).round());
    await _player.seek(destino);
    if (mounted) setState(() => _pos = destino);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final p = widget.paleta;
    final fondo = widget.mine ? T.pink : p.burbujaOtro;
    final tinta = widget.mine ? T.white : p.textoOtro;
    final d = _dur;
    final avance = d.inMilliseconds == 0 ? 0.0 : (_pos.inMilliseconds / d.inMilliseconds).clamp(0.0, 1.0);
    // Mientras suena se enseña lo que lleva; parada, lo que dura. Es lo que
    // hace el resto de apps y lo que espera cualquiera.
    final tiempo = _sonando || _pos > Duration.zero ? _pos : d;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: widget.mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.76),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: fondo,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(20),
                  topRight: const Radius.circular(20),
                  bottomLeft: Radius.circular(widget.mine ? 20 : 6),
                  bottomRight: Radius.circular(widget.mine ? 6 : 20),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Semantics(
                    button: true,
                    label: _sonando ? t.chatVoicePause : t.chatVoicePlay,
                    child: GestureDetector(
                      onTap: _cargando ? null : _play,
                      behavior: HitTestBehavior.opaque,
                      child: SizedBox(
                        width: 34,
                        height: 34,
                        child: _cargando
                            ? Padding(
                                padding: const EdgeInsets.all(7),
                                child: CircularProgressIndicator(strokeWidth: 2.2, color: tinta),
                              )
                            : Icon(_sonando ? Icons.pause : Icons.play_arrow, size: 26, color: tinta),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  SizedBox(
                    width: 118,
                    height: 30,
                    child: _OndaVoz(
                      semilla: widget.message.id,
                      avance: avance,
                      color: tinta,
                      onSaltar: _saltar,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _mmss(tiempo),
                    style: T.caption.copyWith(
                      fontSize: 12,
                      color: tinta,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 3),
          _PieBurbuja(message: widget.message, mine: widget.mine, paleta: p),
        ],
      ),
    );
  }
}

/// La onda de la burbuja. Ver la nota de arriba: el DIBUJO es estable pero no
/// es el sonido; lo que sí es real es el avance y el poder arrastrar.
class _OndaVoz extends StatelessWidget {
  const _OndaVoz({required this.semilla, required this.avance, required this.color, required this.onSaltar});

  final String semilla;
  final double avance;
  final Color color;
  final ValueChanged<double> onSaltar;

  static const _barras = 26;

  /// Alturas derivadas del id del mensaje: la misma nota dibuja siempre la
  /// misma onda, en este móvil y en el del otro, sin guardar nada.
  List<double> get _alturas {
    var h = 0;
    for (final c in semilla.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return List<double>.generate(_barras, (i) {
      h = (h * 1103515245 + 12345) & 0x7fffffff;
      return 0.28 + (h % 1000) / 1000 * 0.72;
    });
  }

  @override
  Widget build(BuildContext context) {
    final alturas = _alturas;
    return LayoutBuilder(
      builder: (context, c) {
        void salta(Offset local) => onSaltar((local.dx / c.maxWidth).clamp(0.0, 1.0));
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => salta(d.localPosition),
          onHorizontalDragUpdate: (d) => salta(d.localPosition),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              for (var i = 0; i < _barras; i++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 0.8),
                    child: Container(
                      height: 4 + alturas[i] * 22,
                      decoration: BoxDecoration(
                        // Lo ya escuchado va opaco y lo que queda, tenue: el
                        // avance se ve sin leer el reloj.
                        color: color.withValues(alpha: i / _barras <= avance ? 1 : 0.38),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

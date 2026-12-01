part of 'chat.dart';

/// EDITOR de lo que se va a enviar por el chat: la foto a sangre, la columna de
/// herramientas a la derecha y, abajo, el interruptor de "ver de nuevo" y el
/// botón de enviar con la cara de quien lo va a recibir.
///
/// Sustituye a la hoja de "¿normal o de ver una vez?" que había antes. No es
/// sólo un cambio de sitio: aquella hoja preguntaba y ya está, y aquí se puede
/// **escribir encima, poner pegatinas y pintar** antes de mandar, que es lo que
/// se espera de una foto de un chat desde hace diez años.
///
/// ── Cómo se hornea lo que dibujas ────────────────────────────────────────
///
/// Todo lo que se añade son widgets encima de la foto, dentro de un
/// `RepaintBoundary`. Al enviar, ese trozo de pantalla se convierte en imagen
/// (`toImage`) y lo que viaja es esa imagen: no hay un formato propio de moodi
/// con capas que sólo esta app sepa leer, ni hace falta que el que recibe tenga
/// nada. Lo que se ve es lo que se manda.
///
/// **Si no has tocado nada, no se hornea**: se manda el fichero original tal
/// cual. Rehornear una foto que no ha cambiado sólo serviría para recomprimirla
/// peor y para convertir un JPEG de 300 KB en un PNG de tres megas.
///
/// ── Lo que NO hace, y por qué ────────────────────────────────────────────
///
/// **Vídeo**: la foto se hornea porque es un fotograma; un vídeo habría que
/// recodificarlo entero con los dibujos quemados, y para eso hace falta un
/// codificador (ffmpeg) que ni está en el navegador ni se va a meter por esto.
/// Así que con un vídeo el editor se abre igual —se ve, se elige "ver de
/// nuevo", se envía— pero las tres herramientas de dibujo salen apagadas y lo
/// dicen al tocarlas, en vez de dejar poner algo que luego no se mandaría.

/// Lo que devuelve el editor al cerrarse. `null` = se salió sin enviar.
class ResultadoEditor {
  const ResultadoEditor({required this.foto, required this.verDeNuevo});

  /// La foto ya con lo que se le haya pintado encima, o la original si no se
  /// tocó nada.
  final FotoElegida foto;

  /// Si el que la recibe puede volver a verla. Es el interruptor de abajo a la
  /// izquierda y es el que decide el modo: **apagado = foto de ver una vez**.
  final bool verDeNuevo;
}

/// Un texto escrito sobre la foto. Se puede arrastrar.
class _CapaTexto {
  _CapaTexto(this.texto, this.color, this.pos);

  String texto;
  Color color;
  Offset pos;
}

/// Un sticker sobre la foto: el mismo emoji que se puede mandar por el chat
/// (ver `chat_emoji.dart`). También se arrastra.
class _CapaSticker {
  _CapaSticker(this.emoji, this.pos);

  String emoji;
  Offset pos;
}

/// Un trazo del pincel: los puntos por los que pasó el dedo y con qué color.
class _Trazo {
  _Trazo(this.color);

  final Color color;
  final List<Offset> puntos = [];
}

/// Los colores del pincel y del texto: los seis moods más blanco y negro. No es
/// una rueda de color completa a propósito — con los colores de moodi lo que
/// pintes sigue pareciendo de moodi.
const _coloresEditor = <Color>[
  T.white,
  T.ink,
  Color(0xFFFF3E7F),
  Color(0xFF7C5CFC),
  Color(0xFFF4B740),
  Color(0xFFFF8A3D),
  Color(0xFF4DA3FF),
];

class EditorEnvioScreen extends StatefulWidget {
  const EditorEnvioScreen({
    super.key,
    required this.foto,
    required this.otroNombre,
    this.otroMood,
  });

  final FotoElegida foto;

  /// Quién lo va a recibir: su nombre y su mood salen en el botón de enviar,
  /// que es lo que evita mandarle la foto a la persona equivocada.
  final String otroNombre;
  final Mood? otroMood;

  @override
  State<EditorEnvioScreen> createState() => _EditorEnvioScreenState();
}

class _EditorEnvioScreenState extends State<EditorEnvioScreen> {
  final _lienzo = GlobalKey();

  final _textos = <_CapaTexto>[];
  final _stickers = <_CapaSticker>[];
  final _trazos = <_Trazo>[];

  bool _pincel = false;
  Color _color = T.white;
  /// DE SERIE, LA FOTO SE VE UNA VEZ.
  ///
  /// Empezaba encendido —o sea, reenviable— y el dueño lo quiere al revés:
  /// mandar una foto por el chat es enseñarla, no dejarla puesta. Quien quiera
  /// que se quede, enciende la píldora a mano.
  ///
  /// Ojo a lo que arrastra, que no es poco: apagado NO es el "Ver de nuevo" de
  /// la burbuja (ese es cosa del cliente y se puede reabrir sin límite), es
  /// `enviarFotoUnaVez` — el sobre de `_SobreUnaVez`, con BORRADO DE VERDAD en
  /// el servidor al cerrarla. Con este cambio lo de serie pasa a ser lo que
  /// destruye el fichero, así que el editor tiene que decirlo antes de enviar:
  /// por eso la píldora sale ya en rosa y leyendo "Se ve una sola vez", que es
  /// el aspecto de una decisión que no se deshace.
  /// El tinte de la foto: los filtros de color del carrusel. Nada que ver con
  /// `_color`, que es el color del LÁPIZ —el del texto y el del pincel— y por
  /// eso no comparten nombre aunque los dos sean "el color" de algo.
  ///
  /// Se aplica DESPUÉS de la foto, no en el visor en directo: la cámara ya no
  /// tiñe lo que enseña. Y no hace falta hornearlo aparte, porque este editor
  /// aplana su `RepaintBoundary` al enviar y el tinte está dentro.
  FiltroId _tinte = FiltroId.normal;

  bool _verDeNuevo = false;
  bool _enviando = false;

  ui.Image? _imagen;
  bool get _esVideo => Fotos.esTipoVideo(widget.foto.contentType);
  bool get _tocado => _textos.isNotEmpty || _stickers.isNotEmpty || _trazos.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _medir();
  }

  /// Se descodifica la imagen sólo para saber su forma: el lienzo se pone con
  /// esa proporción exacta para que lo que se hornea sea la foto y nada más —
  /// sin las bandas negras que dejaría un `BoxFit.contain` dentro de un
  /// rectángulo de otra forma.
  Future<void> _medir() async {
    if (_esVideo) return;
    try {
      final codec = await ui.instantiateImageCodec(widget.foto.bytes);
      final frame = await codec.getNextFrame();
      if (mounted) setState(() => _imagen = frame.image);
    } catch (e) {
      debugPrint('editor: no se pudo medir la foto: $e');
    }
  }

  @override
  void dispose() {
    _imagen?.dispose();
    super.dispose();
  }

  void _sinVideo() => showToast(context, context.t.editorNoVideoTools, icon: Icons.videocam_outlined);

  Future<void> _anadirTexto() async {
    if (_esVideo) {
      _sinVideo();
      return;
    }
    final capa = await showMSheet<_CapaTexto>(context, (c) => _HojaTexto(color: _color));
    if (capa == null || !mounted) return;
    setState(() {
      _color = capa.color;
      _textos.add(capa);
    });
  }

  Future<void> _anadirSticker() async {
    if (_esVideo) {
      _sinVideo();
      return;
    }
    final emoji = await elegirSticker(context);
    if (emoji == null || !mounted) return;
    HapticFeedback.selectionClick();
    setState(() => _stickers.add(_CapaSticker(emoji, const Offset(0.5, 0.42))));
  }

  void _alternarPincel() {
    if (_esVideo) {
      _sinVideo();
      return;
    }
    setState(() => _pincel = !_pincel);
  }

  /// Los bytes de lo que se va a mandar: la foto horneada con lo de encima si
  /// se ha tocado algo, y el fichero original si no.
  Future<FotoElegida> _hornear() async {
    if (!_tocado || _esVideo) return widget.foto;
    final ctx = _lienzo.currentContext;
    if (ctx == null) return widget.foto;
    final boundary = ctx.findRenderObject() as RenderRepaintBoundary;
    // Se hornea al ancho de la foto original (con tope en `Fotos.ladoMax`), no
    // al de la pantalla: si no, una foto de 1440 px enviada desde un móvil
    // estrecho volvería con 400 px de ancho.
    final anchoDestino = (_imagen?.width.toDouble() ?? Fotos.ladoMax).clamp(720.0, Fotos.ladoMax);
    final ratio = (anchoDestino / boundary.size.width).clamp(1.0, 4.0);
    final img = await boundary.toImage(pixelRatio: ratio);
    final datos = await img.toByteData(format: ui.ImageByteFormat.png);
    img.dispose();
    if (datos == null) return widget.foto;
    return FotoElegida(bytes: datos.buffer.asUint8List(), contentType: 'image/png');
  }

  /// Guardar en el dispositivo.
  ///
  /// En web es una descarga del navegador de verdad (`XFile.saveTo` monta el
  /// enlace y lo pulsa). En móvil se escribe en la carpeta de la app: meter la
  /// foto en el carrete exige un paquete más y permisos de galería, y eso no
  /// entra aquí — pero el aviso dice dónde ha quedado, que es lo mínimo para
  /// que no parezca que no ha hecho nada.
  Future<void> _descargar() async {
    final t = context.t;
    try {
      final foto = await _hornear();
      final nombre = 'moodi-${DateTime.now().millisecondsSinceEpoch}.${foto.contentType == 'image/png' ? 'png' : 'jpg'}';
      final x = XFile.fromData(foto.bytes, mimeType: foto.contentType, name: nombre);
      if (kIsWeb) {
        await x.saveTo(nombre);
        if (mounted) showToast(context, t.editorSaved, icon: Icons.download_outlined);
      } else {
        final dir = await getApplicationDocumentsDirectory();
        await x.saveTo('${dir.path}/$nombre');
        if (mounted) showToast(context, t.editorSavedApp, icon: Icons.download_outlined);
      }
    } catch (e) {
      debugPrint('editor: no se pudo guardar: $e');
      if (mounted) showToast(context, t.editorSaveError);
    }
  }

  Future<void> _enviar() async {
    if (_enviando) return;
    setState(() => _enviando = true);
    try {
      final foto = await _hornear();
      if (!mounted) return;
      Navigator.of(context).pop(ResultadoEditor(foto: foto, verDeNuevo: _verDeNuevo));
    } catch (e) {
      debugPrint('editor: no se pudo preparar el envío: $e');
      if (mounted) {
        setState(() => _enviando = false);
        showToast(context, context.t.toastPhotoSendError);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final aspecto = _imagen == null ? 3 / 4 : _imagen!.width / _imagen!.height;

    return Scaffold(
      backgroundColor: T.ink,
      body: SafeArea(
        child: Stack(
          children: [
            // ── La imagen, a sangre y centrada ──────────────────────────
            Positioned.fill(
              child: Center(
                // `activo: !_pincel` no es un detalle: mientras se dibuja, el
                // dedo es pincel, y si el carrusel siguiera escuchando los dos
                // gestos se pelearían por el mismo arrastre.
                child: CarruselColor(
                  color: _tinte,
                  activo: !_pincel,
                  onColor: (c) => setState(() => _tinte = c),
                  child: AspectRatio(
                    aspectRatio: aspecto,
                    child: RepaintBoundary(
                      key: _lienzo,
                      child: LayoutBuilder(
                        builder: (context, c) {
                          final tam = Size(c.maxWidth, c.maxHeight);
                          return GestureDetector(
                            // El pincel se lleva el gesto sólo cuando está
                            // encendido; si no, arrastrar mueve las capas.
                            onPanStart: _pincel ? (d) => _empiezaTrazo(d.localPosition, tam) : null,
                            onPanUpdate: _pincel ? (d) => _sigueTrazo(d.localPosition, tam) : null,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                FotoConColor(bytes: widget.foto.bytes, color: _tinte),
                                // Los trazos, debajo de textos y pegatinas: se
                                // pinta "sobre la foto", no sobre las letras.
                                CustomPaint(painter: _PintorTrazos(_trazos, tam), size: tam),
                                for (final s in _stickers) _capaArrastrable(
                                  pos: s.pos,
                                  tam: tam,
                                  mover: (p) => setState(() => s.pos = p),
                                  hijo: Text(s.emoji, style: estiloEmoji(const TextStyle(fontSize: 76))),
                                ),
                                for (final x in _textos) _capaArrastrable(
                                  pos: x.pos,
                                  tam: tam,
                                  mover: (p) => setState(() => x.pos = p),
                                  hijo: _TextoDeFoto(x.texto, x.color),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // ── Cerrar ─────────────────────────────────────────────────
            Positioned(
              left: 8,
              top: 4,
              child: _BotonEditor(
                icono: Icons.close,
                etiqueta: t.editorClose,
                onTap: () => Navigator.of(context).maybePop(),
              ),
            ),

            // ── Columna de herramientas, a la derecha ──────────────────
            Positioned(
              right: 12,
              top: 4,
              child: Column(
                children: [
                  _BotonEditor(icono: Icons.text_fields, etiqueta: t.editorText, onTap: _anadirTexto, apagado: _esVideo),
                  const SizedBox(height: T.s2),
                  _BotonEditor(
                    icono: Icons.emoji_emotions_outlined,
                    etiqueta: t.editorSticker,
                    onTap: _anadirSticker,
                    apagado: _esVideo,
                  ),
                  const SizedBox(height: T.s2),
                  _BotonEditor(
                    icono: Icons.brush_outlined,
                    etiqueta: t.editorDraw,
                    onTap: _alternarPincel,
                    activo: _pincel,
                    apagado: _esVideo,
                  ),
                  const SizedBox(height: T.s2),
                  _BotonEditor(icono: Icons.file_download_outlined, etiqueta: t.editorSave, onTap: _descargar),
                  if (_tocado) ...[
                    const SizedBox(height: T.s2),
                    _BotonEditor(icono: Icons.undo, etiqueta: t.editorUndo, onTap: _deshacer),
                  ],
                ],
              ),
            ),

            // ── Paleta del pincel ──────────────────────────────────────
            if (_pincel)
              Positioned(
                right: 12,
                top: 300,
                child: Column(
                  children: [
                    for (final c in _coloresEditor)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: GestureDetector(
                          onTap: () => setState(() => _color = c),
                          child: Container(
                            width: _color == c ? 28 : 22,
                            height: _color == c ? 28 : 22,
                            decoration: BoxDecoration(
                              color: c,
                              shape: BoxShape.circle,
                              border: Border.all(color: T.white, width: _color == c ? 3 : 1.5),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),

            // ── Barra de abajo ─────────────────────────────────────────
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // **Y NO SE QUEDA MUDO.**
                    //
                    // La píldora gritaba «Se ve una sola vez» con letras de 14.
                    // Un reloj marcado dice lo mismo, pero sólo a quien ya sabe
                    // lo que significa — y aquí equivocarse tiene consecuencias
                    // en las dos direcciones: creer que se borra y que se
                    // quede, o creer que se queda y que se borre.
                    //
                    // Así que la frase se queda, en pequeño y fuera de la
                    // barra: una línea de 12 que dice lo que VA A PASAR, no
                    // cómo se llama el ajuste. Nadie manda su primera foto sin
                    // haberlo podido leer, y no hay que aprenderse un icono
                    // para enterarse.
                    Padding(
                      padding: const EdgeInsets.only(left: 6, bottom: 8),
                      child: Text(
                        _verDeNuevo ? t.editorStaysInChat : t.editorOnceOnly,
                        style: T.caption.copyWith(
                          fontSize: 12,
                          color: T.white.withValues(alpha: 0.92),
                          shadows: const [Shadow(color: Colors.black54, blurRadius: 6)],
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        _RelojUnaVez(
                          // El reloj se MARCA cuando la foto se ve una sola
                          // vez, que es al revés que `_verDeNuevo`. El campo no
                          // se le da la vuelta a propósito: lo lee
                          // `ResultadoEditor` y lo leen `chat_foto.dart` y el
                          // repo, y darle la vuelta aquí obligaría a darle la
                          // vuelta en cuatro sitios más.
                          marcado: !_verDeNuevo,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _verDeNuevo = !_verDeNuevo);
                            // Se dice EN PALABRAS lo que acaba de pasar. Es el
                            // mismo remedio que el aviso de la música en el
                            // editor de historias: un interruptor que cambia en
                            // silencio se descubre cuando ya es tarde.
                            showToast(
                              context,
                              _verDeNuevo ? t.editorStaysInChat : t.editorOnceOnly,
                              icon: _verDeNuevo ? Icons.timer_off_outlined : Icons.timer,
                            );
                          },
                        ),
                        const Spacer(),
                        _PildoraEnviar(
                          nombre: widget.otroNombre,
                          mood: widget.otroMood,
                          enviando: _enviando,
                          onTap: _enviar,
                        ),
                      ],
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

  void _deshacer() {
    setState(() {
      if (_trazos.isNotEmpty) {
        _trazos.removeLast();
      } else if (_textos.isNotEmpty) {
        _textos.removeLast();
      } else if (_stickers.isNotEmpty) {
        _stickers.removeLast();
      }
    });
  }

  void _empiezaTrazo(Offset p, Size tam) {
    final tr = _Trazo(_color);
    tr.puntos.add(Offset(p.dx / tam.width, p.dy / tam.height));
    setState(() => _trazos.add(tr));
  }

  void _sigueTrazo(Offset p, Size tam) {
    if (_trazos.isEmpty) return;
    setState(() => _trazos.last.puntos.add(Offset(p.dx / tam.width, p.dy / tam.height)));
  }

  /// Una capa que se arrastra. La posición se guarda en FRACCIÓN del lienzo
  /// (0..1) y no en píxeles: así lo que colocas se queda donde lo pusiste
  /// aunque el lienzo se mida distinto al hornear, que es exactamente lo que
  /// pasa —se hornea a la resolución de la foto, no a la de la pantalla—.
  Widget _capaArrastrable({
    required Offset pos,
    required Size tam,
    required ValueChanged<Offset> mover,
    required Widget hijo,
  }) {
    return Positioned(
      left: pos.dx * tam.width,
      top: pos.dy * tam.height,
      child: FractionalTranslation(
        translation: const Offset(-0.5, -0.5),
        child: GestureDetector(
          onPanUpdate: (d) {
            final n = Offset(
              // El mismo margen cero que en el editor de historias: la caja
              // es la pantalla entera. Aqui era todavia mas estrecho (0,05).
              (pos.dx + d.delta.dx / tam.width).clamp(0.0, 1.0),
              (pos.dy + d.delta.dy / tam.height).clamp(0.0, 1.0),
            );
            mover(n);
          },
          child: hijo,
        ),
      ),
    );
  }
}

/// El texto sobre la foto: con sombra siempre, porque un texto blanco sobre
/// cielo blanco no se lee y el que escribe no puede saber dónde va a caer.
class _TextoDeFoto extends StatelessWidget {
  const _TextoDeFoto(this.texto, this.color);

  final String texto;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Text(
      texto,
      textAlign: TextAlign.center,
      style: T.title.copyWith(
        color: color,
        fontSize: 30,
        fontWeight: FontWeight.w700,
        shadows: const [Shadow(color: Color(0x88000000), blurRadius: 8, offset: Offset(0, 2))],
      ),
    );
  }
}

/// Pinta los trazos del pincel. Las coordenadas van en fracción del lienzo (ver
/// `_capaArrastrable`), así que el mismo trazo vale para la pantalla y para el
/// horneado a resolución de la foto.
class _PintorTrazos extends CustomPainter {
  const _PintorTrazos(this.trazos, this.tam);

  final List<_Trazo> trazos;
  final Size tam;

  @override
  void paint(Canvas canvas, Size size) {
    for (final t in trazos) {
      if (t.puntos.isEmpty) continue;
      final p = Paint()
        ..color = t.color
        ..strokeWidth = size.width * 0.012
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      final path = Path();
      final primero = t.puntos.first;
      path.moveTo(primero.dx * size.width, primero.dy * size.height);
      for (final q in t.puntos.skip(1)) {
        path.lineTo(q.dx * size.width, q.dy * size.height);
      }
      canvas.drawPath(path, p);
    }
  }

  @override
  bool shouldRepaint(_PintorTrazos viejo) => true;
}

/// Uno de los botones circulares de la columna de la derecha.
class _BotonEditor extends StatelessWidget {
  const _BotonEditor({
    required this.icono,
    required this.etiqueta,
    required this.onTap,
    this.activo = false,
    this.apagado = false,
  });

  final IconData icono;
  final String etiqueta;
  final VoidCallback onTap;
  final bool activo, apagado;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: etiqueta,
      enabled: !apagado,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            // Velo oscuro y no un color sólido: debajo hay una foto que puede
            // ser de cualquier color y el icono tiene que leerse igual.
            color: activo ? T.pink : Colors.black.withValues(alpha: 0.42),
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Icon(icono, size: 22, color: T.white.withValues(alpha: apagado ? 0.4 : 1)),
        ),
      ),
    );
  }
}

/// **El reloj de «se ve una sola vez».**
///
/// Aquí había una píldora rosa con el rótulo dentro que ocupaba dos tercios de
/// la barra. El dueño la cortó: «ponle mejor para enviar una vez un relojito
/// marcar y desmarcar y que de normal esté marcado».
///
/// **Marcado es lo de serie**, y por eso el estado no puede quedar en un matiz
/// de color: quien no lo mire bien manda su foto creyendo lo contrario de lo
/// que va a pasar, y se equivoca en las dos direcciones (creer que se borra y
/// que se quede, o creer que se queda y que se borre). Así que hay **tres
/// diferencias a la vez**, y cualquiera de ellas basta:
///
///  · el DIBUJO cambia de significado, no sólo de color: `timer` cuando se
///    borra, `timer_off_outlined` cuando se queda. Un reloj tachado no se
///    confunde con un reloj;
///  · el PESO: relleno contra contorno;
///  · el FONDO: círculo rosa macizo contra círculo oscuro con borde fino.
///
/// Y encima la frase de al lado dice en palabras qué va a pasar, así que el
/// icono no es la única fuente. Ver la barra, arriba.
///
/// Sobre el dibujo: un reloj sugiere «caduca en un rato» y esto no es eso —es
/// «se abre una vez y se acabó»—. Se monta como lo pidió, con la palabra que
/// usó él; si en pantalla induce a error, se cambia el glifo y ya está, que el
/// resto de la pieza no depende de cuál sea.
class _RelojUnaVez extends StatelessWidget {
  const _RelojUnaVez({required this.marcado, required this.onTap});

  final bool marcado;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Semantics(
      button: true,
      toggled: marcado,
      label: marcado ? t.editorOnceOnly : t.editorStaysInChat,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: T.mFast,
          width: T.touchMin,
          height: T.touchMin,
          decoration: BoxDecoration(
            color: marcado ? T.pink : Colors.black.withValues(alpha: 0.42),
            shape: BoxShape.circle,
            border: Border.all(
              color: T.white.withValues(alpha: marcado ? 0 : 0.35),
              width: 1.2,
            ),
          ),
          child: Icon(
            marcado ? Icons.timer : Icons.timer_off_outlined,
            size: 21,
            color: T.white,
          ),
        ),
      ),
    );
  }
}

class _PildoraEnviar extends StatelessWidget {
  const _PildoraEnviar({
    required this.nombre,
    required this.mood,
    required this.enviando,
    required this.onTap,
  });

  final String nombre;
  final Mood? mood;
  final bool enviando;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Semantics(
      button: true,
      // La etiqueta lleva el nombre pegado en vez de una frase traducida con
      // hueco: es sólo para el lector de pantalla y así no hace falta una clave
      // con marcador para una sola frase.
      label: '${t.editorSend} · $nombre',
      child: GestureDetector(
        onTap: enviando ? null : onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          height: 44,
          padding: const EdgeInsets.fromLTRB(16, 0, 4, 0),
          decoration: BoxDecoration(color: T.white, borderRadius: T.brFull),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(t.editorSend, style: T.label.copyWith(fontSize: 15, color: T.ink)),
              const SizedBox(width: 10),
              if (enviando)
                const SizedBox(
                  width: 36,
                  height: 36,
                  child: Padding(
                    padding: EdgeInsets.all(8),
                    child: CircularProgressIndicator(strokeWidth: 2.4, color: T.pink),
                  ),
                )
              else
                MAvatar(nombre, mood: mood, size: 36, ringWidth: 2),
            ],
          ),
        ),
      ),
    );
  }
}

/// La hoja de escribir un texto: el campo y los colores. Se escribe aquí y no
/// sobre la foto porque el teclado tapa media pantalla y colocar el texto a
/// ciegas es peor que colocarlo después arrastrándolo.
class _HojaTexto extends StatefulWidget {
  const _HojaTexto({required this.color});

  final Color color;

  @override
  State<_HojaTexto> createState() => _HojaTextoState();
}

class _HojaTextoState extends State<_HojaTexto> {
  final _campo = TextEditingController();
  late Color _color = widget.color;

  @override
  void dispose() {
    _campo.dispose();
    super.dispose();
  }

  void _listo() {
    final txt = _campo.text.trim();
    if (txt.isEmpty) {
      Navigator.of(context).pop();
      return;
    }
    // Cae por debajo del centro y no justo en él: ahí es donde se sueltan las
    // pegatinas, y salían las dos encimadas.
    Navigator.of(context).pop(_CapaTexto(txt, _color, const Offset(0.5, 0.68)));
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Padding(
      padding: T.screenPad,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t.editorTextTitle, style: T.title),
          const SizedBox(height: T.s3),
          TextField(
            controller: _campo,
            autofocus: true,
            maxLength: 80,
            maxLines: 2,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _listo(),
            decoration: InputDecoration(
              counterText: '',
              hintText: t.editorTextHint,
              filled: true,
              fillColor: T.gray100,
              border: OutlineInputBorder(borderRadius: T.brMd, borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: T.s3),
          Row(
            children: [
              for (final c in _coloresEditor)
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: GestureDetector(
                    onTap: () => setState(() => _color = c),
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: c,
                        shape: BoxShape.circle,
                        border: Border.all(color: _color == c ? T.pink : T.gray200, width: _color == c ? 3 : 1.5),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: T.s4),
          PrimaryButton(t.editorTextAdd, onTap: _listo),
          const SizedBox(height: T.s2),
        ],
      ),
    );
  }
}

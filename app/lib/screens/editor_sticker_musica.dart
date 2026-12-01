import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

import '../core/i18n.dart';
import '../core/pixabay.dart';
import '../core/sticker_musica.dart';
import '../core/tokens.dart';
import '../core/widgets.dart';
import 'musica.dart' show MusicaElegida, sonarFragmentoEnBucle, volverAlTramo;

/// S·Música · Editor del sticker de música.
///
/// Segundo paso del flujo: ya hay canción, aquí se decide **cómo se ve** y
/// **qué trozo suena**. Devuelve `null` si se cancela.
///
/// `fondo` es la foto de la historia, si la hay. Se pinta detrás del sticker
/// para que lo que se está eligiendo se vea sobre la imagen de verdad y no
/// sobre un negro que luego no existe.
Future<MusicaElegida?> showEditorStickerMusica(
  BuildContext context,
  PixabayTrack track, {
  ImageProvider? fondo,
  StickerMusica? inicial,
}) {
  return Navigator.of(context).push<MusicaElegida>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => _EditorSticker(track: track, fondo: fondo, inicial: inicial),
    ),
  );
}

class _EditorSticker extends StatefulWidget {
  const _EditorSticker({required this.track, this.fondo, this.inicial});

  final PixabayTrack track;
  final ImageProvider? fondo;
  final StickerMusica? inicial;

  @override
  State<_EditorSticker> createState() => _EditorStickerState();
}

/// La paleta de la rueda de color. Son los colores de la marca, ni uno más:
/// una rueda con todo el espectro deja stickers que no parecen de moodi.
const _paleta = [T.pink, T.lilac, T.amber, T.pinkOn, T.lilacOn, T.white, T.ink];

class _EditorStickerState extends State<_EditorSticker> {
  final _player = AudioPlayer();
  StreamSubscription<Duration>? _pos;

  /// Respiro entre el último movimiento del recorte y el salto de la escucha.
  Timer? _salto;

  late StickerMusica _s = widget.inicial?.copyWith(track: widget.track) ??
      StickerMusica(track: widget.track, duracion: _duracionInicial);

  bool _paletaAbierta = false;
  bool _sonando = false;
  double _progreso = 0; // 0..1 dentro del fragmento

  int get _duracionInicial {
    final d = widget.track.duracion;
    if (d <= 0) return kMusicaFragmentoPorDefecto;
    return d < kMusicaFragmentoPorDefecto ? d : kMusicaFragmentoPorDefecto;
  }

  /// Duración total de la pista. Cuando el catálogo no la da (pasa), se supone
  /// un par de minutos para poder dibujar la onda: el recorte sigue siendo
  /// honesto porque lo que se guarda son segundos desde el principio.
  int get _total => widget.track.duracion > 0 ? widget.track.duracion : 120;

  @override
  void initState() {
    super.initState();
    _reproducir();
  }

  @override
  void dispose() {
    _salto?.cancel();
    _pos?.cancel();
    _player.dispose();
    super.dispose();
  }

  /// Suena el fragmento elegido: **empieza en la marca de inicio** y se
  /// **repite en bucle**. Es exactamente lo que va a hacer en la historia
  /// —misma función, `sonarFragmentoEnBucle`—, así que el editor no puede
  /// sonar de otra manera de la que suena luego.
  Future<void> _reproducir() async {
    await _pos?.cancel();
    _pos = null;
    _salto?.cancel();
    _salto = null;
    try {
      await _player.stop();
      _pos = await sonarFragmentoEnBucle(
        _player,
        widget.track.previewUrl,
        inicio: _s.inicio,
        duracion: _s.duracion,
        // El tramo se lee VIVO: mover la marca o cambiar la duración no tiene
        // que rearrancar nada, sólo saltar.
        tramoVivo: () => (_s.inicio, _s.duracion),
        onProgreso: (p) {
          if (mounted) setState(() => _progreso = p);
        },
      );
      if (!mounted) return;
      setState(() => _sonando = true);
    } catch (e) {
      debugPrint('no se pudo reproducir el fragmento: $e');
      if (mounted) {
        setState(() => _sonando = false);
        showToast(context, context.t.musicPreviewError);
      }
    }
  }

  /// Reengancha la escucha en la marca nueva mientras se arrastra el recorte.
  ///
  /// Sólo **salta**: no rearranca el reproductor. Rearrancarlo en cada
  /// movimiento dejaba la pista a medio cargar y el audio se quedaba clavado
  /// en el segundo 0 (medido con `currentTime` del navegador, QA 14-ago).
  /// El tramo lo lee `tramoVivo`, así que el bucle ya está mirando la marca
  /// nueva sin tocar nada más.
  ///
  /// El respiro de 140 ms desde el último movimiento es para no pedirle al
  /// navegador decenas de saltos por segundo mientras se arrastra.
  void _programarSalto() {
    if (!_sonando) return;
    _salto?.cancel();
    _salto = Timer(const Duration(milliseconds: 140), () {
      if (mounted) volverAlTramo(_player, Duration(seconds: _s.inicio));
    });
  }

  Future<void> _pausarOSeguir() async {
    if (_sonando) {
      await _player.pause();
      if (mounted) setState(() => _sonando = false);
    } else {
      await _reproducir();
    }
  }

  void _cambiarDuracion() {
    final i = kMusicaDuraciones.indexOf(_s.duracion);
    final siguiente = kMusicaDuraciones[(i + 1) % kMusicaDuraciones.length];
    // El fragmento no puede pasarse del final de la canción.
    final tope = (_total - _s.inicio).clamp(1, kMusicaFragmentoMax);
    setState(() {
      _s = _s.copyWith(duracion: siguiente > tope ? tope : siguiente);
      _progreso = 0;
    });
    // Tampoco aquí hace falta rearrancar: el bucle mira el tramo vivo.
    _programarSalto();
  }

  /// Mueve la marca de inicio del recorte.
  void _moverRecorte(double fraccionInicio) {
    final maxInicio = (_total - _s.duracion).clamp(0, _total).toDouble();
    final nuevo = (fraccionInicio * _total).clamp(0, maxInicio).round();
    if (nuevo == _s.inicio) return;
    setState(() {
      _s = _s.copyWith(inicio: nuevo);
      // El progreso vuelve a cero en el acto: la barra no puede seguir donde
      // estaba si el tramo ya es otro.
      _progreso = 0;
    });
    _programarSalto();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Scaffold(
      backgroundColor: T.ink,
      // La foto ocupa la PANTALLA ENTERA y los mandos van encima, sobre un
      // velo degradado. Antes la foto se quedaba en un hueco y los mandos
      // vivían en un rectángulo de tinta opaca debajo: eso era la "franja
      // negra" —una banda de 230 px que cortaba la foto en seco justo donde
      // está la onda—, y encima obligaba a pintar la onda sobre negro.
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (widget.fondo != null)
            Image(image: widget.fondo!, fit: BoxFit.cover)
          else
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF1B1B20), Color(0xFF32323A)],
                ),
              ),
            ),
          // Velo: se oscurece sólo lo justo por arriba y por abajo, y se
          // desvanece. Es lo que da legibilidad a los mandos sin dibujar
          // ninguna banda de borde duro.
          const IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x9915121C),
                    Color(0x0015121C),
                    Color(0x0015121C),
                    Color(0x8C15121C),
                    Color(0xD915121C),
                  ],
                  stops: [0, 0.16, 0.5, 0.82, 1],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
            // ── Cabecera: Cancelar · portada + rueda de color · Listo ──
            Padding(
              padding: const EdgeInsets.fromLTRB(T.s4, T.s2, T.s4, 0),
              child: Row(
                children: [
                  _TextoBoton(t.commonCancel, onTap: () => Navigator.of(context).pop()),
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        PortadaMusica(_s.track, lado: 34, radio: 8),
                        const SizedBox(width: T.s3),
                        Semantics(
                          button: true,
                          label: t.storyTextColor,
                          child: GestureDetector(
                            onTap: () => setState(() => _paletaAbierta = !_paletaAbierta),
                            child: Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: T.white, width: 2),
                                gradient: const SweepGradient(
                                  colors: [
                                    T.pink, T.amber, T.lilac, T.pinkOn, T.lilacOn, T.pink,
                                  ],
                                ),
                              ),
                              child: Center(
                                child: Container(
                                  width: 12,
                                  height: 12,
                                  decoration: BoxDecoration(color: _s.color, shape: BoxShape.circle),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  _TextoBoton(
                    t.storyEditorDone,
                    fuerte: true,
                    onTap: () {
                      _player.stop();
                      Navigator.of(context).pop(MusicaElegida(sticker: _s));
                    },
                  ),
                ],
              ),
            ),
            if (_paletaAbierta)
              Padding(
                padding: const EdgeInsets.only(top: T.s3),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final c in _paleta)
                      GestureDetector(
                        onTap: () => setState(() => _s = _s.copyWith(color: c)),
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 5),
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: c,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: _s.color == c ? T.white : T.white.withValues(alpha: 0.35),
                              width: _s.color == c ? 3 : 1,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),

            // ── Vista previa del sticker sobre la foto ─────────────────
            Expanded(
              child: Center(
                child: _s.formato == FormatoSticker.ninguno
                    ? _SinSticker(color: _s.color)
                    : StickerMusicaView(sticker: _s, anchoLetra: MediaQuery.sizeOf(context).width - 60),
              ),
            ),

            // ── Controles ──────────────────────────────────────────────
            // Sin `color:` ninguno: van sobre la foto, encima del velo.
            Padding(
              padding: const EdgeInsets.fromLTRB(T.s4, T.s4, T.s4, T.s3),
              child: Column(
                children: [
                  // Fila de formatos.
                  SizedBox(
                    height: 56,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        for (final f in FormatoSticker.values)
                          _BotonFormato(
                            formato: f,
                            activo: _s.formato == f,
                            color: _s.color,
                            etiqueta: _etiquetaFormato(f, t),
                            onTap: () => setState(() => _s = _s.copyWith(formato: f)),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: T.s3),
                  // Duración + barra de progreso con puntos de marca.
                  Row(
                    children: [
                      Semantics(
                        button: true,
                        label: t.musicFragmentSeconds(_s.duracion),
                        child: GestureDetector(
                          onTap: _cambiarDuracion,
                          child: Container(
                            width: 44,
                            height: 44,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: T.white, width: 2),
                            ),
                            child: Text(
                              '${_s.duracion}',
                              style: T.tabular(T.label).copyWith(color: T.white, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: T.s3),
                      Expanded(
                        child: GestureDetector(
                          onTap: _pausarOSeguir,
                          behavior: HitTestBehavior.opaque,
                          child: SizedBox(
                            height: 28,
                            child: CustomPaint(
                              painter: _BarraProgreso(
                                progreso: _progreso,
                                color: _s.color == T.white ? T.pink : _s.color,
                                marcas: kMusicaDuraciones.length,
                              ),
                              child: const SizedBox.expand(),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: T.s2),
                      IconAction(
                        _sonando ? Icons.pause : Icons.play_arrow,
                        color: T.white,
                        onTap: _pausarOSeguir,
                      ),
                    ],
                  ),
                  const SizedBox(height: T.s3),
                  // Onda recortable.
                  _OndaRecorte(
                    onda: ondaDe(_s.track.id),
                    total: _total,
                    inicio: _s.inicio,
                    duracion: _s.duracion,
                    color: _s.color == T.white ? T.pink : _s.color,
                    onMover: _moverRecorte,
                    onSoltar: _programarSalto,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    t.musicTrimHint(_s.inicio, _s.inicio + _s.duracion),
                    style: T.caption.copyWith(
                      fontSize: 12,
                      color: T.white.withValues(alpha: 0.82),
                      shadows: const [Shadow(color: Color(0x8C000000), blurRadius: 6)],
                    ),
                  ),
                ],
              ),
            ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _etiquetaFormato(FormatoSticker f, AppLocalizations t) => switch (f) {
    FormatoSticker.ninguno => t.musicStickerNone,
    FormatoSticker.vinilo => t.musicStickerVinyl,
    FormatoSticker.portada => t.musicStickerCover,
    FormatoSticker.tarjeta => t.musicStickerCard,
    FormatoSticker.letra => t.musicStickerLyrics,
  };
}

/// Lo que se ve en la vista previa con el formato "sin sticker": no la foto
/// pelada —eso parecería que se ha roto— sino el aviso de que la canción suena
/// igualmente aunque no se vea nada.
class _SinSticker extends StatelessWidget {
  const _SinSticker({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
    decoration: BoxDecoration(
      color: T.ink.withValues(alpha: 0.55),
      borderRadius: T.brFull,
      border: Border.all(color: color, width: 1.5),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.music_off, size: 17, color: T.white),
        const SizedBox(width: T.s2),
        Text(context.t.musicStickerNoneHint, style: T.caption.copyWith(color: T.white)),
      ],
    ),
  );
}

class _TextoBoton extends StatelessWidget {
  const _TextoBoton(this.texto, {this.onTap, this.fuerte = false});

  final String texto;
  final VoidCallback? onTap;
  final bool fuerte;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    behavior: HitTestBehavior.opaque,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      child: Text(
        texto,
        style: T.label.copyWith(color: T.white, fontWeight: fuerte ? FontWeight.w700 : FontWeight.w500),
      ),
    ),
  );
}

/// Botón de formato: una miniatura de lo que hace, no un icono abstracto.
class _BotonFormato extends StatelessWidget {
  const _BotonFormato({
    required this.formato,
    required this.activo,
    required this.color,
    required this.etiqueta,
    required this.onTap,
  });

  final FormatoSticker formato;
  final bool activo;
  final Color color;
  final String etiqueta;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: activo,
    label: etiqueta,
    child: GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: 56,
        margin: const EdgeInsets.only(right: T.s2),
        // Un velo de tinta translúcido, no un relleno opaco: los botones
        // ahora van sobre la foto y sin nada debajo se pierden en una foto
        // clara, pero con un rectángulo opaco volveríamos a la franja.
        decoration: BoxDecoration(
          color: T.ink.withValues(alpha: activo ? 0.55 : 0.32),
          borderRadius: T.brMd,
          border: Border.all(color: activo ? color : T.white.withValues(alpha: 0.35), width: activo ? 2 : 1),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(_icono, size: 20, color: T.white),
            const SizedBox(height: 3),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Text(
                etiqueta,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: T.overline.copyWith(fontSize: 9, letterSpacing: 0, color: T.white),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  IconData get _icono => switch (formato) {
    FormatoSticker.ninguno => Icons.block,
    FormatoSticker.vinilo => Icons.album,
    FormatoSticker.portada => Icons.crop_square,
    FormatoSticker.tarjeta => Icons.credit_card,
    FormatoSticker.letra => Icons.lyrics_outlined,
  };
}

/// Barra de progreso del fragmento, con puntos de marca.
class _BarraProgreso extends CustomPainter {
  const _BarraProgreso({required this.progreso, required this.color, required this.marcas});

  final double progreso;
  final Color color;
  final int marcas;

  @override
  void paint(Canvas c, Size s) {
    final y = s.height / 2;
    // Un hilo oscuro debajo del carril: la barra va sobre la foto y sin él el
    // blanco translúcido se pierde sobre una foto clara.
    c.drawLine(
      Offset(0, y + 1),
      Offset(s.width, y + 1),
      Paint()
        ..color = const Color(0x40000000)
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round,
    );
    final fondo = Paint()
      ..color = T.white.withValues(alpha: 0.4)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    c.drawLine(Offset(0, y), Offset(s.width, y), fondo);
    final activo = Paint()
      ..color = color
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    if (progreso > 0) c.drawLine(Offset(0, y), Offset(s.width * progreso, y), activo);
    // Puntos de marca: dividen el fragmento en tramos iguales para que se vea
    // por dónde va sin tener que leer un número.
    for (var i = 1; i < marcas; i++) {
      final x = s.width * i / marcas;
      c.drawCircle(Offset(x, y), 2.5, Paint()..color = T.white.withValues(alpha: 0.55));
    }
    c.drawCircle(Offset(s.width * progreso, y), 6, Paint()..color = T.white);
  }

  @override
  bool shouldRepaint(_BarraProgreso o) => o.progreso != progreso || o.color != color;
}

/// La onda de audio, **sobre la foto**, con el tramo elegido resaltado. Se
/// arrastra horizontalmente para mover el recorte.
///
/// Ya no lleva caja ni fondo propios: lo que se veía como "franjas negras" era
/// el rectángulo de tinta opaca en el que vivía (ver el `Stack` del `build`),
/// más las barras de fuera del tramo pintadas en blanco al 28 % —que sobre
/// negro es gris oscuro, o sea suciedad—. Aquí las barras van blancas
/// translúcidas con una sombra fina debajo de cada una, que es lo que las
/// sostiene igual sobre una foto clara que sobre una oscura sin dibujar
/// ninguna banda.
class _OndaRecorte extends StatelessWidget {
  const _OndaRecorte({
    required this.onda,
    required this.total,
    required this.inicio,
    required this.duracion,
    required this.color,
    required this.onMover,
    required this.onSoltar,
  });

  final List<double> onda;
  final int total, inicio, duracion;
  final Color color;

  /// Fracción de la canción donde debe empezar el tramo.
  final ValueChanged<double> onMover;

  /// El gesto ha terminado. Va aparte de [onMover] a posta: el final del
  /// arrastre **no trae posición**, y guardarse aquí la última llevaba a un
  /// error tonto —cada `setState` del arrastre rehace este widget y con él la
  /// variable, así que al soltar valía `Offset.zero` y el recorte se iba al
  /// segundo 0 justo al levantar el dedo—. Quien sabe dónde quedó la marca es
  /// el estado del editor, no este gesto.
  final VoidCallback onSoltar;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final ancho = c.maxWidth;
      void mover(Offset local) {
        // El dedo agarra el CENTRO del tramo: es lo que espera la mano cuando
        // arrastra un rectángulo, y evita que al tocar el marco salte.
        final frac = (local.dx / ancho) - (duracion / total) / 2;
        onMover(frac.clamp(0.0, 1.0));
      }

      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: (d) => mover(d.localPosition),
        onHorizontalDragUpdate: (d) => mover(d.localPosition),
        onHorizontalDragEnd: (_) => onSoltar(),
        onTapDown: (d) {
          mover(d.localPosition);
          onSoltar();
        },
        child: SizedBox(
          height: 64,
          width: ancho,
          child: CustomPaint(
            painter: _PintaOnda(
              onda: onda,
              desde: inicio / total,
              hasta: ((inicio + duracion) / total).clamp(0.0, 1.0),
              color: color,
            ),
          ),
        ),
      );
    },
  );
}

class _PintaOnda extends CustomPainter {
  const _PintaOnda({required this.onda, required this.desde, required this.hasta, required this.color});

  final List<double> onda;
  final double desde, hasta;
  final Color color;

  @override
  void paint(Canvas c, Size s) {
    final n = onda.length;
    final paso = s.width / n;
    // Barras finas con separación de verdad: el grosor es la mitad del paso,
    // así el hueco entre barras mide lo mismo que la barra y la onda se lee
    // como barras y no como una mancha.
    final grosor = (paso * 0.5).clamp(1.6, 3.0);
    final medio = s.height / 2;
    final maxAlto = s.height - 16;
    final alturaMin = grosor; // el propio cabezal redondo: nunca una raya seca

    for (var i = 0; i < n; i++) {
      final x = i * paso + paso / 2;
      final f = i / n;
      final dentro = f >= desde && f <= hasta;
      final alto = (onda[i] * maxAlto).clamp(alturaMin, maxAlto);
      final a = Offset(x, medio - alto / 2);
      final b = Offset(x, medio + alto / 2);
      // Sombra: una copia de la MISMA barra, un píxel más abajo y sin
      // difuminar. Difuminarlas las solaparía entre sí y volvería a salir una
      // franja; así cada barra lleva la suya y no hay banda ninguna.
      c.drawLine(
        a.translate(0, 1),
        b.translate(0, 1),
        Paint()
          ..color = const Color(0x4D000000)
          ..strokeWidth = grosor
          ..strokeCap = StrokeCap.round,
      );
      c.drawLine(
        a,
        b,
        Paint()
          // Fuera del tramo, blanco translúcido —se lee sobre foto clara y
          // sobre foto oscura—; dentro, el color de marca elegido, sólido.
          ..color = dentro ? color : T.white.withValues(alpha: 0.55)
          ..strokeWidth = grosor
          ..strokeCap = StrokeCap.round,
      );
    }

    // El marco del tramo: un borde redondeado FINO y del color elegido, sin
    // relleno y sin degradado de arcoíris. Antes era un trazo de 3 px con el
    // degradado de marca, que sobre la onda se leía como una caja de colores
    // pegada encima de la foto.
    final r = RRect.fromRectAndRadius(
      Rect.fromLTRB(s.width * desde + 0.75, 0.75, s.width * hasta - 0.75, s.height - 0.75),
      const Radius.circular(9),
    );
    c.drawRRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = color.withValues(alpha: 0.95),
    );
    // Dos asas en los cantos: dicen que el tramo se coge y se mueve.
    for (final x in [s.width * desde + 0.75, s.width * hasta - 0.75]) {
      c.drawLine(
        Offset(x, medio - 9),
        Offset(x, medio + 9),
        Paint()
          ..color = color
          ..strokeWidth = 3.5
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_PintaOnda o) => o.desde != desde || o.hasta != hasta || o.color != color;
}

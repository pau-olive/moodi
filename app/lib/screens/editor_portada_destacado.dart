import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

import '../core/i18n.dart';
import '../core/models.dart';
import '../core/tokens.dart';
import '../core/widgets.dart';
import '../data/fotos.dart';
import '../widgets/story_grid.dart';

/// Lo que devuelve el editor de portada: la imagen YA COMPUESTA (PNG en
/// memoria, todavía sin subir) y qué historia se usó de fondo.
///
/// El PNG no se sube aquí a propósito: quien guarda el destacado es "Listo" de
/// `EditarDestacadoScreen`, y si el usuario se arrepiente y cierra esa pantalla
/// no queremos haber dejado un fichero huérfano en Storage.
///
/// `fondoFotoId` viaja además del PNG para poder seguir guardando
/// `portadaFotoId`: la portada compuesta manda, pero si algún día se borra el
/// fichero compuesto el destacado sigue sabiendo a qué historia apuntaba.
class PortadaCompuesta {
  const PortadaCompuesta({required this.png, this.fondoFotoId});

  final Uint8List png;
  final String? fondoFotoId;
}

/// Una imagen dentro de la composición: el fondo o cualquiera de las que se
/// pegan encima. Las dos se mueven, se escalan y se giran igual, así que son la
/// misma clase; lo único que las distingue es cómo se pintan (el fondo llena el
/// cuadro, las de encima van a un tercio y con sombra).
class _Capa {
  _Capa({required this.imagen, this.fotoId});

  final ImageProvider imagen;

  /// De qué historia salió, si salió de una (`null` = venía del carrete).
  final String? fotoId;

  Offset desplazamiento = Offset.zero;
  double escala = 1;
  double giro = 0;
}

/// **Editor de portada de un destacado** (S·Portada).
///
/// Hasta ahora "Editar portada" sólo dejaba elegir CUÁL de las historias hacía
/// de portada. Aquí se COMPONE:
///
///  · **Encuadre** — se arrastra la foto y se pellizca para acercarla, con el
///    recorte circular como guía (lo de fuera del círculo se oscurece), que es
///    lo que hace Instagram al elegir la portada de un destacado.
///  · **Giro** — libre con el pellizco de dos dedos, y un botón que gira 90°
///    exactos. Las dos cosas y no una: el giro libre es el que sirve para
///    enderezar un horizonte, pero en web (ratón o trackpad) NO hay dos dedos
///    con los que torcer, así que sin el botón de 90° la mitad de los usuarios
///    se quedaría sin poder girar nada.
///  · **Fotos encima** — se pega otra imagen sobre la portada (de tus historias
///    o del carrete) y se coloca, escala y gira igual que el fondo.
///
/// Lo que sale es un **PNG cuadrado ya renderizado** (`RepaintBoundary.toImage`
/// sobre el mismo cuadro que se está viendo), no una lista de parámetros. Ver
/// el porqué en `Destacado.portadaUrl`.
class EditorPortadaDestacado extends ConsumerStatefulWidget {
  const EditorPortadaDestacado({
    super.key,
    required this.candidatas,
    this.fondoInicial,
    this.portadaActual,
  });

  /// Las historias del destacado: de aquí sale el fondo y de aquí se pueden
  /// sacar también las capas de encima.
  final List<Foto> candidatas;

  /// Qué historia empieza de fondo. `null` = la primera de `candidatas`.
  final Foto? fondoInicial;

  /// La portada que ya tenía el destacado, si era una compuesta. Se usa de
  /// fondo de partida para poder retocar lo que ya había en vez de empezar de
  /// cero cada vez.
  final String? portadaActual;

  @override
  ConsumerState<EditorPortadaDestacado> createState() => _EditorPortadaDestacadoState();
}

class _EditorPortadaDestacadoState extends ConsumerState<EditorPortadaDestacado> {
  /// Lado del PNG que se guarda. 512 px es de sobra para un círculo que se ve a
  /// 62 px en el perfil y a 84 en la edición, incluso en pantallas de 3×.
  static const _ladoPng = 512.0;

  final _clave = GlobalKey();

  _Capa? _fondo;
  final List<_Capa> _capas = [];

  /// Qué capa mueven los dedos: `-1` el fondo, `0..n` las de encima.
  int _activa = -1;

  bool _cargando = true;
  bool _guardando = false;

  // Estado del gesto en curso.
  Offset _desplIni = Offset.zero;
  double _escalaIni = 1, _giroIni = 0;
  Offset _focoIni = Offset.zero;

  _Capa? get _capaActiva => _activa < 0 ? _fondo : (_activa < _capas.length ? _capas[_activa] : null);

  @override
  void initState() {
    super.initState();
    _cargarFondo();
  }

  /// Las imágenes se cargan a BYTES y se pintan con `MemoryImage`, no con
  /// `Image.network`. Así, cuando se dispara la captura, es seguro que están
  /// descodificadas: con `Image.network` la foto podría no haber llegado
  /// todavía y el PNG saldría con el hueco en blanco.
  Future<ImageProvider?> _descargar(String url) async {
    try {
      final r = await http.get(Uri.parse(url));
      if (r.statusCode != 200) return null;
      return MemoryImage(r.bodyBytes);
    } catch (e) {
      debugPrint('no se pudo descargar la imagen de la portada: $e');
      return null;
    }
  }

  Future<void> _cargarFondo() async {
    final f = widget.fondoInicial ?? (widget.candidatas.isNotEmpty ? widget.candidatas.first : null);
    final url = widget.portadaActual ?? f?.url;
    final img = url == null ? null : await _descargar(url);
    if (!mounted) return;
    setState(() {
      _fondo = img == null ? null : _Capa(imagen: img, fotoId: f?.id);
      _cargando = false;
    });
  }

  /// Elige una historia de la rejilla de siempre (`StoryGrid`). Se usa tanto
  /// para cambiar el fondo como para añadir una capa encima.
  Future<Foto?> _elegirHistoria(String titulo) async {
    if (widget.candidatas.isEmpty) return null;
    return showMSheet<Foto>(context, (c) {
      return SizedBox(
        height: MediaQuery.sizeOf(c).height * 0.6,
        child: Padding(
          padding: T.screenPad,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: T.s1),
              Text(titulo, style: T.title.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: T.s3),
              Expanded(
                child: StoryGrid(
                  items: [for (final f in widget.candidatas) StoryGridItem(id: f.id, imageUrl: f.url)],
                  onTap: (id) => Navigator.of(c).pop(widget.candidatas.firstWhere((f) => f.id == id)),
                ),
              ),
              const SizedBox(height: T.s2),
            ],
          ),
        ),
      );
    });
  }

  Future<void> _cambiarFondo() async {
    final f = await _elegirHistoria(context.t.coverPhotoTitle);
    if (f == null || !mounted) return;
    final img = await _descargar(f.url);
    if (img == null || !mounted) return;
    setState(() {
      _fondo = _Capa(imagen: img, fotoId: f.id);
      _activa = -1;
    });
  }

  /// Añade una foto ENCIMA. Primero se ofrece el carrete y, si hay historias
  /// del destacado, también ellas: componer con una historia que ya está en la
  /// carpeta es lo más habitual y no debería obligar a salir al carrete.
  Future<void> _anadirEncima() async {
    final t = context.t;
    final deHistoria = widget.candidatas.isNotEmpty;
    final origen = await showMSheet<String>(context, (c) {
      return Padding(
        padding: T.screenPad,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Overline(t.coverAddOnTop),
            if (deHistoria)
              SettingsRow(t.sectionHighlights, icon: Icons.auto_awesome_motion_outlined, onTap: () => Navigator.of(c).pop('historia')),
            SettingsRow(t.photoSourceGallery, icon: Icons.photo_library_outlined, onTap: () => Navigator.of(c).pop('galeria')),
            const SizedBox(height: T.s3),
          ],
        ),
      );
    });
    if (origen == null || !mounted) return;

    ImageProvider? img;
    String? fotoId;
    if (origen == 'historia') {
      final f = await _elegirHistoria(t.sectionHighlights);
      if (f == null || !mounted) return;
      img = await _descargar(f.url);
      fotoId = f.id;
    } else {
      try {
        final elegida = await elegirFoto(ImageSource.gallery);
        if (elegida == null) return;
        img = MemoryImage(elegida.bytes);
      } catch (e) {
        debugPrint('no se pudo elegir la foto de encima: $e');
      }
    }
    if (img == null || !mounted) return;
    setState(() {
      _capas.add(_Capa(imagen: img!, fotoId: fotoId));
      _activa = _capas.length - 1;
    });
  }

  void _girar90() {
    final c = _capaActiva;
    if (c == null) return;
    // 90° exactos SOBRE lo que haya: si el usuario ya había torcido la foto a
    // mano, girar no le borra ese ajuste, se lo suma.
    setState(() => c.giro += 1.5707963267948966);
  }

  void _quitarCapa() {
    if (_activa < 0 || _activa >= _capas.length) return;
    setState(() {
      _capas.removeAt(_activa);
      _activa = -1;
    });
  }

  void _reencuadrar() {
    final c = _capaActiva;
    if (c == null) return;
    setState(() {
      c.desplazamiento = Offset.zero;
      c.escala = 1;
      c.giro = 0;
    });
  }

  /// Renderiza el cuadro tal y como se está viendo y lo devuelve en PNG.
  Future<void> _listo() async {
    if (_guardando) return;
    setState(() => _guardando = true);
    try {
      final obj = _clave.currentContext?.findRenderObject();
      if (obj is! RenderRepaintBoundary) throw StateError('sin cuadro que capturar');
      final lado = obj.size.shortestSide;
      final img = await obj.toImage(pixelRatio: lado == 0 ? 1 : _ladoPng / lado);
      final datos = await img.toByteData(format: ui.ImageByteFormat.png);
      img.dispose();
      if (datos == null) throw StateError('sin bytes');
      if (!mounted) return;
      Navigator.of(context).pop(PortadaCompuesta(png: datos.buffer.asUint8List(), fondoFotoId: _fondo?.fotoId));
    } catch (e) {
      debugPrint('no se pudo componer la portada: $e');
      if (mounted) {
        showToast(context, context.t.toastHighlightError);
        setState(() => _guardando = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final ancho = MediaQuery.sizeOf(context).width;
    final lado = (ancho - 48).clamp(200.0, 340.0);

    return Scaffold(
      backgroundColor: T.white,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Misma cabecera que las otras pantallas del destacado: flecha,
            // título centrado y la acción a la derecha.
            SizedBox(
              height: T.hHeader,
              child: Padding(
                padding: T.screenPad,
                child: Row(
                  children: [
                    SizedBox(
                      width: T.touchMin,
                      height: T.touchMin,
                      child: GestureDetector(
                        onTap: () => Navigator.of(context).maybePop(),
                        behavior: HitTestBehavior.opaque,
                        child: const Icon(Icons.arrow_back_ios_new, size: 20, color: T.ink),
                      ),
                    ),
                    Expanded(
                      child: Text(t.highlightEditCover, textAlign: TextAlign.center, style: T.heading, maxLines: 1),
                    ),
                    GestureDetector(
                      onTap: _fondo == null || _guardando ? null : _listo,
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        constraints: const BoxConstraints(minWidth: T.touchMin, minHeight: T.touchMin),
                        alignment: Alignment.centerRight,
                        child: Text(
                          t.highlightDoneButton,
                          style: T.label.copyWith(color: _fondo == null || _guardando ? T.gray400 : T.pink),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    const SizedBox(height: T.s3),
                    Center(child: _cuadro(lado)),
                    const SizedBox(height: T.s3),
                    Padding(
                      padding: T.screenPad,
                      child: Text(
                        t.coverHint,
                        textAlign: TextAlign.center,
                        style: T.caption,
                      ),
                    ),
                    const SizedBox(height: T.s4),
                    if (_capas.isNotEmpty) _selectorDeCapa(),
                    _botones(),
                    const SizedBox(height: T.s4),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// El cuadro que se captura, con la guía de la tarjeta ENCIMA y fuera de la
  /// captura: lo que se guarda es el cuadrado entero, y el recorte lo hace
  /// después quien lo pinta (la tarjeta 3:4 con `BoxFit.cover`), que es
  /// exactamente lo que la guía está enseñando. Guardar ya recortado dejaría
  /// un PNG con las esquinas transparentes, feo en cuanto alguien lo pinte
  /// cuadrado (el "Compartir en…" manda estos bytes fuera de la app).
  Widget _cuadro(double lado) {
    return SizedBox(
      width: lado,
      height: lado,
      child: Stack(
        children: [
          RepaintBoundary(
            key: _clave,
            child: ClipRect(
              child: Container(
                width: lado,
                height: lado,
                color: T.ink,
                child: _cargando
                    ? const Center(child: CircularProgressIndicator(color: T.white, strokeWidth: 2))
                    : Stack(
                        children: [
                          if (_fondo != null) _pinta(_fondo!, lado, fondo: true),
                          for (final c in _capas) _pinta(c, lado, fondo: false),
                        ],
                      ),
              ),
            ),
          ),
          // La máscara: oscurece lo que queda FUERA de la tarjeta y dibuja el
          // borde. No captura toques, para no comerse el arrastre.
          Positioned.fill(
            child: IgnorePointer(child: CustomPaint(painter: _GuiaTarjeta())),
          ),
          // El gesto va encima de todo: mueve la capa activa.
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onScaleStart: (d) {
                final c = _capaActiva;
                if (c == null) return;
                _desplIni = c.desplazamiento;
                _escalaIni = c.escala;
                _giroIni = c.giro;
                _focoIni = d.localFocalPoint;
              },
              onScaleUpdate: (d) {
                final c = _capaActiva;
                if (c == null) return;
                setState(() {
                  c.escala = (_escalaIni * d.scale).clamp(0.2, 8.0);
                  c.giro = _giroIni + d.rotation;
                  c.desplazamiento = _desplIni + (d.localFocalPoint - _focoIni);
                });
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _pinta(_Capa c, double lado, {required bool fondo}) {
    final img = Image(
      image: c.imagen,
      width: fondo ? lado : lado * 0.42,
      height: fondo ? lado : null,
      fit: fondo ? BoxFit.cover : BoxFit.contain,
      filterQuality: FilterQuality.medium,
    );
    return Center(
      child: Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()
          ..translateByDouble(c.desplazamiento.dx, c.desplazamiento.dy, 0, 1)
          ..rotateZ(c.giro)
          ..scaleByDouble(c.escala, c.escala, 1, 1),
        child: fondo ? img : Material(color: Colors.transparent, elevation: 4, child: img),
      ),
    );
  }

  /// Con qué capa trabajan los dedos y los botones. Aparece sólo cuando hay
  /// algo encima: con el fondo solo no hay nada que elegir.
  Widget _selectorDeCapa() {
    final t = context.t;
    Widget chip(String texto, int i) {
      final act = _activa == i;
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: GestureDetector(
          onTap: () => setState(() => _activa = i),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: act ? T.pink : T.gray100,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(texto, style: T.label.copyWith(color: act ? T.white : T.gray700, fontSize: 13)),
          ),
        ),
      );
    }

    return Padding(
      padding: T.screenPad.add(const EdgeInsets.only(bottom: T.s3)),
      child: Row(
        children: [
          chip(t.coverLayerBackground, -1),
          for (var i = 0; i < _capas.length; i++) chip(t.coverLayerOnTop(i + 1), i),
        ],
      ),
    );
  }

  Widget _botones() {
    final t = context.t;
    Widget boton(IconData icono, String etiqueta, VoidCallback? alTocar) {
      final apagado = alTocar == null;
      return Expanded(
        child: Semantics(
          button: true,
          label: etiqueta,
          child: GestureDetector(
            onTap: alTocar,
            behavior: HitTestBehavior.opaque,
            // El rótulo ya lo pone `Semantics`: sin excluir el del texto, el
            // lector (y la QA) leían "Girar Girar".
            child: ExcludeSemantics(
                child: Column(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: T.gray100),
                  child: Icon(icono, size: 21, color: apagado ? T.gray400 : T.ink),
                ),
                const SizedBox(height: 6),
                // El rótulo tiene que leerse ENTERO en los cinco idiomas
                // ("Aggiungi", "Ajouter"...), y en la fila caben cinco
                // botones. Así que: hasta dos líneas y, si aun así no cabe,
                // `scaleDown` lo encoge lo justo. Sin `ellipsis`, que era lo
                // que dejaba "Añadir enci…" hasta en castellano.
                SizedBox(
                  height: 30,
                  width: double.infinity,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.topCenter,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 78),
                      child: Text(
                        etiqueta,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        style: T.caption.copyWith(fontSize: 11, color: apagado ? T.gray400 : T.gray700),
                      ),
                    ),
                  ),
                ),
              ],
            )),
          ),
        ),
      );
    }

    return Padding(
      padding: T.screenPad,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          boton(Icons.rotate_right, t.coverRotate, _capaActiva == null ? null : _girar90),
          boton(Icons.crop_free, t.coverCenter, _capaActiva == null ? null : _reencuadrar),
          boton(Icons.image_outlined, t.coverChange, widget.candidatas.isEmpty ? null : _cambiarFondo),
          boton(Icons.add_photo_alternate_outlined, t.coverAddButton, _anadirEncima),
          boton(Icons.delete_outline, t.coverRemove, _activa < 0 ? null : _quitarCapa),
        ],
      ),
    );
  }
}

/// Oscurece lo que queda fuera de la tarjeta y le pone un borde: es la guía
/// del recorte.
///
/// Era un CÍRCULO, y mentía: la portada ya no se pinta redonda en ningún
/// sitio, sino en una tarjeta VERTICAL 3:4 (la fila del perfil y la vista
/// previa de la pantalla de edición). Lo que se guarda sigue siendo el
/// cuadrado entero —el "Compartir en…" manda estos bytes fuera de la app y un
/// PNG recortado saldría con las esquinas transparentes—, así que la guía
/// tiene que enseñar exactamente lo que la tarjeta va a dejar ver: de un
/// cuadrado en una caja 3:4 con `BoxFit.cover` se ve todo el alto y la franja
/// central del ancho (alto × 3/4). Eso es lo que se marca aquí.
class _GuiaTarjeta extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final ancho = size.height * 3 / 4;
    final hueco = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(size.width / 2, size.height / 2), width: ancho, height: size.height),
      const Radius.circular(T.rMd),
    );
    final fuera = Path.combine(
      PathOperation.difference,
      Path()..addRect(Offset.zero & size),
      Path()..addRRect(hueco),
    );
    canvas.drawPath(fuera, Paint()..color = T.white.withValues(alpha: 0.72));
    canvas.drawRRect(
      hueco,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = T.white.withValues(alpha: 0.9),
    );
  }

  @override
  bool shouldRepaint(_GuiaTarjeta old) => false;
}

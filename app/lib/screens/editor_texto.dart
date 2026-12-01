import 'package:flutter/material.dart';

import '../core/i18n.dart';
import '../core/tokens.dart';
import '../core/widgets.dart';

/// S·Historia · Editor de TEXTO sobre la historia.
///
/// Se abre desde el botón **Aa** del editor de historia y devuelve la capa de
/// texto (nueva o la que se estaba editando), o `null` si se cancela.

// ── Catálogo de fuentes ─────────────────────────────────────────────────────

/// Las fuentes del carrusel.
///
/// **Por qué van como assets y no con `google_fonts`.** El paquete descarga la
/// fuente de `fonts.gstatic.com` la primera vez que se usa: la primera letra
/// que escribes sale en Poppins y cambia sola un segundo después, y sin red no
/// llega nunca. Aquí son cuatro ficheros de menos de 300 KB dentro del
/// paquete: salen bien a la primera y funcionan sin conexión. Todas con
/// licencia SIL Open Font (`assets/fonts/OFL-*.txt`), que permite uso
/// comercial e incrustarlas en la app.
class FuenteHistoria {
  const FuenteHistoria(this.nombre, this.familia, this.peso, {this.escala = 1.0, this.mayusculas = false});

  /// Lo que se lee en el carrusel. Son nombres de estilo, no de tipografía: el
  /// usuario elige "Signature", no "Dancing Script".
  final String nombre;

  final String familia;
  final FontWeight peso;

  /// Corrección de tamaño óptico. Bebas Neue es una condensada de caja alta
  /// muy pequeña y Dancing Script tiene la x muy baja: al mismo tamaño en
  /// puntos se ven de tamaños distintos, y el usuario espera que el deslizador
  /// signifique lo mismo con todas.
  final double escala;

  final bool mayusculas;
}

const kFuentesHistoria = <FuenteHistoria>[
  FuenteHistoria('Modern', 'Poppins', FontWeight.w700),
  FuenteHistoria('Classic', 'PlayfairDisplay', FontWeight.w600, escala: 1.08),
  FuenteHistoria('Signature', 'DancingScript', FontWeight.w700, escala: 1.28),
  FuenteHistoria('Edit', 'BebasNeue', FontWeight.w400, escala: 1.22, mayusculas: true),
  FuenteHistoria('Type', 'CourierPrime', FontWeight.w700, escala: 0.96),
];

/// La rueda de color: sólidos de la paleta **y** degradados. Un degradado se
/// pinta con `ShaderMask`, no hay `TextStyle` que lo haga solo.
class TintaTexto {
  const TintaTexto(this.color, {this.degradado});

  final Color color;
  final Gradient? degradado;
}

const kTintasTexto = <TintaTexto>[
  TintaTexto(T.white),
  TintaTexto(T.ink),
  TintaTexto(T.pink),
  TintaTexto(T.lilac),
  TintaTexto(T.amber),
  TintaTexto(T.pinkOn),
  TintaTexto(T.lilacOn),
  TintaTexto(T.pink, degradado: T.brandGradient),
  TintaTexto(
    T.lilac,
    degradado: LinearGradient(colors: [T.lilac, T.pink]),
  ),
  TintaTexto(
    T.amber,
    degradado: LinearGradient(colors: [T.amber, T.pink]),
  ),
];

/// Fondo/resaltado del texto: sin fondo · sólido · translúcido.
enum FondoTexto { ninguno, solido, translucido }

/// Efectos de texto.
enum EfectoTexto {
  /// Tal cual, sólo con la sombra mínima que lo despega de la foto.
  ninguno,

  /// Sombra dura desplazada.
  sombra,

  /// Resplandor del propio color: el "neón".
  neon,

  /// Contorno oscuro alrededor de la letra, para fotos muy claras.
  contorno,
}

/// **El aspecto de una etiqueta de ubicación (📍), decidido en un solo sitio.**
///
/// Se pone por dos caminos que para quien mira son uno: el acceso
/// "📍 Ubicación" de este editor de texto —que la INSERTA en lo que estás
/// escribiendo— y el botón de la barra de "Más" del editor de historia, con el
/// mismo icono y la misma clave (`storyTextLocation`), que la AÑADE como capa
/// nueva.
///
/// De QUÉ sitio es ya lo decide una sola función (`_pedirUbicacion`, en
/// `editor_historia.dart`, que viaja como callback hasta aquí). Lo que estaba
/// escrito dos veces era el ASPECTO, y las dos copias no coincidían: la del
/// editor de historia ponía `tinta: 2` y la de aquí dejaba la tinta que
/// hubiera. La misma etiqueta salía de un color o de otro según por qué botón
/// entraras.
const double kTamUbicacion = 22;
const FondoTexto kFondoUbicacion = FondoTexto.solido;
const int kTintaUbicacion = 2;

/// El texto tal cual va dentro de la capa: el pin y el nombre del sitio.
String textoUbicacion(String sitio) => '📍 $sitio';

/// Una capa NUEVA con la etiqueta de ubicación ya vestida. La posición por
/// defecto es la de siempre en el editor de historia: centrada y en el tercio
/// de abajo, donde no tapa ni la cara ni la barra de envío.
CapaTexto capaUbicacion(String sitio, {Offset pos = const Offset(0.5, 0.72)}) => CapaTexto(
  texto: textoUbicacion(sitio),
  tam: kTamUbicacion,
  fondo: kFondoUbicacion,
  tinta: kTintaUbicacion,
  pos: pos,
);

/// Una capa de texto colocada sobre la historia.
class CapaTexto {
  CapaTexto({
    this.texto = '',
    this.pos = const Offset(0.5, 0.5),
    this.escala = 1.0,
    this.rotacion = 0,
    this.fuente = 0,
    this.tinta = 0,
    this.alineado = TextAlign.center,
    this.fondo = FondoTexto.ninguno,
    this.efecto = EfectoTexto.ninguno,
    this.tam = 34,
  });

  String texto;

  /// Posición en fracción del lienzo (0..1), como el sticker de música: el
  /// editor y la foto aplanada no tienen el mismo tamaño en píxeles.
  Offset pos;

  double escala, rotacion;
  int fuente, tinta;
  TextAlign alineado;
  FondoTexto fondo;
  EfectoTexto efecto;

  /// Tamaño base en píxeles lógicos, el del deslizador vertical. El tamaño
  /// final es `tam * escala` (el pellizco encima).
  double tam;

  CapaTexto copia() => CapaTexto(
    texto: texto,
    pos: pos,
    escala: escala,
    rotacion: rotacion,
    fuente: fuente,
    tinta: tinta,
    alineado: alineado,
    fondo: fondo,
    efecto: efecto,
    tam: tam,
  );
}

/// Pinta una capa de texto. Lo usan el editor de texto (vista previa), el
/// editor de historia (la capa colocada) y el aplanado de la foto.
class TextoHistoria extends StatelessWidget {
  const TextoHistoria(this.capa, {super.key, this.factor = 1.0});

  final CapaTexto capa;

  /// Multiplicador de tamaño. Al aplanar, la imagen suele ser más grande que
  /// la pantalla: sin este factor el texto saldría diminuto en la foto final.
  final double factor;

  @override
  Widget build(BuildContext context) {
    final f = kFuentesHistoria[capa.fuente.clamp(0, kFuentesHistoria.length - 1)];
    final tinta = kTintasTexto[capa.tinta.clamp(0, kTintasTexto.length - 1)];
    final tam = capa.tam * f.escala * factor;
    final texto = f.mayusculas ? capa.texto.toUpperCase() : capa.texto;

    final estilo = TextStyle(
      fontFamily: f.familia,
      fontWeight: f.peso,
      fontSize: tam,
      height: 1.15,
      color: capa.fondo == FondoTexto.solido ? _sobreFondo(tinta.color) : tinta.color,
      shadows: _sombras(tinta.color, tam),
    );

    Widget hijo = Text(texto, textAlign: capa.alineado, style: estilo);

    // El degradado sólo se aplica cuando el texto va sin fondo sólido: sobre
    // un rectángulo del color de la tinta, un degradado del mismo color no se
    // ve, y el resultado es un texto ilegible.
    if (tinta.degradado != null && capa.fondo != FondoTexto.solido) {
      hijo = ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (r) => tinta.degradado!.createShader(r),
        child: Text(texto, textAlign: capa.alineado, style: estilo.copyWith(color: T.white, shadows: null)),
      );
    }

    if (capa.fondo == FondoTexto.ninguno) return hijo;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: tam * 0.28, vertical: tam * 0.14),
      decoration: BoxDecoration(
        color: capa.fondo == FondoTexto.solido ? tinta.color : T.ink.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(tam * 0.34),
      ),
      child: hijo,
    );
  }

  List<Shadow>? _sombras(Color c, double tam) => switch (capa.efecto) {
    EfectoTexto.ninguno => const [Shadow(color: Color(0x66000000), blurRadius: 8)],
    EfectoTexto.sombra => [Shadow(color: const Color(0xCC000000), blurRadius: 2, offset: Offset(tam * 0.06, tam * 0.06))],
    EfectoTexto.neon => [
      Shadow(color: c, blurRadius: tam * 0.5),
      Shadow(color: c, blurRadius: tam * 0.22),
    ],
    EfectoTexto.contorno => [
      const Shadow(color: Color(0xFF0E0E10), blurRadius: 1, offset: Offset(-1.5, -1.5)),
      const Shadow(color: Color(0xFF0E0E10), blurRadius: 1, offset: Offset(1.5, -1.5)),
      const Shadow(color: Color(0xFF0E0E10), blurRadius: 1, offset: Offset(-1.5, 1.5)),
      const Shadow(color: Color(0xFF0E0E10), blurRadius: 1, offset: Offset(1.5, 1.5)),
    ],
  };

  /// Sobre un rectángulo del color de la tinta, la letra va del color que
  /// contrasta. Se decide por luminancia y no con una tabla: la paleta puede
  /// crecer y una tabla se queda vieja sin avisar.
  static Color _sobreFondo(Color c) => c.computeLuminance() > 0.55 ? T.ink : T.white;
}

// ── La pantalla ─────────────────────────────────────────────────────────────

/// Abre el editor de texto. `inicial` es la capa que se está editando; `null`
/// para una nueva. `menciones` son los nombres que ofrece "@ Mencionar".
Future<CapaTexto?> showEditorTexto(
  BuildContext context, {
  CapaTexto? inicial,
  ImageProvider? fondo,
  List<String> menciones = const [],
  Future<String?> Function()? pedirUbicacion,
}) {
  return Navigator.of(context).push<CapaTexto>(
    PageRouteBuilder(
      // OPACA a propósito.
      //
      // Antes iba con `opaque: false` y un velo negro al 80 % (`barrierColor`).
      // Un velo no tapa: **atenúa**. Por debajo seguía pintado el editor de
      // historia entero, así que mientras escribías se veían, cruzando los
      // controles del texto, la píldora de la canción, el botón "Sin música" y
      // —lo peor— el botón rosa **Compartir** justo encima del acceso
      // "Ubicación", con la flecha rosa atravesando la palabra. Se leía como
      // una pantalla rota.
      //
      // Con la ruta opaca, Flutter deja de pintar la de debajo: no hay nada
      // que se pueda colar. El aspecto no cambia —el fondo oscuro y la foto
      // atenuada al 35 % los pinta ahora esta misma pantalla (ver `build`)—,
      // y de paso se ahorra pintar dos pantallas a la vez.
      opaque: true,
      pageBuilder: (_, _, _) => _EditorTexto(
        inicial: inicial,
        fondo: fondo,
        menciones: menciones,
        pedirUbicacion: pedirUbicacion,
      ),
    ),
  );
}

class _EditorTexto extends StatefulWidget {
  const _EditorTexto({this.inicial, this.fondo, this.menciones = const [], this.pedirUbicacion});

  final CapaTexto? inicial;
  final ImageProvider? fondo;
  final List<String> menciones;
  final Future<String?> Function()? pedirUbicacion;

  @override
  State<_EditorTexto> createState() => _EditorTextoState();
}

/// Qué enseña la barra de herramientas ahora mismo.
enum _Panel { ninguno, fuentes, color, efectos }

class _EditorTextoState extends State<_EditorTexto> {
  late final CapaTexto _c = widget.inicial?.copia() ?? CapaTexto();
  late final TextEditingController _ctrl = TextEditingController(text: _c.texto);
  final _foco = FocusNode();
  _Panel _panel = _Panel.fuentes;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _foco.requestFocus());
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _foco.dispose();
    super.dispose();
  }

  void _listo() {
    _c.texto = _ctrl.text.trim();
    Navigator.of(context).pop(_c.texto.isEmpty ? null : _c);
  }

  Future<void> _mencionar() async {
    if (widget.menciones.isEmpty) {
      _insertar('@');
      return;
    }
    final quien = await showMSheet<String>(context, (c) {
      return SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.5,
        child: ListView(
          padding: T.screenPad,
          children: [
            Text(context.t.storyTextMention, style: T.title.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: T.s3),
            for (final n in widget.menciones)
              SettingsRow(n, icon: Icons.alternate_email, onTap: () => Navigator.of(c).pop(n)),
          ],
        ),
      );
    });
    if (quien == null) return;
    _insertar('@${quien.split(' ').first}');
  }

  Future<void> _ubicacion() async {
    final sitio = await widget.pedirUbicacion?.call();
    if (sitio == null || sitio.isEmpty) return;
    // El mismo vestido que le pone el editor de historia (ver
    // `kTamUbicacion` y compañía): entrando por un botón o por el otro, la
    // etiqueta tiene que salir igual.
    setState(() {
      _c.fondo = kFondoUbicacion;
      _c.tam = kTamUbicacion;
      _c.tinta = kTintaUbicacion;
    });
    _insertar(textoUbicacion(sitio));
  }

  void _insertar(String s) {
    final t = _ctrl.text;
    final nuevo = t.isEmpty ? s : '$t $s';
    _ctrl.text = nuevo;
    _ctrl.selection = TextSelection.collapsed(offset: nuevo.length);
    setState(() {});
    _foco.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final f = kFuentesHistoria[_c.fuente];
    final tinta = kTintasTexto[_c.tinta];

    return Scaffold(
      // Fondo PROPIO y opaco: la ruta ya no deja ver la de debajo (ver
      // `showEditorTexto`), así que el oscuro lo pone esta pantalla. Antes lo
      // ponía el velo de la ruta, que dejaba pasar el editor de historia.
      backgroundColor: T.ink,
      resizeToAvoidBottomInset: false,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (widget.fondo != null)
            Opacity(opacity: 0.35, child: Image(image: widget.fondo!, fit: BoxFit.cover)),
          SafeArea(
            child: Column(
              children: [
                // ── "Listo" arriba a la derecha ────────────────────────
                Padding(
                  padding: const EdgeInsets.fromLTRB(T.s4, T.s2, T.s4, 0),
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () => Navigator.of(context).pop(),
                        behavior: HitTestBehavior.opaque,
                        child: const Padding(
                          padding: EdgeInsets.all(6),
                          child: Icon(Icons.close, color: T.white, size: 24),
                        ),
                      ),
                      const Spacer(),
                      GestureDetector(
                        onTap: _listo,
                        behavior: HitTestBehavior.opaque,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          decoration: BoxDecoration(color: T.white, borderRadius: T.brFull),
                          child: Text(t.storyEditorDone, style: T.label.copyWith(fontWeight: FontWeight.w700)),
                        ),
                      ),
                    ],
                  ),
                ),

                // ── Slider vertical de tamaño (izquierda) + campo ──────
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        width: 44,
                        child: RotatedBox(
                          quarterTurns: 3,
                          child: Semantics(
                            label: t.storyTextSize,
                            child: Slider(
                              value: _c.tam,
                              min: 14,
                              max: 84,
                              onChanged: (v) => setState(() => _c.tam = v),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: Center(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.symmetric(horizontal: T.s2, vertical: T.s4),
                            child: _campo(t, f, tinta),
                          ),
                        ),
                      ),
                      const SizedBox(width: 44),
                    ],
                  ),
                ),

                // ── Paneles + barra de herramientas + accesos ──────────
                if (_panel == _Panel.color) _paletaColor(),
                if (_panel == _Panel.efectos) _filaEfectos(t),
                if (_panel == _Panel.fuentes) _carruselFuentes(),
                _barraHerramientas(t),
                _accesos(t),
                SizedBox(height: MediaQuery.viewInsetsOf(context).bottom > 0 ? T.s2 : T.s4),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// El campo donde se escribe, ya con la pinta final: misma fuente, mismo
  /// tamaño, mismo color y mismo fondo que va a tener sobre la foto. Escribir
  /// en un campo normal y ver el resultado después es justo lo que no quiere
  /// nadie.
  Widget _campo(AppLocalizations t, FuenteHistoria f, TintaTexto tinta) {
    final tam = _c.tam * f.escala;
    final estilo = TextStyle(
      fontFamily: f.familia,
      fontWeight: f.peso,
      fontSize: tam,
      height: 1.15,
      color: _c.fondo == FondoTexto.solido ? TextoHistoria._sobreFondo(tinta.color) : tinta.color,
    );
    final campo = TextField(
      controller: _ctrl,
      focusNode: _foco,
      autofocus: true,
      maxLines: null,
      textAlign: _c.alineado,
      textCapitalization: TextCapitalization.sentences,
      cursorColor: T.pink,
      style: estilo,
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        isDense: true,
        border: InputBorder.none,
        hintText: t.storyTextHint,
        hintStyle: estilo.copyWith(color: T.white.withValues(alpha: 0.45)),
      ),
    );
    if (_c.fondo == FondoTexto.ninguno) return campo;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: tam * 0.28, vertical: tam * 0.14),
      decoration: BoxDecoration(
        color: _c.fondo == FondoTexto.solido ? tinta.color : T.ink.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(tam * 0.34),
      ),
      child: campo,
    );
  }

  Widget _carruselFuentes() => SizedBox(
    height: 46,
    child: ListView.builder(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: T.s4),
      itemCount: kFuentesHistoria.length,
      itemBuilder: (_, i) {
        final f = kFuentesHistoria[i];
        final activa = _c.fuente == i;
        return GestureDetector(
          onTap: () => setState(() => _c.fuente = i),
          behavior: HitTestBehavior.opaque,
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: activa ? T.white : T.white.withValues(alpha: 0.16),
              borderRadius: T.brFull,
            ),
            child: Text(
              f.nombre,
              style: TextStyle(
                fontFamily: f.familia,
                fontWeight: f.peso,
                fontSize: 16,
                color: activa ? T.ink : T.white,
              ),
            ),
          ),
        );
      },
    ),
  );

  Widget _paletaColor() => SizedBox(
    height: 46,
    child: ListView.builder(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: T.s4),
      itemCount: kTintasTexto.length,
      itemBuilder: (_, i) {
        final t = kTintasTexto[i];
        final activa = _c.tinta == i;
        return GestureDetector(
          onTap: () => setState(() => _c.tinta = i),
          child: Container(
            width: 32,
            height: 32,
            margin: const EdgeInsets.symmetric(horizontal: 5, vertical: 7),
            decoration: BoxDecoration(
              color: t.degradado == null ? t.color : null,
              gradient: t.degradado,
              shape: BoxShape.circle,
              border: Border.all(color: activa ? T.pink : T.white.withValues(alpha: 0.5), width: activa ? 3 : 1.5),
            ),
          ),
        );
      },
    ),
  );

  Widget _filaEfectos(AppLocalizations t) => SizedBox(
    height: 46,
    child: ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: T.s4),
      children: [
        for (final e in EfectoTexto.values)
          GestureDetector(
            onTap: () => setState(() => _c.efecto = e),
            behavior: HitTestBehavior.opaque,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: _c.efecto == e ? T.white : T.white.withValues(alpha: 0.16),
                borderRadius: T.brFull,
              ),
              child: Text(
                switch (e) {
                  EfectoTexto.ninguno => t.storyTextEffectNone,
                  EfectoTexto.sombra => t.storyTextEffectShadow,
                  EfectoTexto.neon => t.storyTextEffectNeon,
                  EfectoTexto.contorno => t.storyTextEffectOutline,
                },
                style: T.label.copyWith(fontSize: 14, color: _c.efecto == e ? T.ink : T.white),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _barraHerramientas(AppLocalizations t) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: T.s4, vertical: T.s2),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _Herramienta(
          icono: Icons.text_fields,
          etiqueta: 'Aa',
          activa: _panel == _Panel.fuentes,
          onTap: () => setState(() => _panel = _panel == _Panel.fuentes ? _Panel.ninguno : _Panel.fuentes),
        ),
        _Herramienta(
          rueda: true,
          etiqueta: t.storyTextColor,
          activa: _panel == _Panel.color,
          onTap: () => setState(() => _panel = _panel == _Panel.color ? _Panel.ninguno : _Panel.color),
        ),
        _Herramienta(
          icono: switch (_c.alineado) {
            TextAlign.left => Icons.format_align_left,
            TextAlign.right => Icons.format_align_right,
            _ => Icons.format_align_center,
          },
          etiqueta: t.storyTextAlign,
          onTap: () => setState(() {
            _c.alineado = switch (_c.alineado) {
              TextAlign.center => TextAlign.left,
              TextAlign.left => TextAlign.right,
              _ => TextAlign.center,
            };
          }),
        ),
        _Herramienta(
          icono: switch (_c.fondo) {
            FondoTexto.ninguno => Icons.format_color_reset,
            FondoTexto.solido => Icons.format_color_fill,
            FondoTexto.translucido => Icons.opacity,
          },
          etiqueta: t.storyTextHighlight,
          activa: _c.fondo != FondoTexto.ninguno,
          onTap: () => setState(() {
            _c.fondo = switch (_c.fondo) {
              FondoTexto.ninguno => FondoTexto.solido,
              FondoTexto.solido => FondoTexto.translucido,
              FondoTexto.translucido => FondoTexto.ninguno,
            };
          }),
        ),
        _Herramienta(
          icono: Icons.auto_awesome,
          etiqueta: t.storyTextEffects,
          activa: _panel == _Panel.efectos,
          onTap: () => setState(() => _panel = _panel == _Panel.efectos ? _Panel.ninguno : _Panel.efectos),
        ),
      ],
    ),
  );

  Widget _accesos(AppLocalizations t) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: T.s4),
    child: Row(
      children: [
        Expanded(child: _Acceso(icono: Icons.alternate_email, texto: t.storyTextMention, onTap: _mencionar)),
        const SizedBox(width: T.s2),
        Expanded(child: _Acceso(icono: Icons.place_outlined, texto: t.storyTextLocation, onTap: _ubicacion)),
      ],
    ),
  );
}

class _Herramienta extends StatelessWidget {
  const _Herramienta({this.icono, required this.etiqueta, this.activa = false, required this.onTap, this.rueda = false});

  final IconData? icono;
  final String etiqueta;
  final bool activa, rueda;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: etiqueta,
    child: GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: activa ? T.white : T.white.withValues(alpha: 0.18),
          gradient: rueda ? const SweepGradient(colors: [T.pink, T.amber, T.lilac, T.pinkOn, T.lilacOn, T.pink]) : null,
        ),
        alignment: Alignment.center,
        child: rueda
            ? Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  color: T.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: activa ? T.ink : Colors.transparent, width: 2),
                ),
              )
            : icono != null
                ? Icon(icono, size: 21, color: activa ? T.ink : T.white)
                : Text(etiqueta, style: T.label.copyWith(color: activa ? T.ink : T.white)),
      ),
    ),
  );
}

class _Acceso extends StatelessWidget {
  const _Acceso({required this.icono, required this.texto, required this.onTap});

  final IconData icono;
  final String texto;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    behavior: HitTestBehavior.opaque,
    child: Container(
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: T.white.withValues(alpha: 0.16), borderRadius: T.brFull),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icono, size: 17, color: T.white),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              texto,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: T.label.copyWith(fontSize: 14, color: T.white),
            ),
          ),
        ],
      ),
    ),
  );
}

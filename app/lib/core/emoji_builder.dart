/// **El mood propio, dibujado.**
///
/// ── Qué es ────────────────────────────────────────────────────────────────
/// El mood de uno es **un cuerpo con volumen** al que se le van pegando
/// accesorios (ojos, boca, gafas, corona, orejas...). No es una cara plana con
/// un fondo detrás, y no cuelga de nada: el cuerpo es la pieza entera.
///
/// Ese cuerpo era siempre una pelota. Ahora hay **veinticuatro formas** —de la
/// calavera al cohete— y la pelota sigue siendo la primera, para que todo lo
/// guardado siga saliendo igual. El catálogo, la
/// regla que las elige (que se reconozcan a 8 px, que es a lo que se pintan en
/// el mapa) y el porqué de cada una están en [_formas].
///
/// ── Por qué vectorial y no una imagen ────────────────────────────────────
/// Lo que se guarda son **datos**, no píxeles: tres enteros y una lista corta.
/// Eso vale ~30 bytes en Firestore (una imagen serían decenas de KB y una
/// subida a Storage), se repinta nítido a cualquier tamaño —160 px en el
/// creador, 20 px en un chip, 24 px en un marcador del mapa— y no depende de la
/// fuente de emojis del dispositivo, que es justo lo que hace que el mismo
/// emoji se vea distinto en cada móvil.
///
/// ── De dónde sale el volumen ─────────────────────────────────────────────
/// De cinco capas, todas con `CustomPainter`:
///  1. **sombra proyectada** debajo, desplazada y difuminada — es lo que
///     despega la bola del fondo;
///  2. **degradado radial** con el foco arriba a la izquierda: claro donde da
///     la luz, oscuro en el terminador de abajo a la derecha;
///  3. **luz rebotada** en el borde inferior derecho (un arco claro pegado al
///     canto): sin ella la bola parece un disco con un degradado;
///  4. **brillo especular** pequeño y duro arriba a la izquierda, más un
///     destello secundario;
///  5. cada accesorio con su **degradado propio y su sombra sobre la bola**.
///
/// Y lo que lo remata: los accesorios **se curvan con la bola**. Todo se
/// dibuja en coordenadas planas (`u`, `v` = arco sobre la superficie) y se
/// proyecta con `_p`, la parametrización esférica ortográfica. Un ojo cerca del
/// borde se estrecha, una boca ancha se arquea: eso es lo que vende el 3D.
///
/// ── Tamaño mini ──────────────────────────────────────────────────────────
/// El mismo dibujo se pinta a 160 px en el creador y a ~20 px en un chip. A 20 px
/// los destellos secundarios, el rubor o las chispas son ruido de un píxel, así
/// que hay **dos umbrales** (`_Ctx`): por debajo de 30 px se pintan sólo
/// los accesorios que cambian la silueta (gafas, corona, gorros, orejas,
/// auriculares) y se quitan los difuminados; por encima de 44 px entra todo.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'emojis3d.dart';
import 'tokens.dart';

// ── Cuántas opciones hay de cada cosa ──────────────────────────────────────
// Son constantes públicas porque las usa el creador (para pintar el menú) y
// `EmojiComp.fromMap` (para no aceptar un índice que no existe).
const kEmojiTonos = 10;
const kEmojiOjos = 12;
const kEmojiBocas = 11;
const kEmojiExtras = 12;

/// Cuántas **formas de base** hay. Es la pieza nueva: el mood ya no es siempre
/// una pelota. Ver [_formas] para el catálogo y el porqué de cada una.
const kEmojiFormas = 24;

/// Tope de accesorios a la vez. Con más, la bola desaparece debajo de sus
/// adornos y a 20 px en un chip no se distingue un mood de otro.
const kEmojiMaxExtras = 3;

/// Colores de la bola. Los ocho primeros son **los de antes y en el mismo
/// orden**: los índices ya guardados en `users.moodPropio` tienen que seguir
/// dando la misma bola. Los tres pastel (5, 6, 7) sí se han saturado un punto,
/// porque un pastel con degradado radial encima se queda en gris.
const _tonos = <Color>[
  Color(0xFFFFC93C), // amarillo emoji
  Color(0xFFFFC59B), // piel clara
  Color(0xFFE8A87C),
  Color(0xFFC98357),
  Color(0xFF8D5524), // piel oscura
  Color(0xFFFF6FA5), // rosa moodi
  Color(0xFFA98BFF), // lila
  Color(0xFF6FC0FF), // azul
  Color(0xFF3ED598), // verde
  Color(0xFFFF8A3D), // ámbar
];

/// La composición de una bola: **tres índices y una lista corta**. Nada más.
///
/// Se guarda con claves de una letra (`t`, `o`, `b`, `x`) a propósito: este
/// mapa viaja dentro de `users.moodPropio`, que se lee en cada consulta de
/// Cerca y de cada persona del mapa. Las claves largas costarían más que los
/// datos.
///
/// Las claves `c` (forma de la cara) y `f` (fondo) del modelo anterior **ya no
/// se escriben ni se leen**: significaban otra cosa y los documentos viejos que
/// las llevan se ignoran. La forma de ahora es `s`, una clave nueva y sin
/// pasado, escrita **sólo cuando no es la pelota**: ver [toMap].
@immutable
class EmojiComp {
  const EmojiComp({
    this.forma = 0,
    this.tono = 0,
    this.ojos = 0,
    this.boca = 0,
    this.extras = const <int>[],
  });

  /// **La forma de base** (0..`kEmojiFormas`-1). 0 es la pelota de siempre, y
  /// por eso es el valor por defecto: un `EmojiComp()` sin nada sigue siendo
  /// exactamente la misma bola que antes de que existieran las formas.
  final int forma;

  /// Color del cuerpo (0..`kEmojiTonos`-1).
  final int tono;
  final int ojos, boca;

  /// Accesorios, en el orden en que se tocaron. Se pintan siempre en el orden
  /// del catálogo, no en este: el resultado no puede depender de en qué orden
  /// se hayan ido tocando.
  final List<int> extras;

  EmojiComp copyWith({int? forma, int? tono, int? ojos, int? boca, List<int>? extras}) => EmojiComp(
    forma: forma ?? this.forma,
    tono: tono ?? this.tono,
    ojos: ojos ?? this.ojos,
    boca: boca ?? this.boca,
    extras: extras ?? this.extras,
  );

  /// Pone o quita un accesorio. Al pasar del tope se va el más antiguo, en vez
  /// de no hacer nada: un toque que no responde se lee como que la app falla.
  EmojiComp conExtra(int i) {
    final l = List<int>.from(extras);
    if (l.remove(i)) return copyWith(extras: l);
    l.add(i);
    while (l.length > kEmojiMaxExtras) {
      l.removeAt(0);
    }
    return copyWith(extras: l);
  }

  bool tieneExtra(int i) => extras.contains(i);

  /// La forma va en `s` (de *silueta*) y **sólo si no es la bola**.
  ///
  /// No reutiliza la `c` del modelo antiguo —«forma de la cara»— a propósito:
  /// hay documentos guardados con una `c` que significaba otra cosa, y darle
  /// ahora un significado nuevo cambiaría el dibujo de moods que ya existen.
  /// Escribir `s` sólo cuando hace falta deja el apunte de una bola **byte a
  /// byte como estaba**: este mapa viaja en cada consulta de Cerca y del mapa.
  Map<String, dynamic> toMap() => {
    if (forma != 0) 's': forma,
    't': tono,
    'o': ojos,
    'b': boca,
    'x': extras,
  };

  /// Devuelve `null` si no hay composición. Los índices se **saturan** al
  /// catálogo en vez de rechazarse: si algún día se quita una pieza, los moods
  /// ya guardados con ella tienen que seguir pintando una bola, no un hueco.
  static EmojiComp? fromMap(Object? raw) {
    if (raw is! Map) return null;
    int leer(String k, int max) {
      final v = raw[k];
      final n = v is num ? v.toInt() : 0;
      return n < 0 ? 0 : (n >= max ? max - 1 : n);
    }

    final x = <int>[];
    final rx = raw['x'];
    if (rx is List) {
      for (final e in rx) {
        if (e is num) {
          final n = e.toInt();
          if (n >= 0 && n < kEmojiExtras && !x.contains(n)) x.add(n);
        }
        if (x.length >= kEmojiMaxExtras) break;
      }
    }
    return EmojiComp(
      // Sin `s` (todos los moods de antes) sale 0: la bola. Nada que migrar.
      forma: leer('s', kEmojiFormas),
      tono: leer('t', kEmojiTonos),
      ojos: leer('o', kEmojiOjos),
      boca: leer('b', kEmojiBocas),
      extras: x,
    );
  }

  /// «Sorpréndeme». Existe para **descubrir las piezas**: nadie recorre cuatro
  /// pestañas a mano para ver qué hay, pero todo el mundo toca el dado.
  /// Los accesorios salen con cuentagotas (0, 1 o 2) porque tres a la vez es la
  /// excepción, no lo normal.
  static EmojiComp aleatorio([math.Random? rnd]) {
    final r = rnd ?? math.Random();
    final n = r.nextInt(3);
    final x = <int>[];
    while (x.length < n) {
      final e = r.nextInt(kEmojiExtras);
      if (!x.contains(e)) x.add(e);
    }
    return EmojiComp(
      forma: r.nextInt(kEmojiFormas),
      tono: r.nextInt(kEmojiTonos),
      ojos: r.nextInt(kEmojiOjos),
      boca: r.nextInt(kEmojiBocas),
      extras: x,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is EmojiComp &&
      other.forma == forma &&
      other.tono == tono &&
      other.ojos == ojos &&
      other.boca == boca &&
      other.extras.length == extras.length &&
      other.extras.every(extras.contains);

  @override
  int get hashCode => Object.hash(forma, tono, ojos, boca, Object.hashAllUnordered(extras));
}

/// **El color de un mood propio sale de su bola.**
///
/// Un mood inventado ya no hereda el color de ningún mood de familia: no cuelga
/// de nada, es suyo. Así que el chip que lo pinta —en Home, en Cerca, en el
/// perfil— se tiñe del color de la bola que compuso su dueño, con la misma
/// gramática que usan los chips de los seis moods (`soft` de fondo, `solid` de
/// borde, `on` para el texto) para que se lean como la misma clase de cosa.
///
/// Los tres colores se derivan del único que hay, el de la bola: uno lavado
/// hacia el blanco para el fondo, el propio para el borde y uno hundido hacia
/// la tinta para el texto —que es lo que le da contraste suficiente sobre el
/// fondo lavado—.
@immutable
class ColoresBola {
  const ColoresBola(this.solid, this.soft, this.on);

  final Color solid, soft, on;
}

/// **El color de la bola, con cuerpo para llenar una tarjeta grande.**
///
/// Un tono vale para una bola de 40 px y se queda corto para un fondo de media
/// pantalla: el hueso de una calavera da un melocotón lavado, y un gris deja la
/// tarjeta con cara de app apagada. En pequeño no se nota porque el color
/// ocupa poco; en grande, el color ES la pantalla.
///
/// No se cambia de color: se le sube el pulso. Se sube la saturación hasta un
/// mínimo y se baja el brillo si viene disparado, así que sigue siendo el suyo
/// —un hueso da un melocotón de verdad, no un rosa— pero deja de parecer
/// desteñido. Un tono que ya viene fuerte no se toca.
Color conCuerpo(Color c) {
  final h = HSLColor.fromColor(c);
  return h
      .withSaturation(math.max(h.saturation, 0.52))
      .withLightness(math.min(h.lightness, 0.68))
      .toColor();
}

ColoresBola coloresDeBola(EmojiComp c) {
  // **El tono, pasado por el filtro de la FORMA**, que es el mismo paso que da
  // el pintor antes de dibujar el cuerpo. Sin el, esto devolvia el color que se
  // ELIGIO y no el que se VE: una calavera tira a hueso y un fantasma a sabana
  // aunque el tono elegido sea el rosa, asi que la tarjeta del mood salia de un
  // color que no estaba en ninguna parte de la pantalla.
  //
  // El dueno dio con ello preguntando dos veces seguidas: <<este color de donde
  // sale?>> y, cuando le dije que de su bola, <<pero el tono de bola de donde
  // sale?>>. Salia de su bola a medias, que es la peor respuesta posible.
  final base = _formas[c.forma.clamp(0, kEmojiFormas - 1)].tinte(_tonos[c.tono]);
  return ColoresBola(base, _clara(base, 0.86), _oscura(base, 0.62));
}

/// La bola, pintada. **Este es el widget que usa el resto de la app**:
/// `EmojiMood(comp, size: 22)` y ya.
class EmojiMood extends StatelessWidget {
  const EmojiMood(this.comp, {super.key, this.size = 40});

  final EmojiComp comp;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: CustomPaint(painter: _EmojiPainter(comp)),
  );
}

class _EmojiPainter extends CustomPainter {
  _EmojiPainter(this.comp);

  final EmojiComp comp;

  @override
  void paint(Canvas canvas, Size size) {
    // Todo el dibujo está pensado en 100×100 y se escala aquí. Es lo que hace
    // que la misma pieza valga para 20 px y para 160 px sin tocar un número.
    canvas.save();
    canvas.scale(size.width / 100, size.height / 100);
    _pinta(canvas, comp, _Ctx(size.width, _formas[comp.forma.clamp(0, kEmojiFormas - 1)]));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _EmojiPainter old) => old.comp != comp;
}

/// Cuánto detalle cabe al tamaño al que se está pintando.
///
/// No es una optimización: es legibilidad. A 20 px un destello de 2 px de la
/// caja 100×100 mide 0,4 px —o sea, una mancha gris— y cuatro chispas alrededor
/// convierten la bola en un borrón. Así que por debajo de 30 px la bola se
/// queda en lo que se lee (cuerpo, ojos, boca y los accesorios que cambian la
/// silueta) y por encima de 44 px entra todo.
class _Ctx {
  _Ctx(double px, this.forma)
    : mini = px < 30,
      completo = px >= 44;

  /// Chip, fila de Cerca, marcador del mapa.
  final bool mini;

  /// Creador y vista previa: destellos secundarios y brillo de barniz.
  final bool completo;

  /// La forma de base que se está pintando. Va aquí y no en cada llamada
  /// porque la necesitan los accesorios (para recortar su sombra al cuerpo de
  /// verdad, que ya no es siempre un círculo) y no vale la pena un parámetro
  /// más en veinte firmas.
  final _Forma forma;
}

// ── Geometría de la esfera ─────────────────────────────────────────────────

/// Centro y radio de la bola dentro de la caja 100×100. El centro está por
/// encima de la mitad para dejar sitio abajo a la **sombra proyectada**, que es
/// parte del dibujo y no un extra: sin ella la bola flota.
const _cx = 50.0, _cy = 45.0, _radio = 34.0;
const _centro = Offset(_cx, _cy);

/// Proyección de un punto de la superficie.
///
/// `u` y `v` son **arco sobre la bola** (no píxeles de pantalla): (0,0) es el
/// punto que mira de frente, `u` avanza hacia la derecha por el ecuador y `v`
/// hacia abajo por el meridiano. Se proyecta como una esfera vista de frente,
/// así que lo que se dibuja lejos del centro se estrecha solo. Ahí está la
/// curvatura: no se falsea con una deformación global, sale de la geometría.
Offset _p(double u, double v) {
  final th = u / _radio, ph = v / _radio;
  return Offset(_cx + _radio * math.sin(th) * math.cos(ph), _cy + _radio * math.sin(ph));
}

/// Path por los puntos ya proyectados de una curva cuadrática plana.
///
/// Se muestrea y se une con rectas en vez de proyectar los tres puntos de
/// control: la proyección no es lineal, y con sólo tres puntos la curva se
/// pegaría a la cuerda en vez de seguir la bola.
Path _arco(double u0, double v0, double u1, double v1, double comba, {int n = 18}) {
  final cu = (u0 + u1) / 2, cv = (v0 + v1) / 2 + comba;
  final p = Path();
  for (var k = 0; k <= n; k++) {
    final t = k / n, s = 1 - t;
    final u = s * s * u0 + 2 * s * t * cu + t * t * u1;
    final v = s * s * v0 + 2 * s * t * cv + t * t * v1;
    final o = _p(u, v);
    k == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
  }
  return p;
}

/// La región entre dos arcos: un labio de arriba y otro de abajo. Es la forma
/// de una boca abierta, de una fila de dientes y del cristal de unas gafas.
Path _entreArcos(double u0, double u1, double v, double combaArriba, double combaAbajo) {
  final p = _arco(u0, v, u1, v, combaArriba);
  // El segundo arco vuelve al punto de partida, así que la figura cierra sola.
  p.extendWithPath(_arco(u1, v, u0, v, combaAbajo), Offset.zero);
  return p..close();
}

/// **Pega un dibujo a la bola.** El dibujo se hace centrado en el origen, en
/// coordenadas planas, y esto lo lleva a su sitio, lo estrecha según la
/// curvatura que le toca y lo ladea hacia el borde. Es lo que hace que el ojo
/// derecho no sea un calco del izquierdo.
void _pegado(Canvas c, double u, double v, void Function(Canvas) dibuja) {
  final th = u / _radio, ph = v / _radio;
  final o = _p(u, v);
  c.save();
  c.translate(o.dx, o.dy);
  c.rotate(th * ph * 0.85);
  c.scale(math.cos(th).clamp(0.35, 1.0), math.cos(ph).clamp(0.35, 1.0));
  dibuja(c);
  c.restore();
}

// ── Pintura ────────────────────────────────────────────────────────────────

const _tinta = Color(0xFF241F2E);
const _blanco = Color(0xFFFFFFFF);

Paint _relleno(Color c) => Paint()
  ..color = c
  ..isAntiAlias = true;

Paint _trazo(Color c, double w, [StrokeCap cap = StrokeCap.round]) => Paint()
  ..color = c
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeCap = cap
  ..strokeJoin = StrokeJoin.round
  ..isAntiAlias = true;

Color _clara(Color c, double f) => Color.lerp(c, _blanco, f)!;
Color _oscura(Color c, double f) => Color.lerp(c, const Color(0xFF120C1A), f)!;

/// Degradado de volumen para cualquier pieza redonda (la bola, un ojo, una
/// perla, un pompón): claro hacia la luz, oscuro en el lado opuesto.
Paint _volumen(Rect r, Color base, {double luz = 0.55, double sombra = 0.42}) => Paint()
  ..isAntiAlias = true
  ..shader = RadialGradient(
    center: const Alignment(-0.42, -0.48),
    radius: 0.98,
    colors: [_clara(base, luz), _clara(base, luz * 0.22), base, _oscura(base, sombra)],
    stops: const [0.0, 0.28, 0.62, 1.0],
  ).createShader(r);

void _pinta(Canvas c, EmojiComp e, _Ctx d) {
  final f = d.forma;
  // El tono elegido, pasado por el filtro de la forma: una calavera tira a
  // hueso y un fantasma a sábana **aunque el tono sea el rosa**, porque si no
  // dejan de leerse como lo que son. Las demás formas se quedan con el color
  // tal cual (una estrella rosa o una llama azul son parte de la gracia).
  final base = f.tinte(_tonos[e.tono]);
  f.pintaCuerpo(c, base, d);

  // La cara y todo lo que se pega a ella se dibujan SIEMPRE en el mismo sitio
  // —la esfera de referencia— y es esta matriz la que los mete dentro de la
  // forma que toque: encogidos y subidos para el cráneo, corridos a la
  // izquierda para el cuerno de la luna, bajados para la llama. Así ni los
  // ojos, ni las bocas, ni los doce accesorios saben que existen las formas.
  // Para la bola la matriz es la identidad: se dibuja exactamente igual que
  // antes, pixel a pixel.
  c.save();
  c.transform(f.matriz.storage);

  // El rubor va DEBAJO de ojos y boca: son mejillas, no una pegatina.
  if (e.tieneExtra(3) && !d.mini) _rubor(c, base);

  // Lo que la forma pone DETRÁS de la cara: las cuencas de la calavera, que
  // tienen que quedar debajo de los ojos para que cualquier par de ojos —hasta
  // los de corazón— se lean como asomando por el agujero.
  f.bajoCara?.call(c, base, d);

  _pintaOjos(c, e.ojos, d);
  _pintaBoca(c, e.boca, d);

  // El resto de accesorios, encima y **siempre en el mismo orden**, no en el
  // que se tocaron: el resultado no puede depender de por dónde empezaste.
  for (final i in _ordenExtras) {
    if (!e.tieneExtra(i)) continue;
    if (d.mini && !_extraGrande(i)) continue;
    _pintaExtra(c, i, base, d);
  }
  c.restore();
}

/// El orden en que se apilan los accesorios, **de atrás hacia delante**. No es
/// el del catálogo: es el que tiene sentido físico. Lo que flota alrededor va
/// al fondo; luego lo que sale de la bola (orejas); luego lo que se pone encima
/// (gorros y corona, y la corona sobre el gorro); y por último lo que se apoya
/// en la cara (auriculares y gafas), que tapa a todo lo demás.
///
/// El 3 (rubor) no está: se pinta antes que los ojos, debajo de todo.
const _ordenExtras = <int>[5, 7, 4, 6, 2, 10, 8, 11, 1, 9, 0];

/// Accesorios que **cambian la silueta** y por eso sobreviven al tamaño mini:
/// a 20 px unas gafas o una corona siguen contando quién eres; una lágrima o
/// unas chispas son tres píxeles de nada.
bool _extraGrande(int i) => i == 0 || i == 1 || i == 8 || i == 9 || i == 10 || i == 11;

/// El cuerpo de la bola: sombra, degradado, luz rebotada y brillo.
void _pintaBola(Canvas c, Color base, _Ctx d) {
  final r = Rect.fromCircle(center: _centro, radius: _radio);

  // 1 · Sombra proyectada. Desplazada a la derecha —la luz viene de arriba a
  // la izquierda— y aplastada: es una elipse en el suelo, no un círculo.
  final sombra = Paint()
    ..color = const Color(0xFF2A1B3D).withValues(alpha: d.mini ? 0.16 : 0.24)
    ..isAntiAlias = true;
  if (!d.mini) sombra.maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.5);
  c.drawOval(Rect.fromCenter(center: const Offset(53, 85), width: 52, height: 12), sombra);

  // 2 · El cuerpo.
  c.drawCircle(_centro, _radio, _volumen(r, base, luz: 0.62, sombra: 0.46));

  c.save();
  c.clipPath(Path()..addOval(r));

  // 3 · Luz rebotada del suelo en el canto de abajo a la derecha. Sin este
  // arco claro pegado al borde, el degradado solo se lee como un disco
  // sombreado; con él, la bola tiene canto y por tanto grosor.
  final rebote = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = d.mini ? 4 : 6
    ..color = _clara(base, 0.5).withValues(alpha: 0.62)
    ..isAntiAlias = true;
  if (!d.mini) rebote.maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
  c.drawCircle(const Offset(_cx + 5, _cy + 6), _radio - 1.5, rebote);

  // 4 · Barniz: una franja clara en la mitad de arriba. Es lo que separa una
  // bola de plástico de una bola de fieltro.
  if (d.completo) {
    c.drawOval(
      Rect.fromCenter(center: const Offset(_cx - 3, _cy - 16), width: 52, height: 30),
      Paint()
        ..isAntiAlias = true
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_blanco.withValues(alpha: 0.30), _blanco.withValues(alpha: 0.0)],
        ).createShader(Rect.fromCenter(center: const Offset(_cx - 3, _cy - 16), width: 52, height: 30)),
    );
  }
  c.restore();

  // 5 · Brillo especular: pequeño, duro y ladeado. El punto de luz.
  _ovalGirado(c, const Offset(_cx - 13, _cy - 16), 15, 10, -0.5, _relleno(_blanco.withValues(alpha: 0.85)));
  if (d.completo) {
    c.drawCircle(const Offset(_cx - 21, _cy - 4), 2.6, _relleno(_blanco.withValues(alpha: 0.55)));
  }
}

void _ovalGirado(Canvas c, Offset centro, double w, double h, double giro, Paint p) {
  c.save();
  c.translate(centro.dx, centro.dy);
  c.rotate(giro);
  c.drawOval(Rect.fromCenter(center: Offset.zero, width: w, height: h), p);
  c.restore();
}

// ── LAS FORMAS DE BASE ─────────────────────────────────────────────────────
//
// «En crea tu mood pon distintas caras, no sólo la redonda: una calavera, etc.»
//
// ── La regla que las elige ────────────────────────────────────────────────
// Una forma sólo entra si **se reconoce por su silueta a 8 px**, que es a lo
// que acaba dibujándose una insignia del mapa (ver `radar.dart`: la chapa mide
// 22-46 px y el dibujo va al 50 %). Ahí dentro no se ve una expresión, ni un
// color, ni un accesorio: se ve un contorno. Por eso son siluetas que no se
// parecen entre sí —círculo, cráneo, sábana, corazón, estrella, cuerno,
// llama, rayo, pico, cola...— y no veinticuatro variantes de óvalo.
//
// ── Y por qué ESTAS siete ─────────────────────────────────────────────────
// Porque cada una dice algo que la gente de esta app ya quiere decir, y que la
// bola no sabía decir:
//   0 **bola** — la de siempre. Es el 0 para que todo lo guardado siga igual.
//   1 **calavera** — la que pidió el dueño. Es el "after", la resaca, el "estoy
//     muerto". La única expresión que la bola no podía dar.
//   2 **fantasma** — "no molestar", "paso de todo", "hoy no estoy". El mood que
//     dice que no estás es justo el que más se pone.
//   3 **corazón** — "quiero conocer gente", que es el mood central del producto.
//   4 **estrella** — "buen rollo", el día bueno. La silueta más legible de las
//     siete a tamaño mini.
//   5 **luna** — "relax". El mood `relax` de la app ya es una luna (🌙), así que
//     la forma y el color hablan de lo mismo.
//   6 **llama** — "fiesta". La otra mitad de la noche.
//   7 **gota** · 8 **flor** · 9 **nube** · 10 **gema** · 11 **hoja** — las cinco
//     que pidio el dueno despues. Elegidas por SILUETA y no por tema: se
//     distinguen de las siete anteriores y entre ellas a tamano de chip, que es
//     donde una forma se juega la vida. Una sexta que fuera <<circulo con
//     algo>> no habria anadido nada.
//   12 **galleta** · 13 **montana** · 14 **rayo** · 15 **bocadillo** ·
//   16 **seta** · 17 **cohete** · 18 **cactus** · 19 **casa** · 20 **pin** ·
//   21 **pez** · 22 **chispa** · 23 **cucurucho** — la tercera tanda, otra vez
//     por peticion del dueno (<<mas formas>>), y otra vez elegidas por
//     CONTORNO: esquinas, un zigzag, un pico de bocadillo, un tallo, una cola,
//     cuatro puntas curvas. Ninguna es <<un circulo con algo>>, que es lo que
//     habria hecho el catalogo mas largo sin hacerlo mas variado.
//
// ── Qué NO son ───────────────────────────────────────────────────────────
// No son dibujos nuevos: son **una silueta y una matriz**. El cuerpo se pinta
// con el mismo degradado de volumen, la misma sombra proyectada y la misma luz
// rebotada que la bola; la cara, la boca y los doce accesorios son exactamente
// los de antes, metidos dentro de la forma por `matriz`. Añadir una forma es
// añadir un `Path` y dos números, no reescribir el catálogo de piezas.

/// Una forma de base.
class _Forma {
  _Forma(
    this._silueta, {
    this.escalaCara = 1.0,
    this.desplazaCara = Offset.zero,
    Color Function(Color)? tinte,
    this.bajoCara,
    this.sobreCuerpo,
    this.anchoSombra = 0.74,
  }) : tinte = tinte ?? _mismoColor;

  final Path Function() _silueta;

  /// Cuánto encoge la cara y a dónde se mueve, respecto del centro de la
  /// esfera. Es lo único que hace falta tocar para que unos ojos que se dibujan
  /// siempre igual caigan dentro de un cráneo o en el cuerno de una luna.
  final double escalaCara;
  final Offset desplazaCara;

  /// El tono elegido, corregido por la forma. Ver el comentario de `_pinta`.
  final Color Function(Color) tinte;

  /// Detalle propio de la forma, **debajo** de la cara y en sus coordenadas.
  final void Function(Canvas, Color, _Ctx)? bajoCara;

  /// Detalle propio de la forma **sobre el cuerpo**, recortado a él, antes de
  /// la cara: el corazón de la llama.
  final void Function(Canvas, Color, _Ctx)? sobreCuerpo;

  /// Ancho de la sombra proyectada, en fracción del ancho del cuerpo.
  final double anchoSombra;

  static Color _mismoColor(Color c) => c;

  // Los tres caminos se calculan **una vez** y se quedan: son formas fijas para
  // toda la vida de la app, y `Path.combine` o invertir una matriz en cada
  // repintado de cada chip de una lista que se desplaza sí se nota.
  Path? _cuerpoCache;
  Path get cuerpo => _cuerpoCache ??= _silueta();

  Matrix4? _matrizCache;
  Matrix4 get matriz =>
      _matrizCache ??= Matrix4.identity()
        ..translateByDouble(_cx + desplazaCara.dx, _cy + desplazaCara.dy, 0, 1)
        ..scaleByDouble(escalaCara, escalaCara, 1, 1)
        ..translateByDouble(-_cx, -_cy, 0, 1);

  Path? _recorteCache;

  /// El cuerpo **visto desde las coordenadas de la cara**. Es a lo que hay que
  /// recortar la sombra de un accesorio: los accesorios ya se dibujan dentro de
  /// [matriz], así que recortarlos con el cuerpo tal cual los cortaría por
  /// donde no es.
  Path get recorte => _recorteCache ??= cuerpo.transform(Matrix4.inverted(matriz).storage);

  /// El cuerpo, con su volumen. La bola tiene su propia rutina —la de siempre,
  /// intacta— porque sus cuatro capas están puestas a mano sobre un círculo y
  /// cualquier "generalización" le habría movido el brillo.
  void pintaCuerpo(Canvas c, Color base, _Ctx d) {
    if (identical(this, _formas[0])) {
      _pintaBola(c, base, d);
      return;
    }
    _pintaCuerpoForma(c, this, base, d);
  }
}

/// El cuerpo de una forma que no es la bola: las mismas cinco capas, pero
/// deducidas de su silueta en vez de escritas a mano sobre un círculo.
void _pintaCuerpoForma(Canvas c, _Forma f, Color base, _Ctx d) {
  final p = f.cuerpo;
  final b = p.getBounds();

  // 1 · Sombra proyectada: una elipse en el suelo, debajo de la silueta y
  // corrida a la derecha, igual que la de la bola.
  final sombra = Paint()
    ..color = const Color(0xFF2A1B3D).withValues(alpha: d.mini ? 0.16 : 0.24)
    ..isAntiAlias = true;
  if (!d.mini) sombra.maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.5);
  c.drawOval(
    Rect.fromCenter(
      center: Offset(b.center.dx + 3, math.min(b.bottom + 5, 87)),
      width: b.width * f.anchoSombra,
      height: 11,
    ),
    sombra,
  );

  // 2 · El cuerpo.
  c.drawPath(p, _volumen(b, base, luz: 0.62, sombra: 0.46));

  c.save();
  c.clipPath(p);

  // 3 · Luz rebotada en el canto de abajo a la derecha. En la bola es un
  // círculo desplazado; aquí es **la propia silueta desplazada**, que es la
  // misma idea sin suponer que el cuerpo sea redondo.
  final rebote = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = d.mini ? 4 : 6
    ..color = _clara(base, 0.5).withValues(alpha: 0.62)
    ..isAntiAlias = true;
  if (!d.mini) rebote.maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
  c.drawPath(p.shift(const Offset(4, 5)), rebote);

  f.sobreCuerpo?.call(c, base, d);

  if (d.completo) {
    // 4 · Barniz.
    final barniz = Rect.fromCenter(
      center: Offset(b.center.dx - 3, b.top + b.height * 0.20),
      width: b.width * 0.60,
      height: b.height * 0.32,
    );
    c.drawOval(
      barniz,
      Paint()
        ..isAntiAlias = true
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_blanco.withValues(alpha: 0.26), _blanco.withValues(alpha: 0.0)],
        ).createShader(barniz),
    );
  }

  // 5 · Brillo especular. Va DENTRO del recorte —a diferencia de la bola, donde
  // no hacía falta— porque en una estrella o en una luna el punto de luz
  // calculado sobre la caja puede caer fuera de la silueta, y un destello
  // flotando al lado del dibujo se lee como un fallo.
  _ovalGirado(
    c,
    Offset(b.left + b.width * 0.27, b.top + b.height * 0.24),
    b.width * 0.21,
    b.height * 0.14,
    -0.5,
    _relleno(_blanco.withValues(alpha: 0.82)),
  );
  c.restore();
}

// ── Las siluetas ───────────────────────────────────────────────────────────

/// Cráneo redondo + mandíbula más estrecha. La unión de las dos es lo que se
/// reconoce a 8 px: un círculo con una barbilla cuadrada colgando.
Path _siluetaCalavera() => Path.combine(
  PathOperation.union,
  Path()..addOval(Rect.fromCenter(center: const Offset(50, 40), width: 66, height: 62)),
  Path()..addRRect(
    RRect.fromRectAndCorners(
      const Rect.fromLTRB(33, 56, 67, 78),
      topLeft: const Radius.circular(4),
      topRight: const Radius.circular(4),
      bottomLeft: const Radius.circular(13),
      bottomRight: const Radius.circular(13),
    ),
  ),
);

/// Las cuencas y el agujero de la nariz. Se pintan **debajo** de los ojos, en
/// las coordenadas de la cara, así que cualquier par de ojos —canicas,
/// corazones, espirales— queda asomando por el agujero en vez de pegado encima
/// de un hueso liso. Son también lo que hace que la calavera siga siendo una
/// calavera a tamaño de mapa, cuando ya no se distingue la expresión.
void _cuencasCalavera(Canvas c, Color base, _Ctx d) {
  final hueco = Paint()
    ..isAntiAlias = true
    ..shader = const RadialGradient(
      center: Alignment(-0.3, -0.4),
      radius: 1.0,
      colors: [Color(0xFF453B52), Color(0xFF16111F)],
    ).createShader(const Rect.fromLTRB(20, 22, 80, 56));
  for (final u in [-_ojoU, _ojoU]) {
    _pegado(c, u, _ojoV, (k) {
      k.drawOval(Rect.fromCenter(center: const Offset(0, 0.5), width: 23, height: 22), hueco);
    });
  }
  // La nariz: un corazón del revés, que es la forma real del hueco nasal y
  // además el guiño que hace que la calavera no dé miedo.
  _pegado(c, 0, 4, (k) {
    k.save();
    k.rotate(math.pi);
    k.drawPath(_corazon(Offset.zero, 5.4), hueco);
    k.restore();
  });
}

/// Sábana: cúpula ancha arriba y tres ondas abajo. Las ondas son la firma —sin
/// ellas es un óvalo— y por eso son grandes: a 8 px una onda pequeña se alisa.
Path _siluetaFantasma() {
  final p = Path()..moveTo(19, 68);
  p.lineTo(19, 42);
  p.cubicTo(19, 14, 81, 14, 81, 42);
  p.lineTo(81, 68);
  p.quadraticBezierTo(79, 82, 71, 79);
  p.quadraticBezierTo(65, 77, 61, 69);
  p.quadraticBezierTo(56, 79, 50, 79);
  p.quadraticBezierTo(44, 79, 39, 69);
  p.quadraticBezierTo(35, 77, 29, 79);
  p.quadraticBezierTo(21, 82, 19, 68);
  return p..close();
}

/// Llama: una gota con la punta arriba y una lengua que se despega a la
/// izquierda, que es lo que la distingue de una gota de agua puesta del revés.
Path _siluetaLlama() {
  final p = Path()..moveTo(56, 3);
  p.cubicTo(58, 26, 80, 33, 80, 51);
  p.cubicTo(80, 71, 66, 83, 50, 83);
  p.cubicTo(33, 83, 19, 71, 19, 52);
  p.cubicTo(19, 41, 26, 37, 30, 26);
  // La lengua pequeña: baja al valle y vuelve a subir. Es lo que distingue una
  // llama de una gota de agua puesta del revés, y por eso el valle es HONDO —
  // con un mordisco pequeño, a tamaño de mapa se alisaba y quedaba una gota.
  p.cubicTo(33, 35, 38, 38, 41, 33);
  p.cubicTo(46, 27, 50, 18, 56, 3);
  return p..close();
}

/// El corazón de la llama: la misma forma, más pequeña y más clara. Sólo en
/// grande — a tamaño de chip es una mancha que ensucia la silueta.
void _corazonLlama(Canvas c, Color base, _Ctx d) {
  if (!d.completo) return;
  final p = Path()
    ..moveTo(50, 32)
    ..cubicTo(62, 46, 68, 53, 68, 61)
    ..cubicTo(68, 72, 60, 78, 50, 78)
    ..cubicTo(40, 78, 32, 72, 32, 61)
    ..cubicTo(32, 51, 43, 45, 50, 32)
    ..close();
  c.drawPath(
    p,
    Paint()
      ..isAntiAlias = true
      ..color = _clara(base, 0.62).withValues(alpha: 0.42)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
  );
}

/// Corazón. Se dibuja a mano y no con [_corazon] —el que usan los ojos y el
/// beso— **por las cotas**: aquél coloca los puntos de control muy por fuera de
/// la curva, y `getBounds` devuelve la caja de los controles, no la del dibujo.
/// Eso no importa en un ojo de 8 px, pero aquí decide el degradado de volumen y
/// el ancho de la sombra, y salía un corazón pequeño con una sombra de bola.
Path _siluetaCorazon() => Path()
  ..moveTo(50, 80)
  ..cubicTo(18, 58, 12, 41, 12, 30)
  ..cubicTo(12, 16, 30, 9, 42, 20)
  ..cubicTo(46, 24, 48, 27, 50, 31)
  ..cubicTo(52, 27, 54, 24, 58, 20)
  ..cubicTo(70, 9, 88, 16, 88, 30)
  ..cubicTo(88, 41, 82, 58, 50, 80)
  ..close();

/// Cuerno de luna: un círculo al que otro le muerde el lado derecho. Se abre
/// hacia la derecha y no hacia arriba porque así el hueco de la cara queda
/// centrado en vertical, que es donde caen los ojos y la boca.
Path _siluetaLuna() => Path.combine(
  PathOperation.difference,
  Path()..addOval(Rect.fromCircle(center: const Offset(50, 45), radius: 35)),
  Path()..addOval(Rect.fromCircle(center: const Offset(78, 45), radius: 34)),
);

/// Gota. La punta arriba y la tripa abajo, que es como cae una de verdad.
Path _siluetaGota() => Path()
  ..moveTo(50, 9)
  ..cubicTo(50, 9, 83, 43, 83, 56)
  ..cubicTo(83, 73, 68, 85, 50, 85)
  ..cubicTo(32, 85, 17, 73, 17, 56)
  ..cubicTo(17, 43, 50, 9, 50, 9)
  ..close();

/// Flor de seis pétalos. Seis óvalos y un corazón, todo en UN camino: con el
/// relleno por defecto los solapes se funden solos, así que no hace falta
/// combinar seis caminos uno a uno.
Path _siluetaFlor() {
  final c = Path();
  for (var i = 0; i < 6; i++) {
    final a = i * math.pi / 3 - math.pi / 2;
    c.addOval(Rect.fromCircle(
      center: Offset(50 + 25 * math.cos(a), 45 + 25 * math.sin(a)),
      radius: 14,
    ));
  }
  // El corazon, mas chico que los petalos y sin llegar a taparlos: con un
  // centro grande los seis lobulos se funden y la flor se lee como una nube,
  // que es justo la forma de al lado.
  c.addOval(Rect.fromCircle(center: const Offset(50, 45), radius: 17));
  return c;
}

/// Nube. Tres bollos y una base plana, por el mismo truco de la flor.
Path _siluetaNube() {
  final c = Path();
  c.addOval(Rect.fromCircle(center: const Offset(36, 46), radius: 19));
  c.addOval(Rect.fromCircle(center: const Offset(52, 36), radius: 22));
  c.addOval(Rect.fromCircle(center: const Offset(70, 48), radius: 17));
  c.addRRect(RRect.fromRectAndRadius(
    const Rect.fromLTRB(19, 46, 87, 68), const Radius.circular(11)));
  return c;
}

/// Gema. Corona plana arriba, hombros y punta abajo: la silueta de piedra
/// preciosa de toda la vida, que a tamaño mini se lee sola.
Path _siluetaGema() => Path()
  ..moveTo(33, 17)
  ..lineTo(67, 17)
  ..lineTo(86, 41)
  ..lineTo(50, 84)
  ..lineTo(14, 41)
  ..close();

/// Hoja. Un óvalo con las dos puntas afiladas, ladeado.
Path _siluetaHoja() => Path()
  ..moveTo(50, 8)
  ..cubicTo(84, 27, 85, 63, 50, 85)
  ..cubicTo(15, 63, 16, 27, 50, 8)
  ..close();

// ── LAS DOCE DE LA TERCERA TANDA ───────────────────────────────────────────
//
// Mismo trato que las doce anteriores: un `Path` y dos numeros. Lo que decide
// cada una es su CONTORNO a 8 px, asi que aqui no hay ninguna que se resuelva
// con un detalle interior — un detalle interior no existe a ese tamano.

/// Galleta: cuadrado de esquinas muy redondas. Es la unica forma con esquinas
/// de verdad, y eso es justo lo que la separa de la bola a tamano de chip.
Path _siluetaGalleta() => Path()
  ..addRRect(RRect.fromRectAndRadius(
      const Rect.fromLTRB(15, 10, 85, 80), const Radius.circular(17)));

/// Montana: triangulo con las tres puntas limadas. Se liman porque a 8 px una
/// esquina viva se come el antialias y queda un trapecio sucio.
Path _siluetaMontana() => Path()
  ..moveTo(55.2, 19.7)
  ..lineTo(81.8, 69.3)
  ..quadraticBezierTo(87, 79, 76, 79)
  ..lineTo(24, 79)
  ..quadraticBezierTo(13, 79, 18.2, 69.3)
  ..lineTo(44.8, 19.7)
  ..quadraticBezierTo(50, 10, 55.2, 19.7)
  ..close();

/// Rayo. El zigzag es de las siluetas mas reconocibles que hay, pero tambien de
/// las mas estrechas: por eso va GORDO —la banda del medio tiene que dar de si
/// para una cara— y por eso la cara se queda en el 0,55.
Path _siluetaRayo() => Path()
  ..moveTo(58.8, 6)
  ..lineTo(12, 51.1)
  ..lineTo(43.6, 51.1)
  ..lineTo(29.5, 88)
  ..lineTo(88, 40.4)
  ..lineTo(55.3, 40.4)
  ..lineTo(78.6, 6)
  ..close();

/// Bocadillo de chat: caja redonda y el pico abajo a la izquierda. El pico es
/// la firma —sin el es un cuadrado— y por eso sale bien fuera del cuerpo.
Path _siluetaBocadillo() {
  final p = Path()
    ..addRRect(RRect.fromRectAndRadius(
        const Rect.fromLTRB(14, 9, 86, 67), const Radius.circular(19)));
  // Sub-camino aparte y no `Path.combine`: con el relleno por defecto (nonZero)
  // los dos se funden solos, que es el mismo truco de la flor y de la nube.
  //
  // OJO CON EL SENTIDO DE GIRO. "Se funden solos" solo es verdad si los dos
  // sub-caminos giran hacia el MISMO lado. `addOval` y `addRRect` los dibujan en
  // el sentido de las agujas del reloj, asi que un triangulo escrito al reves se
  // RESTA en vez de sumarse, y donde se solapan sale un mordisco blanco. Paso de
  // verdad con el pico, con el cono del cucurucho, con la punta del pin y con la
  // cola del pez: se veian con una cuna del color del fondo. Por eso los picos
  // van escritos en sentido horario, de derecha a izquierda.
  p.moveTo(50, 65);
  p.lineTo(24, 88);
  p.lineTo(29, 62);
  p.close();
  return p;
}

/// Seta: sombrero de medio punto y pie recto. La cara va en el sombrero, que es
/// donde hay sitio; el pie mide 26 y ahi no cabe ni un ojo.
Path _siluetaSeta() {
  final p = Path()
    ..addRRect(RRect.fromRectAndCorners(
      const Rect.fromLTRB(37, 42, 63, 85),
      bottomLeft: const Radius.circular(12),
      bottomRight: const Radius.circular(12),
    ));
  p.moveTo(13, 52);
  p.cubicTo(13, 17, 87, 17, 87, 52);
  p.close();
  return p;
}

/// Cohete: morro, tubo y dos aletas. Las aletas son lo que lo separa de una
/// gota o de una bala cuando ya no se ve mas que el contorno.
Path _siluetaCohete() {
  // El morro acaba en el 36 y de ahi para abajo los lados van PARALELOS. Con un
  // morro que bajaba hasta media altura —como estaba al principio— el contorno
  // era el de un triangulo con dos pinchos, y a tamano de chip se leia "flecha".
  final p = Path()
    ..moveTo(50, 6)
    ..cubicTo(60, 14, 67, 25, 67, 37)
    ..lineTo(67, 73)
    ..quadraticBezierTo(67, 81, 59, 81)
    ..lineTo(41, 81)
    ..quadraticBezierTo(33, 81, 33, 73)
    ..lineTo(33, 37)
    ..cubicTo(33, 25, 40, 14, 50, 6)
    ..close();
  // Horario, como el resto de sub-caminos: ver la nota del bocadillo.
  p.moveTo(33, 77);
  p.lineTo(14, 82);
  p.lineTo(33, 57);
  p.close();
  p.moveTo(67, 57);
  p.lineTo(86, 82);
  p.lineTo(67, 77);
  p.close();
  return p;
}

/// Cactus: tronco ancho y dos brazos. Van a distinta altura a proposito: con
/// los dos a la misma, la silueta era una cruz de farmacia y no un cactus.
Path _siluetaCactus() {
  final p = Path();
  void bloque(double l, double t, double r, double b, double radio) => p.addRRect(
      RRect.fromRectAndRadius(Rect.fromLTRB(l, t, r, b), Radius.circular(radio)));
  bloque(35, 12, 65, 86, 13); // el tronco
  bloque(19, 46, 44, 60, 7); // brazo izquierdo, tramo horizontal
  bloque(19, 34, 33, 60, 7); //   y su codo hacia arriba
  bloque(56, 38, 81, 52, 7); // brazo derecho, mas alto
  bloque(67, 26, 81, 52, 7);
  return p;
}

/// Casa: tejado a dos aguas sobre un cuerpo recto. El alero sobresale porque es
/// lo que hace que el tejado se lea como tejado y no como un pico.
Path _siluetaCasa() => Path()
  ..moveTo(50, 8)
  ..lineTo(88, 40)
  ..lineTo(78, 40)
  ..lineTo(78, 82)
  ..lineTo(22, 82)
  ..lineTo(22, 40)
  ..lineTo(12, 40)
  ..close();

/// Pin de mapa: cabeza redonda y punta abajo. Es una gota del reves, asi que la
/// cabeza va MAS redonda y mas grande que la de la gota: si no, a 8 px las dos
/// formas serian la misma mancha.
Path _siluetaPin() {
  final p = Path()..addOval(Rect.fromCircle(center: const Offset(50, 35), radius: 27));
  // Horario, como la cabeza: ver la nota del bocadillo.
  p.moveTo(71, 52);
  p.lineTo(50, 88);
  p.lineTo(29, 52);
  p.close();
  return p;
}

/// Pez: cuerpo ovalado y cola en pico. La cola cae a la izquierda para que la
/// cabeza quede a la derecha, que es a donde se corre la cara con `desplazaCara`
/// en vez de retorcer la matriz.
Path _siluetaPez() {
  final p = Path()
    ..addOval(Rect.fromCenter(center: const Offset(56, 46), width: 64, height: 48));
  // Horario, como el cuerpo: ver la nota del bocadillo.
  p.moveTo(10, 70);
  p.lineTo(10, 22);
  p.lineTo(34, 46);
  p.close();
  return p;
}

/// Chispa de cuatro puntas: la misma [_chispa] que ya se usa de destello, en
/// grande. Los lados curvados hacia dentro son lo que la separa de la estrella
/// de cinco, que los tiene rectos.
Path _siluetaChispa() => _chispa(const Offset(50, 45), 43);

/// Cucurucho: bola de helado y cono. Punta abajo y bulto arriba, justo al reves
/// que la gota, y por eso las dos conviven sin confundirse.
Path _siluetaCucurucho() {
  // Tres bolas y no una: con la bola LISA esto era el pin de mapa otra vez
  // —circulo arriba, pico abajo— y dos formas que se confunden a 8 px valen por
  // una. El festoneado es lo que las separa sin tocar el pin.
  // Las bolas SOBRESALEN del cono por los dos lados (14..86 contra 22..78). Es
  // lo que separa esto del pin de mapa a 46 px, que es el tamano de la casilla
  // del creador: con las bolas metidas dentro del cono, las dos formas eran una
  // cabeza redonda con un pico debajo.
  final p = Path()
    ..addOval(Rect.fromCircle(center: const Offset(30, 32), radius: 16))
    ..addOval(Rect.fromCircle(center: const Offset(70, 32), radius: 16))
    ..addOval(Rect.fromCircle(center: const Offset(50, 22), radius: 19));
  // Horario, como las bolas: ver la nota del bocadillo.
  p.moveTo(78, 42);
  p.lineTo(50, 88);
  p.lineTo(22, 42);
  p.close();
  return p;
}

/// **El catálogo.** El orden es el que se ve en el creador, y el 0 es la bola
/// por compatibilidad: ver `EmojiComp.toMap`.
final _formas = <_Forma>[
  // 0 · La pelota de siempre. Matriz identidad y tono sin tocar: un mood ya
  // guardado se pinta exactamente igual que antes de que existiera esta lista.
  _Forma(() => Path()..addOval(Rect.fromCircle(center: _centro, radius: _radio))),

  // 1 · Calavera. La cara casi no encoge (0,94) y baja 3: los ojos caen en el
  // cráneo y la boca, en la mandíbula. El tono se lleva al hueso pero **no del
  // todo**, así que una calavera rosa sigue siendo rosa: es la calavera de
  // caramelo, no la de la señal de veneno.
  _Forma(
    _siluetaCalavera,
    escalaCara: 0.94,
    desplazaCara: const Offset(0, 3),
    tinte: (c) => Color.lerp(c, const Color(0xFFF6F1E3), 0.60)!,
    bajoCara: _cuencasCalavera,
    anchoSombra: 0.62,
  ),

  // 2 · Fantasma. Lavado casi hasta la sábana, por el mismo motivo que la
  // calavera: un fantasma de color plano deja de leerse como un fantasma.
  _Forma(
    _siluetaFantasma,
    escalaCara: 0.86,
    desplazaCara: const Offset(0, -2),
    tinte: (c) => Color.lerp(c, _blanco, 0.52)!,
    anchoSombra: 0.60,
  ),

  // 3 · Corazón. La cara encoge bastante (0,78) y sube: el corazón se estrecha
  // hacia abajo y una boca a tamaño de bola se salía por la punta.
  _Forma(
    _siluetaCorazon,
    escalaCara: 0.80,
    desplazaCara: const Offset(0, -4),
    anchoSombra: 0.62,
  ),

  // 4 · Estrella, de punta gorda (0,60 y no el 0,44 del destello): con la
  // estrella flaca de los ojos no hay tripa donde quepa una cara.
  _Forma(
    () => _estrella(const Offset(50, 46), 40, 5, 0.60),
    escalaCara: 0.68,
    desplazaCara: const Offset(0, 2),
    anchoSombra: 0.56,
  ),

  // 5 · Luna. La cara se va a la izquierda (-18) y se queda en el 0,55: es el
  // único sitio donde hay luna. Comprobado que la esquina de un ojo grande no
  // toca el mordisco.
  _Forma(
    _siluetaLuna,
    escalaCara: 0.55,
    desplazaCara: const Offset(-18, 0),
    anchoSombra: 0.44,
  ),

  // 6 · Llama. La cara BAJA (+8) en vez de subir: el peso de una llama está
  // abajo y una cara centrada la dejaba con un palmo de frente.
  _Forma(
    _siluetaLlama,
    escalaCara: 0.80,
    desplazaCara: const Offset(0, 9),
    sobreCuerpo: _corazonLlama,
    anchoSombra: 0.58,
  ),

  // ── LAS CINCO NUEVAS ─────────────────────────────────────────────────────
  //
  // Mismo trato que las siete de antes: una silueta y dos numeros. Ni una pieza
  // nueva de cara, ni un accesorio nuevo, ni una linea del pintor tocada.
  //
  // Se eligieron por SILUETA, no por tema: las cinco se distinguen de las otras
  // siete y entre ellas a tamano de chip, que es donde se juegan la vida. Una
  // sexta que fuera <<circulo con algo>> no habria anadido nada.

  // 7 · Gota. La cara baja y encoge: el hueco util de una gota esta en la
  // tripa, no en el centro geometrico, que cae en la punta.
  _Forma(
    _siluetaGota,
    escalaCara: 0.70,
    desplazaCara: const Offset(0, 8),
    anchoSombra: 0.58,
  ),

  // 8 · Flor. La cara se queda casi entera (0,86): el corazon de la flor mide
  // lo mismo que la bola, asi que los ojos caen donde siempre.
  _Forma(
    _siluetaFlor,
    escalaCara: 0.62,
    desplazaCara: const Offset(0, 0),
    anchoSombra: 0.66,
  ),

  // 9 · Nube. Sube un poco (-4): con la cara centrada, la boca se salia por la
  // base plana.
  _Forma(
    _siluetaNube,
    escalaCara: 0.66,
    desplazaCara: const Offset(0, -4),
    anchoSombra: 0.72,
  ),

  // 10 · Gema. Estrecha hacia abajo como el corazon, y por eso el mismo 0,66:
  // una boca a tamano de bola asomaba por la punta.
  _Forma(
    _siluetaGema,
    escalaCara: 0.62,
    desplazaCara: const Offset(0, -5),
    anchoSombra: 0.54,
  ),

  // 11 · Hoja. Afilada arriba y abajo, asi que la cara va al centro y encogida.
  _Forma(
    _siluetaHoja,
    escalaCara: 0.64,
    desplazaCara: const Offset(0, 2),
    anchoSombra: 0.50,
  ),

  // ── LAS DOCE DE LA TERCERA TANDA ─────────────────────────────────────────
  //
  // Otra vez sin tocar el pintor: cada una es una silueta y dos numeros. Los dos
  // numeros no son gusto, son geometria — `escalaCara` es lo mas grande que cabe
  // dentro del contorno sin que un ojo asome por fuera, y `desplazaCara` lleva la
  // cara a la parte ANCHA de la forma, que casi nunca es su centro.

  // 12 · Galleta. Al ser la unica con esquinas no hay punta por la que se salga
  // nada, asi que la cara cabe casi entera.
  _Forma(_siluetaGalleta, escalaCara: 0.92, anchoSombra: 0.80),

  // 13 · Montana. La cara baja 13 y encoge: de la mitad para arriba solo hay
  // pico, y una boca centrada se salia por la ladera.
  _Forma(
    _siluetaMontana,
    escalaCara: 0.60,
    desplazaCara: const Offset(0, 13),
    anchoSombra: 0.74,
  ),

  // 14 · Rayo. 0,55 es lo maximo que aguanta la banda ancha del centro; con mas,
  // la esquina de un ojo grande se salia por el zigzag.
  _Forma(
    _siluetaRayo,
    escalaCara: 0.55,
    desplazaCara: const Offset(0, 1),
    anchoSombra: 0.46,
  ),

  // 15 · Bocadillo. La caja esta mas arriba que el centro de la esfera, asi que
  // la cara sube 7 para quedar centrada EN LA CAJA y no en el conjunto con el
  // pico — centrada en el conjunto, la boca caia sobre el pico.
  _Forma(
    _siluetaBocadillo,
    escalaCara: 0.82,
    desplazaCara: const Offset(0, -7),
    anchoSombra: 0.62,
  ),

  // 16 · Seta. La cara va al sombrero (-9): en el pie, de 26 de ancho, no cabe.
  _Forma(
    _siluetaSeta,
    escalaCara: 0.58,
    desplazaCara: const Offset(0, -9),
    anchoSombra: 0.44,
  ),

  // 17 · Cohete. El tubo mide 40 de ancho: de ahi sale el 0,62.
  _Forma(
    _siluetaCohete,
    escalaCara: 0.62,
    desplazaCara: const Offset(0, -1),
    anchoSombra: 0.46,
  ),

  // 18 · Cactus. El tronco mide 30, que es la forma mas estrecha del catalogo
  // junto con la luna: la cara no pasa de 0,52 sin salirse por los lados.
  _Forma(
    _siluetaCactus,
    escalaCara: 0.52,
    desplazaCara: const Offset(0, -2),
    anchoSombra: 0.44,
  ),

  // 19 · Casa. La cara baja al cuerpo (+14), debajo del tejado: en el tejado
  // quedaba un mood con la cara en la buhardilla.
  _Forma(
    _siluetaCasa,
    escalaCara: 0.62,
    desplazaCara: const Offset(0, 14),
    anchoSombra: 0.74,
  ),

  // 20 · Pin. Cara en la cabeza (-9) y la punta libre: la punta es justo lo que
  // se lee a 8 px, asi que taparla con una boca seria borrar la forma.
  _Forma(
    _siluetaPin,
    escalaCara: 0.64,
    desplazaCara: const Offset(0, -9),
    anchoSombra: 0.40,
  ),

  // 21 · Pez. La unica cara que se corre en HORIZONTAL (+6): la cabeza de un pez
  // no esta en el centro del bicho, y centrada quedaban los ojos sobre la cola.
  _Forma(
    _siluetaPez,
    escalaCara: 0.62,
    desplazaCara: const Offset(6, 0),
    anchoSombra: 0.60,
  ),

  // 22 · Chispa. Los lados curvos se meten hasta unos 15 del centro, asi que
  // 0,50 es el tope: la misma cuenta que la estrella, con menos tripa.
  _Forma(_siluetaChispa, escalaCara: 0.50, anchoSombra: 0.40),

  // 23 · Cucurucho. Cara en el helado (-11), que es la unica parte con ancho: el
  // cono se estrecha a nada y una boca ahi abajo se salia por los dos lados.
  _Forma(
    _siluetaCucurucho,
    escalaCara: 0.60,
    desplazaCara: const Offset(0, -11),
    anchoSombra: 0.44,
  ),
];

/// Sombra de un accesorio **sobre la bola**: el mismo camino, oscuro, movido
/// abajo a la derecha y recortado al círculo. Es lo que hace que una corona
/// esté apoyada en la bola en vez de flotando delante.
void _sombraSobre(Canvas c, Path camino, _Ctx d) {
  if (d.mini) return;
  c.save();
  // Recorta al CUERPO, no al círculo: con una calavera o una luna, un clip
  // circular dejaba la sombra de la corona flotando fuera de la silueta. Y va
  // en coordenadas de la cara —que es donde se dibujan los accesorios—, por eso
  // es `recorte` y no `cuerpo`.
  c.clipPath(d.forma.recorte);
  c.drawPath(
    camino.shift(const Offset(1.6, 2.4)),
    Paint()
      ..color = const Color(0xFF2A1B3D).withValues(alpha: 0.28)
      ..isAntiAlias = true
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
  );
  c.restore();
}

// ── Ojos ───────────────────────────────────────────────────────────────────
// Van en coordenadas de superficie: ±13 de arco a los lados y 7 por encima del
// ecuador. La proyección los estrecha y los ladea sola.
const _ojoU = 13.0, _ojoV = -7.0;

void _dosOjos(Canvas c, void Function(Canvas, int) uno) {
  _pegado(c, -_ojoU, _ojoV, (k) => uno(k, -1));
  _pegado(c, _ojoU, _ojoV, (k) => uno(k, 1));
}

/// Un ojo redondo con volumen: no es un círculo negro, es una canica.
void _canica(Canvas c, double r, _Ctx d) {
  final rect = Rect.fromCircle(center: Offset.zero, radius: r);
  c.drawCircle(Offset.zero, r, _volumen(rect, const Color(0xFF3B3448), luz: 0.35, sombra: 0.55));
  c.drawCircle(Offset(-r * 0.3, -r * 0.34), r * 0.34, _relleno(_blanco.withValues(alpha: 0.92)));
  if (d.completo) {
    c.drawCircle(Offset(r * 0.34, r * 0.3), r * 0.17, _relleno(_blanco.withValues(alpha: 0.45)));
  }
}

void _pintaOjos(Canvas c, int i, _Ctx d) {
  switch (i) {
    case 1: // grandes
      _dosOjos(c, (k, _) => _canica(k, 7.5, d));
    case 2: // cerrados felices ^^
      c.drawPath(_arco(-_ojoU - 6, _ojoV + 2, -_ojoU + 6, _ojoV + 2, -8), _trazo(_tinta, 3));
      c.drawPath(_arco(_ojoU - 6, _ojoV + 2, _ojoU + 6, _ojoV + 2, -8), _trazo(_tinta, 3));
    case 3: // corazones
      _dosOjos(c, (k, _) {
        final p = _corazon(Offset.zero, 8);
        k.drawPath(p, _volumen(p.getBounds(), const Color(0xFFFF3E7F), luz: 0.5, sombra: 0.35));
        k.drawPath(p, _trazo(const Color(0xFFB01050).withValues(alpha: 0.5), 0.9));
      });
    case 4: // estrellas
      _dosOjos(c, (k, _) {
        final p = _estrella(Offset.zero, 8.5, 5);
        k.drawPath(p, _volumen(p.getBounds(), const Color(0xFFFFC93C), luz: 0.6, sombra: 0.4));
        k.drawPath(p, _trazo(const Color(0xFF9A6B00).withValues(alpha: 0.45), 0.9));
      });
    case 5: // llorosos
      _dosOjos(c, (k, _) => _canica(k, 8.5, d));
      if (!d.mini) _pintaGota(c, _p(_ojoU + 5, _ojoV + 13), 6.5, d);
    case 6: // guiño (el derecho cerrado)
      _pegado(c, -_ojoU, _ojoV, (k) => _canica(k, 5.6, d));
      c.drawPath(_arco(_ojoU - 6, _ojoV + 2, _ojoU + 6, _ojoV + 2, -8), _trazo(_tinta, 3));
    case 7: // entrecerrados
      c.drawPath(_arco(-_ojoU - 6, _ojoV, -_ojoU + 6, _ojoV, 0), _trazo(_tinta, 3.4));
      c.drawPath(_arco(_ojoU - 6, _ojoV, _ojoU + 6, _ojoV, 0), _trazo(_tinta, 3.4));
    case 8: // espirales
      _dosOjos(c, (k, _) {
        final p = Path();
        for (var n = 0; n <= 40; n++) {
          final t = n / 40 * 3.4 * math.pi;
          final r = 1.0 + t * 0.72;
          final o = Offset(math.cos(t) * r, math.sin(t) * r);
          n == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
        }
        k.drawPath(p, _trazo(_tinta, 2));
      });
    case 9: // dormidos
      c.drawPath(_arco(-_ojoU - 6, _ojoV - 2, -_ojoU + 6, _ojoV - 2, 8), _trazo(_tinta, 3));
      c.drawPath(_arco(_ojoU - 6, _ojoV - 2, _ojoU + 6, _ojoV - 2, 8), _trazo(_tinta, 3));
    case 10: // enfadados (ceja + ojo)
      _dosOjos(c, (k, _) => _canica(k, 5.6, d));
      c.drawPath(_arco(-_ojoU - 7, _ojoV - 11, -_ojoU + 7, _ojoV - 6, -1), _trazo(_tinta, 3));
      c.drawPath(_arco(_ojoU - 7, _ojoV - 6, _ojoU + 7, _ojoV - 11, -1), _trazo(_tinta, 3));
    case 11: // sorprendidos
      _dosOjos(c, (k, _) {
        final rect = Rect.fromCircle(center: Offset.zero, radius: 7.2);
        k.drawCircle(Offset.zero, 7.2, _volumen(rect, _blanco, luz: 0.0, sombra: 0.16));
        k.drawCircle(Offset.zero, 7.2, _trazo(_tinta.withValues(alpha: 0.55), 1.4));
        k.drawCircle(const Offset(0.4, 0.6), 3.2, _relleno(_tinta));
        k.drawCircle(const Offset(-0.9, -0.7), 1.1, _relleno(_blanco.withValues(alpha: 0.9)));
      });
    default: // normales
      _dosOjos(c, (k, _) => _canica(k, 5.6, d));
  }
}

// ── Bocas ──────────────────────────────────────────────────────────────────
// El ecuador de la boca está 13 de arco por debajo del centro: la proyección la
// sube y la arquea, que es exactamente lo que hace una boca en una pelota.
const _bocaV = 13.0;

/// Boca abierta: hueco oscuro con degradado (el fondo de la garganta), lengua
/// con volumen y un brillo en el labio de abajo.
void _bocaAbierta(Canvas c, double u, double comba, _Ctx d) {
  final hueco = _entreArcos(-u, u, _bocaV, -1.5, comba);
  final r = hueco.getBounds();
  c.drawPath(
    hueco,
    Paint()
      ..isAntiAlias = true
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: const [Color(0xFF1A1220), Color(0xFF46243A)],
      ).createShader(r),
  );
  if (!d.mini) {
    final lengua = _entreArcos(-u * 0.55, u * 0.55, _bocaV + comba * 0.42, comba * 0.20, comba * 0.52);
    c.drawPath(
      lengua,
      Paint()
        ..isAntiAlias = true
        ..shader = RadialGradient(
          center: const Alignment(-0.3, -0.6),
          radius: 1.0,
          colors: const [Color(0xFFFF9BB6), Color(0xFFE3466F)],
        ).createShader(lengua.getBounds()),
    );
  }
}

void _pintaBoca(Canvas c, int i, _Ctx d) {
  switch (i) {
    case 1: // sonrisa grande, abierta
      _bocaAbierta(c, 16, 17, d);
    case 2: // neutra
      c.drawPath(_arco(-10, _bocaV, 10, _bocaV, 0), _trazo(_tinta, 3.4));
    case 3: // triste
      c.drawPath(_arco(-12, _bocaV + 4, 12, _bocaV + 4, -11), _trazo(_tinta, 3.4));
    case 4: // lengua fuera
      c.drawPath(_arco(-13, _bocaV - 1, 13, _bocaV - 1, 10), _trazo(_tinta, 3.4));
      _pegado(c, 3, _bocaV + 8, (k) {
        final rr = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: 14, height: 13),
          const Radius.circular(7),
        );
        k.drawRRect(
          rr,
          Paint()
            ..isAntiAlias = true
            ..shader = RadialGradient(
              center: const Alignment(-0.3, -0.6),
              radius: 1.0,
              colors: const [Color(0xFFFF9BB6), Color(0xFFE3466F)],
            ).createShader(rr.outerRect),
        );
      });
    case 5: // "o" de sorpresa
      _pegado(c, 0, _bocaV + 1, (k) {
        final rect = Rect.fromCenter(center: Offset.zero, width: 15, height: 19);
        k.drawOval(
          rect,
          Paint()
            ..isAntiAlias = true
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF1A1220), Color(0xFF46243A)],
            ).createShader(rect),
        );
      });
    case 6: // mueca en zigzag
      {
        final p = Path();
        for (var k = 0; k <= 6; k++) {
          final o = _p(-13 + k * 26 / 6, _bocaV + (k.isOdd ? 5 : 0));
          k == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
        }
        c.drawPath(p, _trazo(_tinta, 3));
      }
    case 7: // media sonrisa
      c.drawPath(_arco(-12, _bocaV + 2, 12, _bocaV - 4, 8), _trazo(_tinta, 3.4));
    case 8: // dientes
      {
        final boca = _entreArcos(-15, 15, _bocaV, -1, 11);
        c.drawPath(boca, _relleno(const Color(0xFF2A1C2C)));
        final dientes = _entreArcos(-13.5, 13.5, _bocaV + 0.6, -0.4, 8.4);
        c.drawPath(
          dientes,
          Paint()
            ..isAntiAlias = true
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: const [Color(0xFFFFFFFF), Color(0xFFDCD4E4)],
            ).createShader(dientes.getBounds()),
        );
        c.save();
        c.clipPath(dientes);
        c.drawPath(_arco(0, _bocaV, 0, _bocaV + 10, 0), _trazo(const Color(0x552A1C2C), 1.4));
        c.drawPath(_arco(-14, _bocaV + 4.4, 14, _bocaV + 4.4, 3), _trazo(const Color(0x552A1C2C), 1.4));
        c.restore();
      }
    case 9: // beso
      _pegado(c, 0, _bocaV, (k) {
        final p = _corazon(Offset.zero, 8);
        k.drawPath(p, _volumen(p.getBounds(), const Color(0xFFFF3E7F), luz: 0.5, sombra: 0.35));
      });
    case 10: // gato (w)
      c.drawPath(_arco(-10, _bocaV - 1, 0, _bocaV - 1, 7), _trazo(_tinta, 3));
      c.drawPath(_arco(0, _bocaV - 1, 10, _bocaV - 1, 7), _trazo(_tinta, 3));
    default: // sonrisa
      c.drawPath(_arco(-12, _bocaV - 2, 12, _bocaV - 2, 11), _trazo(_tinta, 3.4));
  }
}

// ── Accesorios ─────────────────────────────────────────────────────────────

/// Rubor: dos manchas suaves en las mejillas, del color de la bola tirando a
/// rosa. No es un círculo rosa pegado: se difumina para que parezca piel.
void _rubor(Canvas c, Color base) {
  for (final u in [-21.0, 21.0]) {
    final o = _p(u, 6);
    c.drawOval(
      Rect.fromCenter(center: o, width: 16, height: 10),
      Paint()
        ..isAntiAlias = true
        ..color = Color.lerp(base, const Color(0xFFFF3E7F), 0.75)!.withValues(alpha: 0.5)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
  }
}

void _pintaGota(Canvas c, Offset centro, double r, _Ctx d) {
  final p = _gota(centro, r);
  _sombraSobre(c, p, d);
  c.drawPath(
    p,
    Paint()
      ..isAntiAlias = true
      ..shader = RadialGradient(
        center: const Alignment(-0.4, -0.2),
        radius: 1.0,
        colors: const [Color(0xFFBFE6FF), Color(0xFF3E90F0)],
      ).createShader(p.getBounds()),
  );
  if (!d.mini) {
    c.drawCircle(Offset(centro.dx - r * 0.32, centro.dy), r * 0.26, _relleno(_blanco.withValues(alpha: 0.8)));
  }
}

void _pintaExtra(Canvas c, int i, Color base, _Ctx d) {
  switch (i) {
    case 0: // gafas de sol
      {
        // Cada cristal es la región entre dos arcos de la propia bola: por eso
        // se arquea con ella en vez de ser un rectángulo pegado delante.
        // Los cristales tapan los ojos ENTEROS: más bajos que altos y con
        // holgura por abajo, porque unos ojos de corazón o unas estrellas
        // asomando por debajo del cristal se leen como un fallo de dibujo.
        final cristales = [
          _entreArcos(-24.5, -3.5, _ojoV, -11, 12),
          _entreArcos(3.5, 24.5, _ojoV, -11, 12),
        ];
        for (final cristal in cristales) {
          _sombraSobre(c, cristal, d);
        }
        for (final cristal in cristales) {
          final r = cristal.getBounds();
          c.drawPath(
            cristal,
            Paint()
              ..isAntiAlias = true
              ..shader = LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: const [Color(0xFF4A4658), Color(0xFF15111C)],
              ).createShader(r),
          );
          // Reflejo diagonal: sin él son dos manchas negras.
          c.save();
          c.clipPath(cristal);
          c.drawLine(
            Offset(r.left + r.width * 0.18, r.bottom),
            Offset(r.left + r.width * 0.55, r.top),
            _trazo(_blanco.withValues(alpha: 0.35), 3.4),
          );
          c.restore();
          c.drawPath(cristal, _trazo(const Color(0xFF0E0B14).withValues(alpha: 0.8), 1.6));
        }
        // Puente y patillas, curvados con la bola.
        c.drawPath(_arco(-4, _ojoV - 3, 4, _ojoV - 3, -1.5), _trazo(const Color(0xFF15111C), 3.2));
        c.drawPath(_arco(-24, _ojoV - 2, -33, _ojoV - 4, 0), _trazo(const Color(0xFF15111C), 2.8));
        c.drawPath(_arco(24, _ojoV - 2, 33, _ojoV - 4, 0), _trazo(const Color(0xFF15111C), 2.8));
      }
    case 1: // corona
      {
        final p = Path()
          ..moveTo(29, 20)
          ..lineTo(33, 4)
          ..lineTo(41.5, 14)
          ..lineTo(50, 0)
          ..lineTo(58.5, 14)
          ..lineTo(67, 4)
          ..lineTo(71, 20)
          ..close();
        _sombraSobre(c, p, d);
        c.drawPath(
          p,
          Paint()
            ..isAntiAlias = true
            ..shader = const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFFFE9A8), Color(0xFFF4B740), Color(0xFFB57A00)],
              stops: [0.0, 0.45, 1.0],
            ).createShader(Rect.fromLTWH(29, 0, 42, 22)),
        );
        c.drawPath(p, _trazo(const Color(0xFF8A5B00).withValues(alpha: 0.75), 1.4));
        // Aro de apoyo, pegado a la bola: la corona se apoya, no flota. Va en
        // oro oscuro —no en el claro del cuerpo de la corona— porque es la
        // parte que queda a contraluz sobre lo alto de la bola.
        final aro = _entreArcos(-20, 20, -22, -1.5, 3.5);
        c.drawPath(
          aro,
          Paint()
            ..isAntiAlias = true
            ..shader = const LinearGradient(
              colors: [Color(0xFFE0A417), Color(0xFF9A6B00)],
            ).createShader(aro.getBounds()),
        );
        if (!d.mini) {
          c.drawCircle(const Offset(50, 12), 2.6, _relleno(const Color(0xFFFF3E7F)));
          c.drawCircle(const Offset(49.2, 11.2), 0.9, _relleno(_blanco.withValues(alpha: 0.9)));
        }
      }
    case 2: // lágrima
      _pintaGota(c, _p(19, 9), 7, d);
    case 3:
      break; // el rubor ya se pinta debajo de ojos y boca
    case 4: // nota musical
      {
        final p = Path()
          ..addOval(Rect.fromCenter(center: const Offset(78, 24), width: 11.5, height: 9));
        _sombraSobre(c, p, d);
        c.drawPath(p, _volumen(p.getBounds(), const Color(0xFF7C5CFC), luz: 0.55, sombra: 0.4));
        c.drawLine(const Offset(83, 23), const Offset(83.6, 7), _trazo(const Color(0xFF5B3FD0), 2.8));
        c.drawPath(
          Path()
            ..moveTo(83.6, 7)
            ..quadraticBezierTo(92, 9, 90.5, 17),
          _trazo(const Color(0xFF5B3FD0), 2.8),
        );
      }
    case 5: // corazones flotando
      for (final h in [
        [80.0, 18.0, 9.0],
        [91.0, 32.0, 6.0],
        [17.0, 20.0, 6.5],
      ]) {
        final p = _corazon(Offset(h[0], h[1]), h[2]);
        c.drawPath(p, _volumen(p.getBounds(), const Color(0xFFFF3E7F), luz: 0.55, sombra: 0.3));
      }
    case 6: // aureola
      {
        final r = Rect.fromCenter(center: const Offset(50, 6), width: 44, height: 13);
        if (!d.mini) {
          c.drawOval(
            r,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 6
              ..color = const Color(0xFFFFD978).withValues(alpha: 0.35)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3)
              ..isAntiAlias = true,
          );
        }
        c.drawOval(
          r,
          Paint()
            ..isAntiAlias = true
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.4
            ..shader = const LinearGradient(
              colors: [Color(0xFFFFF0C0), Color(0xFFF4B740)],
            ).createShader(r),
        );
      }
    case 7: // chispas
      {
        const sitios = [Offset(15, 17), Offset(87, 13), Offset(92, 56), Offset(11, 60)];
        const tam = [7.0, 9.5, 6.0, 5.0];
        for (var k = 0; k < sitios.length; k++) {
          final p = _chispa(sitios[k], tam[k]);
          c.drawPath(
            p,
            Paint()
              ..isAntiAlias = true
              ..shader = const RadialGradient(
                colors: [Color(0xFFFFF6D6), Color(0xFFFFC93C)],
              ).createShader(p.getBounds()),
          );
        }
      }
    case 8: // gorro de fiesta
      {
        final p = Path()
          ..moveTo(20, 27)
          ..lineTo(38, -2)
          ..lineTo(52, 21)
          ..close();
        _sombraSobre(c, p, d);
        c.drawPath(
          p,
          Paint()
            ..isAntiAlias = true
            ..shader = const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFFF9EC2), Color(0xFFFF3E7F), Color(0xFFB01050)],
              stops: [0.0, 0.5, 1.0],
            ).createShader(const Rect.fromLTWH(20, -2, 32, 29)),
        );
        if (!d.mini) {
          c.drawPath(
            Path()
              ..moveTo(27, 19)
              ..lineTo(41, 13),
            _trazo(const Color(0xFFFFE1EC).withValues(alpha: 0.9), 2.4),
          );
          c.drawPath(
            Path()
              ..moveTo(32, 11)
              ..lineTo(42, 6),
            _trazo(const Color(0xFFFFE1EC).withValues(alpha: 0.9), 2),
          );
        }
        final pom = Rect.fromCircle(center: const Offset(38, -2), radius: 4.4);
        c.drawCircle(const Offset(38, -2), 4.4, _volumen(pom, const Color(0xFFFFC93C), luz: 0.6, sombra: 0.4));
      }
    case 9: // auriculares
      {
        final diadema = _arco(-31, -20, 31, -20, -30);
        c.drawPath(diadema, _trazo(const Color(0xFF2E2B38), 6));
        c.drawPath(_arco(-30, -21.5, 30, -21.5, -30), _trazo(const Color(0xFF6A6580).withValues(alpha: 0.6), 1.8));
        for (final s in [-1.0, 1.0]) {
          final o = _p(s * 33, 6);
          final rr = RRect.fromRectAndRadius(
            Rect.fromCenter(center: o, width: 14, height: 24),
            const Radius.circular(7),
          );
          _sombraSobre(c, Path()..addRRect(rr), d);
          c.drawRRect(
            rr,
            Paint()
              ..isAntiAlias = true
              ..shader = LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: const [Color(0xFF5A5568), Color(0xFF241F2E)],
              ).createShader(rr.outerRect),
          );
          c.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(center: Offset(o.dx - s * 2.5, o.dy), width: 6, height: 16),
              const Radius.circular(3),
            ),
            _relleno(const Color(0xFF8E88A5).withValues(alpha: 0.55)),
          );
        }
      }
    case 10: // orejas de gato
      {
        Path oreja(double s) => Path()
          ..moveTo(50 + s * 8, 20)
          ..lineTo(50 + s * 19, -1)
          ..lineTo(50 + s * 30, 17)
          ..close();
        for (final s in [-1.0, 1.0]) {
          final p = oreja(s);
          _sombraSobre(c, p, d);
          c.drawPath(p, _volumen(p.getBounds(), base, luz: 0.5, sombra: 0.42));
          // El interior, rosado y más pequeño: una oreja hueca tiene fondo.
          final dentro = Path()
            ..moveTo(50 + s * 12, 16)
            ..lineTo(50 + s * 19, 5)
            ..lineTo(50 + s * 26, 15)
            ..close();
          c.drawPath(dentro, _volumen(dentro.getBounds(), const Color(0xFFFF87AF), luz: 0.35, sombra: 0.3));
        }
      }
    case 11: // gorra
      {
        final copa = Path()
          ..moveTo(19, 22)
          ..cubicTo(21, -2, 79, -2, 81, 22)
          ..close();
        _sombraSobre(c, copa, d);
        c.drawPath(
          copa,
          Paint()
            ..isAntiAlias = true
            ..shader = const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF8B6BFF), Color(0xFF5B3FD0), Color(0xFF32218A)],
              stops: [0.0, 0.55, 1.0],
            ).createShader(const Rect.fromLTWH(19, 0, 62, 24)),
        );
        // La visera, hacia la derecha y con su propia sombra sobre la bola.
        final visera = Path()
          ..moveTo(74, 22)
          ..quadraticBezierTo(97, 20, 95, 29)
          ..quadraticBezierTo(88, 30, 73, 27)
          ..close();
        _sombraSobre(c, visera, d);
        c.drawPath(
          visera,
          Paint()
            ..isAntiAlias = true
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF6E51E0), Color(0xFF2A1B75)],
            ).createShader(const Rect.fromLTWH(73, 20, 24, 10)),
        );
        if (!d.mini) {
          c.drawCircle(const Offset(50, 2.5), 3, _relleno(const Color(0xFFB9A6FF)));
        }
      }
  }
}

// ── Formas sueltas ─────────────────────────────────────────────────────────

Path _corazon(Offset c, double r) {
  final p = Path()..moveTo(c.dx, c.dy + r * 0.85);
  p.cubicTo(c.dx - r * 1.5, c.dy - r * 0.3, c.dx - r * 0.5, c.dy - r * 1.25, c.dx, c.dy - r * 0.35);
  p.cubicTo(c.dx + r * 0.5, c.dy - r * 1.25, c.dx + r * 1.5, c.dy - r * 0.3, c.dx, c.dy + r * 0.85);
  return p..close();
}

Path _gota(Offset c, double r) {
  final p = Path()..moveTo(c.dx, c.dy - r * 1.4);
  p.cubicTo(c.dx + r * 1.1, c.dy - r * 0.1, c.dx + r, c.dy + r, c.dx, c.dy + r);
  p.cubicTo(c.dx - r, c.dy + r, c.dx - r * 1.1, c.dy - r * 0.1, c.dx, c.dy - r * 1.4);
  return p..close();
}

/// [interior] es cuánto se mete el vértice de dentro respecto de la punta. Los
/// ojos de estrella usan el 0,44 de siempre (una estrella flaca, de destello);
/// la **forma** estrella usa uno mucho más gordo, porque una estrella flaca no
/// tiene tripa donde poner una cara.
Path _estrella(Offset c, double r, int puntas, [double interior = 0.44]) {
  final p = Path();
  for (var k = 0; k < puntas * 2; k++) {
    final rad = k.isEven ? r : r * interior;
    final a = -math.pi / 2 + k * math.pi / puntas;
    final o = Offset(c.dx + math.cos(a) * rad, c.dy + math.sin(a) * rad);
    k == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
  }
  return p..close();
}

/// Chispa de cuatro puntas, con los lados curvados hacia dentro.
Path _chispa(Offset c, double r) {
  final p = Path()..moveTo(c.dx, c.dy - r);
  for (var k = 0; k < 4; k++) {
    final a = -math.pi / 2 + (k + 1) * math.pi / 2;
    final fin = Offset(c.dx + math.cos(a) * r, c.dy + math.sin(a) * r);
    p.quadraticBezierTo(c.dx, c.dy, fin.dx, fin.dy);
  }
  return p..close();
}

// ── Puente con el mundo de los emojis de siempre ───────────────────────────

/// El emoji **Unicode que más se le parece** a una composición.
///
/// No es decoración: es el respaldo. `users.moodPropio.emoji` sigue existiendo
/// y sigue siendo un emoji de verdad, así que cualquier pantalla que hoy pinte
/// ese campo como texto —y las hay— sigue enseñando algo con sentido aunque no
/// sepa nada de composiciones. Una bola degrada a "🙂", no a un hueco.
///
/// El orden de las reglas es el de "qué salta más a la vista": unas gafas de
/// sol mandan sobre los ojos, y los ojos sobre la boca.
/// El emoji Unicode de cada forma. La bola no está: no hay emoji de "pelota
/// con cara", así que para ella siguen mandando los ojos y la boca, como
/// siempre. Todos están en el catálogo 3D, así que ninguno cae al glifo de la
/// fuente.
///
/// Están **las veintitrés**, no sólo las seis primeras: este mapa es lo que ve
/// una pantalla que sólo sabe pintar `moodPropio.emoji` como texto, y una forma
/// sin entrada aquí degradaba a la carita de los ojos y la boca — o sea, a un
/// cactus que en una notificación salía como 🙂.
const _emojiDeForma = <int, String>{
  1: '💀',
  2: '👻',
  3: '❤️',
  4: '⭐',
  5: '🌙',
  6: '🔥',
  7: '💧',
  8: '🌸',
  9: '☁️',
  10: '💎',
  11: '🍁',
  12: '🍪',
  13: '🏔️',
  14: '⚡',
  15: '💬',
  16: '🍄',
  17: '🚀',
  18: '🌵',
  19: '🏠',
  20: '📍',
  21: '🐟',
  22: '✨',
  23: '🍦',
};

String emojiAproximado(EmojiComp e) {
  // La forma va **la primera**, por delante hasta de unas gafas de sol: es lo
  // que más se ve de un mood, y es lo único que un 💀 puede contar a una
  // pantalla que sólo sabe pintar texto.
  final porForma = _emojiDeForma[e.forma];
  if (porForma != null) return porForma;
  if (e.tieneExtra(0)) return '😎';
  if (e.tieneExtra(1)) return '🤴';
  if (e.tieneExtra(6)) return '😇';
  if (e.tieneExtra(10)) return '🐱';
  if (e.tieneExtra(11)) return '🧢';
  if (e.tieneExtra(8)) return '🥳';
  if (e.tieneExtra(9)) return '🎧';
  switch (e.ojos) {
    case 3:
      return '😍';
    case 4:
      return '🤩';
    case 5:
      return '🥹';
    case 6:
      return '😉';
    case 8:
      return '😵';
    case 9:
      return '😴';
    case 10:
      return '😠';
    case 11:
      return '😲';
  }
  switch (e.boca) {
    case 1:
      return '😀';
    case 2:
      return '😐';
    case 3:
      return '🙁';
    case 4:
      return '😛';
    case 5:
      return '😮';
    case 6:
      return '😬';
    case 8:
      return '😁';
    case 9:
      return '😗';
    case 10:
      return '😺';
  }
  return e.ojos == 2 ? '😊' : '🙂';
}

// ── El catálogo de emojis 3D (sólo para PINTAR) ────────────────────────────
//
// Los ~430 emojis 3D de `assets/moods3d/` (Fluent Emoji de Microsoft, MIT; los
// genera `tools/moods3d-assets.py`) llegaron como segunda forma de hacerse un
// mood propio, con su propio selector de apertura. **Ese selector ya no
// existe**: el creador vuelve a ser la bola y nada más.
//
// Lo que queda de aquello es esto: la capacidad de **pintar** un emoji con
// volumen. Sigue haciendo falta, y no como resto arqueológico:
//
//  · hay moods ya guardados que se hicieron eligiendo del catálogo —un
//    `MoodPropio` con su emoji y sin `comp`, que es exactamente lo que ya
//    guardaban los moods escritos con el teclado—, y sin esto se quedarían en
//    el glifo plano de la fuente, o en un hueco en web, en mitad de una lista
//    de bolas;
//  · de aquí sale también su color de chip (`coloresDe3d`), que se calculó a
//    partir de los píxeles del propio dibujo al generarlo.
//
// Por eso `assets/moods3d/` se queda en el `pubspec`: los 2,8 MB no son peso
// muerto, son lo que hace que un mood guardado hace un mes siga viéndose. Se
// sirven fichero a fichero y sólo cuando toca pintar uno.
//
// Nada de esto crea moods nuevos: es un camino de sólo lectura.

/// El mismo emoji se escribe con y sin selector de variación (`❤` y `❤️`) según
/// de dónde venga, y con tono de piel o sin él. Para buscarlo en el catálogo
/// eso sobra: lo que identifica al emoji es lo que queda al quitarlo.
String _limpia3d(String s) => String.fromCharCodes(
  s.runes.where((c) => c != 0xFE0F && !(c >= 0x1F3FB && c <= 0x1F3FF)),
);

/// Forma limpia -> forma exacta del catálogo. Se construye una vez.
final Map<String, String> _canon3d = {
  for (final g in kColores3d.keys) _limpia3d(g): g,
};

/// La imagen 3D de un emoji, o `null` si no está en el catálogo.
///
/// El nombre del fichero son sus puntos de código en hexadecimal (`1f525.webp`),
/// que es lo único estable de un emoji. Se calcula aquí en vez de llevarlo en el
/// catálogo: son 430 cadenas que no dicen nada que no diga ya el propio emoji.
String? rutaEmoji3d(String emoji) {
  final g = _canon3d[_limpia3d(emoji)];
  if (g == null) return null;
  return 'assets/moods3d/${g.runes.map((c) => c.toRadixString(16)).join('-')}.webp';
}

/// Los tres colores de un mood de catálogo, con la misma gramática que los de
/// una bola: el emoji tiñe su chip igual que la bola tiñe el suyo.
///
/// El color de partida se calculó al generar la imagen, a partir de sus propios
/// píxeles. Deducirlo aquí obligaría a decodificar un WebP antes de poder pintar
/// un chip de 21 px en una lista que se desplaza.
ColoresBola? coloresDe3d(String emoji) {
  final g = _canon3d[_limpia3d(emoji)];
  if (g == null) return null;
  final base = Color(kColores3d[g]!);
  return ColoresBola(base, _clara(base, 0.86), _oscura(base, 0.62));
}

/// Un emoji del catálogo, pintado en 3D.
///
/// Si no está en el catálogo cae al glifo de la fuente, que es lo que hace que
/// los moods de antes —los que se escribieron con el teclado del sistema— sigan
/// enseñando algo. Es un respaldo, no el camino normal: en web la fuente de
/// emoji en color no está garantizada y por eso el catálogo existe.
class Emoji3D extends StatelessWidget {
  const Emoji3D(this.emoji, {super.key, this.size = 40});

  final String emoji;
  final double size;

  @override
  Widget build(BuildContext context) {
    final r = rutaEmoji3d(emoji);
    if (r == null) {
      return SizedBox(
        width: size,
        height: size,
        child: Center(child: Text(emoji, style: TextStyle(fontSize: size * 0.82, color: T.ink))),
      );
    }
    return Image.asset(
      r,
      width: size,
      height: size,
      // Se pintan de 21 a 130 px a partir de un WebP de 160: sin filtrado, a
      // tamaño de chip el emoji se queda con los bordes dentados.
      filterQuality: FilterQuality.medium,
      // Nada de textos alternativos por emoji: no hay 430 nombres traducidos a
      // cinco idiomas, y el mood siempre va acompañado de su frase, que es la
      // que dice de qué va.
      excludeFromSemantics: true,
    );
  }
}

/// La bola compuesta **o** el emoji del catálogo, según lo que lleve el mood.
/// Existe para que ninguna pantalla tenga que preguntar: se le pasan los dos y
/// ella pinta el que haya.
///
/// Sin `comp` ya NO se pinta el glifo de la fuente: se pinta el mismo emoji en
/// 3D. Era lo que quedaba de los emoticonos planos de antes —una cara beis de
/// dos puntos y una raya, o directamente un hueco en web, que no trae fuente de
/// emoji en color— al lado de bolas con volumen. Los dos caminos del creador
/// llegan ahora a la misma clase de dibujo.
class EmojiMoodOTexto extends StatelessWidget {
  const EmojiMoodOTexto({super.key, required this.comp, required this.emoji, this.size = 18});

  final EmojiComp? comp;
  final String emoji;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = comp;
    // El 1.4 no es decorativo: la caja de 100×100 lleva aire arriba (accesorios)
    // y abajo (sombra), así que la bola ocupa menos que su caja. Sin compensar,
    // una bola se vería más pequeña que el emoji de texto de al lado.
    if (c != null) return EmojiMood(c, size: size * 1.4);
    // El 1.2 hace el mismo papel que el 1.4 de la bola: la imagen del catálogo
    // viene cuadrada y el dibujo no llega a los cantos, así que sin compensar
    // se vería más pequeña que la bola de al lado en la misma lista.
    return Emoji3D(emoji, size: size * 1.2);
  }
}

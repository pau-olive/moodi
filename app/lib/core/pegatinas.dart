import 'dart:math';

import 'package:flutter/material.dart';

import 'busqueda.dart' show sinTildes;
import 'pegatinas_catalogo.dart';

export 'pegatinas_catalogo.dart';

/// Las pegatinas del editor de historia.
///
/// **Por qué son imágenes y no emoji.** Antes eran emoji escritos como texto
/// (`'❤️'`, `'🔥'`…) dentro de una capa de texto. En móvil se veían; en web
/// **no salía nada**: Flutter web no trae fuente de emoji en color, así que el
/// glifo se pinta como un hueco. La pegatina existía —se podía arrastrar y
/// escalar— pero era invisible, que es justo lo que reportó el dueño. El mismo
/// problema que ya tuvieron los filtros de la cámara, y la misma solución: no
/// depender de la fuente del navegador y llevar el dibujo dentro de la app.
///
/// Son renders 3D de **Fluent Emoji** (Microsoft, licencia MIT). Procedencia,
/// licencia y el generador, en `app/assets/stickers/README.md` y en
/// `tools/stickers-assets.py`.
///
/// **El catálogo no está aquí**: lo escribe el generador en
/// `pegatinas_catalogo.dart` a partir de `tools/stickers_piezas.py`, para que
/// la lista y los PNG del disco no puedan desincronizarse. Aquí queda sólo lo
/// que se escribe a mano: el modelo, la búsqueda y cómo se pintan.
class Pegatina {
  const Pegatina(this.nombre, this.categoria, this.ingles, {this.baile = Baile.ninguno});

  /// Nombre del fichero sin extensión, dentro de `assets/stickers/`. También es
  /// el nombre en castellano con el que se la encuentra en el buscador.
  final String nombre;

  /// Clave de la categoría a la que pertenece. Ver [kCategoriasPegatinas].
  final String categoria;

  /// El nombre del emoji en Fluent Emoji, en inglés.
  ///
  /// Está aquí **para el buscador**: la app va en cinco idiomas y el nombre del
  /// fichero sólo sirve a quien escriba en castellano. Con el inglés al lado,
  /// "heart" y "corazón" encuentran lo mismo, que cubre a casi todo el mundo
  /// sin traducir trescientas cuarenta y siete palabras a cinco idiomas.
  final String ingles;

  /// El meneo en bucle que hace en el editor. Ver [Baile].
  final Baile baile;

  String get ruta => 'assets/stickers/$nombre.png';
}

/// Cómo se mueve una pegatina animada.
///
/// **Movimientos cortos y lentos, a propósito.** Son adornos sobre una foto: si
/// dan saltos, se comen la foto. Lo que se busca es que se note que están
/// vivas, no que llamen la atención.
enum Baile {
  /// Quieta.
  ninguno,

  /// Late: crece y encoge un poco, como un corazón.
  latido,

  /// Flota: sube y baja despacio.
  flotar,

  /// Se balancea: gira unos pocos grados a un lado y al otro.
  vaiven,

  /// Gira entera, sin parar. Sólo para lo que es redondo (la bola de discoteca).
  vuelta,
}

/// Índice por nombre. Con 347 pegatinas, recorrer la lista entera cada vez que
/// se pinta una capa se nota: la historia con cinco pegatinas hacía cinco
/// barridos por fotograma.
final Map<String, Pegatina> _porNombre = {for (final p in kPegatinas) p.nombre: p};

/// Índice por categoría, en el orden del catálogo.
final Map<String, List<Pegatina>> _porCategoria = () {
  final m = <String, List<Pegatina>>{};
  for (final p in kPegatinas) {
    (m[p.categoria] ??= <Pegatina>[]).add(p);
  }
  return m;
}();

Pegatina? pegatinaPorNombre(String nombre) => _porNombre[nombre];

/// Las pegatinas de una categoría, en orden.
List<Pegatina> pegatinasDe(String categoria) => _porCategoria[categoria] ?? const [];

/// Busca por nombre (castellano) o por el nombre original en inglés.
///
/// Con el catálogo entero delante, doce categorías siguen siendo doce sitios
/// donde mirar: quien sabe que quiere un perro escribe "perro" y se ahorra
/// encontrar la pestaña. Se ordena poniendo delante lo que **empieza** por lo
/// escrito, que es casi siempre lo que se buscaba.
List<Pegatina> buscarPegatinas(String consulta) {
  final q = sinTildes(consulta.trim());
  if (q.isEmpty) return const [];
  final empiezan = <Pegatina>[], contienen = <Pegatina>[];
  for (final p in kPegatinas) {
    final nombre = sinTildes(p.nombre.replaceAll('-', ' '));
    final ingles = sinTildes(p.ingles.replaceAll('-', ' '));
    if (nombre.startsWith(q) || ingles.startsWith(q)) {
      empiezan.add(p);
    } else if (nombre.contains(q) || ingles.contains(q)) {
      contienen.add(p);
    }
  }
  return [...empiezan, ...contienen];
}

/// Una pegatina colocada sobre la historia: cuál, dónde, de qué tamaño y
/// girada cuánto. Igual que una capa de texto, y por lo mismo en fracciones del
/// lienzo: la pantalla del editor y la imagen final no miden lo mismo.
class CapaPegatina {
  const CapaPegatina({
    required this.nombre,
    this.pos = const Offset(0.5, 0.42),
    this.escala = 1,
    this.rotacion = 0,
  });

  final String nombre;
  final Offset pos;
  final double escala, rotacion;

  CapaPegatina copyWith({Offset? pos, double? escala, double? rotacion}) => CapaPegatina(
    nombre: nombre,
    pos: pos ?? this.pos,
    escala: escala ?? this.escala,
    rotacion: rotacion ?? this.rotacion,
  );

  Pegatina? get pegatina => pegatinaPorNombre(nombre);
}

/// Pinta una pegatina, con su meneo si lo tiene.
///
/// `animada` existe porque el meneo es cosa **del editor**. La historia
/// publicada es una imagen aplanada y una imagen no se mueve: lo que se
/// congela es el fotograma en el que estuviera. Por eso al aplanar se pinta
/// con `animada: false`, en su postura de reposo, y así lo que se publica es
/// exactamente lo que se estaba viendo quieto.
///
/// **Cada PNG se pide cuando se va a ver, no antes.** `Image.asset` en web es
/// una petición HTTP al fichero suelto, y la rejilla de la hoja sólo construye
/// las casillas visibles: abrir la hoja baja la veintena que se ve, no las 347.
/// Por eso no hay ningún `precacheImage` aquí, y no debe haberlo.
class PegatinaView extends StatefulWidget {
  const PegatinaView({super.key, required this.nombre, this.lado = 120, this.animada = true});

  final String nombre;
  final double lado;
  final bool animada;

  @override
  State<PegatinaView> createState() => _PegatinaViewState();
}

class _PegatinaViewState extends State<PegatinaView> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );

  @override
  void initState() {
    super.initState();
    if (widget.animada) _c.repeat();
  }

  @override
  void didUpdateWidget(PegatinaView v) {
    super.didUpdateWidget(v);
    if (widget.animada && !_c.isAnimating) {
      _c.repeat();
    } else if (!widget.animada && _c.isAnimating) {
      _c.stop();
      _c.value = 0;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = pegatinaPorNombre(widget.nombre);
    // Una pegatina que no está en el catálogo no se pinta como un cuadro roto:
    // no se pinta y ya. Pasa si se quita un asset y queda una historia vieja.
    if (p == null) return SizedBox(width: widget.lado, height: widget.lado);
    // `cacheWidth`: en la hoja se pintan a 52 px y el PNG es de 224. Sin esto,
    // veinte casillas visibles guardan veinte mapas de bits de 224² en memoria
    // para enseñar miniaturas.
    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1;
    final img = Image.asset(
      p.ruta,
      width: widget.lado,
      height: widget.lado,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      cacheWidth: (widget.lado * dpr).round().clamp(32, 224),
    );
    if (!widget.animada || p.baile == Baile.ninguno) return img;
    return AnimatedBuilder(
      animation: _c,
      builder: (_, hijo) {
        final t = _c.value;
        // Una vuelta entera de seno por ciclo: empieza y acaba en reposo, así
        // el bucle no da tirón al reengancharse.
        final onda = sin(t * 2 * pi);
        return switch (p.baile) {
          Baile.latido => Transform.scale(scale: 1 + onda * 0.06, child: hijo),
          Baile.flotar => Transform.translate(offset: Offset(0, onda * widget.lado * 0.05), child: hijo),
          Baile.vaiven => Transform.rotate(angle: onda * 0.10, child: hijo),
          Baile.vuelta => Transform.rotate(angle: t * 2 * pi, child: hijo),
          Baile.ninguno => hijo!,
        };
      },
      child: img,
    );
  }
}

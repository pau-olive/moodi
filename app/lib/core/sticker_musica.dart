import 'dart:math';

import 'package:flutter/material.dart';

import 'pixabay.dart';
import 'tokens.dart';

/// El sticker de música que se pega encima de una historia.
///
/// Vive en `core/` y no en una pantalla porque lo pintan tres sitios: el
/// editor de historia (mientras se coloca), el editor del propio sticker
/// (la vista previa) y —cuando se aplana la foto— el lienzo que se sube. Que
/// sea el mismo widget en los tres es justo lo que garantiza que lo que ves
/// mientras lo colocas es lo que acaba en la imagen.

/// Los formatos del sticker. El orden es el de la fila de botones del editor.
enum FormatoSticker {
  /// Botón tachado: la canción **suena** pero no se ve nada encima de la foto.
  ninguno,

  /// Disco de vinilo girando con la portada en el centro, título y artista
  /// debajo.
  vinilo,

  /// Portada cuadrada grande con el título y el artista debajo.
  portada,

  /// Tarjeta blanca compacta horizontal: portada pequeña + título + artista.
  tarjeta,

  /// "Solo música": la letra a pantalla grande. moodi no tiene catálogo de
  /// letras (ver [letraNoDisponible]), así que hoy siempre sale el aviso.
  letra,
}

/// Lo que se guarda de un sticker colocado: qué canción, en qué formato, dónde
/// y de qué tamaño.
///
/// La posición va en **fracción del lienzo** (0..1) y no en píxeles: el editor
/// se pinta al tamaño de la pantalla y la foto se aplana a la resolución de la
/// imagen, que casi nunca es la misma. Con fracciones, el sticker cae en el
/// mismo sitio en las dos.
class StickerMusica {
  const StickerMusica({
    required this.track,
    // La PORTADA GRANDE es la que sale al elegir canción. Es lo que pidió el
    // dueño: se entra por ella y los demás formatos siguen en la fila de
    // cambio de formato, un toque más allá.
    this.formato = FormatoSticker.portada,
    this.pos = const Offset(0.5, 0.22),
    this.escala = 1.0,
    this.color = T.pink,
    this.inicio = 0,
    this.duracion = kMusicaFragmentoPorDefecto,
  });

  final PixabayTrack track;
  final FormatoSticker formato;
  final Offset pos;
  final double escala;

  /// El color de la rueda de color de la cabecera. Tiñe el marco del sticker.
  final Color color;

  /// El fragmento elegido, en segundos.
  final int inicio, duracion;

  StickerMusica copyWith({
    PixabayTrack? track,
    FormatoSticker? formato,
    Offset? pos,
    double? escala,
    Color? color,
    int? inicio,
    int? duracion,
  }) => StickerMusica(
    track: track ?? this.track,
    formato: formato ?? this.formato,
    pos: pos ?? this.pos,
    escala: escala ?? this.escala,
    color: color ?? this.color,
    inicio: inicio ?? this.inicio,
    duracion: duracion ?? this.duracion,
  );
}

/// Portada de una canción.
///
/// Casi ninguna la tiene: el audio CC0 de Freesound no lleva carátula y las
/// pistas incluidas en moodi tampoco. En vez de un cuadro gris igual para
/// todas, se **dibuja** una: un degradado sacado del identificador de la
/// canción, o sea siempre el mismo para la misma canción y distinto entre
/// canciones. Se reconocen de un vistazo en la lista, que es para lo que sirve
/// una portada.
class PortadaMusica extends StatelessWidget {
  const PortadaMusica(this.track, {super.key, this.lado = 52, this.radio = 10});

  final PixabayTrack track;
  final double lado, radio;

  /// Dos colores estables por canción, del arco de la marca (rosa · lila ·
  /// ámbar), nunca fuera de paleta.
  static (Color, Color) coloresDe(String id) {
    var h = 0;
    for (final c in id.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    const paleta = [T.pink, T.lilac, T.amber, T.pinkOn, T.lilacOn];
    final a = paleta[h % paleta.length];
    final b = paleta[(h ~/ paleta.length + 1) % paleta.length];
    return (a, a == b ? T.pink : b);
  }

  @override
  Widget build(BuildContext context) {
    final (a, b) = coloresDe(track.id);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radio),
      child: SizedBox(
        width: lado,
        height: lado,
        child: track.portadaUrl.isNotEmpty
            ? Image.network(
                track.portadaUrl,
                fit: BoxFit.cover,
                // Si la carátula de red no carga, la dibujada: nunca un hueco.
                errorBuilder: (_, _, _) => _Degradado(a: a, b: b, lado: lado, titulo: track.titulo),
              )
            : _Degradado(a: a, b: b, lado: lado, titulo: track.titulo),
      ),
    );
  }
}

/// La carátula que se **dibuja** cuando la canción no trae ninguna.
///
/// Hace falta de verdad: el catálogo de audio libre (Freesound vía Openverse)
/// casi nunca tiene carátula, y las pistas incluidas en la app tampoco. Sin
/// esto, el sticker de música —que es justo el que enseña la carátula a lo
/// grande— saldría con un cuadrado vacío o con el mismo icono de nota en todas,
/// que es lo mismo que no tener carátula.
///
/// Se dibuja **a partir del identificador de la canción**, así que es estable
/// (la misma canción tiene siempre la misma) y distinta entre canciones: dos
/// colores de la paleta moodi, un brillo en diagonal para que no se lea como
/// un rectángulo plano, y la inicial del título a lo grande. Con el título
/// dentro deja de parecer un color de relleno y pasa a parecer una portada.
class _Degradado extends StatelessWidget {
  const _Degradado({required this.a, required this.b, required this.lado, this.titulo = ''});

  final Color a, b;
  final double lado;
  final String titulo;

  /// La letra que va en el centro. La primera del título que sea una letra o
  /// un número; si el título no da ninguna (títulos raros del catálogo), se cae
  /// a la nota de música antes que dejar un cuadro mudo.
  String get _inicial {
    for (final c in titulo.trim().toUpperCase().characters) {
      if (RegExp(r'[A-ZÁÉÍÓÚÑ0-9]').hasMatch(c)) return c;
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final inicial = _inicial;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [a, b]),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Brillo en diagonal: es lo que le da bulto y hace que no parezca un
          // rectángulo de color.
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [T.white.withValues(alpha: 0.22), T.white.withValues(alpha: 0.0)],
              ),
            ),
          ),
          Center(
            child: inicial.isEmpty
                ? Icon(Icons.music_note, size: lado * 0.42, color: T.white.withValues(alpha: 0.9))
                : Text(
                    inicial,
                    style: TextStyle(
                      fontSize: lado * 0.46,
                      height: 1,
                      fontWeight: FontWeight.w800,
                      color: T.white.withValues(alpha: 0.92),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Las cuatro barritas de ecualizador que van dentro de la carátula.
///
/// Blancas y semitransparentes para que se lean sobre cualquier portada, clara
/// u oscura. `animado` las mueve; al aplanar la foto se quedan quietas, porque
/// una imagen no se mueve y lo que se publica es lo que se está viendo.
class _Ecualizador extends StatefulWidget {
  const _Ecualizador({this.animado = true});

  final bool animado;

  @override
  State<_Ecualizador> createState() => _EcualizadorState();
}

class _EcualizadorState extends State<_Ecualizador> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  /// Alturas de reposo, distintas entre sí: quietas tienen que seguir
  /// pareciendo un ecualizador y no cuatro palitos iguales.
  static const _base = [0.45, 0.95, 0.65, 0.30];

  @override
  void initState() {
    super.initState();
    if (widget.animado) _c.repeat();
  }

  @override
  void didUpdateWidget(_Ecualizador v) {
    super.didUpdateWidget(v);
    if (widget.animado && !_c.isAnimating) {
      _c.repeat();
    } else if (!widget.animado && _c.isAnimating) {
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
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (_, _) => SizedBox(
      height: 18,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < _base.length; i++) ...[
            if (i > 0) const SizedBox(width: 3),
            Container(
              width: 3,
              height: 18 * (widget.animado
                  ? (0.28 + 0.72 * (0.5 + 0.5 * sin((_c.value * 2 * pi) + i * 1.7))).clamp(0.2, 1.0)
                  : _base[i]),
              decoration: BoxDecoration(
                color: T.white.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

/// El sticker, pintado. `girando` mueve el vinilo; se apaga al aplanar la foto
/// (una imagen fija no gira) y en las miniaturas de la fila de formatos.
class StickerMusicaView extends StatefulWidget {
  const StickerMusicaView({
    super.key,
    required this.sticker,
    this.girando = true,
    this.anchoLetra = 300,
  });

  final StickerMusica sticker;
  final bool girando;

  /// Ancho disponible para el formato "solo música", que es el único que se
  /// pinta a lo grande y necesita saber cuánto sitio tiene.
  final double anchoLetra;

  @override
  State<StickerMusicaView> createState() => _StickerMusicaViewState();
}

class _StickerMusicaViewState extends State<StickerMusicaView> with SingleTickerProviderStateMixin {
  late final AnimationController _giro = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  );

  @override
  void initState() {
    super.initState();
    if (widget.girando) _giro.repeat();
  }

  @override
  void didUpdateWidget(covariant StickerMusicaView old) {
    super.didUpdateWidget(old);
    final quiere = widget.girando && widget.sticker.formato == FormatoSticker.vinilo;
    if (quiere && !_giro.isAnimating) {
      _giro.repeat();
    } else if (!quiere && _giro.isAnimating) {
      _giro.stop();
    }
  }

  @override
  void dispose() {
    _giro.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.sticker;
    switch (s.formato) {
      case FormatoSticker.ninguno:
        return const SizedBox.shrink();
      case FormatoSticker.vinilo:
        return _vinilo(s);
      case FormatoSticker.portada:
        return _portadaGrande(s);
      case FormatoSticker.tarjeta:
        return _tarjeta(s);
      case FormatoSticker.letra:
        return _letra(s);
    }
  }

  // ── (2) Disco de vinilo ────────────────────────────────────────────────
  Widget _vinilo(StickerMusica s) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      RotationTransition(
        turns: _giro,
        child: Container(
          width: 132,
          height: 132,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const RadialGradient(
              colors: [Color(0xFF2A2A2E), Color(0xFF141416), Color(0xFF2A2A2E), Color(0xFF0E0E10)],
              stops: [0.32, 0.5, 0.72, 1.0],
            ),
            border: Border.all(color: s.color, width: 3),
            boxShadow: T.e2,
          ),
          child: Center(
            child: Stack(
              alignment: Alignment.center,
              children: [
                ClipOval(child: PortadaMusica(s.track, lado: 62, radio: 0)),
                // El agujero del disco. Sin él el vinilo parece un plato.
                Container(
                  width: 12,
                  height: 12,
                  decoration: const BoxDecoration(color: T.ink, shape: BoxShape.circle),
                ),
              ],
            ),
          ),
        ),
      ),
      const SizedBox(height: 10),
      _TituloArtista(s, ancho: 190, alineado: TextAlign.center, sobreFoto: true),
    ],
  );

  // ── (3) Portada cuadrada grande ────────────────────────────────────────
  /// El formato por defecto, y el que pidió el dueño.
  ///
  /// **Sin caja ni fondo alrededor**: la carátula se apoya directamente sobre
  /// la foto y el título y el artista van debajo, sueltos, en blanco con
  /// sombra. Antes esto iba metido en un recuadro oscuro con borde de color, y
  /// lo que se veía era el recuadro, no la carátula. Lo que tiene que mandar
  /// aquí es la portada del disco.
  Widget _portadaGrande(StickerMusica s) => SizedBox(
    width: 200,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Stack(
          children: [
            // La sombra va en la carátula, no en una caja: es lo que la
            // despega de la foto sin dibujar un marco.
            DecoratedBox(
              decoration: BoxDecoration(borderRadius: T.brLg, boxShadow: T.e2),
              child: PortadaMusica(s.track, lado: 200, radio: T.rLg),
            ),
            // El ecualizador, abajo a la izquierda DENTRO de la carátula: es lo
            // que dice "esto suena" sin escribirlo.
            Positioned(
              left: 12,
              bottom: 12,
              child: _Ecualizador(animado: widget.girando),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _TituloArtista(s, ancho: 200, alineado: TextAlign.center, sobreFoto: true),
      ],
    ),
  );

  // ── (4) Tarjeta blanca compacta ────────────────────────────────────────
  Widget _tarjeta(StickerMusica s) => Container(
    padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
    decoration: BoxDecoration(
      color: T.white,
      borderRadius: T.brFull,
      boxShadow: T.e2,
      border: Border.all(color: s.color, width: 2),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        PortadaMusica(s.track, lado: 40, radio: T.rFull),
        const SizedBox(width: 10),
        Icon(Icons.music_note, size: 16, color: s.color),
        const SizedBox(width: 6),
        _TituloArtista(s, ancho: 150, alineado: TextAlign.left, sobreFoto: false),
      ],
    ),
  );

  // ── (5) "Solo música": la letra a pantalla grande ──────────────────────
  Widget _letra(StickerMusica s) => SizedBox(
    width: widget.anchoLetra,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(color: s.color, borderRadius: T.brFull),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.graphic_eq, size: 15, color: T.white),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  s.track.titulo,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.caption.copyWith(fontWeight: FontWeight.w700, color: T.white),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text(
          letraNoDisponible,
          textAlign: TextAlign.center,
          style: T.title.copyWith(
            fontSize: 26,
            fontWeight: FontWeight.w700,
            color: T.white,
            shadows: const [Shadow(color: Color(0x99000000), blurRadius: 10)],
          ),
        ),
      ],
    ),
  );
}

/// El aviso del formato "solo música".
///
/// **No hay letras.** Ni Pixabay Music ni Openverse/Freesound dan la letra de
/// sus pistas —la mayoría son instrumentales— y los catálogos que sí las
/// tienen (Musixmatch, Genius) son de pago y con licencia por uso. Así que el
/// formato existe, se puede elegir y enseña exactamente lo que enseña la
/// referencia cuando no hay letra. El día que haya proveedor, esto es lo único
/// que hay que cambiar.
///
/// Se deja aquí y no en los `.arb` a posta: es una cadena de producto que se
/// traduce, y el editor la pasa traducida cuando la tiene a mano; este valor
/// es el respaldo en castellano para cuando se pinta sin `BuildContext`
/// (aplanado de la foto).
const letraNoDisponible = 'La letra de esta canción no está disponible';

class _TituloArtista extends StatelessWidget {
  const _TituloArtista(this.s, {required this.ancho, required this.alineado, required this.sobreFoto});

  final StickerMusica s;
  final double ancho;
  final TextAlign alineado;
  final bool sobreFoto;

  @override
  Widget build(BuildContext context) {
    final color = sobreFoto ? T.white : T.ink;
    final segundo = sobreFoto ? T.white.withValues(alpha: 0.8) : T.gray500;
    final dur = s.duracion > 0 ? s.duracion : s.track.duracion;
    return SizedBox(
      width: ancho,
      child: Column(
        crossAxisAlignment: alineado == TextAlign.center ? CrossAxisAlignment.center : CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            s.track.titulo,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: alineado,
            style: T.label.copyWith(
              fontWeight: FontWeight.w700,
              color: color,
              shadows: sobreFoto ? const [Shadow(color: Color(0x99000000), blurRadius: 6)] : null,
            ),
          ),
          Text(
            '${s.track.artista} · ${formatoDuracion(dur)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: alineado,
            style: T.caption.copyWith(
              fontSize: 12,
              color: segundo,
              shadows: sobreFoto ? const [Shadow(color: Color(0x99000000), blurRadius: 6)] : null,
            ),
          ),
        ],
      ),
    );
  }
}

/// Segundos → `m:ss`, que es como se lee una duración de canción.
String formatoDuracion(int segundos) {
  final s = max(0, segundos);
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

/// Onda de audio **falsa pero estable**.
///
/// El editor enseña una onda recortable, y para dibujar la de verdad habría
/// que descargar el mp3 entero y decodificarlo en el hilo de la interfaz —en
/// web, sin `dart:ffi`, y para una pista que a lo mejor se descarta al
/// segundo—. Lo que se dibuja es una silueta generada a partir del
/// identificador de la canción: siempre la misma para la misma canción,
/// distinta entre canciones, y con la forma de una onda. No miente sobre nada
/// que el usuario vaya a comprobar: lo que recorta son segundos, y esos sí son
/// los de verdad.
List<double> ondaDe(String id, {int barras = 96}) {
  var semilla = 0;
  for (final c in id.codeUnits) {
    semilla = (semilla * 33 + c) & 0x7fffffff;
  }
  final r = Random(semilla);
  final out = <double>[];
  var v = 0.5;
  for (var i = 0; i < barras; i++) {
    v = (v + (r.nextDouble() - 0.5) * 0.55).clamp(0.12, 1.0);
    // Un latido lento por encima del ruido: sin él parece estática, no música.
    final latido = 0.72 + 0.28 * sin(i / barras * pi * 6);
    out.add((v * latido).clamp(0.1, 1.0));
  }
  return out;
}

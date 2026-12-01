/// ── S·RESUMEN · «Tu agosto» ────────────────────────────────────────────────
///
/// El resumen del mes, presentado COMO UNA HISTORIA: pantallas a pantalla
/// completa que pasan solas, con la misma mecánica del visor
/// (`screens/historia.dart`) — barra de progreso por tarjeta, toque a los lados
/// para ir y volver, mantener pulsado para pausar, arrastrar hacia abajo para
/// salir.
///
/// Diseño, tarjetas, descartes y privacidad: `docs/resumen-mensual.md`.
///
/// POR QUÉ NO REUSA `historia.dart` DIRECTAMENTE. Aquel visor está montado
/// sobre un `PageView` **de personas** con un cubo 3D y un montón de estado que
/// no aplica aquí (vistas, me gusta, denuncias, una vez, vídeo). Copiar la
/// MECÁNICA —cinco segundos, barra, toques— es media pantalla; heredar su
/// estado sería arrastrar la otra media para nada. Y además ese fichero lo está
/// tocando otro agente.
///
/// LO QUE ESTA PANTALLA NO ENSEÑA, y no es un olvido:
///  · ningún sitio, ningún barrio, ningún mapa;
///  · ninguna otra persona, ni con nombre ni sin él — los corazones salen
///    contados y sin remite, que es como nacieron;
///  · la FECHA de la noche más larga: sale el día de la semana. Una fecha
///    exacta más una hora punta, en una captura, es el horario de alguien.
library;

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/backend.dart';
import '../core/catalogo_musica.dart';
import '../core/emoji_builder.dart';
import '../core/i18n.dart';
import '../core/mood.dart';
import '../core/resumen_textos.dart';
import '../core/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/meta_share.dart';
import '../state.dart';
import 'musica.dart';

/// Lo que devuelve la callable `miResumen`: claves y números, ni una frase.
/// La frase la monta esta pantalla, en el idioma de quien mira.
class ResumenMes {
  const ResumenMes({
    required this.hay,
    required this.mes,
    this.motivo,
    this.moodTop,
    this.moodVeces = 0,
    this.frase,
    this.fraseVeces = 0,
    this.horaPunta,
    this.nocheDow,
    this.nocheCosas = 0,
    this.corazones = 0,
    this.historias = 0,
  });

  final bool hay;
  final String mes;

  /// `sinDatos` o `pocoUso`. Los dos se pintan IGUAL: a quien no llega no se le
  /// dice cuánto le ha faltado (docs §5.5).
  final String? motivo;

  final String? moodTop;
  final int moodVeces;
  final String? frase;
  final int fraseVeces;

  /// 2330 = 23:30. Redondeado a la media hora a propósito.
  final int? horaPunta;
  final int? nocheDow;
  final int nocheCosas;
  final int corazones;
  final int historias;

  Mood? get mood => Mood.fromKey(moodTop);

  static ResumenMes desde(Map<Object?, Object?> m) {
    int i(String k) => (m[k] as num?)?.toInt() ?? 0;
    return ResumenMes(
      hay: m['hay'] == true,
      mes: (m['mes'] as String?) ?? '',
      motivo: m['motivo'] as String?,
      moodTop: m['moodTop'] as String?,
      moodVeces: i('moodVeces'),
      frase: m['frase'] as String?,
      fraseVeces: i('fraseVeces'),
      horaPunta: m['horaPunta'] == null ? null : i('horaPunta'),
      nocheDow: m['nocheDow'] == null ? null : i('nocheDow'),
      nocheCosas: i('nocheCosas'),
      corazones: i('corazones'),
      historias: i('historias'),
    );
  }
}

/// EL MOOD ELIGE LA BANDA SONORA.
///
/// Decisión: la pista **la propone el resumen** y se puede cambiar. La gracia
/// es que tu mes tenga banda sonora sin que tengas que buscarla; y como es una
/// propuesta y no una imposición, el que quiera otra la cambia en un toque.
///
/// El mapa va de mood a GRUPO del catálogo (`kGruposMusica`), que son
/// identificadores, no texto: no hay nada que traducir. Y se resuelve en la
/// app y no en el servidor a propósito — el catálogo es un JSON remoto que
/// cambia solo, y el servidor no tiene por qué saber qué géneros existen hoy.
const _musicaDeMood = <String, String>{
  'fiesta': 'fiesta',           // Dance
  'after': 'electronica',
  'conocer_gente': 'urbano',
  'buen_rollo': 'acustica',
  'relax': 'chill',             // Lo-fi
  'no_molestar': 'ambiente',
};

Future<void> abrirResumenMes(BuildContext context, {String? mes}) async {
  final m = mes ?? _mesActual();
  await Navigator.of(context).push(MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => ResumenMesScreen(mes: m),
  ));
}

String _mesActual() {
  final n = DateTime.now();
  return '${n.year}-${n.month.toString().padLeft(2, '0')}';
}

class ResumenMesScreen extends ConsumerStatefulWidget {
  const ResumenMesScreen({super.key, required this.mes});
  final String mes;

  @override
  ConsumerState<ResumenMesScreen> createState() => _ResumenMesScreenState();
}

class _ResumenMesScreenState extends ConsumerState<ResumenMesScreen>
    with SingleTickerProviderStateMixin {
  /// Cinco segundos por tarjeta: la misma constante que el visor de historias
  /// (`historia.dart`, `_porFoto`). Que las dos cosas se pasen al mismo ritmo
  /// no es casualidad, es lo que hace que esto se lea como una historia.
  static const _porTarjeta = Duration(seconds: 5);

  late final AnimationController _barra =
      AnimationController(vsync: this, duration: _porTarjeta)
        ..addStatusListener((s) {
          if (s == AnimationStatus.completed) _siguiente();
        });

  ResumenMes? _datos;
  Object? _error;
  int _i = 0;
  bool _pausado = false;

  final _player = AudioPlayer();
  StreamSubscription<Duration>? _audioSub;
  PistaCatalogo? _pista;

  /// Una clave por tarjeta para poder aplanar SÓLO la que se comparte.
  final _claves = <int, GlobalKey>{};

  List<_Tarjeta> _tarjetas = const [];

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void dispose() {
    _barra.dispose();
    _audioSub?.cancel();
    _player.dispose();
    super.dispose();
  }

  Future<void> _cargar() async {
    try {
      final repo = ref.read(repoProvider);
      final r = await Backend.callable(repo.fns, 'miResumen').call({'mes': widget.mes});
      final d = ResumenMes.desde((r.data as Map).cast<Object?, Object?>());
      if (!mounted) return;
      setState(() {
        _datos = d;
        _tarjetas = d.hay ? _construye(d) : const [];
      });
      if (d.hay) {
        _barra.forward(from: 0);
        unawaited(_ponMusica(d));
      }
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  /// EL ORDEN: de lo pequeño a lo grande, y el mood al final.
  ///
  /// Es la estructura que hace que un Wrapped se lea como una historia y no
  /// como un panel: gancho, acumulación, y el dato que define a la persona
  /// guardado para el final. La portada y la tarjeta de la frase son las de
  /// PALABRAS, que son las que se comparten (docs §6).
  ///
  /// Una tarjeta sin dato NO se rellena: se cae. El pase tiene longitud
  /// variable, y un resumen corto y verdadero es mejor que uno largo y relleno.
  List<_Tarjeta> _construye(ResumenMes d) {
    final t = <_Tarjeta>[_Tarjeta.portada];
    if (d.horaPunta != null) t.add(_Tarjeta.hora);
    if ((d.frase ?? '').isNotEmpty) t.add(_Tarjeta.frase);
    if (d.nocheDow != null && d.nocheCosas > 0) t.add(_Tarjeta.noche);
    if (d.corazones > 0) t.add(_Tarjeta.corazones);
    if (d.mood != null) t.add(_Tarjeta.mood);
    return t;
  }

  // ── Música ─────────────────────────────────────────────────────────────

  Future<void> _ponMusica(ResumenMes d) async {
    await aseguraCatalogo();
    final grupo = _musicaDeMood[d.moodTop] ?? 'chill';
    var lista = pistasDelGrupo(grupo);
    // Sin catálogo (o sin red) no hay música y no pasa nada: el resumen se ve
    // igual. Enseñar un error por una canción sería romper lo que sí funciona.
    if (lista.isEmpty) lista = pistasDelGrupo(null);
    if (lista.isEmpty || !mounted) return;
    // La misma persona y el mismo mes suenan siempre igual: el resumen es una
    // cosa concreta, no una tómbola que cambia cada vez que se abre.
    final semilla = widget.mes.hashCode ^ (d.moodTop ?? '').hashCode;
    await _sonar(lista[math.Random(semilla).nextInt(lista.length)]);
  }

  Future<void> _sonar(PistaCatalogo p) async {
    await _audioSub?.cancel();
    if (!mounted) return;
    setState(() => _pista = p);
    try {
      _audioSub = await sonarFragmentoEnBucle(
        _player,
        p.track.previewUrl,
        inicio: 0,
        duracion: 30,
      );
    } catch (e) {
      debugPrint('resumen: no se pudo sonar la música: $e');
    }
  }

  Future<void> _otraCancion() async {
    final d = _datos;
    if (d == null) return;
    final grupo = _musicaDeMood[d.moodTop] ?? 'chill';
    final lista = pistasDelGrupo(grupo);
    if (lista.length < 2) return;
    final actual = _pista?.track.id;
    final otras = [for (final p in lista) if (p.track.id != actual) p];
    await _sonar(otras[math.Random().nextInt(otras.length)]);
  }

  // ── Mecánica del pase ──────────────────────────────────────────────────

  void _siguiente() {
    if (_i >= _tarjetas.length - 1) {
      Navigator.of(context).maybePop();
      return;
    }
    setState(() => _i += 1);
    _barra.forward(from: 0);
  }

  void _anterior() {
    if (_i == 0) {
      _barra.forward(from: 0);
      return;
    }
    setState(() => _i -= 1);
    _barra.forward(from: 0);
  }

  void _pausa(bool v) {
    if (_pausado == v) return;
    setState(() => _pausado = v);
    if (v) {
      _barra.stop();
      _player.pause();
    } else {
      _barra.forward();
      _player.resume();
    }
  }

  // ── Compartir ──────────────────────────────────────────────────────────

  /// Aplana la tarjeta a PNG **en el propio aparato**, igual que
  /// `screens/share.dart` y que el editor de historias: `RepaintBoundary` +
  /// `toImage`. No hay que subir nada ni montar un renderizador en el servidor,
  /// y funciona igual en web y en Android.
  Future<Uint8List?> _png(int i) async {
    final obj = _claves[i]?.currentContext?.findRenderObject();
    if (obj is! RenderRepaintBoundary) return null;
    final img = await obj.toImage(pixelRatio: 3);
    final datos = await img.toByteData(format: ui.ImageByteFormat.png);
    img.dispose();
    return datos?.buffer.asUint8List();
  }

  Future<void> _compartir() async {
    _pausa(true);
    final bytes = await _png(_i);
    if (bytes == null || !mounted) return;
    try {
      await MetaShare.compartirImagen(bytes: bytes, texto: '');
    } catch (e) {
      debugPrint('resumen: no se pudo compartir: $e');
    }
  }

  // ── Pintado ────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final rt = RT.de(context);
    final d = _datos;

    if (_error != null) {
      return _Marco(child: Center(child: Text('$_error', style: T.caption.copyWith(color: T.white))));
    }
    if (d == null) {
      return _Marco(child: Center(child: Text(context.t.resumenCargando, style: T.body.copyWith(color: T.white))));
    }
    if (!d.hay) return _SinResumen(mes: d.mes);

    final tarjeta = _tarjetas[_i];
    final mood = d.mood ?? Mood.buenRollo;
    _claves.putIfAbsent(_i, GlobalKey.new);

    return Scaffold(
      backgroundColor: T.ink,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onLongPressStart: (_) => _pausa(true),
        onLongPressEnd: (_) => _pausa(false),
        // Arrastrar hacia abajo cierra, como en el visor de historias.
        onVerticalDragEnd: (dt) {
          if ((dt.primaryVelocity ?? 0) > 300) Navigator.of(context).maybePop();
        },
        child: Stack(
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                key: _claves[_i],
                child: _Fondo(
                  mood: mood,
                  // El crédito de la música va DENTRO de lo que se comparte,
                  // no en una hoja de la app que nadie de fuera va a ver: es la
                  // condición de la licencia CC-BY del catálogo.
                  credito: _pista,
                  child: _Contenido(tarjeta: tarjeta, d: d, rt: rt, mood: mood),
                ),
              ),
            ),

            // Los toques de avanzar y volver, uno a cada lado.
            Row(children: [
              Expanded(child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: _anterior)),
              Expanded(child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: _siguiente)),
            ]),

            SafeArea(
              child: Column(children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: T.s3, vertical: T.s2),
                  child: Row(children: [
                    for (var k = 0; k < _tarjetas.length; k++)
                      Expanded(child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: _Progreso(barra: _barra, i: k, actual: _i),
                      )),
                  ]),
                ),
                const Spacer(),
                // Los botones se levantan por encima del pie.
                //
                // Abajo del todo van el crédito de la canción y la marca, que
                // viven DENTRO del `RepaintBoundary` porque tienen que salir en
                // la imagen compartida. Los botones no salen en la imagen —van
                // por fuera, en este `Stack`—, pero sí se veían encima de la
                // marca en pantalla. Se suben, y así el pie se lee en los dos
                // sitios.
                Padding(
                  padding: const EdgeInsets.only(bottom: 104, left: T.s5, right: T.s5),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    _Boton(icono: Icons.ios_share, texto: context.t.resumenCompartir, onTap: _compartir),
                    if (_pista != null) ...[
                      const SizedBox(width: T.s3),
                      _Boton(icono: Icons.music_note, texto: context.t.resumenCambiarMusica, onTap: _otraCancion),
                    ],
                  ]),
                ),
              ]),
            ),

            Positioned(
              top: 0, right: 0,
              child: SafeArea(child: IconButton(
                icon: const Icon(Icons.close, color: T.white),
                onPressed: () => Navigator.of(context).maybePop(),
              )),
            ),
          ],
        ),
      ),
    );
  }
}

enum _Tarjeta { portada, hora, frase, noche, corazones, mood }

/// El fondo: el color del mood, en degradado, con el crédito al pie.
class _Fondo extends StatelessWidget {
  const _Fondo({required this.mood, required this.child, this.credito});
  final Mood mood;
  final Widget child;
  final PistaCatalogo? credito;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [mood.solid, Color.lerp(mood.solid, T.ink, 0.65)!],
      ),
    ),
    child: Stack(children: [
      Positioned.fill(child: child),
      // ── EL CRÉDITO ─────────────────────────────────────────────────────
      // Va aquí, dentro del `RepaintBoundary` que se aplana, y NO en una hoja
      // de la app: un resumen está hecho para salir de moodi, y la licencia
      // CC-BY obliga a acreditar al autor **allí donde se use la obra**. Si el
      // crédito viviera sólo en una pantalla de ajustes, cada imagen
      // compartida sería un incumplimiento.
      //
      // Cuando la pista NO exige atribución (CC0, dominio público) se enseña
      // igualmente el título y el artista: no cuesta nada y es lo honrado.
      if (credito != null)
        Positioned(
          left: T.s5, right: T.s5, bottom: 76,
          child: Opacity(
            opacity: 0.72,
            child: Text(
              credito!.exigeAtribucion
                  ? credito!.credito
                  : '♪ ${credito!.track.titulo} · ${credito!.track.artista}'
                      '${credito!.licencia.isEmpty ? '' : ' · ${credito!.licencia}'}',
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: T.overline.copyWith(color: T.white, fontSize: 9, height: 1.35),
            ),
          ),
        ),
      Positioned(
        left: 0, right: 0, bottom: T.s5,
        child: Opacity(
          opacity: 0.5,
          child: Text('moodi', textAlign: TextAlign.center,
              style: T.overline.copyWith(color: T.white, letterSpacing: 2)),
        ),
      ),
    ]),
  );
}

/// **Una tarjeta, un dato.** La prueba es que la captura se entienda sola, en
/// el móvil de un desconocido, sin la app y sin contexto: dos datos en la misma
/// tarjeta y ya no hay nada que capturar.
class _Contenido extends StatelessWidget {
  const _Contenido({required this.tarjeta, required this.d, required this.rt, required this.mood});
  final _Tarjeta tarjeta;
  final ResumenMes d;
  final RT rt;
  final Mood mood;

  @override
  Widget build(BuildContext context) {
    final mes = int.tryParse(d.mes.split('-').last) ?? 1;
    return Center(child: Padding(
      padding: const EdgeInsets.fromLTRB(T.s6, 96, T.s6, 168),
      child: switch (tarjeta) {
        // PORTADA: palabras, no números (docs §6).
        _Tarjeta.portada => _Pila(
          arriba: context.t.resumenPortadaPie,
          grande: context.t.resumenTuMes(rt.nombreMes(mes)),
          emoji: mood.emoji3d,
        ),
        _Tarjeta.hora => _Pila(
          arriba: context.t.resumenHoraTitulo,
          grande: '${(d.horaPunta! ~/ 100).toString().padLeft(2, '0')}:'
                  '${(d.horaPunta! % 100).toString().padLeft(2, '0')}',
        ),
        // La tarjeta de PALABRAS: la que la gente comparte, porque la cita a
        // ella y no la puntúa.
        _Tarjeta.frase => _Pila(
          arriba: context.t.resumenFraseTitulo,
          grande: '«${d.frase}»',
          abajo: context.t.resumenFraseVeces(d.fraseVeces),
          encoge: true,
        ),
        _Tarjeta.noche => _Pila(
          arriba: context.t.resumenNocheTitulo,
          grande: rt.diaSemana(d.nocheDow!),
          abajo: context.t.resumenNocheCosas(d.nocheCosas),
        ),
        _Tarjeta.corazones => _Pila(
          arriba: context.t.resumenCorazonesTitulo,
          grande: '${d.corazones}',
          abajo: context.t.resumenCorazonesPie,
        ),
        // EL REVELADO, al final.
        _Tarjeta.mood => _Pila(
          arriba: context.t.resumenMoodTitulo,
          grande: mood.etiqueta(context.t),
          abajo: context.t.resumenMoodVeces(d.moodVeces),
          emoji: mood.emoji3d,
        ),
      },
    ));
  }
}

class _Pila extends StatelessWidget {
  const _Pila({required this.arriba, required this.grande, this.abajo, this.emoji, this.encoge = false});
  final String arriba;
  final String grande;
  final String? abajo;
  final String? emoji;
  final bool encoge;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      if (emoji != null) ...[
        EmojiMoodOTexto(comp: null, emoji: emoji!, size: 96),
        const SizedBox(height: T.s6),
      ],
      Text(arriba, textAlign: TextAlign.center,
          style: T.heading.copyWith(color: T.white.withValues(alpha: 0.82))),
      const SizedBox(height: T.s4),
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          grande,
          textAlign: TextAlign.center,
          style: (encoge ? T.titleXl : T.display).copyWith(
            color: T.white,
            fontSize: encoge ? 34 : 56,
            height: 1.1,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      if (abajo != null) ...[
        const SizedBox(height: T.s4),
        Text(abajo!, textAlign: TextAlign.center,
            style: T.body.copyWith(color: T.white.withValues(alpha: 0.82))),
      ],
    ],
  );
}

/// Una barra por tarjeta: llena las pasadas, anima la actual, vacía las que
/// faltan. Igual que en el visor de historias.
class _Progreso extends StatelessWidget {
  const _Progreso({required this.barra, required this.i, required this.actual});
  final AnimationController barra;
  final int i;
  final int actual;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(T.rFull),
    child: SizedBox(
      height: 3,
      child: AnimatedBuilder(
        animation: barra,
        builder: (_, _) => LinearProgressIndicator(
          value: i < actual ? 1 : (i > actual ? 0 : barra.value),
          backgroundColor: T.white.withValues(alpha: 0.28),
          valueColor: const AlwaysStoppedAnimation(T.white),
        ),
      ),
    ),
  );
}

class _Boton extends StatelessWidget {
  const _Boton({required this.icono, required this.texto, required this.onTap});
  final IconData icono;
  final String texto;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: T.s4, vertical: T.s3),
      decoration: BoxDecoration(
        color: T.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(T.rFull),
        border: Border.all(color: T.white.withValues(alpha: 0.35)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icono, size: 18, color: T.white),
        const SizedBox(width: T.s2),
        Text(texto, style: T.label.copyWith(color: T.white)),
      ]),
    ),
  );
}

/// EL MES QUE NO LLEGA.
///
/// No lleva cifras, ni cuánto ha faltado, ni una barra de progreso hacia el
/// resumen. Un resumen recortado —o un «este mes has estado tranquilo»— es el
/// reproche disfrazado de empatía que este diseño evita a propósito
/// (docs §5.5). Se dice que no lo hay, se invita a salir, y ya está.
class _SinResumen extends StatelessWidget {
  const _SinResumen({required this.mes});
  final String mes;

  @override
  Widget build(BuildContext context) {
    return _Marco(child: Center(child: Padding(
      padding: const EdgeInsets.all(T.s8),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('🌙', style: const TextStyle(fontSize: 64)),
        const SizedBox(height: T.s6),
        Text(context.t.resumenSinTitulo, textAlign: TextAlign.center,
            style: T.titleXl.copyWith(color: T.white)),
        const SizedBox(height: T.s3),
        Text(context.t.resumenSinPie, textAlign: TextAlign.center,
            style: T.body.copyWith(color: T.white.withValues(alpha: 0.72))),
      ]),
    )));
  }
}

class _Marco extends StatelessWidget {
  const _Marco({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: T.ink,
    body: Stack(children: [
      Positioned.fill(child: child),
      Positioned(top: 0, right: 0, child: SafeArea(child: IconButton(
        icon: const Icon(Icons.close, color: T.white),
        onPressed: () => Navigator.of(context).maybePop(),
      ))),
    ]),
  );
}


// ═══════════════════════════════════════════════════════════════════════════
//  LA ENTRADA EN LA TIRA DE HISTORIAS
// ═══════════════════════════════════════════════════════════════════════════
//
// El resumen tiene DOS puertas y son distintas a propósito:
//
//  · Ajustes › Cuenta — está SIEMPRE, y es donde se vuelve a ver un mes que ya
//    no está en la tira. Es un cajón: sirve para buscar, no para enterarse.
//  · La tira de historias — es donde APARECE, la primera y con otra cara,
//    unos días y sólo si lo hay. Es lo que convierte el resumen en algo que ha
//    llegado en vez de una opción de menú.

/// Lo mínimo para pintar la entrada: qué mes y si ya se ha abierto.
class ResumenEnTira {
  const ResumenEnTira({required this.mes, required this.mood, required this.visto});
  final String mes;
  final Mood? mood;
  final bool visto;
}

/// Clave de «ya lo he abierto», por mes.
///
/// Va en las preferencias del aparato y NO en Firestore a propósito: es una
/// marca de comodidad —quitar el aro de novedad—, no un dato de la cuenta.
/// Guardarla en el servidor costaría una escritura por persona y mes para algo
/// que, si se pierde al cambiar de móvil, como mucho hace que el aro salga una
/// vez de más.
String _clave(String mes) => 'moodi_resumen_visto_$mes';

Future<bool> _estaVisto(String mes) async {
  try {
    return (await SharedPreferences.getInstance()).getBool(_clave(mes)) ?? false;
  } catch (_) {
    return false;
  }
}

Future<void> marcaResumenVisto(String mes) async {
  try {
    await (await SharedPreferences.getInstance()).setBool(_clave(mes), true);
  } catch (_) {}
}

/// ¿Toca enseñarlo en la tira? Lo decide el SERVIDOR (`resumenParaTira`).
///
/// El umbral y la ventana de días no pueden vivir en el cliente: «no tienes
/// resumen» sería un `if` que se puede saltar, y peor, cada pantalla tendría
/// su propia idea de cuándo caduca.
///
/// Devuelve `null` cuando no hay nada que enseñar, que es el caso de la
/// mayoría. `null` significa **que no salga nada**: ni entrada apagada, ni un
/// «este mes no hay». Eso sólo se ve si alguien entra a propósito por Ajustes.
/// El último mes con resumen cerrado, para la fila de Ajustes.
///
/// Lo rellena `resumenTiraProvider` de paso. Es `null` hasta que esa llamada
/// vuelve, y entonces la fila cae al mes de hoy — que es exactamente lo que
/// hacía siempre, así que el peor caso es el comportamiento de antes.
String? _ultimoMes;
String? get resumenUltimoMes => _ultimoMes;

final resumenTiraProvider = FutureProvider<ResumenEnTira?>((ref) async {
  try {
    final repo = ref.watch(repoProvider);
    final r = await Backend.callable(repo.fns, 'resumenParaTira').call(<String, dynamic>{});
    final m = (r.data as Map).cast<Object?, Object?>();
    if (m['hay'] != true) return null;
    final mes = (m['mes'] as String?) ?? '';
    if (mes.isEmpty) return null;
    // El último mes cerrado viaja en la misma respuesta: lo usa la fila de
    // Ajustes, y así no cuesta una segunda llamada.
    _ultimoMes = m['ultimoMes'] as String?;
    return ResumenEnTira(
      mes: mes,
      mood: Mood.fromKey(m['moodTop'] as String?),
      visto: await _estaVisto(mes),
    );
  } catch (e) {
    // Sin resumen antes que con un error: esto vive dentro de la Home y no
    // puede tumbar la tira de historias por una llamada que falle.
    debugPrint('resumen en tira: $e');
    return null;
  }
});

/// La entrada del resumen en la tira de historias.
///
/// Misma caja que `_TarjetaPersona` —`AspectRatio(5/6)`, `T.brLg`, borde— para
/// que encaje en el `Wrap` de dos columnas sin desalinear la fila. Y todo lo
/// demás distinto, que es la idea: **no es la historia de nadie**, así que no
/// lleva foto ni nombre, lleva el degradado de tu mood y su emoji.
///
/// SE QUEDA LA PRIMERA TAMBIÉN DESPUÉS DE VERLA, y no se va al final como las
/// historias vistas. La regla de «vistas al final» ordena contenido de OTRAS
/// personas compitiendo entre sí; esto es tuyo, es uno solo y dura unos días.
/// Mandarlo al final en cuanto se abre lo escondería justo en su propia
/// ventana. Lo que sí cambia es la cara: se apaga el aro y pierde el punto de
/// novedad, la misma señal que usa el resto de la app.
class TarjetaResumenMes extends ConsumerWidget {
  const TarjetaResumenMes({super.key, required this.datos});
  final ResumenEnTira datos;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rt = RT.de(context);
    final mood = datos.mood ?? Mood.buenRollo;
    final mes = int.tryParse(datos.mes.split('-').last) ?? 1;
    final nuevo = !datos.visto;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () async {
        await marcaResumenVisto(datos.mes);
        ref.invalidate(resumenTiraProvider);
        if (context.mounted) await abrirResumenMes(context, mes: datos.mes);
      },
      child: AspectRatio(
        aspectRatio: 5 / 6,
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: T.brLg,
            border: Border.all(
              color: nuevo ? T.pink : T.gray400,
              width: nuevo ? 2.5 : 1.5,
            ),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: nuevo
                  ? [mood.solid, Color.lerp(mood.solid, T.ink, 0.6)!]
                  // Ya visto: el mismo degradado apagado. Sigue siendo tuyo y
                  // sigue reconociéndose, pero deja de pedir el toque.
                  : [Color.lerp(mood.solid, T.gray400, 0.55)!, Color.lerp(mood.solid, T.ink, 0.75)!],
            ),
          ),
          child: Stack(fit: StackFit.expand, children: [
            Padding(
              padding: const EdgeInsets.all(T.s3),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  EmojiMoodOTexto(comp: null, emoji: mood.emoji3d, size: 44),
                  const SizedBox(height: T.s3),
                  Text(
                    context.t.resumenTituloCorto,
                    textAlign: TextAlign.center,
                    style: T.overline.copyWith(color: T.white.withValues(alpha: 0.85)),
                  ),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      rt.nombreMes(mes),
                      textAlign: TextAlign.center,
                      style: T.title.copyWith(color: T.white, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
            // El punto de novedad, arriba a la derecha. Es lo que dice «esto ha
            // llegado», y es lo primero que se apaga al abrirlo.
            if (nuevo)
              Positioned(
                top: T.s2, right: T.s2,
                child: Container(
                  width: 10, height: 10,
                  decoration: const BoxDecoration(color: T.white, shape: BoxShape.circle),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

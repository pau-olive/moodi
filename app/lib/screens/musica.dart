import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

import '../core/busqueda.dart';
import '../core/catalogo_musica.dart';
import '../core/i18n.dart';
import '../core/pixabay.dart';
import '../core/sticker_musica.dart';
import '../core/tokens.dart';
import '../core/widgets.dart';
import 'editor_sticker_musica.dart';

/// Lo que se adjunta a la historia: la canción, el fragmento y el sticker.
///
/// Antes esto era "título + url + inicio + duración". Ahora lleva el sticker
/// entero porque el sticker **también** es parte de lo que se publica: el
/// formato elegido, dónde se colocó y de qué color. El aplanado de la foto lo
/// pinta a partir de aquí.
class MusicaElegida {
  const MusicaElegida({required this.sticker});

  final StickerMusica sticker;

  PixabayTrack get track => sticker.track;
  String get titulo => sticker.track.titulo;
  String get url => sticker.track.previewUrl;
  int get inicio => sticker.inicio;
  int get duracion => sticker.duracion;
}

/// Fuente de sonido de una canción, sea de la red o del propio paquete.
///
/// Existe porque `audioplayers` distingue `UrlSource` de `AssetSource` y las
/// pistas incluidas en moodi viajan como `asset:…` dentro del mismo campo de
/// texto que las de la red (ver `PixabayTrack.esAsset`). Sin esta función cada
/// sitio que suena tendría que acordarse del prefijo.
Source fuenteDeMusica(String url) =>
    url.startsWith('asset:') ? AssetSource(url.substring('asset:'.length)) : UrlSource(url);

/// Deja sonando **el fragmento elegido** de una canción, empezando en la marca
/// y repitiéndose en bucle.
///
/// Existe porque con `audioplayers` esto no sale solo y hay que hacer tres
/// cosas a la vez; hacerlas en cada sitio por separado es justo cómo se
/// perdieron: el visor y el editor sonaban distinto.
///
///  1. **`ReleaseMode.loop`.** Con el modo por defecto (`release`), en cuanto
///     la pista llega a su final el reproductor **suelta la fuente**
///     (`_source = null` en el propio paquete) y ya no vuelve a sonar ni con
///     `resume()`. Pasa siempre que el tramo elegido acaba cerca del final de
///     la canción, y a partir de ahí la historia se queda muda sin avisar.
///  2. **Volver al principio del TRAMO**, no al de la canción, en los dos
///     sentidos: cuando la posición se pasa del final del tramo, y también
///     cuando se queda por detrás de la marca de inicio —que es lo que ocurre
///     cuando el bucle nativo rebobina a 0, y lo que hacía que el fragmento
///     empezara por donde no era—.
///  3. **Arrancar en la marca**, y hacerlo de forma que no pueda colgarse.
///     `play(source, position:)` mete el salto DENTRO de su propio `await`, y
///     si el navegador no confirma el `seeked` la llamada se queda esperando
///     hasta medio minuto: durante todo ese rato no hay oyente de posición, o
///     sea ni bucle ni red de seguridad, y la canción se queda sonando desde
///     el segundo 0 —justo lo que se veía—. Aquí van separados: primero
///     `setSource`, que espera a que la pista esté cargada; luego el oyente;
///     y sólo entonces el salto, sin `await`, porque si falla lo reintenta el
///     propio oyente en cuanto llegue la primera posición.
///
/// [tramoVivo] es para el editor: devuelve `(inicio, duración)` **del momento**,
/// así mover la marca de recorte no obliga a rearrancar el reproductor —basta
/// con saltar—, que es lo que dejaba el audio a medio cargar.
///
/// Devuelve la suscripción de posición: quien llama tiene que cancelarla al
/// parar o al cambiar de canción, o se quedan dos vigilando el mismo
/// reproductor.
Future<StreamSubscription<Duration>> sonarFragmentoEnBucle(
  AudioPlayer reproductor,
  String url, {
  int inicio = 0,
  int duracion = kMusicaFragmentoPorDefecto,
  (int, int) Function()? tramoVivo,
  void Function(double progreso)? onProgreso,
}) async {
  (int, int) tramo() {
    final (i, d) = tramoVivo?.call() ?? (inicio, duracion);
    return (i, d > 0 ? d : kMusicaFragmentoPorDefecto);
  }

  await reproductor.setReleaseMode(ReleaseMode.loop);
  await reproductor.setSource(fuenteDeMusica(url));
  final sub = reproductor.onPositionChanged.listen((p) {
    final (ini, segundos) = tramo();
    final desde = Duration(seconds: ini);
    final hasta = Duration(seconds: ini + segundos);
    // El margen de medio segundo por detrás evita reenganchar el bucle por el
    // desfase normal entre la posición que informa el navegador y la real.
    if (p >= hasta || p + const Duration(milliseconds: 500) < desde) {
      volverAlTramo(reproductor, desde);
      onProgreso?.call(0);
      return;
    }
    onProgreso?.call(((p - desde).inMilliseconds / (segundos * 1000)).clamp(0.0, 1.0));
  });
  volverAlTramo(reproductor, Duration(seconds: tramo().$1));
  await reproductor.resume();
  return sub;
}

/// `seek` lanzado desde un oyente de posición, sin `await`.
///
/// En web `seek` espera al `onSeekComplete` con un plazo, y si caduca lanza.
/// Un fallo al rebobinar el bucle no puede tumbar la pantalla con un error sin
/// recoger: como mucho, ese giro del bucle se salta.
void volverAlTramo(AudioPlayer reproductor, Duration inicio) {
  unawaited(
    reproductor
        .seek(inicio)
        .catchError((Object e) => debugPrint('no se pudo volver al inicio del fragmento: $e')),
  );
}

/// S·Música · Selector de canción + editor del sticker, encadenados.
///
/// Devuelve `null` si se cancela en cualquiera de los dos pasos.
Future<MusicaElegida?> showBuscadorMusica(BuildContext context) async {
  final track = await showSelectorMusica(context);
  if (track == null || !context.mounted) return null;
  return showEditorStickerMusica(context, track);
}

/// Sólo el paso 1: elegir canción. Panel deslizante desde abajo con buscador,
/// pestañas y lista.
Future<PixabayTrack?> showSelectorMusica(BuildContext context) {
  return showMSheet<PixabayTrack>(context, (c) => const _SelectorMusica());
}

class _SelectorMusica extends StatefulWidget {
  const _SelectorMusica();

  @override
  State<_SelectorMusica> createState() => _SelectorMusicaState();
}

/// Las pestañas del selector.
///
/// **Ya no son cuatro fijas.** Eran "Para ti / Del momento / Guardadas / De
/// moodi", y las dos primeras eran la misma búsqueda a Openverse con distintas
/// semillas: dos listas de veinte cosas de Freesound, que es un banco de
/// EFECTOS de sonido. Ahora hay un catálogo de cientos de pistas con su género
/// puesto (`core/catalogo_musica.dart`), así que las pestañas son ese género:
/// Chill, Piano, Jazz, Rock… Delante va "Todas" y detrás las dos que no son
/// género —"Guardadas" y "De moodi", las que viajan dentro de la app y son lo
/// único que suena sin conexión—.
///
/// **No hay pestaña "Audio"**, y no la hay a propósito: en Instagram son los
/// audios originales de los vídeos de la gente, y en moodi una historia es una
/// foto. Una pestaña vacía esperando una función que no existe es peor que no
/// ponerla.
const _kTabTodas = 'todas';
const _kTabGuardadas = 'guardadas';
const _kTabMoodi = 'moodi';

class _SelectorMusicaState extends State<_SelectorMusica> {
  final _ctrl = TextEditingController();
  final _player = AudioPlayer();
  final _antirrebote = AntiRebote();

  String _tab = _kTabTodas;
  String _busqueda = '';

  List<PixabayTrack> _resultados = const [];
  Set<String> _guardadas = const {};
  List<PixabayTrack> _listaGuardadas = const [];

  bool _cargando = true;
  bool _sinCatalogo = false;
  String? _sonando; // id de la que se está previsualizando

  @override
  void initState() {
    super.initState();
    _arrancar();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _antirrebote.cancela();
    _player.dispose();
    super.dispose();
  }

  Future<void> _arrancar() async {
    // El catálogo se baja UNA vez y se queda en el aparato una semana; abrir el
    // selector la segunda vez ya no pide nada a la red.
    ponIdiomaCatalogoMusica(context.t);
    await catalogoMusica();
    final g = await musicaGuardada();
    if (!mounted) return;
    setState(() {
      _listaGuardadas = g;
      _guardadas = g.map((t) => t.id).toSet();
      _cargando = false;
      // Sin catálogo (sin red y sin nada guardado) quedan las pistas de dentro
      // de la app. No es una lista vacía y se dice en el pie de qué es.
      _sinCatalogo = pistasEnCatalogo == 0;
      if (_sinCatalogo) _tab = _kTabMoodi;
    });
    _recalcular();
  }

  /// Lo que toca enseñar ahora mismo: la pestaña, o el resultado de buscar.
  ///
  /// Buscar no va a la red: el catálogo entero está en memoria y lo peina el
  /// motor compartido de `core/busqueda.dart`, el mismo que los moods y las
  /// personas. Por eso perdona erratas ("guitara") y entiende sinónimos, y por
  /// eso responde mientras se teclea.
  Future<void> _recalcular() async {
    final q = _busqueda;
    if (q.isEmpty) {
      setState(() => _resultados = _deLaPestana());
      return;
    }
    final enCatalogo = await buscarEnCatalogo(
      q,
      momento: kMomentosMusicaOrden.contains(_tab) ? _tab : null,
      grupo: _genero,
      cancelado: () => _busqueda != q,
    );
    if (!mounted || _busqueda != q) return;
    var lista = [for (final p in enCatalogo) p.track];
    // Las de dentro de la app también se buscan: son pocas, pero son las
    // únicas que suenan sin conexión y esconderlas al buscar sería raro.
    lista = [
      ...lista,
      ...soloItems(buscaEn(q, kPistasMoodi, (t) => campos([t.titulo, t.artista, t.estilo]))),
    ];
    setState(() => _resultados = lista);

    // Refuerzo de Openverse SÓLO cuando el catálogo no ha dado casi nada. Antes
    // era la fuente principal y por eso el buscador enseñaba efectos de sonido
    // de tres segundos; ahora es lo que se mira cuando lo bueno no tiene
    // respuesta.
    if (lista.length < 5) {
      try {
        final extra = await buscarMusica(q);
        if (!mounted || _busqueda != q) return;
        final ya = lista.map((t) => t.id).toSet();
        setState(() => _resultados = [...lista, ...extra.where((t) => !ya.contains(t.id))]);
      } catch (_) {
        // Que Openverse no conteste no vacía lo que ya se ha encontrado.
      }
    }
  }

  /// El género elegido en la fila de abajo, o `null` si "todos".
  String? _genero;

  List<PixabayTrack> _deLaPestana() {
    if (_tab == _kTabGuardadas) return _listaGuardadas;
    if (_tab == _kTabMoodi) return kPistasMoodi.toList();
    final base = _tab == _kTabTodas ? pistasPorMomento(null) : pistasPorMomento(_tab);
    return [
      for (final p in base)
        if (_genero == null || p.grupo == _genero) p.track,
    ];
  }

  void _buscar(String q) {
    setState(() => _busqueda = q.trim());
    // Antirrebote: sobre cientos de pistas, peinar el catálogo en cada tecla da
    // tirones. 120 ms es lo que ya usan las demás pantallas.
    _antirrebote.pide(() => _recalcular());
  }

  Future<void> _escuchar(PixabayTrack t) async {
    if (_sonando == t.id) {
      await _player.stop();
      setState(() => _sonando = null);
      return;
    }
    try {
      await _player.stop();
      await _player.play(fuenteDeMusica(t.previewUrl));
      if (!mounted) return;
      setState(() => _sonando = t.id);
    } catch (e) {
      debugPrint('no se pudo previsualizar: $e');
      if (mounted) showToast(context, context.t.musicPreviewError);
    }
  }

  Future<void> _guardar(PixabayTrack t) async {
    await alternarMusicaGuardada(t);
    final g = await musicaGuardada();
    if (!mounted) return;
    setState(() {
      _listaGuardadas = g;
      _guardadas = g.map((x) => x.id).toSet();
    });
    if (_tab == _kTabGuardadas && _busqueda.isEmpty) _recalcular();
  }

  /// El nombre de una pestaña. Ya no queda nada en castellano suelto: los
  /// momentos y los géneros salen de `core/catalogo_musica.dart`, que los pide
  /// a los `.arb`.
  String _etiqueta(String tab, AppLocalizations t) => switch (tab) {
    _kTabTodas => t.musicTabAll,
    _kTabGuardadas => t.musicTabSaved,
    _kTabMoodi => t.musicTabMoodi,
    _ => kMomentosMusicaOrden.contains(tab)
        ? etiquetaMomentoMusica(t, tab)
        : etiquetaGrupoMusica(t, tab),
  };

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    // Primera fila: el MOMENTO (fiesta, chill, verano…), que es como se busca
    // música de verdad. El género queda debajo, como filtro fino.
    final tabs = [_kTabTodas, ...kMomentosMusicaOrden, _kTabGuardadas, _kTabMoodi];
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.82,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Buscador ───────────────────────────────────────────────
            Padding(
              padding: T.screenPad,
              child: Row(
                children: [
                  Expanded(child: MSearchPill(hint: t.musicSearchHint, controller: _ctrl, onChanged: _buscar)),
                  const SizedBox(width: T.s2),
                  IconAction(Icons.close, onTap: () => Navigator.of(context).pop()),
                ],
              ),
            ),
            const SizedBox(height: T.s3),
            // ── Pestañas ───────────────────────────────────────────────
            SizedBox(
              height: 38,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                children: [
                  for (final p in tabs) ...[
                    _Chip(
                      texto: _etiqueta(p, t),
                      activo: _tab == p,
                      onTap: () {
                        setState(() {
                          _tab = p;
                          // Cambiar de momento quita el género: si no, saltar
                          // de "fiesta" a "chill" con "electrónica" puesto deja
                          // una lista de tres canciones y parece que no hay nada.
                          _genero = null;
                        });
                        _recalcular();
                      },
                    ),
                    const SizedBox(width: T.s2),
                  ],
                ],
              ),
            ),
            const SizedBox(height: T.s2),
            // ── Filtro fino por género ─────────────────────────────────
            // Debajo del momento, y en chips pequeños: quien busca "algo de
            // fiesta" ya ha terminado arriba; esto es para quien además quiere
            // que sea electrónica y no reggaetón. Se apaga volviéndolo a tocar.
            if (!_sinCatalogo && _tab != _kTabGuardadas && _tab != _kTabMoodi)
              SizedBox(
                height: 30,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  children: [
                    for (final g in kGruposMusicaOrden) ...[
                      _ChipAnimo(
                        texto: etiquetaGrupoMusica(t, g),
                        activo: _genero == g,
                        onTap: () {
                          setState(() => _genero = _genero == g ? null : g);
                          _recalcular();
                        },
                      ),
                      const SizedBox(width: T.s2),
                    ],
                  ],
                ),
              ),
            const SizedBox(height: T.s2),
            // ── Lista ──────────────────────────────────────────────────
            Expanded(child: _lista(t)),
            // ── De dónde sale lo que se está viendo ────────────────────
            // El aviso va SEPARADO de la lista, no pegado a ella: antes salía a
            // ras de la última fila y parecía parte de esa canción en vez del
            // pie de la lista.
            Container(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
              decoration: const BoxDecoration(border: Border(top: BorderSide(color: T.gray100))),
              child: Row(
                children: [
                  Icon(_sinCatalogo ? Icons.cloud_off : Icons.library_music_outlined,
                      size: 14, color: T.gray500),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _sinCatalogo
                          ? t.musicCatalogOffline
                          : t.musicCatalogCredit(pistasEnCatalogo, artistasEnCatalogo),
                      style: T.caption.copyWith(fontSize: 11, fontWeight: FontWeight.w400),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _lista(AppLocalizations t) {
    if (_cargando) return const Center(child: CircularProgressIndicator());
    if (_resultados.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(T.s5),
          child: Text(
            _tab == _kTabGuardadas && _busqueda.isEmpty ? t.musicSavedEmpty : t.musicSearchEmpty,
            textAlign: TextAlign.center,
            style: T.caption,
          ),
        ),
      );
    }
    return ListView.separated(
      // El hueco de abajo es para el pie: sin él la última fila queda pegada al
      // aviso y se lee como si el cartel fuera de esa canción.
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
      itemCount: _resultados.length,
      separatorBuilder: (_, _) => const SizedBox(height: 4),
      itemBuilder: (_, i) {
        final r = _resultados[i];
        return _FilaCancion(
          track: r,
          guardada: _guardadas.contains(r.id),
          sonando: _sonando == r.id,
          onTap: () => Navigator.of(context).pop(r),
          onEscuchar: () => _escuchar(r),
          onGuardar: () => _guardar(r),
        );
      },
    );
  }
}

/// Atajo de ánimo: no es pestaña, es una búsqueda escrita de un toque.
class _ChipAnimo extends StatelessWidget {
  const _ChipAnimo({required this.texto, required this.activo, required this.onTap});

  final String texto;
  final bool activo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    behavior: HitTestBehavior.opaque,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: activo ? T.pink.withValues(alpha: 0.12) : Colors.transparent,
        borderRadius: T.brFull,
        border: Border.all(color: activo ? T.pink : T.gray100),
      ),
      child: Text(
        texto,
        style: T.caption.copyWith(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: activo ? T.pink : T.gray700,
        ),
      ),
    ),
  );
}

/// Pestaña. No se usa `Segmented` (el de la app) porque son cuatro y con
/// etiquetas largas en alemán o francés no caben repartidas a partes iguales:
/// aquí van en fila con desplazamiento horizontal, cada una del ancho de su
/// texto.
class _Chip extends StatelessWidget {
  const _Chip({required this.texto, required this.activo, required this.onTap});

  final String texto;
  final bool activo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    behavior: HitTestBehavior.opaque,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: activo ? T.ink : T.gray100,
        borderRadius: T.brFull,
      ),
      child: Text(
        texto,
        style: T.label.copyWith(fontSize: 14, color: activo ? T.white : T.gray700),
      ),
    ),
  );
}

/// Una canción de la lista: portada cuadrada, título en negrita, artista y
/// duración debajo, y el marcador de guardar a la derecha.
class _FilaCancion extends StatelessWidget {
  const _FilaCancion({
    required this.track,
    required this.guardada,
    required this.sonando,
    required this.onTap,
    required this.onEscuchar,
    required this.onGuardar,
  });

  final PixabayTrack track;
  final bool guardada, sonando;

  /// Autor, duración y **licencia**, en una línea.
  ///
  /// La licencia se enseña porque la mitad del catálogo es CC-BY y CC-BY obliga
  /// a citar al autor. Citarlo sólo en un documento del repositorio no vale de
  /// nada: quien pone la canción tiene que poder ver de qué la pone. El nombre
  /// del autor viaja además dentro del sticker de la historia, que es donde de
  /// verdad se cumple la condición.
  String _pie(PixabayTrack t) {
    final ficha = fichaDe(t.id);
    return [
      if (t.artista.isNotEmpty) t.artista,
      formatoDuracion(t.duracion),
      if (ficha != null && ficha.licencia.isNotEmpty) ficha.licencia,
    ].join(' · ');
  }
  final VoidCallback onTap, onEscuchar, onGuardar;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    behavior: HitTestBehavior.opaque,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          // La portada es también el botón de escuchar: es donde el dedo va a
          // ir de todas formas, y así la fila entera sigue sirviendo para
          // elegir la canción.
          GestureDetector(
            onTap: onEscuchar,
            child: Stack(
              alignment: Alignment.center,
              children: [
                PortadaMusica(track, lado: 52),
                Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(color: T.ink.withValues(alpha: 0.55), shape: BoxShape.circle),
                  child: Icon(sonando ? Icons.stop : Icons.play_arrow, size: 17, color: T.white),
                ),
              ],
            ),
          ),
          const SizedBox(width: T.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  track.titulo,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.label.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  _pie(track),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.caption.copyWith(fontSize: 12, fontWeight: FontWeight.w400),
                ),
              ],
            ),
          ),
          const SizedBox(width: T.s2),
          Semantics(
            button: true,
            label: guardada ? context.t.musicUnsave : context.t.musicSave,
            child: GestureDetector(
              onTap: onGuardar,
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Icon(
                  guardada ? Icons.bookmark : Icons.bookmark_border,
                  size: 22,
                  color: guardada ? T.pink : T.gray500,
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

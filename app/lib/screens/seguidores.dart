import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/i18n.dart';
import '../core/models.dart';
import '../core/tokens.dart';
import '../core/widgets.dart';
import '../data/fotos.dart' show urlFoto;
import '../core/abrir_ficha.dart';
import '../state.dart';
// La ficha de otra persona, tal cual la abre Cerca. Se IMPORTA y no se copia:
// tocar a alguien en esta lista tiene que llevar exactamente al mismo sitio que
// tocarle en Cerca o en la cabecera de un chat.
import 'corazones.dart' show CorazonesScreen;

/// S·Seguidores — quién te sigue y a quién sigues.
///
/// Dos pestañas sobre la misma colección (`follows`) y un buscador por nombre
/// que vale para las dos. Cada fila es NOMBRE, FOTO Y MOOD, y nada más: se
/// toca y lleva a su ficha, que es donde está el botón de seguir de verdad.
///
/// Aquí hubo una marca "No le sigues" con un botón de seguir al lado, y se ha
/// quitado a petición del dueño ("borra los 'no le sigues', no tiene sentido
/// ese botón"). Con ella se fue también la pastilla "Solo los que no sigues",
/// que era el filtro de esa misma marca y sin ella no significaba nada. Una
/// lista larga se lee mejor con un botón menos por fila.
///
/// **Qué NO se pide aquí.** Ni una historia, ni una foto, ni un destacado. Una
/// persona con el perfil privado a la que no sigues sale con su nombre, su foto
/// y su mood —lo que `users` deja leer a cualquiera con sesión— y nada más. No
/// es una decisión de esta pantalla: es que pedir su contenido lo denegarían
/// las reglas, y una consulta denegada no devuelve "menos filas", devuelve un
/// error que se lleva por delante la lista entera. Ya pasó con la tira de
/// historias.
///
/// **Rendimiento.** Ver el comentario largo de `Repo.paginaDeSeguir`: página de
/// 24, una sola igualdad en la consulta, y las fichas con `get` sueltos en vez
/// de un `whereIn`. Los contadores no se cuentan aquí (ver
/// `contadoresDeSeguirProvider`).
class SeguidoresScreen extends ConsumerStatefulWidget {
  const SeguidoresScreen({super.key, this.inicial = 0});

  /// Qué pestaña se abre: 0 seguidores, 1 seguidos. La elige quien toca el
  /// contador en el perfil.
  final int inicial;

  @override
  ConsumerState<SeguidoresScreen> createState() => _SeguidoresScreenState();
}

class _SeguidoresScreenState extends ConsumerState<SeguidoresScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs =
      TabController(length: 2, vsync: this, initialIndex: widget.inicial.clamp(0, 1));
  final _busqueda = TextEditingController();

  /// Lo que hay escrito en el buscador. Se guarda aparte del controlador para
  /// que las dos listas se repinten al escribir sin escucharlo cada una.
  String _filtro = '';

  @override
  void dispose() {
    _tabs.dispose();
    _busqueda.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final c = ref.watch(contadoresDeSeguirProvider).value;
    // El número de la pestaña es el del contador del perfil, no el de las filas
    // cargadas: con la lista paginada, contar lo que hay en pantalla diría "3
    // seguidores" mientras se baja el resto.
    String etiqueta(String base, int? n) => n == null ? base : '$base  $n';

    return Scaffold(
      backgroundColor: T.white,
      body: SafeArea(
        child: Column(
          children: [
            MHeader(
              back: true,
              title: t.followsTitle,
              titleStyle: T.body.copyWith(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            Padding(
              padding: T.screenPad.add(const EdgeInsets.only(bottom: T.s3)),
              child: MSearchPill(
                hint: t.followsSearchHint,
                height: 44,
                controller: _busqueda,
                onChanged: (v) => setState(() => _filtro = v),
              ),
            ),
            TabBar(
              controller: _tabs,
              labelColor: T.ink,
              unselectedLabelColor: T.gray500,
              indicatorColor: T.pink,
              labelStyle: T.label.copyWith(fontSize: 14),
              unselectedLabelStyle: T.body.copyWith(fontSize: 14),
              tabs: [
                Tab(text: etiqueta(t.profileFollowers, c?.seguidores)),
                Tab(text: etiqueta(t.profileFollowing, c?.seguidos)),
              ],
            ),
            Expanded(
              child: TabBarView(
                controller: _tabs,
                children: [
                  _ListaSeguir(seguidores: true, filtro: _filtro),
                  _ListaSeguir(seguidores: false, filtro: _filtro),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Una relación ya resuelta: el `follows` y la ficha de la otra persona.
class _Fila {
  const _Fila(this.otro, this.seg);

  final AppUser otro;
  final Seguimiento seg;
}

/// Una de las dos listas. Paginada al bajar, con el filtro por nombre aplicado
/// sobre lo que ya está cargado.
///
/// **El buscador y la paginación.** Firestore no sabe buscar por nombre dentro
/// de `follows` (el nombre no está ahí, y meterlo sería una copia que se queda
/// vieja), así que el filtro es local. Para que buscar no signifique "buscar
/// sólo en las 24 primeras", escribir algo dispara la carga del resto de
/// páginas, con un tope de [_kPaginasBusqueda]. Una lista enorme no se baja
/// entera sola: sólo si se busca, y sólo hasta ese tope.
class _ListaSeguir extends ConsumerStatefulWidget {
  const _ListaSeguir({required this.seguidores, required this.filtro});

  final bool seguidores;
  final String filtro;

  @override
  ConsumerState<_ListaSeguir> createState() => _ListaSeguirState();
}

/// Tope de páginas que se traga el buscador (24 × 20 = 480 personas).
const _kPaginasBusqueda = 20;

class _ListaSeguirState extends ConsumerState<_ListaSeguir> {
  final _filas = <_Fila>[];
  final _scroll = ScrollController();
  QueryDocumentSnapshot<Map<String, dynamic>>? _ultimo;
  bool _hayMas = true, _cargando = false;
  int _paginas = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_alBajar);
    _cargarMas();
  }

  @override
  void didUpdateWidget(covariant _ListaSeguir viejo) {
    super.didUpdateWidget(viejo);
    if (viejo.filtro != widget.filtro) _seguirBuscando();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _alBajar() {
    if (!_scroll.hasClients) return;
    if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 400) _cargarMas();
  }

  /// Con el buscador escrito, sigue trayendo páginas hasta agotarlas o hasta el
  /// tope. Sin nada escrito no hace nada: la lista se pagina al bajar, como
  /// cualquier otra.
  void _seguirBuscando() {
    if (widget.filtro.trim().isEmpty) return;
    if (!_hayMas || _cargando || _paginas >= _kPaginasBusqueda) return;
    _cargarMas();
  }

  Future<void> _cargarMas() async {
    if (_cargando || !_hayMas) return;
    setState(() => _cargando = true);
    try {
      final repo = ref.read(repoProvider);
      final r = await repo.paginaDeSeguir(seguidores: widget.seguidores, desde: _ultimo);
      final uids = [for (final s in r.filas) widget.seguidores ? s.from : s.to];
      final fichas = await repo.fichasDe(uids);
      if (!mounted) return;
      setState(() {
        for (final s in r.filas) {
          final otro = fichas[widget.seguidores ? s.from : s.to];
          // Sin ficha no hay fila: es una cuenta borrada cuyo `follows` aún
          // cuelga. Enseñar un uid crudo no ayuda a nadie.
          if (otro != null) _filas.add(_Fila(otro, s));
        }
        _ultimo = r.ultimo ?? _ultimo;
        _hayMas = r.hayMas;
        _paginas += 1;
      });
    } catch (e) {
      debugPrint('no se pudo traer la página de seguimientos: $e');
      if (mounted) setState(() => _hayMas = false);
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
    // Encadena la siguiente si se está buscando. Fuera del `finally` para que
    // `_cargando` ya esté a false.
    if (mounted) _seguirBuscando();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final q = widget.filtro.trim().toLowerCase();

    var visibles = _filas;
    if (q.isNotEmpty) {
      visibles = [for (final f in visibles) if (f.otro.name.toLowerCase().contains(q)) f];
    }

    if (_filas.isEmpty && !_cargando) {
      return _Vacio(widget.seguidores ? t.followsFollowersEmpty : t.followsFollowingEmpty);
    }
    if (visibles.isEmpty && !_cargando) return _Vacio(t.followsNoResults);

    return ListView.builder(
      controller: _scroll,
      padding: T.screenPad.add(const EdgeInsets.only(bottom: T.s6)),
      // +1 por el pie de "cargando".
      itemCount: visibles.length + (_cargando ? 1 : 0),
      itemBuilder: (_, i) {
        if (i >= visibles.length) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: T.s4),
            child: Center(
              child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.4, color: T.pink),
              ),
            ),
          );
        }
        return _FilaPersona(otro: visibles[i].otro);
      },
    );
  }
}

class _Vacio extends StatelessWidget {
  const _Vacio(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: T.screenPad,
          child: Text(texto, style: T.caption, textAlign: TextAlign.center),
        ),
      );
}

/// Una persona de la lista: foto, nombre, mood y el botón de seguir.
class _FilaPersona extends ConsumerStatefulWidget {
  const _FilaPersona({required this.otro});

  final AppUser otro;

  @override
  ConsumerState<_FilaPersona> createState() => _FilaPersonaState();
}

class _FilaPersonaState extends ConsumerState<_FilaPersona> {
  bool _abriendo = false;

  /// La ficha pide un `NearbyUser` entero y aquí sólo hay el documento de
  /// `users`, así que se arma con `personById` — el mismo camino que usa la
  /// cabecera de un chat. Es una llamada a la red: mientras va, un segundo
  /// toque no la repite.
  Future<void> _abrirFicha() async {
    await abrirFichaPersona(
      context,
      ref,
      widget.otro.uid,
      ocupado: () => _abriendo,
      marcarOcupado: (v) => setState(() => _abriendo = v),
    );
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.otro;
    final mood = o.activeMood;
    // La fila ENTERA es un solo toque, y lleva a su ficha. Ya no hay un botón
    // de seguir al lado —lo quitó el dueño— y por eso ahora puede serlo: antes
    // el `GestureDetector` tenía que dejar el botón fuera, o el nodo de la fila
    // se habría comido el suyo y "Seguir" no habría existido para un lector de
    // pantalla.
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: T.s2),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              button: true,
              label: o.name,
              excludeSemantics: true,
              child: GestureDetector(
                onTap: _abrirFicha,
                behavior: HitTestBehavior.opaque,
                child: Row(
                  children: [
                    // SIN ARO, y a proposito. `MAvatar` lo pinta de serie
                    // (`ring: true`), y el aro de color no es un adorno: es la
                    // senal de "hay una historia que mirar". Aqui no consta que
                    // la haya —esta lista no pide ni una foto, ver la cabecera
                    // de la pantalla— y prometerla sale caro dos veces: se toca
                    // y no pasa nada, y a la tercera ya no se cree ningun aro.
                    // Saberlo costaria una consulta POR FILA, que es justo lo
                    // que rompio la tira de historias. Quien SI lo sabe sin
                    // pagar nada de mas (Cerca y el radar, que ya traen el
                    // dato) lo pinta con `ring: conHistoria`.
                    MAvatar(o.name, mood: mood, size: 44, ring: false, photoUrl: urlFoto(o.photoUrl)),
                    const SizedBox(width: T.s3),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            o.name,
                            style: T.body.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 3),
                          if (mood != null)
                            Align(alignment: Alignment.centerLeft, child: MoodChipSmall(mood)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Contadores del perfil ────────────────────────────────────────────────
//
// NO se cuentan documentos al abrir el perfil: eso no escala y se paga en cada
// visita. Los lleva el servidor con `FieldValue.increment` al crear, aceptar o
// borrar un `follow` y al dar o quitar un "me gusta" (ver `onSeguirCreado` y
// compañía en firebase/functions/index.js), y aquí sólo se leen de la ficha,
// que ya viene en `meProvider` sin una sola lectura de más.
//
// El respaldo es para lo que el trigger no cubre: cuentas anteriores a que
// existiera, o un servidor sin las Functions puestas. Ahí el campo NO está, que
// no es lo mismo que estar a cero — un cero diría "no te sigue nadie", y eso no
// nos consta. Cuando no consta se cuenta a mano UNA vez (por agregación, sin
// bajarse los documentos) y, si tampoco se puede, la pantalla pone una raya.

/// Seguidores y seguidos del usuario. SALEN DE LA FICHA, y de ningún otro
/// sitio.
///
/// Aquí había un respaldo que, cuando en la ficha no constaba, los contaba a
/// mano con una agregación sobre `follows`. Se ha quitado, y no por limpieza:
/// **esa consulta no puede funcionar nunca**. La regla de `follows` decide
/// mirando el documento, y AL CONTAR NO HAY DOCUMENTO — una agregación no
/// devuelve ninguno—, así que devolvía 403 siempre. Y ahí estaba la trampa:
/// el SDK disfraza ese 403 de `[code=unavailable]`, y el navegador lo pinta
/// como si fuera un problema de CORS. Se perdió una tarde mirando la
/// configuración del servidor por un fallo que era de reglas (21-ago-2026).
///
/// LA LECCIÓN, que vale para toda la app: **una regla escrita para leer un
/// documento no vale para listar, y una escrita para listar tampoco vale para
/// contar.** Al contar no existe el documento sobre el que la regla decide.
///
/// Quien mantiene `seguidoresCount`/`seguidosCount` es el servidor, al crear,
/// aceptar o borrar un `follow` (ver `onSeguirCreado` y compañía en
/// firebase/functions/index.js), y las reglas los documentan como públicos a
/// propósito: es lo que permite enseñar los contadores de otra persona sin
/// repartir quién sigue a quién.
///
/// Sin el campo va CERO y no una raya: una cuenta recién hecha tiene cero
/// seguidores de verdad, y una raya donde va un cero se lee como que la
/// pantalla está rota. Las fichas de antes del contador enseñan cero hasta que
/// se les pase.
final contadoresDeSeguirProvider =
    FutureProvider.autoDispose<({int? seguidores, int? seguidos})>((ref) async {
  final me = ref.watch(meProvider).value;
  if (me == null) return (seguidores: null, seguidos: null);
  return (seguidores: me.seguidoresCount ?? 0, seguidos: me.seguidosCount ?? 0);
});

/// La ficha de alguien, resuelta una vez y cacheada por Riverpod. Sirve a las
/// filas sueltas que sólo tienen un uid (las solicitudes de seguimiento), para
/// que no enseñen un identificador crudo donde va un nombre.
final fichaDeProvider = FutureProvider.family<AppUser?, String>((ref, uid) async {
  final fichas = await ref.watch(repoProvider).fichasDe([uid]);
  return fichas[uid];
});

/// Los tres contadores del perfil: seguidores, seguidos y "me gusta".
///
/// Los tres son tocables. Los dos primeros abren esta pantalla por su pestaña;
/// el de "me gusta" abre el ARCHIVO en su pestaña "Me gusta", que es donde ya
/// se ve qué historia se llevó cuántos (y, entrando en ella, quién). No hay
/// ninguna lista de "quién te ha dado un corazón" y no puede haberla: el
/// corazón de persona es anónimo por diseño.
class ContadoresPerfil extends ConsumerWidget {
  const ContadoresPerfil({super.key, this.enTarjeta = false, this.de});

  /// **De quién son los numeros.** `null` = los mios (lo de siempre: el perfil
  /// propio, que los lee de los providers).
  ///
  /// La ficha de otra persona pinta esta misma tarjeta —es la misma estetica y
  /// tiene que ser el mismo widget, no una copia— pero con SUS contadores, que
  /// vienen en su ficha (`fichaDeProvider`). Con `de` puesto los contadores NO
  /// son tocables: las listas de seguidores que hay en la app son las tuyas, y
  /// llevar ahi desde la ficha de otra persona seria abrir una pantalla que no
  /// habla de ella.

  /// Versión de la cabecera nueva: tarjeta BLANCA con sombra, para montarla
  /// sobre el borde del bloque de color. La de siempre es una banda gris que va
  /// dentro de una pantalla blanca, y ahí una sombra no pinta nada.
  final bool enTarjeta;

  /// La ficha de la persona cuyos contadores se pintan. Ver el constructor.
  final AppUser? de;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.t;
    final ajena = de != null;
    // Los providers son los MIOS, asi que con `de` puesto ni se miran: no es
    // solo que sobren, es que pintarian mis numeros bajo su nombre.
    // Mismo criterio que en el propio: de la FICHA, y sin campo va cero. Aquí
    // no hay ni la tentación de contar a mano — contar los seguidores de otra
    // persona es justo lo que la regla tiene que denegar.
    final c = ajena
        ? (seguidores: de!.seguidoresCount ?? 0, seguidos: de!.seguidosCount ?? 0)
        : ref.watch(contadoresDeSeguirProvider).value;
    // ── EL TERCER CONTADOR, Y POR QUÉ NO DICE LO MISMO EN LOS DOS SITIOS ──
    //
    // En TU perfil son tus CORAZONES, y son el mismo número que la pastilla de
    // la cabecera. Antes eran los «me gusta» de tus historias, y el resultado
    // era que la misma pantalla enseñaba «♥ 12» arriba y «0 · Me gusta» dos
    // dedos más abajo. El dueño preguntó lo que preguntaría cualquiera: *«¿cómo
    // puede ser que tenga 12 me gusta y salga 0?»*.
    //
    // Los dos números eran correctos y contaban cosas distintas —corazones de
    // persona una, me gusta de historias la otra—, que es la peor clase de
    // fallo: nada que arreglar en la cuenta y aun así la pantalla miente. Dos
    // cifras que se leen como lo mismo tienen que SER lo mismo.
    //
    // En la ficha de OTRA persona sigue siendo «Me gusta», y no es una
    // incoherencia: los corazones de alguien no se pueden enseñar. Su contador
    // se quitó de `users` justo para eso —con él se podía vigilar el número de
    // otro y ver el segundo exacto en que le llegaba uno (ver `state.dart`)—.
    // Lo que sí es público es cuántos me gusta se llevaron sus historias.
    final int? tercero;
    final String rotuloTercero;
    if (ajena) {
      tercero = de!.likesCount ?? 0;
      rotuloTercero = t.profileLikes;
    } else {
      tercero = ref.watch(heartHitsProvider).value?.length;
      rotuloTercero = t.heartsTitle;
    }

    // OJO CON EL DOBLE NIVEL: esto DEVUELVE la función que abre la lista, no
    // la abre. `onTap: abrirLista(0)` es lo correcto —se llama aquí y se pasa
    // el resultado—; `onTap: () => abrirLista(0)` compila igual de bien y es
    // lo que había: al tocar, se fabricaba la función y se tiraba a la basura.
    // Seguidores y Seguidos no hacían NADA al pulsarlos (el dueño, 21-ago-2026:
    // "no me deja pulsar seguidores y seguidos"), y "Me gusta" sí, porque ése
    // pasaba una función de verdad. Y en la ficha ajena, donde esto devuelve
    // null a propósito, el `() =>` lo convertía en no-null: se anunciaban como
    // botones que tampoco hacían nada.
    void Function()? abrirLista(int pestana) => ajena
        ? null
        : () => Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => SeguidoresScreen(inicial: pestana)));

    final tarjeta = Container(
      decoration: BoxDecoration(
        color: enTarjeta ? T.white : T.gray50,
        borderRadius: enTarjeta ? T.brLg : T.brMd,
        boxShadow: enTarjeta ? T.e2 : null,
      ),
      padding: EdgeInsets.symmetric(vertical: enTarjeta ? T.s4 : T.s3),
      child: Row(
          children: [
            _Contador(n: c?.seguidores, etiqueta: t.profileFollowers, onTap: abrirLista(0)),
            const _SeparadorContador(),
            _Contador(n: c?.seguidos, etiqueta: t.profileFollowing, onTap: abrirLista(1)),
            const _SeparadorContador(),
            _Contador(
              n: tercero,
              etiqueta: rotuloTercero,
              // Y lleva a donde está lo que cuenta: a tus corazones el tuyo, y
              // nada en la ficha ajena. Los me gusta de tus historias no se
              // pierden: siguen en el archivo, en su pestaña, y uno a uno en el
              // panel de cada historia.
              onTap: ajena
                  ? null
                  : () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const CorazonesScreen()),
                      ),
            ),
        ],
      ),
    );
    // Montada sobre el borde del bloque de color, el margen lo pone quien la
    // coloca; suelta, lo pone ella.
    return enTarjeta
        ? tarjeta
        : Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: tarjeta);
  }
}

class _Contador extends StatelessWidget {
  const _Contador({required this.n, required this.etiqueta, required this.onTap});


  /// `null` = no consta. Se pinta una raya y no un cero: un cero afirmaría algo
  /// que no sabemos (ver el comentario de `contadoresDeSeguirProvider`).
  final int? n;
  final String etiqueta;

  /// `null` = no lleva a ningun sitio (los contadores de otra persona). Sin
  /// esto quedaria un boton anunciado que al pulsarlo no hace nada, que es peor
  /// que un numero a secas.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Semantics(
          button: onTap != null,
          label: '$etiqueta ${n ?? ''}',
          // `excludeSemantics` no es cosmético: sin él el número y el rótulo se
          // anuncian como dos trozos sueltos DENTRO del contador y el propio
          // contador se queda sin ser un botón para nadie de fuera (lector de
          // pantalla o barrido de QA). Con él es un solo nodo, "Seguidores 12",
          // que es justo lo que hay que poder tocar.
          excludeSemantics: true,
          child: GestureDetector(
            onTap: onTap,
            behavior: HitTestBehavior.opaque,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  n == null ? '—' : '$n',
                  style: T.title.copyWith(fontSize: 18, letterSpacing: -0.3),
                ),
                const SizedBox(height: 2),
                Text(etiqueta, style: T.caption, maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        ),
      );
}

class _SeparadorContador extends StatelessWidget {
  const _SeparadorContador();

  @override
  Widget build(BuildContext context) =>
      Container(width: 1, height: 28, color: T.gray200);
}

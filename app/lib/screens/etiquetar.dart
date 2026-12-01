import 'dart:async';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/arroba.dart';
import '../core/backend.dart';
import '../core/busqueda.dart';
import '../core/busqueda_moodi.dart';
import '../core/models.dart';
import '../core/i18n.dart';
import '../core/tokens.dart';
import '../core/widgets.dart';
import '../data/fotos.dart' show urlFoto;
import '../data/repo.dart' show Repo;
import '../state.dart';
import '../widgets/arroba_etiqueta.dart';
import 'buscar_personas.dart' show PersonaEncontrada;
import 'historia.dart' show DiapositivaHistoria, abrirVisorHistoria;

/// **A quién etiquetar en una historia.**
///
/// ── Qué es una etiqueta aquí, para entender por qué la hoja es así ────────
/// En una app de escaparate, etiquetar dice "estuve con éste". En moodi dice
/// **"estoy con éste, aquí, ahora"**, y quien lo lee está a menos de 500 m. Por
/// eso la lista de la que se puede elegir NO es "toda la app" ni "quien tienes
/// cerca": son tus MUTUOS, la gente a la que sigues y que te sigue.
///
/// Y ese límite **no lo pone esta pantalla**: lo ponen las reglas de Firestore
/// (`etiquetas/{id}`, dos `sigueA` en direcciones opuestas), y está demostrado
/// en `qa/etiquetas-reglas.mjs` — un no-mutuo recibe un `403` aunque escriba el
/// documento a mano, sin pasar por aquí. Lo que hace esta hoja es no ofrecer lo
/// que se va a denegar, que es otra cosa.
///
/// ── El buscador es el de la casa ─────────────────────────────────────────
/// `buscaUsuarios` de `core/busqueda_moodi.dart` sobre el motor de
/// `core/busqueda.dart`: perdona erratas, entiende sinónimos y ordena por
/// parecido. No se ha escrito ningún buscador nuevo y no hacía falta —aquí se
/// busca sobre una lista que YA está en memoria (tus mutuos), que es
/// exactamente el caso para el que ese motor existe.
///
/// ── De dónde salen los mutuos ────────────────────────────────────────────
/// De `Repo.mutuos()`, que cruza las dos direcciones de `follows` y resuelve
/// las fichas con `fichasDe`. Sin tocar el servidor y sin ninguna consulta
/// nueva. Cuesta lecturas y está dicho allí; con los tamaños de la beta es lo
/// correcto.
///
/// Devuelve la gente elegida, o `null` si se cerró sin decidir (que NO es lo
/// mismo que devolver la lista vacía: vacía significa "quita a todos").
Future<List<AppUser>?> abrirHojaEtiquetar(
  BuildContext context, {
  List<AppUser> yaPuestos = const [],
}) =>
    showMSheet<List<AppUser>>(context, (_) => _HojaEtiquetar(yaPuestos: yaPuestos));

class _HojaEtiquetar extends ConsumerStatefulWidget {
  const _HojaEtiquetar({required this.yaPuestos});

  final List<AppUser> yaPuestos;

  @override
  ConsumerState<_HojaEtiquetar> createState() => _HojaEtiquetarState();
}

class _HojaEtiquetarState extends ConsumerState<_HojaEtiquetar> {
  final _ctrl = TextEditingController();
  // El mismo anti-rebote que los buscadores locales de moodi: 120 ms. Aquí no
  // sale nada a la red —se busca en memoria— así que no hace falta esperar los
  // 220 ms del buscador global.
  // 220 ms, los del buscador global y no los 120 de los locales: desde que se
  // puede mencionar a cualquiera, cada pulsación puede salir A LA RED.
  final _rebote = AntiRebote(espera: const Duration(milliseconds: 220));

  /// Tus mutuos. Siguen siendo la SUGERENCIA de partida —con el campo vacío es
  /// lo que se enseña— porque es a quien más veces vas a querer mencionar y no
  /// cuesta ninguna consulta nueva. Lo que ya no son es el límite.
  List<AppUser>? _mutuos;
  bool _fallo = false;
  String _q = '';

  /// Lo que ha traído el servidor para lo que se está escribiendo.
  List<AppUser> _encontrados = const [];
  bool _buscando = false;
  late final List<AppUser> _elegidos = [...widget.yaPuestos];

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void dispose() {
    _rebote.cancela();
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _cargar() async {
    try {
      final m = await ref.read(repoProvider).mutuos();
      if (mounted) setState(() => _mutuos = m);
    } catch (e) {
      debugPrint('no se pudieron cargar los mutuos: $e');
      if (mounted) setState(() { _mutuos = const []; _fallo = true; });
    }
  }

  /// Busca en TODA la app, no sólo entre tus mutuos.
  ///
  /// ── Por qué esto sale a la red y antes no ────────────────────────────────
  /// Hasta el 21-ago-2026 sólo se podía etiquetar a quien te seguía y seguías,
  /// así que bastaba con buscar en memoria sobre una lista que ya estaba
  /// cargada. El dueño lo abrió («he de poder mencionar lo que me dé la gana»)
  /// y con eso la lista deja de caber en el móvil: hay que preguntar.
  ///
  /// Se usa la MISMA callable que el buscador de personas (`buscarPersonas`), y
  /// no una nueva, porque hace ya tres cosas que aquí hacen falta y que la
  /// pantalla no puede hacer sola:
  ///
  ///  · quita a quien te ha bloqueado y a quien has bloqueado tú —en los DOS
  ///    sentidos, y eso depende de quién pregunta, así que sólo lo puede hacer
  ///    el servidor—;
  ///  · quita a quien se ha escondido (`visibility`) y a quien ha pedido no ser
  ///    encontrado (`buscable`);
  ///  · y lleva su propio freno de 40 búsquedas por minuto y persona.
  ///
  /// El bloqueo, además, lo vuelven a exigir las reglas al crear la etiqueta
  /// (`etiquetas/{id}`, `notBlocked`): esto es para no ofrecer lo que se va a
  /// denegar, no es la barrera.
  Future<void> _busca(String bruta) async {
    final q = bruta.trim();
    if (q.length < 2) {
      if (mounted) setState(() { _encontrados = const []; _buscando = false; });
      return;
    }
    if (mounted) setState(() => _buscando = true);
    try {
      final r = await Backend.callable(FirebaseFunctions.instance, 'buscarPersonas')
          .call({'q': q}).timeout(const Duration(seconds: 15));
      final datos = r.data;
      final lista = datos is Map ? datos['personas'] : null;
      final yo = ref.read(meProvider).value?.uid;
      final gente = <AppUser>[
        if (lista is List)
          for (final x in lista)
            if (PersonaEncontrada.de(x) case final p?)
              if (p.uid != yo) _comoUsuario(p),
      ];
      if (!mounted || _q.trim() != q) return;
      setState(() { _encontrados = gente; _buscando = false; });
    } catch (e) {
      debugPrint('la búsqueda para etiquetar falló: $e');
      if (mounted) setState(() { _encontrados = const []; _buscando = false; });
    }
  }

  /// La fila que trae el buscador, como `AppUser`.
  ///
  /// Se convierte en vez de cambiar el tipo que devuelve la hoja: quien la usa
  /// (`editor_historia.dart`) espera `AppUser`, y cambiarle el tipo a un
  /// fichero de otro por esto sería mover media pantalla para ganar nada. De
  /// esa persona sólo se sabe lo que el servidor manda —lo justo para pintar
  /// una fila—, y es todo lo que hace falta aquí.
  static AppUser _comoUsuario(PersonaEncontrada p) => AppUser(
        uid: p.uid,
        name: p.nombre,
        arroba: p.arroba,
        city: '',
        bio: '',
        birthDate: null,
        photoUrl: p.photoUrl,
      );

  void _alterna(AppUser u) {
    final dentro = _elegidos.any((x) => x.uid == u.uid);
    if (!dentro && _elegidos.length >= Repo.kTopeEtiquetas) {
      // El tope lo aplica también el SERVIDOR (`onEtiquetaCreada` retira las
      // que sobran), así que esto es cortesía, no la barrera.
      showToast(context, context.t.storyTagFull(Repo.kTopeEtiquetas));
      return;
    }
    setState(() {
      if (dentro) {
        _elegidos.removeWhere((x) => x.uid == u.uid);
      } else {
        _elegidos.add(u);
      }
    });
  }

  /// A quién enseñar para lo que se está escribiendo.
  ///
  /// ── LA ARROBA MANDA ───────────────────────────────────────────────────
  /// Si lo escrito es una arroba y alguno de tus mutuos la tiene, ése va EL
  /// PRIMERO, por encima de cualquier parecido de nombre. Es lo que hace que
  /// mencionar sea inequívoco: con dos Martas, `marta.ruiz` es una sola
  /// persona y no puede quedar por debajo de la otra Marta.
  ///
  /// Y se compara por CLAVE DE CONFUSIÓN, no por el texto: quien escriba
  /// `claud1a.dem0` con unos y ceros cae en la misma clave que `claudia.demo`
  /// y encuentra a quien buscaba. Escribir mal el identificador de alguien es
  /// lo más fácil del mundo, y la misma red que impide suplantar sirve aquí
  /// para perdonar la errata.
  ///
  /// Para todo lo demás, el buscador de la casa (`buscaUsuarios`), que ahora
  /// mira también la arroba. No se ha escrito ningún buscador nuevo.
  /// A quién enseñar.
  ///
  /// Con el campo vacío, tus MUTUOS: es a quien más veces vas a querer
  /// mencionar y no cuesta ninguna consulta.
  ///
  /// Con algo escrito, los mutuos que casen **primero** y detrás el resto de la
  /// app. Ese orden no es decoración: quien escribe "marta" casi siempre busca
  /// a la Marta que conoce, y hacerle bajar por una lista de Martas ajenas para
  /// encontrarla sería peor que antes. Los de fuera están, pero después.
  List<AppUser> _paraLoEscrito(List<AppUser> mutuos) {
    if (_q.trim().isEmpty) return mutuos;
    final cerca = buscaUsuariosConArroba(_q, mutuos);
    final vistos = cerca.map((u) => u.uid).toSet();
    final lejos = buscaUsuariosConArroba(_q, _encontrados)
        .where((u) => !vistos.contains(u.uid));
    return [...cerca, ...lejos];
  }




  @override
  Widget build(BuildContext context) {
    final todos = _mutuos;
    final lista = todos == null ? const <AppUser>[] : _paraLoEscrito(todos);

    return Padding(
      // El teclado: sin esto la lista se queda debajo y no se ve lo que se
      // escribe. Es una hoja, no una pantalla.
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.78),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(T.s4, 0, T.s4, T.s2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(context.t.storyTagTitle,
                      style: T.title),
                  // AQUÍ HABÍA UN «solo puedes etiquetar a quien sigues y te
                  // sigue». Se va con la regla que lo sostenía: desde que se
                  // puede mencionar a cualquiera, esa frase era mentira y
                  // además desanimaba a buscar. Lo único que sigue limitando es
                  // el tope por historia, y ése se dice cuando se llega
                  // (`storyTagFull`), no antes de empezar.
                ],
              ),
            ),

            // ── Buscar ────────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(T.s4, T.s2, T.s4, T.s2),
              child: Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(color: T.gray100, borderRadius: T.brFull),
                child: Row(
                  children: [
                    const Icon(Icons.search, size: 18, color: T.gray400),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _ctrl,
                        style: T.body,
                        decoration: InputDecoration(
                          isDense: true,
                          border: InputBorder.none,
                          // El rótulo lleva un `@` delante para anunciar que
                          // se puede mencionar por identificador. Es la pista
                          // más barata que hay: no ocupa una línea de texto y
                          // se lee sin leerla.
                          hintText: '${context.t.storyTagSearch}  ·  @',
                          hintStyle: T.body.copyWith(color: T.gray400),
                        ),
                        onChanged: (v) {
                          // El texto se apunta YA, sin esperar al rebote: así
                          // los mutuos que casan se filtran mientras escribes,
                          // que es instantáneo porque están en memoria. Lo que
                          // espera es la consulta a la red.
                          setState(() => _q = v);
                          _rebote.pide(() => unawaited(_busca(v)));
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),

            Flexible(
              child: todos == null
                  ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 40),
                      child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                    )
                  // Con la consulta en marcha no se afirma que no hay nadie:
                  // todavía no se sabe. Se deja el hueco quieto, que es menos
                  // ruidoso que un cartel que aparece y desaparece por letra.
                  : lista.isEmpty && _buscando
                      ? const Padding(
                          padding: EdgeInsets.symmetric(vertical: 28),
                          child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                        )
                      : lista.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.fromLTRB(T.s4, 24, T.s4, 32),
                          child: Text(
                            // "No tienes mutuos" y "nadie se llama así" son dos
                            // cosas distintas y la respuesta no puede ser la
                            // misma: una se arregla siguiendo a gente y la otra
                            // borrando lo que has escrito.
                            // Con algo escrito y sin resultados, la respuesta
                            // es una sola: no hay nadie así. Ya no hace falta
                            // distinguir «existe pero no os seguís», porque eso
                            // ha dejado de impedir nada.
                            _q.trim().isEmpty
                                ? context.t.storyTagNobody
                                : context.t.storyTagNoMatch,
                            style: T.body.copyWith(color: T.gray500),
                          ),
                        )
                      : ListView.builder(
                          shrinkWrap: true,
                          padding: const EdgeInsets.only(bottom: T.s2),
                          itemCount: lista.length,
                          itemBuilder: (_, i) {
                            final u = lista[i];
                            final puesto = _elegidos.any((x) => x.uid == u.uid);
                            return _Fila(u: u, puesto: puesto, onTap: () => _alterna(u));
                          },
                        ),
            ),

            // Si la lista no se pudo cargar se dice, en vez de dejar un "no
            // sigues a nadie" que sería mentira.
            if (_fallo)
              Padding(
                padding: const EdgeInsets.fromLTRB(T.s4, 0, T.s4, T.s2),
                child: Text(context.t.storyTagLoadError, style: T.caption),
              ),

            // ── Listo ─────────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(T.s4, T.s2, T.s4, T.s3),
              child: SizedBox(
                width: double.infinity,
                child: Semantics(
                  button: true,
                  label: context.t.storyEditorDone,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => Navigator.of(context).pop(List<AppUser>.of(_elegidos)),
                    child: Container(
                      height: 52,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: T.pink, borderRadius: T.brFull),
                      child: Text(
                        _elegidos.isEmpty
                            ? context.t.storyEditorDone
                            : '${context.t.storyEditorDone}  ·  ${_elegidos.length}/${Repo.kTopeEtiquetas}',
                        style: T.label.copyWith(color: T.white, fontWeight: FontWeight.w700, fontSize: 16),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Fila extends StatelessWidget {
  const _Fila({required this.u, required this.puesto, required this.onTap});

  final AppUser u;
  final bool puesto;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: puesto,
        // El lector de pantalla dice las dos cosas: con dos Martas, dos filas
        // que sólo digan «Marta» suenan idénticas, que es justo lo que la
        // arroba viene a resolver.
        label: (u.arroba ?? '').isEmpty ? u.name : '${u.name} ${arrobaVisible(u.arroba!)}',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: T.s4, vertical: 8),
            color: puesto ? T.pinkWash : Colors.transparent,
            child: Row(
              children: [
                MAvatar(u.name.isEmpty ? '?' : u.name,
                    mood: u.activeMood, size: 40, photoUrl: urlFoto(u.photoUrl)),
                const SizedBox(width: T.s3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(u.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: T.label.copyWith(fontWeight: puesto ? FontWeight.w700 : FontWeight.w500)),
                      // DEBAJO del nombre y en gris: desempata sin competir.
                      // Es lo que permite distinguir a dos personas que se
                      // llaman igual, que es el motivo de que la arroba exista.
                      if ((u.arroba ?? '').isNotEmpty) ArrobaEtiqueta(u.arroba),
                    ],
                  ),
                ),
                Icon(
                  puesto ? Icons.check_circle : Icons.radio_button_unchecked,
                  size: 22,
                  color: puesto ? T.pink : T.gray400,
                ),
              ],
            ),
          ),
        ),
      );
}


/// **Lo que se puede hacer desde el aviso de "te han etiquetado".**
///
/// Esta hoja es la mitad de la decisión del dueño. La otra mitad fue quitar la
/// aprobación previa: la etiqueta se publica sin preguntar, así que cuando esto
/// se abre la historia YA está en la calle, y quien la ve está a 500 m. Las dos
/// cosas que hacen eso soportable son que el aviso llegue al instante (llega:
/// ~1,2 s, medido en `qa/etiquetas-aviso.js`) y que desde el propio aviso se
/// pueda uno quitar sin buscar nada. Esto es lo segundo.
///
/// Por eso el orden y el peso de los dos botones:
///
///  · **VER LA HISTORIA** arriba, porque nadie decide sin mirar; y
///  · **QUITARME** abajo, en rosa, sin confirmación y sin preguntar por qué.
///    No avisa al autor —lo garantiza `onEtiquetaBorrada`, que no manda nada a
///    nadie—, así que quitarse no cuesta una conversación.
///
/// Si la historia ya no existe (caducó, o el autor la borró) no se ofrece
/// verla: la etiqueta se fue con ella y el aviso ya no lleva a ninguna parte.
Future<void> abrirAvisoEtiqueta(
  BuildContext context,
  WidgetRef ref, {
  required String fotoId,
  required String autorNombre,
  String? autorUid,
}) async {
  // ── Por qué esto se guarda ANTES de nada ────────────────────────────────
  //
  // El `context` que llega es el de la FILA del aviso, dentro de una lista que
  // se rehace sola cada vez que el flujo de avisos emite. Entre que se abre la
  // hoja y se cierra puede desaparecer, y entonces cualquier `context.mounted`
  // de después dice que no y la función se va en silencio: ni visor, ni error,
  // ni toast. Eso es exactamente lo que estaba pasando y lo que costó dos
  // vueltas de barrido encontrar, porque "no pasa nada" no deja rastro.
  //
  // Con el Navigator guardado de antemano, lo que empuja el visor es la
  // pantalla —que no se va a ninguna parte—, no la fila.
  final raiz = Navigator.of(context);

  // LA HOJA NO ABRE EL VISOR: devuelve "quiero verla" y lo abre esto. Se hacía
  // dentro y también estaba mal: después de `pop()` el contexto de la hoja
  // pertenece a una ruta que ya no existe.
  final quiereVerla = await showMSheet<String>(context, (_) => _HojaAvisoEtiqueta(
        fotoId: fotoId,
        autorNombre: autorNombre,
        autorUid: autorUid,
      ));
  // Se anota siempre: si un día la historia no se abre desde el aviso, esta
  // línea dice si es que la hoja se cerró sin pedirlo o que falló lo de abajo.
  // Ya ha hecho falta dos veces.
  debugPrint('etiquetas: hoja del aviso cerrada con "$quiereVerla"');
  if (quiereVerla != 'ver') return;
  if (!raiz.mounted) {
    debugPrint('etiquetas: la pantalla ya no está, no se abre la historia');
    return;
  }

  // ── Y calentar `perfilPrivadoProvider` antes de abrir ───────────────────
  //
  // `abrirColaHistorias` pregunta `puedoVerContenidoDeProvider`, que mientras
  // no SABE si el autor es privado contesta que no —lo prudente, y así debe
  // ser—. Pero desde un aviso ésta es la primera vez que se mira a ese autor:
  // el `StreamProvider` no tiene valor todavía, así que el visor se cerraba
  // antes de abrirse. En las demás pantallas no pasa porque la lista que
  // enseña la historia ya lo está observando cuando la tocas.
  //
  // Y `ref.read(provider.future)` NO vale: un provider que nadie escucha se
  // descarta en cuanto se crea y ese `await` se queda colgado para siempre.
  // Hay que suscribirse de verdad y no soltarlo hasta que el visor se cierra,
  // porque quien lo lee es él.
  // TODO lo que viene sale del CONTENEDOR de la raíz, no del `ref` de la fila
  // del aviso. La fila vive dentro de una lista que se rehace sola cada vez que
  // el flujo de avisos emite; si desaparece mientras se espera, su `ref` deja
  // de servir y lo que dependa de él se cae o se queda colgado — sin visor, sin
  // error y sin una sola línea en el registro. El contenedor no se va a ninguna
  // parte mientras la app esté abierta.
  final contenedor = ProviderScope.containerOf(raiz.context, listen: false);
  ProviderSubscription<AsyncValue<bool>>? viva;
  try {
    if (autorUid != null) {
      // Y esto va por el CONTENEDOR de la raíz, no por el `ref` de la fila.
      // Tercera versión de lo mismo, y la razón es la misma de siempre: el
      // `ref` pertenece a la fila del aviso, así que si la lista se rehace
      // mientras se espera, la suscripción muere, el provider se descarta y el
      // `await` se queda colgado para siempre — sin visor, sin error y sin una
      // sola línea en el registro. El contenedor de la raíz no se va a ninguna
      // parte mientras la app esté abierta.
      viva = contenedor.listen(perfilPrivadoProvider(autorUid), (_, _) {});
      try {
        await contenedor
            .read(perfilPrivadoProvider(autorUid).future)
            .timeout(const Duration(seconds: 8));
        debugPrint('etiquetas: $autorUid privado='
            '${contenedor.read(perfilPrivadoProvider(autorUid)).value}');
      } on TimeoutException {
        // La máquina puede ir muy cargada. Se sigue igualmente: como mucho el
        // visor dirá que no puede enseñarla, que es el comportamiento prudente
        // de siempre — no se enseña nada que no se deba.
        debugPrint('etiquetas: sin saber aún si $autorUid es privado');
      }
    }
    final f = await contenedor.read(repoProvider).fotoPorId(fotoId);
    if (f == null) {
      debugPrint('etiquetas: la historia $fotoId ya no existe');
      return;
    }
    if (!raiz.mounted) {
      debugPrint('etiquetas: la pantalla se fue mientras se leía la historia');
      return;
    }
    debugPrint('etiquetas: abriendo el visor de $fotoId');
    await abrirVisorHistoria(
      raiz.context,
      diapositivas: [DiapositivaHistoria.deFoto(f)],
      autor: autorNombre,
      autorUid: autorUid,
      autorMood: f.mood,
      autorMoodPropio: f.moodPropio,
    );
  } catch (e) {
    // Caducó, la borraron, o el permiso ya no está. Se anota y no se rompe
    // nada: el aviso simplemente ya no lleva a ninguna parte.
    debugPrint('etiquetas: no se pudo abrir la historia $fotoId: $e');
  } finally {
    viva?.close();
  }
}

class _HojaAvisoEtiqueta extends ConsumerStatefulWidget {
  const _HojaAvisoEtiqueta({required this.fotoId, required this.autorNombre, this.autorUid});

  final String fotoId, autorNombre;
  final String? autorUid;

  @override
  ConsumerState<_HojaAvisoEtiqueta> createState() => _HojaAvisoEtiquetaState();
}

class _HojaAvisoEtiquetaState extends ConsumerState<_HojaAvisoEtiqueta> {
  bool _ocupado = false;

  Future<void> _quitarme() async {
    setState(() => _ocupado = true);
    try {
      await ref.read(repoProvider).quitarmeDeEtiqueta(widget.fotoId);
      if (!mounted) return;
      Navigator.of(context).pop();
      showToast(context, context.t.storyTagRemovedMe);
    } catch (e) {
      debugPrint('no se pudo quitar la etiqueta: $e');
      if (mounted) setState(() => _ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(T.s4, 0, T.s4, T.s3),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.t.notifTagged(widget.autorNombre), style: T.title),
            const SizedBox(height: T.s3),
            _Boton(
              texto: context.t.storyTagOpenStory,
              icono: Icons.visibility_outlined,
              // Sólo cierra devolviendo la intención; abrir la historia es cosa
              // de `abrirAvisoEtiqueta` (ver su cabecera).
              onTap: _ocupado ? null : () => Navigator.of(context).pop('ver'),
            ),
            const SizedBox(height: 10),
            _Boton(
              key: const Key('quitarme-etiqueta-aviso'),
              texto: context.t.storyTagRemoveMe,
              icono: Icons.close,
              relleno: true,
              onTap: _ocupado ? null : _quitarme,
            ),
          ],
        ),
      );
}

class _Boton extends StatelessWidget {
  const _Boton({super.key, required this.texto, required this.icono, this.relleno = false, this.onTap});

  final String texto;
  final IconData icono;
  final bool relleno;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: texto,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            height: 52,
            width: double.infinity,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: relleno ? T.pink : T.gray100,
              borderRadius: T.brFull,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icono, size: 18, color: relleno ? T.white : T.ink),
                const SizedBox(width: 8),
                Text(texto,
                    style: T.label.copyWith(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: relleno ? T.white : T.ink)),
              ],
            ),
          ),
        ),
      );
}

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/i18n.dart';
import '../core/mood.dart';
import '../core/models.dart';
import '../core/fechas.dart';
import '../core/tokens.dart';
import '../core/widgets.dart';
import '../data/fotos.dart' show urlFoto;
import '../data/repo.dart' show Repo;
import '../core/abrir_ficha.dart';
import '../state.dart';
// La ficha de otra persona, tal cual la abre Cerca. Se IMPORTA y no se copia:
// tocar a alguien aquí tiene que llevar exactamente al mismo sitio que tocarle
// en Cerca, en un chat o en la lista de seguidores.
// El botón de seguir vive con el perfil (necesita Riverpod, y `core/widgets.dart`
// es deliberadamente tonto). Se usa su versión de FILA: la misma lógica de
// estados (seguir / solicitado / dejar de seguir), el mismo trato al perfil
// privado y el mismo aviso al fallar. Aquí NO se reimplementa nada de eso.
import 'profile.dart' show BotonSeguir;
// La ficha de alguien resuelta por uid y cacheada por Riverpod. Ya existe para
// las filas sueltas de las solicitudes: se reutiliza en vez de abrir otro
// camino que pediría el mismo documento por su cuenta.
import 'seguidores.dart' show fichaDeProvider;

/// S·Descubre personas — quién quiere seguirte y a quién podrías seguir tú.
///
/// Dos secciones sobre la misma pantalla, que es lo que pidió el dueño con la
/// captura de Instagram delante:
///
///  1. **Solicitudes de seguimiento**: quien ha pedido seguirte y aún no le has
///     contestado, con **Confirmar** y **Eliminar** que se resuelven ahí mismo.
///  2. **Sugerencias para ti**: gente que podrías seguir, con **Seguir** y una
///     **X** que se acuerda del descarte.
///
/// **Qué NO se pide aquí.** Ni una historia, ni una foto, ni un destacado, ni
/// el grafo de nadie. De una cuenta privada a la que no sigues sale lo que
/// `users` deja leer a cualquiera con sesión —nombre, foto y mood— y nada más.
/// No es delicadeza: pedir su contenido lo denegarían las reglas, y una
/// consulta denegada no devuelve "menos filas", devuelve un error que se lleva
/// por delante la lista entera (ya pasó con la tira de historias).
///
/// **Rendimiento.** Ver el comentario largo de [sugerenciasProvider]. En
/// resumen: no se estrena ni una consulta. Todo sale de streams que la app ya
/// tiene abiertos (`seguidoresProvider`, `siguiendoProvider`,
/// `heartsGivenProvider`, `nearbyProvider`, `solicitudesSeguimientoProvider`) y
/// las únicas lecturas nuevas son las fichas de la gente que se acaba pintando,
/// con tope de [_kTopeSugerencias] y de una en una (`fichasDe`), nunca en un
/// `whereIn`.
class DescubrePersonasScreen extends ConsumerStatefulWidget {
  const DescubrePersonasScreen({super.key});

  @override
  ConsumerState<DescubrePersonasScreen> createState() => _DescubrePersonasScreenState();
}

/// Cuántas solicitudes se ven de entrada. Con más, aparece "Ver todo".
const _kSolicitudesVisibles = 3;

class _DescubrePersonasScreenState extends ConsumerState<DescubrePersonasScreen> {
  /// "Ver todo" pulsado: la sección 1 deja de recortarse.
  bool _todasLasSolicitudes = false;

  /// Solicitudes ya contestadas en esta pantalla.
  ///
  /// El stream de Firestore acaba quitándolas solo, pero tarda su vuelta al
  /// servidor y la fila se quedaría un segundo largo con los dos botones
  /// puestos, invitando a pulsarlos otra vez. Se apunta el uid y la fila
  /// desaparece en el acto; si la escritura falla, se desapunta y vuelve.
  final _resueltas = <String>{};

  /// LO QUE SE ESTÁ ENSEÑANDO en «Sugerencias para ti», con SU orden.
  ///
  /// **Por qué la pantalla se guarda la lista en vez de pintar lo que diga el
  /// proveedor en cada momento.** [sugerenciasProvider] depende de
  /// `siguiendoProvider`, así que en cuanto sigues a alguien cambia su propia
  /// entrada, se recalcula ENTERO y devuelve otra lista: sin esa persona, con
  /// todas las de debajo subidas una fila y con alguien nuevo entrando por el
  /// final. Y mientras recalcula, Riverpod deja el estado en `AsyncLoading`,
  /// que no casa con `AsyncData`: la sección entera se sustituía por tres
  /// esqueletos grises y volvía reordenada. Medido por fotogramas el
  /// 21-ago-2026 contra la app publicada, pulsando «Seguir» en la 4ª fila:
  /// 60 ms después del clic la lista de 12 filas era tres esqueletos, y 75 ms
  /// más tarde volvía sin la fila pulsada. Eso es el parpadeo que se veía.
  ///
  /// La cura no es un retardo ni quitar una animación: es que **seguir a
  /// alguien no cambie la lista**. Aquí sólo entra gente por el final y nadie
  /// se cae de su sitio salvo que la quites tú con la X. La fila pulsada se
  /// queda donde está y su botón pasa a «Solicitado» / «Dejar de seguir», que
  /// además es el acuse de recibo que antes no había. Al salir y volver a
  /// entrar la lista se rehace de cero (el proveedor es `autoDispose`) y quien
  /// ya sigues deja de salir, que es lo que toca.
  ///
  /// `null` = todavía no ha llegado ninguna lista; eso, y sólo eso, pinta
  /// esqueletos.
  List<Sugerencia>? _pintadas;

  /// A quién has quitado con la X en esta visita. Se va en el acto y, si la
  /// escritura falla, vuelve a su sitio.
  final _quitadas = <String>{};

  /// Mezcla lo que trae el proveedor con lo que ya se está enseñando: lo que ya
  /// estaba se queda DONDE ESTABA —con su ficha fresca si sigue viniendo, y con
  /// la que ya tenía si ha dejado de venir, que es justo lo que pasa al seguir
  /// a alguien— y lo nuevo entra por el final.
  ///
  /// [descartados] son los descartes GUARDADOS, los de la X de cualquier
  /// visita. Mandan siempre, y por eso hay que pasarlos: la lista se pinta en
  /// cuanto hay gente, y el documento de descartes puede llegar un instante
  /// más tarde. Sin esto, quien se colara en esa primera pintura se quedaba
  /// clavado el resto de la visita —el pin, que es lo que evita que la lista se
  /// mueva al seguir, se lo comía—, y una persona a la que ya habías dicho que
  /// no volvía a salir cada vez que abrías la pantalla.
  void _mezclar(List<Sugerencia> nuevas, Map<String, int> descartados) {
    final antes = _pintadas ?? const <Sugerencia>[];
    final porUid = {for (final s in nuevas) s.uid: s};
    final out = <Sugerencia>[];
    final puestos = <String>{};
    for (final s in antes) {
      if (_quitadas.contains(s.uid) || descartados.containsKey(s.uid)) continue;
      out.add(porUid[s.uid] ?? s);
      puestos.add(s.uid);
    }
    // Y los nuevos, por el final, SOLO hasta completar el tope. Sin este
    // límite la lista crecía sola: cada vez que sigues a alguien su fila se
    // queda (a propósito) pero el proveedor devuelve a otra persona en su
    // hueco, y entrar una fila nueva por abajo cada vez que pulsas es otra
    // forma de que la pantalla se mueva bajo el dedo. Con el tope, seguir a
    // alguien deja la lista EXACTAMENTE igual: sólo cambia su botón.
    for (final s in nuevas) {
      if (out.length >= _kTopeSugerencias) break;
      if (puestos.contains(s.uid) || _quitadas.contains(s.uid) || descartados.containsKey(s.uid)) continue;
      out.add(s);
    }
    _pintadas = out;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final solicitudes = [
      for (final s in ref.watch(solicitudesSeguimientoProvider).value ?? const <Seguimiento>[])
        if (!_resueltas.contains(s.from)) s,
    ]..sort((a, b) => (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)));
    final sugerencias = ref.watch(sugerenciasProvider);

    final visibles = _todasLasSolicitudes
        ? solicitudes
        : solicitudes.take(_kSolicitudesVisibles).toList();
    final hayMasSolicitudes = solicitudes.length > visibles.length;

    final lista = <Widget>[];

    // ── Sección 1 · Solicitudes ─────────────────────────────────────────
    //
    // La cabecera va SIEMPRE, también sin solicitudes: quitarla dejaría la
    // pantalla abriéndose directamente en "Sugerencias para ti" y quien viene
    // del aviso de Home no sabría si es que no hay ninguna o es que se ha
    // equivocado de sitio. Lo que cambia es lo de debajo: en vez de un hueco,
    // una línea que lo dice.
    lista.add(_Cabecera(
      titulo: t.discoverRequestsSection,
      accion: hayMasSolicitudes ? t.discoverSeeAll : null,
      onAccion: hayMasSolicitudes ? () => setState(() => _todasLasSolicitudes = true) : null,
    ));
    if (solicitudes.isEmpty) {
      lista.add(_LineaVacia(t.discoverNoRequests));
    } else {
      for (final s in visibles) {
        lista.add(_FilaSolicitud(
          key: ValueKey('sol_${s.from}'),
          seguimiento: s,
          onResuelta: (uid) => setState(() => _resueltas.add(uid)),
          onFallo: (uid) => setState(() => _resueltas.remove(uid)),
        ));
      }
    }

    // ── Sección 2 · Sugerencias ─────────────────────────────────────────
    lista.add(const SizedBox(height: T.s5));
    lista.add(_Cabecera(titulo: t.discoverSuggestionsSection));
    // OJO con mirar el TIPO del `AsyncValue`. Al recalcular, Riverpod deja el
    // estado en `AsyncLoading` **con el valor anterior dentro**, y
    // `AsyncLoading` no casa con `AsyncData`. Escrito como un `switch` por
    // tipo, cualquier recálculo —seguir a alguien, que entre alguien nuevo en
    // Cerca, que llegue un corazón— tiraba la lista entera y pintaba
    // esqueletos encima. Se mira si HAY valor, no de qué tipo es el estado.
    final descartados = ref.watch(descartesSugerenciasProvider).value ?? const <String, int>{};
    if (sugerencias.hasValue) _mezclar(sugerencias.value!, descartados);
    final pintadas = [
      for (final s in _pintadas ?? const <Sugerencia>[])
        if (!_quitadas.contains(s.uid) && !descartados.containsKey(s.uid)) s,
    ];
    if (_pintadas == null) {
      // Ni una lista todavía. Si además ha reventado, se dice; si no, se espera.
      lista.addAll(sugerencias.hasError
          ? [_LineaVacia(t.discoverNoSuggestions)]
          : const [RowSkeleton(), RowSkeleton(), RowSkeleton()]);
    } else if (pintadas.isEmpty) {
      lista.add(_LineaVacia(t.discoverNoSuggestions));
    } else {
      for (final s in pintadas) {
        lista.add(_FilaSugerencia(
          key: ValueKey('sug_${s.uid}'),
          sugerencia: s,
          onDescartada: (uid) => setState(() => _quitadas.add(uid)),
          onFallo: (uid) => setState(() => _quitadas.remove(uid)),
        ));
      }
    }
    lista.add(const SizedBox(height: T.s8));

    return Scaffold(
      backgroundColor: T.white,
      body: SafeArea(
        child: Column(
          children: [
            MHeader(
              back: true,
              title: t.discoverTitle,
              titleStyle: T.body.copyWith(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            Expanded(
              child: ListView(
                padding: T.screenPad,
                children: lista,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Cabecera de sección ────────────────────────────────────────────────────

/// El rótulo de una sección y, a la derecha, su acción opcional ("Ver todo").
class _Cabecera extends StatelessWidget {
  const _Cabecera({required this.titulo, this.accion, this.onAccion});

  final String titulo;
  final String? accion;
  final VoidCallback? onAccion;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: T.s3, bottom: T.s1),
        child: Row(
          children: [
            Expanded(
              // `container: true` no es cosmético. Sin él este texto NO deja
              // nodo propio: se funde con el botón de al lado y la cabecera
              // entera sale como un solo botón de 380 px llamado "Solicitudes
              // de seguimiento Ver todo" —comprobado con el barrido—, así que
              // "Ver todo" deja de existir por separado para un lector de
              // pantalla y su sitio tocable pasa a ser toda la fila.
              child: Semantics(
                container: true,
                header: true,
                child: Text(titulo, style: T.label.copyWith(fontSize: 15)),
              ),
            ),
            if (accion != null)
              Semantics(
                container: true,
                button: true,
                label: accion,
                // `onTap` en el propio nodo: es lo que permite ACTIVARLO desde
                // un lector de pantalla, no sólo leerlo. Y `excludeSemantics`
                // porque si no el `Text` de dentro deja su propio nodo y el
                // botón sale por duplicado, con el rótulo repartido entre padre
                // e hijo (mismo motivo que en `BotonSeguir`).
                onTap: onAccion,
                excludeSemantics: true,
                child: GestureDetector(
                  onTap: onAccion,
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    // 44 de alto: el mínimo tocable de los tokens. Con el
                    // padding de antes el enlace medía 22 px y había que
                    // apuntar.
                    height: T.touchMin,
                    padding: const EdgeInsets.symmetric(horizontal: T.s2),
                    alignment: Alignment.center,
                    child: Text(
                      accion!,
                      style: T.caption.copyWith(color: T.pinkOn, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
}

/// El "no hay nada" de una sección: UNA línea en su sitio, no una pantalla
/// vacía. Una sección sin filas y sin esto deja un hueco entre dos cabeceras
/// que se lee como un fallo de la app.
class _LineaVacia extends StatelessWidget {
  const _LineaVacia(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: T.s2),
        padding: const EdgeInsets.symmetric(horizontal: T.s4, vertical: T.s3),
        decoration: BoxDecoration(color: T.gray50, borderRadius: T.brMd),
        child: Text(texto, style: T.caption),
      );
}

// ── Pieza común de las dos secciones ───────────────────────────────────────

/// Foto + nombre + una línea debajo, y lo que le pongan a la derecha.
///
/// Lo tocable es LA PERSONA, y los botones quedan FUERA de ese toque: si el
/// `GestureDetector` los envolviera, el nodo de la fila se comería el suyo y
/// "Confirmar" dejaría de existir para un lector de pantalla (y para el barrido
/// de QA). Es la misma lección que ya está escrita en `seguidores.dart`.
class _FilaPersona extends ConsumerStatefulWidget {
  const _FilaPersona({
    required this.uid,
    required this.nombre,
    required this.photoUrl,
    required this.mood,
    required this.linea,
    required this.acciones,
    this.etiquetaLinea,
  });

  final String uid, nombre, linea;

  /// La misma línea, pero entera, para el rótulo de accesibilidad. Existe
  /// porque lo que se PINTA tiene que caber al lado de dos botones y acaba en
  /// telegrama ("Cerca de ti ahora · hace 5 min"), mientras que lo que se LEE
  /// no tiene ese problema y puede decir la frase completa.
  final String? etiquetaLinea;
  final String? photoUrl;
  final Mood? mood;
  final Widget acciones;

  @override
  ConsumerState<_FilaPersona> createState() => _FilaPersonaState();
}

class _FilaPersonaState extends ConsumerState<_FilaPersona> {
  bool _abriendo = false;

  /// La ficha pide un `NearbyUser` entero y aquí sólo hay el documento de
  /// `users`, así que se arma con `personById` — el mismo camino que usan la
  /// cabecera de un chat y la lista de seguidores. Es una llamada a la red:
  /// mientras va, un segundo toque no la repite.
  Future<void> _abrirFicha() async {
    await abrirFichaPersona(
      context,
      ref,
      widget.uid,
      ocupado: () => _abriendo,
      marcarOcupado: (v) => setState(() => _abriendo = v),
    );
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: T.s2),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                button: true,
                // El rótulo lleva dentro la línea de contexto: así el nodo dice
                // de una vez "Rocío, te sigue" en vez de dejar dos trozos
                // sueltos que nadie relaciona.
                label: () {
                  final l = widget.etiquetaLinea ?? widget.linea;
                  return l.isEmpty ? widget.nombre : '${widget.nombre}, $l';
                }(),
                excludeSemantics: true,
                child: GestureDetector(
                  onTap: _abrirFicha,
                  behavior: HitTestBehavior.opaque,
                  child: Row(
                    children: [
                      MAvatar(widget.nombre, mood: widget.mood, size: 46, photoUrl: urlFoto(widget.photoUrl)),
                      const SizedBox(width: T.s3),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              widget.nombre,
                              style: T.body.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              widget.linea,
                              style: T.caption.copyWith(fontSize: 12),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: T.s2),
            widget.acciones,
          ],
        ),
      );
}

/// Botón de fila: 34 px de alto, como el `BotonSeguir` compacto. No se usa
/// `PrimaryButton` porque son 56 y una fila con dos de ésos ocupa media
/// pantalla.
class _BotonFila extends StatelessWidget {
  const _BotonFila(this.texto, {required this.onTap, this.relleno = false, this.ocupado = false});

  final String texto;
  final VoidCallback onTap;

  /// Rosa (la acción que se ofrece) o gris (la salida). Igual que en
  /// `BotonSeguir`: pintar las dos igual de llamativas empuja a deshacer lo que
  /// acabas de hacer.
  final bool relleno;

  /// Escritura en vuelo: el botón deja de responder para no mandarla dos veces.
  final bool ocupado;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: texto,
        excludeSemantics: true,
        child: GestureDetector(
          onTap: ocupado ? null : onTap,
          behavior: HitTestBehavior.opaque,
          child: Opacity(
            opacity: ocupado ? 0.5 : 1,
            child: Container(
              height: 34,
              constraints: const BoxConstraints(maxWidth: 92),
              padding: const EdgeInsets.symmetric(horizontal: T.s2 + 2),
              decoration: BoxDecoration(
                color: relleno ? T.pink : T.gray100,
                borderRadius: T.brFull,
              ),
              alignment: Alignment.center,
              child: Text(
                texto,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: T.caption.copyWith(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: relleno ? T.white : T.ink,
                ),
              ),
            ),
          ),
        ),
      );
}

// ── Sección 1 · una solicitud ──────────────────────────────────────────────

/// Una solicitud de seguimiento, con su línea de contexto y sus dos botones.
///
/// **La línea de contexto.** En la captura de referencia son las caras de los
/// amigos en común y un número. Aquí NO se puede: el grafo de otra persona no
/// se lee desde el cliente y no es una cuestión de coste. La regla de lectura
/// de `follows` es `uid() == resource.data.from || uid() == resource.data.to`,
/// así que una consulta "a quién sigue Fulanito" se DENIEGA entera —no devuelve
/// menos filas, revienta— y no hay ningún contador desnormalizado del que sacar
/// la intersección. Habría que sellarla desde el servidor, como se hizo con
/// `autorPrivado`, y eso es una Function y un campo nuevos.
///
/// Se pone en su lugar lo que sí se sabe **sin una sola lectura de más**, por
/// orden de lo que más dice de esa persona ahora mismo:
///
///  1. está cerca de ti ahora (sale de `nearbyProvider`, que ya está abierto);
///  2. lleva tu mismo mood;
///  3. el mood que lleva;
///
/// y detrás, siempre, hace cuánto lo pidió (`follows.createdAt`, que ya viene
/// en el documento de la solicitud). "Hace tres semanas" es exactamente lo que
/// hace falta para decidir sobre una solicitud vieja.
class _FilaSolicitud extends ConsumerStatefulWidget {
  const _FilaSolicitud({
    super.key,
    required this.seguimiento,
    required this.onResuelta,
    required this.onFallo,
  });

  final Seguimiento seguimiento;
  final void Function(String uid) onResuelta;
  final void Function(String uid) onFallo;

  @override
  ConsumerState<_FilaSolicitud> createState() => _FilaSolicitudState();
}

class _FilaSolicitudState extends ConsumerState<_FilaSolicitud> {
  bool _ocupado = false;

  Future<void> _resolver({required bool confirmar}) async {
    if (_ocupado) return;
    final t = context.t;
    final quien = widget.seguimiento.from;
    // Todo lo que sale de `ref` se coge AHORA, antes de tocar nada. En cuanto
    // la fila desaparece de la lista este `State` queda descartado, y leer un
    // provider desde un `ref` descartado lanza: la escritura se quedaba a
    // medias y el descarte del rechazo no llegaba a guardarse.
    final repo = ref.read(repoProvider);
    final descartes = ref.read(descartesSugerenciasProvider).value;
    setState(() => _ocupado = true);
    // Fuera de la lista YA: la vuelta al servidor tarda, y una fila que sigue
    // ahí con los dos botones puestos invita a pulsarlos otra vez.
    widget.onResuelta(quien);
    try {
      if (confirmar) {
        await repo.aceptarSeguidor(quien);
      } else {
        await repo.rechazarSeguidor(quien);
        // Y se apunta como descarte. No es un adorno: rechazar borra el
        // `follows`, así que sin esto la misma persona reaparecía DOS FILAS más
        // abajo, en las sugerencias —"te sigue" ya no, pero "está cerca" sí—,
        // que es exactamente lo que no quiere ver quien acaba de decir que no.
        // Confirmar, en cambio, sí debe llevarla a las sugerencias: ahí la fila
        // es "sígueles tú también", que es lo que toca.
        await descartarSugerencia(repo, quien, actuales: descartes);
      }
    } catch (_) {
      // Si la escritura falla, la fila vuelve: dejarla desaparecida sería
      // mentir sobre algo que no ha pasado.
      widget.onFallo(quien);
      if (mounted) showToast(context, t.discoverFollowRequestError);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final s = widget.seguimiento;
    final ficha = ref.watch(fichaDeProvider(s.from)).value;
    final miMood = ref.watch(meProvider).value?.activeMood;
    final cerca = ref.watch(uidsCercaAhoraProvider).contains(s.from);
    final suMood = ficha?.activeMood;

    // Lo que se pinta va en telegrama —al lado hay dos botones y el ancho es
    // el que es—; lo que se lee va entero. Ver `etiquetaLinea`.
    final contexto = cerca
        ? t.discoverNearbyNow
        : (suMood != null && suMood == miMood)
            ? t.discoverSameMoodNow
            : suMood?.etiqueta(context.t) ?? '';
    final cuando = s.createdAt == null ? '' : haceTexto(t, s.createdAt!);
    final corta = [if (contexto.isNotEmpty) contexto, if (cuando.isNotEmpty) cuando].join(' · ');
    final larga =
        [if (contexto.isNotEmpty) contexto, if (cuando.isNotEmpty) t.discoverRequestedAgo(cuando)].join(', ');

    return _FilaPersona(
      uid: s.from,
      // Mientras la ficha no llega, el hueco del nombre y el avatar sin
      // inicial. Antes se enseñaba el uid crudo, que no le dice nada a nadie.
      nombre: ficha?.name ?? '',
      photoUrl: ficha?.photoUrl,
      mood: suMood,
      linea: corta,
      etiquetaLinea: larga,
      acciones: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _BotonFila(t.discoverConfirm, relleno: true, ocupado: _ocupado, onTap: () => _resolver(confirmar: true)),
          const SizedBox(width: T.s2),
          _BotonFila(t.discoverDelete, ocupado: _ocupado, onTap: () => _resolver(confirmar: false)),
        ],
      ),
    );
  }
}

// ── Sección 2 · las sugerencias ────────────────────────────────────────────

/// Quién sale AHORA MISMO en Cerca, sólo los uids.
///
/// Sale de `nearbyProvider`, que ya está abierto para Home y para Cerca: no es
/// una consulta nueva, es la misma lista mirada de otra manera. Sirve para
/// poder decir "ahora mismo cerca de ti" en la línea de una solicitud sin pedir
/// nada.
final uidsCercaAhoraProvider = Provider.autoDispose<Set<String>>((ref) =>
    {for (final p in ref.watch(nearbyProvider).value ?? const <NearbyUser>[]) p.uid});

/// Por qué se sugiere a alguien. El orden del enum ES el orden de prioridad.
enum MotivoSugerencia {
  /// Te sigue y tú no le sigues. Es la señal más fuerte que hay y no cuesta ni
  /// una lectura: su interés ya está declarado.
  teSigue,

  /// Le diste un corazón. Lo sabes tú y sólo tú (el corazón es anónimo para
  /// quien lo recibe), así que enseñártelo a ti no rompe nada.
  corazon,

  /// Está cerca y lleva tu mismo mood: las dos cosas que unen a la gente en
  /// moodi, a la vez.
  mismoMoodCerca,

  /// Has coincidido cerca.
  cerca,
}

/// Alguien a quien podrías seguir, ya resuelto: quién es y por qué sale.
class Sugerencia {
  const Sugerencia({
    required this.uid,
    required this.nombre,
    required this.motivo,
    this.photoUrl,
    this.mood,
  });

  final String uid, nombre;
  final MotivoSugerencia motivo;
  final String? photoUrl;
  final Mood? mood;
}

/// Cuántas sugerencias se resuelven como mucho. También es el tope de fichas
/// que se piden, así que es el coste máximo de la pantalla.
const _kTopeSugerencias = 12;

/// Cupos por motivo, para que la lista sea una MEZCLA y no doce filas de lo
/// mismo. Sin ellos, quien tiene treinta seguidores sin devolver no vería
/// jamás a nadie de cerca, que es justo lo que hace distinto a moodi.
const _kCupos = <MotivoSugerencia, int>{
  MotivoSugerencia.teSigue: 5,
  MotivoSugerencia.corazon: 3,
  MotivoSugerencia.mismoMoodCerca: 5,
  MotivoSugerencia.cerca: _kTopeSugerencias,
};

/// A quién podrías seguir.
///
/// **EL CRITERIO, y por qué éste.** moodi no es una red de amistades: aquí lo
/// que une a la gente es la CERCANÍA y el MOOD. Copiar "amigos en común" de la
/// referencia no es que salga caro, es que no se puede —el grafo de otra
/// persona no se lee desde el cliente, ver el comentario de `_FilaSolicitud`—,
/// así que las señales son otras, y todas ellas ya están en memoria:
///
///  1. **te sigue y tú no** (`seguidoresProvider` − `siguiendoProvider`). La
///     reciprocidad es la señal más fuerte y la más barata que hay;
///  2. **le diste un corazón** (`heartsGivenProvider`). Es interés tuyo, ya
///     declarado y ya guardado. Enseñártelo no rompe el anonimato del corazón:
///     lo ve quien lo dio, que es quien ya lo sabía;
///  3. **está cerca y lleva tu mismo mood** (`nearbyProvider`). Las dos cosas a
///     la vez, que es la promesa de la app;
///  4. **has coincidido cerca** (`nearbyProvider`).
///
/// Se mezclan por cupos ([_kCupos]) en vez de vaciar la primera fuente antes de
/// pasar a la siguiente.
///
/// **Quién NO sale**: tú, a quien ya sigues o ya has pedido seguir, a quien has
/// descartado con la X ([descartesSugerenciasProvider]), a quien tiene una
/// solicitud tuya pendiente en la sección de arriba (saldría dos veces en la
/// misma pantalla), a quien has bloqueado y a quien te ha bloqueado. Lo del
/// bloqueo se mira en las dos direcciones y en el cliente porque el servidor
/// aquí no deniega nada: el `follows` sí lo rechazaría (`notBlocked`), pero
/// entonces el botón fallaría después de haberte ofrecido a alguien.
///
/// **Lo que cuesta.** Cero consultas nuevas: los cinco streams de los que sale
/// ya están abiertos para Home y para Cerca. Lo único que se pide son las
/// fichas de quien acaba en la lista, y sólo de quien no venga ya resuelto por
/// `nearbyProvider` (que trae nombre, foto y mood dentro). De una en una con
/// `fichasDe` y NUNCA con un `whereIn`: `allow get` de `users` es `signedIn()` a
/// secas, mientras que `allow list` exige `tieneMood(uid())`, así que un
/// `whereIn` dejaría la pantalla vacía y sin explicación el día que se te
/// caducara el mood. Tope duro: [_kTopeSugerencias] lecturas.
/// Las fichas que ya se han pedido en esta visita, para no volver a pedirlas.
///
/// No es una optimización de céntimos: es la mitad del arreglo del parpadeo.
/// [sugerenciasProvider] se recalcula cada vez que cambia cualquiera de sus
/// cinco fuentes —y seguir a alguien cambia una—, y sin esto cada recálculo
/// volvía a pedir a la red las fichas de quien no viene resuelto por Cerca. Un
/// recálculo que espera a la red deja al proveedor en `AsyncLoading` durante
/// cientos de milisegundos; uno que sale de memoria se resuelve en la misma
/// microtarea, antes de que se pinte un solo fotograma.
///
/// Vive en un `Provider.autoDispose`, no en una variable de fichero: así se
/// vacía al salir de la pantalla y no se queda con las fichas de la sesión
/// anterior si se cambia de cuenta.
final _fichasVistasProvider = Provider.autoDispose<Map<String, AppUser>>((ref) {
  final cache = <String, AppUser>{};
  ref.onDispose(cache.clear);
  return cache;
});

final sugerenciasProvider = FutureProvider.autoDispose<List<Sugerencia>>((ref) async {
  final me = ref.watch(meProvider).value;
  if (me == null) return const <Sugerencia>[];

  final siguiendo = ref.watch(siguiendoProvider).value ?? const <String, EstadoSeguimiento>{};
  final seguidores = ref.watch(seguidoresProvider).value ?? const <String>{};
  final corazones = ref.watch(heartsGivenProvider).value ?? const <String>{};
  final cerca = ref.watch(nearbyProvider).value ?? const <NearbyUser>[];
  final descartes = ref.watch(descartesSugerenciasProvider).value ?? const <String, int>{};
  final pendientes = {
    for (final s in ref.watch(solicitudesSeguimientoProvider).value ?? const <Seguimiento>[]) s.from,
  };

  bool vetado(String u) =>
      u.isEmpty ||
      u == me.uid ||
      siguiendo.containsKey(u) ||
      pendientes.contains(u) ||
      descartes.containsKey(u) ||
      me.blocked.contains(u);

  // Candidatos por motivo, con el primero que los reclama quedándoselos.
  final motivo = <String, MotivoSugerencia>{};
  void proponer(String u, MotivoSugerencia m) {
    if (vetado(u) || motivo.containsKey(u)) return;
    motivo[u] = m;
  }

  for (final u in seguidores) {
    proponer(u, MotivoSugerencia.teSigue);
  }
  for (final u in corazones) {
    proponer(u, MotivoSugerencia.corazon);
  }
  // Los de cerca, de más cerca a más lejos: `nearbyProvider` ya viene ordenado
  // por distancia, así que basta con no revolverlo.
  final miMood = me.activeMood;
  final porUid = <String, NearbyUser>{for (final p in cerca) p.uid: p};
  for (final p in cerca) {
    if (miMood != null && p.mood == miMood) proponer(p.uid, MotivoSugerencia.mismoMoodCerca);
  }
  for (final p in cerca) {
    proponer(p.uid, MotivoSugerencia.cerca);
  }

  // Cupos: se recorre por prioridad y cada motivo aporta como mucho los suyos.
  final elegidos = <String>[];
  for (final m in MotivoSugerencia.values) {
    var cupo = _kCupos[m] ?? 0;
    for (final e in motivo.entries) {
      if (elegidos.length >= _kTopeSugerencias) break;
      if (cupo <= 0) break;
      if (e.value != m) continue;
      elegidos.add(e.key);
      cupo -= 1;
    }
    if (elegidos.length >= _kTopeSugerencias) break;
  }

  // Las fichas: sólo de quien NO venga ya resuelto por Cerca y no se haya
  // pedido ya en esta visita (ver `_fichasVistasProvider`).
  final fichas = ref.watch(_fichasVistasProvider);
  final faltan = [
    for (final u in elegidos)
      if (!porUid.containsKey(u) && !fichas.containsKey(u)) u,
  ];
  if (faltan.isNotEmpty) fichas.addAll(await ref.watch(repoProvider).fichasDe(faltan));

  final out = <Sugerencia>[];
  for (final u in elegidos) {
    final p = porUid[u];
    if (p != null) {
      // `watchNearby` ya descarta el bloqueo en las dos direcciones, así que
      // quien llega por aquí viene limpio.
      out.add(Sugerencia(
        uid: u,
        nombre: p.name,
        photoUrl: p.photoUrl,
        mood: p.mood,
        motivo: motivo[u]!,
      ));
      continue;
    }
    final f = fichas[u];
    // Sin ficha no hay fila: es una cuenta borrada cuyo `follows` o cuyo
    // `hearts` aún cuelga. Enseñar un uid crudo no ayuda a nadie.
    if (f == null) continue;
    // Y si esa persona te tiene bloqueado, fuera: seguirla lo denegarían las
    // reglas (`notBlocked`), y ofrecer un botón que va a fallar es peor que no
    // ofrecer nada.
    if (f.blocked.contains(me.uid)) continue;
    out.add(Sugerencia(
      uid: u,
      nombre: f.name,
      photoUrl: f.photoUrl,
      mood: f.activeMood,
      motivo: motivo[u]!,
    ));
  }
  return out;
});

/// Una sugerencia en su fila: foto, nombre, por qué sale, "Seguir" y la X.
class _FilaSugerencia extends ConsumerWidget {
  const _FilaSugerencia({
    super.key,
    required this.sugerencia,
    required this.onDescartada,
    required this.onFallo,
  });

  final Sugerencia sugerencia;

  /// La X: la fila se va de la lista EN EL ACTO. Antes esto lo hacía solo el
  /// stream de descartes, que da la vuelta al servidor; ahora la pantalla se
  /// guarda su propia lista y hay que decírselo.
  final void Function(String uid) onDescartada;

  /// Y si la escritura falla, vuelve a su sitio: dejarla desaparecida sería
  /// mentir sobre algo que no ha pasado.
  final void Function(String uid) onFallo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.t;
    final s = sugerencia;
    final motivo = switch (s.motivo) {
      MotivoSugerencia.teSigue => t.discoverReasonFollowsYou,
      MotivoSugerencia.corazon => t.discoverReasonHeart,
      MotivoSugerencia.mismoMoodCerca => t.discoverReasonSameMoodNearby,
      MotivoSugerencia.cerca => t.discoverReasonNearby,
    };

    return _FilaPersona(
      uid: s.uid,
      nombre: s.nombre,
      photoUrl: s.photoUrl,
      mood: s.mood,
      linea: motivo,
      acciones: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // El botón de seguir de la app, tal cual. Ni se reimplementa ni se
          // copia: es el que sabe distinguir "Seguir" de "Solicitado", el que
          // pide permiso a un perfil privado y el que avisa si falla.
          BotonSeguir(uid: s.uid, expandido: false, compacto: true),
          const SizedBox(width: T.s1),
          Semantics(
            button: true,
            label: t.discoverDismiss,
            excludeSemantics: true,
            child: GestureDetector(
              onTap: () async {
                // Todo lo que sale de `ref` se coge AHORA: en cuanto la fila
                // sale de la lista este widget queda descartado, y leer un
                // proveedor desde un `ref` descartado lanza.
                final repo = ref.read(repoProvider);
                final actuales = ref.read(descartesSugerenciasProvider).value;
                onDescartada(s.uid);
                try {
                  await descartarSugerencia(
                    repo,
                    s.uid,
                    // El mapa que ya está en memoria, para poder podar sin una
                    // lectura de más (ver `descartarSugerencia`).
                    actuales: actuales,
                  );
                } catch (_) {
                  onFallo(s.uid);
                  if (context.mounted) showToast(context, t.discoverDismissError);
                }
              },
              behavior: HitTestBehavior.opaque,
              child: const SizedBox(
                width: 34,
                height: 34,
                child: Icon(Icons.close, size: 18, color: T.gray500),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Los descartes ──────────────────────────────────────────────────────────
//
// DÓNDE Y POR QUÉ AHÍ. `users/{uid}/private/sugerencias`, un solo documento con
// un mapa `descartados: {uid: cuándo}`. Es el mismo cajón donde ya viven el
// teléfono del alta y las preferencias de avisos, y las reglas YA lo cierran a
// su dueño (`match /users/{u}/private/{doc} { allow read, write: if isSelf(u) }`
// en firebase/firestore.rules). Es decir: **no hace falta tocar las reglas ni
// el modelo**, que era la parte que había que avisar si hiciera falta.
//
// Un documento y no una subcolección de uno por descarte: son una lista corta
// de identificadores que se leen SIEMPRE enteros y a la vez, así que una
// subcolección sería una consulta más y un índice más para nada. Y con el mapa,
// leerlos cuesta una sola lectura, que además se mantiene sola al vivir en un
// `snapshots()`.
//
// El valor es la fecha en milisegundos, no un `true`: es lo que permite podar.

/// Tope de descartes que se guardan. Pasado eso se tiran los más viejos: un
/// mapa que sólo crece acaba siendo un documento de 1 MB (el tope duro de
/// Firestore) y entonces deja de poderse escribir NINGUNO.
const _kTopeDescartes = 300;

/// Cuántos se conservan al podar.
const _kDescartesTrasPodar = 200;

/// A quién has descartado con la X, y cuándo (milisegundos).
///
/// Vive en un `snapshots()` y no en un `get` para que la fila desaparezca sola
/// al pulsar la X: escribir el descarte ya repinta la lista, sin que la pantalla
/// tenga que llevar su propia contabilidad en memoria.
final descartesSugerenciasProvider = StreamProvider.autoDispose<Map<String, int>>((ref) {
  final repo = ref.watch(repoProvider);
  final u = repo.uid;
  if (u == null) return Stream.value(const <String, int>{});
  return repo.db.doc('users/$u/private/sugerencias').snapshots().map((d) {
    final m = d.data()?['descartados'];
    if (m is! Map) return const <String, int>{};
    return {
      for (final e in m.entries)
        if (e.value is num) '${e.key}': (e.value as num).toInt(),
    };
  }).handleError((Object e) {
    debugPrint('no se pudieron leer los descartes de sugerencias: $e');
  });
});

/// Apunta que no quieres que te vuelvan a sugerir a esa persona.
///
/// [actuales] es el mapa que ya tiene la pantalla (viene de
/// [descartesSugerenciasProvider], que está escuchando): sirve para podar sin
/// una lectura de más. Si no se pasa, se escribe fusionando y no se poda.
Future<void> descartarSugerencia(Repo repo, String otro, {Map<String, int>? actuales}) async {
  final u = repo.uid;
  if (u == null || otro.isEmpty || otro == u) return;
  final ref = repo.db.doc('users/$u/private/sugerencias');
  final ahora = DateTime.now().millisecondsSinceEpoch;
  if (actuales == null || actuales.length < _kTopeDescartes) {
    // Fusionar un mapa AÑADE la clave y deja las demás donde estaban; no es un
    // reemplazo. Es lo que permite que un descarte cueste una sola escritura.
    await ref.set({
      'descartados': {otro: ahora},
    }, SetOptions(merge: true));
    return;
  }
  // Poda: se queda con los más recientes y se reescribe el campo entero.
  final vivos = actuales.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  final poda = {
    for (final e in vivos.take(_kDescartesTrasPodar - 1)) e.key: e.value,
    otro: ahora,
  };
  await ref.set({'descartados': poda});
}


import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../core/arroba.dart';
import '../core/i18n.dart';
import '../core/menores.dart';
import '../core/lejos.dart';
import '../core/color_perfil.dart';
import '../core/emoji_builder.dart' show EmojiMoodOTexto;
import '../core/models.dart';
import '../core/perfil_piezas.dart';
import '../core/mood.dart';
import '../core/radar.dart';
import '../core/tokens.dart';
import '../data/fotos.dart';
import '../core/widgets.dart';
import '../state.dart';
import 'chat.dart';
// El chip del mood compuesto por piezas vive en el creador de moods: la lista
// lo PINTA, no lo reimplementa.
import 'crear_mood.dart' show ChipMoodPropio;
// El aro de color del mapa sale sólo para quien tiene historia viva: la lista
// es la misma que alimenta la tira de la Home, no una consulta nueva.
import 'home_historias.dart' show historiasCercaProvider, historiasVistasProvider;
// La hoja de moods es UNA en toda la app y vive en `home.dart`. Aquí sólo se
// abre: Cerca no tiene una suya (ver `showMoodPickerSheet`, al final).
import '../core/uso_moods.dart';
import 'home.dart' show showEstadosSheet, aplicaEstado, guardaMoodPropio;
import 'historia.dart';
import 'onboarding.dart';
// De `profile.dart` se reutiliza lo que lee las fotos (`FotosDe`,
// `destacadasDe`, `deHoyDe`) y el resto del perfil ajeno. Lo que NO se reutiliza
// son sus dos bloques de fotos: los del perfil propio abren el visor de galería
// (elegir principal, destacar, borrar), y en la ficha de otra persona lo que hay
// que abrir es el visor de historias de `historia.dart`.
import 'profile.dart';
// Los tres contadores de la cabecera (seguidores, seguidos y "me gusta") y la
// ficha completa de alguien, de donde sale SU color de perfil. Es la MISMA
// tarjeta que en el perfil propio, con `de:` puesto: dos implementaciones de la
// misma estetica es exactamente como se llego a que las pantallas no se
// pareciesen entre si.
import 'seguidores.dart' show ContadoresPerfil, fichaDeProvider;

/// S20 / S21 · Cerca (Lista y Radar)
class NearbyScreen extends ConsumerStatefulWidget {
  const NearbyScreen({super.key});

  @override
  ConsumerState<NearbyScreen> createState() => _NearbyScreenState();
}

/// Las dos caras de Cerca, en el orden en que se ven. La **lista va primera**,
/// y es además con la que se entra: las dos cosas son la misma decisión, porque
/// poner la lista la primera y arrancar en el mapa dejaría el selector
/// señalando la segunda casilla nada más abrir la pantalla.
///
/// Lo pidió el dueño (28-ago-2026): «que sea lista, que vaya primero que el
/// mapa y sea la predeterminada». Antes entraba por el radar.
///
/// Es un enum y no el `0`/`1` de antes a propósito: el índice se leía en tres
/// sitios —el selector, el estado vacío y qué pestaña pintar— y allí `_tab == 0`
/// quería decir "la lista". Invertir el orden con números obliga a acordarse de
/// los tres a la vez; con nombres, el que se olvide no compila. Y por eso el
/// orden se cambia AQUÍ y en ningún otro sitio: la posición en el selector sale
/// de `_cara.index`, así que no hay ningún número suelto que se quede atrás.
/// Tampoco hay preferencia guardada de qué pestaña tocaba —el estado vive y
/// muere con la pantalla—, así que a nadie le puede quedar el mapa pegado de
/// una sesión anterior.
enum _CaraCerca { lista, radar }

class _NearbyScreenState extends ConsumerState<NearbyScreen> {
  _CaraCerca _cara = _CaraCerca.lista;

  bool _bleArrancado = false;

  /// El Bluetooth arranca **después** de resolver la ubicación, nunca a la vez:
  /// Android solo admite una petición de permisos en vuelo, y pedir las dos
  /// juntas tira la app.
  void _arrancarBleSiProcede(LocState loc) {
    if (_bleArrancado) return;
    if (loc != LocState.granted && loc != LocState.demo) return;
    _bleArrancado = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(bleProvider.notifier).start());
  }

  @override
  void dispose() {
    if (_bleArrancado) ref.read(bleProvider.notifier).stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider).value;
    final loc = ref.watch(locationProvider);
    final received = ref.watch(receivedCountProvider);

    // Sin ubicación no ves a nadie: el priming es la pantalla.
    final needsLocation = me?.lat == null || !(me?.shareLocation ?? true);
    if (needsLocation && loc != LocState.granted && loc != LocState.demo) {
      return SafeArea(child: Column(children: const [Expanded(child: LocationPrimingScreen())]));
    }

    _arrancarBleSiProcede(loc);

    // El guion de la demo (la solicitud de Alex, el chat de Laura) el servidor
    // sólo lo siembra si ya tienes mood. Quien entró aquí sin mood se quedaba
    // sin él para el resto de la sesión, así que al entrar con mood se
    // reintenta una vez. Sin mood ni ubicación no hay nada que sembrar.
    if (me?.activeMood != null && (loc == LocState.granted || loc == LocState.demo)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(locationProvider.notifier).ensureDemoSeeded());
    }

    // Lista ya pasada por el filtro. La cruda (`nearbyProvider`) se queda para
    // la hoja de filtrar, que necesita contar sobre el total.
    final people = ref.watch(nearbyFilteredProvider);
    final filter = ref.watch(filterProvider);

    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MHeader(
            title: context.t.nearbyTitle,
            actions: [
              HeartCounter(received),
              const SizedBox(width: 2),
              _FilterButton(count: filter.activeCount, onTap: () => showFilterSheet(context, ref)),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
            child: Segmented(
              options: [context.t.nearbyTabList, context.t.nearbyTabMap],
              index: _cara.index,
              onChanged: (i) => setState(() => _cara = _CaraCerca.values[i]),
            ),
          ),
          // Sin mood el recuento sobra: diría "Nadie a menos de 500 m", que es
          // exactamente la frase que hacía parecer que la app se contradice.
          // Lo que hay que contar ahí lo cuenta el estado vacío.
          if (me?.activeMood != null)
            Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
            child: Text(
              people == null
                  ? context.t.nearbySearching
                  : context.t.nearbyCount(people.length, filter.maxMeters.round()) +
                        (people.any((p) => p.viaBle)
                            ? context.t.nearbyViaBleSuffix(people.where((p) => p.viaBle).length)
                            : ''),
              style: T.caption,
            ),
          ),
          // Quitar los filtros de golpe. Sólo aparece si hay alguno puesto:
          // si no, sería un botón que no hace nada ocupando sitio.
          if (filter.activeCount > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      context.t.filterActiveCount(filter.activeCount),
                      style: T.caption.copyWith(color: T.pinkOn, fontWeight: FontWeight.w600),
                    ),
                  ),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => ref.read(filterProvider.notifier).reset(),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                      child: Text(
                        context.t.filterClear,
                        style: T.caption.copyWith(fontSize: 13, fontWeight: FontWeight.w600, color: T.pinkOn),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (loc == LocState.demo)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                context.t.nearbyDemoLocation,
                style: T.caption.copyWith(fontSize: 11, color: T.gray400),
              ),
            ),
          Expanded(
            child: people == null
                // Mientras se resuelve la lista, esqueletos SÓLO en la Lista.
                // El mapa se sigue pintando (con lo que hay, que puede ser
                // nada): cambiarlo por seis filas grises durante los segundos
                // que tarda `edadDelToken` era peor que el vacío que se
                // arregló — la pantalla que se abre por defecto desaparecía.
                ? (_cara == _CaraCerca.lista
                    ? ListView(
                        padding: T.screenPad,
                        children: List.generate(6, (_) => const RowSkeleton()),
                      )
                    : const _MapaTab(people: []))
                // El RADAR se pinta siempre, aunque no haya nadie: quien lo
                // tiene delante quiere ver el mapa, y un icono de luna en su
                // lugar se lee como que la pantalla está rota. Los estados
                // vacíos se quedan para la Lista, que es donde tienen sentido
                // —y que desde el 28-ago-2026 es además la pestaña con la que
                // se entra, así que es la que tiene que saber explicarse.
                : (people.isEmpty && _cara == _CaraCerca.lista)
                    // Si la lista está vacía teniendo filtros puestos, el
                    // problema casi nunca es que no haya nadie: es el filtro.
                    // Decir "no hay nadie cerca" ahí sería mentir.
                    // Sin mood la lista está vacía porque la regla lo manda, no
                    // porque no haya nadie: se dice y se ofrece la salida, como
                    // ya hace Home. Va ANTES que el vacío por filtros: con mood
                    // sin elegir, los filtros no pintan nada.
                    ? me?.activeMood == null
                        ? EmptyState(
                            icon: Icons.lock_outline,
                            title: context.t.nearbyNoMoodTitle,
                            body: context.t.homeLockedBody,
                            cta: context.t.nearbyNoMoodCta,
                            ghost: false,
                            onCta: () => showMoodPickerSheet(context, ref),
                          )
                        : filter.activeCount > 0
                        ? EmptyState(
                            icon: Icons.tune,
                            title: context.t.nearbyEmptyFilteredTitle,
                            body: context.t.nearbyEmptyFilteredBody,
                            cta: context.t.filterClear,
                            onCta: () => ref.read(filterProvider.notifier).reset(),
                          )
                        : EmptyState(
                            icon: Icons.nightlight_outlined,
                            title: context.t.nearbyEmptyTitle,
                            body: context.t.nearbyEmptyBody,
                            cta: context.t.nearbyEmptyCta,
                            onCta: () => showToast(context, context.t.toastLinkCopied),
                          )
                    : _cara == _CaraCerca.lista
                        ? _ListTab(people: people)
                        : _MapaTab(people: people),
          ),
        ],
      ),
    );
  }
}

/// Botón de filtrar del header. Igual que `IconAction`, pero con el número de
/// filtros puestos en vez del puntito: saber que hay filtros no basta, hay que
/// ver cuántos para entender por qué falta gente en la lista.
class _FilterButton extends StatelessWidget {
  const _FilterButton({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: count == 0 ? context.t.filterTitle : context.t.filterA11yWithCount(count),
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          width: T.touchMin,
          height: T.touchMin,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(Icons.tune, size: 22, color: count > 0 ? T.pink : T.ink),
              if (count > 0)
                Positioned(
                  right: 2,
                  top: 6,
                  child: Container(
                    width: 16,
                    height: 16,
                    decoration: const BoxDecoration(color: T.pink, shape: BoxShape.circle),
                    alignment: Alignment.center,
                    child: Text(
                      '$count',
                      style: T.tabular(T.overline).copyWith(fontSize: 10, color: T.white, height: 1),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ListTab extends ConsumerWidget {
  const _ListTab({required this.people});

  final List<NearbyUser> people;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return RefreshIndicator(
      color: T.pink,
      onRefresh: () {
        ref.read(repoProvider).refrescarCerca();
        return ref.read(locationProvider.notifier).request();
      },
      child: ListView.builder(
        // **Vuelve donde estaba.** Sin clave, al volver de una historia (o de
        // una ficha, o de cambiar a mapa y atrás) la lista se reconstruía desde
        // cero y aparecías arriba del todo: con 22 personas eso es perder el
        // sitio cada vez. `PageStorageKey` es lo que hace que Flutter guarde y
        // devuelva el desplazamiento.
        key: const PageStorageKey('cerca-lista'),
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        itemCount: people.length,
        itemBuilder: (_, i) => PersonRow(person: people[i], lista: people),
      ),
    );
  }
}

/// S21 · **Mapa**.
///
/// Un mapa de verdad (OpenStreetMap, ver `core/radar.dart`) por el que se puede
/// pasear toda la ciudad, con la gente encima. Sustituye al plano esquemático
/// de antes —manzanas inventadas, anillos y cuñas— y a la vista "Alrededor":
/// eran dos dibujos del mismo sitio con dos reglas distintas y había que
/// acordarse de cuál se estaba mirando.
///
/// Las dos reglas siguen ahí, pero ahora conviven a la vista: dentro del
/// círculo rosa de 500 m hay personas con foto que se abren, fuera hay puntos
/// del color de su mood que no se abren. Eso, además de ser una pantalla
/// menos, explica la regla sin tener que leerla.
///
/// Aquí NO se repite el recuento: ya está arriba, encima de las dos pestañas.
class _MapaTab extends ConsumerStatefulWidget {
  const _MapaTab({required this.people});

  final List<NearbyUser> people;

  @override
  ConsumerState<_MapaTab> createState() => _MapaTabState();
}

class _MapaTabState extends ConsumerState<_MapaTab> {
  /// El ambiente que hay pintado ahora mismo. Se guarda en la pantalla y no en
  /// un provider porque depende de la **ventana** que se esté mirando, y esa
  /// cambia con cada arrastre: no hay una consulta fija que memorizar.
  ///
  /// Se conserva mientras llega la siguiente: si se vaciara en cada petición,
  /// arrastrar el mapa haría parpadear a toda la gente de fuera.
  List<MoodPunto> _puntos = const [];

  /// Contador de peticiones. Una respuesta que llega tarde, después de que el
  /// mapa ya se haya movido a otro sitio, pintaría el ambiente del barrio
  /// anterior: se descarta comparando con la última pedida.
  int _peticion = 0;

  @override
  void initState() {
    super.initState();
    // La primera carga no espera a que nadie mueva el mapa.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final me = ref.read(meProvider).value;
      if (me?.lat == null || me?.lng == null) return;
      _pedirAmbiente(LatLng(me!.lat!, me.lng!), kRadioLejos);
    });
  }

  Future<void> _pedirAmbiente(LatLng centro, double radio) async {
    final me = ref.read(meProvider).value;
    // La misma reciprocidad que en Cerca, comprobada además en el servidor:
    // sin mood del día o sin compartir ubicación no se ve a nadie, tampoco de
    // lejos. Aquí se corta antes para no gastar una llamada.
    if (me == null || me.activeMood == null) return;
    if (!me.shareLocation || me.lat == null || me.lng == null) return;

    final mio = ++_peticion;
    try {
      final ps = await ref.read(repoProvider).moodsMapa(
            me.lat!,
            me.lng!,
            vLat: centro.latitude,
            vLng: centro.longitude,
            vRadio: radio,
          );
      if (!mounted || mio != _peticion) return;
      setState(() => _puntos = ps);
    } catch (_) {
      // Un mapa al que le falta el ambiente sigue siendo un mapa: se queda con
      // lo último que tenía y no se enseña un error encima de la cartografía.
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final me = ref.watch(meProvider).value;
    final lat = me?.lat, lng = me?.lng;

    // Quién tiene historia viva: el aro de color del mapa sale sólo para ellos.
    final conHistoria = {
      for (final f in deHoyDe(ref.watch(historiasCercaProvider).value ?? const <Foto>[])) f.userId,
    };

    // Sin ubicación no hay dónde centrar el mapa. No debería pasar (la
    // pantalla entera pide la ubicación antes), pero un mapa centrado en el
    // golfo de Guinea es peor que un aviso.
    if (lat == null || lng == null) {
      return Center(
        child: Padding(
          padding: T.screenPad,
          child: Text(t.nearbySearching, style: T.caption, textAlign: TextAlign.center),
        ),
      );
    }

    // El mapa ocupa la pantalla entera: es lo que se ha venido a ver, y
    // partirlo en un recuadro con textos debajo lo dejaba en una viñeta. La
    // leyenda y la nota de por qué hay gente que no se puede tocar no se
    // pierden: viven en el botón de información, arriba a la izquierda.
    return Stack(
      children: [
        Positioned.fill(
          child: MapaMoodis(
            centro: LatLng(lat, lng),
            // Tu propio perfil, para que en el mapa salgas con tu foto y tu
            // emoji como todo el mundo. El mapa no lee providers (es un
            // `StatefulWidget` a secas) y aquí ya tenemos `me` a mano: es de
            // donde salen `lat` y `lng` dos líneas más arriba.
            yo: me,
            people: widget.people,
            puntos: _puntos,
            conHistoria: conHistoria,
            onPersona: (p) => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => PersonDetailScreen(person: p))),
            // Tocar un punto de fuera no abre nada y no enseña ni un dato:
            // saca su propio popover con el mood. Ver `core/radar.dart`.
            onVista: _pedirAmbiente,
          ),
        ),
        Positioned(
          left: T.s4,
          top: T.s4,
          child: GestureDetector(
            onTap: () => showMSheet<void>(context, (c) {
              return Padding(
                padding: T.screenPad,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const LeyendaMapa(),
                    const SizedBox(height: T.s4),
                    Text(
                      '${t.radarFarNote}\n\n${t.mapCoarseNote}',
                      style: T.body.copyWith(fontSize: 14, color: T.gray700, height: 20 / 14),
                    ),
                    const SizedBox(height: T.s5),
                  ],
                ),
              );
            }),
            // El disco blanco de 40 px con la (i) se comia la esquina del mapa
            // y parecia el protagonista de la pantalla. Lo que encoge es lo que
            // se VE (26 px, translucido y sin sombra); el area de toque sigue
            // siendo de 40 px gracias al Padding + HitTestBehavior.opaque, que
            // es el minimo accesible.
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.all(7),
              child: Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: T.white.withValues(alpha: 0.45),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.info_outline, size: 15, color: T.gray500.withValues(alpha: 0.85)),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Fila de persona (72 px) con las dos acciones: mensaje y corazón.
class PersonRow extends ConsumerWidget {
  const PersonRow({super.key, required this.person, this.lista = const []});

  final NearbyUser person;

  /// El resto de la lista, en el orden en que se pinta. Sirve para la cola del
  /// visor de historias: al acabarse las de esta persona sigue por la
  /// siguiente de la lista en vez de cerrarse.
  final List<NearbyUser> lista;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = person;

    // El aro de color significa "tiene historia que ver", igual que en la Home
    // y en el mapa. Un aro en todo el mundo no distinguía nada.
    //
    // De un perfil privado al que no sigues NO llegan historias: `uidsCercaProvider`
    // ya le deja fuera de la consulta. Sigue saliendo en la fila —su nombre, su
    // foto y su mood son públicos a propósito— pero **sin aro**, que es lo
    // honesto: no hay nada que este toque pueda abrir. Se comprueba además aquí
    // porque el aro es una promesa, y una promesa se mira dos veces.
    final puedoVerSuContenido = ref.watch(puedoVerContenidoDeProvider(p.uid));
    final historiasHoy = deHoyDe(ref.watch(historiasCercaProvider).value ?? const <Foto>[]);
    final suyas = historiasHoy.where((f) => f.userId == p.uid).toList();
    final conHistoria = puedoVerSuContenido && suyas.isNotEmpty;
    // El aro se apaga a gris cuando ya no queda nada por ver. TODAS, no alguna:
    // con dos y una vista sigue a color, porque el aro habla de lo que te falta.
    final vistas = ref.watch(historiasVistasProvider).value ?? const <String>{};
    final todasVistas = suyas.isNotEmpty && suyas.every((f) => vistas.contains(f.id));

    void openFicha() =>
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => PersonDetailScreen(person: p)));

    // Tocar un avatar CON aro abre su historia, no la ficha: es el gesto que
    // ya tiene aprendido cualquiera que use Instagram, y el aro es justo lo
    // que promete que hay algo que ver. El resto de la fila —nombre, mood,
    // hueco— sigue llevando a la ficha, así que el perfil no se pierde.
    // **Sólo la de esa persona.** Aquí se armaba una cola con TODA la lista y
    // el visor encadenaba: abrías la de alguien y acababas viendo las de otros
    // siete sin haberlo pedido. En el mapa nunca pasó porque la ficha usa
    // `abrirHistoriasDe`, que es una cola de uno; se usa la MISMA, no otra
    // versión. Al acabarse, el visor se cierra y se vuelve a la lista.
    void abrirHistoria() =>
        abrirHistoriasDe(context, p, historiasHoy.where((f) => f.userId == p.uid).toList(), 0);

    return SizedBox(
      height: T.hRow,
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: openFicha,
              // Mantener pulsado abre el mismo menú de los tres puntos que la
              // ficha, que es donde vive "denunciar este mood". En Cerca es
              // donde se ven los moods ajenos, así que tiene que haber salida
              // sin entrar en la ficha; y un gesto largo no se hace sin querer,
              // que es la condición de una denuncia.
              onLongPress: () => showBlockReportSheet(context, ref, p.uid, p.name, p.mood),
              child: Row(
                children: [
                  // Con historia, el aro y el toque salen de la MISMA llamada
                  // (`MAvatar.conHistoria`): no se puede pintar el aro aquí y
                  // olvidarse de que abra. Sin ella, ni aro ni gesto propio —
                  // tocarlo sigue yendo a la ficha con el resto de la fila.
                  if (conHistoria)
                    MAvatar.conHistoria(p.name, abrir: abrirHistoria, yaVistas: todasVistas, mood: p.mood, size: 48, photoUrl: urlFoto(p.photoUrl))
                  else
                    MAvatar(p.name, mood: p.mood, size: 48, photoUrl: urlFoto(p.photoUrl)),
                  const SizedBox(width: T.s3),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // Los nombres no se cortan: si uno es largo encoge de
                        // cuerpo hasta caber, pero se lee entero. Un "Maria
                        // Jose…" no es un nombre, es un fallo de maquetación.
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(p.name, style: T.heading, maxLines: 1, softWrap: false),
                        ),
                        const SizedBox(height: 4),
                        // En la fila SIEMPRE se ve el emoji del mood: el
                        // compuesto por piezas si esa persona se lo ha hecho
                        // (`moodPropio.comp`, que `ChipMoodPropio` ya sabe
                        // pintar y degrada solo al emoji de texto), y el chip
                        // del mood de siempre si usa uno de los de la app.
                        // Sin esto, quien se había compuesto su emoji salía
                        // aquí con el mood genérico y no se reconocía.
                        //
                        // El chip va dentro de un `FittedBox` y NO de un
                        // `ConstrainedBox`: la etiqueta del mood tiene que
                        // leerse entera. Con un ancho máximo, el `Flexible`
                        // interno del chip recortaba el texto y salía "Quiero
                        // conoce…", que no es ningún mood. El `FittedBox` le da
                        // ancho libre —así el chip se compone a su tamaño
                        // natural, sin puntos suspensivos— y luego encoge el
                        // conjunto hasta caber en la fila.
                        if (p.moodPropio != null)
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: ChipMoodPropio(
                              emoji: p.moodPropio!.emoji,
                              texto: p.moodPropio!.texto,
                              base: p.moodPropio!.base,
                              comp: p.moodPropio!.comp,
                              // **Sin borde, como los demás.** El borde de
                              // `ChipMoodPropio` sí marcaba algo real —que ese
                              // mood se lo ha inventado esa persona, y no es de
                              // los de la app— pero nadie lo pidió, no está
                              // explicado en ninguna parte y en una lista de
                              // ocho chips iguales se lee como una chapuza. Y
                              // la información no se pierde: el emoji compuesto
                              // ya se ve, que es lo que de verdad distingue un
                              // mood propio. El borde se queda donde significa
                              // algo: en "Mis moods", donde engorda a 2 para
                              // decir cuál llevas puesto.
                              conBorde: false,
                            ),
                          )
                        else if (p.mood != null)
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: MoodChipSmall(p.mood!),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          // La distancia por tramos ya NO se pinta aquí: con casi todo el
          // mundo en el mismo tramo la columna era un "a 50 m" repetido en
          // vertical que no distinguía a nadie. Sigue en la ficha (donde se
          // mira a una persona concreta) y en el visor de historias.
          // El Bluetooth sí se queda: eso no es una distancia, es por dónde
          // entra esa persona.
          if (p.viaBle) const Icon(Icons.bluetooth, size: 13, color: T.pink),
          const SizedBox(width: T.s2),
          // Las dos acciones (mensaje y corazón) las pinta `AccionesPersona`, que
          // es LA MISMA que sale en el popover del mapa: la regla de a quién se le
          // puede escribir vive en un solo sitio.
          AccionesPersona(person: p),
        ],
      ),
    );
  }
}


/// LAS ACCIONES DE UNA PERSONA (mensaje y corazón), en un solo sitio.
///
/// Estaban escritas a mano dentro de [PersonRow]. Salen de ahí porque el dueño
/// las pidió también en el mapa (28-ago-2026): «a los del mapa, aparte de
/// perfil, me han de salir los iconitos estos de enviar mensaje y todo esto que
/// sale en lista». Copiarlas al popover del mapa habría dejado DOS versiones de
/// la misma columna, y en este repo ya se sabe cómo acaba eso: el aro de
/// historia del mapa se pintaba en un sitio y se decidía el gesto en otro, y
/// acabó habiendo aros que no abrían nada (ver `_PinPersona.abrirHistoria`).
///
/// Aquí vive TODA la regla de a quién se le puede escribir y cómo, así que la
/// fila y el mapa no pueden separarse: si mañana cambia un estado, cambia en
/// los dos a la vez.
class AccionesPersona extends ConsumerWidget {
  const AccionesPersona({super.key, required this.person, this.onFicha});

  final NearbyUser person;

  /// Qué hacer cuando la única salida es su ficha (puerta cerrada: hay que
  /// seguirla, y eso se decide en el perfil). Por defecto se empuja la ficha;
  /// el mapa pasa la suya porque además tiene que cerrar el popover antes.
  final VoidCallback? onFicha;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = person;

    // Tres caminos posibles y la fila tiene que decir CUÁL toca de un vistazo,
    // igual que la ficha: si la sigo se le escribe directamente, si no hay que
    // mandarle la solicitud de mood, y si tiene el chat cerrado ni eso. Un
    // bocadillo de "solicitar" delante de alguien a quien ya sigues hace creer
    // que hay que pedirle permiso cuando la puerta está abierta.
    //
    // Si sólo recibe solicitudes de quien la sigue y yo no soy de esos, desde
    // la fila TAMPOCO se puede mandar. Se mira aquí y no sólo en la ficha
    // porque desde la lista se manda igual, con un toque.
    final via = ref.watch(viaContactoProvider(p.uid));
    // Y el candado, SÓLO cuando ya se sabe (ver `contactoSabido`). Antes,
    // mientras los seguimientos no habían llegado, la fila podía pintar la
    // puerta cerrada de alguien que sí acepta, y el toque contaba un motivo
    // que no era verdad.
    final cerradoParaMi = via == ViaContacto.cerrado && contactoSabido(ref, p.uid);
    final directo = via == ViaContacto.directo;

    // El camino DIRECTO ya no se resuelve aquí dentro: lo lleva
    // `_AccionDirectaFila`, que tiene estado propio. Aquí se abría el chat y
    // se navegaba con el `BuildContext` de la fila, y ese contexto se muere por
    // el camino: en cuanto la Function crea el chat, `p.hasChat` pasa a cierto,
    // la fila se repinta con el botón de "Hablar" y el `push` de después ya no
    // llegaba a ocurrir. Te quedabas en la lista y había que tocar otra vez.
    Future<void> send() => enviarSolicitudMood(context, ref, p.uid, p.name);

    void openFicha() => onFicha != null
        ? onFicha!()
        : Navigator.of(context).push(MaterialPageRoute(builder: (_) => PersonDetailScreen(person: p)));

    void openChat() {
      if (p.chatId == null) return;
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => ConversationScreen(chatId: p.chatId!, otherName: p.name, mood: p.mood)));
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Con conversación abierta, el MISMO avión que a quien sigo. Aquí
        // había una pastilla rosa de «Hablar», y era un segundo dibujo para
        // un estado que ya tenía el suyo: «tengo chat con ella» y «la sigo»
        // son la misma respuesta a la única pregunta que hace esta columna
        // —¿puedo hablarle?—, y las dos abren la conversación. Pintarlas
        // distinto obligaba a mirar dos veces para enterarse de lo mismo, y
        // es la mitad del «no entiendo los estados de enviar».
        //
        // La palabra no se pierde: el avión lleva «Enviar mensaje» de rótulo
        // y de tooltip, que es lo que pasa al pulsarlo.
        if (p.hasChat)
          _CircleAction(
            icon: Icons.send_outlined,
            bg: T.pinkSoft,
            fg: T.pink,
            onTap: openChat,
            semantics: context.t.commonSendMessage,
          )
        // A quien sigo se le escribe directamente, y eso es una espera (la
        // Function tiene que crear el chat): botón con estado propio, que se
        // ve cargando y que sabe entrar en la conversación aunque la fila se
        // haya repintado por debajo.
        else if (directo && !p.moodSent && !cerradoParaMi)
          _AccionDirectaFila(uid: p.uid, name: p.name, mood: p.mood)
        else
          // Solicitud de mood: es lo que abre el chat, y por eso lleva el
          // bocadillo — el icono que todo el mundo lee ya como "hablar".
          // Contorneado = sin enviar; relleno y en gris = ya enviada y
          // esperando respuesta, la misma pareja vacío/lleno que el corazón
          // de al lado. Cuando ya está mandada NO se queda muerta: sigue
          // pulsándose y cuenta en qué punto está y cómo retirarla.
          // Y a quien SIGO el bocadillo se le cambia por el avión de enviar:
          // ahí no se solicita nada, se escribe. La rama de `p.moodSent` no
          // se toca: esa solicitud ya existe y su hoja sólo sirve para
          // retirarla.
          //
          // EL CANDADO SE FUE, Y NO POR FEO.
          //
          // Aquí había un candado apagado para quien sólo recibe solicitudes
          // de quien la sigue: al tocarlo contaba el motivo y ahí se
          // acababa. En una columna donde los otros tres iconos HACEN algo,
          // ése era una fila muerta — decía «no puedes» sin decir qué hacer
          // para poder. Y sí había algo que hacer, y era evidente: la acción
          // que abre esa puerta es SEGUIRLA.
          //
          // Se reutiliza `BotonSeguir` en vez de dibujar un icono de seguir
          // aquí, y eso es lo importante: ese botón ya sabe los tres estados
          // (Seguir · Solicitado · Dejar de seguir) y ya sabe que con perfil
          // privado seguir NO es inmediato, sino una solicitud que la otra
          // persona tiene que aceptar. Un icono nuevo pintado a mano habría
          // prometido que tras seguirla se puede escribir ya, que con perfil
          // privado es mentira; y habría puesto los estados de seguir en un
          // segundo sitio, que es justo lo que el propio `BotonSeguir` avisa
          // de no hacer.
          //
          // Cuando la sigues de verdad, `via` pasa a `directo` y esta misma
          // fila se repinta con el avión: la puerta se abre sola. El motivo
          // largo sigue estando en su ficha, que es donde cabe.
          // ── «SEGUIR» NO VA EN LA LISTA ─────────────────────────────
          //
          // Aquí había un `BotonSeguir` para quien sólo acepta solicitudes de
          // quien la sigue. Lo retiró el dueño (21-ago-2026): "aquí en lista
          // no ha de salir seguir o no, no tiene sentido".
          //
          // Y la razón es de fondo, no de sitio: **Cerca es quién hay a tu
          // alrededor AHORA MISMO**, no un directorio de perfiles a los que
          // suscribirse. Seguir a alguien es una decisión sobre su PERFIL y
          // se toma entrando en él, no de pasada en una lista de gente que
          // está a 300 metros.
          //
          // Lo que queda en su hueco es el mismo bocadillo que el resto de
          // filas, apagado, y **lleva a su ficha** — que es donde vive
          // `BotonSeguir` con sus tres estados. No es el candado de antes,
          // que decía "no puedes" y ahí se acababa: éste dice que hoy no se
          // le puede escribir y te lleva al único sitio donde eso se cambia.
          if (cerradoParaMi)
            _CircleAction(
              icon: Icons.chat_bubble_outline,
              bg: T.gray100,
              fg: T.gray700,
              onTap: openFicha,
              semantics: context.t.nearbyA11yOpenProfileToFollow(p.name),
            )
          else
            // DOS ESTADOS, NO CUATRO.
            //
            // Aquí había cuatro dibujos distintos —avión, bocadillo hueco,
            // bocadillo relleno y candado— y el dueño lo resumió en «no
            // entiendo los estados de enviar, debería haber solo 2». Tenía
            // razón: sólo hay dos cosas que puedan pasar al pulsar.
            //
            //   · **puedes hablarle** → avión, y se abre la conversación;
            //   · **todavía no**      → bocadillo, y se lo pides.
            //
            // «Ya se lo pediste» NO es un tercer estado: es el segundo, ya
            // hecho. Así que es el MISMO bocadillo, apagado a gris, como un
            // botón ya pulsado. Un dibujo nuevo (el bocadillo relleno)
            // obligaba a aprenderse una pareja hueco/lleno para decir algo
            // que el color ya dice, y al lado hay otra pareja hueco/lleno
            // —el corazón— que significa una cosa distinta.
            //
            // La prueba de que está bien: mirando una fila se puede decir en
            // UNA palabra qué va a pasar —escribir, pedir, pedido— sin
            // ningún «salvo que».
            _CircleAction(
              icon: directo ? Icons.send_outlined : Icons.chat_bubble_outline,
              bg: p.moodSent ? T.gray100 : T.pinkSoft,
              fg: p.moodSent ? T.gray700 : T.pink,
              onTap: p.moodSent
                  ? () => showSolicitudSheet(context, ref, p.uid, p.name, p.mood)
                  : send,
              semantics: p.moodSent
                  ? context.t.nearbyA11yRequestSent(p.name)
                  : directo
                      ? context.t.commonSendMessage
                      : context.t.nearbyA11ySendRequest(p.name),
            ),
        const SizedBox(width: T.s2),
        // El corazón va SIEMPRE, haya chat o no: no pide nada ni abre nada,
        // sólo suma uno en el contador de esa persona (y se puede quitar).
        _CircleAction(
          icon: p.heartGiven ? Icons.favorite : Icons.favorite_border,
          bg: p.heartGiven ? T.pinkSoft : T.gray100,
          fg: p.heartGiven ? T.pink : T.gray700,
          onTap: () => toggleHeart(context, ref, p.uid, p.heartGiven),
          semantics: p.heartGiven ? context.t.nearbyA11yHeartRemove(p.name) : context.t.nearbyA11yHeartGive(p.name),
        ),
      ],
    );
  }
}

/// Elegir mood sin salir de Cerca (y desde el editor de historia).
///
/// **Es un alias de la hoja de moods de verdad**, `showEstadosSheet`. Ya no
/// monta una hoja propia.
///
/// Antes sí lo hacía: cinco pastillas y poco más. Eso dejaba DOS hojas de moods
/// distintas en la app —ésta y la de Home— y sólo la de Home ofrecía crearse el
/// mood propio, así que encontrar el constructor de emoji dependía de la puerta
/// por la que se hubiese entrado. Con dos hojas el problema volvía cada vez que
/// se tocaba una sola: ahora hay una.
///
/// Se conserva el nombre y la firma —`(context, ref)`, devuelve `void`— porque
/// la llaman `editor_historia.dart` y el vacío de Cerca; para ellas nada cambia
/// salvo que la hoja que sale es la completa (buscador sobre los 1000 estados,
/// filtros, "Mis moods" y "Crea tu mood").
Future<void> showMoodPickerSheet(BuildContext context, WidgetRef ref) async {
  Mood? activo() => ref.read(meProvider).value?.activeMood;
  final elegido = await showEstadosSheet(
    context,
    activo: ref.read(meProvider).value?.activeEstado,
    hint: context.t.homeSearchMoods,
    onCrear: (m) => guardaMoodPropio(context, ref, m, activo()),
    // El mismo orden que en Home: es la misma hoja. Se lee al abrir, así que
    // tampoco aquí se rebaraja con la hoja delante.
    uso: ref.read(usoMoodsProvider).value ?? const {},
  );
  if (elegido != null && context.mounted) {
    await aplicaEstado(context, ref, elegido, activo());
  }
}

/// Da o quita el corazón. El número lo lleva el servidor: aquí sólo se crea o
/// se borra el documento `hearts/{yo}_{el otro}`, que es idempotente.
Future<void> toggleHeart(BuildContext context, WidgetRef ref, String uid, bool given) async {
  final repo = ref.read(repoProvider);
  HapticFeedback.lightImpact();
  try {
    if (given) {
      await repo.removeHeart(uid);
      if (context.mounted) showToast(context, context.t.toastHeartRemoved);
    } else {
      await repo.giveHeart(uid);
      if (context.mounted) showToast(context, context.t.toastHeartSent);
    }
  } catch (_) {
    if (context.mounted) showToast(context, context.t.toastHeartError);
  }
}

/// Envía la solicitud de mood, con un mensaje corto y OPCIONAL.
///
/// Es el único camino de verdad para mandarla —lo usan la fila de Cerca
/// (acción rápida) y la ficha (el botón grande)—: así el mensaje se ofrece
/// siempre, sea cual sea la puerta por la que se manda. Se abre una hoja con
/// un campo de texto que puede dejarse en blanco: no es un requisito, es un
/// "si quieres, dile algo". Devuelve `true` si se llegó a enviar.
///
/// Con quien SIGUES no hay solicitud: se abre la conversación directa y ya (ver
/// `ViaContacto.directo`). Se resuelve aquí dentro, y no en cada botón, porque
/// esta es la puerta única y así ninguna pantalla puede colar la hoja del
/// mensaje donde no toca.
/// Si de esa persona ya se SABE por qué camino se le puede hablar.
///
/// `viaContactoProvider` siempre contesta algo: mientras los seguimientos no
/// han llegado supone lo abierto y devuelve `solicitud`, y cae en `cerrado` en
/// cuanto el interruptor de ella se conoce aunque la lista de seguidores no.
/// Para PINTAR un botón esa suposición está bien —es la decisión de "mientras
/// no se sabe, no pidas"—; para AFIRMAR "no puedes", no.
///
/// Un candado y un aviso son afirmaciones, y una afirmación hay que saberla.
/// Sin este filtro el primer fotograma de la pantalla —cuando todavía no hay
/// ni seguimientos ni seguidores— pinta la puerta cerrada delante de gente con
/// la que sí se puede hablar. Mientras no se sabe: ni candado, ni aviso.
///
/// Van dos versiones porque Riverpod no deja `watch` fuera de un `build`. La
/// de `watch` es la de las pantallas, y hace falta que sea `watch`: al
/// resolverse, `via` puede quedarse igual (de `cerrado` a `cerrado`) y
/// entonces nadie repintaría, así que el candado no llegaría nunca.
bool contactoSabido(WidgetRef ref, String uid) => _sabido(
      ref.watch(siguiendoProvider),
      ref.watch(seguidoresProvider),
      ref.watch(chatSoloSeguidoresProvider(uid)),
    );

/// La misma pregunta desde una acción (un `onTap`), donde sólo cabe `read`.
bool contactoSabidoYa(WidgetRef ref, String uid) => _sabido(
      ref.read(siguiendoProvider),
      ref.read(seguidoresProvider),
      ref.read(chatSoloSeguidoresProvider(uid)),
    );

bool _sabido(AsyncValue<Object?> a, AsyncValue<Object?> b, AsyncValue<Object?> c) =>
    a.hasValue && b.hasValue && c.hasValue;

/// LA CONVERSACIÓN EN LA QUE CAE UNA RESPUESTA, o `null` si no hay ninguna.
///
/// La usa la barra de respuesta del visor de historias, que era el único sitio
/// donde seguía viviendo el mundo de antes: buscaba un chat abierto y, si no lo
/// había, avisaba de que "hace falta un mood aceptado". Eso deja fuera los otros
/// dos caminos que hoy existen, y salta con gente a la que sí se puede escribir.
///
/// Cuatro respuestas, y la cuarta es callarse:
///
///  · hay conversación abierta ⇒ su id, y la respuesta entra ahí.
///  · no la hay pero LE SIGO (`ViaContacto.directo`) ⇒ se abre la directa aquí
///    mismo, igual que hace el avión de la fila de Cerca. No hay nada que
///    solicitar ni nada que esperar.
///  · se SABE que la puerta está cerrada ⇒ el aviso que dice la verdad
///    ("síguela y podrás escribirle"), no el del mood aceptado.
///  · todavía NO SE SABE (la lista de chats o los seguimientos sin llegar) ⇒
///    `null` y **sin decir nada**. Lo escrito se queda en el campo, así que no
///    se pierde: se vuelve a pulsar y ya.
Future<String?> chatParaResponder(BuildContext context, WidgetRef ref, String uid) async {
  final chats = ref.read(chatsProvider);
  if (!chats.hasValue) return null;
  final abierta = chats.value!.where((c) => c.otherUid == uid).firstOrNull;
  if (abierta != null) return abierta.id;
  if (!contactoSabidoYa(ref, uid)) return null;
  final via = ref.read(viaContactoProvider(uid));
  if (via == ViaContacto.directo) return abrirChatDirecto(context, ref, uid);
  showToast(context,
      via == ViaContacto.cerrado ? context.t.profileChatClosed : context.t.storyReplyNeedsMood);
  return null;
}

Future<bool> enviarSolicitudMood(BuildContext context, WidgetRef ref, String uid, String name) async {
  final t = context.t;
  // Última red antes de abrir la hoja: si esa persona sólo recibe solicitudes
  // de quien la sigue, se dice aquí y no se escribe el campo para nada. La
  // fila y la ficha ya pintan el candado, pero esta es la puerta única y por
  // eso el corte definitivo va aquí: escribir un mensaje para que el servidor
  // lo rechace después es el peor de los caminos. Mientras no se sabe se
  // supone que SÍ (ver `puedeEscribirAProvider`), así que esto no bloquea de
  // más.
  final via = ref.read(viaContactoProvider(uid));
  if (via == ViaContacto.cerrado && contactoSabidoYa(ref, uid)) {
    showToast(context, t.profileChatClosed);
    return false;
  }
  // A quien sigues se le escribe y ya: la conversación se abre sin que tenga
  // que aceptar nada, así que NO hay solicitud que redactar y la hoja del
  // mensaje sobra. Pedir que escribas una petición a alguien con quien ya
  // puedes hablar es ofrecer un camino que no existe, y el mensaje se perdería
  // por el camino. Va aquí, en la puerta única, para que valga desde la fila y
  // desde la ficha aunque una de las dos se olvide de mirarlo antes.
  if (via == ViaContacto.directo) {
    return await abrirChatDirecto(context, ref, uid) != null;
  }
  final ctrl = TextEditingController();
  final enviado = await showMSheet<bool>(context, (c) {
    return Padding(
      // El teclado no puede tapar el campo mientras se escribe.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom),
      child: Padding(
        padding: T.screenPad,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(t.requestMessageTitle(name), style: T.title.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(t.requestMessageBody, style: T.caption.copyWith(fontWeight: FontWeight.w400, height: 18 / 13)),
            const SizedBox(height: T.s4),
            MField(controller: ctrl, hint: t.requestMessageHint, maxLines: 3),
            const SizedBox(height: T.s5),
            PrimaryButton(t.personSendRequest, icon: Icons.arrow_forward, onTap: () => Navigator.of(c).pop(true)),
            const SizedBox(height: T.s2),
            GhostButton(t.commonCancel, onTap: () => Navigator.of(c).pop(false)),
          ],
        ),
      ),
    );
  });
  final mensaje = ctrl.text;
  ctrl.dispose();
  if (enviado != true) return false;

  final me = ref.read(meProvider).value;
  if (me == null) return false;
  HapticFeedback.mediumImpact();
  try {
    await ref.read(repoProvider).sendMood(uid, me, mensaje: mensaje);
    if (context.mounted) showToast(context, t.toastRequestSent);
    return true;
  } catch (_) {
    if (context.mounted) showToast(context, t.toastRequestError);
    return false;
  }
}

/// Estado de una solicitud de mood ya enviada.
///
/// Existe porque un botón que no responde es un botón roto: antes, al reenviar
/// se pintaba "Mood enviado" y se apagaba el `onTap`, y desde fuera eso es
/// exactamente "no funciona". Ahora se explica en qué punto está y se puede
/// deshacer. Retirar no avisa a la otra persona, igual que ignorar.
Future<void> showSolicitudSheet(BuildContext context, WidgetRef ref, String uid, String name, Mood? mood) async {
  await showMSheet(context, (c) {
    return Padding(
      padding: T.screenPad,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          MAvatar(name, mood: mood, size: 76, ringWidth: 3),
          const SizedBox(height: T.s4),
          Text(context.t.requestSheetTitle, textAlign: TextAlign.center, style: T.title),
          const SizedBox(height: T.s2),
          Text(
            context.t.requestSheetBody(name),
            textAlign: TextAlign.center,
            style: T.body.copyWith(fontSize: 15, color: T.gray500),
          ),
          const SizedBox(height: T.s6),
          GhostButton(context.t.requestWithdraw, onTap: () async {
            Navigator.of(c).pop();
            try {
              await ref.read(repoProvider).cancelMood(uid);
              if (context.mounted) showToast(context, context.t.toastRequestWithdrawn);
            } catch (_) {
              if (context.mounted) showToast(context, context.t.toastRequestWithdrawError);
            }
          }),
          const SizedBox(height: T.s3),
          Text(context.t.requestWithdrawNote(name), style: T.caption.copyWith(fontSize: 12, color: T.gray400)),
        ],
      ),
    );
  });
}

class _CircleAction extends StatelessWidget {
  const _CircleAction({
    required this.icon,
    required this.bg,
    required this.fg,
    this.onTap,
    this.semantics,
    this.loading = false,
  });

  final IconData icon;
  final Color bg, fg;
  final VoidCallback? onTap;
  final String? semantics;

  /// Mientras se espera al servidor, en el sitio del icono va la rueda. Un
  /// botón que no cambia mientras trabaja se lee como un botón que no hace
  /// nada, y se vuelve a tocar.
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final redondo = GestureDetector(
      onTap: onTap,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
        alignment: Alignment.center,
        child: loading
            ? SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2, color: fg),
              )
            : Icon(icon, size: 18, color: fg),
      ),
    );
    return Semantics(
      button: true,
      label: semantics,
      // **Qué significa cada icono, sin tocarlo.** En la misma columna de la
      // lista de Cerca conviven cuatro: avión (a quien sigo se le escribe
      // directo), bocadillo hueco (pedirle el mood), bocadillo sólido (ya se lo
      // pediste) y candado (sólo acepta de quien la sigue). Significan cosas
      // distintas de verdad —está explicado donde se eligen—, pero el único que
      // se enteraba era el lector de pantalla: quien mira veía tres dibujos sin
      // leyenda. La frase que ya se escribía para accesibilidad se enseña ahora
      // también al pasar el ratón por encima, que es como se usa esto en el
      // escritorio. Sin claves de idioma nuevas: es exactamente el mismo texto.
      child: semantics == null ? redondo : Tooltip(message: semantics!, child: redondo),
    );
  }
}

/// ENTRAR EN LA CONVERSACIÓN NO PUEDE DEPENDER DE UN CONTEXTO QUE SE MUERE.
///
/// Los dos botones de "escribirle a quien sigues" —el de la fila de Cerca y el
/// de la ficha— tenían el mismo defecto: se pedía el chat, se esperaba a la
/// Function y luego se navegaba con el `BuildContext` del propio botón. Pero en
/// esa espera el chat aparece en `chatsProvider`, la pantalla se repinta y el
/// botón **se sustituye a sí mismo** (la fila pasa a "Hablar"; la ficha, a la
/// rama `chat != null`). Con el contexto ya desmontado, el `context.mounted` de
/// después era falso y la navegación no ocurría: te quedabas donde estabas y
/// había que tocar otra vez.
///
/// La salida es la misma en los dos: capturar el NAVEGADOR antes de esperar.
/// `Navigator.of(context)` devuelve un objeto (el estado del navegador, que
/// vive en la raíz de la app), no un contexto: sigue en pie aunque este botón
/// desaparezca. El aviso de error también va por `nav.context`, que no se
/// desmonta, para que un fallo se vea sí o sí.
mixin _AbreDirecto<T extends StatefulWidget> on State<T> {
  bool abriendo = false;

  /// `reemplaza` = la ficha (se sale de ella y no se vuelve con "atrás").
  Future<void> abrirYEntrar(
    WidgetRef ref, {
    required String uid,
    required String name,
    required Mood? mood,
    required bool reemplaza,
  }) async {
    if (abriendo) return;
    setState(() => abriendo = true);
    final nav = Navigator.of(context);
    final id = await abrirChatDirecto(nav.context, ref, uid);
    if (mounted) setState(() => abriendo = false);
    if (id == null) {
      // El aviso NO va por el contexto de este botón: es justo el que puede
      // haberse desmontado mientras se esperaba, y entonces el fallo se
      // quedaría sin contar. `nav.context` es el del navegador, que sigue en
      // pie por definición (si él no estuviera, no habría a dónde navegar).
      // ignore: use_build_context_synchronously
      showToast(nav.context, nav.context.t.toastChatOpenError);
      return;
    }
    final ruta = MaterialPageRoute<void>(
      builder: (_) => ConversationScreen(chatId: id, otherName: name, mood: mood),
    );
    if (reemplaza) {
      nav.pushReplacement(ruta);
    } else {
      nav.push(ruta);
    }
  }
}

/// La acción de escribir de la FILA de Cerca cuando a esa persona la sigues.
class _AccionDirectaFila extends ConsumerStatefulWidget {
  const _AccionDirectaFila({required this.uid, required this.name, this.mood});

  final String uid, name;
  final Mood? mood;

  @override
  ConsumerState<_AccionDirectaFila> createState() => _AccionDirectaFilaState();
}

class _AccionDirectaFilaState extends ConsumerState<_AccionDirectaFila>
    with _AbreDirecto<_AccionDirectaFila> {
  @override
  Widget build(BuildContext context) {
    return _CircleAction(
      icon: Icons.send_outlined,
      bg: T.pinkSoft,
      fg: T.pink,
      loading: abriendo,
      onTap: abriendo
          ? null
          : () => abrirYEntrar(ref,
              uid: widget.uid, name: widget.name, mood: widget.mood, reemplaza: false),
      semantics: context.t.commonSendMessage,
    );
  }
}

/// S30 · Perfil de otra persona. Sin foto a pantalla completa, a propósito.
///
/// **Se ve con la misma estética que el perfil propio, y con las mismas
/// piezas**: `CabeceraPerfilColor` (bloque de color + cara + nombre + píldora
/// del mood) con `ContadoresPerfil` montado sobre su borde. No es una copia del
/// dibujo del perfil: es literalmente el mismo widget, que vive en
/// `core/perfil_piezas.dart` justo para que estas dos pantallas no se separen.
///
/// Lo que cambia no es el dibujo, es **de quién es cada cosa y qué se puede
/// hacer aquí**:
///  · el color del bloque es EL SUYO (`AppUser.colorPerfil`), no el mío;
///  · los tres contadores son los SUYOS;
///  · el avatar no lleva botón de cámara y la píldora del mood no lleva
///    "EDITAR": el perfil de otra persona no se edita;
///  · y las acciones son las de la ficha —seguir, solicitud de chat y corazón—,
///    que siguen contando lo mismo que antes: **seguir sirve para VER y la
///    solicitud para HABLAR**, dos ejes distintos donde ninguno habilita al
///    otro.
class PersonDetailScreen extends ConsumerWidget {
  const PersonDetailScreen({super.key, required this.person});

  final NearbyUser person;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.t;
    final p = person;
    final sent = (ref.watch(sentMoodsProvider).value ?? const <String>{}).contains(p.uid);
    final chats = ref.watch(chatsProvider).value ?? const <Chat>[];
    final chat = chats.where((c) => c.otherUid == p.uid).firstOrNull;
    // El corazón se mira en el provider y no en `person`, que es la foto fija
    // con la que se abrió la ficha: si no, al quitarlo seguiría pintado lleno.
    final heartGiven = (ref.watch(heartsGivenProvider).value ?? const <String>{}).contains(p.uid);
    // SU ficha completa. `NearbyUser` es lo que necesita la FILA de Cerca
    // —nombre, mood, metros— y no trae ni el color de perfil ni los contadores,
    // que es justo lo que la cabecera nueva pinta. `fichaDeProvider` la resuelve
    // una vez y Riverpod la cachea, así que abrir la ficha no dispara una
    // consulta por fotograma.
    //
    // Mientras no ha llegado se usa el color por defecto y no un gris de carga:
    // la cabecera entra ya pintada y, si acaso, cambia de tono una vez. Un
    // esqueleto gris a pantalla completa sería un salto mucho más grande.
    final ficha = ref.watch(fichaDeProvider(p.uid)).value;
    final colorDeElla = ficha?.colorPerfil ?? ColorPerfil.porDefecto;
    // Si tiene el perfil privado y no le sigues, sus fotos NO SE PIDEN. Las
    // reglas las deniegan, y una consulta denegada no deja "menos fotos" sino
    // un error: donde había destacadas y fotos de hoy quedaría un hueco mudo.
    // Con esto la ficha se monta sin `FotosDe` y en su sitio va el porqué.
    final puedoVerSuContenido = ref.watch(puedoVerContenidoDeProvider(p.uid));
    // Si esa persona sólo recibe solicitudes de quien la sigue y no es el caso,
    // el botón de mandarla se cambia por el candado (`AvisoChatCerrado`) y el
    // pie de encima no puede seguir invitando a mandarla.
    // Mientras no se sabe cuenta como que SÍ: el pie de siempre y el botón,
    // que es lo de serie. El candado llega cuando hay con qué sostenerlo.
    final sabido = contactoSabido(ref, p.uid);
    final puedoEscribirle = ref.watch(puedeEscribirAProvider(p.uid)) || !sabido;
    // El botón de hablar es el MISMO lleve candado o no, así que se escribe
    // una vez: dos caminos, dos botones, y el que se pinta es el que el
    // servidor va a aceptar. A quien sigo, "Enviar mensaje" y dentro; a
    // quien no, la solicitud de mood de siempre. Un "Enviar solicitud"
    // delante de alguien a quien ya sigues manda a redactar una petición
    // que no existe.
    // HABLAR ES UN BOTÓN DE LA CABECERA, no una barra al pie.
    //
    // La barra de abajo se fue entera —el rótulo "La sigues, así que puedes
    // escribirle directamente", el botón rosa y el corazón—: ocupaba el pie de
    // la pantalla siempre, incluso sin nada que decir, y encima TAPABA "Sus
    // fotos de hoy", que quedaba cortada por la mitad. Lo que era una barra fija
    // es ahora un icono arriba, al lado del "•••".
    //
    // Y el icono dice QUÉ va a pasar, porque no siempre es lo mismo:
    //
    //   · puedo escribirle (hay chat, o la sigo) → avión, abre la conversación
    //   · no la sigo pero acepta solicitudes     → bocadillo, abre la hoja de
    //     la solicitud. **Cambia a la acción que toca**, no promete un mensaje
    //     que no se puede mandar
    //   · la solicitud ya está enviada           → reloj, apagado
    //   · sólo escribe quien la sigue y no la sigo → candado, apagado
    //
    // Los dos apagados NO son botones muertos: al pulsarlos cuentan por qué, y
    // debajo de la cabecera hay una línea fija con lo mismo y con la salida
    // (retirar la solicitud, o seguirla). Un icono que promete algo que al
    // pulsarlo no ocurre es lo único que no puede haber aquí.
    final estado = chat != null || puedoEscribirle
        ? (sent && chat == null ? _AccionFicha.enviada : _AccionFicha.escribir)
        : sent
            ? _AccionFicha.enviada
            : _AccionFicha.cerrada;

    Widget accionMensaje() {
      switch (estado) {
        case _AccionFicha.escribir:
          // A quien sigo o con quien ya hay conversación, escribir de verdad.
          // A quien no, la solicitud de siempre: un "Enviar mensaje" delante de
          // alguien a quien todavía tienes que pedirle hablar manda a una
          // pantalla que no existe.
          return ref.watch(viaContactoProvider(p.uid)) == ViaContacto.directo || chat != null
              ? _BotonMensajeCabecera(uid: p.uid, name: p.name, mood: p.mood, chatId: chat?.id)
              : BotonCabecera(
                  icono: Icons.chat_bubble_outline,
                  etiqueta: t.personSendRequest,
                  // Antes se cerraba la ficha al enviar y el cambio de estado
                  // pasaba a espaldas del usuario. Ahora se queda aquí y ve con
                  // sus ojos cómo pasa a "enviada" (el toast lo da
                  // `enviarSolicitudMood`).
                  onTap: () => enviarSolicitudMood(context, ref, p.uid, p.name),
                );
        case _AccionFicha.enviada:
          return _ApagadoConMotivo(
            icono: Icons.schedule,
            etiqueta: t.personRequestSentPill,
            motivo: t.personRequestPending,
          );
        case _AccionFicha.cerrada:
          return _ApagadoConMotivo(
            icono: Icons.lock_outline,
            etiqueta: t.personRequestSentPill,
            motivo: t.profileChatClosed,
          );
      }
    }

    // El cuerpo de la ficha, con las fotos que haya. Es una función y no el
    // hijo directo de `FotosDe` porque con el perfil privado y sin seguirle no
    // hay `FotosDe` que montar: se llama con la lista vacía, y así la ficha es
    // la misma pantalla en los dos casos y no dos parecidas.
    Widget cuerpo(BuildContext context, List<Foto> todas) {
      final deHoy = deHoyDe(todas);
      // Cuáles de sus historias he visto ya, para apagar el aro a gris cuando
      // no quede ninguna por ver. El dato ya existía —el servidor apunta cada
      // vista en fotos/{id}/vistas/{uid}— así que no hay modelo nuevo que
      // inventar: sólo faltaba mirarlo desde aquí.
      final vistas = ref.watch(historiasVistasProvider).value ?? const <String>{};
      // Una historia viva y además destacada salía DOS veces en la misma ficha,
      // y una foto repetida se lee como dos fotos. Se enseña donde dice más: en
      // "sus fotos de hoy", que es la novedad. La fila de destacadas es el
      // archivo —lo que sigue ahí cuando ya no es de hoy—, así que se queda con
      // las que ya han caducado.
      final destacadas =
          destacadasDe(todas).where((f) => !deHoy.any((h) => h.id == f.id)).toList();
      // SUS CARPETAS de destacadas, leídas AQUÍ y no dentro de la fila.
      //
      // Porque de esto depende si la sección existe, y decidirlo mirando sólo
      // las fotos sueltas escondía la fila entera en un caso real: si su única
      // destacada está además viva hoy, la quita el filtro de arriba (para no
      // enseñar la misma foto dos veces) y con ella se iba la carpeta, que sí
      // tenía nombre y portada. La foto se despublica sola a las 24 h y la
      // carpeta reaparecía sin que nadie tocara nada, que es la clase de fallo
      // que no se reproduce cuando lo vas a mirar.
      //
      // Con el perfil privado y sin seguirle NO se piden: las reglas las
      // deniegan, y una sección que promete lo que el servidor va a negar es
      // peor que no tenerla.
      final albumes = puedoVerSuContenido
          ? (ref.watch(destacadosDeProvider(p.uid)).value ?? const <Destacado>[])
              .where((a) => !a.archivada)
              .toList()
          : const <Destacado>[];
      final hayDestacadas = destacadas.isNotEmpty || albumes.isNotEmpty;
      // Lo que el aro PROMETE abrir: las de hoy si las hay y, si no, las
      // destacadas. No las dos listas juntas: prometer una cosa y contar otra es
      // como se pintan aros que mienten.
      final delAro = deHoy.isNotEmpty ? deHoy : destacadas;
      // Ni destacadas ni fotos de hoy, y además puedo verlas: no es que no me
      // deje, es que no ha publicado nada. Sin esto quedaban ~450 px de blanco
      // al final de la pantalla a la que llevan el mapa, la lista y la Home.
      final sinNada = puedoVerSuContenido && !hayDestacadas && deHoy.isEmpty;

      return ListView(
        // El margen lo pone cada bloque: la cabecera de color sangra hasta los
        // bordes y hasta arriba del todo, y las fotos hasta el borde para poder
        // scrollar de lado a lado.
        padding: const EdgeInsets.only(bottom: T.s5),
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              CabeceraPerfilColor(
                // EL COLOR ES EL SUYO. Es la diferencia que hace que esto sea
                // su perfil y no el mío repintado con sus datos.
                color: colorDeElla,
                avatar: _AvatarDobleAnillo(
                  name: p.name,
                  mood: p.mood,
                  photoUrl: urlFoto(p.photoUrl),
                  lado: 118,
                  // El aro significa HISTORIA y sólo eso.
                  tieneHistoria: delAro.isNotEmpty,
                  // Gris cuando ya no queda ninguna por ver. **Todas**: con dos
                  // historias y una vista sigue de color.
                  yaVistas: delAro.isNotEmpty && delAro.every((f) => vistas.contains(f.id)),
                  // Y si lo promete, tocarlo tiene que abrirlas: un aro que
                  // anuncia historia y no hace nada al pulsarlo es exactamente
                  // "no se pueden ver".
                  onTap: delAro.isEmpty ? null : () => abrirHistoriasDe(context, p, delAro, 0),
                ),
                nombre: p.name,
                // La EDAD va aquí y en ningún otro sitio, y la ciudad con ella,
                // en una línea discreta. Estaban además en dos cajas grandes con
                // pinta de campos de formulario apagados: dos recuadros enormes
                // para dos palabras, que es ficha técnica y no una persona a la
                // que quieres escribir.
                // Su arroba delante de la edad, igual que en el perfil
                // propio: es lo que distingue a esta persona de las otras que
                // se llaman igual. Las cuentas de antes no tienen y no se deja
                // el hueco.
                subtitulo: [
                  if (p.arroba != null) arrobaVisible(p.arroba!),
                  p.city.isEmpty ? t.personAgeYears(p.age) : t.personAgeCity(p.age, p.city),
                ].join(' · '),
                acciones: [
                  // EL CORAZÓN, también arriba: es una acción sobre esta
                  // persona, así que su sitio es su cabecera. No pide nada ni
                  // abre conversación —sólo suma en su contador—, por eso va
                  // antes y no es el icono principal.
                  //
                  // Lleno o vacío, y no rosa o gris: `BotonCabecera` pinta en
                  // blanco sobre el color de ella, y ahí el rosa no se lee. La
                  // FORMA distingue los dos estados sobre cualquiera de los
                  // diez colores de la paleta, que es lo que un color no puede
                  // prometer.
                  BotonCabecera(
                    icono: heartGiven ? Icons.favorite : Icons.favorite_border,
                    etiqueta: t.heartsTitle,
                    onTap: () => toggleHeart(context, ref, p.uid, heartGiven),
                  ),
                  accionMensaje(),
                  BotonCabecera(
                    icono: Icons.more_horiz,
                    etiqueta: t.storyMenuProfileOptions,
                    onTap: () => showBlockReportSheet(context, ref, p.uid, p.name, p.mood),
                  ),
                ],
                // SIN "EDITAR": el mood de otra persona no se toca.
                pie: _PastillaMoodDeElla(p),
                // Sus contadores, no los míos (`de:`). Es la misma tarjeta
                // blanca del perfil propio, no una parecida.
                tarjeta: ContadoresPerfil(enTarjeta: true, de: ficha),
              ),
              // La flecha de volver. `CabeceraPerfilColor` sólo ofrece sitio a
              // la derecha (`acciones`) y volver no es una acción de la derecha,
              // así que se monta encima, a la altura exacta de esa fila: el
              // bloque empieza con `padding.top + T.s4` de aire y `T.s5` de
              // margen lateral, y el botón mide lo mismo que los de acciones.
              Positioned(
                left: T.s5,
                top: MediaQuery.of(context).padding.top + T.s4,
                child: BotonCabecera(
                  icono: Icons.arrow_back,
                  etiqueta: t.commonBack,
                  onTap: () => Navigator.of(context).maybePop(),
                ),
              ),
            ],
          ),
          // Sólo el aire de después. El vuelo de la tarjeta lo reserva ahora
          // `CabeceraPerfilColor`: dejarlo aquí obligaba a que la tarjeta se
          // pintase FUERA de su padre, y lo que se pinta fuera no se puede
          // pulsar. Se ve igual que antes.
          const SizedBox(height: T.s5),
          if (p.bio.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(T.s5, 0, T.s5, T.s5),
              child: Text(
                p.bio,
                textAlign: TextAlign.center,
                style: T.body.copyWith(fontSize: 14, height: 20 / 14, color: T.gray700),
              ),
            ),
          // SEGUIR va aquí arriba, con la identidad, y NO abajo con el botón de
          // hablar. Es la regla del producto puesta en el sitio: seguir sirve
          // para VER —justo lo que viene debajo, sus destacadas y sus fotos—, y
          // la solicitud sirve para HABLAR. Pegados en la misma fila se leerían
          // como dos maneras de lo mismo, y son dos ejes distintos.
          //
          // `expandido: false` NO es cosmética: `BotonSeguir` devuelve un
          // `Expanded` de serie, y un `Expanded` fuera de una fila es un error
          // de layout que en release NO sale en rojo — sale como un rectángulo
          // GRIS que se come media pantalla. Y `compacto`, que es la versión de
          // 34 px pensada justo para esto: una marca de seguimiento, no un
          // segundo botón principal compitiendo con el de abajo.
          Align(
            alignment: Alignment.center,
            child: BotonSeguir(uid: p.uid, expandido: false, compacto: true),
          ),
          // POR QUÉ NO PUEDES ESCRIBIRLE — y sólo entonces.
          //
          // "La sigues, así que puedes escribirle directamente" se fue con la
          // barra y no vuelve: cuando SÍ se puede, el avión de arriba ya lo
          // dice y una frase que repite lo que hace un botón es ruido. Lo que
          // hay que explicar es lo contrario, que es cuando el usuario se queda
          // sin saber qué le falta.
          //
          // Y con la explicación va la salida: retirar la solicitud, que era la
          // única acción de verdad que quedaba en la barra vieja.
          if (estado != _AccionFicha.escribir)
            Padding(
              padding: const EdgeInsets.fromLTRB(T.s5, T.s4, T.s5, 0),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        estado == _AccionFicha.enviada ? Icons.schedule : Icons.lock_outline,
                        size: 16,
                        color: T.gray500,
                      ),
                      const SizedBox(width: T.s2),
                      Flexible(
                        child: Text(
                          estado == _AccionFicha.enviada
                              ? t.personRequestPending
                              : t.profileChatClosed,
                          style: T.caption,
                        ),
                      ),
                    ],
                  ),
                  // Retirar sólo mientras siga siendo una solicitud: con la
                  // conversación abierta ya está aceptada, y ofrecer "Retirar"
                  // ahí contradice al avión de arriba.
                  if (sent && chat == null) ...[
                    const SizedBox(height: T.s3),
                    GhostButton(t.requestWithdraw, onTap: () async {
                      try {
                        await ref.read(repoProvider).cancelMood(p.uid);
                        if (context.mounted) showToast(context, context.t.toastRequestWithdrawn);
                      } catch (_) {
                        if (context.mounted) showToast(context, context.t.toastRequestWithdrawError);
                      }
                    }),
                  ],
                ],
              ),
            ),
          // Y si es privado y no le sigues, el porqué del hueco, pegado al botón
          // que lo resuelve. Sin esto la ficha se acabaría en la bio y parecería
          // alguien que no publica nada, que no es lo mismo que alguien que no
          // te deja verlo.
          if (!puedoVerSuContenido)
            Padding(
              padding: const EdgeInsets.fromLTRB(T.s5, T.s4, T.s5, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.lock_outline, size: 16, color: T.gray500),
                  const SizedBox(width: T.s2),
                  Flexible(
                    child: Text(context.t.profilePrivateLocked, style: T.caption),
                  ),
                ],
              ),
            ),
          // La sección **se oculta** cuando no tiene ninguna, y no se queda con
          // un vacío puesto. En el perfil propio sí se queda, porque allí el
          // "+" es la única puerta para crear un destacado; aquí no hay puerta
          // que ofrecer, así que un "Destacadas — no tiene" sería anunciar la
          // ausencia de algo que ni siquiera es un campo obligatorio de nadie.
          // La ficha enseña lo que esa persona TIENE.
          //
          // Y cuando no tiene nada de nada —ni carpetas, ni destacadas sueltas,
          // ni fotos de hoy— el hueco no se queda mudo: para eso está
          // `_SinContenido`, que lo dice una vez y en un sitio.
          if (hayDestacadas) ...[
            const SizedBox(height: T.s5),
            _DestacadasDeEl(persona: p, fotos: destacadas, albumes: albumes),
          ],
          if (deHoy.isNotEmpty) ...[
            const SizedBox(height: T.s5),
            // LA MISMA REJILLA QUE EL PERFIL PROPIO, no una copia.
            //
            // Aquí había una segunda implementación (`_FotosDeHoyDeEl`) por un
            // motivo concreto: `FotosDeHoy` abría el visor con `me?.name`, o
            // sea que en la ficha de otra persona sus historias salían firmadas
            // por quien las estaba mirando. Ese fallo ya está arreglado en la
            // pieza —ahora recibe al autor—, así que la copia sobra y se va:
            // dos implementaciones de lo mismo es exactamente como se llegó a
            // que estas dos pantallas no se pareciesen.
            FotosDeHoy(
              fotos: deHoy,
              titulo: t.personPhotosToday,
              autor: p.name,
              autorFoto: urlFoto(p.photoUrl),
              // Su mood inventado viaja con ella: sin esto el visor pintaría el
              // emoji del mood de la app y el compuesto se perdería justo al
              // abrir la historia.
              autorMood: p.mood,
              autorMoodPropio: p.moodPropio,
            ),
          ],
          if (sinNada) ...[
            const SizedBox(height: T.s5),
            _SinContenido(nombre: p.name),
          ],
        ],
      );
    }

    return Scaffold(
      // `top: false` a propósito: el bloque de color tiene que llegar hasta
      // arriba del todo, como en el perfil propio y como en la maqueta. El aire
      // de la muesca lo mete la cabecera por dentro (`padding.top + T.s4`), así
      // que ponerlo también aquí lo contaría dos veces.
      body: SafeArea(
        top: false,
        // Sin la barra del pie ya no hay dos piezas que repartirse el alto: la
        // ficha ES la lista, de arriba abajo. Un `Column` con un único
        // `Expanded` dentro sería el andamio de algo que ya no está.
        child: Builder(
              // Un solo listener de fotos para toda la ficha: lo necesitan el
              // aro del avatar, las destacadas y las de hoy.
              //
              // Con el perfil privado y sin seguirle NO se monta `FotosDe`: el
              // mismo cuerpo se pinta con la lista vacía. Así no hay consulta
              // que el servidor tenga que denegar, y la ficha sigue siendo una
              // ficha —nombre, foto, mood, edad, ciudad y bio son públicos a
              // propósito, para poder decidir si seguirla—, sólo que sin
              // contenido y diciendo por qué.
          builder: (c) => puedoVerSuContenido
              ? FotosDe(uid: p.uid, builder: cuerpo)
              : cuerpo(c, const <Foto>[]),
        ),
      ),
    );
  }
}

/// Qué se puede hacer con esta persona desde la cabecera de su ficha.
///
/// Son tres y no dos porque "no puedes escribirle" tiene dos motivos distintos
/// y el usuario necesita saber CUÁL: si ya mandaste la solicitud lo que falta
/// es que conteste, y si tiene el chat cerrado lo que falta es seguirla. Un
/// solo estado "no" mandaría a esperar a quien tiene que actuar.
enum _AccionFicha { escribir, enviada, cerrada }

/// El botón de la cabecera que ABRE LA CONVERSACIÓN.
///
/// Es un `StatefulWidget` y no un icono a secas porque abrir un chat directo es
/// una ida al servidor: hay que poder enseñar que está en marcha y no dejar que
/// se pulse dos veces. Reutiliza `_AbreDirecto`, que es el mismo camino que
/// usaba el botón grande de la barra: lo que ha cambiado es el dibujo, no la
/// regla de por dónde se entra a un chat.
class _BotonMensajeCabecera extends ConsumerStatefulWidget {
  const _BotonMensajeCabecera({required this.uid, required this.name, required this.mood, this.chatId});

  final String uid, name;
  final Mood? mood;

  /// Si ya hay conversación, se entra en ella directamente y no se pide otra.
  final String? chatId;

  @override
  ConsumerState<_BotonMensajeCabecera> createState() => _BotonMensajeCabeceraState();
}

class _BotonMensajeCabeceraState extends ConsumerState<_BotonMensajeCabecera>
    with _AbreDirecto<_BotonMensajeCabecera> {
  @override
  Widget build(BuildContext context) {
    if (abriendo) {
      // El mismo hueco de 34, para que la fila de acciones no dé un salto
      // mientras se abre.
      return const SizedBox(
        width: 34,
        height: 34,
        child: Center(
          child: SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2, color: T.white),
          ),
        ),
      );
    }
    return BotonCabecera(
      icono: Icons.send_rounded,
      etiqueta: context.t.commonSendMessage,
      onTap: () {
        final id = widget.chatId;
        if (id != null) {
          Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => ConversationScreen(chatId: id, otherName: widget.name, mood: widget.mood),
          ));
          return;
        }
        abrirYEntrar(ref,
            uid: widget.uid, name: widget.name, mood: widget.mood, reemplaza: false);
      },
    );
  }
}

/// Un botón de cabecera APAGADO que, al pulsarlo, dice por qué.
///
/// Apagado no puede querer decir muerto: un icono que no responde se lee como
/// que la app se ha colgado. Éste responde contando el motivo —el mismo que hay
/// escrito debajo de la cabecera—, así que al pulsarlo pasa algo y lo que pasa
/// es exactamente lo que promete su dibujo.
class _ApagadoConMotivo extends StatelessWidget {
  const _ApagadoConMotivo({required this.icono, required this.etiqueta, required this.motivo});

  final IconData icono;
  final String etiqueta, motivo;

  @override
  Widget build(BuildContext context) => Opacity(
        opacity: 0.55,
        child: BotonCabecera(
          icono: icono,
          etiqueta: etiqueta,
          onTap: () => showToast(context, motivo),
        ),
      );
}

/// La píldora blanca del mood de la cabecera, **la de otra persona**: la misma
/// que en el perfil propio pero sin la mitad de "EDITAR" y sin toque ninguno.
///
/// Allí son dos botones —el mood lleva a Home, "EDITAR" a tus datos— porque
/// allí el mood es tuyo y se cambia. Aquí no hay nada que cambiar, así que un
/// objetivo táctil sería una promesa vacía: se queda en etiqueta.
///
/// Sin mood no se pinta: la cabecera no deja hueco para un pie que no existe.
class _PastillaMoodDeElla extends StatelessWidget {
  const _PastillaMoodDeElla(this.p);

  final NearbyUser p;

  @override
  Widget build(BuildContext context) {
    final propio = p.moodPropio;
    final mood = p.mood;
    final texto = (propio?.texto.isNotEmpty ?? false)
        ? propio!.texto
        : mood?.etiqueta(context.t) ?? '';
    if (texto.isEmpty) return const SizedBox.shrink();

    return Container(
      height: 48,
      // `constraints` + `mainAxisSize.min` y NO `alignment`: un `Container` con
      // `alignment` se estira hasta llenar el hueco que le den, y aquí eso
      // sería una banda blanca de lado a lado en vez de una píldora.
      constraints: const BoxConstraints(maxWidth: 300),
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration: BoxDecoration(color: T.white, borderRadius: T.brFull, boxShadow: T.e1),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (propio != null)
            EmojiMoodOTexto(comp: propio.comp, emoji: propio.emoji, size: 20)
          else if (mood != null)
            MoodEmoji3D(mood, size: 20),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              texto,
              style: T.label.copyWith(color: mood?.solid ?? T.gray700, fontWeight: FontWeight.w700),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

/// **No ha publicado nada todavía.** El final de la ficha cuando no hay ni
/// destacadas ni fotos de hoy y sí se pueden ver.
///
/// No es lo mismo que el candado de "perfil privado": aquél dice "no te dejo",
/// éste dice "no hay". Sin uno de los dos, la ficha se acababa en la bio y
/// dejaba ~450 px de blanco, que se lee como una pantalla a medio cargar.
class _SinContenido extends StatelessWidget {
  const _SinContenido({required this.nombre});

  final String nombre;

  /// El texto, hasta que `personNoContentTitle` esté en los cinco `.arb`.
  ///
  /// Los `.arb` los lleva otro agente. En cuanto la clave exista, esto se borra
  /// entero y en su sitio va `context.t.personNoContentTitle`: es un mapa de
  /// paso, no una segunda tabla de idiomas. Están los cinco para que la ficha
  /// no salga en español a quien tiene la app en otro idioma mientras tanto.
  static const _texto = {
    'es': 'Todavía no ha publicado nada',
    'ca': 'Encara no ha publicat res',
    'en': 'Nothing published yet',
    'fr': 'Rien de publié pour le moment',
    'it': 'Non ha ancora pubblicato nulla',
  };

  @override
  Widget build(BuildContext context) {
    final idioma = Localizations.localeOf(context).languageCode;
    return Padding(
      padding: const EdgeInsets.fromLTRB(T.s5, T.s6, T.s5, T.s6),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(color: T.gray50, shape: BoxShape.circle),
            child: const Icon(Icons.photo_camera_outlined, size: 26, color: T.gray400),
          ),
          const SizedBox(height: T.s3),
          Text(
            _texto[idioma] ?? _texto['en']!,
            textAlign: TextAlign.center,
            style: T.body.copyWith(fontSize: 14, color: T.gray500),
          ),
        ],
      ),
    );
  }
}

/// Avatar 88 con **doble anillo** (S30): el exterior negro dice que tiene
/// historias que mirar; el interior es el color de su mood. Cuando no hay
/// historia el exterior no se pinta — el hueco se queda igual para que la
/// cabecera no dé un salto al cargar las fotos.
///
/// **Sin historias no se pinta NINGUNO de los dos.** El de dentro se quedaba
/// puesto siempre —el aro es lo que trae `MAvatar` de serie y aquí no se decía
/// nada—, y a la vista es el mismo aro de color que en la lista de Cerca
/// significa "tiene historias": la ficha prometía historias que esa persona no
/// tiene. Es lo que se veía en la captura del dueño. La fila (`ring:
/// conHistoria`) ya lo hacía bien; ahora las dos hablan el mismo idioma.
class _AvatarDobleAnillo extends StatelessWidget {
  const _AvatarDobleAnillo({
    required this.name,
    required this.mood,
    required this.photoUrl,
    required this.tieneHistoria,
    this.yaVistas = false,
    this.onTap,
    this.lado = 88,
  });

  /// El lado del hueco. Dentro va la cara, algo menor: en la cabecera de color
  /// (118) manda como en la maqueta, y en cualquier otro sitio se queda en los
  /// 88 de siempre. Es un parámetro y no dos avatares porque lo único que
  /// cambia es el tamaño; el aro, sus tres estados y el gesto son los mismos, y
  /// ésos no pueden vivir en dos sitios.
  final double lado;

  final String name;
  final Mood? mood;
  final String? photoUrl;
  final bool tieneHistoria;

  /// Ya las has visto todas: el aro va gris. El de FUERA también se apaga —los
  /// dos anillos cuentan lo mismo, así que decir una cosa con uno y otra con el
  /// otro sería el mismo lío que había antes.
  final bool yaVistas;

  /// Abrir sus historias. `null` cuando no tiene ninguna: así no queda un
  /// objetivo táctil que no lleva a ningún sitio.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    // `tieneHistoria` y `onTap` vienen de la misma cuenta —las de hoy y las
    // destacadas—, así que o están los dos o no está ninguno. Si alguna vez se
    // separasen, manda el que ABRE: un aro que no lleva a ninguna parte engaña
    // más que no ponerlo.
    final abrir = tieneHistoria ? onTap : null;
    // UN SOLO ARO. Eran dos —uno negro grueso por fuera y el de color por
    // dentro— y los dos contaban lo mismo: que hay historia. Dos anillos para
    // un dato es ruido, y con el gris de "ya vista" encima habría que apagar
    // los dos a la vez para que no se contradigan. Se queda el de color, que es
    // el que habla el mismo idioma que la lista, el mapa y la Home.
    // El aro engorda con la cara: 2,5 px alrededor de 78 se lee; alrededor de
    // 108, sobre el bloque de color, es un hilo.
    final cara = lado - 10;
    final grosor = lado >= 100 ? 5.0 : 2.5;
    return SizedBox(
      width: lado,
      height: lado,
      child: Center(
        child: abrir != null
            ? MAvatar.conHistoria(name, abrir: abrir, yaVistas: yaVistas, mood: mood, size: cara, ringWidth: grosor, photoUrl: photoUrl)
            : MAvatar(name, mood: mood, size: cara, ringWidth: grosor, photoUrl: photoUrl),
      ),
    );
  }
}

/// Una persona y las historias suyas que hay que enseñar. Es lo que compone la
/// cola del visor: la pantalla que abre las historias es la que sabe en qué
/// orden va la gente (en moodi, por cercanía), así que la cola la arma ella.
typedef PersonaConHistorias = ({NearbyUser persona, List<Foto> fotos});

/// Abre el visor de historias (S72) de otra persona, ella sola.
///
/// Es el MISMO visor que el de las historias propias — `historia.dart` — y no
/// el visor de galería del perfil: lo que se está mirando son historias, así
/// que tienen que verse como historias (a pantalla completa, pasando solas y
/// con la barra de respuesta), no como una foto de un álbum.
///
/// Lo usa la ficha (S30), donde no hay más gente a la que pasar: la ficha es de
/// una persona. Desde una tira con varias, `abrirColaHistoriasDe`.
void abrirHistoriasDe(BuildContext context, NearbyUser p, List<Foto> fotos, int i) =>
    abrirColaHistoriasDe(context, [(persona: p, fotos: fotos)], p, i);

/// Abre el visor sobre **la cola entera** de gente, empezando por `desde`.
///
/// Al acabarse las historias de alguien el visor salta a la siguiente persona
/// de la cola en vez de cerrarse (ver `abrirColaHistorias`). El orden es el que
/// traiga la lista: no se reordena aquí, porque el criterio es de quien la pinta.
void abrirColaHistoriasDe(BuildContext context, List<PersonaConHistorias> cola, NearbyUser desde, int i) {
  // Sin historias no se entra en la cola: pasar por alguien sin nada que
  // enseñar sería una pantalla en negro con su nombre.
  final conHistorias = cola.where((e) => e.fotos.isNotEmpty).toList();
  final p = conHistorias.indexWhere((e) => e.persona.uid == desde.uid);
  if (p < 0) return;
  abrirColaHistorias(
    context,
    cola: [
      for (final e in conHistorias)
        HistoriasDePersona(
          // `Foto.url` ya viene reapuntada por `watchFotos`: sin eso la imagen
          // no carga cuando la app se ha abierto por un origen distinto al de
          // la subida.
          diapositivas: e.fotos.map(DiapositivaHistoria.deFoto).toList(),
          autor: e.persona.name,
          autorUid: e.persona.uid,
          autorMood: e.persona.mood,
          // Su mood inventado viaja con él: sin esto, el visor abierto desde
          // Cerca pintaría el emoji del mood de la app y el compuesto se
          // perdería justo al abrir la historia.
          autorMoodPropio: e.persona.moodPropio,
          autorFoto: urlFoto(e.persona.photoUrl),
          distancia: e.persona.distancia(context.t),
        ),
    ],
    persona: p,
    inicial: i,
  );
}

/// Cabecera de sección de la ficha, y **la misma que en el perfil propio**:
/// un título de verdad y, a la derecha, la aclaración gris si la hay.
///
/// Iba en versalitas (`T.overline`, "HISTORIAS DESTACADAS") y eso las dejaba
/// pesando MENOS que la nota gris de al lado: son las dos secciones de la
/// ficha, no dos etiquetas de campo. En el perfil propio ya se arregló; aquí
/// faltaba, y por eso las dos pantallas no se parecían.
class _CabeceraFicha extends StatelessWidget {
  const _CabeceraFicha(this.titulo);

  final String titulo;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, T.s3),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                titulo,
                style: T.heading.copyWith(fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: -0.3),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      );
}

/// Fila de **destacadas de otra persona** (S30): tarjetas verticales 3:4 con la
/// portada llenándolas y el nombre dentro, abajo, sobre un degradado.
///
/// Eran círculos con el rótulo debajo, y el rótulo decía "Destacada" en TODAS.
/// No era culpa de los datos de prueba: la ficha pintaba las fotos sueltas con
/// `destacada: true` y les ponía a mano la palabra "Destacada", así que el
/// nombre real no se leía nunca. Ahora se leen las dos cosas que hay de verdad:
///
///  · sus **carpetas** (`Destacado`, con nombre y portada propios), que es lo
///    que la gente ve como "sus destacadas". Se piden con
///    `destacadosDeProvider`, que sirve tanto el perfil propio como el ajeno y
///    cuyas reglas dicen expresamente que esto se enseña también en la ficha;
///  · y las **sueltas** que no están en ninguna carpeta, con su frase o, si no
///    la tiene, la etiqueta de su mood.
///
/// El dibujo es el del perfil propio. No se reutiliza su widget porque
/// `HistoriasDestacadas` ignora las carpetas cuando no es el perfil propio
/// (`propio ? ... : const []`) y abre el visor con el nombre de QUIEN MIRA como
/// autor — en la ficha de otra persona eso pondría mi nombre encima de sus
/// historias. Arreglarlo es tocar `profile.dart`, que hoy lleva otro agente.
class _DestacadasDeEl extends StatelessWidget {
  const _DestacadasDeEl({required this.persona, required this.fotos, required this.albumes});

  final NearbyUser persona;

  /// Sus historias destacadas, ya filtradas por quien llama.
  final List<Foto> fotos;

  /// Sus carpetas, ya leídas y sin las archivadas. Vienen de fuera porque de
  /// ellas depende que esta fila exista siquiera, y esa decisión la toma quien
  /// monta la ficha: si se leyeran aquí dentro, la sección tendría que
  /// aparecer para preguntarse si debe aparecer.
  final List<Destacado> albumes;

  /// 96 de ancho, como en el perfil propio: a 420 px entran tres enteras y se
  /// asoma la cuarta, que es lo que hace que la fila se lea como fila.
  static const _ancho = 96.0;

  @override
  Widget build(BuildContext context) {
    final porId = {for (final f in fotos) f.id: f};
    final enAlbum = <String>{for (final a in albumes) ...a.fotoIds};
    final sueltas = fotos.where((f) => !enAlbum.contains(f.id)).toList();
    if (albumes.isEmpty && sueltas.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _CabeceraFicha(context.t.sectionHighlightsShort),
        SizedBox(
          height: _ancho * 4 / 3,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: T.screenPad,
            children: [
              for (final a in albumes)
                _TarjetaDestacadaDeElla(
                  titulo: a.nombre,
                  portada: portadaDe(a, porId),
                  onTap: () {
                    final fs = [for (final id in a.fotoIds) if (porId[id] != null) porId[id]!];
                    if (fs.isEmpty) {
                      showToast(context, context.t.highlightEmptyHint);
                      return;
                    }
                    // Con ELLA de autora, no con el nombre de la carpeta ni con
                    // el mío: en su ficha, lo que se abre son sus historias.
                    abrirHistoriasDe(context, persona, fs, 0);
                  },
                ),
              for (var i = 0; i < sueltas.length; i++)
                _TarjetaDestacadaDeElla(
                  // Su frase, y si no la tiene la etiqueta de su mood. Antes
                  // aquí iba la palabra "Destacada" para todas por igual.
                  titulo: sueltas[i].frase.isNotEmpty
                      ? sueltas[i].frase
                      : (sueltas[i].mood?.etiqueta(context.t) ?? context.t.sectionHighlightsShort),
                  portada: urlFoto(sueltas[i].url),
                  onTap: () => abrirHistoriasDe(context, persona, sueltas, i),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Una tarjeta de la fila de destacadas: 3:4, la portada llenándola y el título
/// dentro, abajo, sobre un degradado.
class _TarjetaDestacadaDeElla extends StatelessWidget {
  const _TarjetaDestacadaDeElla({required this.titulo, required this.onTap, this.portada});

  final String titulo;
  final VoidCallback onTap;
  final String? portada;

  @override
  Widget build(BuildContext context) {
    const ancho = _DestacadasDeEl._ancho;
    return Padding(
      padding: const EdgeInsets.only(right: T.s3),
      child: Semantics(
        button: true,
        label: titulo,
        excludeSemantics: true,
        child: GestureDetector(
          onTap: onTap,
          // `opaque` NO es cosmética: mientras la portada carga, la baldosa es
          // transparente y el toque se cae al vacío. Ya pasó en el perfil.
          behavior: HitTestBehavior.opaque,
          child: ClipRRect(
            borderRadius: T.brMd,
            child: SizedBox(
              width: ancho,
              height: ancho * 4 / 3,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if ((portada ?? '').isNotEmpty)
                    ImagenDeRed(portada!)
                  else
                    Container(color: T.gray100),
                  // El degradado no es adorno: sin él, un título blanco sobre
                  // una foto clara no se lee.
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(8, 18, 8, 8),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [T.ink.withValues(alpha: 0), T.ink.withValues(alpha: 0.72)],
                        ),
                      ),
                      child: Text(
                        titulo,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: T.caption.copyWith(color: T.white, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}


/// S31 · Solicitud de mood entrante (sheet). Ignorar no avisa a nadie.
Future<void> showIncomingMoodSheet(BuildContext context, WidgetRef ref, Like like) async {
  await showMSheet(context, (c) {
    return Padding(
      padding: T.screenPad,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          MAvatar(like.fromName, mood: like.fromMood, size: 96, ringWidth: 3),
          const SizedBox(height: T.s4),
          Text(context.t.incomingTitle(like.fromName), textAlign: TextAlign.center, style: T.title),
          const SizedBox(height: T.s3),
          if (like.fromMood != null) MoodChipSmall(like.fromMood!),
          // El mensaje corto que dejó al mandarla, si dejó alguno.
          if (like.mensaje.isNotEmpty) ...[
            const SizedBox(height: T.s3),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(T.s3),
              decoration: BoxDecoration(color: T.gray50, borderRadius: T.brMd),
              child: Text(
                like.mensaje,
                textAlign: TextAlign.center,
                style: T.body.copyWith(fontSize: 14, color: T.gray700, height: 20 / 14),
              ),
            ),
          ],
          const SizedBox(height: T.s6),
          PrimaryButton(context.t.commonAccept, onTap: () async {
            Navigator.of(c).pop();
            await ref.read(repoProvider).acceptLike(like.id);
          }),
          const SizedBox(height: T.s3),
          GhostButton(context.t.commonIgnore, onTap: () async {
            Navigator.of(c).pop();
            await ref.read(repoProvider).ignoreLike(like.id);
          }),
          const SizedBox(height: T.s3),
          Text(context.t.incomingIgnoreNote(like.fromName), style: T.caption.copyWith(fontSize: 12, color: T.gray400)),
        ],
      ),
    );
  });
}

/// S32 · Solicitud de mood aceptada. No se usa la palabra "match" ni la salida
/// "Ahora no" del diseño viejo — pero SÍ hay una X para cerrar: se abre sola
/// encima de todo y sin ella te quedabas atrapado si no querías escribir.
class MoodAcceptedScreen extends StatelessWidget {
  const MoodAcceptedScreen({super.key, required this.chat, required this.myName, required this.onMessage});

  final Chat chat;
  final String myName;
  final VoidCallback onMessage;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: T.brandGradient),
        child: SafeArea(
          child: Padding(
            padding: T.screenPad,
            child: Column(
              children: [
                // La X cierra y devuelve a donde estabas. Va arriba a la
                // derecha, fuera del camino del contenido.
                Align(
                  alignment: Alignment.centerRight,
                  child: Semantics(
                    button: true,
                    label: context.t.commonClose,
                    child: GestureDetector(
                      onTap: () => Navigator.of(context).maybePop(),
                      behavior: HitTestBehavior.opaque,
                      child: const SizedBox(
                        width: T.touchMin,
                        height: T.touchMin,
                        child: Icon(Icons.close, size: 24, color: T.white),
                      ),
                    ),
                  ),
                ),
                const Spacer(flex: 3),
                SizedBox(
                  height: 96,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Transform.translate(
                        offset: const Offset(-46, 0),
                        child: _WhiteRing(child: MAvatar(myName, size: 84, ring: false)),
                      ),
                      Transform.translate(
                        offset: const Offset(46, 0),
                        child: _WhiteRing(child: MAvatar(chat.otherName, mood: chat.otherMood, size: 84, ring: false)),
                      ),
                      Container(
                        width: 52,
                        height: 52,
                        decoration: const BoxDecoration(color: T.white, shape: BoxShape.circle),
                        child: const Icon(Icons.link, size: 24, color: T.pink),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: T.s8),
                Text(context.t.acceptedTitle, style: T.display.copyWith(color: T.white)),
                const SizedBox(height: T.s2),
                Text(context.t.personCanTalk, style: T.body.copyWith(fontSize: 18, fontWeight: FontWeight.w500, color: T.white)),
                const Spacer(flex: 4),
                PrimaryButton(context.t.commonSendMessage, color: T.white, textColor: T.ink, onTap: () {
                  Navigator.of(context).pop();
                  onMessage();
                }),
                const SizedBox(height: T.s8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WhiteRing extends StatelessWidget {
  const _WhiteRing({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(4),
        decoration: const BoxDecoration(color: T.white, shape: BoxShape.circle),
        child: child,
      );
}

/// S22 · Filtro (sheet)
///
/// Todo lo que hay aquí se calcula con datos que la app guarda de verdad:
/// `currentMood`/`moodExpiresAt` (mood), la distancia ya bucketizada,
/// `birthDate` (edad), `lastOnline` (actividad), la detección por Bluetooth y
/// la colección `likes` (a quién ya le he mandado el mood). Nada inventado.
Future<void> showFilterSheet(BuildContext context, WidgetRef ref) async {
  final t = context.t;
  var draft = ref.read(filterProvider);
  await showMSheet(context, (c) {
    return StatefulBuilder(
      builder: (c, setSheet) {
        // Cuenta en vivo: el borrador se prueba contra la lista SIN filtrar,
        // así el botón dice de verdad cuánta gente vas a ver antes de aplicar.
        final todos = ref.read(nearbyProvider).value ?? const <NearbyUser>[];
        final myMood = ref.read(meProvider).value?.activeMood;
        // A un menor no se le enseña el filtro de edad: Cerca ya sólo le trae
        // gente de 14 a 17 (lo decide el servidor) y un deslizador de 18 a 60
        // no tendría nada que filtrar. Ver `kEdadMin`.
        final esMenor = ref.read(meProvider).value?.esMenor ?? false;
        final count = todos.where((p) => draft.matches(p, myMood: myMood)).length;
        final activos = draft.activeCount;

        // Ojo con `alignment` en el Container de una pastilla: dentro de un
        // `Wrap` las restricciones son laxas y alinear obliga al Container a
        // ocupar TODO el ancho. Por eso las seis pastillas de mood salían una
        // debajo de otra, en columna, y la hoja medía el doble de lo que tenía
        // que medir. Con un Row `min` la pastilla mide lo que su texto.
        Widget pill(String label, bool on, VoidCallback onTap) => GestureDetector(
              onTap: onTap,
              child: Container(
                height: 38,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(color: on ? T.pink : T.gray100, borderRadius: T.brFull),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(label, style: T.caption.copyWith(fontWeight: FontWeight.w600, color: on ? T.white : T.gray700)),
                  ],
                ),
              ),
            );

        Widget seccion(String titulo, {String? valor}) => Padding(
              padding: const EdgeInsets.only(top: T.s5),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Overline(titulo),
                  if (valor != null) Text(valor, style: T.label),
                ],
              ),
            );

        // LA HOJA MIDE LO QUE OCUPA, CON UN TOPE. No una altura fija.
        //
        // Antes era fija —el 82% de la pantalla, pasara lo que pasara— y eso
        // dejaba **un agujero blanco** entre el último filtro y el botón, que
        // el dueño señaló (21-ago-2026: "tira para abajo con el espacio que ha
        // sobrado"). Con dos interruptores menos el agujero era enorme.
        //
        // Y era además la causa del desplazamiento a tirones: con altura fija
        // el `SingleChildScrollView` de dentro SIEMPRE tiene scroll aunque el
        // contenido quepa de sobra, así que cada arrastre lo peleaban la lista
        // y el gesto de cerrar la hoja. Midiendo el contenido, cuando cabe no
        // hay scroll interno que pelear, y cuando no cabe el `Clamping` de
        // abajo evita el rebote que devolvía el gesto a media caricia.
        //
        // El tope se queda porque la hoja no puede tapar la pantalla entera, y
        // el suelo de 360 porque por debajo de eso el botón se come el
        // contenido. Lo que se va es la obligación de llenar todo lo de en
        // medio. (El motivo de la altura fija era que un `Wrap` no sabe medirse
        // de alto sin ancho; se arregla con `Flexible` en el scroll, que le da
        // el ancho y le deja pedir sólo el alto que necesita.)
        final tope = MediaQuery.sizeOf(c).height * 0.82;
        return ConstrainedBox(
          constraints: BoxConstraints(maxHeight: tope < 360 ? 360 : tope),
          child: Padding(
          padding: T.screenPad,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    activos == 0 ? t.filterTitle : t.filterTitleWithCount(activos),
                    style: T.title.copyWith(fontWeight: FontWeight.w700),
                  ),
                  // Quitarlos todos de golpe sin salir de la hoja. Apagado
                  // cuando no hay ninguno, para que no parezca que hace algo.
                  GestureDetector(
                    onTap: activos == 0 ? null : () => setSheet(() => draft = const NearbyFilter()),
                    child: Text(
                      t.filterReset,
                      style: T.caption.copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: activos == 0 ? T.gray400 : T.pinkOn,
                      ),
                    ),
                  ),
                ],
              ),
              // `Flexible` y NO `Expanded`: `Expanded` obliga a ocupar todo lo
              // que sobre —el agujero blanco—, `Flexible` deja pedir sólo lo
              // que se necesita y ceder cuando no cabe. El botón sigue siempre
              // abajo y siempre visible.
              Flexible(
                child: SingleChildScrollView(
                  // Sin rebote: el rebote de iOS al final de la lista devuelve
                  // el gesto a media caricia y es lo que se siente como
                  // "tirones" dentro de una hoja que además se puede arrastrar.
                  physics: const ClampingScrollPhysics(),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      seccion(t.filterSectionMood),
                      Wrap(
                        spacing: T.s2,
                        runSpacing: T.s2,
                        children: [
                          pill(t.filterAll, draft.mood == null, () => setSheet(() => draft = draft.copyWith(clearMood: true))),
                          // A un menor, sin fiesta ni after (`core/menores.dart`).
                          for (final m in moodsPara(adulto: esAdultoConfirmado(ref.read(meProvider).value)).where((m) => !m.hides))
                            pill(m.etiqueta(t), draft.mood == m, () => setSheet(() => draft = draft.copyWith(mood: m))),
                        ],
                      ),

                      // Distancia POR TRAMOS, los mismos 50/200/500 que se
                      // leen en cada fila. El deslizador de metros sueltos
                      // prometía una precisión que el producto no da: puesto en
                      // 20 m decía "5 personas a menos de 20 m" y las cinco
                      // filas ponían "a 50 m", porque el tramo más corto ES 50.
                      // Con
                      // tres pastillas, filtro y fila hablan el mismo idioma y
                      // nadie deduce la posición de nadie.
                      seccion(t.filterSectionDistance, valor: t.commonMeters(draft.maxMeters.round())),
                      const SizedBox(height: T.s2),
                      Wrap(
                        spacing: T.s2,
                        runSpacing: T.s2,
                        children: [
                          for (final m in kTramosDistancia)
                            pill(
                              t.commonMeters(m.round()),
                              draft.maxMeters == m,
                              () => setSheet(() => draft = draft.copyWith(maxMeters: m)),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(t.filterDistanceNote, style: T.caption.copyWith(fontSize: 11)),

                      if (!esMenor) ...[
                        // Edad: sale de `birthDate`, que es obligatorio en el alta.
                        // El tope se enseña como "60+" porque no corta por arriba.
                        // El suelo del rango se lee "Sin mínimo", no "0": moodi no
                        // pone edad mínima, pero un filtro que empieza en "0 años"
                        // parece un descuido. Es el espejo del "60+" de arriba:
                        // los dos extremos dicen "aquí no corto".
                        seccion(
                          t.filterSectionAge,
                          valor: t.filterAgeRange(
                            draft.minAge <= kEdadMin ? t.filterAgeNoMin : '${draft.minAge}',
                            draft.maxAge >= kEdadMax ? t.filterAgeOpen(kEdadMax) : '${draft.maxAge}',
                          ),
                        ),
                        RangeSlider(
                          values: RangeValues(draft.minAge.toDouble(), draft.maxAge.toDouble()),
                          min: kEdadMin.toDouble(),
                          max: kEdadMax.toDouble(),
                          divisions: kEdadMax - kEdadMin,
                          onChanged: (v) => setSheet(() {
                            draft = draft.copyWith(minAge: v.start.round(), maxAge: v.end.round());
                          }),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(t.filterAgeNoMin, style: T.caption.copyWith(fontSize: 11)),
                              Text(t.filterAgeOpen(kEdadMax), style: T.caption.copyWith(fontSize: 11)),
                            ],
                          ),
                        ),
                      ],

                      // AQUÍ ESTABA "ACTIVIDAD" (Cualquiera · Ahora mismo ·
                      // Última hora · Hoy) y la retiró el dueño el 21-ago-2026:
                      // "elimina este filtro". Va con su criterio de esta misma
                      // mañana — "quita estas opciones, si se pueden desactivar
                      // la app no tiene sentido".
                      //
                      // No se ha escondido: `ActivityWindow` y el campo
                      // `activity` ya no existen, así que nadie puede quedarse
                      // con un recorte puesto que no pueda quitar. Y no se echa
                      // de menos: `watchNearby` YA descarta de por sí a quien
                      // lleve más de 24 h sin dar señales, así que esto sólo
                      // afinaba dentro de un día.

                      // AQUÍ HABÍA CUATRO INTERRUPTORES y los retiró el dueño
                      // (21-ago-2026): "Solo por Bluetooth", "Ocultar a quien ya
                      // envié mood", "Solo con mi mismo mood" y "Solo con mood
                      // puesto". Los cuatro por el mismo criterio suyo — si un
                      // filtro se puede desactivar y la pantalla sigue teniendo
                      // sentido, sobra.
                      //
                      // NINGUNO se ha escondido: sus campos ya no existen en
                      // `NearbyFilter`. Mientras el campo existiera, alguien
                      // podía quedarse con el filtro puesto y sin interruptor
                      // con el que quitarlo, filtrando en la sombra.
                      //
                      // El Bluetooth sigue mandando sobre la distancia dentro
                      // de `matches`; lo que ya no hay es pedir SÓLO Bluetooth.
                      const SizedBox(height: T.s3),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: T.s4),
              PrimaryButton(
                count == 0 ? t.filterShowNone : t.filterShow(count),
                onTap: () {
                  ref.read(filterProvider.notifier).set(draft);
                  Navigator.of(c).pop();
                },
              ),
            ],
          ),
          ),
        );
      },
    );
  });
}

/// El PASO DE MÁS antes de denunciar un mood, y lo que dice.
///
/// Dos cosas que pidió el dueño y que son la misma: **que no se pulse sin
/// querer** y **que diga qué pasa después**. Lo segundo tiene además una
/// condición que es fácil de incumplir sin darse cuenta: el texto tiene que
/// decir la VERDAD. Lo único que ocurre es que a esa persona se le retira el
/// mood — no se le bloquea, no se le expulsa, no se le avisa a nadie más. Si
/// aquí se prometiera más, la gente denunciaría esperando otra cosa y volvería
/// a denunciar al ver que "no ha pasado nada".
///
/// Y no hace falta contar mucho más: el texto denunciado lo pone el SERVIDOR
/// leyendo el mood que hay puesto (`firebase/functions/denuncias.js`), no este
/// cliente. Si lo mandara la app, tres cuentas de acuerdo podrían denunciar un
/// texto inventado que esa persona nunca escribió.
Future<void> _confirmarDenunciaDeMood(BuildContext context, WidgetRef ref, String uid) async {
  final t = context.t;
  final ok = await showMSheet<bool>(context, (c) => Padding(
        padding: T.screenPad,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: T.s4),
            Text(t.moderacionDenunciarMood, style: T.heading),
            const SizedBox(height: T.s3),
            Text(t.moderacionDenunciaQuePasa, style: T.body.copyWith(fontSize: 14, color: T.gray700)),
            const SizedBox(height: T.s5),
            PrimaryButton(t.moderacionDenunciaConfirmar, onTap: () => Navigator.of(c).pop(true)),
            const SizedBox(height: T.s2),
            GhostButton(t.commonCancel, onTap: () => Navigator.of(c).pop(false)),
            const SizedBox(height: T.s4),
          ],
        ),
      ));
  if (ok != true || !context.mounted) return;
  try {
    await ref.read(repoProvider).denunciarMood(uid);
    if (context.mounted) showToast(context, t.moderacionDenunciaEnviada);
  } catch (e) {
    debugPrint('no se pudo denunciar el mood: $e');
    if (context.mounted) showToast(context, t.toastReportError);
  }
}

/// S33 · Bloquear y reportar (sheet)
Future<void> showBlockReportSheet(BuildContext context, WidgetRef ref, String uid, String name, Mood? mood) async {
  final t = context.t;
  await showMSheet(context, (c) {
    Widget row(IconData icon, String label, VoidCallback onTap, {Color? color}) => GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Container(
            height: 60,
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: T.gray100))),
            child: Row(
              children: [
                Icon(icon, size: 20, color: color ?? T.gray700),
                const SizedBox(width: T.s3),
                Text(label, style: T.body.copyWith(fontSize: 15, color: color ?? T.ink)),
              ],
            ),
          ),
        );

    return Padding(
      padding: T.screenPad,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              MAvatar(name, mood: mood, size: 44, ringWidth: 2),
              const SizedBox(width: T.s3),
              Text(name, style: T.body.copyWith(fontSize: 18, fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(height: T.s4),
          row(Icons.notifications_off_outlined, t.blockSheetMute, () {
            Navigator.of(c).pop();
            showToast(context, t.toastMuted);
          }),
          // DENUNCIAR EL MOOD. Va aquí dentro y no suelto al lado del corazón
          // a propósito: denunciar no es dar a "me gusta", y un botón de
          // denuncia a un toque de distancia se pulsa sin querer. Está detrás
          // de los tres puntos Y detrás de una confirmación que dice qué pasa.
          //
          // Sólo si esa persona TIENE mood puesto: ofrecer denunciar lo que no
          // hay es un botón que no puede hacer nada.
          if (mood != null)
            row(Icons.mood_bad_outlined, t.moderacionDenunciarMood, () async {
              Navigator.of(c).pop();
              await _confirmarDenunciaDeMood(context, ref, uid);
            }),
          row(Icons.flag_outlined, t.blockSheetReport, () async {
            Navigator.of(c).pop();
            try {
              await ref.read(repoProvider).report(uid, 'other');
              if (context.mounted) showToast(context, t.toastReportThanks);
            } catch (_) {
              if (context.mounted) showToast(context, t.toastReportError);
            }
          }),
          row(Icons.block, t.blockSheetBlock(name), () async {
            Navigator.of(c).pop();
            try {
              await ref.read(repoProvider).block(uid);
            } catch (_) {
              if (context.mounted) showToast(context, t.toastBlockError);
              return;
            }
            if (context.mounted) {
              showToast(context, t.toastBlocked(name));
              // Bloquear borra el chat: volver a la raíz, no una sola ruta.
              Navigator.of(context).popUntil((route) => route.isFirst);
            }
          }, color: T.danger),
          const SizedBox(height: T.s3),
          Text(
            t.blockSheetNotice,
            style: T.caption.copyWith(fontWeight: FontWeight.w400),
          ),
          const SizedBox(height: T.s4),
          GhostButton(t.commonCancel, onTap: () => Navigator.of(c).pop()),
        ],
      ),
    );
  });
}

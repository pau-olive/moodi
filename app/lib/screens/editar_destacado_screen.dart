import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/i18n.dart';
import '../core/models.dart';
import '../core/tokens.dart';
import '../core/widgets.dart';
import '../state.dart';
import '../widgets/story_grid.dart';
import 'editor_portada_destacado.dart';

/// Edición de un destacado, A PANTALLA COMPLETA (antes era una hoja).
///
/// Cabecera con flecha atrás, título centrado y "Listo" (guarda y cierra);
/// debajo la portada —la MISMA tarjeta vertical con el nombre encima que se ve
/// luego en el perfil— con el enlace "Editar portada"; el nombre en un
/// campo de texto; y dos pestañas sobre la misma rejilla reutilizable
/// (`StoryGrid`, ver `widgets/story_grid.dart`): "Seleccionado" (lo que ya
/// lleva el destacado, con el check puesto) e "Historias" (el resto de
/// historias destacadas del usuario, sin marcar, para añadir).
///
/// `pool` es de dónde se puede elegir: todas las historias del usuario, vivas
/// o ya caducadas (las del archivo), estén sueltas o ya en otro grupo — una
/// misma historia puede estar en varios destacados, como en Instagram. Que
/// entren las caducadas es el punto: un destacado existe para que la historia
/// sobreviva a las 24 h. Al guardar, las que todavía no estuvieran marcadas
/// como destacadas se marcan (`Repo.setDestacada`), que es lo que impide que
/// el servidor las borre al caducar (`caducarHistorias`).
///
/// **Crear también es esta pantalla**: si `destacado.id` está vacío, el
/// destacado todavía no existe en Firestore y "Listo" lo crea
/// (`Repo.crearDestacado`) en vez de actualizarlo. Ver `NuevoDestacadoScreen`
/// más abajo, que es el primer paso ("Añadir al contenido") y empuja aquí.
///
/// **La portada nunca es opcional.** Mientras haya una sola historia elegida
/// hay portada: la que se haya elegido a mano o, si no, la primera del grupo
/// (`_portadaEfectiva`), y se guarda siempre en el documento — id y URL — para
/// que el perfil tenga siempre algo que pintar. De ahí venía la estrella gris:
/// se podía crear un destacado sin decir nada de la portada y nadie la
/// rellenaba después. `Repo.crearDestacado` pone la misma red por debajo, para
/// los destacados que se crean desde otras pantallas.
///
/// Borrar y archivar el destacado entero siguen viviendo en `menuDestacado`
/// (profile.dart), no aquí.
class EditarDestacadoScreen extends ConsumerStatefulWidget {
  const EditarDestacadoScreen({super.key, required this.destacado, required this.pool});

  final Destacado destacado;
  final List<Foto> pool;

  @override
  ConsumerState<EditarDestacadoScreen> createState() => _EditarDestacadoScreenState();
}

class _EditarDestacadoScreenState extends ConsumerState<EditarDestacadoScreen> with SingleTickerProviderStateMixin {
  late final TextEditingController _ctrl;

  /// Lo que va a quedar en la carpeta. Es el ÚNICO sitio donde se apunta qué
  /// está elegido: las dos pestañas se calculan de aquí en cada pintada, así
  /// que marcar en "Historias" la mueve a "Seleccionado" en el acto y
  /// desmarcar en "Seleccionado" la devuelve. "Listo" sólo confirma.
  late final Set<String> _elegidos;
  late final TabController _tabs;
  String? _portadaId;

  /// La portada COMPUESTA en el editor de portada, todavía en memoria. Se sube
  /// en "Listo" (ver `_guardar`): así, si el usuario se echa atrás, no queda un
  /// fichero suelto en Storage.
  Uint8List? _portadaNueva;

  /// La portada compuesta que YA tenía guardada el destacado.
  String? _portadaUrl;
  bool _guardando = false;

  Map<String, Foto> get _porId => {for (final f in widget.pool) f.id: f};

  /// Un destacado sin `id` es uno que todavía no se ha guardado: "Listo" lo
  /// crea en vez de actualizarlo.
  bool get _esNuevo => widget.destacado.id.isEmpty;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.destacado.nombre);
    _elegidos = {...widget.destacado.fotoIds};
    _portadaId = widget.destacado.portadaFotoId;
    _portadaUrl = widget.destacado.portadaUrl;
    _tabs = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _tabs.dispose();
    super.dispose();
  }

  /// "Editar portada" ya no es sólo elegir CUÁL de las historias hace de
  /// portada: abre el editor donde se encuadra dentro del círculo, se gira y se
  /// pegan otras fotos encima (`EditorPortadaDestacado`). Lo que vuelve es la
  /// imagen ya compuesta, que se sube al guardar.
  Future<void> _editarPortada() async {
    final candidatos = _seleccionadas();
    if (candidatos.isEmpty) {
      showToast(context, context.t.highlightNoStories);
      return;
    }
    final compuesta = await Navigator.of(context).push<PortadaCompuesta>(MaterialPageRoute(
      builder: (_) => EditorPortadaDestacado(
        candidatas: candidatos,
        fondoInicial: _portadaId != null ? _porId[_portadaId] : null,
        portadaActual: _portadaUrl,
      ),
    ));
    if (compuesta == null || !mounted) return;
    setState(() {
      _portadaNueva = compuesta.png;
      if (compuesta.fondoFotoId != null) _portadaId = compuesta.fondoFotoId;
    });
  }

  /// Lo elegido, EN EL ORDEN DEL ARCHIVO (no en el orden en el que se fue
  /// tocando): así una foto que entra no se cuela al final de la carpeta y el
  /// pase de la historia se ve siempre en el mismo orden.
  List<Foto> _seleccionadas() => [for (final f in widget.pool) if (_elegidos.contains(f.id)) f];

  /// Qué historia hace de portada AHORA MISMO. La regla es la de toda la app:
  /// la elegida a mano si sigue en el grupo y, si no, la primera del grupo —
  /// que es la que se ve arriba en esta pantalla. Devuelve `null` sólo si
  /// todavía no hay ninguna historia elegida.
  ///
  /// Que la portada por defecto exista no es un detalle: una carpeta sin
  /// portada se pintaba en el perfil como un cuadro gris con una estrella, y
  /// el usuario no tenía forma de saber que le faltaba nada.
  ({String id, String? url})? _portadaEfectiva(List<Foto> seleccionadas) {
    final f = (_portadaId != null && _elegidos.contains(_portadaId) ? _porId[_portadaId] : null) ??
        (seleccionadas.isNotEmpty ? seleccionadas.first : null);
    return f == null ? null : (id: f.id, url: f.url);
  }

  Future<void> _guardar() async {
    if (_guardando) return;
    setState(() => _guardando = true);
    final t = context.t;
    final repo = ref.read(repoProvider);
    final d = widget.destacado;
    final crono = Stopwatch()..start();
    var tMarcado = 0, tPortada = 0;
    try {
      // Lo que entra en un destacado tiene que quedar marcado como destacado:
      // si no, el servidor lo borra al caducar y el grupo se queda con ids que
      // ya no existen. Es la misma marca que pone "Destacar" en el menú de la
      // historia, sólo que aquí se pone sola.
      for (final id in _elegidos) {
        final f = _porId[id];
        if (f != null && !f.destacada) await repo.setDestacada(f, true);
      }
      // La portada compuesta se sube AQUÍ, por el mismo camino que las fotos de
      // perfil y las historias (`Fotos.subir`). Si falla la subida no se pierde
      // el resto: se guarda el destacado con la portada de antes.
      tMarcado = crono.elapsedMilliseconds;
      var portadaUrl = _portadaUrl;
      if (_portadaNueva != null) {
        try {
          final subida = await repo.fotos.subir(bytes: _portadaNueva!, contentType: 'image/png', carpeta: 'perfil');
          portadaUrl = subida.url;
        } catch (e) {
          debugPrint('no se pudo subir la portada compuesta: $e');
          if (mounted) showToast(context, t.toastPhotoUploadError);
        }
      }
      tPortada = crono.elapsedMilliseconds - tMarcado;
      final seleccionadas = _seleccionadas();
      final ids = [for (final f in seleccionadas) f.id];
      // La portada se guarda SIEMPRE, no sólo cuando el usuario ha entrado al
      // editor de portada: la que hay en `_portadaEfectiva` es exactamente la
      // que se está viendo arriba en esta pantalla (la elegida o, si no hay,
      // la primera historia del grupo). Sin esto, un destacado podía nacer sin
      // portada y el perfil no tenía nada que pintar.
      final portada = _portadaEfectiva(seleccionadas);
      if (_esNuevo) {
        await repo.crearDestacado(
          _ctrl.text,
          ids,
          portadaFotoId: portada?.id,
          portadaFotoUrl: portada?.url,
          portadaUrl: portadaUrl,
        );
      } else {
        await repo.actualizarFotosDestacado(
          d.id,
          ids,
          portadaFotoId: portada?.id,
          portadaFotoUrl: portada?.url,
          portadaUrl: portadaUrl == d.portadaUrl ? null : (portadaUrl ?? ''),
        );
        if (_ctrl.text.trim() != d.nombre) await repo.renombrarDestacado(d.id, _ctrl.text);
      }
      debugPrint('CRONO destacado: total=' + crono.elapsedMilliseconds.toString() + 'ms marcado=' + tMarcado.toString() + 'ms fotos=' + _elegidos.length.toString() + ' portada=' + tPortada.toString() + 'ms doc=' + (crono.elapsedMilliseconds - tMarcado - tPortada).toString() + 'ms');
      if (mounted) {
        showToast(context, t.toastHighlightSaved);
        // `true` = guardado. Al crear, el paso anterior ("Añadir al
        // contenido") lo usa para cerrarse también y volver al perfil de una
        // vez, en vez de dejar al usuario en la rejilla de selección.
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      debugPrint('no se pudo guardar el destacado: $e');
      if (mounted) showToast(context, t.toastHighlightError);
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  /// La portada tal y como se va a ver en el perfil: **la misma tarjeta**
  /// vertical con la foto llenándola y el nombre encima, abajo, sobre el
  /// degradado. Antes era un círculo, que no se parecía a lo que salía después
  /// en la fila del perfil, y con la portada vacía enseñaba una estrella gris.
  ///
  /// Se toca la tarjeta o el texto de debajo y se abre el editor de portada:
  /// dos sitios para lo mismo porque con ratón el enlace de una línea es un
  /// blanco pequeño.
  Widget _vistaPreviaPortada(AppLocalizations t, List<Foto> seleccionadas) {
    const ancho = 96.0;
    final portada = _portadaEfectiva(seleccionadas);
    final nombre = _ctrl.text.trim();
    return Column(
      children: [
        Semantics(
          button: true,
          label: t.highlightEditCover,
          excludeSemantics: true,
          child: GestureDetector(
            onTap: _editarPortada,
            behavior: HitTestBehavior.opaque,
            child: ClipRRect(
              borderRadius: T.brMd,
              child: SizedBox(
                width: ancho,
                height: ancho * 4 / 3,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _imagenPortada(portada),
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
                          nombre.isEmpty ? t.highlightNameHint : nombre,
                          style: T.caption.copyWith(color: T.white, fontWeight: FontWeight.w700),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: T.s2),
        GestureDetector(
          onTap: _editarPortada,
          behavior: HitTestBehavior.opaque,
          child: Container(
            constraints: const BoxConstraints(minHeight: T.touchMin),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: T.s3),
            child: Text(t.highlightEditCover, style: T.body.copyWith(color: T.pink, fontWeight: FontWeight.w600, fontSize: 14)),
          ),
        ),
      ],
    );
  }

  /// Qué imagen va dentro de la tarjeta, en orden: la portada compuesta que se
  /// acaba de hacer (todavía en memoria), la que ya estaba guardada, y si no,
  /// la historia que hace de portada — que siempre hay alguna mientras haya
  /// una sola historia elegida. El hueco gris con el icono de foto es sólo
  /// para el rato en el que no hay ninguna: no es un destacado sin portada,
  /// es un destacado sin historias todavía.
  Widget _imagenPortada(({String id, String? url})? portada) {
    if (_portadaNueva != null) return Image.memory(_portadaNueva!, fit: BoxFit.cover);
    if ((_portadaUrl ?? '').isNotEmpty) {
      return Image.network(_portadaUrl!, fit: BoxFit.cover, errorBuilder: (_, _, _) => Container(color: T.gray100));
    }
    final url = portada?.url ?? '';
    if (url.isNotEmpty) {
      return Image.network(url, fit: BoxFit.cover, errorBuilder: (_, _, _) => Container(color: T.gray100));
    }
    return Container(
      color: T.gray100,
      alignment: Alignment.center,
      child: const Icon(Icons.photo_outlined, color: T.gray400, size: 26),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final seleccionadas = _seleccionadas();
    final resto = [for (final f in widget.pool) if (!_elegidos.contains(f.id)) f];

    return Scaffold(
      backgroundColor: T.white,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Cabecera: flecha a la izquierda, título centrado, "Listo" a la
            // derecha. No se usa `MHeader` porque ahí el título va a la
            // izquierda del hueco que deja la flecha, y aquí hace falta que
            // quede centrado de verdad.
            SizedBox(
              height: T.hHeader,
              child: Padding(
                padding: T.screenPad,
                child: Row(
                  children: [
                    SizedBox(
                      width: T.touchMin,
                      height: T.touchMin,
                      child: GestureDetector(
                        onTap: () => Navigator.of(context).maybePop(),
                        behavior: HitTestBehavior.opaque,
                        child: const Icon(Icons.arrow_back_ios_new, size: 20, color: T.ink),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        _esNuevo ? t.highlightNewTitle : t.highlightEditScreenTitle,
                        textAlign: TextAlign.center,
                        style: T.heading,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    GestureDetector(
                      onTap: _ctrl.text.trim().isEmpty || _guardando ? null : _guardar,
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        constraints: const BoxConstraints(minWidth: T.touchMin, minHeight: T.touchMin),
                        alignment: Alignment.centerRight,
                        child: Text(
                          t.highlightDoneButton,
                          style: T.label.copyWith(color: _ctrl.text.trim().isEmpty || _guardando ? T.gray400 : T.pink),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: T.s2),
            Center(child: _vistaPreviaPortada(t, seleccionadas)),
            Padding(
              padding: T.screenPad.add(const EdgeInsets.only(top: T.s4)),
              child: MField(controller: _ctrl, hint: t.highlightNameHint, onChanged: (_) => setState(() {})),
            ),
            const SizedBox(height: T.s4),
            TabBar(
              controller: _tabs,
              labelColor: T.ink,
              unselectedLabelColor: T.gray500,
              indicatorColor: T.pink,
              labelStyle: T.label,
              unselectedLabelStyle: T.body.copyWith(fontSize: 15),
              // El recuento va en la etiqueta a propósito: es lo que hace
              // VISIBLE que marcar una foto la mueve de una pestaña a la otra
              // en el acto, sin esperar a "Listo".
              tabs: [
                Tab(text: '${t.highlightTabSelected} (${seleccionadas.length})'),
                Tab(text: '${t.highlightTabStories} (${resto.length})'),
              ],
            ),
            Expanded(
              child: TabBarView(
                controller: _tabs,
                children: [
                  Padding(
                    padding: T.screenPad.add(const EdgeInsets.only(top: T.s3)),
                    child: StoryGrid(
                      items: [for (final f in seleccionadas) StoryGridItem(id: f.id, imageUrl: f.url)],
                      selectable: true,
                      selectedIds: {for (final f in seleccionadas) f.id},
                      onToggle: (id) => setState(() => _elegidos.remove(id)),
                      emptyLabel: t.highlightNoStories,
                    ),
                  ),
                  Padding(
                    padding: T.screenPad.add(const EdgeInsets.only(top: T.s3)),
                    child: StoryGrid(
                      items: [for (final f in resto) StoryGridItem(id: f.id, imageUrl: f.url)],
                      selectable: true,
                      selectedIds: const <String>{},
                      onToggle: (id) => setState(() => _elegidos.add(id)),
                      emptyLabel: t.highlightNoPastStories,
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
}

/// Primer paso de crear un destacado: **"Añadir al contenido"**.
///
/// Rejilla de 3 (la misma `StoryGrid` del archivo y de la edición) con TODAS
/// las historias que ha publicado el usuario —las de hoy y las caducadas del
/// archivo—, cada una con su casilla en la esquina, selección múltiple y
/// "Siguiente" arriba a la derecha. "Siguiente" lleva a `EditarDestacadoScreen`
/// con esas historias ya elegidas, para ponerle nombre y portada: el segundo
/// paso no se escribe otra vez, es la pantalla de edición de siempre partiendo
/// de un destacado nuevo.
///
/// Si el usuario todavía no ha publicado ninguna historia, no se le deja en un
/// callejón: se le dice y se le ofrece publicar una ([onPublicarHistoria]).
class NuevoDestacadoScreen extends ConsumerStatefulWidget {
  const NuevoDestacadoScreen({super.key, required this.uid, required this.pool, this.onPublicarHistoria});

  final String uid;

  /// Todas las historias del usuario entre las que puede elegir.
  final List<Foto> pool;

  /// Qué hacer si no tiene ninguna todavía. `null` = no se ofrece nada.
  final VoidCallback? onPublicarHistoria;

  @override
  ConsumerState<NuevoDestacadoScreen> createState() => _NuevoDestacadoScreenState();
}

class _NuevoDestacadoScreenState extends ConsumerState<NuevoDestacadoScreen> {
  final Set<String> _elegidos = {};

  Future<void> _siguiente() async {
    // El destacado va sin `id`: todavía no existe en Firestore. Lo crea la
    // pantalla de edición al pulsar "Listo", cuando ya tiene nombre (las
    // reglas exigen nombre no vacío, así que no se puede crear antes).
    final guardado = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => EditarDestacadoScreen(
        destacado: Destacado(id: '', userId: widget.uid, nombre: '', fotoIds: _elegidos.toList()),
        pool: widget.pool,
      ),
    ));
    if (guardado == true && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final puede = _elegidos.isNotEmpty;

    return Scaffold(
      backgroundColor: T.white,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Misma cabecera que la pantalla de edición (flecha, título
            // centrado, acción a la derecha), aquí con "Siguiente".
            SizedBox(
              height: T.hHeader,
              child: Padding(
                padding: T.screenPad,
                child: Row(
                  children: [
                    SizedBox(
                      width: T.touchMin,
                      height: T.touchMin,
                      child: GestureDetector(
                        onTap: () => Navigator.of(context).maybePop(),
                        behavior: HitTestBehavior.opaque,
                        child: const Icon(Icons.arrow_back_ios_new, size: 20, color: T.ink),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        t.highlightNewScreenTitle,
                        textAlign: TextAlign.center,
                        style: T.heading,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    GestureDetector(
                      onTap: puede ? _siguiente : null,
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        constraints: const BoxConstraints(minWidth: T.touchMin, minHeight: T.touchMin),
                        alignment: Alignment.centerRight,
                        child: Text(t.highlightNextButton, style: T.label.copyWith(color: puede ? T.pink : T.gray400)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: T.screenPad.add(const EdgeInsets.only(bottom: T.s3)),
              child: Text(t.highlightChooseLabel, style: T.caption),
            ),
            Expanded(
              child: widget.pool.isEmpty
                  ? Padding(
                      padding: T.screenPad,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(t.highlightNoPastStories, style: T.caption, textAlign: TextAlign.center),
                          if (widget.onPublicarHistoria != null) ...[
                            const SizedBox(height: T.s4),
                            PrimaryButton(t.highlightPublishStory, onTap: () {
                              Navigator.of(context).pop();
                              widget.onPublicarHistoria!();
                            }),
                          ],
                        ],
                      ),
                    )
                  : Padding(
                      padding: T.screenPad,
                      child: StoryGrid(
                        items: [for (final f in widget.pool) StoryGridItem(id: f.id, imageUrl: f.url)],
                        selectable: true,
                        selectedIds: _elegidos,
                        onToggle: (id) => setState(() => _elegidos.contains(id) ? _elegidos.remove(id) : _elegidos.add(id)),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// **El botón «Nuevo», la hoja que abre, y crear un grupo — que empieza por la
/// gente.**
///
/// El dueño pidió el botón con una captura delante: el lápiz dentro de un
/// cuadrado, al lado de «Solicitudes». Y luego, viendo el flujo, cortó en seco:
/// **«lo de los grupos está fatal pensado, no pregunta gente ni nada»**. Tenía
/// razón, y esto es la corrección:
///
///   1 · **elegir a quién** (caras, buscador, selección múltiple)
///   2 · **ponerle nombre** y color
///   3 · **crear**, y aparece con todo el mundo dentro o invitado
///
/// El primer intento creaba el grupo vacío para invitar después. Nadie espera
/// eso: en cualquier app que uno haya tocado, hacer un grupo es elegir a quién,
/// ponerle nombre y ya.
///
/// **Lo que NO se ha tirado por el camino.** Por debajo, a esas personas se les
/// manda una INVITACIÓN, no una pertenencia: el candado de «a nadie se le mete
/// en un grupo» (`id == grupoId + '_' + uid()` y `data.uid == uid()`) sigue
/// intacto y no se toca nunca. Lo que cambia es cómo se cuenta: sus caras salen
/// dentro del grupo desde el primer segundo, y las que no han contestado salen
/// apagadas y con su reloj. Se siente como «los he añadido» sin decir en ningún
/// momento algo que no sea verdad. Ver `docs/grupos.md` §3.4.
///
/// **`chat.dart` no se toca desde aquí**: lo lleva otro agente. Las dos líneas
/// para enchufarlo están en `docs/grupos.md` §6.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/busqueda_moodi.dart';
import '../core/grupos.dart';
import '../core/grupos_textos.dart';
import '../core/i18n.dart';
import '../core/menores.dart';
import '../core/models.dart';
import '../core/mood.dart';
import '../core/tokens.dart';
import '../core/widgets.dart';
import '../data/grupos_repo.dart';
import '../state.dart';
import 'descubre_personas.dart';
import 'grupo.dart';

/// **El botón de la cabecera de Chat.**
///
/// Aquí había un `Icons.edit_square` de 24 px en `T.ink`, y el dueño lo devolvió
/// dos veces: «este icono se ve mal». Tenía razón, y en la captura se ve de
/// golpe: `edit_square` es un glifo MACIZO —cuadrado relleno con el lápiz
/// recortado en negativo—, así que era lo único negro y compacto de una cabecera
/// donde el resto es rosa o gris claro. Pesaba más que «Solicitudes», que es la
/// acción de al lado y la que de verdad hay que atender.
///
/// El razonamiento viejo era que dos cosas rosas seguidas competirían entre
/// ellas. En pantalla pasa lo contrario: no compiten, se agrupan —se leen como
/// las dos acciones de esta cabecera— y el que competía era el negro, que se
/// leía como un tercer elemento ajeno. El peso lo separa mejor que el color:
/// icono de trazo fino contra texto sólido.
///
/// `Icons.add_comment_outlined` (bocadillo con un `+`) en vez del lápiz: dice
/// «empezar algo nuevo» sin comprometerse con qué, que es justo lo que hay
/// detrás — la hoja ofrece grupo nuevo Y mensaje nuevo. Un lápiz dice «escribir»
/// y un cuadrado con lápiz dice «editar un documento», que no es esto. Y de
/// paso es `_outlined`, la familia que usa el resto de la app
/// (`call_outlined`, `videocam_outlined`, `timer_outlined`).
///
/// 22 px, que es el tamaño de `IconAction` y por tanto el de la casa; 24 lo
/// hacía sobresalir. Área táctil de 44 aunque el icono sea de 22: la cabecera
/// mide 56 y un objetivo de 22 px no se acierta.
class BotonNuevoGrupo extends StatelessWidget {
  const BotonNuevoGrupo({super.key});

  @override
  Widget build(BuildContext context) {
    final txt = TextosGrupos.de(context);
    return Semantics(
      button: true,
      label: txt.nuevo,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => abreHojaNuevo(context),
        child: const SizedBox(
          width: T.touchMin,
          height: T.touchMin,
          child: Icon(Icons.add_comment_outlined, size: 22, color: T.pink),
        ),
      ),
    );
  }
}

Future<void> abreHojaNuevo(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => const _HojaNuevo(),
    );

class _HojaNuevo extends StatelessWidget {
  const _HojaNuevo();

  @override
  Widget build(BuildContext context) {
    final txt = TextosGrupos.de(context);
    return SafeArea(
      top: false,
      child: Container(
        decoration: const BoxDecoration(
          color: T.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(T.rXl)),
        ),
        padding: const EdgeInsets.fromLTRB(0, T.s3, 0, T.s3),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: T.s4),
                decoration: BoxDecoration(
                    color: T.gray200,
                    borderRadius: BorderRadius.circular(T.rFull)),
              ),
            ),
            Padding(padding: T.screenPad, child: Text(txt.nuevo, style: T.title)),
            const SizedBox(height: T.s2),
            _Opcion(
              icono: Icons.groups_2_outlined,
              titulo: txt.crearGrupo,
              pie: txt.crearGrupoPie,
              onTap: () {
                Navigator.of(context).pop();
                Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const ElegirGenteScreen()));
              },
            ),
            _Opcion(
              icono: Icons.chat_bubble_outline,
              titulo: txt.mensajeNuevo,
              pie: txt.mensajeNuevoPie,
              coleta: txt.pronto,
              onTap: null,
            ),
          ],
        ),
      ),
    );
  }
}

class _Opcion extends StatelessWidget {
  const _Opcion(
      {required this.icono,
      required this.titulo,
      required this.pie,
      this.coleta,
      this.onTap});

  final IconData icono;
  final String titulo, pie;
  final String? coleta;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final apagado = onTap == null;
    return Semantics(
      button: true,
      enabled: !apagado,
      label: titulo,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Opacity(
          opacity: apagado ? 0.45 : 1,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: T.s3),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(
                      color: T.gray100, shape: BoxShape.circle),
                  child: Icon(icono, size: 22, color: T.ink),
                ),
                const SizedBox(width: T.s3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(titulo, style: T.label),
                      const SizedBox(height: 2),
                      Text(pie,
                          style: T.caption,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
                if (coleta != null) ...[
                  const SizedBox(width: T.s2),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                        color: T.gray100,
                        borderRadius: BorderRadius.circular(T.rFull)),
                    child: Text(coleta!, style: T.overline),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// PASO 1 · A quién
// ─────────────────────────────────────────────────────────────────────────────

/// **Elegir a quién.** Es el primer paso de crear un grupo, y también la
/// pantalla de «añadir gente» desde dentro (`grupoId` puesto).
///
/// Los candidatos son gente con la que YA tienes relación: conversaciones
/// abiertas, a quien sigues y quien te sigue (ver `candidatosGrupoProvider`).
/// No es un directorio de la app: un buscador que devuelva desconocidos en una
/// app de proximidad es otra cosa y hay que pensarla entera.
///
/// El buscador es el de `core/busqueda.dart` vía `buscaUsuarios`, que perdona
/// erratas y entiende sinónimos, y que **no estrena ninguna consulta**: busca
/// sobre lo que la pantalla ya tiene cargado, por el mismo motivo escrito en
/// `buscaPersonas`.
class ElegirGenteScreen extends ConsumerStatefulWidget {
  const ElegirGenteScreen({super.key, this.grupoId, this.yaDentro = const {}});

  /// Puesto = «añadir gente» a un grupo que ya existe. Nulo = crear uno nuevo.
  final String? grupoId;

  /// Quién está ya dentro o invitado: no se vuelve a ofrecer.
  final Set<String> yaDentro;

  @override
  ConsumerState<ElegirGenteScreen> createState() => _ElegirGenteScreenState();
}

class _ElegirGenteScreenState extends ConsumerState<ElegirGenteScreen> {
  final _busca = TextEditingController();
  final _elegidos = <String>{};
  String _consulta = '';
  bool _enviando = false;

  bool get _anadiendo => widget.grupoId != null;

  int get _tope => _anadiendo
      ? kGrupoMaxMiembros - widget.yaDentro.length
      : kGrupoMaxAlCrear;

  @override
  void dispose() {
    _busca.dispose();
    super.dispose();
  }

  void _marca(String uid) => setState(() {
        if (_elegidos.contains(uid)) {
          _elegidos.remove(uid);
        } else if (_elegidos.length < _tope) {
          // Pasado el tope no se marca y no pasa nada más: el pie ya dice
          // «hasta N de golpe», así que el límite estaba escrito antes de
          // toparse con él. Un aviso emergente aquí sería regañar por algo que
          // ya se había avisado.
          _elegidos.add(uid);
        }
      });

  Future<void> _siguiente(List<AppUser> gente) async {
    final elegidos =
        gente.where((u) => _elegidos.contains(u.uid)).toList(growable: false);
    if (elegidos.isEmpty) return;
    if (!_anadiendo) {
      Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => CrearGrupoScreen(elegidos: elegidos)));
      return;
    }
    // Añadir a un grupo que ya existe: una invitación por persona. Van de una en
    // una a propósito — si una falla (bloqueo, veto, lleno) las demás siguen.
    setState(() => _enviando = true);
    final repo = ref.read(repoProvider);
    for (final u in elegidos) {
      try {
        await repo.invitarAGrupo(widget.grupoId!, u.uid);
      } catch (_) {
        // En silencio y a propósito: el motivo más probable es un bloqueo, y
        // decir «no se ha podido invitar a Fulano» es contarte que Fulano te
        // tiene bloqueado. Su cara simplemente no aparece.
      }
    }
    if (mounted) Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final txt = TextosGrupos.de(context);
    final todos = ref.watch(candidatosGrupoProvider).value;
    final gente =
        todos?.where((u) => !widget.yaDentro.contains(u.uid)).toList();
    final vistos = gente == null
        ? null
        : (_consulta.trim().isEmpty ? gente : buscaUsuarios(_consulta, gente));

    return Scaffold(
      backgroundColor: T.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MHeader(title: _anadiendo ? txt.anadir : txt.aQuien, back: true),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, T.s2),
              child: Text(
                _elegidos.isEmpty
                    ? '${_anadiendo ? txt.aQuienPie : txt.aQuienPie} · ${txt.nTope(_tope)}'
                    : txt.nSeleccionados(_elegidos.length),
                style: T.caption,
              ),
            ),
            // La tira de a quién llevas puesto. Sin ella, con la lista larga se
            // pierde la cuenta de a quién has marcado y hay que subir a mirar.
            if (_elegidos.isNotEmpty && vistos != null)
              SizedBox(
                height: 76,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  children: [
                    for (final u in (todos ?? const <AppUser>[])
                        .where((x) => _elegidos.contains(x.uid)))
                      Padding(
                        padding: const EdgeInsets.only(right: T.s3),
                        child: GestureDetector(
                          onTap: () => _marca(u.uid),
                          child: Column(
                            children: [
                              Stack(
                                children: [
                                  MAvatar(u.name, photoUrl: u.photoUrl, size: 48),
                                  Positioned(
                                    right: 0,
                                    top: 0,
                                    child: Container(
                                      width: 18,
                                      height: 18,
                                      decoration: const BoxDecoration(
                                          color: T.ink, shape: BoxShape.circle),
                                      child: const Icon(Icons.close,
                                          size: 12, color: T.white),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              SizedBox(
                                width: 56,
                                child: Text(u.name,
                                    style: T.overline,
                                    maxLines: 1,
                                    textAlign: TextAlign.center,
                                    overflow: TextOverflow.ellipsis),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            if (gente != null && gente.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, T.s2, 20, T.s3),
                child: MSearchPill(
                  hint: txt.buscarGente,
                  controller: _busca,
                  height: 44,
                  iconSize: 18,
                  onChanged: (v) => setState(() => _consulta = v),
                ),
              ),
            Expanded(
              child: vistos == null
                  ? ListView(
                      padding: T.screenPad,
                      children: List.generate(5, (_) => const RowSkeleton()))
                  : gente!.isEmpty
                      // NO ES UN HUECO VACÍO. Alguien recién llegado no sigue a
                      // nadie, y una lista en blanco no explica ni qué falta ni
                      // qué hacer. Se dice las dos cosas y se da la salida.
                      ? EmptyState(
                          icon: Icons.groups_2_outlined,
                          title: txt.aQuien,
                          body: txt.sinGentePie,
                          cta: txt.verQuienHayCerca,
                          ghost: false,
                          onCta: () => Navigator.of(context).push(
                            MaterialPageRoute(
                                builder: (_) =>
                                    const DescubrePersonasScreen()),
                          ),
                        )
                      : vistos.isEmpty
                          ? EmptyState(
                              icon: Icons.search_off,
                              title: txt.buscarGente,
                              body: txt.sinGentePie)
                          : ListView.builder(
                              padding:
                                  const EdgeInsets.fromLTRB(20, 0, 20, 20),
                              itemCount: vistos.length,
                              itemBuilder: (_, i) => _FilaPersona(
                                vistos[i],
                                marcado: _elegidos.contains(vistos[i].uid),
                                onTap: () => _marca(vistos[i].uid),
                              ),
                            ),
            ),
            if (gente != null && gente.isNotEmpty)
              Padding(
                padding: EdgeInsets.fromLTRB(20, 0, 20,
                    20 + MediaQuery.of(context).viewInsets.bottom),
                child: PrimaryButton(
                  _anadiendo ? txt.anadir : txt.siguiente,
                  loading: _enviando,
                  // Al menos una persona: «un grupo se crea con gente». Sin
                  // esto se volvería a poder crear uno vacío por el camino
                  // largo, que es justo lo que el dueño cortó.
                  onTap: _elegidos.length >= kGrupoMinAlCrear && !_enviando
                      ? () => _siguiente(todos ?? const [])
                      : null,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _FilaPersona extends StatelessWidget {
  const _FilaPersona(this.u, {required this.marcado, required this.onTap});

  final AppUser u;
  final bool marcado;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: marcado,
      label: u.name,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              MAvatar(u.name, photoUrl: u.photoUrl, mood: u.activeMood, size: 48),
              const SizedBox(width: T.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(u.name,
                        style: T.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                    if (u.estado.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(u.estado,
                          style: T.caption,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                    ],
                  ],
                ),
              ),
              // Casilla redonda, no un `Checkbox` de Material: la app no usa
              // ninguno y uno solo cantaría.
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: marcado ? T.pink : Colors.transparent,
                  shape: BoxShape.circle,
                  border: marcado ? null : Border.all(color: T.gray200, width: 2),
                ),
                child: marcado
                    ? const Icon(Icons.check, size: 15, color: T.white)
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// PASO 2 · Nombre y color
// ─────────────────────────────────────────────────────────────────────────────

/// **Ponerle nombre.** Con las caras de quien va dentro arriba, para que el paso
/// anterior siga a la vista y se pueda volver si falta alguien.
///
/// No se pregunta el sitio, y no es un olvido: un grupo permanente con un
/// `lat`/`lng` sellado para siempre es la ubicación de quien lo creó, congelada,
/// en un documento que leen treinta personas (`docs/grupos.md` §3.2). Y no hay
/// foto de portada: el grupo se pinta con el color de su mood, que es la
/// gramática visual que ya tiene la app entera.
class CrearGrupoScreen extends ConsumerStatefulWidget {
  const CrearGrupoScreen({super.key, required this.elegidos});

  final List<AppUser> elegidos;

  @override
  ConsumerState<CrearGrupoScreen> createState() => _CrearGrupoScreenState();
}

class _CrearGrupoScreenState extends ConsumerState<CrearGrupoScreen> {
  final _nombre = TextEditingController();
  Mood _mood = Mood.buenRollo;
  bool _enviando = false, _tocado = false;
  String? _error;

  @override
  void dispose() {
    _nombre.dispose();
    super.dispose();
  }

  FalloNombreGrupo? get _fallo => revisaNombreGrupo(_nombre.text);

  Future<void> _crear() async {
    final txt = TextosGrupos.de(context);
    final f = _fallo;
    if (f != null) {
      setState(() {
        _tocado = true;
        _error = txt.falloNombre(f);
      });
      return;
    }
    // Un menor no llama a un grupo con alcohol (`core/menores.dart`). Se dice
    // aquí, antes de ir al servidor, que lo rechazaría igual.
    if (!textoApto(_nombre.text, adulto: esAdultoConfirmado(ref.read(meProvider).value))) {
      setState(() {
        _tocado = true;
        _error = context.t.moodSoloAdultos;
      });
      return;
    }
    setState(() {
      _enviando = true;
      _error = null;
    });
    try {
      final id = await ref.read(repoProvider).crearGrupo(
            nombre: _nombre.text,
            mood: _mood,
            uids: [for (final u in widget.elegidos) u.uid],
          );
      if (!mounted) return;
      // Se sale de los DOS pasos de golpe: volver atrás desde el grupo recién
      // creado tiene que llevar a la lista de chats, no al formulario ni a la
      // pantalla de elegir gente, que ya han cumplido su función.
      Navigator.of(context)
        ..pop()
        ..pushReplacement(MaterialPageRoute(builder: (_) => GrupoScreen(id)));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _enviando = false;
        if (e is MoodSoloAdultos) {
          _error = context.t.moodSoloAdultos;
          return;
        }
        // El servidor vuelve a revisar el nombre y puede denegarlo por algo que
        // la pantalla no vio (las listas del filtro se amplían sin recompilar la
        // app). No se dice cuál era la palabra: dar la palabra prohibida es dar
        // el manual de evasión.
        _error = txt.errGeneral;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final txt = TextosGrupos.de(context);
    final f = _tocado ? _fallo : null;
    return Scaffold(
      backgroundColor: T.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MHeader(title: txt.crearGrupo, back: true),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, T.s3, 20, 20),
                children: [
                  MField(
                    controller: _nombre,
                    label: txt.nombreDelGrupo,
                    hint: txt.nombreHint,
                    error: _error ?? (f == null ? null : txt.falloNombre(f)),
                    onChanged: (_) => setState(() {
                      _tocado = true;
                      _error = null;
                    }),
                  ),
                  const SizedBox(height: T.s5),
                  Overline(txt.nSeleccionados(widget.elegidos.length)),
                  const SizedBox(height: T.s3),
                  SizedBox(
                    height: 74,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        for (final u in widget.elegidos)
                          Padding(
                            padding: const EdgeInsets.only(right: T.s3),
                            child: Column(
                              children: [
                                MAvatar(u.name, photoUrl: u.photoUrl, size: 48),
                                const SizedBox(height: 2),
                                SizedBox(
                                  width: 56,
                                  child: Text(u.name,
                                      style: T.overline,
                                      maxLines: 1,
                                      textAlign: TextAlign.center,
                                      overflow: TextOverflow.ellipsis),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: T.s5),
                  Overline(txt.comoEstais),
                  const SizedBox(height: T.s3),
                  // El mood da COLOR y nada más: no filtra a nadie ni decide
                  // quién ve el grupo. En cuanto filtrara, el grupo empezaría a
                  // comportarse como Cerca y habría que replantear la privacidad
                  // entera (`docs/grupos.md` §7).
                  Wrap(
                    spacing: T.s2,
                    runSpacing: T.s2,
                    children: [
                      // A un menor, sin fiesta ni after (`core/menores.dart`).
                      for (final m in moodsPara(adulto: esAdultoConfirmado(ref.watch(meProvider).value)))
                        GestureDetector(
                          onTap: () => setState(() => _mood = m),
                          child: Opacity(
                            opacity: _mood == m ? 1 : 0.45,
                            child: MoodChipSmall(m),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20,
                  20 + MediaQuery.of(context).viewInsets.bottom),
              child: PrimaryButton(
                _enviando ? txt.creando : txt.crear,
                loading: _enviando,
                onTap: _fallo == null && !_enviando ? _crear : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

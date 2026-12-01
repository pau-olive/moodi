/// **Info. del grupo** — identidad arriba, acciones, y luego los ajustes.
///
/// El dueño la pidió con una referencia delante (WhatsApp) y una flecha desde la
/// tira de caras: «al pulsar este perfil se ha de ver esto». Antes esta pantalla
/// empezaba por una lista de ajustes, que es lo que hace que un grupo no se
/// sienta como un sitio: **un grupo tiene identidad, y la identidad va primero**.
///
/// El orden es el de la referencia y **sólo el orden**: foto grande, nombre,
/// «Grupo · N», las dos acciones redondas, la descripción, y los ajustes. Lo que
/// aquí no existe **no se pinta**: nada de «Archivos, enlaces y documentos»
/// (depende de la decisión de las fotos en grupos, que es del dueño) ni de
/// «Mensajes destacados» (cajón 3). Tres secciones vacías prometiendo algo que
/// no hay es peor que la lista de antes.
///
/// **No esconde nada a quien no manda.** Ve la misma pantalla, con la misma
/// información —quién es la creadora, quién administra— y sin los botones que no
/// le tocan. Esconder la información hace que el grupo parezca arbitrario
/// («¿por qué me ha echado ése?»); enseñar quién manda es lo que permite
/// entender lo que pasa.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../core/grupos.dart';
import '../core/grupos_textos.dart';
import '../core/moderacion.dart';
import '../core/mood.dart';
import '../core/tokens.dart';
import '../core/widgets.dart';
import '../data/grupos_repo.dart';
import '../state.dart';
import '../widgets/grupo_fila.dart';
import 'grupos_nuevo.dart';

/// Lo que esta pantalla devuelve al cerrarse. `buscar` lo entiende el hilo, que
/// enciende su buscador: el buscador vive allí (busca sobre los mensajes que esa
/// pantalla ya tiene cargados) y duplicarlo aquí sería escribir otro.
const String kGrupoPideBuscar = 'buscar';

class GrupoAjustesScreen extends ConsumerStatefulWidget {
  const GrupoAjustesScreen(this.grupoId, {super.key});

  final String grupoId;

  @override
  ConsumerState<GrupoAjustesScreen> createState() => _GrupoAjustesScreenState();
}

class _GrupoAjustesScreenState extends ConsumerState<GrupoAjustesScreen> {
  bool _denunciado = false;

  // ── Renombrar y describir, en su sitio ────────────────────────────────
  //
  // Los dos se editan EN LA PROPIA FILA, no en una pantalla aparte: son un campo
  // de texto cada uno y mandar a otra pantalla para escribir catorce caracteres
  // es de las cosas que hacen que cambiar el nombre dé pereza.

  Future<void> _editaTexto({
    required TextosGrupos txt,
    required String titulo,
    required String valor,
    required int tope,
    required Future<void> Function(String) guardar,
    required String? Function(String) revisa,
    bool multilinea = false,
  }) async {
    final c = TextEditingController(text: valor);
    String? error;
    final nuevo = await showDialog<String>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, setDlg) => AlertDialog(
          backgroundColor: T.white,
          title: Text(titulo, style: T.heading),
          content: TextField(
            controller: c,
            autofocus: true,
            minLines: multilinea ? 3 : 1,
            maxLines: multilinea ? 5 : 1,
            style: T.body,
            inputFormatters: [LengthLimitingTextInputFormatter(tope)],
            decoration: InputDecoration(
              errorText: error,
              errorStyle: T.caption.copyWith(color: T.danger),
            ),
            onChanged: (_) => setDlg(() => error = null),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(d).pop(),
                child: Text(txt.rechazar, style: T.label)),
            TextButton(
              onPressed: () {
                final e = revisa(c.text);
                if (e != null) { setDlg(() => error = e); return; }
                Navigator.of(d).pop(c.text.trim());
              },
              child: Text(txt.guardar, style: T.label.copyWith(color: T.pink)),
            ),
          ],
        ),
      ),
    );
    c.dispose();
    if (nuevo == null || !mounted) return;
    try {
      await guardar(nuevo);
    } catch (_) {
      // El servidor vuelve a revisarlo y puede denegarlo por algo que la
      // pantalla no vio: las listas del filtro se amplían sin recompilar la app.
      // No se dice cuál era la palabra — dar la palabra prohibida es dar el
      // manual de evasión.
      if (mounted) showToast(context, txt.errGeneral);
    }
  }

  Future<void> _foto(TextosGrupos txt, Grupo? g) async {
    final quitar = (g?.fotoUrl ?? '').isNotEmpty;
    final que = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (c) => SafeArea(
        top: false,
        child: Container(
          decoration: const BoxDecoration(
            color: T.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(T.rXl)),
          ),
          padding: const EdgeInsets.symmetric(vertical: T.s4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_outlined, color: T.ink),
                title: Text(txt.cambiarFoto, style: T.body),
                onTap: () => Navigator.of(c).pop('elegir'),
              ),
              if (quitar)
                ListTile(
                  leading: const Icon(Icons.delete_outline, color: T.danger),
                  title: Text(txt.quitarFoto,
                      style: T.body.copyWith(color: T.danger)),
                  onTap: () => Navigator.of(c).pop('quitar'),
                ),
            ],
          ),
        ),
      ),
    );
    if (que == null || !mounted) return;
    try {
      if (que == 'quitar') {
        await ref.read(repoProvider).ponerFotoGrupo(widget.grupoId);
        return;
      }
      final x = await ImagePicker().pickImage(
          source: ImageSource.gallery, maxWidth: 1200, imageQuality: 88);
      if (x == null) return;
      await ref.read(repoProvider).ponerFotoGrupo(
            widget.grupoId,
            bytes: await x.readAsBytes(),
            contentType: x.mimeType ?? 'image/jpeg',
          );
    } catch (_) {
      if (mounted) showToast(context, txt.errGeneral);
    }
  }

  Future<void> _expulsa(TextosGrupos txt, FichaMiembro m) async {
    final si = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: T.white,
        content: Text(txt.aExpulsar(m.name), style: T.body),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false),
              child: Text(txt.rechazar, style: T.label)),
          TextButton(onPressed: () => Navigator.of(c).pop(true),
              child: Text(txt.expulsar, style: T.label.copyWith(color: T.danger))),
        ],
      ),
    );
    if (si != true || !mounted) return;
    await ref.read(repoProvider).expulsarDeGrupo(widget.grupoId, m.uid);
    if (mounted) ref.invalidate(fichasGrupoProvider(widget.grupoId));
  }

  Future<void> _sale(TextosGrupos txt) async {
    final si = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: T.white,
        content: Text(txt.salirConfirma, style: T.body),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false),
              child: Text(txt.rechazar, style: T.label)),
          TextButton(onPressed: () => Navigator.of(c).pop(true),
              child: Text(txt.salir, style: T.label.copyWith(color: T.danger))),
        ],
      ),
    );
    if (si != true || !mounted) return;
    await ref.read(repoProvider).salirDeGrupo(widget.grupoId);
    // Dos: esta pantalla y el hilo. Salir y quedarse dentro del grupo del que
    // acabas de salir es de las cosas que hacen dudar de si ha funcionado.
    if (mounted) Navigator.of(context)..pop()..maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final txt = TextosGrupos.de(context);
    final g = ref.watch(grupoProvider(widget.grupoId)).value;
    final caras = ref.watch(fichasGrupoProvider(widget.grupoId)).value;
    final yo = ref.watch(authStateProvider).value?.uid;
    final callados = ref.watch(gruposSilenciadosProvider).value ?? const <String>{};
    final bloqueados = ref.watch(meProvider).value?.blocked ?? const <String>[];

    final mando = g?.manda(yo) ?? false;
    final soyCreadora = g?.esCreador(yo) ?? false;
    final callado = callados.contains(widget.grupoId);

    // A quien has bloqueado no sale tampoco aquí: su cara y su nombre son justo
    // lo que no quieres ver. Misma regla que en el hilo y en la tira.
    final dentro =
        (caras?.dentro ?? const <FichaMiembro>[]).where((f) => !bloqueados.contains(f.uid)).toList();
    final pend =
        (caras?.pendientes ?? const <FichaMiembro>[]).where((f) => !bloqueados.contains(f.uid)).toList();

    return Scaffold(
      backgroundColor: T.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MHeader(title: txt.infoGrupo, back: true),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 32),
                children: [
                  // ── IDENTIDAD ────────────────────────────────────────
                  const SizedBox(height: T.s3),
                  Center(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: mando ? () => _foto(txt, g) : null,
                      child: Stack(
                        children: [
                          CirculoGrupo(g?.nombre ?? '', g?.mood ?? Mood.buenRollo,
                              fotoUrl: g?.fotoUrl, size: 104),
                          // El botón de poner foto, sólo si mandas. En la
                          // referencia es una cámara sobre el círculo vacío;
                          // aquí va siempre, porque el círculo nunca está vacío
                          // —lleva la inicial sobre el color del mood— y sin la
                          // cámara no se adivina que se puede cambiar.
                          if (mando)
                            Positioned(
                              right: 2,
                              bottom: 2,
                              child: Container(
                                width: 30,
                                height: 30,
                                decoration: BoxDecoration(
                                  color: T.ink,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: T.white, width: 2),
                                ),
                                child: const Icon(Icons.photo_camera,
                                    size: 15, color: T.white),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: T.s4),

                  // El nombre, con su lápiz. `Flexible` y no `Expanded`: con un
                  // nombre corto el lápiz tiene que quedarse pegado al texto, no
                  // irse al borde de la pantalla. Y dos líneas como mucho —un
                  // titular de cuatro líneas deja de ser un titular—; un nombre
                  // largo SIN ESPACIOS se parte solo y acaba en «…», que es lo
                  // correcto y está comprobado con `drtyfugijkopñl`.
                  Padding(
                    padding: T.screenPad,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Flexible(
                          child: Text(
                            txt.tituloDe(g?.nombre ?? ''),
                            style: T.title,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (mando) ...[
                          const SizedBox(width: T.s2),
                          _Lapiz(onTap: () => _editaTexto(
                                txt: txt,
                                titulo: txt.nombreDelGrupo,
                                valor: g?.nombre ?? '',
                                tope: kGrupoNombreMaxLen,
                                revisa: (v) {
                                  final f = revisaNombreGrupo(v);
                                  return f == null ? null : txt.falloNombre(f);
                                },
                                guardar: (v) => ref
                                    .read(repoProvider)
                                    .renombrarGrupo(widget.grupoId, v),
                              )),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Center(
                    child: Text(txt.subtitulo(dentro.length, pend.length),
                        style: T.caption),
                  ),
                  const SizedBox(height: T.s5),

                  // ── LAS DOS ACCIONES ─────────────────────────────────
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (mando)
                        _AccionRedonda(
                          icono: Icons.person_add_alt,
                          etiqueta: txt.anadir,
                          onTap: () => Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => ElegirGenteScreen(
                              grupoId: widget.grupoId,
                              yaDentro: {
                                for (final m in [...dentro, ...pend]) m.uid,
                              },
                            ),
                          )),
                        ),
                      // Buscar NO se implementa aquí: se le pide al hilo, que es
                      // donde vive el buscador (sobre los mensajes que ya tiene
                      // cargados, sin estrenar consulta). Duplicarlo sería
                      // escribir otro buscador.
                      _AccionRedonda(
                        icono: Icons.search,
                        etiqueta: txt.buscar,
                        onTap: () => Navigator.of(context).pop(kGrupoPideBuscar),
                      ),
                    ],
                  ),
                  const SizedBox(height: T.s5),

                  // ── DESCRIPCIÓN ──────────────────────────────────────
                  Padding(
                    padding: T.screenPad,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: (g?.descripcion ?? '').isEmpty
                              // Vacía: si mandas, la invitación a escribirla, en
                              // color de enlace como en la referencia. Si no
                              // mandas, no se pinta nada — una fila que dice
                              // «no hay descripción» es una fila que no dice
                              // nada.
                              ? (mando
                                  ? Text(txt.anadirDescripcion,
                                      style: T.body.copyWith(color: T.pink))
                                  : const SizedBox.shrink())
                              : Text(g!.descripcion, style: T.body),
                        ),
                        if (mando) ...[
                          const SizedBox(width: T.s2),
                          _Lapiz(onTap: () => _editaTexto(
                                txt: txt,
                                titulo: txt.descripcion,
                                valor: g?.descripcion ?? '',
                                tope: kGrupoDescripcionMaxLen,
                                multilinea: true,
                                revisa: (v) {
                                  final t = v.trim();
                                  if (t.length > kGrupoDescripcionMaxLen) {
                                    return txt.errDescLarga;
                                  }
                                  if (t.contains('@')) return txt.errDescArroba;
                                  if (t.isNotEmpty && !revisaTexto(t).publicable) {
                                    return txt.errMalsonante;
                                  }
                                  return null;
                                },
                                guardar: (v) => ref
                                    .read(repoProvider)
                                    .ponerDescripcionGrupo(widget.grupoId, v),
                              )),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: T.s4),
                  const _Raya(),

                  // ── NOTIFICACIONES ───────────────────────────────────
                  //
                  // Con su estado debajo, como en la referencia, en vez de un
                  // interruptor suelto: «Silenciadas siempre» dice lo que pasa;
                  // un interruptor a medio camino hay que interpretarlo.
                  _Fila(
                    icono: callado
                        ? Icons.notifications_off_outlined
                        : Icons.notifications_none,
                    titulo: txt.notificaciones,
                    pie: callado ? txt.silenciadasSiempre : txt.activadas,
                    onTap: () => ref
                        .read(repoProvider)
                        .silenciarGrupo(widget.grupoId, !callado),
                  ),
                  const _Raya(),

                  // ── QUIÉN ESTÁ ───────────────────────────────────────
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, T.s4, 20, T.s2),
                    child: Overline(txt.quienManda),
                  ),
                  if (caras == null)
                    ...List.generate(3, (_) => const RowSkeleton())
                  else ...[
                    for (final m in dentro)
                      Padding(
                        padding: T.screenPad,
                        child: _FilaMiembro(
                          m: m,
                          txt: txt,
                          puedeExpulsar: mando &&
                              m.uid != yo &&
                              !m.esCreador &&
                              (soyCreadora || !m.esAdmin),
                          puedeHacerAdmin: mando && !m.esAdmin && !m.esCreador,
                          puedeQuitarAdmin: soyCreadora && m.esAdmin,
                          onExpulsar: () => _expulsa(txt, m),
                          onAdmin: () async {
                            await ref.read(repoProvider)
                                .nombrarAdminGrupo(widget.grupoId, m.uid);
                            if (mounted) {
                              ref.invalidate(fichasGrupoProvider(widget.grupoId));
                            }
                          },
                          onQuitarAdmin: () async {
                            await ref.read(repoProvider)
                                .quitarAdminGrupo(widget.grupoId, m.uid);
                            if (mounted) {
                              ref.invalidate(fichasGrupoProvider(widget.grupoId));
                            }
                          },
                        ),
                      ),
                    for (final m in pend)
                      Padding(
                        padding: T.screenPad,
                        child: Opacity(
                          opacity: 0.45,
                          child: _FilaMiembro(m: m, txt: txt, pendiente: true),
                        ),
                      ),
                  ],

                  const SizedBox(height: T.s5),
                  Padding(
                    padding: T.screenPad,
                    child: Column(
                      children: [
                        GhostButton(txt.salir,
                            color: T.danger, onTap: () => _sale(txt)),
                        // Denunciar no lo ve quien creó el grupo: la regla de
                        // `reports` exige `targetUser != uid()`, así que sería
                        // un botón que siempre falla.
                        if (g != null && !soyCreadora) ...[
                          const SizedBox(height: T.s3),
                          GhostButton(
                              _denunciado ? txt.denunciado : txt.denunciar,
                              onTap: _denunciado
                                  ? null
                                  : () async {
                                      await ref
                                          .read(repoProvider)
                                          .denunciarGrupo(widget.grupoId, g.creador);
                                      if (mounted) {
                                        setState(() => _denunciado = true);
                                      }
                                    }),
                        ],
                      ],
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

class _Lapiz extends StatelessWidget {
  const _Lapiz({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: const SizedBox(
            width: T.touchMin,
            height: T.touchMin,
            child: Icon(Icons.edit_outlined, size: 20, color: T.gray500),
          ),
        ),
      );
}

class _AccionRedonda extends StatelessWidget {
  const _AccionRedonda(
      {required this.icono, required this.etiqueta, required this.onTap});

  final IconData icono;
  final String etiqueta;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: etiqueta,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: T.s4),
            child: Column(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration:
                      const BoxDecoration(color: T.gray100, shape: BoxShape.circle),
                  child: Icon(icono, size: 22, color: T.ink),
                ),
                const SizedBox(height: 6),
                Text(etiqueta, style: T.caption),
              ],
            ),
          ),
        ),
      );
}

class _Raya extends StatelessWidget {
  const _Raya();

  @override
  Widget build(BuildContext context) => Container(
        height: 1,
        margin: const EdgeInsets.symmetric(vertical: T.s2),
        color: T.gray100,
      );
}

class _Fila extends StatelessWidget {
  const _Fila(
      {required this.icono,
      required this.titulo,
      required this.pie,
      required this.onTap});

  final IconData icono;
  final String titulo, pie;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: titulo,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            child: Row(
              children: [
                Icon(icono, size: 22, color: T.gray700),
                const SizedBox(width: T.s4),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(titulo, style: T.body.copyWith(fontSize: 15)),
                      const SizedBox(height: 2),
                      Text(pie, style: T.caption),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class _FilaMiembro extends StatelessWidget {
  const _FilaMiembro({
    required this.m,
    required this.txt,
    this.pendiente = false,
    this.puedeExpulsar = false,
    this.puedeHacerAdmin = false,
    this.puedeQuitarAdmin = false,
    this.onExpulsar,
    this.onAdmin,
    this.onQuitarAdmin,
  });

  final FichaMiembro m;
  final TextosGrupos txt;
  final bool pendiente, puedeExpulsar, puedeHacerAdmin, puedeQuitarAdmin;
  final VoidCallback? onExpulsar, onAdmin, onQuitarAdmin;

  @override
  Widget build(BuildContext context) {
    final papel = pendiente
        ? txt.esperando
        : m.esCreador
            ? txt.creadora
            : m.esAdmin
                ? txt.admin
                : '';
    final hayMenu = puedeExpulsar || puedeHacerAdmin || puedeQuitarAdmin;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Stack(
            children: [
              MAvatar(m.name, photoUrl: m.photoUrl, mood: m.mood, size: 44),
              if (pendiente)
                const Positioned(
                  right: 0, bottom: 0,
                  child: Icon(Icons.schedule, size: 14, color: T.gray700),
                ),
            ],
          ),
          const SizedBox(width: T.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(m.name, style: T.label, maxLines: 1, overflow: TextOverflow.ellipsis),
                if (papel.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(papel, style: T.caption),
                ],
              ],
            ),
          ),
          if (hayMenu)
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_horiz, size: 20, color: T.gray500),
              color: T.white,
              onSelected: (v) => switch (v) {
                'admin' => onAdmin?.call(),
                'quitar' => onQuitarAdmin?.call(),
                'expulsar' => onExpulsar?.call(),
                _ => null,
              },
              itemBuilder: (_) => [
                if (puedeHacerAdmin)
                  PopupMenuItem(value: 'admin', child: Text(txt.hacerAdmin, style: T.body)),
                if (puedeQuitarAdmin)
                  PopupMenuItem(value: 'quitar', child: Text(txt.quitarAdmin, style: T.body)),
                if (puedeExpulsar)
                  PopupMenuItem(
                    value: 'expulsar',
                    child: Text(txt.expulsar, style: T.body.copyWith(color: T.danger)),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

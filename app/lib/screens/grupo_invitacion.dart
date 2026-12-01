/// **La invitación a un grupo, abierta: identidad arriba, decisión abajo.**
///
/// El dueño lo pidió así: *«esto te ha de salir el grupo en chats y abajo poner
/// aceptar o no»*. Es el patrón de WhatsApp y Telegram, y es mejor que una
/// tarjeta con dos botones por una razón concreta: **te deja ver dónde te están
/// metiendo antes de decidir**.
///
/// ── QUÉ SE VE ANTES DE ACEPTAR, Y QUÉ NO ────────────────────────────────
///
/// **La identidad sí. Los mensajes no.** Y no es una decisión de esta pantalla:
/// las reglas cierran `grupos/{g}` **y sus mensajes** a los miembros
/// (`esMiembro`, que es un `exists` sobre `miembrosGrupo`), y quien tiene una
/// invitación no lo es. Aunque esta pantalla quisiera pintarlos, el servidor los
/// deniega — comprobado en `qa/grupos-invitacion.mjs`.
///
/// Si se leyeran, **cualquiera podría leer un grupo entero invitándose y sin
/// entrar nunca**, y eso convertiría la invitación en una mirilla.
///
/// Entonces, ¿de dónde sale lo que se ve? De **copias selladas por el servidor
/// dentro de la propia invitación** (nombre, mood, foto, descripción, cuántos
/// son, quién te invita). Mismo patrón que `autorPrivado` en las fotos.
///
/// ── Y «QUIÉN HAY DENTRO» ────────────────────────────────────────────────
///
/// Sólo **los que ya conoces** (`conocidosEnGrupo`): la intersección con tus
/// seguidos, tus seguidores y tus chats. La lista entera de miembros **no se
/// reparte a quien no está dentro** —es lo que evita todo el §5.1— y además no
/// haría falta: para decidir si entras, lo que importa es si está gente tuya.
/// De un grupo de treinta con un conocido, sabrás que está ese uno.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/grupos.dart';
import '../core/grupos_textos.dart';
import '../core/tokens.dart';
import '../core/widgets.dart';
import '../data/grupos_repo.dart';
import '../state.dart';
import '../widgets/grupo_fila.dart';
import 'grupo.dart';

class GrupoInvitacionScreen extends ConsumerStatefulWidget {
  const GrupoInvitacionScreen(this.grupoId, {super.key});

  final String grupoId;

  @override
  ConsumerState<GrupoInvitacionScreen> createState() =>
      _GrupoInvitacionScreenState();
}

class _GrupoInvitacionScreenState extends ConsumerState<GrupoInvitacionScreen> {
  bool _enviando = false;

  Future<void> _acepta(InvitacionGrupo inv) async {
    setState(() => _enviando = true);
    try {
      await ref.read(repoProvider).aceptarInvitacionGrupo(inv.grupoId);
      if (!mounted) return;
      // Se entra al grupo directamente: aceptar y quedarse mirando la misma
      // pantalla haría dudar de si ha pasado algo.
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => GrupoScreen(inv.grupoId)),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _enviando = false);
      showToast(context, TextosGrupos.de(context).errGeneral);
    }
  }

  Future<void> _rechaza(InvitacionGrupo inv) async {
    setState(() => _enviando = true);
    await ref.read(repoProvider).rechazarInvitacionGrupo(inv.grupoId);
    if (mounted) Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final txt = TextosGrupos.de(context);
    final todas = ref.watch(invitacionesGrupoProvider).value;
    final inv = todas?.where((i) => i.grupoId == widget.grupoId).firstOrNull;
    final conocidos = ref.watch(conocidosGrupoProvider(widget.grupoId)).value;

    // La invitación ha desaparecido mientras mirabas: o la has contestado desde
    // otro sitio, o quien invitó la retiró. Se sale, en vez de dejar una
    // pantalla con datos de algo que ya no existe.
    if (todas != null && inv == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).maybePop();
      });
    }

    return Scaffold(
      backgroundColor: T.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MHeader(title: txt.infoGrupo, back: true),
            Expanded(
              child: inv == null
                  ? ListView(
                      padding: T.screenPad,
                      children: List.generate(3, (_) => const RowSkeleton()))
                  : ListView(
                      padding: const EdgeInsets.only(bottom: 24),
                      children: [
                        // ── IDENTIDAD, el mismo idioma visual que «Info. del
                        // grupo»: si las dos pantallas hablan del mismo sitio,
                        // tienen que verse igual.
                        const SizedBox(height: T.s3),
                        Center(
                          child: CirculoGrupo(inv.nombre, inv.mood,
                              fotoUrl: inv.fotoUrl, size: 104),
                        ),
                        const SizedBox(height: T.s4),
                        Padding(
                          padding: T.screenPad,
                          child: Text(txt.tituloDe(inv.nombre),
                              style: T.title,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis),
                        ),
                        const SizedBox(height: 4),
                        Center(
                          child: Text(
                            '${txt.etiquetaGrupo} · ${txt.cuantos(inv.miembrosCount)}',
                            style: T.caption,
                          ),
                        ),
                        const SizedBox(height: T.s3),
                        // Quién te invita, que es la mitad de la decisión.
                        if (inv.deNombre.isNotEmpty)
                          Center(
                            child: Text(txt.invita(inv.deNombre),
                                style: T.label.copyWith(
                                    fontSize: 15, color: T.pinkOn)),
                          ),
                        if (inv.descripcion.isNotEmpty) ...[
                          const SizedBox(height: T.s5),
                          Padding(
                            padding: T.screenPad,
                            child: Text(inv.descripcion,
                                style: T.body, textAlign: TextAlign.center),
                          ),
                        ],

                        // ── A QUIÉN CONOCES. Es lo que más cambia la decisión.
                        if (conocidos != null && conocidos.caras.isNotEmpty) ...[
                          const SizedBox(height: T.s5),
                          Padding(
                            padding: T.screenPad,
                            child: Column(
                              children: [
                                Wrap(
                                  alignment: WrapAlignment.center,
                                  spacing: 6,
                                  children: [
                                    for (final f in conocidos.caras)
                                      MAvatar(f.name,
                                          photoUrl: f.photoUrl,
                                          mood: f.mood,
                                          size: 40),
                                  ],
                                ),
                                const SizedBox(height: T.s2),
                                Text(
                                  txt.conoces(
                                      [for (final f in conocidos.caras) f.name],
                                      conocidos.total),
                                  style: T.caption,
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                        ],

                        const SizedBox(height: T.s6),
                        // ── POR QUÉ NO HAY MENSAJES. Se dice, en vez de dejar
                        // un hueco: una pantalla vacía se lee como que algo
                        // falla, y aquí no falla nada — es la promesa.
                        Padding(
                          padding: T.screenPad,
                          child: Container(
                            padding: const EdgeInsets.all(T.s3),
                            decoration: BoxDecoration(
                              color: T.gray50,
                              borderRadius: BorderRadius.circular(T.rMd),
                            ),
                            child: Column(
                              children: [
                                const Icon(Icons.lock_outline,
                                    size: 20, color: T.gray500),
                                const SizedBox(height: T.s2),
                                Text(txt.sinMensajesAun,
                                    style: T.label.copyWith(fontSize: 14),
                                    textAlign: TextAlign.center),
                                const SizedBox(height: 2),
                                Text(txt.sinMensajesAunPie,
                                    style: T.caption,
                                    textAlign: TextAlign.center),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
            ),

            // ── LA DECISIÓN, ABAJO Y EN EL SITIO DEL COMPOSITOR.
            //
            // Exactamente donde estaría la caja de escribir si ya estuvieras
            // dentro: es lo que hace que se lea como «esto es lo que puedes
            // hacer aquí ahora». Y el aviso de siempre encima, porque unirse se
            // ve — se dice antes de entrar, no después.
            if (inv != null)
              Padding(
                padding: EdgeInsets.fromLTRB(
                    20, T.s2, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
                child: Column(
                  children: [
                    Text(txt.avisoSeVeQueEstas,
                        style: T.caption, textAlign: TextAlign.center),
                    const SizedBox(height: T.s3),
                    Row(
                      children: [
                        Expanded(
                          child: GhostButton(txt.rechazar,
                              onTap: _enviando ? null : () => _rechaza(inv)),
                        ),
                        const SizedBox(width: T.s3),
                        Expanded(
                          child: PrimaryButton(txt.aceptar,
                              loading: _enviando,
                              color: inv.mood.solid,
                              onTap: _enviando ? null : () => _acepta(inv)),
                        ),
                      ],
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

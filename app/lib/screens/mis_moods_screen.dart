import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/i18n.dart';
import '../core/mis_moods.dart';
import '../core/mood.dart';
import '../core/tokens.dart';
import '../core/widgets.dart';
import '../state.dart';
import 'crear_mood.dart';
import 'elegir_mood.dart';
import 'home.dart' show DottedBorderPill, TarjetaCrearMood, guardaMoodPropio;

/// Abre el creador y **pone** lo que salga. Es el mismo gesto en los tres
/// sitios donde se entra a componer un mood desde aquí (la tarjeta de Home, la
/// pastilla del final de la fila y el botón de la pantalla), así que vive una
/// sola vez.
Future<void> creaYPonMoodPropio(BuildContext context, WidgetRef ref, Mood? activo) async {
  final creado = await showCrearMoodSheet(context, base: activo);
  if (creado == null || !context.mounted) return;
  await guardaMoodPropio(context, ref, creado, activo);
}

/// **MIS MOODS** en Home: la fila de los moods que te has inventado tú.
///
/// ── Qué sustituye ────────────────────────────────────────────────────────
/// A la tarjeta "Crea tu mood". Esa tarjeta es la **puerta para el primero**:
/// grande, con el degradado de marca y una bola dentro, porque sin ningún mood
/// propio guardado no hay nada que enseñar y lo único que toca es invitar a
/// componer uno. En cuanto hay uno guardado deja de tener sentido: lo que se
/// quiere entonces no es "crea tu mood" otra vez, es **volver a ponerte el que
/// ya hiciste**. Así que este widget decide solo:
///
///  · cajón vacío → la tarjeta, igual que siempre;
///  · con moods   → esta fila, y la tarjeta desaparece de Home.
///
/// ── Por qué se parece a "Moods destacados" ───────────────────────────────
/// Porque es lo mismo con otro origen: una fila de pastillas que se tocan para
/// ponerte algo. Misma cabecera de rótulo, misma altura, mismo scroll
/// horizontal y el mismo check en la que llevas puesta. Lo que cambia a la
/// derecha del rótulo: allí hay una etiqueta, aquí una **flecha** que abre la
/// pantalla con todos.
///
/// ── El creador no se pierde ──────────────────────────────────────────────
/// Con la tarjeta fuera, componer un mood tiene que seguir estando a la vista:
/// la fila **acaba siempre** en una pastilla punteada "Crea tu mood" —el mismo
/// sitio que ocupa "+ Otro" en la fila de destacados—, y la pantalla de detrás
/// de la flecha abre con la tarjeta entera arriba del todo.
class FilaMisMoods extends ConsumerWidget {
  const FilaMisMoods({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.t;
    final lista = ref.watch(misMoodsProvider).value ?? const <MoodGuardado>[];
    final me = ref.watch(meProvider).value;
    final activo = me?.activeMood;
    final puesto = me?.activeMoodPropio;

    // Sin ningún mood propio, la puerta de siempre. Es el único estado en el
    // que la tarjeta sale en Home.
    if (lista.isEmpty) {
      return TarjetaCrearMood(onTap: () => creaYPonMoodPropio(context, ref, activo));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(child: Overline(t.misMoodsTitle)),
            // La flecha. Área de toque de 32 px aunque el icono mida 18: es el
            // único acceso a la pantalla de todos y estaba pidiendo fallarse.
            Semantics(
              button: true,
              // `container: true` a propósito: sin él, `Semantics` no crea nodo
              // propio sino que ANOTA al de arriba, y la fila entera —rótulo,
              // flecha y chips— salía como un único botón de 380x76. Un lector
              // de pantalla leía "MIS MOODS Mis moods" de una tacada y la
              // flecha no se podía enfocar ni pulsar por separado.
              container: true,
              label: t.misMoodsTitle,
              child: GestureDetector(
                key: const Key('mis-moods-todos'),
                behavior: HitTestBehavior.opaque,
                // A "Elige tu mood", que es la pantalla de la maqueta: ahí
                // están tus moods, el buscador del catálogo, los que se llevan
                // cerca y el creador. La de sólo-los-tuyos (`MisMoodsScreen`)
                // sigue existiendo para BORRAR, y se llega por su "Ver todo".
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const ElegirMoodScreen()),
                ),
                child: const SizedBox(
                  width: 32,
                  height: 24,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Icon(Icons.arrow_forward, size: 18, color: T.pinkOn),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: T.s2),
        SizedBox(
          height: 44,
          child: ListView(
            key: const Key('fila-mis-moods'),
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.zero,
            children: [
              // La puerta al creador, la PRIMERA de la tira.
              //
              // Iba la última —el sitio de "+ Otro" en destacados—, y con
              // cuatro moods guardados quedaba fuera de la pantalla: en la
              // auditoría del 21-ago salía cortada a 32 px de ancho. Una tira
              // horizontal no encoge lo que no cabe, lo deja detrás del borde,
              // así que "el último" significa "invisible en cuanto haya
              // unos cuantos". Y este botón no puede desaparecer nunca: ya se
              // escondió una vez y costó tres rondas dar con él.
              Center(
                child: GestureDetector(
                  key: const Key('fila-mis-moods-crear'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => creaYPonMoodPropio(context, ref, activo),
                  child: DottedBorderPill(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.add, size: 14, color: T.pinkOn),
                        const SizedBox(width: 4),
                        Text(t.createMoodTitle, style: T.caption.copyWith(color: T.gray700)),
                      ],
                    ),
                  ),
                ),
              ),
              for (final g in lista)
                Padding(
                  padding: const EdgeInsets.only(right: T.s2),
                  child: Center(
                    child: ChipMoodPropio(
                      key: Key('fila-mi-mood-${g.id}'),
                      emoji: g.mood.emoji,
                      texto: g.mood.texto,
                      base: g.mood.base,
                      comp: g.mood.comp,
                      activo: mismoMoodPropio(puesto, g.mood),
                      // Aquí NO se borra: un aspa en la fila de Home, a 6 px
                      // del texto y con el scroll de por medio, es un borrado
                      // por accidente esperando a pasar. Borrar es cosa de la
                      // pantalla de detrás de la flecha, que tiene sitio.
                      onTap: () => guardaMoodPropio(context, ref, g.mood, activo),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// La pantalla de **todos** tus moods, detrás de la flecha de Home.
///
/// La fila de Home enseña los que caben de un vistazo; aquí están los veinte,
/// en rejilla, sin scroll horizontal. Y aquí es donde se hacen las dos cosas
/// que no caben en una fila: **borrar** los que sobran (con su confirmación) y
/// **componer** uno nuevo, con la tarjeta arriba del todo — que es donde va a
/// buscarla quien ya no la tiene en Home.
class MisMoodsScreen extends ConsumerWidget {
  const MisMoodsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.t;
    final lista = ref.watch(misMoodsProvider).value ?? const <MoodGuardado>[];
    final me = ref.watch(meProvider).value;
    final activo = me?.activeMood;
    final puesto = me?.activeMoodPropio;

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MHeader(
              back: true,
              title: t.misMoodsTitle,
              titleStyle: T.title.copyWith(fontSize: 24, fontWeight: FontWeight.w700),
              actions: [
                // El contador del cajón. Aquí sí: en esta pantalla se borra, y
                // saber cuántos caben es lo que hace entender por qué.
                Text(t.misMoodsCount(lista.length, kMisMoodsMax), style: T.caption),
              ],
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: [
                  // Arriba del todo y siempre: es la lección del 14-ago. Si la
                  // tarjeta se va de Home, tiene que estar entera aquí.
                  TarjetaCrearMood(onTap: () => creaYPonMoodPropio(context, ref, activo)),
                  const SizedBox(height: T.s5),
                  if (lista.isEmpty)
                    // Sólo se llega aquí borrándolos todos: la flecha no existe
                    // con el cajón vacío. Aun así hay que decir algo, y no una
                    // pantalla en blanco debajo de la tarjeta.
                    Padding(
                      padding: const EdgeInsets.only(top: T.s6),
                      child: EmptyState(
                        icon: Icons.mood,
                        title: t.createMoodTitle,
                        body: t.misMoodsSaveHint,
                      ),
                    )
                  else ...[
                    Overline(t.misMoodsTitle),
                    const SizedBox(height: T.s3),
                    Wrap(
                      spacing: T.s2,
                      runSpacing: T.s2,
                      children: [
                        for (final g in lista)
                          ChipMoodPropio(
                            key: Key('todos-mi-mood-${g.id}'),
                            emoji: g.mood.emoji,
                            texto: g.mood.texto,
                            base: g.mood.base,
                            comp: g.mood.comp,
                            activo: mismoMoodPropio(puesto, g.mood),
                            // Tocar lo pone; el aspa lo borra. Se queda en la
                            // pantalla a propósito: el check se mueve al que
                            // acabas de tocar y se ve que ha pasado algo, sin
                            // tener que volver a Home a comprobarlo.
                            onTap: () => guardaMoodPropio(context, ref, g.mood, activo),
                            onQuitar: () => confirmaBorrarMiMood(context, ref, g),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

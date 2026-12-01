import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/estados.dart';
import '../core/menores.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/mood.dart';
import '../core/mood_propio.dart';
import '../core/tokens.dart';
import '../core/widgets.dart';
import '../state.dart';
import 'crear_mood.dart';
import '../core/uso_moods.dart';
import 'home.dart' show DottedBorderPill, aplicaEstado, guardaMoodPropio, showEstadosSheet;

/// Un estado destacado y **cuánta gente de tu alrededor lo lleva puesta ahora**.
typedef EstadoDestacado = ({Estado estado, int cuantos});

/// Qué es "destacado" en Home.
///
/// **Los estados que más lleva puestos ahora mismo la gente que tienes cerca.**
/// No una lista fija: lo que se lleva en tu calle un viernes a la una no es lo
/// mismo que un martes a las ocho, y ese es justamente el dato que hace que la
/// fila valga para algo — enseña el ambiente y da un atajo para sumarte a él.
/// Los datos ya están en memoria (`nearbyProvider`), así que no cuesta ni una
/// consulta más.
///
/// La selección fija (`estadosDestacados`, los cinco de `extraMoods`) se queda
/// de **respaldo**, no de norma: sin mood, sin ubicación o sin nadie alrededor
/// con estado puesto no hay nada que contar, y una fila vacía sería peor que
/// una fila arbitraria. `enVivo` dice cuál de las dos se está enseñando, y la
/// pantalla lo pone por escrito: una fila que a veces mide el ambiente y a
/// veces no, sin decir cuándo, se lee como que miente la mitad de las veces.
///
/// Privacidad: sólo se cuenta a gente que ya puedes ver, y su estado ya sale en
/// su ficha. Aun así el número **sólo se enseña a partir de dos**: con uno, la
/// cifra ata una frase a la única persona que la lleva, y eso es señalar.
final moodsDestacadosProvider = Provider<({List<EstadoDestacado> lista, bool enVivo})>((ref) {
  final cerca = ref.watch(nearbyProvider).value ?? const <NearbyUser>[];
  // Un menor no ve destacados de fiesta/after ni con alcohol (`core/menores.dart`).
  final adulto = esAdultoConfirmado(ref.watch(meProvider).value);

  final cuenta = <String, int>{};
  for (final p in cerca) {
    if (p.estadoTexto.isEmpty) continue;
    cuenta[p.estadoTexto] = (cuenta[p.estadoTexto] ?? 0) + 1;
  }

  final vivos = <EstadoDestacado>[];
  for (final e in cuenta.entries) {
    final estado = estadoPorTexto(e.key);
    // Un estado que ya no está en el catálogo (frase vieja) no se pinta: no
    // tiene mood del que heredar color y no se podría aplicar.
    if (estado != null && estadoApto(estado, adulto: adulto)) vivos.add((estado: estado, cuantos: e.value));
  }
  vivos.sort((a, b) => b.cuantos.compareTo(a.cuantos));

  if (vivos.isNotEmpty) return (lista: vivos.take(6).toList(), enVivo: true);
  return (
    lista: [
      for (final e in estadosDestacados)
        if (estadoApto(e, adulto: adulto)) (estado: e, cuantos: 0),
    ],
    enVivo: false,
  );
});

/// Sección **MOODS DESTACADOS** de Home (antes "Más moods").
///
/// Deja de ser una fila más: tiene cabecera con su porqué, las píldoras van con
/// el color de su mood —no en gris— y cada una dice cuánta gente lo lleva. Lo
/// que sigue igual es el final de la fila: el mood propio y la puerta al
/// catálogo entero, que es donde están los otros 994.
class MoodsDestacados extends ConsumerWidget {
  const MoodsDestacados({super.key, required this.activo, required this.moodActivo, required this.propio});

  final Estado? activo;
  final Mood? moodActivo;

  /// Mood inventado que lleva puesto ahora mismo, si lo hay. Va el primero de
  /// la fila, como iría el estado activo: es lo que tiene puesto.
  final MoodPropio? propio;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref.watch(moodsDestacadosProvider);

    Future<void> quita() async {
      try {
        final repo = ref.read(repoProvider);
        await repo.setEstado(null);
        await repo.setMoodPropio(null);
      } catch (_) {
        if (context.mounted) showToast(context, context.t.toastEstadoRemoveError);
      }
    }

    final act = activo;
    final mp = propio;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(child: Overline(context.t.homeFeaturedMoods)),
              Text(
                d.enVivo ? context.t.homeFeaturedLive : context.t.homeFeaturedFallback,
                style: T.caption.copyWith(fontSize: 12),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.zero,
            children: [
              // Lo que llevas puesto va primero y con su color.
              if (mp != null)
                Padding(
                  padding: const EdgeInsets.only(right: T.s2),
                  child: Center(
                    child: ChipMoodPropio(emoji: mp.emoji, texto: mp.texto, base: mp.base, comp: mp.comp, onQuitar: quita),
                  ),
                )
              else if (act != null)
                _PildoraDestacada(
                  estado: act,
                  cuantos: 0,
                  activo: true,
                  onTap: quita,
                ),
              for (final e in d.lista)
                if (e.estado.texto != act?.texto)
                  _PildoraDestacada(
                    estado: e.estado,
                    cuantos: e.cuantos,
                    activo: false,
                    onTap: () => aplicaEstado(context, ref, e.estado, moodActivo),
                  ),
              // La puerta al catálogo entero y a inventarse uno.
              GestureDetector(
                onTap: () async {
                  final elegido = await showEstadosSheet(
                    context,
                    activo: act,
                    onCrear: (m) async {
                      await guardaMoodPropio(context, ref, m, moodActivo);
                    },
                    // El mismo orden que en Home: la hoja es la misma, así que
                    // el recuento también. Se lee al abrir y se queda quieto.
                    uso: ref.read(usoMoodsProvider).value ?? const {},
                  );
                  if (elegido != null && context.mounted) {
                    await aplicaEstado(context, ref, elegido, moodActivo);
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  alignment: Alignment.center,
                  child: DottedBorderPill(
                    child: Text(context.t.homeMoodOther, style: T.caption.copyWith(color: T.gray700)),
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

/// Píldora de un estado destacado: su icono y su color, y la cifra de cuánta
/// gente lo lleva. En gris se leían todas igual y no destacaban nada.
class _PildoraDestacada extends StatelessWidget {
  const _PildoraDestacada({
    required this.estado,
    required this.cuantos,
    required this.activo,
    required this.onTap,
  });

  final Estado estado;
  final int cuantos;
  final bool activo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final m = estado.mood;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(right: T.s2),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: m.soft,
          borderRadius: T.brFull,
          // El que llevas puesto va con el borde entero; los demás, sin borde:
          // así se distingue "esto es lo tuyo" de "esto es lo que hay".
          border: Border.all(color: activo ? m.solid : Colors.transparent),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 17 y no 14. Esta pastilla cae sobre el degradado oscuro de una
            // foto, y ahí 14 px eran el peor caso de todos: el confeti de
            // Fiesta y la copa del After pierden el dibujo por debajo de 17 y
            // sobre fondo oscuro la mancha que queda ni siquiera se ve. La
            // fila mide 40 de alto, así que los tres píxeles no empujan nada.
            MoodEmoji3D(m, size: 17),
            const SizedBox(width: 6),
            Text(
              estado.texto,
              style: T.caption.copyWith(fontWeight: FontWeight.w600, color: m.on),
            ),
            // Con una sola persona no se enseña la cifra: señalaría.
            if (cuantos >= 2) ...[
              const SizedBox(width: 6),
              Text(
                context.t.homeFeaturedCount(cuantos),
                style: T.tabular(T.overline).copyWith(letterSpacing: 0, color: m.on),
              ),
            ],
            if (activo) ...[
              const SizedBox(width: 6),
              Icon(Icons.close, size: 13, color: m.on),
            ],
          ],
        ),
      ),
    );
  }
}

/// S10 · "Moods destacados · los más usados".
///
/// El board nuevo cambia la rejilla grande de seis por una fila de pastillas
/// cortas ordenadas por **cuánta gente cerca lleva cada mood**. Van los seis
/// siempre, aunque nadie use alguno: si sólo saliesen los usados, no habría
/// forma de ponerse un mood que nadie tiene, que es justo lo que hace falta
/// para estrenar uno.
class MoodsMasUsados extends ConsumerWidget {
  const MoodsMasUsados({super.key, required this.activo, required this.onPick});

  final Mood? activo;
  final void Function(Mood) onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final por = ref.watch(gentePorMoodProvider);

    // Orden estable: primero por gente, y a igualdad el orden de siempre, para
    // que la fila no baile en cada refresco.
    // A un menor, sin fiesta ni after (`core/menores.dart`).
    final moods = moodsPara(adulto: esAdultoConfirmado(ref.watch(meProvider).value));
    moods.sort((a, b) {
      final c = (por[b] ?? 0).compareTo(por[a] ?? 0);
      return c != 0 ? c : a.index.compareTo(b.index);
    });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Sólo el rótulo. El "los más usados" de la derecha se ha ido: debajo
        // de esta fila va ahora "MIS MOODS", cuya derecha lleva la flecha a la
        // pantalla de todos, y dos filas seguidas con letra pequeña a la
        // derecha —una que explica y otra que se toca— se leían igual. La que
        // sobraba era la que sólo contaba cómo está ordenada la fila, que ya se
        // ve en los números de las propias pastillas.
        Overline(context.t.homeFeaturedMoods),
        const SizedBox(height: T.s2),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.zero,
            children: [
              for (final m in moods)
                Padding(
                  padding: const EdgeInsets.only(right: T.s2),
                  child: _PastillaMood(
                    mood: m,
                    activo: activo == m,
                    // "No molestar" esconde a quien lo lleva: su contador sería
                    // siempre cero y sólo confundiría.
                    cuantos: m.hides ? 0 : (por[m] ?? 0),
                    onTap: () => onPick(m),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PastillaMood extends StatelessWidget {
  const _PastillaMood({required this.mood, required this.activo, required this.cuantos, required this.onTap});

  final Mood mood;
  final bool activo;
  final int cuantos;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final on = activo;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: on ? mood.solid : mood.soft,
          borderRadius: T.brFull,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            MoodEmoji3D(mood, size: 17),
            const SizedBox(width: 7),
            Text(
              mood.etiquetaCorta(context.t),
              style: T.label.copyWith(fontSize: 14, color: on ? T.white : mood.on),
            ),
            if (cuantos > 0) ...[
              const SizedBox(width: 7),
              Semantics(
                label: context.t.moodPeopleCount(cuantos),
                child: Text(
                  '$cuantos',
                  style: T.tabular(T.caption).copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: on ? T.white.withValues(alpha: 0.85) : mood.on,
                  ),
                ),
              ),
            ],
            if (on) ...[
              const SizedBox(width: 6),
              const Icon(Icons.check, size: 16, color: T.white),
            ],
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/i18n.dart';
import '../core/models.dart';
import '../core/fechas.dart';
import '../core/tokens.dart';
import '../data/fotos.dart' show urlFoto;
import '../core/widgets.dart';
import '../state.dart';
// La ficha de quien te ha dado el corazón. Se importa suelta (`show`) para
// dejar claro que de esa pantalla aquí no se usa nada más.
import 'nearby.dart' show PersonDetailScreen;

/// S12 · Corazones — quién te ha dado uno.
///
/// No es una pestaña: se llega sólo desde la pastilla rosa del header (Home,
/// Cerca, Radar y Perfil), que es lo que dice el handoff.
///
/// ── ESTA BANDEJA ERA ANÓNIMA Y YA NO LO ES ────────────────────────────────
/// El dueño lo pidió así: "quiero que en el panel de likes sí sepas quién te lo
/// ha dado", y el 21-ago-2026 lo remató: «el corazón dice siempre quién». Es su
/// producto y es su decisión, pero conviene saber exactamente qué cambia y qué
/// no, porque es un cambio de expectativa de privacidad y no un detalle de
/// pantalla.
///
/// QUIÉN OCULTABA: el SERVIDOR. El recibo (`heartHits`) se escribía adrede sin
/// remite; la pantalla no escondía nada, es que no le llegaba. Desde
/// `onHeartCreated` (functions/index.js) el recibo lleva `fromUser`.
///
/// Lo que NO cambia, y no puede cambiar: los corazones **ya dados** se dieron
/// bajo la promesa de que nadie sabría quién fue. Su recibo se escribió sin
/// remite justamente para eso. El dato existe en `hearts` y en `heartLedger`,
/// así que rellenarlos hacia atrás sería técnicamente posible — y por eso hay
/// que decir que se ha decidido NO hacerlo: aquéllos se siguen enseñando sin
/// nombre, pero DICIÉNDOLO. Ver `CorazonRecibido`.
///
/// Y se queda una cosa del diseño anónimo, porque sigue valiendo: la hora que
/// se ve no es la del corazón sino la de su FRANJA DE REVELADO (el cuarto de
/// hora siguiente). Con el segundo exacto bastaría recordar quién te estaba
/// mirando.
///
/// ── UNA FILA POR CORAZÓN ──────────────────────────────────────────────────
/// Ya no se agrupa nada. Ver `_secciones` para por qué el agrupado de los
/// anónimos tuvo que irse: borraba la información que el dueño venía a buscar.
///
/// TEXTOS: ya están todos en los cinco `.arb` y no queda ninguno provisional
/// aquí. `heartsEmptyBody` se reescribió —prometía anonimato y desde el
/// encargo del dueño es mentira— y `heartsAnonymityNote` se borró: era la nota
/// al pie que él mandó quitar. Los de las filas son `heartsFromRow` (con el
/// nombre dentro, para que cada idioma coloque el nombre donde le toca) y
/// `heartsAnonRow` para el que no trae remite. `heartsCountRow`,
/// `heartsLegacyRow`, `heartsBetween` y `heartsNightSummary` ya NO se usan
/// aquí: eran del agrupado.

class CorazonesScreen extends ConsumerWidget {
  const CorazonesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hits = ref.watch(heartHitsProvider).value ?? const <CorazonRecibido>[];
    final ahora = DateTime.now();
    final hoy = DateTime(ahora.year, ahora.month, ahora.day);
    final deHoy = hits.where((h) => !h.cuando.isBefore(hoy)).length;
    // Las fichas de quien ha dado un corazón, resueltas en UNA tanda para toda
    // la pantalla. No una lectura por fila: es el tope de 10 accesos por
    // consulta el que rompió la tira de historias, y esta lista puede traer
    // 500 recibos.
    final quienes = ref.watch(quienesDieronCorazonProvider).value ?? const <String, AppUser>{};

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            MHeader(
              back: true,
              title: context.t.heartsTitle,
              titleStyle: T.title.copyWith(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -0.8),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: [
                  _Hero(hoy: deHoy, total: hits.length),
                  const SizedBox(height: 22),
                  if (hits.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 28),
                      child: Column(
                        children: [
                          const Icon(Icons.favorite_border, size: 64, color: T.pink),
                          const SizedBox(height: T.s6),
                          Text(context.t.heartsEmptyTitle, style: T.title, textAlign: TextAlign.center),
                          const SizedBox(height: T.s2),
                          Text(
                            context.t.heartsEmptyBody,
                            style: T.body.copyWith(color: T.gray500),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    )
                  else
                    ..._secciones(context.t, hits, hoy, quienes),
                  // AQUÍ HABÍA UNA NOTA AL PIE y la retiró el dueño
                  // (21-ago-2026): "esto cárgatelo". Explicaba que los
                  // corazones antiguos siguen sin nombre.
                  //
                  // No vuelve, y ya no hace falta: lo que explicaba aquel
                  // párrafo lo dice ahora CADA FILA por su cuenta («Un corazón
                  // de antes, sin nombre»). La regla de esta casa es que la app
                  // no puede parecer rota por cumplir una promesa que no
                  // cuenta; contarlo en la fila la cumple sin un párrafo.
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Hero rosa ───────────────────────────────────────────────────────────
class _Hero extends StatelessWidget {
  const _Hero({required this.hoy, required this.total});

  final int hoy, total;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: T.brXl,
      child: Container(
        color: T.pink,
        child: Stack(
          children: [
            // Corazón de fondo, decorativo: sale por la esquina como en el board.
            Positioned(
              right: -30,
              bottom: -30,
              child: Icon(Icons.favorite, size: 160, color: T.white.withValues(alpha: 0.16)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$hoy',
                        style: T.tabular(T.display).copyWith(
                          fontSize: 60,
                          height: 1,
                          letterSpacing: -3,
                          color: T.white,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        context.t.heartsToday,
                        style: T.body.copyWith(fontWeight: FontWeight.w500, color: T.white.withValues(alpha: 0.95)),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$total',
                        style: T.tabular(T.title).copyWith(
                          fontSize: 26,
                          height: 1,
                          letterSpacing: -1,
                          fontWeight: FontWeight.w700,
                          color: T.white,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(context.t.heartsTotal, style: T.caption.copyWith(color: T.white.withValues(alpha: 0.85))),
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

// ── Fila de 64 ──────────────────────────────────────────────────────────
class _FilaCorazon extends ConsumerWidget {
  const _FilaCorazon({required this.texto, required this.detalle, required this.separador, this.de});

  final String texto, detalle;
  final bool separador;

  /// Quién lo dio, si consta. Con ficha se pinta su cara; sin ella, el corazón
  /// rosa de siempre — que es lo que sigue saliendo en los corazones antiguos.
  final AppUser? de;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // ── La fila LLEVA a la ficha, y la fila ENTERA ──────────────────────
    // El dueño: «he de poder pulsar y ver el perfil». No se pintaba pulsable
    // de ninguna manera.
    //
    // Sólo la de quien tiene nombre. La de los antiguos —"2 de antes, sin
    // nombre"— se queda quieta a propósito: no hay a quién llevar, y un toque
    // que no hace nada es peor que un toque que no existe. Por eso el
    // `GestureDetector` va con `onTap: null` en ese caso y no envolviendo
    // siempre.
    //
    // `behavior: HitTestBehavior.opaque` NO es de adorno: la cara es una
    // imagen de red, y mientras carga la fila es transparente — sin esto el
    // toque se cae al vacío justo en el momento en que más se pulsa, al abrir
    // la pantalla. Es el mismo fallo que ya ha mordido dos veces hoy.
    final abrir = de == null
        ? null
        : () async {
            final yo = ref.read(meProvider).value;
            if (yo == null) return;
            // La ficha completa se pide al TOCAR, no al pintar la lista: aquí
            // se tiene el `AppUser` para la cara y el nombre, pero
            // `PersonDetailScreen` quiere la persona resuelta contra mí
            // (distancia, si le sigo, si su perfil es privado). Pedirla por
            // fila serían 500 lecturas para una pantalla que casi siempre se
            // cierra sin tocar nada.
            try {
              final persona = await ref.read(repoProvider).personById(de!.uid, yo);
              if (!context.mounted) return;
              if (persona == null) {
                showToast(context, context.t.toastProfileOpenError);
                return;
              }
              await Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => PersonDetailScreen(person: persona)),
              );
            } catch (_) {
              if (context.mounted) showToast(context, context.t.toastProfileOpenError);
            }
          };

    final fila = Container(
      height: 64,
      decoration: BoxDecoration(
        border: separador ? const Border(bottom: BorderSide(color: T.gray100)) : null,
      ),
      child: Row(
        children: [
          if (de != null)
            // Sin aro: que alguien te haya dado un corazón no dice nada de si
            // tiene historias, y el aro es esa promesa.
            MAvatar(de!.name, size: 40, mood: de!.activeMood, photoUrl: urlFoto(de!.photoUrl))
          else
            Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(color: T.pinkSoft, shape: BoxShape.circle),
              alignment: Alignment.center,
              child: const Icon(Icons.favorite, size: 19, color: T.pink),
            ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  texto,
                  style: T.label.copyWith(fontWeight: FontWeight.w500),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(detalle, style: T.caption.copyWith(fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );

    if (abrir == null) return fila;
    return Semantics(
      container: true,
      button: true,
      label: texto,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: abrir,
        child: fila,
      ),
    );
  }
}

/// "hace 4 min" mientras es reciente y la hora a partir de ahí, como el board.
/// Los minutos son los de la franja de revelado, no los del corazón.
String _cuando(AppLocalizations t, DateTime d) {
  final min = DateTime.now().difference(d).inMinutes;
  if (min < 1) return t.agoNow;
  if (min < 60) return t.agoMinutes(min);
  return hhmm(d);
}

/// Lista por día, UNA FILA POR CORAZÓN.
///
/// Ya no se agrupa nada, y es una decisión del dueño (21-ago-2026): «el
/// corazón dice siempre quién». Antes los que no traían remite se juntaban en
/// una línea contada («3 de antes, sin nombre») con la franja horaria del día.
/// Aquello borraba justo lo que él quería ver —tres corazones de siete horas
/// distintas cabían en un solo renglón— y encima inventaba intervalos absurdos
/// cuando el grupo era de uno: «entre las 13:15 y las 13:15».
///
/// Ahora cada recibo tiene su fila y su HORA:
///
///   · con remite → cara, nombre y la fila lleva a su ficha;
///   · sin remite → el corazón rosa y «Un corazón de antes, sin nombre».
///
/// Los de sin remite NO son un fallo ni se pueden arreglar: son los corazones
/// que se dieron cuando el recibo se escribía a propósito sin quién lo daba.
/// El dato está en `hearts` y en `heartLedger`, así que rellenarlos hacia atrás
/// sería posible — y se ha decidido NO hacerlo, porque a quien los dio se le
/// prometió que nadie lo sabría. Lo que sí se arregla es que se CALLABAN: la
/// fila ahora lo dice con sus palabras en vez de parecer una lista rota. Ver
/// `CorazonRecibido`.
List<Widget> _secciones(
  AppLocalizations t,
  List<CorazonRecibido> hits,
  DateTime hoy,
  Map<String, AppUser> quienes,
) {
  final porDia = <DateTime, List<CorazonRecibido>>{};
  for (final h in hits) {
    porDia.putIfAbsent(DateTime(h.cuando.year, h.cuando.month, h.cuando.day), () => []).add(h);
  }
  final dias = porDia.keys.toList()..sort((a, b) => b.compareTo(a));
  final ayer = hoy.subtract(const Duration(days: 1));

  final out = <Widget>[];
  for (final dia in dias) {
    final delDia = porDia[dia]!..sort((a, b) => b.cuando.compareTo(a.cuando));
    final titulo = dia == hoy
        ? t.notificationsToday
        : dia == ayer
            ? t.notificationsEarlier
            : t.heartsDayHeading(diaSemana(t, dia.weekday), dia.day, mesDelAno(t, dia.month));

    if (out.isNotEmpty) out.add(const SizedBox(height: 18));
    out.add(Overline(titulo));

    for (var i = 0; i < delDia.length; i++) {
      final h = delDia[i];
      // Con remite Y con ficha que se haya podido leer. Si el remite está pero
      // la ficha no se pudo resolver (cuenta borrada, lectura denegada), la
      // fila cae a «sin nombre»: es lo honrado — no hay nombre que enseñar ni
      // ficha a la que llevar, y un toque que no lleva a ningún sitio es peor
      // que un toque que no existe.
      final quien = h.conRemite ? quienes[h.deUid] : null;
      out.add(_FilaCorazon(
        de: quien,
        texto: quien != null ? t.heartsFromRow(quien.name) : t.heartsAnonRow,
        // LA HORA, siempre. Nunca un intervalo: con una sola fila por corazón
        // no hay franja que resumir.
        detalle: dia == hoy ? _cuando(t, h.cuando) : hhmm(h.cuando),
        separador: i < delDia.length - 1,
      ));
    }
  }
  return out;
}

/// Las fichas de quien ha dado un corazón, en UNA tanda.
///
/// Lo importante es que NO es una lectura por fila. La bandeja puede traer 500
/// recibos y pedir la ficha de cada uno los pediría de uno en uno: es el mismo
/// error que dejó vacía la tira de historias. Se piden los uids DISTINTOS, y
/// como tope los de `Repo.fichasDe` (24), que son los que caben en pantalla sin
/// bajar.
///
/// Las reglas dejan leer esto: `users` tiene `allow get: if signedIn()`, así
/// que resolver un nombre suelto no pide permiso especial. Lo que sí está
/// cerrado es `hearts` —sólo lo lee quien lo dio—, y por eso el remite viaja
/// dentro del recibo y no se saca de ahí.
final quienesDieronCorazonProvider = FutureProvider.autoDispose<Map<String, AppUser>>((ref) async {
  final hits = ref.watch(heartHitsProvider).value ?? const <CorazonRecibido>[];
  final uids = <String>{for (final h in hits) if (h.conRemite) h.deUid!};
  if (uids.isEmpty) return const {};
  return ref.watch(repoProvider).fichasDe(uids);
});

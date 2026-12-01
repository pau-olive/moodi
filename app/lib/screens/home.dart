import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/emoji_builder.dart';
import '../core/estados.dart';
import '../core/i18n.dart';
import '../core/menores.dart';
import '../core/models.dart';
import '../core/mood.dart';
import '../core/mood_propio.dart';
import '../core/solicitudes_vistas.dart';
import '../core/uso_moods.dart';
import '../data/fotos.dart' show urlFoto;
import '../core/abrir_ficha.dart';
import '../core/fechas.dart';
import '../core/tokens.dart';
import '../core/widgets.dart';
import '../state.dart';
import 'buscar_personas.dart';
import 'etiquetar.dart' show abrirAvisoEtiqueta;
// Los dos destinos de una fila de Avisos: la conversacion y la ficha. Se
// importan sueltos (\`show\`) para dejar claro que de esas pantallas aqui no
// se usa nada mas: Avisos no es dueno de ninguna de las dos.
import 'chat.dart' show ConversationScreen;
import 'grupo.dart' show GrupoScreen;
import 'crear_mood.dart';
import 'home_historias.dart';
import 'mis_moods_screen.dart';
// La pantalla donde se contestan las solicitudes. Se IMPORTA, no se
// reescribe: la fila de aquí es la PUERTA (quién y cuántas), y aceptar o
// rechazar pasa allí y sólo allí. Dos sitios para contestar la misma
// solicitud serían dos estados que se desincronizan.
import 'descubre_personas.dart' show DescubrePersonasScreen;
import 'seguidores.dart' show fichaDeProvider;

/// Aplica un estado del catálogo. Vive fuera de los widgets porque lo usan tres
/// entradas distintas: la fila de destacados, el buscador de arriba y la hoja
/// del catálogo.
Future<void> aplicaEstado(BuildContext context, WidgetRef ref, Estado e, Mood? moodActivo) async {
  final repo = ref.read(repoProvider);
  try {
    // El estado no tiene color propio: hereda el de su mood, así que elegirlo
    // implica poner ese mood. Si ya estaba puesto sólo cambia el texto, para no
    // renovar la caducidad ni inflar el contador.
    final nuevoMood = e.mood != moodActivo;
    if (nuevoMood) {
      await repo.setMood(e.mood, estado: e.texto);
    } else {
      await repo.setEstado(e.texto);
    }
    // Apunta el uso EN MEMORIA, para que la hoja de moods lo tenga arriba la
    // próxima vez que se abra sin esperar a que el disparador del servidor haya
    // ido y vuelto. Sólo cuando de verdad se ha publicado un mood nuevo: ver
    // `UsoMoods.suma`.
    ref.read(usoMoodsProvider.notifier).suma(e.texto, cuenta: nuevoMood);
    // Elegir un estado del catálogo sustituye al mood inventado: son la misma
    // ranura de la pantalla y tener los dos puestos a la vez no significaría
    // nada.
    try {
      await repo.setMoodPropio(null);
    } catch (e) {
      debugPrint('no se pudo quitar el mood inventado: $e');
    }
    if (context.mounted) showToast(context, context.t.toastEstadoUpdated);
  } on MoodSoloAdultos {
    if (context.mounted) showToast(context, context.t.moodSoloAdultos);
  } catch (_) {
    if (context.mounted) showToast(context, context.t.toastEstadoSaveError);
  }
}

/// S10 · Home / Estado · S13 · Home sin mood de hoy
class HomeScreen extends ConsumerWidget {
  const HomeScreen({
    super.key,
    required this.onGoNearby,
    required this.onGoShare,
    required this.onGoProfile,
  });

  final VoidCallback onGoNearby, onGoShare;

  /// Llevar a tu Perfil. Lo usa tu cara de la cabecera: ver abajo.
  final VoidCallback onGoProfile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // El recuento de moods se pide AQUÍ, con Home montada, y no al abrir la
    // hoja. Es un `get` de un documento: pedido en el momento de abrir, la
    // primera hoja de la sesión saldría en el orden de siempre —el recuento
    // llegaría un instante después de pintarla— y ese instante es justo cuando
    // se está mirando. Home vive mientras viva la sesión (`IndexedStack`), así
    // que con esto está listo antes de que nadie lo necesite.
    ref.watch(usoMoodsProvider);
    final me = ref.watch(meProvider).value;
    if (me == null) return const SizedBox.shrink();
    final active = me.activeMood;
    final estado = me.activeEstado;
    final received = ref.watch(receivedCountProvider);
    final unread = ref.watch(unreadNotifProvider);
    final stats = ref.watch(homeStatsProvider);
    final ahora = DateTime.now();

    Future<void> pick(Mood m) async {
      final repo = ref.read(repoProvider);
      try {
        if (active == m) {
          await repo.clearMood();
          await repo.setMoodPropio(null);
          if (context.mounted) showToast(context, context.t.toastMoodCleared);
        } else {
          await repo.setMood(m);
          // Tocar la rejilla es elegir uno de los seis: lo inventado se va con
          // él, como se va el estado del catálogo (`setMood` ya lo borra).
          // El mood YA está guardado: si quitar el inventado falla, no se
          // anuncia como «no se pudo guardar» un mood que sí se ha guardado.
          try {
            await repo.setMoodPropio(null);
          } catch (e) {
            debugPrint('no se pudo quitar el mood inventado: $e');
          }
          if (context.mounted) showToast(context, context.t.toastMoodUpdated);
        }
      } catch (_) {
        // Sin esto la UI se quedaba enseñando un mood que no se había guardado.
        if (context.mounted) showToast(context, context.t.toastMoodSaveError);
      }
    }

    // La puerta al constructor de emoji vive ahora en `FilaMisMoods`, que es
    // quien decide si en Home va la tarjeta "Crea tu mood" (sin moods propios)
    // o la fila con los tuyos (a partir del primero). Ver `creaYPonMoodPropio`.

    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Orden del handoff: wordmark · corazones recibidos · campana · avatar.
          MHeader(
            wordmark: true,
            actions: [
              HeartCounter(received),
              const SizedBox(width: 2),
              // Con rótulo. `IconAction` pinta un icono pelado, así que la
              // campana salía al árbol de accesibilidad como un botón SIN
              // nombre: un lector de pantalla decía "botón" y ya. Y lo mismo
              // le pasaba al QA, que para llegar a Avisos tenía que pulsar por
              // posición —el botón de 44x44 de arriba— y acababa en Corazones
              // en cuanto cambiaba el orden de la cabecera. El rótulo arregla
              // las dos cosas de una vez: quien no ve la pantalla sabe qué es,
              // y quien la barre puede pulsarla por su nombre.
              Semantics(
                container: true,
                button: true,
                label: context.t.notificationsTitle,
                child: IconAction(Icons.notifications_none, badge: unread > 0, onTap: () {
                  Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotificationsScreen()));
                }),
              ),
              const SizedBox(width: T.s2),
              // **Tu cara lleva a tu perfil.** Estaba ahi sin hacer nada, y
              // una cara redonda en la esquina de una cabecera es, en
              // cualquier app, el sitio al que se va uno para verse. Que no
              // respondiera al toque no se leia como <<esto es un adorno>>: se
              // leia como que la app no reacciona.
              Semantics(
                container: true,
                button: true,
                label: context.t.navProfile,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onGoProfile,
                  // CON LA FOTO. Se le pasaban el nombre y el mood pero no
                  // `photoUrl`, y `MAvatar` sin foto pinta la inicial: el
                  // dueño salía como una «P» en un círculo en la esquina de
                  // Home mientras su cara se veía perfectamente en Perfil. No
                  // era la ficha ni la URL, era esta llamada — las otras dos
                  // de este mismo fichero (la de la ficha de otro y la del
                  // perfil) sí la pasaban. `urlFoto` reapunta el host al que
                  // esté mirando la app, igual que en las otras dos.
                  child: MAvatar(me.name,
                      mood: active,
                      size: 36,
                      photoUrl: urlFoto(me.photoUrl),
                      ringColor: T.pink,
                      ringWidth: 2.5),
                ),
              ),
            ],
          ),
          // ── El buscador, arriba del todo ──────────────────────────────
          // Estaba dentro de la lista: era lo primero, sí, pero se iba con el
          // primer scroll y entre la cabecera y el saludo se leía "en medio".
          // Ahora vive fuera del scroll, pegado a la cabecera: está arriba
          // siempre, no sólo al abrir la pantalla.
          //
          // Busca PERSONAS, no moods. Buscaba en el catálogo de estados, que
          // es de la pantalla de elegir mood —y desde que esa pantalla existe
          // (maqueta del 20-ago), aquí ese buscador era una segunda puerta al
          // mismo sitio. Home es donde se mira quién hay.
          //
          // La tripa es deliberadamente simple y está aparte
          // (`buscar_personas.dart`): hay otro encargo montando el buscador
          // bueno, y cuando llegue se cambia ahí dentro sin tocar esta línea.
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 2, 20, T.s3),
            child: MSearchPill(
              hint: context.t.homeSearchPeople,
              onTap: () => showBuscarPersonasSheet(context),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              children: [
                if (active == null) ...[
                  // ── S13 · sin mood de hoy ─────────────────────────────
                  // La hora que se anuncia es el AMANECER, el cierre del día
                  // del mood. Antes se pasaba `moodExpiry(ahora)`, que es
                  // "hasta cuándo duraría si lo eligieras ahora mismo": la hora
                  // cambiaba sola cada rato y se leía como un mood que ya corre
                  // sin haber elegido ninguno.
                  _PildoraSinMood(dia: diaSemana(context.t, ahora.weekday), hasta: hhmm(moodDawn(ahora))),
                  const SizedBox(height: 10),
                  Text(context.t.homeNoMoodTitle, style: T.titleXl),
                  const SizedBox(height: 6),
                  Text(
                    context.t.homeNoMoodBody,
                    style: T.body.copyWith(color: T.gray500, height: 23 / 16),
                  ),
                  const SizedBox(height: 22),
                  _MoodGrid(active: active, onPick: pick),
                  // Los seis del catálogo NO son todo lo que se puede poner:
                  // justo debajo de la rejilla, la séptima opción es
                  // inventárselo. Sin esto la rejilla se lee como una lista
                  // cerrada y el constructor de emoji no existe para nadie.
                  //
                  // `FilaMisMoods` decide cuál de las dos caras enseña: la
                  // tarjeta "Crea tu mood" mientras no tengas ninguno propio
                  // guardado, y tu fila de moods —con su flecha a la pantalla
                  // de todos— en cuanto tengas el primero.
                  const SizedBox(height: T.s5),
                  const FilaMisMoods(),
                  const SizedBox(height: T.s5),
                  _FilaCandado(personas: stats.people, esperando: ref.watch(incomingWaitingProvider)),
                ] else ...[
                  // ── S10 · con mood · maqueta del 20-ago ───────────────
                  // El dueño mandó una maqueta y dijo "copia este formato".
                  // Lo que cambia respecto a lo de antes es la JERARQUÍA: el
                  // mood que llevas puesto deja de ser un chip pequeño perdido
                  // entre dos filas de pastillas y pasa a ser lo más grande de
                  // la pantalla, con su color, su emoji, cuánta gente lo lleva
                  // cerca y una puerta para cambiarlo. Las dos filas de
                  // pastillas (destacados y "Mis moods") se van detrás de esa
                  // puerta: seguían siendo dos filas de lo mismo, y con la
                  // tarjeta delante ya no hacía falta enseñarlas de entrada.
                  Text(context.t.homeGreeting(me.name), style: T.label.copyWith(fontWeight: FontWeight.w500, color: T.gray500)),
                  const SizedBox(height: 2),
                  // 24 y no `titleXl` (28): el dueño lo vio "enorme" el
                  // 21-ago y tenía razón — con 28 el titular y la tarjeta se
                  // comían la pantalla y había que bajar para ver los moods de
                  // la zona, que es el contenido de verdad.
                  Text(context.t.homeQuestion, style: T.titleXl.copyWith(fontSize: 24, height: 30 / 24)),
                  // Aquí iba la línea "Toca tu mood para editarlo · activo hasta
                  // las 00:22". El dueño la mandó quitar entera el 21-ago: la
                  // primera mitad explicaba un gesto que ya se ve (la tarjeta
                  // tiene su botón) y la segunda era el único dato de verdad,
                  // así que la hora se fue DENTRO de ese botón y la frase se
                  // fue del todo.
                  const SizedBox(height: T.s3),
                  TarjetaMoodGrande(
                    mood: active,
                    propio: me.activeMoodPropio,
                    estado: estado,
                    // La hora, ya escrita, para la pastilla del lápiz.
                    hasta: me.moodExpiresAt == null
                        ? null
                        : context.t.homeMoodActiveUntil(hhmm(me.moodExpiresAt!)),
                    // UN solo camino para cambiar de mood, y es esa pastilla:
                    // el dueño quitó la píldora "Cambiar mood" de la tarjeta y
                    // el "EDITAR" del perfil, así que si esto falla no queda
                    // ninguno.
                    //
                    // Lleva a la hoja del catálogo y no a `ElegirMoodScreen`
                    // porque la hoja cambia el MOOD además del matiz: cada
                    // frase cuelga de una familia y elegirla pone esa familia
                    // (`aplicaEstado`), y dentro están también el buscador,
                    // "Mis moods" —con su puerta a la lista entera— y el
                    // creador. Es la hoja que el dueño mandó en su captura.
                    onCambiarMood: () async {
                      final elegido = await showEstadosSheet(
                        context,
                        activo: estado,
                        hint: context.t.homeSearchMoods,
                        onCrear: (m) => guardaMoodPropio(context, ref, m, active),
                        // Se lee AQUÍ, al abrir, y no dentro de la hoja: así el
                        // orden se congela mientras está abierta. Ver `_porUso`.
                        uso: ref.read(usoMoodsProvider).value ?? const {},
                      );
                      if (elegido != null && context.mounted) {
                        await aplicaEstado(context, ref, elegido, active);
                      }
                    },
                  ),
                  // ── El hueco que el dueño marcó en rojo DOS veces ──────
                  // Aquí había esto, literalmente:
                  //
                  //     const SizedBox(height: T.s6),
                  //     const SizedBox(height: T.s6),
                  //
                  // Dos separadores de 24 seguidos: 48 px de nada entre la
                  // tarjeta y "MOODS DE LA ZONA". Por eso dos rondas de
                  // "apretar los espacios" no movieron el número — no era un
                  // espaciado grande, era un espaciado DUPLICADO, y cada vez
                  // se cambiaba uno de los dos.
                  //
                  // Medido con los rects de verdad: la tarjeta acababa en 396
                  // y la cabecera empezaba en 444.
                  //
                  // 21-ago, segunda vuelta: con 8 px arriba y 8 abajo nos
                  // pasamos de apretar —el dueño: «un pelín de separación
                  // más»—. El rótulo quedaba pegado a la tarjeta de arriba y
                  // se leía como una etiqueta suya, no como el principio de
                  // otro bloque. Sube UN escalón de la escala (s2 → s3), aquí
                  // y en el hueco de debajo del rótulo (`home_historias.dart`),
                  // que son los dos lados del mismo aire. Un escalón, no los
                  // 48 px de antes.
                  const SizedBox(height: T.s3),
                  // Sin ubicación no hay zona que enseñar: se dice qué falta y
                  // se lleva a arreglarlo, en vez de una tira vacía.
                  if (me.lat == null || !me.shareLocation)
                    _SinUbicacion(onTap: onGoNearby)
                  else
                    const TiraHistoriasCerca(),
                  const SizedBox(height: T.s4),
                  if (active.hides)
                    Text(context.t.homeDndNotice, style: T.caption),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// **La tarjeta grande del mood que llevas puesto.**
///
/// Es la pieza central de la maqueta del 20-ago y sustituye al chip pequeño de
/// antes. Lo que hace distinto:
///
///  · **El color sale del mood**, nunca es un morado fijo. En la maqueta sale
///    morado porque el mood era Fiesta; con Relax es azul y con Buen rollo,
///    ámbar. Un mood = un color es la regla de toda la app (handoff · Design
///    Tokens), y una tarjeta de este tamaño con un color inventado la rompería
///    justo donde más se ve.
///  · **El emoji es el del mood**, o el de tu mood propio si te lo inventaste
///    tú: se pinta con `EmojiMoodOTexto`, que ya sabe resolver los dos casos
///    (bola compuesta y emoji del catálogo).
///  · **Arriba a la derecha, la HORA. Y nada más.** Hasta cuándo está activo
///    tu mood, que antes era una línea de texto bajo el titular (borrada el
///    21-ago con toda su primera mitad, "Toca tu mood para editarlo").
///
///    Es un DATO, no un botón: texto suelto, sin pastilla, sin fondo y sin
///    icono. Hubo una vuelta en la que el lápiz y la hora se juntaron en una
///    pastilla que además cambiaba el mood, y el dueño la devolvió:
///    «aquí donde el lápiz va la hora, y abajo va lo de antes de editar tu
///    mood». El dato arriba y la acción abajo, separados.
///
///    **El color de la hora se decide por el fondo**, no es blanco fijo: sobre
///    Fiesta o Relax (oscuros) va en blanco, y sobre Buen rollo o No molestar
///    (claros) el blanco sobre casi-blanco no se leía —era la queja—, así
///    que ahí va en el propio color del mood tirado hacia la tinta.
///  · **Abajo, la píldora para cambiar de mood.** Vuelve donde estaba. Es el
///    camino PRINCIPAL para cambiarlo desde que el "EDITAR" del perfil
///    también se fue, así que ni se esconde ni se encoge: píldora con su
///    rótulo, su flecha y 38 px de alto.
class TarjetaMoodGrande extends StatelessWidget {
  const TarjetaMoodGrande({
    super.key,
    required this.mood,
    this.propio,
    this.estado,
    this.hasta,
    this.onCambiarMood,
  });

  final Mood mood;
  final MoodPropio? propio;
  final Estado? estado;

  /// Hasta cuándo dura el mood, **ya escrito y traducido** ("activo hasta las
  /// 00:22"). Se pinta arriba a la derecha, como dato. Sin caducidad conocida
  /// esa esquina se queda vacía: mejor nada que un hueco con un guión.
  final String? hasta;

  final VoidCallback? onCambiarMood;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    // El degradado, a partir del color del mood: el mismo tono aclarado por
    // arriba. Así cada mood tiene su tarjeta sin una tabla de degradados que
    // haya que mantener a mano, y ninguno se queda plano.
    //
    // Y si el mood te lo inventaste tú, el color sale de TU BOLA, no de la
    // familia: la familia no la elige nadie —se hereda en silencio del mood que
    // llevabas antes—, así que la tarjeta salía de un color que su dueño no
    // había escogido y no tenía forma de cambiar. Ver [coloresDeMoodPropio].
    // `conCuerpo` y no el color pelado: un tono vale para una bola de 40 px y
    // se queda corto para un fondo de media pantalla. Ver [conCuerpo].
    final base =
        propio != null ? conCuerpo(coloresDeMoodPropio(propio!).solid) : mood.solid;
    final claro = Color.lerp(base, T.white, 0.22)!;
    final oscuro = Color.lerp(base, T.ink, 0.10)!;
    // LA TINTA DE LA TARJETA, decidida por lo claro que sea el fondo donde cae
    // (el extremo `claro` del degradado, que es la esquina de arriba a la
    // derecha). Con Buen rollo (ámbar) o No molestar (gris) el blanco sobre el
    // blanco del degradado no se lee. Es una cuenta, no una tabla: sirve igual
    // para un mood nuevo que no exista todavía.
    //
    // Se llamaba `tintaHora` porque empezó siendo sólo de la hora, y luego la
    // píldora se apuntó. **El nombre del mood se quedó fuera**, en blanco fijo,
    // y el resultado era el peor posible: en ámbar y en gris, lo más grande y
    // más importante de la tarjeta se leía PEOR que la hora y la píldora de al
    // lado, que sí se adaptaban. Ahora la tinta es una sola para las cuatro
    // cosas — de ahí el nombre nuevo.
    final fondoClaro = ThemeData.estimateBrightnessForColor(claro) == Brightness.light;
    final tinta = fondoClaro
        ? Color.lerp(base, T.ink, 0.72)!
        : T.white.withValues(alpha: 0.95);
    // El nombre grande: el de tu mood propio si te lo inventaste tú, y si no
    // el del catálogo ya traducido. Se calcula una vez porque lo mira también
    // la frase de debajo, para no repetirlo.
    final nombre = propio?.texto.isNotEmpty == true ? propio!.texto : mood.etiqueta(t);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(T.s4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(T.rXl),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [claro, oscuro],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Tu mood propio manda sobre el del catálogo: si te compusiste
              // una bola, es TU cara la que tiene que salir en grande.
              EmojiMoodOTexto(
                comp: propio?.comp,
                emoji: propio?.emoji.isNotEmpty == true ? propio!.emoji : mood.emoji3d,
                // 36 y no 52: a 52 el emoji era media tarjeta él solo.
                size: 36,
              ),
              const SizedBox(width: T.s3),
              // `Expanded` y no `Spacer` + `Flexible`: con el Spacer, los dos
              // flexibles se repartían el hueco a medias y la frase salía
              // cortada —"activo hasta la…"— teniendo media tarjeta libre al
              // lado. Con Expanded la hora se queda con TODO lo que sobra y se
              // alinea a la derecha; el ellipsis se deja de red por si alguna
              // traducción se pasa, pero ya no salta.
              if (hasta != null)
                Expanded(
                  child: Text(
                    hasta!,
                    maxLines: 1,
                    textAlign: TextAlign.right,
                    overflow: TextOverflow.ellipsis,
                    // PEQUEÑA a propósito: 11 y sin negrita. La hora es una
                    // nota al margen —"hasta cuándo sigo visible"—, no un
                    // titular, y a 12.5 en seminegrita pesaba casi tanto como
                    // el nombre del mood, que es lo que la tarjeta viene a
                    // decir. Encargo del dueño: «con una pequeña hora sobra».
                    style: T.label.copyWith(fontSize: 11, fontWeight: FontWeight.w500, color: tinta),
                  ),
                ),
            ],
          ),
          const SizedBox(height: T.s2),
          // El nombre: el de tu mood propio si lo hay, y si no el del catálogo
          // ya traducido. Una línea y con puntos suspensivos: un nombre largo
          // no puede empujar la píldora fuera de la tarjeta.
          Text(
            nombre,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: T.title.copyWith(fontSize: 20, fontWeight: FontWeight.w700, color: tinta, letterSpacing: -0.4),
          ),
          // La frase, si la llevas puesta: es el MATIZ del mood ("Buen rollo"
          // + "Terraza y sol"), y sin esto no se veía en ninguna parte de esta
          // pantalla.
          //
          // Pero sólo si dice algo que el nombre de arriba no diga ya. El
          // catálogo tiene frases que se llaman igual que su familia ("Buen
          // rollo" dentro de Buen rollo, "After" dentro de After), y entonces
          // la tarjeta ponía la misma palabra dos veces, una grande y otra
          // pequeña. El dueño lo vio y lo llamó "esto está duplicado y no
          // tiene sentido", con razón: dos veces lo mismo no es un matiz.
          if (estado != null && !_mismaPalabra(estado!.texto, nombre)) ...[
            const SizedBox(height: 2),
            Text(
              estado!.texto,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              // Deriva del nombre, no del blanco: va pegada debajo y sobre el
              // mismo fondo. Dejarla en blanco fijo mientras el nombre se
              // vuelve oscuro partiría en dos el mismo bloque de texto.
              style: T.body.copyWith(fontSize: 14, color: tinta.withValues(alpha: 0.9)),
            ),
          ],
          const SizedBox(height: T.s3),
          // La píldora de cambiar de mood, en su sitio de siempre: abajo a la
          // izquierda. Estuvo fuera unas horas el 21-ago —se juntó con la
          // hora en el lápiz de arriba— y el dueño lo devolvió: la acción
          // va abajo y el dato arriba. Sin ella la tarjeta se quedaba además
          // con la mitad de abajo vacía.
          if (onCambiarMood != null)
            Align(
              alignment: Alignment.centerLeft,
              // Con rótulo propio, como la campana: sin `container: true` el
              // texto y la flecha se anotan al nodo de la tarjeta entera y la
              // píldora no se puede pulsar por su nombre (el barrido no la
              // encontraba, y un lector de pantalla leía la tarjeta de una
              // tacada sin ofrecer el botón).
              child: Semantics(
                container: true,
                button: true,
                label: t.homeChangeMood,
                child: GestureDetector(
                  key: const Key('mood-cambiar'),
                  behavior: HitTestBehavior.opaque,
                  onTap: onCambiarMood,
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 38),
                    padding: const EdgeInsets.symmetric(horizontal: T.s3, vertical: 8),
                    decoration: BoxDecoration(
                      // Velo blanco, como siempre, pero la TINTA es la misma
                      // que la de la hora: sobre Buen rollo o No molestar el
                      // blanco sobre blanco dejaba la píldora medio borrada, y
                      // esta es la única puerta que queda para cambiar de mood.
                      // Sobre los oscuros sale igual que antes (blanca).
                      color: T.white.withValues(alpha: 0.30),
                      borderRadius: T.brFull,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.edit, size: 15, color: tinta),
                        const SizedBox(width: 6),
                        Text(t.homeChangeMood, style: T.label.copyWith(fontSize: 13, color: tinta)),
                        const SizedBox(width: 5),
                        Icon(Icons.arrow_forward, size: 15, color: tinta),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Píldora "Viernes · aún sin mood · dura hasta las 6:00" (S13).
class _PildoraSinMood extends StatelessWidget {
  const _PildoraSinMood({required this.dia, required this.hasta});

  final String dia, hasta;

  @override
  Widget build(BuildContext context) {
    // La píldora ya no tiene alto fijo ni una sola línea: el texto dice hasta
    // qué hora se puede elegir el mood y en algunos idiomas no cabe de una. Con
    // `Flexible` la frase se parte en dos líneas en vez de desbordar por la
    // derecha (que es literalmente lo que hacía: 44 px fuera de la pantalla).
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(minHeight: 28),
        padding: const EdgeInsets.symmetric(horizontal: T.s3, vertical: 5),
        decoration: BoxDecoration(color: T.pinkWash, borderRadius: T.brFull),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.schedule, size: 13, color: T.pinkOn),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                context.t.homePillNoMood(dia, hasta),
                style: T.overline.copyWith(fontSize: 12, letterSpacing: 0, height: 16 / 12, color: T.pinkOn),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Fila con candado de S13. Dice el número, no quién: la reciprocidad es que
/// sin mood no ves a nadie **y** no apareces, así que aquí no puede salir ni un
/// nombre ni un avatar.
///
/// El recuento llega a 0 cuando el propio servidor niega la lista de usuarios
/// por no tener mood (`allow list` en firestore.rules), que es lo que debe
/// pasar: en ese caso la fila se queda sin cifra en vez de mentir con un cero.
class _FilaCandado extends StatelessWidget {
  const _FilaCandado({required this.personas, this.esperando = 0});

  final int personas;

  /// Solicitudes de mood que han llegado mientras no tenías mood. No se
  /// enseñan (sin mood no ves a nadie), pero tampoco se pierden: se dice que
  /// están ahí, sin decir de quién, y salen en cuanto elijas.
  final int esperando;

  @override
  Widget build(BuildContext context) {
    // El 0 no es "no hay nadie": es que el servidor no nos deja contarlos sin
    // mood. El plural lo resuelve el ARB, que para eso está.
    final titulo = context.t.homeLockedTitle(personas < 0 ? 0 : personas);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: T.s4, vertical: 14),
      decoration: BoxDecoration(borderRadius: T.brMd, border: Border.all(color: T.gray200)),
      child: Row(
        children: [
          const Icon(Icons.lock_outline, size: 20, color: T.gray500),
          const SizedBox(width: T.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titulo, style: T.label.copyWith(fontSize: 14)),
                const SizedBox(height: 2),
                Text(
                  context.t.homeLockedBody,
                  style: T.caption.copyWith(fontSize: 12, fontWeight: FontWeight.w400, height: 17 / 12),
                ),
                if (esperando > 0) ...[
                  const SizedBox(height: 4),
                  Text(
                    context.t.homeLockedWaiting(esperando),
                    style: T.caption.copyWith(fontSize: 12, fontWeight: FontWeight.w600, color: T.pinkOn),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MoodGrid extends ConsumerWidget {
  const _MoodGrid({required this.active, required this.onPick});

  final Mood? active;
  final void Function(Mood) onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // "No molestar" esconde a quien lo lleva, así que su contador sería siempre
    // cero: enseñarlo sólo confundiría.
    final por = ref.watch(gentePorMoodProvider);
    Widget chip(Mood m) => MoodChipLarge(
          mood: m,
          active: active == m,
          cuantos: m.hides ? 0 : (por[m] ?? 0),
          onTap: () => onPick(m),
        );
    Widget pair(Mood a, Mood b) => Row(children: [
          Expanded(child: chip(a)),
          const SizedBox(width: T.s3),
          Expanded(child: chip(b)),
        ]);

    return Column(
      children: [
        chip(Mood.conocerGente),
        const SizedBox(height: T.s3),
        pair(Mood.fiesta, Mood.buenRollo),
        const SizedBox(height: T.s3),
        pair(Mood.after, Mood.relax),
        const SizedBox(height: T.s3),
        chip(Mood.noMolestar),
      ],
    );
  }
}

/// Guarda un mood inventado (emoji + frase). Vive aquí, al lado de
/// `aplicaEstado`, porque es su hermano: los dos ponen "lo que matiza el mood"
/// y los dos tienen que dejar el otro campo limpio.
///
/// El orden importa: primero el mood base —de él dependen el color, el filtro
/// y que aparezcas— y después el apunte propio. Al revés, un fallo a mitad
/// dejaría un mood inventado colgando de un mood que no está puesto.
Future<void> guardaMoodPropio(BuildContext context, WidgetRef ref, MoodPropio m, Mood? moodActivo) async {
  final repo = ref.read(repoProvider);
  try {
    if (m.base == moodActivo) {
      await repo.setEstado(null);
    } else {
      await repo.setMood(m.base);
    }
    await repo.setMoodPropio(m.toMap());
    if (context.mounted) showToast(context, context.t.toastMoodPropioSet);
  } on MoodSoloAdultos {
    if (context.mounted) showToast(context, context.t.moodSoloAdultos);
  } catch (_) {
    if (context.mounted) showToast(context, context.t.toastMoodPropioError);
  }
}

/// Catálogo completo en una hoja. Mil chips no caben en una fila ni en una
/// rejilla: lo único usable es buscar, así que la hoja abre con el buscador
/// enfocado en el texto y un filtro por mood para cuando no se sabe qué poner.
/// La lista se construye perezosa (`ListView.builder`), que si no son mil
/// widgets de golpe.
/// `onCrear` es la puerta al **mood propio**: si se pasa, cuando lo que se
/// escribe no está en el catálogo la hoja ofrece crearlo. Es opcional para que
/// quien no pueda guardar nada (una hoja de sólo elegir) no enseñe una salida
/// que no lleva a ninguna parte.
Future<Estado?> showEstadosSheet(
  BuildContext context, {
  Estado? activo,
  String? hint,
  Future<void> Function(MoodPropio)? onCrear,
  Map<String, int> uso = const {},
}) {
  final t = context.t;
  final pista = hint ?? t.estadosSearchHint;
  final ctrl = TextEditingController();
  var consulta = '';
  Mood? filtro;
  // A un menor no se le ofrece fiesta/after ni nada con alcohol
  // (`core/menores.dart`): ni en las familias ni en el catálogo.
  final adulto = esAdultoConfirmado(ProviderScope.containerOf(context, listen: false).read(meProvider).value);

  return showMSheet<Estado>(context, (c) {
    return StatefulBuilder(
      builder: (c, setSheet) {
        final crudos = [
          for (final e in buscarEstados(consulta, mood: filtro)) if (estadoApto(e, adulto: adulto)) e,
        ];
        // Sin nada escrito, LA LISTA ES TUYA: primero los que más te pones.
        // Buscando no, que ahí el orden lo pone lo que has escrito.
        final base = filtro == null ? _alternaPorMood(crudos) : crudos;
        final res = consulta.trim().isEmpty ? _porUso(base, uso) : base;

        Widget pill(String label, bool on, VoidCallback onTap) => GestureDetector(
              onTap: onTap,
              child: Container(
                margin: const EdgeInsets.only(right: T.s2),
                height: 34,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(color: on ? T.pink : T.gray100, borderRadius: T.brFull),
                alignment: Alignment.center,
                child: Text(label, style: T.caption.copyWith(fontWeight: FontWeight.w600, color: on ? T.white : T.gray700)),
              ),
            );

        return Padding(
          // Sin esto el teclado tapa la lista al escribir.
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: T.screenPad,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(t.estadosSheetTitle, style: T.title.copyWith(fontWeight: FontWeight.w700)),
                    // Sólo cuando se está buscando o filtrando. Con la lista
                    // entera ponía "1439 de 1439", que no es un dato: es el
                    // mismo número dos veces al lado de una lista que ya se ve.
                    // Buscando sí importa, porque dice si has encontrado tres
                    // cosas o ciento.
                    if (res.length != estados.length) Text(t.estadosSheetCount(res.length), style: T.caption),
                  ],
                ),
              ),
              const SizedBox(height: T.s3),
              Padding(
                padding: T.screenPad,
                child: MField(
                  controller: ctrl,
                  hint: pista,
                  onChanged: (v) => setSheet(() => consulta = v),
                ),
              ),
              // ── Crea tu mood ──────────────────────────────────────────
              // ARRIBA y SIEMPRE visible, no escondido tras una búsqueda que
              // no encuentre nada: componerse el emoji por piezas es el motivo
              // principal para abrir esta hoja, y estando al final de la lista
              // no lo encontraba nadie. El texto se adapta a lo que haya
              // escrito, para que escribir siga siendo un atajo.
              if (onCrear != null) ...[
                const SizedBox(height: T.s3),
                Padding(
                  padding: T.screenPad,
                  child: TarjetaCrearMood(
                    consulta: consulta,
                    onTap: () async {
                      final creado = await showCrearMoodSheet(c, texto: consulta);
                      if (creado == null) return;
                      if (c.mounted) Navigator.of(c).pop();
                      await onCrear(creado);
                    },
                  ),
                ),
              ],
              const SizedBox(height: T.s3),
              SizedBox(
                height: 34,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: T.screenPad,
                  children: [
                    pill(t.filterAll, filtro == null, () => setSheet(() => filtro = null)),
                    for (final m in moodsPara(adulto: adulto))
                      pill(m.etiqueta(t), filtro == m, () => setSheet(() => filtro = m)),
                  ],
                ),
              ),
              // ── Mis moods ─────────────────────────────────────────────
              // Los que ya se ha inventado, para volver a ponérselos de un
              // toque. Van ARRIBA del catálogo porque son suyos: buscar entre
              // mil frases lo que uno mismo compuso ayer no tiene sentido.
              // Se pinta sola: sin ninguno guardado no ocupa nada.
              if (onCrear != null) ...[
                const SizedBox(height: T.s3),
                MisMoods(
                  onUsar: (m) async {
                    Navigator.of(c).pop();
                    await onCrear(m);
                  },
                ),
              ],
              const SizedBox(height: T.s3),
              SizedBox(
                height: MediaQuery.of(c).size.height * 0.52,
                child: res.isEmpty
                    ? EmptyState(icon: Icons.search_off, title: t.estadosEmptyTitle, body: t.estadosEmptyBody)
                    : ListView.builder(
                        padding: T.screenPad,
                        itemCount: res.length,
                        itemExtent: 54,
                        itemBuilder: (c, i) => _EstadoRow(
                          res[i],
                          elegido: res[i].texto == activo?.texto,
                          conMood: filtro == null,
                        ),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }).whenComplete(ctrl.dispose);
}

/// La tarjeta "Crea tu mood". Vive suelta porque sale en DOS sitios y tiene que
/// ser reconocible como la misma puerta en los dos: dentro de la hoja de moods
/// (bajo el buscador) y en la propia Home, a la vista, sin abrir nada.
///
/// Lo segundo es la lección del 14-ago: estando sólo dentro de la hoja, y
/// abriéndose la hoja desde una barra que pone "Buscar moods", nadie
/// encontraba el creador. Un botón que hay que descubrir para descubrir la
/// función principal no es un botón.
///
/// ── Por qué así y no la tarjeta rosa de antes ────────────────────────────
/// Era un rosa lavado (`pinkWash`) con un círculo blanco y un icono de
/// destellos genérico: la misma gramática que las filas de aviso —"te falta la
/// ubicación", "sin mood no ves a nadie"—, o sea, la de un apéndice de la
/// rejilla. Detrás está lo más divertido de la app, así que ahora:
///  · lleva el **degradado de marca** (lila → rosa → ámbar) y su propia
///    sombra, que la despegan de todo lo demás de la pantalla — no cuelga de
///    la rejilla, es un elemento con entidad;
///  · enseña **una bola de verdad**, distinta cada pocos segundos y meciéndose,
///    en vez de un icono de destellos: se ve lo que hay dentro antes de entrar;
///  · el texto va en blanco sobre color, que es el contraste que le faltaba.
///
/// `consulta` es lo que se lleve escrito en el buscador: si hay algo, el título
/// pasa a "Crear «lo que sea»" para que escribir siga siendo un atajo. Fuera de
/// la hoja se deja vacía.
class TarjetaCrearMood extends StatelessWidget {
  const TarjetaCrearMood({super.key, this.consulta = '', required this.onTap});

  final String consulta;
  final Future<void> Function() onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Semantics(
      button: true,
      label: consulta.trim().isEmpty ? t.createMoodTitle : t.estadosCreateOwn(limpiaTextoMood(consulta)),
      child: GestureDetector(
        key: const Key('crear-mood'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
          decoration: BoxDecoration(
            gradient: T.brandGradient,
            borderRadius: T.brXl,
            boxShadow: T.eFab,
          ),
          child: Row(
            children: [
              // Halo blanco translúcido detrás de la bola: la despega del
              // degradado sin meter otro color en juego.
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: T.white.withValues(alpha: 0.22),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: const _EmojiTarjeta(size: 62),
              ),
              const SizedBox(width: T.s3),
              Expanded(
                // Sólo el título. La segunda línea ("Hazte tu bola y ponle tu
                // frase") se quitó porque era la tercera frase de una tarjeta
                // que sólo hace una cosa: con la bola, "Crea tu mood" y la
                // flecha ya está dicho todo.
                child: Text(
                  consulta.trim().isEmpty ? t.createMoodTitle : t.estadosCreateOwn(limpiaTextoMood(consulta)),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: T.title.copyWith(fontSize: 19, fontWeight: FontWeight.w700, color: T.white),
                ),
              ),
              const SizedBox(width: T.s2),
              Container(
                width: 34,
                height: 34,
                decoration: const BoxDecoration(color: T.white, shape: BoxShape.circle),
                child: const Icon(Icons.arrow_forward, size: 18, color: T.pinkOn),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// La bola de muestra de la tarjeta: **fija y quieta**.
///
/// Hubo una versión que se componía al azar cada 3,6 s y se mecía mientras
/// tanto. Se quitó: una tarjeta que se mueve sola, en una pantalla que ya tiene
/// lista, buscador y chips, pide atención todo el rato para no decir nada
/// nuevo. Y hubo otra con la varita del catálogo 3D, que ya no pega —dentro no
/// hay catálogo—. Queda una bola, quieta, sobre el degradado de marca.
///
/// Compuesta a mano y no `EmojiComp.aleatorio()`: en una tarjeta que no se
/// mueve, el azar sólo se nota entre recargas, y una bola siempre igual es la
/// misma promesa cada vez que se abre Home. Es exactamente lo que hay dentro,
/// dibujado con el mismo pintor que el creador.
class _EmojiTarjeta extends StatelessWidget {
  const _EmojiTarjeta({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) =>
      EmojiMood(const EmojiComp(tono: 1, ojos: 2, boca: 1), size: size);
}

/// Una fila del catálogo: la frase, con **el icono y el color del mood del que
/// cuelga**.
///
/// `conMood` es si además se dice a qué mood pertenece. Con el filtro puesto en
/// uno concreto la respuesta es la misma en las cien filas de debajo, así que
/// repetirla es ruido: entonces se calla y la fila se queda en la frase, que es
/// lo único que cambia de una a otra.
/// ¿Es la misma palabra, ignorando mayúsculas y espacios de sobra? Sirve para
/// no repetir el nombre del mood debajo de sí mismo.
bool _mismaPalabra(String a, String b) =>
    a.trim().toLowerCase() == b.trim().toLowerCase();

class _EstadoRow extends StatelessWidget {
  const _EstadoRow(this.estado, {required this.elegido, this.conMood = true});

  final Estado estado;
  final bool elegido, conMood;

  @override
  Widget build(BuildContext context) {
    final m = estado.mood;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => Navigator.of(context).pop(estado),
      child: Row(
        children: [
          // El disco lleva el color del mood, no un rosa para todos: es lo que
          // permite recorrer la lista de un vistazo, sin leer los subtítulos.
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: m.soft,
              shape: BoxShape.circle,
              border: Border.all(color: m.solid.withValues(alpha: 0.35)),
            ),
            child: MoodEmoji3D(m, size: 19),
          ),
          const SizedBox(width: T.s3),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(estado.texto, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.label),
                // El subtítulo dice de qué familia es la frase. Cuando la
                // frase ES la familia ("Buen rollo" dentro de Buen rollo,
                // "After" dentro de After) repetir la palabra debajo se lee
                // como relleno, y encima siembra la duda de si son dos cosas
                // distintas con el mismo nombre.
                if (conMood && !_mismaPalabra(estado.texto, m.etiquetaCorta(context.t)) &&
                    !_mismaPalabra(estado.texto, m.etiqueta(context.t)))
                  Text(
                    m.etiquetaCorta(context.t),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.caption.copyWith(fontSize: 11, color: m.on.withValues(alpha: 0.85)),
                  ),
              ],
            ),
          ),
          if (elegido) Icon(Icons.check, size: 18, color: m.solid),
        ],
      ),
    );
  }
}

/// Reparte los resultados **alternando moods** en vez de dejarlos agrupados.
///
/// El catálogo está escrito por bloques (los ~200 de "Quiero conocer gente",
/// luego los de "Fiesta"...), así que la hoja abría con doscientas filas
/// seguidas del mismo color, el mismo icono y el mismo subtítulo: un muro. Al
/// alternar, la primera pantalla ya enseña los seis moods y se ve de un vistazo
/// que la lista tiene de todo. El orden dentro de cada mood no se toca, y quien
/// quiera un mood entero lo tiene a un toque en el filtro de arriba.
///
/// Sólo se aplica sin filtro: filtrando por un mood no hay nada que alternar.
/// La lista, **de más usado a menos** — y sin bailar.
///
/// El dueño (21-ago-2026): «aquí abajo han de salir por orden de más usado a
/// menos, sabes, en elegir el mood del Home».
///
/// ── Tres cosas que este orden tiene que cumplir a la vez ─────────────────
///
/// 1 · **Sube lo que usas.** [uso] son tus recuentos por frase, ya hechos por el
///     servidor (`core/uso_moods.dart`). El que más veces te has puesto, arriba.
///
/// 2 · **Los empates no se mueven.** La ordenación de Dart NO es estable, así
///     que ordenar por un número que vale 0 en casi todas las filas dejaría el
///     resto del catálogo en un orden distinto cada vez que se abre la hoja.
///     Por eso se ordena por el par (veces, sitio que ocupaba), y el
///     desempate es la posición de partida: quien no tiene recuento se queda
///     EXACTAMENTE donde estaba.
///
/// 3 · **Quien estrena no nota nada.** Sin ningún mood publicado todos valen
///     cero, todos empatan, y sale el orden de siempre —el de
///     [_alternaPorMood]—, que es lo que ya se veía ayer.
///
/// ── Y no se recalcula con la hoja abierta ────────────────────────────────
/// [uso] entra por parámetro y se lee UNA vez, al abrir. Si se leyera de un
/// provider dentro del `builder`, publicar un mood movería los botones bajo el
/// dedo de quien está mirando la lista. El orden se congela mientras la hoja
/// está abierta y se rehace en la siguiente apertura.
List<Estado> _porUso(List<Estado> res, Map<String, int> uso) {
  if (uso.isEmpty) return res;
  final conSitio = [
    for (var i = 0; i < res.length; i++) (estado: res[i], sitio: i, veces: uso[claveUsoMood(res[i].texto)] ?? 0),
  ];
  conSitio.sort((a, b) {
    final porVeces = b.veces.compareTo(a.veces);
    return porVeces != 0 ? porVeces : a.sitio.compareTo(b.sitio);
  });
  return [for (final c in conSitio) c.estado];
}

List<Estado> _alternaPorMood(List<Estado> res) {
  final por = {for (final m in Mood.values) m: <Estado>[]};
  for (final e in res) {
    por[e.mood]!.add(e);
  }
  final out = <Estado>[];
  for (var i = 0; out.length < res.length; i++) {
    for (final m in Mood.values) {
      final l = por[m]!;
      if (i < l.length) out.add(l[i]);
    }
  }
  return out;
}

class DottedBorderPill extends StatelessWidget {
  const DottedBorderPill({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DashedPainter(),
      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9), child: child),
    );
  }
}

class _DashedPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = T.gray200
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final r = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(999));
    final path = Path()..addRRect(r);
    const dash = 4.0, gap = 3.0;
    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        canvas.drawPath(metric.extractPath(d, (d + dash).clamp(0, metric.length)), p);
        d += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// La tarjeta de "Cerca de ti" cuando todavía no hay ubicación. Ocupa el mismo
/// hueco que los contadores, con el mismo borde: no es un error, es un paso que
/// falta. Y el paso se da **aquí**: el botón pide el permiso en el sitio, sin
/// mandar al usuario a buscarlo a otra pantalla. Tocar la tarjeta lleva a Cerca,
/// que es donde se explica entero, por si el permiso ya se denegó una vez.
class _SinUbicacion extends ConsumerWidget {
  const _SinUbicacion({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pidiendo = ref.watch(locationProvider) == LocState.asking;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: T.s4, vertical: 14),
        decoration: BoxDecoration(borderRadius: T.brMd, border: Border.all(color: T.gray200)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.location_off_outlined, size: 20, color: T.gray500),
                const SizedBox(width: T.s3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(context.t.homeNoLocationTitle, style: T.label.copyWith(fontSize: 14)),
                      const SizedBox(height: 2),
                      Text(
                        context.t.homeNoLocationBody,
                        style: T.caption.copyWith(fontSize: 12, fontWeight: FontWeight.w400, height: 17 / 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: T.s3),
            PrimaryButton(
              context.t.locationAllow,
              icon: Icons.my_location,
              onTap: pidiendo ? null : () => ref.read(locationProvider.notifier).request(),
            ),
          ],
        ),
      ),
    );
  }
}

/// El azul del punto de "sin ver". Vive aquí y no en `T` porque los tokens de
/// marca no tienen azul —el azul de la app es el color del mood Relax— y
/// meter uno nuevo en la paleta por un punto de 10 px sería inventarse un
/// token de marca desde una pantalla.
const _azulAviso = Color(0xFF3A86FF);

/// A qué montón va un aviso por su fecha. El orden del enum ES el orden en que
/// se pintan los montones.
///
/// Antes había DOS montones y el corte era `ahora - 12 h`: cualquier cosa de
/// hace más de medio día caía en el separador «Ayer», que en los cinco idiomas
/// dice literalmente «Ayer». Un aviso de hace tres semanas salía bajo «Ayer»,
/// que no es un matiz: es una fecha equivocada escrita con todas las letras.
enum _Monton { hoy, ayer, semana, mes, viejo }

_Monton _montonDe(DateTime at, DateTime ahora) {
  // Por DÍA NATURAL, no por horas transcurridas: a las 00:30 lo de las 23:50
  // es de ayer, aunque haga cuarenta minutos, y a las 23:00 lo de las 08:00 es
  // de hoy, aunque haga quince horas. Es como lo lee quien mira la pantalla.
  final hoy = DateTime(ahora.year, ahora.month, ahora.day);
  final dia = DateTime(at.year, at.month, at.day);
  final dias = hoy.difference(dia).inDays;
  if (dias <= 0) return _Monton.hoy;
  if (dias == 1) return _Monton.ayer;
  if (dias <= 7) return _Monton.semana;
  if (dias <= 30) return _Monton.mes;
  return _Monton.viejo;
}

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.t;
    final items = ref.watch(notificationsProvider).value ?? const <Notif>[];
    // Las solicitudes ya no se miran aquí: la entrada sale siempre y es
    // `_FilaSolicitudes` quien las vigila y decide qué contar.
    final ahora = DateTime.now();

    // ── Un aviso por CONVERSACIÓN, no por mensaje ────────────────────
    // El servidor escribe un aviso por cada mensaje que llega, y hace bien:
    // es lo que necesita el aviso del móvil, que suena en el momento. Pero en
    // esta lista, diez mensajes seguidos de la misma persona son diez filas
    // idénticas que entierran todo lo demás — el corazón de ayer, la solicitud
    // de esta mañana— y convierten Avisos en el buzón del chat, que ya existe
    // y está en otra pestaña.
    //
    // Así que aquí se resumen: de cada conversación se queda **el mensaje más
    // nuevo**, con el número de los que hay detrás. Se resume sólo lo de
    // `chatId` —o sea, los mensajes—: un corazón y una solicitud de la misma
    // persona son dos cosas distintas y no se juntan nunca.
    //
    // Es cosa de la PANTALLA y no del servidor a propósito: los documentos
    // sueltos siguen ahí, así que marcar leído sigue funcionando uno a uno y
    // no hay ningún contador que mantener al día en Firestore.
    // Orden estable. `List.sort` de Dart no lo es, y el servidor sella varios
    // avisos en el mismo segundo (una tanda de solicitudes, por ejemplo): sin
    // desempate, dos filas con la misma hora se intercambian de sitio en cada
    // repintado y la lista parece que baila sola. El id es fijo y único.
    final orden = [...items]..sort((a, b) {
        final c = b.at.compareTo(a.at);
        return c != 0 ? c : a.id.compareTo(b.id);
      });

    final resumidos = <Notif>[];
    final cuantos = <String, int>{};
    final vistos = <String>{};
    for (final n in orden) {
      // La llave de "esto es lo mismo otra vez". Para un mensaje es la
      // CONVERSACIÓN: da igual que sean diez frases distintas, la fila que
      // quieres es "Laura te ha escrito". Para el resto es el tipo + de quién
      // viene + su texto, que es lo que hace que cuatro "Bruno ha aceptado tu
      // solicitud" seguidos sean cuatro veces la misma noticia.
      //
      // El texto entra en la llave a propósito: sin él, dos avisos distintos
      // de la misma persona y el mismo tipo se fundirían en uno y se perdería
      // uno de los dos.
      final llave = n.kind == NotifKind.message && n.chatId != null
          ? 'chat:${n.chatId}'
          : '${n.kind.name}:${n.fromUid ?? ''}:${n.tipo}:${n.text}';
      cuantos[llave] = (cuantos[llave] ?? 0) + 1;
      // `items` viene de nuevo a viejo, así que el primero de cada llave es el
      // más nuevo: es el que se queda y el que fija el sitio de la fila.
      if (vistos.add(llave)) resumidos.add(n);
    }

    String llaveDe(Notif n) => n.kind == NotifKind.message && n.chatId != null
        ? 'chat:${n.chatId}'
        : '${n.kind.name}:${n.fromUid ?? ''}:${n.tipo}:${n.text}';

    // Los avisos ya vienen del servidor de nuevo a viejo; agruparlos sin
    // reordenar mantiene ese orden dentro de cada montón.
    final filas = <Widget>[];
    _Monton? ultimo;
    for (final n in resumidos) {
      final m = _montonDe(n.at, ahora);
      // Dentro de «antes», un separador POR DÍA: con la fecha en el rótulo,
      // agrupar semanas enteras bajo una sola cifra sería mentir.
      if (m != ultimo) {
        if (filas.isNotEmpty) filas.add(const SizedBox(height: T.s4));
        filas.add(Overline(switch (m) {
          _Monton.hoy => t.notificationsToday,
          // `notificationsEarlier` dice "Ayer" en los cinco idiomas: ahora por
          // fin lo cumple, porque sólo cae aquí lo que es de ayer de verdad.
          _Monton.ayer => t.notificationsEarlier,
          _Monton.semana => t.notificationsLast7Days,
          _Monton.mes => t.notificationsLast30Days,
          _Monton.viejo => t.notificationsOlder,
        }));
        ultimo = m;
      }
      filas.add(_NotifRow(n, cuantos: cuantos[llaveDe(n)] ?? 1));
    }

    // La fila de solicitudes va ARRIBA DEL TODO y SIEMPRE. Ver
    // `_FilaSolicitudes` para el porqué de sacarla de Ajustes y para el porqué
    // de que ya no se esconda cuando no hay ninguna pendiente.
    const cabecera = _FilaSolicitudes();

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            MHeader(
              back: true,
              title: t.notificationsTitle,
              titleStyle: T.title.copyWith(fontSize: 24, fontWeight: FontWeight.w700),
              actions: [
                GestureDetector(
                  onTap: () => ref.read(repoProvider).markNotificationsRead(),
                  child: Text(t.notificationsMarkRead, style: T.caption.copyWith(fontWeight: FontWeight.w600, color: T.pinkOn)),
                ),
              ],
            ),
            Expanded(
              // Con solicitudes pendientes y CERO avisos la pantalla ya no
              // puede ser el hueco vacío de siempre: hay algo que atender. Se
              // pinta la fila y debajo el vacío de los avisos, que sigue
              // diciendo lo que decía.
              // Ya no hay dos caminos. Antes, sin avisos Y sin solicitudes, la
              // pantalla entera se iba al hueco vacío — y con ella la entrada
              // a Descubre personas, que es justo el caso del dueño (perfil
              // público: nunca tiene solicitudes pendientes, así que nunca veía
              // el apartado y lo pidió tres veces).
              //
              // Ahora la lista se pinta siempre: arriba la entrada, y debajo
              // el vacío de los AVISOS, que sigue diciendo lo que decía. El
              // vacío de una sección no puede llevarse por delante a la otra.
              child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                      children: [
                        cabecera,
                        const SizedBox(height: T.s4),
                        if (items.isEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: T.s6),
                            child: EmptyState(
                              icon: Icons.notifications_none,
                              title: t.notificationsEmptyTitle,
                              body: t.notificationsEmptyBody,
                            ),
                          )
                        else
                          ...filas,
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// **Solicitudes de seguimiento**, la primera fila de Avisos.
///
/// ── Por qué sube aquí ────────────────────────────────────────────────────
/// Hasta ahora esta lista sólo estaba en Ajustes → Privacidad, y encima sólo
/// aparecía **con el perfil privado puesto**. Una solicitud no es un ajuste:
/// es algo que TE LLEGA, igual que un corazón o una solicitud de mood, y lo
/// que te llega se mira en Avisos. Nadie iba a entrar en Ajustes a ver si
/// alguien le había pedido seguirle, así que quedaban ahí sin contestar.
///
/// ── La entrada de Ajustes se queda ───────────────────────────────────────
/// No es un duplicado que confunda: son dos preguntas distintas. En Avisos se
/// contesta «¿tengo algo pendiente?» y por eso la fila **sólo sale cuando hay
/// algo**; en Ajustes se contesta «¿dónde se gestiona esto?», y esa pregunta
/// se hace también con cero pendientes —con la fila de Avisos escondida—.
/// Quitarla dejaría la función sin sitio fijo. Las dos abren la MISMA
/// pantalla, así que no hay dos comportamientos que mantener.
///
/// ── El punto ─────────────────────────────────────────────────────────────
/// Encendido cuando ha llegado alguna desde la última vez que abriste la
/// lista, no cuando simplemente hay pendientes: si no, quien deja tres sin
/// contestar lo ve encendido para siempre y deja de significar nada. La marca
/// vive en el aparato (`solicitudesVistasProvider`).
class _FilaSolicitudes extends ConsumerWidget {
  const _FilaSolicitudes();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.t;
    final solicitudes = ref.watch(solicitudesSeguimientoProvider).value ?? const <Seguimiento>[];
    // ── Sale SIEMPRE, haya solicitudes o no ─────────────────────────────
    // Se escondía sin solicitudes pendientes, y eso convertía una sección en
    // un fantasma: el dueño la pidió tres veces porque en su cuenta nunca
    // aparecía. Y no aparecía por una razón que desde fuera no se ve — tiene
    // el perfil PÚBLICO, así que a él no se le pide permiso para seguirle: el
    // follow nace aceptado y no hay nada pendiente, nunca.
    //
    // Una sección que se esconde sola no se lee como "no tienes ninguna", se
    // lee como "esto no está hecho". Así que se queda como puerta permanente a
    // Descubre personas —con el recuento cuando lo hay y diciendo que no hay
    // ninguna cuando no—, que además es donde están las sugerencias y a quién
    // sigues, que sí tienen contenido siempre.

    // La más nueva manda: es la cara que se enseña y la fecha que decide el
    // punto. `createdAt` puede faltar en apuntes viejos, y entonces esa no
    // puede encender nada (`fold` se queda con la que sí tenga fecha).
    final nueva = solicitudes.fold<DateTime?>(null, (acc, s) =>
        s.createdAt == null ? acc : (acc == null || s.createdAt!.isAfter(acc) ? s.createdAt : acc));
    final vistas = ref.watch(solicitudesVistasProvider);
    final sinVer = nueva != null && (vistas == null || nueva.isAfter(vistas));

    final primera = solicitudes.isEmpty ? null : solicitudes.first;
    final ficha = primera == null ? null : ref.watch(fichaDeProvider(primera.from)).value;
    final nombre = ficha?.name ?? '';
    final resto = solicitudes.length - 1;

    // "Ana y 19 personas más". Mientras la ficha de la primera no ha llegado
    // no hay nombre que enseñar —y el uid crudo no le dice nada a nadie—, así
    // que se cuenta sin nombrar: "20 personas quieren seguirte".
    final resumen = solicitudes.isEmpty
        // Sin ninguna se dice, con todas las letras. Es la mitad del trabajo
        // de que la sección esté siempre: estar y no explicar nada sería el
        // mismo problema con otra forma.
        ? t.followRequestsEmpty
        : nombre.isEmpty
            ? t.notificationsFollowRequestsCount(solicitudes.length)
            : t.notificationsFollowRequestsSummary(nombre, resto);

    return GestureDetector(
      key: const Key('avisos-solicitudes'),
      behavior: HitTestBehavior.opaque,
      onTap: () {
        // Verlas ya es haberlas visto: la marca se pone al ABRIR, no al
        // contestar. Dejar una sin contestar es una decisión, no un despiste,
        // y el punto no está para recordar decisiones.
        ref.read(solicitudesVistasProvider.notifier).marca(nueva);
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const DescubrePersonasScreen()),
        );
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(color: sinVer ? T.pinkWash : Colors.transparent, borderRadius: T.brSm),
        child: Row(
          children: [
            // Sin solicitudes no hay cara de nadie que enseñar: un avatar con
            // una inicial inventada sería peor que un icono honesto.
            if (solicitudes.isEmpty)
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(color: T.gray100, shape: BoxShape.circle),
                child: const Icon(Icons.person_add_alt, size: 21, color: T.gray500),
              )
            else
              MAvatar(nombre, size: 44, mood: ficha?.activeMood, photoUrl: urlFoto(ficha?.photoUrl), ringWidth: 2),
            const SizedBox(width: T.s3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // El MISMO título que la sección de la pantalla a la que
                  // lleva (`discoverRequestsSection`), no uno parecido: una
                  // fila que promete "Solicitudes para seguirte" y abre una
                  // pantalla que dice "Solicitudes de seguimiento" obliga a
                  // comprobar que has llegado donde querías.
                  Text(t.discoverRequestsSection,
                      maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: T.label.copyWith(fontWeight: sinVer ? FontWeight.w600 : FontWeight.w500)),
                  const SizedBox(height: 2),
                  Text(resumen,
                      maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: T.caption.copyWith(fontSize: 12, color: T.gray500, fontWeight: FontWeight.w400)),
                ],
              ),
            ),
            if (sinVer) ...[
              // El punto AZUL, no rosa: el rosa de la app es "mood", y aquí no
              // hay ningún mood de por medio. Azul es el color de aviso sin
              // ver en la referencia que trajo el dueño.
              Container(
                width: 10,
                height: 10,
                decoration: const BoxDecoration(color: _azulAviso, shape: BoxShape.circle),
              ),
              const SizedBox(width: T.s2),
            ],
            const Icon(Icons.chevron_right, size: 20, color: T.gray400),
          ],
        ),
      ),
    );
  }
}

/// La frase de un aviso, en el idioma de quien lo lee.
///
/// El servidor **no traduce**: sella un código (`Notif.tipo`) y los datos
/// sueltos (`nombre`, `extracto`, `mood`). Tiene que ser así porque el aviso se
/// guarda en Firestore y quien lo escribe no sabe en qué idioma lo va a leer
/// quien lo recibe; redactado allí sólo podía salir en castellano, y así salía.
///
/// Sin código se devuelve `n.text` tal cual: es lo que llevan los avisos de
/// ANTES de este cambio, que siguen leyéndose como siempre.
String textoDeAviso(AppLocalizations t, Notif n) {
  final quien = n.nombre.isEmpty ? t.notifSomeone : n.nombre;
  return switch (n.tipo) {
    'chatAbierto' => t.notifChatOpened(quien),
    'moodRecibido' => t.notifMoodRequest(quien),
    'moodAceptado' => t.notifMoodAccepted(quien),
    'moodAceptadoPorMi' => t.notifMoodAcceptedByMe(quien),
    'mensajeUnaVez' => t.notifMessageOnce(quien),
    'mensajeTemporal' => t.notifMessageTemporal(quien),
    'mensajeVoz' => t.notifMessageVoice(quien),
    'mensajeFoto' => t.notifMessagePhoto(quien),
    'mensajeTexto' => t.notifMessageText(quien, n.extracto),
    // El mood viaja como clave y su nombre ya lo sabe traducir la app.
    'moodCaducado' => t.notifMoodExpired(n.mood?.etiqueta(t) ?? ''),
    // "X te ha etiquetado en su historia". El nombre va DENTRO de la clave y
    // no pegado delante con un `$`: en las cinco lenguas de moodi cae al
    // principio, pero pegarlo fuera obliga a que siempre sea así, y eso es lo
    // que rompe una traducción el día que deje de serlo.
    'etiquetaRecibida' => t.notifTagged(quien),
    // ── LOS SEIS DE GRUPO ────────────────────────────────────────────
    // Salían en castellano PARA TODO EL MUNDO: el servidor sella el código y
    // los datos, pero aquí se caía al `n.text` de respaldo, que está escrito en
    // castellano para clientes viejos. Un inglés leía «Ana te ha invitado a
    // Playa de Badalona».
    //
    // `n.nombre` es el nombre DEL GRUPO y `n.fromName` el de la persona: son
    // dos datos distintos y por eso las claves llevan dos huecos.
    'grupoInvitacion' => t.notifGrupoInvitacion(quien, n.nombre),
    // El contador SÍ se pinta aquí: son mensajes que quedan por leer.
    'grupoMensaje' => n.cuantosSellados > 1
        ? '${t.notifGrupoMensaje(quien, n.nombre, n.extracto)} · '
            '${t.notifGrupoMensajeMas(n.cuantosSellados - 1)}'
        : t.notifGrupoMensaje(quien, n.nombre, n.extracto),
    // Y aquí NO, aunque el servidor lo mande. Ver `Notif.cuantosSellados`.
    'grupoUnido' => t.notifGrupoUnido(quien, n.nombre),
    // Sin decir quién te echó, a propósito: quien ya está fuera no puede hacer
    // nada con ese dato, y dentro del grupo el rastro sí lleva nombre.
    'grupoExpulsado' => t.notifGrupoExpulsado(n.nombre),
    'grupoAdmin' => t.notifGrupoAdmin(n.nombre),
    // Distinto de `grupoAdmin` aunque se parezcan: aquí no te ha nombrado
    // nadie, se fue quien lo creó y el mando pasó al miembro más antiguo.
    'grupoMando' => t.notifGrupoMando(n.nombre),
    _ => n.text,
  };
}

/// **Cuándo** fue un aviso, escrito como lo diría una persona.
///
/// Antes era siempre la hora ("00:35", "23:43"). Bajo el separador «Últimos 7
/// días» eso deja una columna de horas sueltas sin día, y la lista —que está
/// perfectamente ordenada— **parece desordenada**: se lee 23:43 encima de
/// 00:35 y el ojo entiende que algo va mal. Dudar del orden de la lista es
/// dudar de todo lo que dice.
///
/// La escala es la de siempre en mensajería, y no necesita ninguna clave
/// nueva: la hora mientras es de hoy, «Ayer» (`notificationsEarlier`, que en
/// los cinco idiomas dice exactamente eso), el día de la semana durante la
/// semana, y la fecha corta a partir de ahí. La fecha va en cifras a
/// propósito: se lee igual en los cinco idiomas.
String _cuandoAviso(AppLocalizations t, DateTime at) => haceTexto(t, at);


/// La MINIATURA del contenido del que habla un aviso.
///
/// La pidió el dueño con la referencia que mandó: en esa pantalla, el aviso
/// que habla de una historia enseña un cuadradito de ella a la derecha. Sin
/// eso, cuatro avisos de cuatro historias distintas se leen exactamente igual
/// y hay que abrirlos uno a uno para saber de cuál hablan.
///
/// ── SÓLO LA LLEVAN LOS DE ETIQUETA, Y NO ES UNA LIMITACIÓN TÉCNICA ────────
/// Es el único aviso que trae un identificador de contenido (`Notif.fotoId`).
/// Los de mensaje NO deben llevarla aunque el mensaje sea una foto, y conviene
/// dejarlo escrito para que nadie lo "arregle": una foto de chat es privada de
/// esa conversación, y las hay de VER UNA VEZ y de modo temporal. Una
/// miniatura en la lista de avisos es una previsualización, y previsualizar
/// una foto de ver una vez la destruye como tal — quien la mandó tendría la
/// promesa rota sin que nadie haya abierto nada.
///
/// ── Y AUN DENTRO DE LAS HISTORIAS, DOS PUERTAS CERRADAS ───────────────────
///  · `unaVez`: por lo mismo de arriba.
///  · `soloCerca`: se ve sólo estando cerca, y un aviso se lee desde donde sea.
///
/// La red de verdad no es ésta, son las reglas: si no puedes leer esa foto, la
/// lectura falla y aquí se devuelve `null`. Estas dos comprobaciones son la
/// segunda vuelta, para no depender de que las reglas no cambien nunca.
///
/// ── Lo que cuesta ────────────────────────────────────────────────────────
/// Una lectura por historia DISTINTA y no por fila: es `family` y Riverpod la
/// cachea por `fotoId`. Los avisos de etiqueta son pocos —hay que estar
/// etiquetado— así que esto no es la tira de historias otra vez. Si falla, se
/// devuelve `null` y la fila vuelve a su icono: nunca un hueco vacío.
final miniaturaAvisoProvider = FutureProvider.autoDispose.family<String?, String>((ref, fotoId) async {
  try {
    final f = await ref.watch(repoProvider).fotoPorId(fotoId);
    if (f == null || f.unaVez || f.soloCerca) return null;
    // En un vídeo, `url` es la portada; el vídeo en sí no se toca aquí.
    return urlFoto(f.url);
  } catch (_) {
    return null;
  }
});

/// El cuadradito de la derecha. 44 px, como el avatar de la izquierda, para
/// que la fila quede entre dos cuadrados del mismo alto.
class _MiniaturaAviso extends StatelessWidget {
  const _MiniaturaAviso(this.url);

  final String url;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: T.brSm,
      child: Image.network(
        url,
        width: 44,
        height: 44,
        fit: BoxFit.cover,
        // Mientras carga y si no carga, un cuadrado del mismo tamaño: sin esto
        // la fila DA UN SALTO al llegar la imagen, y una lista que se mueve
        // sola mientras se lee es peor que una sin miniaturas.
        loadingBuilder: (c, hijo, progreso) =>
            progreso == null ? hijo : const _HuecoMiniatura(),
        errorBuilder: (_, _, _) => const _HuecoMiniatura(),
      ),
    );
  }
}

class _HuecoMiniatura extends StatelessWidget {
  const _HuecoMiniatura();

  @override
  Widget build(BuildContext context) => Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(color: T.gray100, borderRadius: T.brSm),
        child: const Icon(Icons.photo_camera_outlined, size: 18, color: T.gray400),
      );
}

class _NotifRow extends ConsumerWidget {
  const _NotifRow(this.n, {this.cuantos = 1});

  final Notif n;

  /// Cuántos mensajes de esa conversación resume esta fila. 1 = ella sola, y
  /// entonces no se pinta ninguna pastilla: un "1" al lado de cada aviso sería
  /// ruido en la inmensa mayoría de las filas.
  final int cuantos;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isSystem = n.kind == NotifKind.expired;
    // ── La cara, no la inicial ────────────────────────────────────────
    // El aviso guardado no lleva foto: el servidor sella `fromUid` y
    // `fromName` y nada más, así que la fila pintaba siempre la inicial
    // aunque esa persona tuviera foto — y la tenían (el dueño, 21-ago: "los
    // chats y tal con la foto porfa").
    //
    // Se resuelve por uid y no copiando la URL dentro del aviso, que sería lo
    // fácil: un aviso se queda guardado para siempre, así que la copia se
    // quedaría vieja en cuanto esa persona se cambiara la foto —y seguiría
    // sirviendo un fichero que quizá ya borró—. Es el mismo criterio que la
    // lista de solicitudes de seguimiento.
    //
    // No cuesta una lectura por fila: `fichaDeProvider` es family y cachea por
    // uid, y en esta lista la misma persona sale varias veces.
    final ficha = isSystem || n.fromUid == null ? null : ref.watch(fichaDeProvider(n.fromUid!)).value;
    final time = _cuandoAviso(context.t, n.at);
    // ── La fila LLEVA a algún sitio ───────────────────────────────────
    // No llevaba a ninguno: ni la fila ni el botón "Ver" tenían `onTap`, así
    // que el botón rosa era un adorno con forma de botón. El dueño lo dijo
    // tal cual: "cuando pulso en Ver no hace nada".
    //
    // Cada tipo va donde promete, que es lo que hace que el hueco de la
    // derecha se pueda leer:
    //  · mensaje y solicitud aceptada → la CONVERSACIÓN, que es de lo que
    //    hablan los dos ("te ha escrito", "ya podéis hablar");
    //  · solicitud recibida → la FICHA de quien la manda, que es donde se
    //    decide, y donde se ve quién es antes de decidir;
    //  · el aviso de sistema (tu mood ha caducado) no lleva a ningún sitio y
    //    por eso no se pinta pulsable: fingir que se puede tocar sería el
    //    mismo fallo al revés.
    final destino = _destinoDe(context, ref, n);
    // La miniatura sólo se pide para los avisos que traen contenido; para el
    // resto ni se toca el provider, que si no sería una lectura por fila.
    final idFoto = n.kind == NotifKind.etiqueta ? n.fotoId : null;
    final miniatura = idFoto == null ? null : ref.watch(miniaturaAvisoProvider(idFoto)).value;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: destino,
      child: Container(
      margin: const EdgeInsets.only(bottom: 2),
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: n.read ? Colors.transparent : T.pinkWash,
        borderRadius: T.brSm,
      ),
      child: Row(
        children: [
          if (isSystem)
            Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(color: T.gray100, shape: BoxShape.circle),
              child: const Icon(Icons.schedule, size: 20, color: T.gray500),
            )
          else
            MAvatar(
              // El nombre de la ficha manda sobre el sellado en el aviso: si
              // esa persona se ha cambiado el nombre, la inicial de respaldo
              // tiene que ser la de ahora.
              (ficha?.name.isNotEmpty == true ? ficha!.name : n.fromName).isEmpty
                  ? '?'
                  : (ficha?.name.isNotEmpty == true ? ficha!.name : n.fromName),
              mood: n.mood,
              size: 44,
              ringWidth: 2,
              photoUrl: urlFoto(ficha?.photoUrl),
            ),
          const SizedBox(width: T.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  textoDeAviso(context.t, n),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: T.label.copyWith(fontWeight: n.read ? FontWeight.w500 : FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(time, style: T.caption.copyWith(fontSize: 12, color: T.gray400)),
              ],
            ),
          ),
          if (cuantos > 1) ...[
            // La pastilla con el número: dice de un vistazo que detrás de esta
            // fila hay más de un mensaje, sin gastar una fila por cada uno.
            Semantics(
              // Mensajes se cuentan en mensajes; el resto, en avisos. Decir
              // "4 mensajes" de cuatro solicitudes aceptadas sería mentir a
              // quien no ve la pantalla.
              label: n.kind == NotifKind.message
                  ? context.t.notificationsMessageCount(cuantos)
                  : context.t.notificationsGroupCount(cuantos),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: T.pinkSoft, borderRadius: T.brFull),
                child: Text('$cuantos',
                    style: T.caption.copyWith(fontSize: 12, fontWeight: FontWeight.w700, color: T.pinkOn)),
              ),
            ),
            const SizedBox(width: T.s2),
          ],
          // El hueco de la derecha dice SIEMPRE de qué tipo es el aviso, con
          // su icono. Antes unos tipos llevaban icono y otros no, así que en
          // unas filas ese hueco era el icono y en otras la pastilla del
          // contador: la misma columna significando dos cosas distintas
          // según la fila. Ahora el contador va a su izquierda (arriba) y el
          // icono es fijo.
          //
          // La excepción es la solicitud de mood, y no es un descuido: ahí no
          // hay un icono, hay un BOTÓN. Es la única fila de esta lista en la
          // que se puede hacer algo sin salir de ella.
          if (n.kind == NotifKind.incoming)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(color: T.pink, borderRadius: T.brFull),
              child: Text(context.t.notificationsView, style: T.caption.copyWith(color: T.white, fontWeight: FontWeight.w600)),
            )
          // El aviso que habla de una historia enseña un trozo de ELLA en vez
          // del icono genérico: es lo que pidió el dueño con su referencia, y
          // es lo que distingue cuatro avisos de etiqueta seguidos. El icono
          // sigue ahí de respaldo mientras la miniatura no esté (ver
          // `miniaturaAvisoProvider`).
          else if (miniatura != null)
            _MiniaturaAviso(miniatura)
          else
            Icon(
              switch (n.kind) {
                NotifKind.heart => Icons.favorite,
                NotifKind.accepted => Icons.chat_bubble,
                NotifKind.message => Icons.chat_bubble_outline,
                NotifKind.expired => Icons.schedule,
                // "Te han etiquetado en una historia": la etiqueta ya está
                // publicada cuando llega el aviso, así que el icono es el de
                // una foto y no el de una pregunta.
                NotifKind.etiqueta => Icons.photo_camera_outlined,
                NotifKind.incoming => Icons.chat_bubble,
              },
              size: 18,
              color: n.kind == NotifKind.expired ? T.gray400 : T.pink,
            ),
        ],
      ),
      ),
    );
  }
}

/// A dónde lleva un aviso, o `null` si no lleva a ninguna parte.
///
/// Devolver `null` es parte del contrato: la fila sólo se pinta pulsable
/// cuando de verdad va a pasar algo, así que un aviso de sistema —o uno cuyo
/// chat ya no existe— no promete un toque que se caería al vacío.
VoidCallback? _destinoDe(BuildContext context, WidgetRef ref, Notif n) {
  final chat = n.chatId;
  if ((n.kind == NotifKind.message || n.kind == NotifKind.accepted) && chat != null) {
    return () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => ConversationScreen(chatId: chat, otherName: n.fromName, mood: n.mood),
        ));
  }
  // Los seis de grupo llevan a SU GRUPO. Van antes que el resto de ramas
  // porque los seis caen en `NotifKind.message` por el `orElse` del enum —no
  // hay valor propio para grupos— y si no, los de `grupoMensaje` con `chatId`
  // se irían a una conversación de dos.
  final grupo = n.grupoId;
  if (grupo != null && n.tipo.startsWith('grupo')) {
    return () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => GrupoScreen(grupo)),
        );
  }
  final uid = n.fromUid;
  if (n.kind == NotifKind.incoming && uid != null) {
    // La ficha se pide al tocar y no al pintar la lista: pedirla por cada fila
    // sería una consulta por aviso para una pantalla que casi siempre se cierra
    // sin tocar nada.
    return () => abrirFichaPersona(context, ref, uid);
  }
  // ── TE HAN ETIQUETADO ─────────────────────────────────────────────
  // Este aviso es el único de la lista que existe para que se pueda REACCIONAR:
  // la etiqueta ya está publicada cuando llega (el dueño quitó la aprobación
  // previa), y quien la ve está a 500 m. Así que la fila no lleva a una ficha
  // ni a un chat: abre lo que se puede hacer —verla y, sobre todo, QUITARSE—,
  // que es lo único que le queda a quien no quería salir.
  if (n.kind == NotifKind.etiqueta && n.fotoId != null) {
    final foto = n.fotoId!;
    return () => abrirAvisoEtiqueta(context, ref,
        fotoId: foto,
        autorNombre: n.nombre.isEmpty ? n.fromName : n.nombre,
        autorUid: n.fromUid);
  }
  return null;
}

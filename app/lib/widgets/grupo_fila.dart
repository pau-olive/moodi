/// **Los grupos dentro de la lista de Chat.**
///
/// `SeccionGrupos` es lo único que hay que enchufar en `chat.dart`: **una línea**
/// (`const SeccionGrupos(),` justo antes del `Expanded` de la lista). Y pinta un
/// `SizedBox.shrink()` cuando no hay ni grupos ni invitaciones, así que mientras
/// nadie cree ninguno la pantalla es idéntica a la de hoy: riesgo cero para
/// quien lleva ese fichero.
///
/// **Por qué los grupos van arriba y no mezclados por actividad.** Mezclarlos en
/// la misma lista ordenada por `lastUpdate` es lo correcto a largo plazo, pero
/// eso es reescribir el `ListView.builder` de esa pantalla, que no es mío.
/// Arriba, en su sección, es una línea, no toca nada de lo que hay, y de paso
/// los grupos nuevos se encuentran. Fase 2: que los lleve el agente de
/// `chat.dart` a la lista común, que es quien puede hacerlo bien.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/busqueda.dart';
import '../core/fechas.dart';
import '../core/grupos.dart';
import '../core/grupos_textos.dart';
import '../core/models.dart';
import '../core/mood.dart';
import '../core/tokens.dart';
import '../data/fotos.dart';
import '../core/widgets.dart';
import '../data/grupos_repo.dart';
import '../screens/grupo.dart';
import '../screens/grupo_invitacion.dart';

/// **Lo que va ENCIMA de la lista de conversaciones: sólo las invitaciones.**
///
/// Los grupos ya no están aquí. El dueño lo cortó al verlo: *«y los grupos
/// porque están fijos son un chat más»*. Tenía razón — un grupo de pruebas sin
/// un solo mensaje salía por encima de alguien que acababa de escribir. Ahora se
/// **mezclan en la misma lista, ordenados por hora**, como todos: ver
/// [mezclaBandeja] y `Grupo.cuando`.
///
/// Las invitaciones **sí** se quedan arriba, y no es incoherencia: **una
/// invitación no es una conversación**. Todavía no estás dentro, no hay nada que
/// leer, y lo que hay es una decisión que tomar. Las decisiones van delante de
/// lo que sólo se lee — el mismo criterio por el que las solicitudes de chat
/// tienen su enlace en la cabecera en vez de mezclarse entre los chats.
class SeccionGrupos extends ConsumerWidget {
  const SeccionGrupos({super.key, this.yaEnLaLista = false});

  /// **El interruptor del traspaso.** Con `false` (lo de hoy) esto sigue
  /// pintando aquí arriba los grupos y las invitaciones; con `true` no pinta
  /// nada, porque ya están todos en la lista de abajo, por hora.
  ///
  /// Existe para que el cambio se pueda hacer en DOS pasos sin que nada
  /// desaparezca por el camino: quitar los grupos de aquí antes de que
  /// `chat.dart` los recogiera los dejó fuera de la pantalla por completo —los
  /// vi desaparecer en el barrido—. Cuando `chat.dart` use `mezclaBandeja` pasa
  /// a `true`, y entonces este parámetro y las dos ramas se pueden borrar.
  final bool yaEnLaLista;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (yaEnLaLista) return const SizedBox.shrink();
    final invitaciones =
        ref.watch(invitacionesGrupoProvider).value ?? const <InvitacionGrupo>[];
    final grupos = ref.watch(gruposProvider).value ?? const <Grupo>[];
    if (invitaciones.isEmpty && grupos.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: T.s2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final inv in invitaciones) FilaInvitacionGrupo(inv),
          for (final g in grupos) FilaGrupo(g),
          const _EntradaDormidos(),
        ],
      ),
    );
  }
}

/// El cajón de los dormidos, para el FINAL de la lista de conversaciones.
/// Estaba dentro del bloque de grupos; al deshacerse ese bloque, se queda solo.
class PieDeGruposDormidos extends StatelessWidget {
  const PieDeGruposDormidos({super.key});

  @override
  Widget build(BuildContext context) => const _EntradaDormidos();
}

// ─────────────────────────────────────────────────────────────────────────────
// LA BANDEJA: conversaciones y grupos en la MISMA lista, por hora
// ─────────────────────────────────────────────────────────────────────────────

/// Una fila de la lista de Chat: o una conversación, o un grupo.
///
/// Existe para que la mezcla y el orden vivan **aquí** y no en `chat.dart`, que
/// lo lleva otro agente: allí sólo hay que elegir qué widget pinta cada fila.
sealed class ItemBandeja {
  const ItemBandeja();

  /// Por lo que se ordena la lista entera. Un grupo sin mensajes usa su fecha de
  /// creación (ver `Grupo.cuando`); una conversación, su último mensaje.
  DateTime? get cuando;
}

class ItemChat extends ItemBandeja {
  const ItemChat(this.chat);
  final Chat chat;
  @override
  DateTime? get cuando => chat.lastUpdate;
}

class ItemGrupo extends ItemBandeja {
  const ItemGrupo(this.grupo);
  final Grupo grupo;
  @override
  DateTime? get cuando => grupo.cuando;
}

/// **Un grupo al que te han invitado y todavía no has contestado.**
///
/// Va en la misma lista que todo lo demás —«el grupo te ha de salir en chats»,
/// dijo el dueño— y **ordenado por cuándo te invitaron**, que es lo último que
/// ha pasado con él. Se distingue por dentro (la línea dice quién te invita, en
/// color de enlace), no sacándolo a un bloque aparte.
class ItemInvitacion extends ItemBandeja {
  const ItemInvitacion(this.inv);
  final InvitacionGrupo inv;
  @override
  DateTime? get cuando => inv.createdAt;
}

/// **Mezcla conversaciones y grupos en una sola lista, ordenada por hora.**
///
/// Es lo que hace verdad que «un grupo es un chat más»: si el grupo tiene
/// actividad reciente sube, y si lleva días muerto baja, exactamente igual que
/// una conversación.
///
/// `consulta` filtra también los grupos cuando hay buscador escrito, con el
/// motor de `core/busqueda.dart` —erratas y sinónimos— y sobre lo que la
/// pantalla ya tiene cargado, sin estrenar ninguna consulta. Los chats llegan ya
/// filtrados por quien llama, que es quien tiene su propio buscador.
List<ItemBandeja> mezclaBandeja(
  List<Chat> chats,
  List<Grupo> grupos, {
  List<InvitacionGrupo> invitaciones = const [],
  String consulta = '',
}) {
  final gs = consulta.trim().isEmpty ? grupos : buscaGrupos(consulta, grupos);
  final invs = consulta.trim().isEmpty
      ? invitaciones
      : invitaciones
          .where((i) => buscaGrupos(consulta, [
                Grupo(id: i.grupoId, nombre: i.nombre, mood: i.mood, creador: i.de),
              ]).isNotEmpty)
          .toList();
  final out = <ItemBandeja>[
    for (final c in chats) ItemChat(c),
    for (final g in gs) ItemGrupo(g),
    for (final i in invs) ItemInvitacion(i),
  ];
  // Sin fecha, al fondo: es mejor que arriba, porque arriba es el sitio de lo
  // que acaba de pasar. Con `Grupo.cuando` esto ya casi no ocurre.
  out.sort((a, b) =>
      (b.cuando ?? DateTime(0)).compareTo(a.cuando ?? DateTime(0)));
  return out;
}

/// El buscador de grupos: por nombre y por el mood, con el motor compartido.
/// Así, buscar «birra» encuentra un grupo de mood «After» — que es justo para lo
/// que existe el diccionario de sinónimos.
List<Grupo> buscaGrupos(String consulta, Iterable<Grupo> grupos) =>
    soloItems(buscaEn<Grupo>(
      consulta,
      grupos,
      (g) => [
        Campo(g.nombre),
        Campo(g.mood.label, peso: 0.5),
        if (g.lastMessage.isNotEmpty) Campo(g.lastMessage, peso: 0.6),
      ],
    ));

/// Una fila de grupo: el círculo con el color de su mood, el nombre, la última
/// línea y el punto de sin leer.
class FilaGrupo extends StatelessWidget {
  const FilaGrupo(this.grupo, {super.key});

  final Grupo grupo;

  @override
  Widget build(BuildContext context) {
    final txt = TextosGrupos.de(context);
    return Semantics(
      button: true,
      label: txt.tituloDe(grupo.nombre),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => GrupoScreen(grupo.id)),
        ),
        child: SizedBox(
          height: T.hRow,
          child: Row(
            children: [
              // La insignia es lo que impide que mezclarlos sea DISFRAZARLOS de
              // persona: el círculo ya lleva la inicial sobre el color del mood
              // (o la foto del grupo), pero con foto se confundiría con una
              // cara. El glifo de grupo lo resuelve sin ocupar sitio.
              Stack(
                children: [
                  CirculoGrupo(grupo.nombre, grupo.mood, fotoUrl: grupo.fotoUrl),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        color: T.white,
                        shape: BoxShape.circle,
                        border: Border.all(color: T.gray200, width: 1),
                      ),
                      child: Icon(Icons.groups, size: 11, color: grupo.mood.on),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: T.s3),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(txt.tituloDe(grupo.nombre),
                        style: T.heading,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 3),
                    // **Si hay último mensaje, se enseña el último mensaje**, y
                    // sólo cuando no hay ninguno el recuento. Antes un grupo con
                    // conversación seguía diciendo «5 personas», que es un dato
                    // que ya está en su ficha y que ahí no sirve para nada.
                    Text(
                      grupo.lastMessage.isEmpty
                          ? txt.cuantos(grupo.miembrosCount)
                          : grupo.lastMessage,
                      style: T.body.copyWith(fontSize: 14, color: T.gray500),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              // LA HORA, como cualquier otra fila. Si los grupos van mezclados
              // en una lista ordenada por tiempo y son los únicos sin marca, la
              // lista parece desordenada — y una lista que parece desordenada
              // hace dudar de toda la pantalla.
              const SizedBox(width: T.s2),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(marcaDeFila(context, grupo.cuando),
                      style: T.overline.copyWith(
                          fontWeight: FontWeight.w500,
                          letterSpacing: 0,
                          color: T.gray400)),
                  const SizedBox(height: 6),
                  // El MISMO punto de 8 px que ya usan la campana de Avisos y el
                  // enlace de Solicitudes. No se estrena un estilo nuevo: se
                  // repite el que hay. El dueño ya cortó en seco la chapa con el
                  // número («el icono de 3 este es muy feo, quítalo»).
                  // La MISMA chapa con el numero que una conversacion. Un
                  // punto pelado en la misma columna que un "2" no dice menos:
                  // dice que el grupo se cuenta de otra manera.
                  if (grupo.unread > 0)
                    Container(
                      width: 20,
                      height: 20,
                      decoration: const BoxDecoration(
                          color: T.pink, shape: BoxShape.circle),
                      alignment: Alignment.center,
                      child: Text(
                        '${grupo.unread}',
                        style: T.overline.copyWith(
                            color: T.white,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0),
                      ),
                    )
                  else
                    const SizedBox(height: 20),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// **Un grupo al que te han invitado, como una fila más de la lista.**
///
/// El dueño lo pidió así: *«esto te ha de salir el grupo en chats y abajo poner
/// aceptar o no»*. Antes era una tarjeta con dos botones dentro, arriba del
/// todo. Ahora es **una fila igual que las demás**, ordenada por cuándo te
/// invitaron, y la decisión se toma **al abrirla**.
///
/// Es mejor por una razón concreta: **te deja ver dónde te están metiendo antes
/// de decidir**. Un «¿aceptas?» con dos botones y nada más obliga a decidir a
/// ciegas.
///
/// Se distingue de un chat normal **por dentro**, no sacándola a un bloque: la
/// línea de debajo dice quién te invita, en color de enlace, y el reloj sobre el
/// avatar dice que ahí te esperan. Un bloque aparte era justo lo que se acaba de
/// quitar.
class FilaInvitacionGrupo extends StatelessWidget {
  const FilaInvitacionGrupo(this.inv, {super.key});

  final InvitacionGrupo inv;

  @override
  Widget build(BuildContext context) {
    final txt = TextosGrupos.de(context);
    return Semantics(
      button: true,
      label: txt.tituloDe(inv.nombre),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => GrupoInvitacionScreen(inv.grupoId),
        )),
        child: SizedBox(
          height: T.hRow,
          child: Row(
            children: [
              Stack(
                children: [
                  CirculoGrupo(inv.nombre, inv.mood, fotoUrl: inv.fotoUrl),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        color: T.white,
                        shape: BoxShape.circle,
                        border: Border.all(color: T.gray200, width: 1),
                      ),
                      // El reloj y no el glifo de grupo: aquí lo que hay que
                      // decir no es «esto es un grupo», es «aquí te esperan».
                      child: const Icon(Icons.schedule, size: 11, color: T.pink),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: T.s3),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(txt.tituloDe(inv.nombre),
                        style: T.heading, maxLines: 1, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 3),
                    // **Sin mensajes no hay vista previa**, así que aquí va lo
                    // único que hace falta saber de un vistazo: quién te invita
                    // — que es lo que sirve para decidir. Sólo cuando el nombre
                    // no consta (invitaciones de antes de que se sellara) se cae
                    // al «te están esperando», que dice menos pero no miente.
                    Text(
                      inv.deNombre.isEmpty
                          ? txt.esperandoTuRespuesta
                          : txt.invita(inv.deNombre),
                      style: T.body.copyWith(fontSize: 14, color: T.pinkOn),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: T.s2),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(marcaDeFila(context, inv.createdAt),
                      style: T.overline.copyWith(
                          fontWeight: FontWeight.w500,
                          letterSpacing: 0,
                          color: T.gray400)),
                  const SizedBox(height: 6),
                  // El punto de siempre: una invitación sin contestar es algo
                  // que atender, igual que un mensaje sin leer.
                  const SizedBox(
                    height: 20,
                    child: Center(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                            color: T.pink, shape: BoxShape.circle),
                        child: SizedBox(width: 10, height: 10),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// **El círculo de un grupo**: su foto, y si no tiene, la inicial sobre el color
/// de su mood.
///
/// Público y compartido a propósito: lo pintan la lista de Chat, la cabecera del
/// hilo y los ajustes, y **tienen que ser el mismo**. Cuando cada pantalla se
/// dibujaba el suyo, poner la foto del grupo habría que haberlo hecho en tres
/// sitios — y el tercero se habría quedado sin ella.
class CirculoGrupo extends StatelessWidget {
  const CirculoGrupo(this.nombre, this.mood,
      {super.key, this.fotoUrl, this.size = 48});

  final String nombre;
  final Mood mood;
  final String? fotoUrl;
  final double size;

  @override
  Widget build(BuildContext context) {
    final n = nombre.trim();
    final url = fotoUrl;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: mood.soft, shape: BoxShape.circle),
      child: url != null && url.isNotEmpty
          ? Image.network(
              urlFoto(url) ?? url,
              width: size,
              height: size,
              fit: BoxFit.cover,
              // Si la foto no baja, la inicial de siempre. Un hueco gris en la
              // lista de Chat se lee como que el grupo está roto.
              errorBuilder: (_, _, _) => _Inicial(n, mood, size),
            )
          : _Inicial(n, mood, size),
    );
  }
}

class _Inicial extends StatelessWidget {
  const _Inicial(this.nombre, this.mood, this.size);

  final String nombre;
  final Mood mood;
  final double size;

  @override
  Widget build(BuildContext context) => Center(
        child: Text(
          nombre.isEmpty ? '·' : nombre.substring(0, 1).toUpperCase(),
          style: T.title.copyWith(color: mood.on, fontSize: size * 0.42),
        ),
      );
}


/// **«Grupos dormidos · 4»**, al final de la lista y en una sola línea.
///
/// Un grupo se duerme solo a los 30 días sin un mensaje y sale de la lista de
/// Chat. Esto es la puerta para volver a verlos — sin ella, un grupo dormido
/// sería un grupo desaparecido, que es justo lo que la palabra «dormido»
/// promete que no pasa.
///
/// No se pinta si no hay ninguno: una entrada permanente que casi siempre dice
/// cero es ruido en la única lista que la gente mira a diario.
class _EntradaDormidos extends ConsumerWidget {
  const _EntradaDormidos();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dormidos = ref.watch(gruposDormidosProvider).value ?? const <Grupo>[];
    if (dormidos.isEmpty) return const SizedBox.shrink();
    final txt = TextosGrupos.de(context);
    return Semantics(
      button: true,
      label: txt.gruposDormidos,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const GruposDormidosScreen()),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Row(
            children: [
              const Icon(Icons.bedtime_outlined, size: 18, color: T.gray500),
              const SizedBox(width: T.s2),
              Text('${txt.gruposDormidos} · ${dormidos.length}',
                  style: T.caption),
              const Spacer(),
              const Icon(Icons.chevron_right, size: 18, color: T.gray400),
            ],
          ),
        ),
      ),
    );
  }
}

/// El cajón de los dormidos. La misma fila de siempre: al entrar y escribir,
/// el grupo se despierta solo y vuelve a la lista de arriba — el servidor le
/// quita la marca en `onMensajeGrupoCreado`, sin que nadie administre nada.
class GruposDormidosScreen extends ConsumerWidget {
  const GruposDormidosScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final txt = TextosGrupos.de(context);
    final dormidos = ref.watch(gruposDormidosProvider).value;
    return Scaffold(
      backgroundColor: T.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MHeader(title: txt.gruposDormidos, back: true),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, T.s3),
              child: Text(txt.dormidosPie, style: T.caption),
            ),
            Expanded(
              child: dormidos == null
                  ? ListView(
                      padding: T.screenPad,
                      children: List.generate(3, (_) => const RowSkeleton()))
                  : dormidos.isEmpty
                      ? EmptyState(
                          icon: Icons.bedtime_outlined,
                          title: txt.gruposDormidos,
                          body: txt.dormidosPie)
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                          children: [for (final g in dormidos) FilaGrupo(g)],
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

